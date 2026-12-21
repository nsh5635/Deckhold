"""GLB combat motion -> key frames -> sprite custom-rig keypoints (+ debug renders). No generations here.
python3 -I make_poses.py walk|combo|zwalk|knock [--exag X]"""
import sys, os, json, math, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
import mocap_core as mc, glb_to_keypoints as gk

D = '/home/claude/deckhold/art_test/mocap_glb/'
SZ = 96; FPS = 60
UAL1, UAL2 = D + 'input/UAL1_Standard.glb', D + 'input/UAL2_Standard.glb'
MOTIONS = {
    # loop: 8 frames evenly over one full cycle (frame 8 == frame 0)
    'walk':  dict(glb=UAL1, anim='Walk_Loop', sprite='hum', facing='north-east', loop=8, feet='walk',
                  exag=1.5, body_exag=1.3, leg_exag=1.4, wside='r'),
    'combo': dict(glb=UAL2, anim='Sword_Regular_Combo', sprite='hum', facing='north-east', window=(0.30, 2.30), keys=13,
                  feet='pin', keep_travel=1.0, exag=1.5, body_exag=1.3, travel_exag=1.0, step_exag=1.0, step_clamp=8, spine_max=40, line_gain=0.5, line_max=40, wside='r', hits=True),
    'zwalk': dict(glb=UAL2, anim='Zombie_Walk_Fwd_Loop', sprite='sk', facing='south-west', loop=8, feet='walk',
                  exag=1.4, body_exag=1.1, leg_exag=1.4, wside='l', fw_mix=1.5),
    'knock': dict(glb=UAL2, anim='Hit_Knockback', sprite='sk', facing='south-west', window=(0.0, 0.62), keys=9,
                  feet='free', keep_travel=1.0, exag=1.4, body_exag=1.0, line_gain=0.6, line_max=50, head_follow_spine=True, wside='l'),
}

# ------------------------------------------------------------------ sprites: rest pose in COCO labels + rig
HUM_MAP = {'NECK': 'neck', 'RIGHT SHOULDER': 'right_shoulder', 'RIGHT ELBOW': 'right_elbow', 'RIGHT ARM': 'right_wrist',
           'LEFT SHOULDER': 'left_shoulder', 'LEFT ELBOW': 'left_elbow', 'LEFT ARM': 'left_wrist',
           'RIGHT HIP': 'right_hip', 'RIGHT KNEE': 'right_knee', 'RIGHT LEG': 'right_ankle',
           'LEFT HIP': 'left_hip', 'LEFT KNEE': 'left_knee', 'LEFT LEG': 'left_ankle', 'pelvis': 'pelvis', 'head_c': 'head'}
def sprite(kind):
    if kind == 'hum':
        rig = json.load(open(D + 'skel/rig_hum.json')); est = json.load(open(D + 'skel/est_hum.json'))
        weapon = ('right_wrist', ['sword_hilt', 'sword_mid', 'sword_tip']); base = D + 'base/hum_ne.png'
        face = (-1, -1)     # facing north-east: face points up-right, we see the back of the head -> small offsets
    else:
        rig = json.load(open(D + 'skel/rig_sk_sw.json')); est0 = json.load(open(D + 'skel/est_sk.json'))
        ren = lambda n: n.replace('near_', 'right_').replace('far_', 'left_')   # duel est called the screen-LEFT limbs 'near'; facing SW they are the character's RIGHT (far); cleaver = left (near) hand, as in mocap_bvh/skel/rig_sk_sw.json
        est = [dict(k, label=ren(k['label'])) for k in est0]
        weapon = ('left_wrist', [w for w in ['cleaver_hilt', 'cleaver_mid', 'cleaver_tip']]); base = D + 'base/sk_sw.png'
    R = {k['label']: np.array((k['x'] * SZ, k['y'] * SZ)) for k in est}
    S = {k: R[v] for k, v in HUM_MAP.items()}
    h = R['head']
    if kind == 'hum':   # back three-quarter: face points (towards up-right), ears at the sides
        S.update({'NOSE': h + [5, 1], 'RIGHT EYE': h + [5, -1], 'LEFT EYE': h + [1, -3], 'RIGHT EAR': h + [3, 2], 'LEFT EAR': h + [-6, -1]})
    else:
        S.update({'NOSE': h + [-4, 3], 'RIGHT EYE': h + [-8, 0], 'LEFT EYE': h + [1, 0], 'RIGHT EAR': h + [-10, -1], 'LEFT EAR': h + [8, -2]})
    return dict(S=S, R=R, rig=rig, est=est, weapon=weapon, base=base, order=[r['name'] for r in rig])

