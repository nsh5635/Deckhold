"""Swordsman attacks v3 — blade path built as a 3D arc in the character's local frame, projected by the same camera.
Character faces NORTH-EAST: forward (enemy) = screen up-right, its right = screen down-right, its left = screen up-left,
behind (toward the camera) = screen down-left.
Local frame per frame: hand position (f, l, h) in world px from the RIGHT shoulder (f = forward, l = character's left,
h = up), blade direction by azimuth (0 = forward, + = toward the left) and elevation (+ = up).
Projection: screen = f*(0.707,-0.375) + l*(-0.707,-0.375) + h*(0,-0.848); depth toward camera = -0.707*(f+l).
Body (weight shift, steps, crouch) from mocap exactly as attacks.py (UAL1 Sword_Attack; + UAL2 Sword_Heavy_D).
Weapon/hand draw order: blade on the far side of the body (depth < -1.5 from the body centre) -> z_index 0 and depth < 128
(body and head occlude it); near side -> z_index 4, depth > 128.
python3 -I attacks3d.py slash xcombo -> skel/<m>_keys.json, skel/send_<m>.json, work/design3d_<m>.png, work/topdown.png"""
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paid as P
from paid import np, mc, gk, mp
from PIL import Image, ImageDraw
sys.path.insert(0, P.MG); import puppet

FACING = 'north-east'
FU, LU = P.ground_to_screen(FACING); UU = P.UP
def to2(v): return v[0] * FU + v[1] * LU + v[2] * UU
def depth(v): return float(-0.7071 * (v[0] + v[1]))           # + = toward the camera
def bdir(az, el):
    a, e = math.radians(az), math.radians(el)
    return np.array([math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e)])
SH_DEPTH = depth(np.array([0, -4.0, 0]))                        # right shoulder sits 4 px to the character's right of centre
UAL1 = P.D + 'input/UAL1_Standard.glb'
S3 = lambda hand, az, el: ('3', hand, az, el)
SS = lambda rw, ang: ('s', rw, ang)
CFG = {
 'slash': dict(clips={'A': (UAL1, 'Sword_Attack')}, hits=[4], strokes=[(2, 6)], frames=[
    ('A', 0.00, SS((5, 10), 121), 2, 'ready'),
    ('A', 0.15, S3((1, -8, 4), -90, 40), 3, 'windup'),
    ('A', 0.25, S3((-1, -8, 7), -110, 55), 2, 'windup peak: high behind the right shoulder'),
    ('A', 0.37, S3((4, -7, 5), -50, 35), 1, 'stroke: forward-right, coming down'),
    ('A', 0.433, S3((9, -2, 1), 10, -10), 2, 'HIT: blade forward at chest height'),
    ('A', 0.53, S3((7, 6, -6), 70, -35), 2, 'follow: front-left, down'),
    ('A', 0.75, S3((2, 8, -8), 95, -45), 3, 'end: low in front of the left hip (cap 95 deg)'),
    ('A', 1.00, SS((3, 10), 70), 3, 'recover'),
    ('A', 1.30, SS((5, 10), 115), 4, 'settle'),
 ]),
 'xcombo': dict(clips={'A': (UAL1, 'Sword_Attack'), 'B': (P.GLB, 'Sword_Heavy_D')}, ref_t={'B': 2.33}, hits=[3, 8],
                strokes=[(1, 4), (5, 9)], frames=[
    ('A', 0.00, SS((5, 9), 118), 2, 'ready'),
    ('A', 0.25, S3((-1, -8, 7), -110, 55), 3, 'windup 1: high behind the right shoulder'),
    ('A', 0.37, S3((4, -7, 5), -50, 35), 2, 'stroke 1'),
    ('A', 0.433, S3((9, -2, 1), 10, -10), 2, 'HIT 1 (inward): blade forward'),
    ('A', 0.53, S3((4, 7, -7), 85, -40), 2, 'end 1: low front-left (cap 85 deg)'),
    (('A', 'B', 0.6), (0.70, 0.383), S3((4, 5, 4), 70, 65), 1, 'lift: high on the left-front, short, no hit'),
    ('B', 0.55, S3((7, 2, 3), 25, 25), 1, 'stroke 2'),
    ('B', 0.60, S3((9, -1, 1), 5, 0), 1, 'stroke 2b'),
    ('B', 0.633, S3((9, -3, 0), -15, -12), 2, 'HIT 2 (outward): blade forward-right'),
    ('B', 0.72, S3((5, -9, -4), -60, -30), 2, 'follow 2: low out to the front-right'),
    ('B', 0.85, S3((3, -10, -6), -80, -40), 2, 'end 2 (cap 80 deg)'),
    ('B', 1.50, SS((7, 10), 80), 2, 'recover'),
    ('B', 2.30, SS((5, 10), 120), 3, 'settle'),
 ]),
}
def vec(a, l=1.0): r = math.radians(a); return np.array([math.sin(r) * l, math.cos(r) * l])
ZDEP = {0: 100, 1: 116, 2: 128, 3: 140, 4: 156}

