"""Swordsman (human, sword rig 22 joints) reaction clips: mocap -> custom-rig keypoints to send + puppet preview.
Same method as the goblin (art_src/units/goblin_warrior/scripts/gob_poses.py: shared mocap_core.retarget, base draw order,
fit_ramp), with the human rig of art_test/mocap_glb (rig_hum/est_hum, base hum_ne.png). The sword stays in the rig and
turns rigidly with the right forearm.
python3 -I sw_poses.py hitknock|death ne  -> skel/send_<clip>_<f>.json, work/puppet_<clip>_<f>.png"""
import sys, os, json, math
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.dirname(HERE) + '/'
GOB = '/home/claude/deckhold/art_src/units/goblin_warrior/'
sys.path.insert(0, GOB + 'scripts'); sys.path.insert(1, '/home/claude/deckhold/art_test/mocap_glb/scripts')
import numpy as np
from PIL import Image, ImageDraw
import mocap_core as mc
import gob_poses as gp            # defs only (mocap_poses, _rot, ang)

SZ = 96
MG = '/home/claude/deckhold/art_test/mocap_glb/'
UAL1, UAL2 = GOB + 'input/UAL1_Standard.glb', GOB + 'input/UAL2.glb'
MAP = {'NECK': 'neck', 'RIGHT SHOULDER': 'right_shoulder', 'RIGHT ELBOW': 'right_elbow', 'RIGHT ARM': 'right_wrist',
       'LEFT SHOULDER': 'left_shoulder', 'LEFT ELBOW': 'left_elbow', 'LEFT ARM': 'left_wrist',
       'RIGHT HIP': 'right_hip', 'RIGHT KNEE': 'right_knee', 'RIGHT LEG': 'right_ankle',
       'LEFT HIP': 'left_hip', 'LEFT KNEE': 'left_knee', 'LEFT LEG': 'left_ankle', 'pelvis': 'pelvis', 'head_c': 'head'}
SWORD = ['sword_hilt', 'sword_mid', 'sword_tip']
SW_MAX = 40.0      # the blade turns with the forearm, at most +-40 deg from the base angle (keeps it off the head)

def sprite(f):
    if f == 'ne':
        rig = json.load(open(MG + 'skel/rig_hum.json')); est = json.load(open(MG + 'skel/est_hum.json')); base = MG + 'base/hum_ne.png'
    else:
        rig = json.load(open(D + 'skel/rig_sw.json')); est = json.load(open(D + 'skel/est_sw.json')); base = D + 'base/sw.png'
    R = {k['label']: np.array((k['x'] * SZ, k['y'] * SZ)) for k in est}; Z0 = {k['label']: k['z_index'] for k in est}
    S = {k: R[v] for k, v in MAP.items()}; h = R['head']
    if f == 'ne': S.update({'NOSE': h + [5, 1], 'RIGHT EYE': h + [5, -1], 'LEFT EYE': h + [1, -3], 'RIGHT EAR': h + [3, 2], 'LEFT EAR': h + [-6, -1]})
    else: S.update({'NOSE': h + [-3, 3], 'RIGHT EYE': h + [-6, 0], 'LEFT EYE': h + [2, 0], 'RIGHT EAR': h + [-10, -1], 'LEFT EAR': h + [8, -2]})
    im = Image.open(base).convert('RGBA'); bb = im.getbbox()
    head_r = (R['neck'][1] - bb[1]) / 2.0
    return dict(f=f, R=R, Z0=Z0, S=S, rig=rig, est=est, root='pelvis', order=[r['name'] for r in rig], base=im, head_r=head_r)