def rig_pose(Q, sp, wdir, wdep, height, wrest_ang):
    """retargeted COCO pose + screen blade direction (unit 2D, foreshortening factor) -> rig joints (x, y, depth)."""
    R = sp['R']; out = {}
    for k, v in HUM_MAP.items(): out[v] = np.array(Q[k][:2]); 
    dep = {v: Q[k][2] for k, v in HUM_MAP.items()}
    pr, nr, cr = R['pelvis'], R['neck'], R['chest']
    f = np.linalg.norm(cr - pr) / np.linalg.norm(nr - pr)
    out['chest'] = out['pelvis'] + (out['neck'] - out['pelvis']) * f; dep['chest'] = (dep['pelvis'] + dep['neck']) / 2
    tilt = mc._ang(out['head'] - out['neck']) - mc._ang(R['head'] - R['neck'])
    def rot(v, a): c, s = math.cos(-a), math.sin(-a); return np.array([v[0] * c - v[1] * s, v[0] * s + v[1] * c])
    if 'crest_tip' in R: out['crest_tip'] = out['head'] + rot(R['crest_tip'] - R['head'], tilt); dep['crest_tip'] = dep['head'] - 1
    for sd in ('left', 'right'):
        if sd + '_foot_tip' in R:
            out[sd + '_foot_tip'] = out[sd + '_ankle'] + (R[sd + '_foot_tip'] - R[sd + '_ankle']); dep[sd + '_foot_tip'] = dep[sd + '_ankle']
    wr, wj = sp['weapon']
    L = [np.linalg.norm(R[wj[0]] - R[wr]), np.linalg.norm(R[wj[1]] - R[wj[0]]), np.linalg.norm(R[wj[2]] - R[wj[1]])]
    (ux, uy), fs = wdir
    head_c, hr_ = out['head'], sp.get('head_r', 11)
    Ltot = sum(L) * fs
    def crosses(u):   # any blade point past the first 3 px (hilt in the fist) inside 0.85 x head radius
        a = out[wr]
        return any(np.linalg.norm(a + u * l - head_c) < hr_ * 1.0 for l in np.linspace(3, max(Ltot, 3.5), 12))
    u0 = np.array([ux, uy]); rotated = 0
    raised = u0[1] < -0.5 and wdep < dep['head']           # blade raised BEHIND the head (windup): leave it, it shows above the head
    if raised: pass
    elif np.linalg.norm(out[wr] - head_c) < hr_ + 2:      # fist at the skull: blade points radially away from it
        v = out[wr] - head_c; v = v / max(np.linalg.norm(v), 1e-6)
        if crosses(u0): rotated = int(round(math.degrees(mc._wrap(mc._ang(v) - mc._ang(u0))))) or 1; u0 = v
    elif crosses(u0):   # never across the face (2-heads: the head is a third of the sprite)
        for dd in range(5, 181, 5):
            for sg in (1, -1):
                a_ = math.radians(dd * sg); u = np.array([u0[0] * math.cos(a_) - u0[1] * math.sin(a_), u0[0] * math.sin(a_) + u0[1] * math.cos(a_)])
                if not crosses(u): u0 = u; rotated = dd * sg; break
            if rotated: break
    ux, uy = u0; out['_blade_rot'] = rotated
    tip = out[wr] + u0 * Ltot                                   # keep the blade inside the canvas (shorten, do not clip)
    for k_ in range(2):
        lim = np.array([SZ - 4.0, SZ - 4.0]); over = max(0.0, *(tip - lim), *(3.0 - tip))
        if over > 0: fs = fs * max(0.4, 1 - over / max(Ltot, 1)); Ltot = sum(L) * fs; tip = out[wr] + u0 * Ltot
    p = out[wr]
    for j, l in zip(wj, L):
        p = p + np.array([ux, uy]) * l * fs; out[j] = p.copy(); dep[j] = wdep
    res = []
    for name in sp['order']:
        x, y = np.clip(out[name], 1, SZ - 2)

        res.append({'label': name, 'x': round(float(x) / SZ, 4), 'y': round(float(y) / SZ, 4), 'z_index': mc.z_index(dep[name], height)})
    return res, out

