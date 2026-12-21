"""Goblin warrior: clip specs -> custom-rig keypoints to send (skel/send_<clip>_<f>.json) + puppet preview (work/puppet_<clip>_<f>.png).
A clip = list of segments: mocap ('m', glb, anim, [times], opts) or hand-made ('h', [pose params]).
Body from the mocap (shared mocap_core.retarget), club angle by hand per frame ('club' list) or following the forearm.
python3 -I scripts/gob_poses.py <clip> <sw|ne>"""
import sys, os, json, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(1, '/home/claude/deckhold/art_test/mocap_glb/scripts')
import numpy as np
from PIL import Image, ImageDraw
import mocap_core as mc, glb_to_keypoints as gk
D = os.path.dirname(HERE) + '/'
SZ = 96; FPS = 60
UAL1, UAL2 = D + 'input/UAL1_Standard.glb', D + 'input/UAL2.glb'
FACING = {'sw': 'south-west', 'ne': 'north-east'}
MAP = {'NECK': 'neck', 'RIGHT SHOULDER': 'right_shoulder', 'RIGHT ELBOW': 'right_elbow', 'RIGHT ARM': 'right_wrist',
       'LEFT SHOULDER': 'left_shoulder', 'LEFT ELBOW': 'left_elbow', 'LEFT ARM': 'left_wrist',
       'RIGHT HIP': 'right_hip', 'RIGHT KNEE': 'right_knee', 'RIGHT LEG': 'right_ankle',
       'LEFT HIP': 'left_hip', 'LEFT KNEE': 'left_knee', 'LEFT LEG': 'left_ankle', 'pelvis': 'ROOT', 'head_c': 'head'}
CLUB = ['club_hilt', 'club_mid', 'club_tip']

def sprite(f):
    rig = json.load(open(D + f'skel/rig_{f}.json')); est = json.load(open(D + f'skel/est_{f}.json'))
    root = rig[0]['name']
    R = {k['label']: np.array((k['x'] * SZ, k['y'] * SZ)) for k in est}; Z0 = {k['label']: k['z_index'] for k in est}
    m = {k: (root if v == 'ROOT' else v) for k, v in MAP.items()}
    S = {k: R[v] for k, v in m.items()}
    h = R['head']
    if f == 'sw': S.update({'NOSE': h + [-3, 3], 'RIGHT EYE': h + [-6, 0], 'LEFT EYE': h + [2, 0], 'RIGHT EAR': h + [-10, -1], 'LEFT EAR': h + [8, -2]})
    else: S.update({'NOSE': h + [5, 1], 'RIGHT EYE': h + [5, -1], 'LEFT EYE': h + [1, -3], 'RIGHT EAR': h + [3, 2], 'LEFT EAR': h + [-6, -1]})
    base = Image.open(D + f'base/{f}.png').convert('RGBA'); bb = base.getbbox()
    head_r = (R['neck'][1] - bb[1]) / 2.0
    return dict(f=f, R=R, Z0=Z0, S=S, m=m, rig=rig, est=est, root=root, order=[r['name'] for r in rig], base=base, head_r=head_r)

def _rot(v, a):
    c, s = math.cos(-a), math.sin(-a); return np.array([v[0] * c - v[1] * s, v[0] * s + v[1] * c])
def ang(v): return math.atan2(v[0], v[1])          # 0 = down, +90 = right (screen)
def vec(a, l): return np.array([math.sin(a) * l, math.cos(a) * l])

