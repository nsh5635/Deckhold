"""(refactored for test #5: camera/COCO/retarget/keys now live in mocap_core.py)
BVH -> projected COCO-18 keypoints -> retargeted sprite keypoints (pure python + numpy).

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
import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mocap_core as mc
from mocap_core import *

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

# ------------------------------------------------------------------ skeleton naming (BVH / Mixamo names)
ALIASES = {
    'pelvis': ['Hips', 'hip', 'pelvis', 'Pelvis'], 'NECK': ['Neck', 'neck', 'Neck1'], 'head': ['Head', 'head'],
    'RIGHT SHOULDER': ['RightArm', 'RightUpperArm', 'rShldr', 'RightShoulder'], 'RIGHT ELBOW': ['RightForeArm', 'RightLowerArm', 'rForeArm'],
    'RIGHT ARM': ['RightHand', 'rHand'], 'LEFT SHOULDER': ['LeftArm', 'LeftUpperArm', 'lShldr', 'LeftShoulder'],
    'LEFT ELBOW': ['LeftForeArm', 'LeftLowerArm', 'lForeArm'], 'LEFT ARM': ['LeftHand', 'lHand'],
    'RIGHT HIP': ['RightUpLeg', 'RightUpperLeg', 'rThigh'], 'RIGHT KNEE': ['RightLeg', 'RightLowerLeg', 'rShin'],
    'RIGHT LEG': ['RightFoot', 'rFoot'], 'LEFT HIP': ['LeftUpLeg', 'LeftUpperLeg', 'lThigh'],
    'LEFT KNEE': ['LeftLeg', 'LeftLowerLeg', 'lShin'], 'LEFT LEG': ['LeftFoot', 'lFoot'],
}
def name_map(b): return mc.name_map(b.names, ALIASES)
def body_frame(b, P, m, frame=0): return mc.body_frame(P, m, frame)
def coco18(b, facing='south', pitch=32.0, keep_travel=0.0):
    """BVH rest = identity rotations, so world rotations are already relative to rest."""
    P, R = fk(b); return mc.coco18(P, R, name_map(b), facing, pitch, keep_travel)
def retarget(mo, frames, sprite, feet_pin=True, **kw):
    return mc.retarget(mo, frames, sprite, feet='pin' if feet_pin else 'free', head_contact=kw.pop('head_contact', True), **kw)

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
