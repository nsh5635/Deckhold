"""BVH -> projected COCO-18 keypoints -> retargeted sprite keypoints (pure python + numpy).

Library + small CLI. Treats the BVH as data only (text parse, no eval).

Pipeline
  load_bvh(path)            -> Bvh (joints, channels, frames[F, C], frame_time)
  fk(bvh)                   -> world positions [F, J, 3] and world rotations [F, J, 3, 3]
  body_frame(bvh, P)        -> up axis U, character forward F0 and left L0 (from first frame)
  project(...)              -> orthographic low top-down camera, any of 8 facings
  coco18(...)               -> 18 COCO joints (screen x, screen y down, depth toward camera) per frame
  retarget(...)             -> the sprite's own bones posed by the mocap's projected bone directions
  select_keys(...)          -> 10-14 key frames by greedy curve simplification of the pose trajectory

CLI
  python -I bvh_to_keypoints.py info  file.bvh
  python -I bvh_to_keypoints.py coco  file.bvh --facing south-west --pitch 32 --out coco.json
"""
import argparse, json, math, re, sys
import numpy as np

# ------------------------------------------------------------------ parsing
class Bvh:
    def __init__(self):
        self.names = []; self.parent = []; self.offset = []; self.channels = []; self.chan_index = []
        self.end_site = {}   # joint index -> end offset
        self.frames = None; self.frame_time = None
    @property
    def fps(self): return 1.0 / self.frame_time
    def idx(self, name): return self.names.index(name)

def load_bvh(path):
    b = Bvh()
    with open(path, 'r', encoding='utf-8', errors='replace') as fh:
        text = fh.read()
    head, _, motion = text.partition('MOTION')
    toks = head.split()
    i = 0; stack = []; ci = 0; last = None; pending = None   # stack: joint index, or -2 for an End Site block
    while i < len(toks):
        t = toks[i]
        if t in ('ROOT', 'JOINT'):
            name = toks[i + 1]; b.names.append(name)
            par = [s for s in stack if s >= 0]
            b.parent.append(par[-1] if par else -1); b.offset.append([0, 0, 0]); b.channels.append([]); b.chan_index.append([])
            last = len(b.names) - 1; pending = last; i += 2
        elif t == 'End':
            pending = -2; i += 2
        elif t == '{':
            stack.append(pending); i += 1
        elif t == '}':
            stack.pop(); i += 1
        elif t == 'OFFSET':
            v = [float(toks[i + 1]), float(toks[i + 2]), float(toks[i + 3])]
            if stack and stack[-1] == -2: b.end_site[[s for s in stack if s >= 0][-1]] = v
            else: b.offset[stack[-1]] = v
            i += 4
        elif t == 'CHANNELS':
            n = int(toks[i + 1]); ch = toks[i + 2:i + 2 + n]
            b.channels[last] = ch; b.chan_index[last] = list(range(ci, ci + n)); ci += n; i += 2 + n
        else:
            i += 1
    # parents: stack held joint indices; fix any None parents (cannot happen for joints)
    m = re.search(r'Frames:\s*(\d+)', motion); nf = int(m.group(1))
    m = re.search(r'Frame Time:\s*([0-9.eE+-]+)', motion); b.frame_time = float(m.group(1))
    body = motion[m.end():].split()
    data = np.array(body[:nf * ci], dtype=np.float64)
    b.frames = data.reshape(nf, ci)
    b.offset = np.array(b.offset, dtype=np.float64)
    return b

def _rot(axis, deg):
    r = np.radians(deg); c, s = np.cos(r), np.sin(r)
    n = len(r); M = np.zeros((n, 3, 3)); M[:, 0, 0] = M[:, 1, 1] = M[:, 2, 2] = 1
    a, bb = {'X': (1, 2), 'Y': (2, 0), 'Z': (0, 1)}[axis]
    M[:, a, a] = c; M[:, bb, bb] = c; M[:, a, bb] = -s; M[:, bb, a] = s
    return M