def rig_pose(Q, sp, club=None, club_fs=1.0, zover=None, height=1.465, use_mocap_z=True):
    """Q: COCO label -> (x, y, depth). club: screen angle in degrees (None = follow forearm). -> (list for API, dict xy)"""
    R, m = sp['R'], sp['m']; out = {}; dep = {}
    for k, v in m.items(): out[v] = np.array(Q[k][:2], float); dep[v] = Q[k][2]
    root = sp['root']
    f = np.linalg.norm(R['chest'] - R[root]) / np.linalg.norm(R['neck'] - R[root])
    out['chest'] = out[root] + (out['neck'] - out[root]) * f; dep['chest'] = (dep[root] + dep['neck']) / 2
    tilt = ang(out['head'] - out['neck']) - ang(R['head'] - R['neck'])
    out['head_top'] = out['head'] + _rot(R['head_top'] - R['head'], tilt); dep['head_top'] = dep['head']
    for sd in ('left', 'right'):
        shin = ang(out[sd + '_ankle'] - out[sd + '_knee']) - ang(R[sd + '_ankle'] - R[sd + '_knee'])
        out[sd + '_foot'] = out[sd + '_ankle'] + _rot(R[sd + '_foot'] - R[sd + '_ankle'], shin * 0.5); dep[sd + '_foot'] = dep[sd + '_ankle']
    fa = ang(out['left_wrist'] - out['left_elbow']) - ang(R['left_wrist'] - R['left_elbow'])
    if sp['f'] == 'sw':
        out['shield'] = out['left_wrist'] + _rot(R['shield'] - R['left_wrist'], fa); dep['shield'] = dep['left_wrist']
    else:   # NE: the shield is slung on the back -> rides the chest
        sp_d = ang(out['neck'] - out[root]) - ang(R['neck'] - R[root])
        out['shield'] = out['chest'] + _rot(R['shield'] - R['chest'], sp_d); dep['shield'] = dep['chest'] - 0.05
    # club
    rfa = ang(out['right_wrist'] - out['right_elbow']) - ang(R['right_wrist'] - R['right_elbow'])
    rest_a = ang(R['club_tip'] - R['club_hilt'])
    a = rest_a + rfa if club is None else math.radians(club)
    L1 = np.linalg.norm(R['club_mid'] - R['club_hilt']); L2 = np.linalg.norm(R['club_tip'] - R['club_mid'])
    out['club_hilt'] = out['right_wrist'] + _rot(R['club_hilt'] - R['right_wrist'], rfa)
    out['club_mid'] = out['club_hilt'] + vec(a, L1 * club_fs); out['club_tip'] = out['club_mid'] + vec(a, L2 * club_fs)
    for j in CLUB: dep[j] = dep['right_wrist']
    res = []
    for name in sp['order']:
        x, y = np.clip(out[name], 1, SZ - 2)
        z = mc.z_index(dep[name], height) if use_mocap_z else sp['Z0'][name]
        if zover and name in zover: z = zover[name]
        res.append({'label': name, 'x': round(float(x) / SZ, 4), 'y': round(float(y) / SZ, 4), 'z_index': int(z)})
    return res, out

# ------------------------------------------------------------------ hand poses (wobble, spin pose)
def hand_Q(sp, lean=0.0, dx=0.0, dy=0.0, sq=1.0, head_tilt=0.0, rw=None, lw=None, knees=0.0, feet=None):
    """rest pose transformed: upper body rotated `lean` deg about the pelvis (+ = toward screen right), translated,
    squashed; head tilted extra; wrists optionally placed relative to their shoulder (rw/lw offsets in px)."""
    S = {k: np.array(v, float) for k, v in sp['S'].items()}; pel = S['pelvis'].copy(); Q = {}
    up = ['NECK', 'RIGHT SHOULDER', 'RIGHT ELBOW', 'RIGHT ARM', 'LEFT SHOULDER', 'LEFT ELBOW', 'LEFT ARM', 'head_c', 'NOSE', 'RIGHT EYE', 'LEFT EYE', 'RIGHT EAR', 'LEFT EAR']
    L = math.radians(lean)
    for k in up:
        p = S[k].copy(); p[1] = pel[1] + (p[1] - pel[1]) * sq
        Q[k] = pel + _rot(p - pel, -L) + [dx, dy]
    ht = math.radians(head_tilt)
    for k in ['head_c', 'NOSE', 'RIGHT EYE', 'LEFT EYE', 'RIGHT EAR', 'LEFT EAR']:
        Q[k] = Q['NECK'] + _rot(Q[k] - Q['NECK'], -ht)
    Q['pelvis'] = pel + [dx, dy]
    for k in ['RIGHT HIP', 'LEFT HIP']: Q[k] = S[k] + [dx, dy]
    for sd, off in (('RIGHT', rw), ('LEFT', lw)):
        if off is not None:
            sh = Q[sd + ' SHOULDER']; wr = sh + np.array(off, float)
            l1 = np.linalg.norm(S[sd + ' ELBOW'] - S[sd + ' SHOULDER']); l2 = np.linalg.norm(S[sd + ' ARM'] - S[sd + ' ELBOW'])
            Q[sd + ' ARM'] = wr; Q[sd + ' ELBOW'] = mc._ik2(sh, wr, l1, l2, (sh + wr) / 2 + [0, 3])
    for sd in ('RIGHT', 'LEFT'):
        a = S[sd + ' LEG'] + (np.array(feet[sd], float) if feet else 0)
        hp = Q[sd + ' HIP']; sg = -1 if (S[sd + ' HIP'][0] < S['pelvis'][0]) else 1
        Q[sd + ' LEG'] = a; Q[sd + ' KNEE'] = (hp + a) / 2 + [sg * knees, 0]
    return {k: (float(v[0]), float(v[1]), 0.0) for k, v in Q.items()}

