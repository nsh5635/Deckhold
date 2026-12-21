"""glTF 2.0 binary (.glb) animation -> world joint positions -> COCO-18 keypoints (pure python + numpy).

The GLB is treated as data only: the JSON chunk is parsed with json.loads, the BIN chunk read with struct/numpy.
Supports accessors/bufferViews (byteStride, normalized ints), animation samplers LINEAR / STEP / CUBICSPLINE
(rotation LINEAR = quaternion slerp), node TRS hierarchy, skin joints. Camera / COCO / retarget / key selection
come from mocap_core.py (shared with bvh_to_keypoints.py).

CLI
  python3 -I glb_to_keypoints.py list file.glb
  python3 -I glb_to_keypoints.py coco file.glb --anim Sword_Regular_Combo --facing north-east --pitch 32 \
          --keys 12 --window 0.4 2.4 --out x.json
"""
import argparse, json, math, os, struct, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mocap_core as mc
from mocap_core import COCO18

# ------------------------------------------------------------------ container
CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT2': 4, 'MAT3': 9, 'MAT4': 16}

class Glb:
    def __init__(self, path):
        with open(path, 'rb') as f: data = f.read()
        magic, ver, ln = struct.unpack_from('<III', data, 0)
        if magic != 0x46546C67 or ver != 2: raise ValueError('not a glTF 2.0 binary')
        off = 12; self.json = None; self.bin = b''
        while off < min(ln, len(data)):
            cl, ct = struct.unpack_from('<II', data, off); body = data[off + 8:off + 8 + cl]
            if ct == 0x4E4F534A: self.json = json.loads(body.decode('utf-8'))
            elif ct == 0x004E4942: self.bin = body
            off += 8 + cl
        J = self.json; self.nodes = J['nodes']
        self.names = [n.get('name', f'node{i}') for i, n in enumerate(self.nodes)]
        self.parent = [-1] * len(self.nodes)
        for i, n in enumerate(self.nodes):
            for c in n.get('children', []): self.parent[c] = i
        self.anims = {a.get('name', f'anim{i}'): a for i, a in enumerate(J.get('animations', []))}
        self.skin_joints = J['skins'][0]['joints'] if J.get('skins') else list(range(len(self.nodes)))
        # topological order (parents first)
        order = []; seen = set()
        def visit(i):
            if i in seen: return
            if self.parent[i] >= 0: visit(self.parent[i])
            seen.add(i); order.append(i)
        for i in range(len(self.nodes)): visit(i)
        self.order = order
        self._acc = {}

    def accessor(self, i):
        if i in self._acc: return self._acc[i]
        a = self.json['accessors'][i]; n = NC[a['type']]; dt = np.dtype(CT[a['componentType']]); cnt = a['count']
        if 'bufferView' not in a: out = np.zeros((cnt, n), np.float64)
        else:
            bv = self.json['bufferViews'][a['bufferView']]
            if bv.get('buffer', 0) != 0: raise ValueError('only the GLB BIN buffer is supported')
            start = bv.get('byteOffset', 0) + a.get('byteOffset', 0); stride = bv.get('byteStride', 0) or dt.itemsize * n
            raw = np.frombuffer(self.bin, dtype=np.uint8, count=stride * (cnt - 1) + dt.itemsize * n, offset=start)
            idx = (np.arange(cnt)[:, None] * stride + np.arange(n * dt.itemsize)[None, :])
            out = raw[idx].copy().view(dt).reshape(cnt, n).astype(np.float64)
            if a.get('normalized'):
                mx = {np.int8: 127, np.uint8: 255, np.int16: 32767, np.uint16: 65535}[CT[a['componentType']]]
                out = np.maximum(out / mx, -1.0)
        self._acc[i] = out; return out

    def anim_info(self, name):
        a = self.anims[name]; t1 = 0.0
        for s in a['samplers']: t1 = max(t1, float(self.accessor(s['input']).max()))
        return t1

# ------------------------------------------------------------------ math
def q_norm(q): return q / np.linalg.norm(q, axis=-1, keepdims=True)
def slerp(q0, q1, u):
    d = np.sum(q0 * q1, -1, keepdims=True); q1 = np.where(d < 0, -q1, q1); d = np.abs(d)
    lin = d > 0.9995
    th = np.arccos(np.clip(d, -1, 1)); s = np.sin(th); s = np.where(s < 1e-9, 1, s)
    a = np.where(lin, 1 - u, np.sin((1 - u) * th) / s); b = np.where(lin, u, np.sin(u * th) / s)
    return q_norm(a * q0 + b * q1)