# ------------------------------------------------------------------ drawing
LINES = [('NECK', 'RIGHT SHOULDER'), ('RIGHT SHOULDER', 'RIGHT ELBOW'), ('RIGHT ELBOW', 'RIGHT ARM'), ('NECK', 'LEFT SHOULDER'),
         ('LEFT SHOULDER', 'LEFT ELBOW'), ('LEFT ELBOW', 'LEFT ARM'), ('pelvis', 'NECK'), ('pelvis', 'RIGHT HIP'), ('RIGHT HIP', 'RIGHT KNEE'),
         ('RIGHT KNEE', 'RIGHT LEG'), ('pelvis', 'LEFT HIP'), ('LEFT HIP', 'LEFT KNEE'), ('LEFT KNEE', 'LEFT LEG'), ('NECK', 'head_c')]
RCOL, LCOL, MCOL, WCOL = (255, 96, 72, 255), (90, 180, 255, 255), (245, 245, 235, 255), (255, 60, 200, 255)
def stick(pose, k=3, bg=None, head_r=None, blade=None, width=2, size=SZ):
    im = (bg.copy() if bg is not None else Image.new('RGBA', (size, size), (30, 28, 36, 255))).resize((size * k, size * k), Image.NEAREST)
    d = ImageDraw.Draw(im); P = lambda q: (pose[q][0] * k, pose[q][1] * k)
    if head_r:
        hc = P('head_c'); d.ellipse([hc[0] - head_r * k, hc[1] - head_r * k, hc[0] + head_r * k, hc[1] + head_r * k], outline=MCOL)
    for a, c in sorted(LINES, key=lambda l: pose[l[0]][2] + pose[l[1]][2]):
        d.line([P(a), P(c)], fill=RCOL if 'RIGHT' in c else LCOL if 'LEFT' in c else MCOL, width=width)
    if blade is not None: d.line([(blade[0][0] * k, blade[0][1] * k), (blade[1][0] * k, blade[1][1] * k)], fill=WCOL, width=width + 1)
    if 'NOSE' in pose: p = P('NOSE'); d.rectangle([p[0] - 1, p[1] - 1, p[0] + 1, p[1] + 1], fill=(255, 230, 60, 255))
    return im

# ------------------------------------------------------------------ main
def hit_frames(M, wp, lo, hi):
    """blade fully extended on each cut: local maxima of horizontal tip reach (from the chest) right after a tip-speed
    peak > 40% of the max; one per cut (peaks closer than 0.25 s merged)."""
    P = M['P']; U = M['axes'][0]; ch = P[:, M['names'].index('spine_03')]; tip = wp['w_tip']
    rv = tip - ch; reach = np.linalg.norm(rv - (rv @ U)[:, None] * U, axis=1)
    sp = np.r_[0, np.linalg.norm(np.diff(tip, axis=0), axis=1)] * M['fps']
    pk = [i for i in range(max(lo, 1), min(hi, len(sp) - 2)) if sp[i] >= sp[i - 1] and sp[i] >= sp[i + 1] and sp[i] > 0.4 * sp[lo:hi].max()]
    hits = []
    for p in pk:
        j = p + int(np.argmax(reach[p:p + int(0.12 * M['fps'])]))
        if hits and j - hits[-1] < 0.25 * M['fps']:
            if reach[j] > reach[hits[-1]]: hits[-1] = j
        else: hits.append(j)
    return hits, reach, sp