def arm_override(Q, sp, side, off):
    S = sp['S']; Q = dict(Q); sh = np.array(Q[side + ' SHOULDER'][:2]); wr = sh + np.array(off, float)
    l1 = np.linalg.norm(S[side + ' ELBOW'] - S[side + ' SHOULDER']); l2 = np.linalg.norm(S[side + ' ARM'] - S[side + ' ELBOW'])
    st = max(1.0, np.linalg.norm(wr - sh) / (l1 + l2) * 1.02)
    el = mc._ik2(sh, wr, l1 * st, l2 * st, (sh + wr) / 2 + np.array([-3.0 if side == 'RIGHT' else 3.0, 1.0]))
    dz = Q[side + ' ARM'][2]
    Q[side + ' ARM'] = (float(wr[0]), float(wr[1]), dz); Q[side + ' ELBOW'] = (float(el[0]), float(el[1]), Q[side + ' ELBOW'][2])
    return Q

# ------------------------------------------------------------------ mocap segment
_cache = {}
def mocap_poses(sp, glb, anim, times, o):
    key = (glb, anim)
    if key not in _cache: _cache[key] = gk.load_motion(glb, anim, FPS)
    M = _cache[key]
    mo, meta = mc.coco18(M['P'], M['Rrel'], M['m'], FACING[sp['f']], 32, o.get('keep_travel', 1.0), axes=M['axes'])
    frames = [int(round(t * FPS)) for t in times]; frames = [min(f, len(M['times']) - 1) for f in frames]
    kw = dict(exag=o.get('exag', 1.4), body_exag=o.get('body_exag', 1.2), len3=meta['len3'], feet=o.get('feet', 'free'), face_avoid=True,
              head_r=sp['head_r'], ref=o.get('ref', 0), travel_exag=o.get('travel_exag', 1.0), step_exag=o.get('step_exag', 1.0),
              spine_max=o.get('spine_max'), step_clamp=o.get('step_clamp', 8), line_gain=o.get('line_gain', 0.5), line_max=o.get('line_max', 40),
              head_follow_spine=o.get('head_follow_spine', False))
    if kw['feet'] == 'free': kw['travel_clamp'] = o.get('travel_clamp', 14)
    poses, ks = mc.retarget(mo, frames, sp['S'], **kw)
    return poses, meta['height']