def build(name):
    cfg = CFG[name]
    sp = mp.sprite('hum'); S = sp['S']; R = sp['R']
    base = Image.open(sp['base']).convert('RGBA'); bb = base.getbbox(); head_r = (S['NECK'][1] - bb[1]) / 2.0; sp['head_r'] = head_r
    Ms = {}
    for key, (glb, anim) in cfg['clips'].items():
        M = gk.load_motion(glb, anim, P.FPS)
        wp, _ = gk.weapon_points(M['g'], M['P'], 'r', fw_mix=0.25)
        mo, meta = mc.coco18(M['P'], M['Rrel'], M['m'], FACING, P.PITCH, 1.0, extra=wp, axes=M['axes'])
        Ms[key] = (M, mo, meta)
    def retar(key, t):
        M, mo, meta = Ms[key]; fi = int(np.argmin(np.abs(M['times'] - t)))
        ref = int(np.argmin(np.abs(M['times'] - cfg.get('ref_t', {}).get(key, 0.0))))
        pz, ks_ = mc.retarget(mo, [fi], S, exag=1.5, body_exag=1.5, len3=meta['len3'], feet='pin', face_avoid=True, head_r=head_r,
                              ref=ref, step_exag=1.5, step_clamp=8, spine_max=40, line_gain=0.5, line_max=15)
        return pz[0], fi
    Z0 = {j['label']: j['z_index'] for j in json.load(open(mp.D + 'skel/send_combo.json'))['first']}
    wr_, wj = sp['weapon']
    L = [float(np.linalg.norm(R[wj[0]] - R[wr_])), float(np.linalg.norm(R[wj[1]] - R[wj[0]])), float(np.linalg.norm(R[wj[2]] - R[wj[1]]))]
    LW = [l * 1.1 for l in L]                                   # world blade lengths (rest blade is ~ horizontal, slightly foreshortened)
    UA = float(np.linalg.norm(R['right_elbow'] - R['right_shoulder'])); FA = float(np.linalg.norm(R['right_wrist'] - R['right_elbow']))
    out, rec, keys = [], [], []
    for i, (src, t, spec, tk, role) in enumerate(cfg['frames']):
        if isinstance(src, str): Q0, fi = retar(src, t); keys.append(f'{src}:{fi}')
        else:
            (a, fa), (b, fb) = retar(src[0], t[0]), retar(src[1], t[1]); w = src[2]
            Q0 = {k: tuple((1 - w) * np.array(a[k]) + w * np.array(b[k])) for k in a}; keys.append(f'{src[0]}:{fa}+{src[1]}:{fb}x{w}')
        Q = {k: np.array(v[:2], float) for k, v in Q0.items()}; dep = {k: v[2] for k, v in Q0.items()}
        for sd, sg in (('RIGHT', 1), ('LEFT', -1)):                    # knees bend outward on screen
            h_, a_ = Q[sd + ' HIP'], Q[sd + ' LEG']
            l1 = float(np.linalg.norm(S[sd + ' KNEE'] - S[sd + ' HIP'])); l2 = float(np.linalg.norm(S[sd + ' LEG'] - S[sd + ' KNEE']))
            st_ = max(1.0, float(np.linalg.norm(a_ - h_)) / (l1 + l2) * 1.01)
            Q[sd + ' KNEE'] = mc._ik2(h_, a_, l1 * st_, l2 * st_, (h_ + a_) / 2 + np.array([3.0 * sg, 0.0]))
        sh = Q['RIGHT SHOULDER']
        if spec[0] == '3':
            hand3 = np.array(spec[1], float); d3 = bdir(spec[2], spec[3])
            wr = sh + to2(hand3)
            pts3 = [hand3 + d3 * sum(LW[:k + 1]) for k in range(3)]
            blade = [sh + to2(p) for p in pts3]
            hand_dep = SH_DEPTH + depth(hand3); blade_dep = SH_DEPTH + depth(pts3[1])
        else:
            wr = sh + np.array(spec[1], float); u = vec(spec[2]); blade = [wr + u * sum(L[:k + 1]) for k in range(3)]
            hand3 = None; hand_dep = 3.0; blade_dep = 3.0
        st = max(1.0, float(np.linalg.norm(wr - sh)) / (UA + FA) * 1.02)
        el = mc._ik2(sh, wr, UA * st, FA * st, (sh + wr) / 2 + np.array([3.0, 3.0]))
        Q['RIGHT ARM'] = wr; Q['RIGHT ELBOW'] = el
        Qd = {k: (float(Q[k][0]), float(Q[k][1]), dep.get(k, 0.0)) for k in Q}
        kp, xy = mp.rig_pose(Qd, sp, (np.array([1.0, 0.0]), 1.0), 0.1, Ms['A'][2]['height'], None)
        far_blade = blade_dep < -1.5; far_hand = hand_dep < -1.5
        zb = 0 if far_blade else 4; zh = 0 if far_hand else 4
        P2 = {wj[k]: blade[k] for k in range(3)}
        kk = []
        for j in kp:
            lab = j['label']
            if lab in P2: x, y = np.clip(P2[lab], 1, 94); j = dict(j, x=round(float(x) / 96, 4), y=round(float(y) / 96, 4), z_index=zb)
            elif lab in ('right_wrist', 'right_elbow'): j = dict(j, z_index=zh)
            else: j = dict(j, z_index=Z0[lab])
            dp = (128 + 6 * (blade_dep if lab in P2 else hand_dep)) if (lab in P2 or lab in ('right_wrist', 'right_elbow')) else ZDEP[j['z_index']]
            kk.append(dict(j, depth=int(np.clip(round(dp), 40, 215))))
        out.append(kk)
        rec.append(dict(hand3=None if hand3 is None else hand3.tolist(), az=spec[2] if spec[0] == '3' else None, el=spec[3] if spec[0] == '3' else None,
                        tip=blade[2].tolist(), hilt=blade[0].tolist(), wrist=wr.tolist(), tip3=None if spec[0] != '3' else pts3[2].tolist(),
                        blade_depth=round(blade_dep, 1), hand_depth=round(hand_dep, 1), z_blade=zb, z_hand=zh, role=role,
                        wrist_head=round(float(np.linalg.norm(wr - Q['head_c'])), 1)))
    ticks = [f[3] for f in cfg['frames']]; start = np.cumsum([0] + ticks[:-1]).tolist()
    # check: hit strokes sweep through the forward half-plane (f > 0 for every tip from the first stroke frame after the wind-up)
    chk = []
    for n_, (s0, s1) in enumerate(cfg['strokes']):
        f_ = [rec[j]['tip3'][0] for j in range(s0 + 1, s1 + 1)]; l_ = [rec[j]['tip3'][1] for j in range(s0, s1 + 1)]
        h_ = [rec[j]['tip3'][2] for j in range(s0, s1 + 1)]
        chk.append(dict(stroke=n_ + 1, forward_tip=[round(v, 1) for v in f_], left_tip=[round(v, 1) for v in l_], height_tip=[round(v, 1) for v in h_],
                        forward_half_plane=all(v > 0 for v in f_), descending=all(b < a for a, b in zip(h_, h_[1:]))))
    info = dict(motion=name, clips={k: [os.path.basename(g), a] for k, (g, a) in cfg['clips'].items()}, facing=FACING,
                src=[(f[0], f[1]) for f in cfg['frames']], roles=[f[4] for f in cfg['frames']], frames=keys, ticks=ticks, start_tick=start,
                total_ticks=sum(ticks), hit_key_index=cfg['hits'], hit_ticks=[start[h] for h in cfg['hits']], strokes=cfg['strokes'],
                stroke_check=chk, frames3d=rec, tip=[r['tip'] for r in rec], hilt=[r['hilt'] for r in rec], wrist=[r['wrist'] for r in rec],
                head_r=head_r, keypoints=out, first_frame_keypoints=sp['est'], times=[f[1] for f in cfg['frames']])
    json.dump(info, open(P.D + f'skel/{name}_keys.json', 'w'), ensure_ascii=False)
    first = P.weapon_z_fix(P.first_frame(sp, Z0), sp)
    first = [dict(j, depth=ZDEP[j['z_index']]) for j in first]
    json.dump(dict(rig=sp['rig'], first=first, kp=[[{k: j[k] for k in ('label', 'x', 'y', 'z_index', 'depth')} for j in kp] for kp in out]),
              open(P.D + f'skel/send_{name}.json', 'w'))
    # design render: puppets drawn in z order (puppet.draw sorts by z_index) + tip path
    ims = [puppet.draw(sp['est'], head_r * 0.95, 'hum')] + [puppet.draw(kp, head_r * 0.95, 'hum') for kp in out]
    cols = 7; rows = (len(ims) + cols - 1) // cols; SH = Image.new('RGB', (cols * 200, rows * 300), (40, 40, 40))
    for i, im in enumerate(ims):
        d = ImageDraw.Draw(im)
        for s0, s1 in cfg['strokes']:
            pts = [(info['tip'][j][0] * 4, info['tip'][j][1] * 4) for j in range(s0, min(s1, i - 1) + 1)]
            if len(pts) > 1: d.line(pts, fill=(255, 240, 120), width=3)
        c = im.crop((32, 40, 352, 400)).resize((200, 225), Image.NEAREST); x, y = (i % cols) * 200, (i // cols) * 300
        SH.paste(c, (x, y)); dd = ImageDraw.Draw(SH)
        if i:
            r = rec[i - 1]; hit = (i - 1) in cfg['hits']
            dd.text((x + 4, y + 228), f'#{i-1} t{start[i-1]}' + (' HIT' if hit else ''), fill=(255, 255, 0) if hit else (230, 230, 230))
            dd.text((x + 4, y + 244), r['role'][:30], fill=(200, 200, 200))
            dd.text((x + 4, y + 260), f'blade z{r["z_blade"]} d{r["blade_depth"]} hand z{r["z_hand"]}', fill=(150, 220, 255))
    SH.save(P.D + f'work/design3d_{name}.png')
    print(name, 'keys', keys, 'ticks', ticks, 'hits', cfg['hits'], 'hit ticks', info['hit_ticks'], 'total', sum(ticks))
    print(' z', [(r['z_blade'], r['z_hand']) for r in rec]); print(' wrist-head', [r['wrist_head'] for r in rec]); print(' check', json.dumps(chk))
    return info

def topdown(path=P.D + 'work/topdown.png', k=4):
    """bird's-eye diagram (ground plane, screen-like orientation: forward = up-right): body, enemy arrow, both strokes' tip
    ground paths from the sent design (xcombo), forward half-plane shaded. Returns the image (1x units * k)."""
    I = json.load(open(P.D + 'skel/xcombo_keys.json'))
    W = H = 64; im = Image.new('RGBA', (W * k, H * k), (30, 28, 36, 255)); d = ImageDraw.Draw(im)
    c = np.array([W / 2 - 4, H / 2 + 6]) * k
    F = np.array([0.7071, -0.7071]); Lf = np.array([-0.7071, -0.7071])      # ground: forward, character's left (top view)
    sh = np.array([0, -4.0])                                                # right shoulder offset (f, l)
    def gp(f, l): return c + (F * f + Lf * l) * k * 0.9
    poly = [gp(0, -40), gp(40, -40), gp(40, 40), gp(0, 40)]                 # forward half-plane
    d.polygon([tuple(p) for p in poly], fill=(60, 80, 50, 255))
    d.line([tuple(gp(0, -40)), tuple(gp(0, 40))], fill=(110, 110, 120, 255), width=1)
    d.ellipse([c[0] - 6 * k, c[1] - 6 * k, c[0] + 6 * k, c[1] + 6 * k], fill=(40, 60, 200, 255), outline=(245, 245, 235, 255))
    e0, e1 = gp(8, 0), gp(26, 0); d.line([tuple(e0), tuple(e1)], fill=(255, 90, 70, 255), width=k)
    u = (e1 - e0) / np.linalg.norm(e1 - e0); n = np.array([-u[1], u[0]])
    d.polygon([tuple(e1 + u * 3 * k), tuple(e1 - n * 2 * k), tuple(e1 + n * 2 * k)], fill=(255, 90, 70, 255))
    cols = [(255, 241, 176, 255), (200, 246, 255, 255)]
    for (s0, s1), col in zip(I['strokes'], cols):
        pts = [gp(*(np.array(I['frames3d'][j]['tip3'][:2]) + sh)) for j in range(s0, s1 + 1)]
        d.line([tuple(p) for p in pts], fill=col, width=2)
        p, q = pts[-1], pts[-2]; u = (p - q) / np.linalg.norm(p - q); n = np.array([-u[1], u[0]])
        d.polygon([tuple(p + u * 3 * k), tuple(p - n * 2 * k), tuple(p + n * 2 * k)], fill=col)
        for j, pp in zip(range(s0, s1 + 1), pts):
            if j in I['hit_key_index']: d.ellipse([pp[0] - 2 * k, pp[1] - 2 * k, pp[0] + 2 * k, pp[1] + 2 * k], outline=(230, 180, 60, 255), width=2)
        d.rectangle([pts[0][0] - 1.5 * k, pts[0][1] - 1.5 * k, pts[0][0] + 1.5 * k, pts[0][1] + 1.5 * k], outline=col, width=2)
    im.save(path); return im

if __name__ == '__main__':
    for n in sys.argv[1:]: build(n)
    if 'xcombo' in sys.argv[1:]: topdown()