def rig_pose(Q, sp, zover=None):
    R = sp['R']; out = {}
    for k, v in MAP.items(): out[v] = np.array(Q[k][:2], float)
    f = np.linalg.norm(R['chest'] - R['pelvis']) / np.linalg.norm(R['neck'] - R['pelvis'])
    out['chest'] = out['pelvis'] + (out['neck'] - out['pelvis']) * f
    tilt = gp.ang(out['head'] - out['neck']) - gp.ang(R['head'] - R['neck'])
    for j in ('crest_tip', 'head_top'):
        if j in R: out[j] = out['head'] + gp._rot(R[j] - R['head'], tilt)
    for sd in ('left', 'right'):
        shin = gp.ang(out[sd + '_ankle'] - out[sd + '_knee']) - gp.ang(R[sd + '_ankle'] - R[sd + '_knee'])
        for j in (sd + '_foot_tip', sd + '_foot'):
            if j in R: out[j] = out[sd + '_ankle'] + gp._rot(R[j] - R[sd + '_ankle'], shin)
    rfa = gp.ang(out['right_wrist'] - out['right_elbow']) - gp.ang(R['right_wrist'] - R['right_elbow'])
    rfa = float(np.clip((rfa + math.pi) % (2 * math.pi) - math.pi, -math.radians(SW_MAX), math.radians(SW_MAX)))
    for j in SWORD: out[j] = out['right_wrist'] + gp._rot(R[j] - R['right_wrist'], rfa)
    res = []
    for name in sp['order']:
        x, y = np.clip(out[name], 1, SZ - 2); z = sp['Z0'][name]
        if zover and name in zover: z = zover[name]
        res.append({'label': name, 'x': round(float(x) / SZ, 4), 'y': round(float(y) / SZ, 4), 'z_index': int(z)})
    return res, out

UPPER = ['NECK', 'RIGHT SHOULDER', 'RIGHT ELBOW', 'RIGHT ARM', 'LEFT SHOULDER', 'LEFT ELBOW', 'LEFT ARM', 'head_c', 'NOSE', 'RIGHT EYE', 'LEFT EYE', 'RIGHT EAR', 'LEFT EAR']
def lean(Q, deg, head_extra=0.0):
    """extra recoil: rotate the upper body about the pelvis by deg (screen, + = clockwise = top to the right)."""
    pel = np.array(Q['pelvis'][:2]); a = math.radians(deg); Q = dict(Q)
    for k in UPPER:
        p = pel + gp._rot(np.array(Q[k][:2]) - pel, -a); Q[k] = (float(p[0]), float(p[1]), Q[k][2])
    if head_extra:
        nk = np.array(Q['NECK'][:2]); b = math.radians(head_extra)
        for k in ['head_c', 'NOSE', 'RIGHT EYE', 'LEFT EYE', 'RIGHT EAR', 'LEFT EAR']:
            p = nk + gp._rot(np.array(Q[k][:2]) - nk, -b); Q[k] = (float(p[0]), float(p[1]), Q[k][2])
    return Q

def fit(poses, hr):
    need = np.zeros(2)
    for Q in poses:
        for k, v in Q.items():
            r = hr if k == 'head_c' else 2.0
            lo = np.array(v[:2]) - r - 2; hi = np.array(v[:2]) + r + 2 - SZ
            need = np.maximum(need, -lo) if (lo < 0).any() else need
            need = np.minimum(need, -hi) if (hi > 0).any() else need
    n = len(poses)
    return [{k: (v[0] + need[0] * (i / max(n - 1, 1)) ** 0.7, v[1] + need[1] * (i / max(n - 1, 1)) ** 0.7, v[2]) for k, v in Q.items()} for i, Q in enumerate(poses)], need

HIT_T = [0.04, 0.09, 0.15, 0.24, 0.33]
KB_T = [0.06, 0.12, 0.18, 0.24, 0.30, 0.40, 0.55, 0.75]
DEATH_T = [0.0, 0.3, 0.5, 0.7, 0.85, 1.0, 1.15, 1.35]
CLIPS = {
 'hit2': [('m', UAL1, 'Hit_Chest', HIT_T, dict(feet='pin', keep_travel=1.0, exag=1.4, body_exag=1.2, spine_max=30,
            shift=[(0, 0), (-3, 2), (-3, 2), (-1, 1), (0, 0)], lean=[-10, -38, -30, -14, -4], head=[-8, -20, -14, -6, -2]))],
 'hitknock': [('m', UAL1, 'Hit_Chest', HIT_T, dict(feet='pin', keep_travel=1.0, exag=1.4, body_exag=1.2, spine_max=30, lean=[-8, -24, -18, -10, -4], head=[-6, -14, -10, -5, -2])),
              ('m', UAL2, 'Hit_Knockback', KB_T, dict(feet='free', keep_travel=1.0, exag=1.4, body_exag=1.0, line_gain=0.6, line_max=50, head_follow_spine=True, travel_clamp=16, fit=True))],
 'death': [('m', UAL1, 'Death01', DEATH_T, dict(feet='free', keep_travel=1.0, exag=1.4, body_exag=1.1, head_follow_spine=True, travel_clamp=16, fit=True))],
}
OVR = json.load(open(D + 'scripts/lean.json')) if os.path.exists(D + 'scripts/lean.json') else {}