def q_to_m(q):   # glTF quaternion order x, y, z, w
    x, y, z, w = q[..., 0], q[..., 1], q[..., 2], q[..., 3]
    M = np.empty(q.shape[:-1] + (3, 3))
    M[..., 0, 0] = 1 - 2 * (y * y + z * z); M[..., 0, 1] = 2 * (x * y - z * w); M[..., 0, 2] = 2 * (x * z + y * w)
    M[..., 1, 0] = 2 * (x * y + z * w); M[..., 1, 1] = 1 - 2 * (x * x + z * z); M[..., 1, 2] = 2 * (y * z - x * w)
    M[..., 2, 0] = 2 * (x * z - y * w); M[..., 2, 1] = 2 * (y * z + x * w); M[..., 2, 2] = 1 - 2 * (x * x + y * y)
    return M

def sample(g, s, times, path):
    """evaluate one animation sampler at times [T] -> values [T, n]."""
    ti = g.accessor(s['input'])[:, 0]; vo = g.accessor(s['output']); interp = s.get('interpolation', 'LINEAR')
    if interp == 'CUBICSPLINE':
        vo = vo.reshape(len(ti), 3, -1)          # in-tangent, value, out-tangent
    t = np.clip(times, ti[0], ti[-1])
    k = np.clip(np.searchsorted(ti, t, side='right') - 1, 0, len(ti) - 1); k1 = np.minimum(k + 1, len(ti) - 1)
    dt = ti[k1] - ti[k]; u = np.where(dt > 0, (t - ti[k]) / np.where(dt > 0, dt, 1), 0.0)[:, None]
    if interp == 'STEP':
        return (vo[k, 1] if vo.ndim == 3 else vo[k]).copy()
    if interp == 'CUBICSPLINE':
        p0, p1 = vo[k, 1], vo[k1, 1]; m0 = vo[k, 2] * dt[:, None]; m1 = vo[k1, 0] * dt[:, None]
        u2, u3 = u * u, u * u * u
        v = (2 * u3 - 3 * u2 + 1) * p0 + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * p1 + (u3 - u2) * m1
        return q_norm(v) if path == 'rotation' else v
    if path == 'rotation': return slerp(vo[k], vo[k1], u)
    return vo[k] * (1 - u) + vo[k1] * u

def rest_trs(n):
    if 'matrix' in n:
        M = np.array(n['matrix'], float).reshape(4, 4).T
        S = np.linalg.norm(M[:3, :3], axis=0); Rm = M[:3, :3] / S
        return M[:3, 3].copy(), Rm, S
    t = np.array(n.get('translation', [0, 0, 0]), float)
    q = np.array(n.get('rotation', [0, 0, 0, 1]), float); s = np.array(n.get('scale', [1, 1, 1]), float)
    return t, q_to_m(q), s

def evaluate(g, anim, times):
    """world positions [T, N, 3], world rotations [T, N, 3, 3] (no scale), rotations relative to the rest pose, for
    every node at the given times (seconds). Animated channels override the node's rest TRS."""
    T = len(times); N = len(g.nodes)
    loc_t = np.zeros((T, N, 3)); loc_r = np.zeros((T, N, 3, 3)); loc_s = np.ones((T, N, 3))
    for i, n in enumerate(g.nodes):
        t, Rm, s = rest_trs(n); loc_t[:, i] = t; loc_r[:, i] = Rm; loc_s[:, i] = s
    if anim is not None:
        a = g.anims[anim]
        for ch in a['channels']:
            tgt = ch['target']; node = tgt.get('node'); path = tgt['path']
            if node is None or path == 'weights': continue
            v = sample(g, a['samplers'][ch['sampler']], times, path)
            if path == 'translation': loc_t[:, node] = v
            elif path == 'rotation': loc_r[:, node] = q_to_m(q_norm(v))
            elif path == 'scale': loc_s[:, node] = v
    P = np.zeros((T, N, 3)); R = np.zeros((T, N, 3, 3)); A = np.zeros((T, N, 3, 3))   # A = R*diag(scale) cumulative
    for i in g.order:
        p = g.parent[i]
        Li = loc_r[:, i] * loc_s[:, i][:, None, :]
        if p < 0: P[:, i] = loc_t[:, i]; A[:, i] = Li; R[:, i] = loc_r[:, i]
        else:
            P[:, i] = P[:, p] + np.einsum('tij,tj->ti', A[:, p], loc_t[:, i]); A[:, i] = A[:, p] @ Li; R[:, i] = R[:, p] @ loc_r[:, i]
    return P, R

# ------------------------------------------------------------------ Quaternius UAL (Unreal-style) skeleton -> COCO
ALIASES = {
    'pelvis': ['pelvis'], 'NECK': ['neck_01'], 'head': ['Head'],
    'RIGHT SHOULDER': ['upperarm_r'], 'RIGHT ELBOW': ['lowerarm_r'], 'RIGHT ARM': ['hand_r'],
    'LEFT SHOULDER': ['upperarm_l'], 'LEFT ELBOW': ['lowerarm_l'], 'LEFT ARM': ['hand_l'],
    'RIGHT HIP': ['thigh_r'], 'RIGHT KNEE': ['calf_r'], 'RIGHT LEG': ['foot_r'],
    'LEFT HIP': ['thigh_l'], 'LEFT KNEE': ['calf_l'], 'LEFT LEG': ['foot_l'],
}
WEAPON_BONE_NAMES = ('weapon', 'prop', 'sword', 'socket', 'grip')