def fk(b):
    """world positions [F,J,3] and world rotation matrices [F,J,3,3].
    Each joint: local = T(offset + pos channels) * R(ch1)R(ch2)R(ch3) in the listed order (standard BVH)."""
    F = len(b.frames); J = len(b.names)
    P = np.zeros((F, J, 3)); R = np.zeros((F, J, 3, 3))
    for j in range(J):
        loc_t = np.tile(b.offset[j], (F, 1)); loc_r = np.tile(np.eye(3), (F, 1, 1))
        for ch, ci in zip(b.channels[j], b.chan_index[j]):
            v = b.frames[:, ci]
            if ch.endswith('position'): loc_t[:, 'XYZ'.index(ch[0])] += v
            else: loc_r = loc_r @ _rot(ch[0], v)
        p = b.parent[j]
        if p < 0: P[:, j] = loc_t; R[:, j] = loc_r
        else:
            P[:, j] = P[:, p] + np.einsum('fij,fj->fi', R[:, p], loc_t); R[:, j] = R[:, p] @ loc_r
    return P, R

# ------------------------------------------------------------------ skeleton naming
ALIASES = {  # COCO name -> candidate BVH joint names (first match wins)
    'pelvis': ['Hips', 'hip', 'pelvis', 'Pelvis'],
    'NECK': ['Neck', 'neck', 'Neck1'],
    'head': ['Head', 'head'],
    'RIGHT SHOULDER': ['RightArm', 'RightUpperArm', 'rShldr', 'RightShoulder'],
    'RIGHT ELBOW': ['RightForeArm', 'RightLowerArm', 'rForeArm'],
    'RIGHT ARM': ['RightHand', 'rHand'],
    'LEFT SHOULDER': ['LeftArm', 'LeftUpperArm', 'lShldr', 'LeftShoulder'],
    'LEFT ELBOW': ['LeftForeArm', 'LeftLowerArm', 'lForeArm'],
    'LEFT ARM': ['LeftHand', 'lHand'],
    'RIGHT HIP': ['RightUpLeg', 'RightUpperLeg', 'rThigh'],
    'RIGHT KNEE': ['RightLeg', 'RightLowerLeg', 'rShin'],
    'RIGHT LEG': ['RightFoot', 'rFoot'],
    'LEFT HIP': ['LeftUpLeg', 'LeftUpperLeg', 'lThigh'],
    'LEFT KNEE': ['LeftLeg', 'LeftLowerLeg', 'lShin'],
    'LEFT LEG': ['LeftFoot', 'lFoot'],
}
COCO18 = ['NOSE', 'NECK', 'RIGHT SHOULDER', 'RIGHT ELBOW', 'RIGHT ARM', 'LEFT SHOULDER', 'LEFT ELBOW', 'LEFT ARM',
          'RIGHT HIP', 'RIGHT KNEE', 'RIGHT LEG', 'LEFT HIP', 'LEFT KNEE', 'LEFT LEG', 'RIGHT EYE', 'LEFT EYE', 'RIGHT EAR', 'LEFT EAR']

def name_map(b):
    m = {}
    for k, cands in ALIASES.items():
        for c in cands:
            if c in b.names: m[k] = b.idx(c); break
        else: raise KeyError(f'no BVH joint for {k}')
    return m

# ------------------------------------------------------------------ body frame / camera
FACINGS = {  # game ground vector the character faces: x = screen right, y = toward camera (screen down)
    'south': (0, 1), 'south-east': (1, 1), 'east': (1, 0), 'north-east': (1, -1),
    'north': (0, -1), 'north-west': (-1, -1), 'west': (-1, 0), 'south-west': (-1, 1)}

def body_frame(b, P, m, frame=0):
    """up axis from the rest skeleton extent; forward/left from the first frame's hip line."""
    head = P[frame, m['head']]; feet = (P[frame, m['LEFT LEG']] + P[frame, m['RIGHT LEG']]) / 2
    d = head - feet; ax = int(np.argmax(np.abs(d))); U = np.zeros(3); U[ax] = np.sign(d[ax])
    Lv = P[frame, m['LEFT HIP']] - P[frame, m['RIGHT HIP']]
    Lv = Lv - U * (Lv @ U); Lv /= np.linalg.norm(Lv)
    Fv = np.cross(Lv, U)            # right-handed: left x up = forward
    # sanity: the toes / nose should be in front; flip if the skeleton is left-handed
    height = float(d @ U)
    return U, Fv, Lv, height