def build(clip, f):
    sp = sprite(f); kps, xys, info = [], [], []
    for si, seg in enumerate(CLIPS[clip]):
        _, glb, anim, times, o = seg
        o = dict(o, **OVR.get(f'{clip}_{f}_{si}', {}))
        poses, H = gp.mocap_poses(sp, glb, anim, times, o)
        if 'shift' in o:   # pelvis + upper body pushed back (feet stay planted, knees re-solved by the midpoint rule)
            new = []
            for i, Q in enumerate(poses):
                dx, dy = o['shift'][i]; Q = dict(Q)
                for k in UPPER + ['pelvis', 'RIGHT HIP', 'LEFT HIP']: Q[k] = (Q[k][0] + dx, Q[k][1] + dy, Q[k][2])
                for sd in ('RIGHT', 'LEFT'):
                    h, a = np.array(Q[sd + ' HIP'][:2]), np.array(Q[sd + ' LEG'][:2]); kn = (h + a) / 2 + [1.5 * abs(dx) * (1 if sd == 'RIGHT' else -1) * 0 + 1.0 * abs(dx), 0]
                    Q[sd + ' KNEE'] = (float(kn[0]), float(kn[1]), Q[sd + ' KNEE'][2])
                new.append(Q)
            poses = new
        if 'lean' in o: poses = [lean(Q, o['lean'][i], o['head'][i]) for i, Q in enumerate(poses)]
        if o.get('fit'): poses, need = fit(poses, sp['head_r']); print('fit offset', need)
        for Q, t in zip(poses, times):
            kp, xy = rig_pose(Q, sp); kps.append(kp); xys.append(xy); info.append(f'{anim} {t:.2f}s')
    first = sorted([{'label': k['label'], 'x': k['x'], 'y': k['y'], 'z_index': k['z_index']} for k in sp['est']], key=lambda j: sp['order'].index(j['label']))
    json.dump(dict(rig=sp['rig'], first=first, kp=kps, info=info), open(D + f'skel/send_{clip}_{f}.json', 'w'))
    puppet(sp, kps, info, D + f'work/puppet_{clip}_{f}.png')
    for i, x in enumerate(xys): print(i, info[i], 'head', x['head'].round(1), 'pelvis', x['pelvis'].round(1))

def puppet(sp, kps, info, out, k=3):
    hr = sp['head_r'] * 0.95
    g = Image.new('RGBA', (SZ, SZ), (86, 142, 47, 255)); g.alpha_composite(sp['base'])
    dim = Image.blend(g, Image.new('RGBA', (SZ, SZ), (30, 28, 36, 255)), 0.6).resize((SZ * k, SZ * k), Image.NEAREST)
    cells = []
    for i, kp in enumerate([None] + kps):
        im = dim.copy(); d = ImageDraw.Draw(im)
        if kp is None: kp = sp['est']
        P = {j['label']: (j['x'] * SZ * k, j['y'] * SZ * k) for j in kp}
        for sd, col in (('left', (90, 160, 255)), ('right', (255, 110, 80))):
            for a, b in ((sd + '_hip', sd + '_knee'), (sd + '_knee', sd + '_ankle'), (sd + '_shoulder', sd + '_elbow'), (sd + '_elbow', sd + '_wrist')):
                d.line([P[a], P[b]], fill=col, width=3)
        d.line([P['pelvis'], P['neck']], fill=(240, 240, 230), width=5)
        d.line([P['sword_hilt'], P['sword_tip']], fill=(255, 60, 200), width=4)
        hx, hy = P['head']; r = hr * k; d.ellipse([hx - r, hy - r, hx + r, hy + r], outline=(230, 230, 120), width=2)
        d.text((3, 2), 'base' if i == 0 else f'{i-1} {info[i-1]}', fill=(255, 255, 255))
        cells.append(im)
    cols = 7; rows = (len(cells) + cols - 1) // cols
    S = Image.new('RGB', (cols * SZ * k, rows * SZ * k), (0, 0, 0))
    for i, c in enumerate(cells): S.paste(c, ((i % cols) * SZ * k, (i // cols) * SZ * k))
    S.save(out)

if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2])
