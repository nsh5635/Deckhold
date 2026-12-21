"""Goblin warrior walk (jog) without foot slide, standard method of art_test/mocap_paid/scripts/walk.py:
speed chosen first, stance ankles from the ground-path formula, swing ankles lifted 2-3 px, knees by 3D 2-bone IK,
upper body / arm swing / cadence from UAL1 Jog_Fwd_Loop. Club held up and out (hand angle), shield in the rig.
python3 -I gwalk.py sw|ne   -> skel/walk_<f>_keys.json, skel/send_walk_<f>.json, work/walk_<f>_design.png
Imports: goblin gob_poses.py (defs only, no work on import), mocap_glb mocap_core / glb_to_keypoints (defs only)."""
import sys, os, json, math
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.dirname(HERE) + '/'
GOB = '/home/claude/deckhold/art_src/units/goblin_warrior/'
sys.path.insert(0, GOB + 'scripts'); sys.path.insert(1, '/home/claude/deckhold/art_test/mocap_glb/scripts')
import numpy as np
from PIL import Image, ImageDraw
import mocap_core as mc, glb_to_keypoints as gk
import gob_poses as gp

SZ = 96; TPS = 20; FPS = 60; PITCH = 32.0
S32, C32 = math.sin(math.radians(PITCH)), math.cos(math.radians(PITCH))
UAL1 = GOB + 'input/UAL1_Standard.glb'
ANIM = 'Jog_Fwd_Loop'
SPEED = 30.0; N = 8; TPF = 2; STANCE = 3           # jog: 3 of 8 frames planted (+ flight frames), measured duty below
BOB = [1, 2, 1, 0, 1, 2, 1, 0]                      # pelvis down px: lowest mid-stance, highest in flight
DT = TPF / TPS; BODY_G = SPEED * DT; REACH = BODY_G * (STANCE - 1) / 2; CYCLE = N * DT; STEP = SPEED * CYCLE / 2
FACING = {'sw': 'south-west', 'ne': 'north-east'}
UP = np.array([0.0, -C32])

def ground_to_screen(facing):
    fx, fy, lx, ly = mc.facing_vectors(facing)
    return np.array([fx, fy * S32]), np.array([lx, ly * S32])

# club held up and out, away from the legs (screen deg: 0 down, 90 right, 180 up, -90 left); right wrist offset from shoulder
CLUB = {'sw': dict(rw=(-7, -2), club=-140, sway=8), 'ne': dict(rw=(7, -2), club=140, sway=8)}

def foot_plan(side):
    k0 = 0 if side == 'LEFT' else N // 2; out = []
    for i in range(N):
        j = (i - k0) % N
        if j < STANCE: out.append((REACH - BODY_G * j, True))
        else:
            a = (j - (STANCE - 1)) / (N - STANCE + 1); out.append((-REACH + 2 * REACH * a, False))
    return out

def ik3(d, l1, l2):
    D_ = float(np.linalg.norm(d)); st = 1.0
    if D_ > (l1 + l2) * 0.999: st = D_ / ((l1 + l2) * 0.999); l1 *= st; l2 *= st
    x = (l1 * l1 - l2 * l2 + D_ * D_) / (2 * D_); h = math.sqrt(max(l1 * l1 - x * x, 0))
    u = d / D_; f = np.array([1.0, 0, 0]); n = f - u * (f @ u); n /= max(np.linalg.norm(n), 1e-9)
    return u * x + n * h, st