def project(P, U, Fv, Lv, root, facing='south', pitch=32.0, keep_travel=0.0, ref_frame=0):
    """orthographic low top-down camera. Returns X (screen right), Y (screen down), D (depth, + = nearer camera),
    all in the BVH's units. D is the ground-plane depth (see below). Root horizontal travel removed (keep_travel fraction kept); vertical bob kept."""
    fx, fy = FACINGS[facing]; n = math.hypot(fx, fy); fx, fy = fx / n, fy / n
    lx, ly = fy, -fx                        # character's left in game ground coords
    rel = P - P[ref_frame:ref_frame + 1, root:root + 1]          # relative to first-frame root
    trav = P[:, root:root + 1] - P[ref_frame:ref_frame + 1, root:root + 1]
    trav_h = trav - (trav @ U)[..., None] * U
    rel = rel - (1 - keep_travel) * trav_h
    f = rel @ Fv; l = rel @ Lv; h = rel @ U
    gx = f * fx + l * lx; gy = f * fy + l * ly
    p = math.radians(pitch)
    X = gx; Y = gy * math.sin(p) - h * math.cos(p)
    D = gy   # draw-order depth = ground distance toward the camera (height left out, so raised hands are not
             # automatically 'in front'; the true view-axis depth would be gy*cos(p) + h*sin(p))
    return X, Y, D

def head_points(P, R, m, U, Fv, Lv, height):
    """nose, eyes, ears from the head joint and its orientation (rest-local axes = world axes in BVH rest)."""
    hj = m['head']; s = height / 140.0          # sizes in cm; ankle-to-head-joint is ~140 for a 170 cm performer
    Rh = R[:, hj]
    up = Rh @ U; fw = Rh @ Fv; lf = Rh @ Lv
    c = P[:, hj] + up * (9 * s) + fw * (1.5 * s)
    out = {'NOSE': c + fw * (10 * s) - up * (1.5 * s),
           'RIGHT EYE': c + fw * (8.5 * s) + up * (2.5 * s) - lf * (3.5 * s),
           'LEFT EYE': c + fw * (8.5 * s) + up * (2.5 * s) + lf * (3.5 * s),
           'RIGHT EAR': c - lf * (7.5 * s) + up * (0.5 * s),
           'LEFT EAR': c + lf * (7.5 * s) + up * (0.5 * s),
           'head_c': c}
    return out

def coco18(b, facing='south', pitch=32.0, keep_travel=0.0):
    """dict with per-joint arrays [F,3] = (x right, y down, depth toward camera) in BVH units + metadata."""
    P, R = fk(b); m = name_map(b)
    U, Fv, Lv, height = body_frame(b, P, m)
    hp = head_points(P, R, m, U, Fv, Lv, height)
    W = {k: P[:, v] for k, v in m.items()}; W.update(hp)
    stack = np.stack([W[k] for k in W], 1)
    allP = np.concatenate([stack, P[:, m['pelvis']:m['pelvis'] + 1]], 1)
    X, Y, D = project(allP, U, Fv, Lv, allP.shape[1] - 1, facing, pitch, keep_travel)
    out = {k: np.stack([X[:, i], Y[:, i], D[:, i]], -1) for i, k in enumerate(W)}
    len3 = {(a, c): float(np.linalg.norm(W[c][0] - W[a][0])) for a, c in BONES}
    return out, dict(up=U.tolist(), forward=Fv.tolist(), left=Lv.tolist(), height=height, P=P, m=m, len3=len3)

# ------------------------------------------------------------------ retarget onto a sprite
BONES = [  # parent, child (2D chain from the pelvis)
    ('pelvis', 'NECK'),
    ('NECK', 'RIGHT SHOULDER'), ('RIGHT SHOULDER', 'RIGHT ELBOW'), ('RIGHT ELBOW', 'RIGHT ARM'),
    ('NECK', 'LEFT SHOULDER'), ('LEFT SHOULDER', 'LEFT ELBOW'), ('LEFT ELBOW', 'LEFT ARM'),
    ('pelvis', 'RIGHT HIP'), ('RIGHT HIP', 'RIGHT KNEE'), ('RIGHT KNEE', 'RIGHT LEG'),
    ('pelvis', 'LEFT HIP'), ('LEFT HIP', 'LEFT KNEE'), ('LEFT KNEE', 'LEFT LEG'),
    ('NECK', 'head_c'),
]
HEADPTS = ['NOSE', 'RIGHT EYE', 'LEFT EYE', 'RIGHT EAR', 'LEFT EAR']
# bones that keep the sprite's rest shape (only rotate/scale gently with the mocap): shoulder & hip lines, head
LINE_BONES = {('NECK', 'RIGHT SHOULDER'), ('NECK', 'LEFT SHOULDER'), ('pelvis', 'RIGHT HIP'), ('pelvis', 'LEFT HIP')}