def weapon_points(g, P, side='r', blade=0.9, hilt=0.04, fw_mix=0.25):
    """sword along the hand's grip axis. The library has no weapon/prop bone, so the grip axis is derived from the
    hand orientation every frame: a fist holds the handle across the palm, along the knuckle line, blade leaving on
    the index/thumb side -> axis = normalize(index_01 - pinky_01) (world), tilted slightly toward the finger
    direction (hand -> middle_01) the way a held sword leans (fw_mix; negative tips it back toward the thumb/up for
    relaxed walking hands). Returns world points hilt/mid/tip [T,3]."""
    for i, n in enumerate(g.names):
        if any(w in n.lower() for w in WEAPON_BONE_NAMES): raise NotImplementedError(f'weapon bone {n} present: use it')
    ix = lambda nm: g.names.index(nm)
    h = P[:, ix('hand_' + side)]; a = P[:, ix('index_01_' + side)]; b = P[:, ix('pinky_01_' + side)]; mdl = P[:, ix('middle_01_' + side)]
    ax = a - b; ax /= np.linalg.norm(ax, axis=-1, keepdims=True)
    fw = mdl - h; fw /= np.linalg.norm(fw, axis=-1, keepdims=True)
    d = ax + fw_mix * fw; d /= np.linalg.norm(d, axis=-1, keepdims=True)
    grip = (mdl + h) / 2
    return {'w_hilt': grip + d * hilt, 'w_mid': grip + d * (hilt + blade * 0.5), 'w_tip': grip + d * (hilt + blade)}, d

def load_motion(path, anim, fps=30.0, t0=None, t1=None):
    """sample anim at fps over [t0, t1] -> dict(P, Rrel, names, m, times, g)"""
    g = Glb(path); dur = g.anim_info(anim)
    t0 = 0.0 if t0 is None else t0; t1 = dur if t1 is None else min(t1, dur)
    times = np.arange(t0, t1 + 1e-6, 1.0 / fps)
    P, R = evaluate(g, anim, times)
    _, R0 = evaluate(g, None, np.zeros(1))              # rest pose (node TRS) world rotations
    Rrel = R @ np.transpose(R0, (0, 1, 3, 2))           # rotation relative to rest, world frame
    m = mc.name_map(g.names, ALIASES)
    P0, _ = evaluate(g, None, np.zeros(1))
    axes = mc.body_frame(P0, m, 0)        # up/forward/left from the REST pose (not frame 0: combat stances twist the hips)
    return dict(P=P, Rrel=Rrel, names=g.names, m=m, times=times, g=g, dur=dur, fps=fps, axes=axes)

def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest='cmd', required=True)
    a = sp.add_parser('list'); a.add_argument('glb')
    c = sp.add_parser('coco'); c.add_argument('glb'); c.add_argument('--anim', required=True)
    c.add_argument('--facing', default='south', choices=list(mc.FACINGS)); c.add_argument('--pitch', type=float, default=32.0)
    c.add_argument('--keep-travel', type=float, default=0.0); c.add_argument('--keys', type=int, default=12)
    c.add_argument('--window', type=float, nargs=2, default=None); c.add_argument('--fps', type=float, default=30.0)
    c.add_argument('--out', required=True)
    args = ap.parse_args(argv)
    if args.cmd == 'list':
        g = Glb(args.glb)
        print(json.dumps(dict(animations={k: round(g.anim_info(k), 3) for k in g.anims},
                              joints=[g.names[j] for j in g.skin_joints], nodes=len(g.nodes)), ensure_ascii=False, indent=1))
        return
    M = load_motion(args.glb, args.anim, args.fps)
    mo, meta = mc.coco18(M['P'], M['Rrel'], M['m'], args.facing, args.pitch, args.keep_travel, axes=M['axes'])
    lo, hi = (0, len(M['times']) - 1)
    if args.window:
        lo = int(np.searchsorted(M['times'], args.window[0])); hi = int(np.searchsorted(M['times'], args.window[1]))
        hi = min(hi, len(M['times']) - 1)
    keys = mc.select_keys(mo, args.keys, lo, hi)
    res = dict(anim=args.anim, facing=args.facing, pitch=args.pitch, fps=args.fps, frames=keys,
               times=[round(float(M['times'][k]), 4) for k in keys], ticks20=[round(float(M['times'][k]) * 20) for k in keys],
               coco=[[{'label': k, 'x': round(float(mo[k][f, 0]), 4), 'y': round(float(mo[k][f, 1]), 4),
                       'depth': round(float(mo[k][f, 2]), 4)} for k in COCO18] for f in keys])
    json.dump(res, open(args.out, 'w'), ensure_ascii=False, indent=1); print('wrote', args.out, keys)

if __name__ == '__main__':
    main()