def build(f):
    FU, LU = ground_to_screen(FACING[f]); V_FRAME = FU * BODY_G
    def to3(e, dx):
        dl = dx - e[0] / FU[0]
        dz = (e[1] - FU[1] * dx - LU[1] * dl) / UP[1]
        return np.array([dx, dl, dz])
    def to2(v): return v[0] * FU + v[1] * LU + v[2] * UP
    sp = gp.sprite(f); S = sp['S']
    M = gk.load_motion(UAL1, ANIM, FPS)
    mo, meta = mc.coco18(M['P'], M['Rrel'], M['m'], FACING[f], PITCH, 0.0, axes=M['axes'])
    F = len(M['times']); L = F - 1
    Fv = M['axes'][1]; Uv = M['axes'][0]; m = M['m']
    fwdL = (M['P'][:L, m['LEFT LEG']] - M['P'][:L, m['pelvis']]) @ Fv
    tL = int(np.argmax(fwdL))
    keys = [(tL + int(round(i * L / N))) % L for i in range(N)]
    hL = M['P'][:L, m['LEFT LEG']] @ Uv; hR = M['P'][:L, m['RIGHT LEG']] @ Uv
    # measured duty of the mocap (foot within 15% of its height range above its lowest point)
    duty = {sd: float(np.mean((h - h.min()) < 0.15 * (h.max() - h.min()))) for sd, h in (('L', hL), ('R', hR))}
    poses, ks = mc.retarget(mo, list(range(F)), S, exag=1.0, body_exag=1.0, spine_max=12, len3=meta['len3'], feet='walk', face_avoid=True,
                            head_r=sp['head_r'], ref=0, leg_ref=list(range(L)), leg_exag=1.0, pelvis_ref=list(range(L)))
    leg = {}
    for sd in ('LEFT', 'RIGHT'):
        h, k, a = S[sd + ' HIP'], S[sd + ' KNEE'], S[sd + ' LEG']
        leg[sd] = dict(l1=float(np.linalg.norm(to3(k - h, 0))), l2=float(np.linalg.norm(to3(a - k, 0))), ank=a.copy())
    plans = {sd: foot_plan(sd) for sd in ('LEFT', 'RIGHT')}
    lift_src = {'LEFT': (hL - hL.min()) / (hL.max() - hL.min()), 'RIGHT': (hR - hR.min()) / (hR.max() - hR.min())}
    cc = CLUB[f]; out, design, stretch, xys = [], [], [], []
    for i, t in enumerate(keys):
        Q = {k: np.array(v[:2], float) for k, v in poses[t].items()}; dep = {k: v[2] for k, v in poses[t].items()}
        dy = BOB[i] - (Q['pelvis'][1] - S['pelvis'][1])
        for k in Q:
            if k not in ('LEFT KNEE', 'LEFT LEG', 'RIGHT KNEE', 'RIGHT LEG'): Q[k] = Q[k] + [0, dy]
        # upper body: base pose + bob + forward lean (3 px at the head, along the facing), mocap sway kept but clamped to +-1.5 px
        pel = S['pelvis'] + [0, BOB[i]]
        for k in ('NECK', 'head_c', 'NOSE', 'RIGHT EYE', 'LEFT EYE', 'RIGHT EAR', 'LEFT EAR', 'RIGHT SHOULDER', 'LEFT SHOULDER'):
            if k not in Q: continue
            h_ = (S['pelvis'][1] - S[k][1]) / max(S['pelvis'][1] - S['head_c'][1], 1)
            want = S[k] + [0, BOB[i]] + FU / np.linalg.norm(FU) * 3.0 * h_
            lim = 1.0 if 'SHOULDER' in k else 1.5
            Q[k] = want + np.clip(Q[k] - want, -lim, lim)
        rec = {}
        for sd in ('LEFT', 'RIGHT'):
            s, planted = plans[sd][i]
            lift = 0.0 if planted else float(np.clip(3 * lift_src[sd][t], 2, 3))
            A = leg[sd]['ank'] + FU * s + np.array([0, -lift])
            Hs = Q[sd + ' HIP']; d3 = to3(A - Hs, s)
            kv, st = ik3(d3, leg[sd]['l1'], leg[sd]['l2'])
            Q[sd + ' LEG'] = A; Q[sd + ' KNEE'] = Hs + to2(kv); stretch.append(st)
            rec[sd] = dict(s=round(s, 2), planted=planted, lift=round(lift, 2), ankle=A.round(3).tolist(), stretch=round(st, 3))
        design.append(rec)
        Qd = {k: (float(Q[k][0]), float(Q[k][1]), dep.get(k, 0.0)) for k in Q}
        # club arm: wrist held up/out by the shoulder, small counter-sway with the step
        ph = math.sin(2 * math.pi * i / N)
        rw = (cc['rw'][0], cc['rw'][1] + round(ph * 1.0, 2))
        Qd = gp.arm_override(Qd, sp, 'RIGHT', rw)
        lw0 = S['LEFT ARM'] - S['LEFT SHOULDER']                     # shield arm: base pose + small counter-swing
        Qd = gp.arm_override(Qd, sp, 'LEFT', (lw0[0] - FU[0] / abs(FU[0]) * 1.5 * ph, lw0[1]))
        club = cc['club'] + cc['sway'] * ph
        kp, xy = gp.rig_pose(Qd, sp, club, 1.0, None, meta['height'], use_mocap_z=False)
        # feet: rigid offset from the ankle (gob_poses turns the foot with the shin, which would slide a planted sole)
        R = sp['R']
        for j in kp:
            for sd in ('left', 'right'):
                if j['label'] == sd + '_foot':
                    fp = np.clip(xy[sd + '_ankle'] + (R[sd + '_foot'] - R[sd + '_ankle']), 1, SZ - 2)
                    j['x'] = round(float(fp[0]) / SZ, 4); j['y'] = round(float(fp[1]) / SZ, 4)
        out.append(kp); xys.append(xy)
    slip = {}
    for sd, lab in (('LEFT', 'left_ankle'), ('RIGHT', 'right_ankle')):
        W = [kxy(out[i])[lab] + V_FRAME * i for i in range(N)] + [kxy(out[0])[lab] + V_FRAME * N]
        steps = [float(np.linalg.norm(W[i + 1] - W[i])) for i in range(N) if plans[sd][i][1] and plans[sd][(i + 1) % N][1]]
        slip[sd] = dict(per_frame=[round(x, 3) for x in steps], max=round(max(steps), 3))
    lmean = np.mean([leg[s]['l1'] + leg[s]['l2'] for s in leg])
    info = dict(unit='goblin_warrior', anim=ANIM, glb='UAL1_Standard.glb', facing=FACING[f], speed_ground_px_s=SPEED, cycle_s=CYCLE, frames=N,
                ticks_per_frame=TPF, cycle_ticks=N * TPF, body_ground_px_per_frame=BODY_G, body_screen_px_per_frame=V_FRAME.round(3).tolist(),
                stance_frames=STANCE, duty=STANCE / N, mocap_duty=duty, stance_reach=REACH, step_len=STEP, cadence_steps_s=2 / CYCLE, bob=BOB,
                mocap_keys=keys, mocap_times=[round(float(M['times'][k]), 3) for k in keys], mocap_cycle_s=round(float(M['times'][L]), 3),
                leg={k: dict(l1=round(v['l1'], 2), l2=round(v['l2'], 2)) for k, v in leg.items()}, leg_world=round(float(lmean), 2),
                reach_angle_deg=round(math.degrees(math.asin(min(1, REACH / lmean))), 1),
                max_honest_reach_25deg=round(lmean * math.sin(math.radians(25)), 2),
                design=design, sent_slip=slip, max_stretch=round(max(stretch), 3), keypoints=out, club=cc)
    json.dump(info, open(D + f'skel/walk_{f}_keys.json', 'w'), ensure_ascii=False)
    first = sorted([{'label': k['label'], 'x': k['x'], 'y': k['y'], 'z_index': k['z_index']} for k in sp['est']], key=lambda j: sp['order'].index(j['label']))
    json.dump(dict(rig=sp['rig'], first=first, kp=out), open(D + f'skel/send_walk_{f}.json', 'w'))
    gp.puppet(sp, out, [f'f{i} {"L" if plans["LEFT"][i][1] else "-"}{"R" if plans["RIGHT"][i][1] else "-"} bob{BOB[i]}' for i in range(N)], D + f'work/walk_{f}_puppet.png')
    print(f, 'keys', keys, 'mocap duty', duty, 'legs', info['leg'], 'leg_world', info['leg_world'], 'reach', REACH, 'angle', info['reach_angle_deg'],
          'max honest reach', info['max_honest_reach_25deg'], 'stretch', info['max_stretch'], 'slip', json.dumps(slip))

def kxy(kp): return {j['label']: np.array([j['x'] * SZ, j['y'] * SZ]) for j in kp}

if __name__ == '__main__':
    for f in sys.argv[1:]: build(f)