def _ang(v): return math.atan2(v[0], v[1])          # 0 = down, +90deg = right (screen)
def _wrap(a): return (a + math.pi) % (2 * math.pi) - math.pi
def _vec(a, l): return np.array([math.sin(a) * l, math.cos(a) * l])

def _ik2(a, c, l1, l2, bend_ref):
    """2-bone 2D IK from a (hip) to c (ankle): knee on the same side as bend_ref (a point)."""
    d = c - a; D = float(np.linalg.norm(d))
    D = min(max(D, 1e-3), l1 + l2 - 1e-3)
    x = (l1 * l1 - l2 * l2 + D * D) / (2 * D); h = math.sqrt(max(l1 * l1 - x * x, 0))
    u = d / max(np.linalg.norm(d), 1e-6); n = np.array([-u[1], u[0]])
    k1 = a + u * x + n * h; k2 = a + u * x - n * h
    return k1 if np.linalg.norm(k1 - bend_ref) < np.linalg.norm(k2 - bend_ref) else k2

ABS_BONES = {('pelvis', 'NECK'), ('RIGHT SHOULDER', 'RIGHT ELBOW'), ('RIGHT ELBOW', 'RIGHT ARM'),
             ('LEFT SHOULDER', 'LEFT ELBOW'), ('LEFT ELBOW', 'LEFT ARM'), ('RIGHT HIP', 'RIGHT KNEE'),
             ('RIGHT KNEE', 'RIGHT LEG'), ('LEFT HIP', 'LEFT KNEE'), ('LEFT KNEE', 'LEFT LEG')}