def build(clip, f):
    sp = sprite(f); spec = CLIPS[clip][f] if f in CLIPS[clip] else CLIPS[clip]['*']
    kps, xys, info = [], [], []
    for seg in spec:
        if seg[0] == 'm':
            _, glb, anim, times, o = seg
            poses, H = mocap_poses(sp, glb, anim, times, o)
            clubs = o.get('club', [None] * len(times)); zo = o.get('zover', [None] * len(times))
            if o.get('fit_ramp'):   # keep the head disc / limbs inside the canvas: constant offset needed, ramped in over the segment
                hr = sp['head_r']; need = np.zeros(2)
                for Q in poses:
                    for k, v in Q.items():
                        r = hr if k == 'head_c' else 2.0
                        lo = np.array(v[:2]) - r - 2; hi = np.array(v[:2]) + r + 2 - SZ
                        need = np.maximum(need, -lo) if (lo < 0).any() else need
                        need = np.minimum(need, -hi) if (hi > 0).any() else need
                n = len(poses)
                poses = [{k: (v[0] + need[0] * (i / max(n - 1, 1)) ** 0.7, v[1] + need[1] * (i / max(n - 1, 1)) ** 0.7, v[2]) for k, v in Q.items()} for i, Q in enumerate(poses)]
                print('fit_ramp offset', need)
            rws = o.get('rw', [None] * len(times))
            for i, (Q, t) in enumerate(zip(poses, times)):
                if rws[i] is not None: Q = arm_override(Q, sp, 'RIGHT', rws[i])
                kp, xy = rig_pose(Q, sp, clubs[i], o.get('club_fs', 1.0), zo[i], H, use_mocap_z=not o.get('base_z', False)); kps.append(kp); xys.append(xy)
                info.append(f'{anim} {t:.2f}s')
        else:
            for p in seg[1]:
                p = dict(p); name = p.pop('name'); club = p.pop('club', None); zo = p.pop('zover', None)
                Q = hand_Q(sp, **p); kp, xy = rig_pose(Q, sp, club, 1.0, zo, use_mocap_z=False); kps.append(kp); xys.append(xy)
                info.append('hand ' + name)
    first = [{'label': k['label'], 'x': k['x'], 'y': k['y'], 'z_index': k['z_index']} for k in sp['est']]
    first = sorted(first, key=lambda j: sp['order'].index(j['label']))
    json.dump(dict(rig=sp['rig'], first=first, kp=kps, info=info), open(D + f'skel/send_{clip}_{f}.json', 'w'))
    puppet(sp, kps, info, D + f'work/puppet_{clip}_{f}.png')
    print(clip, f, len(kps), 'frames'); [print(' ', i, s) for i, s in enumerate(info)]

def puppet(sp, kps, info, out, k=3):
    hr = sp['head_r'] * 0.95
    g = Image.new('RGBA', (SZ, SZ), (86, 142, 47, 255)); g.alpha_composite(sp['base'])
    dim = Image.blend(g, Image.new('RGBA', (SZ, SZ), (30, 28, 36, 255)), 0.6).resize((SZ * k, SZ * k), Image.NEAREST)
    cells = []
    for i, kp in enumerate([None] + kps):
        im = dim.copy(); d = ImageDraw.Draw(im)
        if kp is None: kp = sp['est']
        P = {j['label']: (j['x'] * SZ * k, j['y'] * SZ * k, j['z_index']) for j in kp}
        segs = []
        for sd, col in (('left', (90, 160, 255)), ('right', (255, 110, 80))):
            segs += [(sd + '_hip', sd + '_knee', col, 3), (sd + '_knee', sd + '_ankle', col, 3), (sd + '_ankle', sd + '_foot', col, 2),
                     (sd + '_shoulder', sd + '_elbow', col, 3), (sd + '_elbow', sd + '_wrist', col, 3)]
        segs += [(sp['root'], 'neck', (240, 240, 230), 5), ('club_hilt', 'club_tip', (255, 60, 200), 5), ('head', 'head_top', (240, 240, 0), 2)]
        items = [(min(P[a][2], P[b][2]), a, b, c, w) for a, b, c, w in segs]
        items.append((P['head'][2] + 0.4, 'head', None, None, None)); items.append((P['shield'][2] + 0.3, 'shield', 'S', None, None))
        for z, a, b, c, w in sorted(items, key=lambda x: x[0]):
            if b is None:
                hx, hy = P['head'][:2]; r = hr * k; d.ellipse([hx - r, hy - r, hx + r, hy + r], outline=(230, 230, 120), width=2)
            elif b == 'S':
                hx, hy = P['shield'][:2]; r = 4 * k; d.ellipse([hx - r, hy - r, hx + r, hy + r], outline=(200, 200, 200), width=2)
            else: d.line([P[a][:2], P[b][:2]], fill=c, width=w)
        d.text((3, 2), 'base' if i == 0 else f'{i-1} {info[i-1]}', fill=(255, 255, 255))
        cells.append(im)
    cols = 6; rows = (len(cells) + cols - 1) // cols
    S = Image.new('RGB', (cols * SZ * k, rows * SZ * k), (0, 0, 0))
    for i, c in enumerate(cells): S.paste(c, ((i % cols) * SZ * k, (i // cols) * SZ * k))
    S.save(out)

from clips import CLIPS
if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2])