def run(name, **over):
    cfg = dict(MOTIONS[name]); cfg.update({k: v for k, v in over.items() if v is not None})
    M = gk.load_motion(cfg['glb'], cfg['anim'], FPS)
    wp, wdir3 = gk.weapon_points(M['g'], M['P'], cfg['wside'], fw_mix=cfg.get('fw_mix', 0.25))
    sp = sprite(cfg['sprite'])
    mo, meta = mc.coco18(M['P'], M['Rrel'], M['m'], cfg['facing'], 32, cfg.get('keep_travel', 0.0), extra=wp, axes=M['axes'])
    height = meta['height']; F = len(M['times'])
    hits = []
    if cfg.get('loop'):
        n = cfg['loop']; T = M['dur']; keys = [int(round(i * T / n * FPS)) for i in range(n)]
        lo, hi = 0, F - 1
    else:
        lo = int(round(cfg['window'][0] * FPS)); hi = min(F - 1, int(round(cfg['window'][1] * FPS)))
        if cfg.get('hits'): hits, reach, tsp = hit_frames(M, wp, lo, hi)
        keys = mc.select_keys(mo, cfg['keys'], lo, hi, force=hits, extra_keys=['w_tip'])
    base = Image.open(sp['base']).convert('RGBA')
    bb = base.getbbox(); head_r = (sp['S']['NECK'][1] - bb[1]) / 2.0; sp['head_r'] = head_r
    ref = 0   # frame 0 of the clip = the library's idle/ready stance, closest to the sprite's rest pose
    kw = dict(exag=cfg['exag'], body_exag=cfg.get('body_exag'), len3=meta['len3'], feet=cfg['feet'], face_avoid=True,
              head_r=head_r, ref=ref, travel_exag=cfg.get('travel_exag', 1.0),
              step_exag=cfg.get('step_exag'), spine_max=cfg.get('spine_max'), step_clamp=cfg.get('step_clamp'), line_gain=cfg.get('line_gain', 1.0), line_max=cfg.get('line_max'),
              head_tilt_max=cfg.get('head_tilt_max', 15.0), head_follow_spine=cfg.get('head_follow_spine', False))
    if cfg['feet'] == 'walk': kw.update(leg_ref=list(range(F - 1)), leg_exag=cfg.get('leg_exag', 1.0), pelvis_ref=list(range(F - 1)))
    if cfg['feet'] == 'free': kw.update(travel_clamp=14)
    allf = list(range(F))
    poses_all, kscale = mc.retarget(mo, allf, sp['S'], **kw)
    # blade: screen direction from the mocap grip axis, foreshortened; anchored at the retargeted wrist
    wd = mc.project_dir(wdir3, meta['up'], meta['forward'], meta['left'], cfg['facing'], 32)
    def wdir(t):
        v = wd[t, :2]; n = float(np.linalg.norm(v)); return (v / max(n, 1e-6), float(np.clip(n / 0.85, 0.45, 1.1)))
    out_kp = []; rig_xy = []
    for t in allf:
        wdep = float(mo['w_mid'][t, 2] - mo['pelvis'][t, 2])
        kp, xy = rig_pose(poses_all[t], sp, wdir(t), wdep, height, None); out_kp.append(kp); rig_xy.append(xy)
    poses = [poses_all[t] for t in keys]
    times = [float(M['times'][t]) for t in keys]
    info = dict(motion=name, anim=cfg['anim'], glb=os.path.basename(cfg['glb']), facing=cfg['facing'], pitch=32, exag=cfg['exag'],
                body_exag=cfg.get('body_exag'), feet=cfg['feet'], fps_sampled=FPS, duration=M['dur'], frames=keys,
                times=[round(t, 3) for t in times], ticks20=[round(t * 20, 2) for t in times], hits_src=hits,
                hit_key_index=[keys.index(h) for h in hits], k_scale=kscale, head_r=head_r,
                first_frame_keypoints=sp['est'], keypoints=[out_kp[t] for t in keys])
    # walk: body speed (screen px per second) from the stance feet, and the designed foot slip
    if cfg['feet'] == 'walk':
        fx, fy = mc.FACINGS[cfg['facing']]; nrm = math.hypot(fx, fy); s32 = math.sin(math.radians(32))
        dirv = np.array([fx / nrm, fy / nrm * s32])            # screen motion per ground px
        A = {sd: np.array([poses_all[t][sd + ' LEG'][:2] for t in allf]) for sd in ('RIGHT', 'LEFT')}
        H = {sd: np.array([M['P'][t, M['m'][sd + ' LEG']] @ meta['up'] for t in allf]) for sd in ('RIGHT', 'LEFT')}
        vs = []
        for sd in A:
            st = H[sd] < H[sd].min() + 0.03; v = np.gradient(A[sd], axis=0) * FPS
            vs.append(-(v[st] @ dirv) / (dirv @ dirv))
        speed_g = float(np.median(np.concatenate(vs)))           # ground px / s along the facing
        info['walk_speed_ground_px_s'] = speed_g; info['screen_dir'] = dirv.tolist()
        # designed slip: planted foot world position drift per stance (sampled at the 8 keys)
        info['cycle_s'] = M['dur']
    json.dump(info, open(D + f'skel/{name}_keys.json', 'w'), ensure_ascii=False)
    # ---- debug render: raw | retarget over the dimmed base | rig with blade
    scale = 52.0 / height
    dim = Image.new('RGBA', (SZ, SZ), (30, 28, 36, 255)); g = Image.new('RGBA', (SZ, SZ), (86, 142, 47, 255)); g.alpha_composite(base)
    dimbase = Image.blend(g, dim, 0.55)
    cells = []
    for i, t in enumerate(keys):
        raw = {k: (sp['S']['pelvis'][0] + mo[k][t, 0] * scale, sp['S']['pelvis'][1] - 4 + mo[k][t, 1] * scale, mo[k][t, 2]) for k in mo}
        a = stick(raw, bg=dim, head_r=0.085 * height * scale, blade=(raw['w_hilt'], raw['w_tip']))
        xy = rig_xy[t]; wr, wj = sp['weapon']
        b = stick(poses_all[t], bg=dimbase, blade=(xy[wj[0]], xy[wj[2]]), head_r=head_r)
        lab = f'{i} f{t} {times[i]:.2f}s' + (' HIT' if t in hits else '')
        for im in (a, b): ImageDraw.Draw(im).text((4, 3), lab, fill=(255, 255, 0, 255) if t in hits else (230, 230, 230, 255))
        c = Image.new('RGBA', (SZ * 6 + 4, SZ * 3), (0, 0, 0, 255)); c.paste(a, (0, 0)); c.paste(b, (SZ * 3 + 4, 0)); cells.append(c)
    cols = 2; W, Hc = cells[0].size
    sheet = Image.new('RGBA', (W * cols + 8, (Hc + 4) * ((len(cells) + 1) // 2)), (60, 60, 60, 255))
    for i, c in enumerate(cells): sheet.paste(c, ((i % cols) * (W + 8), (i // cols) * (Hc + 4)))
    sheet.convert('RGB').save(D + f'work/debug_{name}.png')
    print(name, 'keys', keys, 'times', info['times'], 'hits', hits, 'kscale %.2f' % kscale, 'head_r %.1f' % head_r,
          'speed %.1f' % info.get('walk_speed_ground_px_s', 0))
    return info, poses_all, rig_xy, M, mo, sp

if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('motion'); ap.add_argument('--exag', type=float)
    a = ap.parse_args(); run(a.motion, exag=a.exag)