def retarget(mo, frames, sprite, exag=1.3, size=96, margin=2, feet_pin=True, head_tilt_max=15.0,
             len_clamp=(0.45, 1.25), head_contact=True, head_r=None, m_head_r=None, max_stretch=2.0, contact_scale=0.85,
             len3=None, mode='abs', rest_ratio=0.85, abs_legs=False):
    """mo: coco18() output; frames: frame indices; sprite: dict label -> (x_px, y_px) rest pose incl. 'pelvis' and
    'head_c' (centre of the drawn head). Returns (list of dict label -> (x, y, depth) in sprite pixels, k_scale).

    mode 'abs' (default): limb and spine bones take the mocap's projected DIRECTION, exaggerated around the
      sprite's rest direction: a = a_rest + exag * wrap(a_mocap - a_rest); length = sprite length *
      (projected/3D length of the mocap bone) / rest_ratio (foreshortening; rest_ratio = a vertical bone seen
      at the camera pitch), clamped. Needs len3 {(parent, child): 3D length}.
    mode 'delta': a = a_rest + exag * (a_mocap(t) - a_mocap(ref)) (keeps the sprite's rest pose at ref).
    Shoulder/hip lines and the head always use 'delta' (the sprite's own 3/4 shape is kept); legs use 'delta'
    unless abs_legs (keeps the sprite's own stance, so the first key does not pop away from the idle sprite)."""
    ref = 0
    S = {k: np.array(v, float) for k, v in sprite.items()}
    def mv(k, t): return mo[k][t, :2]
    def L2(a, b, t): return float(np.linalg.norm(mv(b, t) - mv(a, t)))
    m_h = L2('pelvis', 'NECK', ref) + 0.5 * (L2('RIGHT HIP', 'RIGHT LEG', ref) + L2('LEFT HIP', 'LEFT LEG', ref))
    s_h = np.linalg.norm(S['NECK'] - S['pelvis']) + 0.5 * (np.linalg.norm(S['RIGHT LEG'] - S['RIGHT HIP']) + np.linalg.norm(S['LEFT LEG'] - S['LEFT HIP']))
    k_scale = s_h / m_h
    def chain(t):
        Q = {}
        Q['pelvis'] = S['pelvis'] + (mv('pelvis', t) - mv('pelvis', ref)) * k_scale * exag
        for a, c in BONES:
            v_s = S[c] - S[a]; ls = float(np.linalg.norm(v_s)); a_s = _ang(v_s)
            v0 = mv(c, ref) - mv(a, ref); v1 = mv(c, t) - mv(a, t)
            n0, n1 = np.linalg.norm(v0), np.linalg.norm(v1)
            is_leg = 'HIP' in a or 'KNEE' in a
            if (a, c) in ABS_BONES and mode == 'abs' and (abs_legs or not is_leg):
                ang = a_s + exag * _wrap(_ang(v1) - a_s)
                r = (n1 / len3[(a, c)]) / rest_ratio if len3 else n1 / max(n0, 1e-6)
                r = float(np.clip(1 + (r - 1) * exag, *len_clamp))
            elif (a, c) in LINE_BONES:
                ang = a_s + _wrap(_ang(v1) - _ang(v0))
                r = float(np.clip(n1 / max(n0, 1e-6), *len_clamp)); r = 1 + (r - 1) * 0.7
            elif c == 'head_c':
                lim = math.radians(head_tilt_max); ang = a_s + float(np.clip(_wrap(_ang(v1) - _ang(v0)), -lim, lim)); r = 1.0
            else:
                ang = a_s + exag * _wrap(_ang(v1) - _ang(v0))
                r = float(np.clip(1 + (n1 / max(n0, 1e-6) - 1) * exag, *len_clamp))
            Q[c] = Q[a] + _vec(ang, ls * r)
        return Q
    Qref = chain(ref)
    out = []
    for t in frames:
        Q = chain(t)
        # head points: rest offsets around the head centre, rotated with the head tilt, shifted by the head turn
        tilt = _ang(Q['head_c'] - Q['NECK']) - _ang(S['head_c'] - S['NECK'])
        hr = np.linalg.norm(S['head_c'] - S['NECK'])
        m_hr = max(L2('NECK', 'head_c', ref), 1e-6)
        for k in HEADPTS:
            off = S[k] - S['head_c']
            c, s_ = math.cos(-tilt), math.sin(-tilt)
            off = np.array([off[0] * c - off[1] * s_, off[0] * s_ + off[1] * c])
            turn = (mo[k][t, :2] - mo['head_c'][t, :2]) - (mo[k][ref, :2] - mo['head_c'][ref, :2])
            sh_ = turn * (hr / m_hr) * 0.8; n_ = np.linalg.norm(sh_); lim_ = 0.18 * hr   # face turn/nod, capped
            if n_ > lim_: sh_ = sh_ * (lim_ / n_)
            Q[k] = Q['head_c'] + off + sh_
        # hands near the head keep their place relative to the HEAD (scaled by head size, not body size):
        # a 2-heads body cannot reach its head with direction-only retargeting. Blend by proximity, 2-bone IK,
        # arm bones may stretch up to max_stretch.
        if head_contact and head_r:
            for side in ('RIGHT', 'LEFT'):
                sh, el, wr = side + ' SHOULDER', side + ' ELBOW', side + ' ARM'
                rel = mv(wr, t) - mo['head_c'][t, :2]; dist = float(np.linalg.norm(rel))
                w = float(np.clip(1 - (dist - 1.6 * m_head_r) / (1.4 * m_head_r), 0, 1))
                if w <= 0: continue
                tgt = Q['head_c'] + rel * (head_r / m_head_r) * contact_scale
                tgt = Q[wr] * (1 - w) + tgt * w
                l1 = np.linalg.norm(S[el] - S[sh]); l2 = np.linalg.norm(S[wr] - S[el])
                need = np.linalg.norm(tgt - Q[sh]) / (l1 + l2)
                st = float(np.clip(need * 1.03, 1.0, max_stretch)); l1 *= st; l2 *= st
                Q[wr] = tgt; Q[el] = _ik2(Q[sh], tgt, l1, l2, Q[el])
                Q[wr] = Q[el] + (tgt - Q[el]) / max(np.linalg.norm(tgt - Q[el]), 1e-6) * min(l2, np.linalg.norm(tgt - Q[el]))
        # feet pinned: if the mocap ankle barely moved from its reference, keep the sprite ankle at rest; IK the knee
        if feet_pin:
            for side in ('RIGHT', 'LEFT'):
                ank, hip, kn = side + ' LEG', side + ' HIP', side + ' KNEE'
                mdisp = np.linalg.norm(mv(ank, t) - mv(ank, ref)) * k_scale
                tgt = Qref[ank] + (0 if mdisp < 2.5 else (mv(ank, t) - mv(ank, ref)) * k_scale * exag)
                l1 = np.linalg.norm(S[kn] - S[hip]); l2 = np.linalg.norm(S[ank] - S[kn])
                Q[ank] = tgt; Q[kn] = _ik2(Q[hip], tgt, l1, l2, Q[kn])
        # clamp into the canvas
        for k in Q: Q[k] = np.clip(Q[k], margin, size - 1 - margin)
        # depth relative to the pelvis (BVH units) for z ordering
        dep = {k: float(mo[k][t, 2] - mo['pelvis'][t, 2]) for k in Q if k in mo}
        out.append({k: (float(Q[k][0]), float(Q[k][1]), dep.get(k, 0.0)) for k in Q})
    return out, k_scale

