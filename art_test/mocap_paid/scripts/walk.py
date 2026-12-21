"""Walk without foot slide (HUMAN north-east). Body/arms/sword sway from UAL2 Walk_Fwd_Loop, legs re-solved:
stance ankles follow the exact ground path that cancels the body's on-screen travel, swing ankles lift 2-3 px,
knees by 2-bone IK in 3D (leg plane) and projected through the same 32 deg camera.
python3 -I walk.py  -> skel/walk_keys.json, skel/send_walk.json, work/walk_design.png"""
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paid as P
from paid import np, mc, gk, mp
from PIL import Image, ImageDraw

# ------------------------------------------------------------------ design numbers
SPEED = 24.0            # ground px / s  (1 tile = 24 px per second, "normal")
N = 8                   # frames per cycle (2 steps)
TPF = 2                 # ticks per frame (20 ticks/s) -> cycle 16 ticks = 0.8 s
CYCLE = N * TPF / P.TPS                                   # 0.8 s
STANCE = 5              # frames a foot is planted (frames k..k+4 incl. both double-support frames) -> duty 5/8
DT = TPF / P.TPS                                          # 0.1 s per frame
BODY_G = SPEED * DT                                       # 2.4 ground px per frame
REACH = BODY_G * (STANCE - 1) / 2                         # stance ankle goes +4.8 .. -4.8 ground px around the hip
STEP = SPEED * CYCLE / 2                                  # 9.6 ground px between footprints
BOB = [2, 1, 0, 1, 2, 1, 0, 1]                            # pelvis down (screen px): low at double support
FACING = 'north-east'
FU, LU = P.ground_to_screen(FACING); UU = P.UP            # screen px per world px: forward, left, up
V_FRAME = FU * BODY_G                                     # body travel on screen per frame

def to3(e, dx):
    """screen delta e (from hip) with known forward component dx -> (dx, dl, dz) world px."""
    dl = dx - e[0] / FU[0]
    dz = (e[1] - FU[1] * dx - LU[1] * dl) / UU[1]
    return np.array([dx, dl, dz])
def to2(v): return v[0] * FU + v[1] * LU + v[2] * UU

def ik3(d, l1, l2):
    """knee offset from hip for hip->ankle vector d (3D), bending forward (+x). returns knee vec, stretch factor."""
    D = float(np.linalg.norm(d)); st = 1.0
    if D > (l1 + l2) * 0.999: st = D / ((l1 + l2) * 0.999); l1 *= st; l2 *= st
    x = (l1 * l1 - l2 * l2 + D * D) / (2 * D); h = math.sqrt(max(l1 * l1 - x * x, 0))
    u = d / D; f = np.array([1.0, 0, 0]); n = f - u * (f @ u); n /= max(np.linalg.norm(n), 1e-9)
    return u * x + n * h, st

def foot_plan(side):
    """per frame: (forward ground offset of the ankle from its rest spot, planted?). Left contacts at frame 0, right at 4."""
    k0 = 0 if side == 'LEFT' else N // 2
    out = []
    for i in range(N):
        j = (i - k0) % N
        if j < STANCE: out.append((REACH - BODY_G * j, True))
        else:  # swing: -REACH -> +REACH relative to the hip over N-STANCE+1 intervals
            a = (j - (STANCE - 1)) / (N - STANCE + 1); out.append((-REACH + 2 * REACH * a, False))
    return out

CFGS = {
 'walk':  dict(sprite='hum', facing='north-east', anim='Walk_Fwd_Loop', speed=24.0, tpf=2, wside='r', fw_mix=0.25, z_from='send_walk.json', exag=1.5, body_exag=1.3),
 'zwalk': dict(sprite='sk', facing='south-west', anim='Zombie_Walk_Fwd_Loop', speed=12.0, tpf=3, wside='l', fw_mix=1.5, z_from='send_zwalk.json', exag=1.4, body_exag=1.1),
}
def setup(name):
    global SPEED, TPF, CYCLE, DT, BODY_G, REACH, STEP, FACING, FU, LU, V_FRAME
    c = CFGS[name]; SPEED = c['speed']; TPF = c['tpf']; FACING = c['facing']
    CYCLE = N * TPF / P.TPS; DT = TPF / P.TPS; BODY_G = SPEED * DT; REACH = BODY_G * (STANCE - 1) / 2; STEP = SPEED * CYCLE / 2
    FU, LU = P.ground_to_screen(FACING); V_FRAME = FU * BODY_G
    return c