def z_index(depth_rel, height):
    """draw order from camera depth relative to the pelvis: 0 far .. 4 near (bucket = 6% of body height)."""
    return int(np.clip(round(depth_rel / (0.06 * height)) + 2, 0, 4))

def to_coco_json(pose, size, height):
    return [{'label': k, 'x': round(pose[k][0] / size, 4), 'y': round(pose[k][1] / size, 4),
             'z_index': z_index(pose[k][2], height)} for k in COCO18]

# ------------------------------------------------------------------ key frames
def active_range(mo, thresh=0.04):
    """first/last frame where the body moves (pose speed above thresh * max)."""
    keys = [k for k in COCO18]
    X = np.concatenate([mo[k][:, :2] - mo['pelvis'][:, :2] * 0 for k in keys], 1)
    v = np.linalg.norm(np.diff(X, axis=0), axis=1)
    v = np.convolve(v, np.ones(9) / 9, mode='same')
    on = np.where(v > thresh * v.max())[0]
    return int(on[0]), int(on[-1] + 1)

def select_keys(mo, n=12, lo=None, hi=None, weights=None):
    """greedy Ramer-Douglas-Peucker on the (time, pose) curve: start with the end points, repeatedly add the
    frame farthest from the piecewise-linear interpolation of the chosen ones until n frames."""
    F = len(mo['NECK']); lo = 0 if lo is None else lo; hi = F - 1 if hi is None else hi
    keys = COCO18
    X = np.concatenate([mo[k][lo:hi + 1, :2] for k in keys], 1)
    X = X / (np.abs(X).max() + 1e-9)
    ch = [0, len(X) - 1]
    while len(ch) < n:
        ch.sort(); best = (-1, None)
        for a, b in zip(ch[:-1], ch[1:]):
            if b - a < 2: continue
            tt = (np.arange(a + 1, b) - a) / (b - a)
            interp = X[a] + (X[b] - X[a]) * tt[:, None]
            err = np.linalg.norm(X[a + 1:b] - interp, axis=1)
            i = int(np.argmax(err))
            if err[i] > best[0]: best = (err[i], a + 1 + i)
        if best[1] is None: break
        ch.append(best[1])
    return sorted(c + lo for c in ch)

# ------------------------------------------------------------------ CLI
def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest='cmd', required=True)
    a = sp.add_parser('info'); a.add_argument('bvh')
    c = sp.add_parser('coco'); c.add_argument('bvh'); c.add_argument('--facing', default='south', choices=list(FACINGS))
    c.add_argument('--pitch', type=float, default=32.0); c.add_argument('--keep-travel', type=float, default=0.0)
    c.add_argument('--keys', type=int, default=12); c.add_argument('--out', required=True)
    c.add_argument('--trim', action='store_true', help='pick keys only inside the active (moving) range')
    args = ap.parse_args(argv)
    b = load_bvh(args.bvh)
    if args.cmd == 'info':
        P, R = fk(b); m = name_map(b); U, Fv, Lv, h = body_frame(b, P, m)
        print(json.dumps(dict(joints=len(b.names), names=b.names, frames=len(b.frames), fps=round(b.fps, 3),
                              duration=round(len(b.frames) * b.frame_time, 3), up=U.tolist(),
                              forward=np.round(Fv, 3).tolist(), height=round(h, 2)), ensure_ascii=False))
        return
    mo, meta = coco18(b, args.facing, args.pitch, args.keep_travel)
    lo, hi = active_range(mo) if args.trim else (0, len(b.frames) - 1)
    keys = select_keys(mo, args.keys, lo, hi)
    res = dict(facing=args.facing, pitch=args.pitch, fps=b.fps, frames=keys,
               times=[round(k * b.frame_time, 4) for k in keys], ticks20=[round(k * b.frame_time * 20) for k in keys],
               coco=[[{'label': k, 'x': round(float(mo[k][f, 0]), 3), 'y': round(float(mo[k][f, 1]), 3),
                       'depth': round(float(mo[k][f, 2]), 3)} for k in COCO18] for f in keys])
    json.dump(res, open(args.out, 'w'), ensure_ascii=False, indent=1); print('wrote', args.out, keys)

if __name__ == '__main__':
    main()