def build(name='walk'):
    c = setup(name)
    sp = mp.sprite(c['sprite']); S = sp['S']
    base = Image.open(sp['base']).convert('RGBA'); bb = base.getbbox(); head_r = (S['NECK'][1] - bb[1]) / 2.0; sp['head_r'] = head_r
    M = P.load([c['anim']])
    wp, wdir3 = gk.weapon_points(M['g'], M['P'], c['wside'], fw_mix=c['fw_mix'])
    mo, meta = mc.coco18(M['P'], M['Rrel'], M['m'], FACING, P.PITCH, 0.0, extra=wp, axes=M['axes'])
    F = len(M['times']); L = F - 1                          # loop length (last frame == first)
    Fv = M['axes'][1]; Uv = M['axes'][0]; m = M['m']
    fwdL = (M['P'][:L, m['LEFT LEG']] - M['P'][:L, m['pelvis']]) @ Fv
    tL = int(np.argmax(fwdL))                               # left heel strike (foot furthest forward)
    keys = [(tL + int(round(i * L / N))) % L for i in range(N)]
    hL = M['P'][:L, m['LEFT LEG']] @ Uv; hR = M['P'][:L, m['RIGHT LEG']] @ Uv
    poses, ks = mc.retarget(mo, list(range(F)), S, exag=c['exag'], body_exag=c['body_exag'], len3=meta['len3'], feet='walk', face_avoid=True,
                            head_r=head_r, ref=0, leg_ref=list(range(L)), leg_exag=1.0, pelvis_ref=list(range(L)))
    wd = mc.project_dir(wdir3, meta['up'], meta['forward'], meta['left'], FACING, P.PITCH)
    # rest leg geometry (3D, rest legs have no forward component)
    leg = {}
    for sd in ('LEFT', 'RIGHT'):
        h, k, a = S[sd + ' HIP'], S[sd + ' KNEE'], S[sd + ' LEG']
        leg[sd] = dict(l1=float(np.linalg.norm(to3(k - h, 0))), l2=float(np.linalg.norm(to3(a - k, 0))), ank=a.copy())
    plans = {sd: foot_plan(sd) for sd in ('LEFT', 'RIGHT')}
    lift_src = {'LEFT': (hL - hL.min()) / (hL.max() - hL.min()), 'RIGHT': (hR - hR.min()) / (hR.max() - hR.min())}
    first_z = {j['label']: j['z_index'] for j in json.load(open(mp.D + 'skel/' + c['z_from']))['first']}
    out, design, stretch = [], [], []
    for i, t in enumerate(keys):
        Q = {k: np.array(v[:2], float) for k, v in poses[t].items()}; dep = {k: v[2] for k, v in poses[t].items()}
        dy = BOB[i] - (Q['pelvis'][1] - S['pelvis'][1])
        for k in Q:
            if k not in ('LEFT KNEE', 'LEFT LEG', 'RIGHT KNEE', 'RIGHT LEG'): Q[k] = Q[k] + [0, dy]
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
        v = wd[t, :2]; n = float(np.linalg.norm(v)); wdir = (v / max(n, 1e-6), float(np.clip(n / 0.85, 0.45, 1.1)))
        wdep = float(mo['w_mid'][t, 2] - mo['pelvis'][t, 2])
        Qd = {k: (float(Q[k][0]), float(Q[k][1]), dep.get(k, 0.0)) for k in Q}
        kp, xy = mp.rig_pose(Qd, sp, wdir, wdep, meta['height'], None)
        kp = [dict(j, z_index=first_z[j['label']]) if any(w in j['label'] for w in ('hip', 'knee', 'ankle', 'foot')) else j for j in kp]
        out.append(P.weapon_z_fix(kp, sp))
    # ---- slip of the sent skeletons: ankle world position = sprite ankle + body travel
    slip = {}
    for sd, lab in (('LEFT', 'left_ankle'), ('RIGHT', 'right_ankle')):
        W = [P.kp_xy(out[i])[lab] + V_FRAME * i for i in range(N)] + [P.kp_xy(out[0])[lab] + V_FRAME * N]
        pl = [p for p, _ in plans[sd]]
        st_idx = [i for i in range(N) if plans[sd][i][1]]
        # consecutive planted frames (cyclic)
        steps = []
        for i in range(N):
            j = i + 1
            if plans[sd][i][1] and plans[sd][j % N][1]: steps.append(float(np.linalg.norm(W[j] - W[i])))
        slip[sd] = dict(per_frame=[round(x, 3) for x in steps], max=round(max(steps), 3))
    info = dict(name=name, sprite=c['sprite'], anim=c['anim'], glb='UAL2.glb', facing=FACING, speed_ground_px_s=SPEED, cycle_s=CYCLE, frames=N, ticks_per_frame=TPF,
                cycle_ticks=N * TPF, body_ground_px_per_frame=BODY_G, body_screen_px_per_frame=V_FRAME.round(3).tolist(),
                screen_dir=FU.tolist(), stance_frames=STANCE, duty=STANCE / N, stance_reach=REACH, step_len=STEP, stride=2 * STEP,
                cadence_steps_s=2 / CYCLE, bob=BOB, mocap_keys=keys, mocap_times=[round(float(M['times'][k]), 3) for k in keys],
                left_strike_src=tL, design=design, sent_slip=slip, max_stretch=round(max(stretch), 3), leg=leg and {k: dict(l1=round(v['l1'], 2), l2=round(v['l2'], 2)) for k, v in leg.items()},
                head_r=head_r, keypoints=out)
    json.dump(info, open(P.D + f'skel/{name}_keys.json', 'w'), ensure_ascii=False)
    z0 = {j['label']: j['z_index'] for j in json.load(open(mp.D + 'skel/' + c['z_from']))['first']}
    json.dump(dict(rig=sp['rig'], first=P.weapon_z_fix(P.first_frame(sp, z0), sp), kp=[P.to_json_frame(k) for k in out]),
              open(P.D + f'skel/send_{name}.json', 'w'))
    # ---- debug render: each frame's rig at x4 over the dimmed base, world ground mark of each stance foot
    k = 4; cells = []
    g = Image.new('RGBA', (96, 96), (86, 142, 47, 255)); g.alpha_composite(base); dim = Image.blend(g, Image.new('RGBA', (96, 96), (30, 28, 36, 255)), 0.6)
    marks = {}
    for sd, lab in (('LEFT', 'left_ankle'), ('RIGHT', 'right_ankle')):
        for i in range(N):
            if plans[sd][i][1] and plans[sd][(i - 1) % N][1] is False: marks[sd] = P.kp_xy(out[i])[lab] + V_FRAME * i
    for i in range(N):
        im = dim.resize((96 * k, 96 * k), Image.NEAREST); d = ImageDraw.Draw(im); X = P.kp_xy(out[i])
        for r in sp['rig']:
            if r['parent']:
                c = (255, 80, 200) if ('sword' in r['name'] or 'cleaver' in r['name']) else (255, 96, 72) if 'right' in r['name'] else (90, 180, 255) if 'left' in r['name'] else (240, 240, 230)
                d.line([tuple(X[r['parent']] * k), tuple(X[r['name']] * k)], fill=c, width=3)
        for sd, c in (('LEFT', (90, 180, 255)), ('RIGHT', (255, 96, 72))):
            mk = marks[sd] - V_FRAME * i; d.rectangle([mk[0] * k - 5, mk[1] * k - 1, mk[0] * k + 5, mk[1] * k + 1], outline=(255, 255, 0))
        d.text((4, 4), f'{i} t{keys[i]} bob{BOB[i]}', fill=(255, 255, 255))
        cells.append(im.crop((16 * k, 24 * k, 80 * k, 92 * k)))
    W_, H_ = cells[0].size; sh = Image.new('RGB', (W_ * 4, H_ * 2))
    for i, c in enumerate(cells): sh.paste(c, ((i % 4) * W_, (i // 4) * H_))
    sh.save(P.D + f'work/{name}_design.png')
    print('keys', keys, 'tL', tL, 'max stretch', info['max_stretch'], 'slip', json.dumps(slip))
    print('legs', info['leg'], 'V_FRAME', V_FRAME, 'REACH', REACH, 'STEP', STEP)
    return info

if __name__ == '__main__':
    for n in (sys.argv[1:] or ['walk']): build(n)
