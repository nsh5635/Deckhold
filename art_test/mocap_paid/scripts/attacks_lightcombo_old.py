"""Swordsman attacks (HUMAN north-east, custom sword rig). Body (weight shift, steps, crouch, twist, left arm, head)
from UAL2 mocap, right arm + blade by hand (screen-space table, conventions of two_heads_duel/pose_duel.py:
angle 0 = down, 90 = right, 180 = up, -90 = left; rw = right wrist offset from the right shoulder, px; fs = blade
foreshortening 0..1).
Blade paths (coordinator feedback on the duel X): BOTH hits are DOWNWARD diagonals.
  cut 1 = inward "/" : blade high on the outer (sword, screen-right) side -> down and across the body -> low inner side
  lift  = 1 quick wind-up frame, blade lifted on the inner side (up-left), close to the body, no trail
  cut 2 = outward "\": from high-inner (up-left) down and out to low outer side (down-right), arm opening
python3 -I attacks.py slash xcombo  -> skel/<m>_keys.json, skel/send_<m>.json, work/design_<m>.png"""
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paid as P
from paid import np, mc, gk, mp
from PIL import Image, ImageDraw
sys.path.insert(0, P.MG); import puppet

FACING = 'north-east'
# (anim, source t s, rw, blade angle, fs, behind head?, ticks shown, role)
CFG = {
 'slash': dict(anims=['Sword_Light_A', 'Sword_Light_A_Rec'], hits=[4], strokes=[(2, 5)], frames=[
    ('Sword_Light_A', 0.00, (5, 10), 121, 1.0, False, 1, 'ready'),
    ('Sword_Light_A', 0.10, (7, -4), 140, 1.0, False, 2, 'windup'),
    ('Sword_Light_A', 0.17, (8, -9), 158, 1.0, False, 2, 'windup peak (high outer)'),
    ('Sword_Light_A', 0.23, (8, -3), 130, 0.6, False, 1, 'stroke'),
    ('Sword_Light_A', 0.27, (3, 1), -58, 1.0, False, 2, 'HIT inward /'),
    ('Sword_Light_A', 0.33, (-5, 8), -40, 1.0, False, 2, 'follow low inner'),
    ('Sword_Light_A_Rec', 0.12, (-1, 9), 10, 1.0, False, 2, 'recover'),
    ('Sword_Light_A_Rec', 0.30, (3, 10), 70, 1.0, False, 2, 'recover'),
    ('Sword_Light_A_Rec', 0.50, (5, 10), 115, 1.0, False, 3, 'settle'),
 ]),
 'xcombo': dict(anims=['Sword_Light_Combo'], travel=0.7, rest_z=True, line_max=15, hits=[3, 7], strokes=[(1, 4), (5, 8)], frames=[
    ('Sword_Light_Combo', 0.42, (5, 9), 118, 1.0, False, 2, 'ready'),
    ('Sword_Light_Combo', 0.55, (8, -9), 158, 1.0, False, 2, 'windup 1 (high outer)'),
    ('Sword_Light_Combo', 0.62, (8, -3), 130, 0.6, False, 1, 'stroke 1'),
    ('Sword_Light_Combo', 0.67, (3, 1), -58, 1.0, False, 2, 'HIT 1 inward /'),
    ('Sword_Light_Combo', 0.75, (-5, 8), -40, 1.0, False, 1, 'follow 1 low inner'),
    ('Sword_Light_Combo', 1.05, (-13, -5), -165, 0.9, True, 1, 'lift (1-frame windup 2, inner high)'),
    ('Sword_Light_Combo', 1.30, (-1, 5), -138, 0.8, True, 1, 'stroke 2'),
    ('Sword_Light_Combo', 1.37, (6, 8), -120, 0.8, False, 2, 'HIT 2 outward \\'),
    ('Sword_Light_Combo', 1.45, (10, 10), 45, 1.0, False, 1, 'follow 2 low outer'),
    ('Sword_Light_Combo', 1.55, (10, 10), 55, 1.0, False, 2, 'hold'),
    ('Sword_Light_Combo', 3.00, (7, 10), 80, 1.0, False, 2, 'recover'),
    ('Sword_Light_Combo', 3.15, (5, 10), 105, 1.0, False, 2, 'recover'),
    ('Sword_Light_Combo', 3.35, (5, 10), 120, 1.0, False, 3, 'settle'),
 ]),
}

def vec(a, l=1.0): r = math.radians(a); return np.array([math.sin(r) * l, math.cos(r) * l])

def build(name):
    cfg = CFG[name]
    sp = mp.sprite('hum'); S = sp['S']; R = sp['R']
    base = Image.open(sp['base']).convert('RGBA'); bb = base.getbbox(); head_r = (S['NECK'][1] - bb[1]) / 2.0; sp['head_r'] = head_r
    M = P.load(cfg['anims'])
    wp, wdir3 = gk.weapon_points(M['g'], M['P'], 'r', fw_mix=0.25)
    mo, meta = mc.coco18(M['P'], M['Rrel'], M['m'], FACING, P.PITCH, 1.0, extra=wp, axes=M['axes'])
    def idx(a, t): return min(range(len(M['src'])), key=lambda i: (M['src'][i][0] != a, abs(M['src'][i][1] - t)))
    keys = [idx(f[0], f[1]) for f in cfg['frames']]
    poses, ks = mc.retarget(mo, keys, S, exag=1.5, body_exag=1.5, len3=meta['len3'], feet='pin', face_avoid=True, head_r=head_r,
                            ref=0, travel_exag=cfg.get('travel', 1.0), step_exag=1.5, step_clamp=8, spine_max=40, line_gain=0.5, line_max=cfg.get('line_max', 40))
    UA = float(np.linalg.norm(R['right_elbow'] - R['right_shoulder'])); FA = float(np.linalg.norm(R['right_wrist'] - R['right_elbow']))
    out, xy_all, warn = [], [], []
    Z0 = {j['label']: j['z_index'] for j in json.load(open(mp.D + 'skel/send_combo.json'))['first']}
    for i, ((a, t, rw, ang, fs, behind, tk, role), Q0) in enumerate(zip(cfg['frames'], poses)):
        Q = {k: np.array(v[:2], float) for k, v in Q0.items()}; dep = {k: v[2] for k, v in Q0.items()}
        sh = Q['RIGHT SHOULDER']; wr = sh + np.array(rw, float)
        need = float(np.linalg.norm(wr - sh)) / (UA + FA); st = max(1.0, need * 1.02)
        el = mc._ik2(sh, wr, UA * st, FA * st, (sh + wr) / 2 + np.array([3.0, 2.0]))     # elbow out/down (away from the face)
        Q['RIGHT ARM'] = wr; Q['RIGHT ELBOW'] = el
        if cfg.get('rest_z'):   # knees always bend outward on screen (right knee to the right, left to the left): no crossed legs
            for sd, sg in (('RIGHT', 1), ('LEFT', -1)):
                h_, a_ = Q[sd + ' HIP'], Q[sd + ' LEG']
                l1 = float(np.linalg.norm(S[sd + ' KNEE'] - S[sd + ' HIP'])); l2 = float(np.linalg.norm(S[sd + ' LEG'] - S[sd + ' KNEE']))
                st_ = max(1.0, float(np.linalg.norm(a_ - h_)) / (l1 + l2) * 1.01)
                Q[sd + ' KNEE'] = mc._ik2(h_, a_, l1 * st_, l2 * st_, (h_ + a_) / 2 + np.array([3.0 * sg, 0.0]))
        dhead = float(np.linalg.norm(wr - Q['head_c']))
        if dhead < head_r + 1: warn.append(f'{i}: wrist {dhead:.1f}px from head centre')
        dep['RIGHT ARM'] = dep['RIGHT ELBOW'] = 0.12
        wdep = (min(-0.25, dep.get('head_c', 0.0) - 0.1)) if behind else 0.12
        Qd = {k: (float(Q[k][0]), float(Q[k][1]), dep.get(k, 0.0)) for k in Q}
        kp, xy = mp.rig_pose(Qd, sp, (vec(ang), fs), wdep, meta['height'], None)
        if xy.get('_blade_rot'): warn.append(f'{i}: blade rotated {xy["_blade_rot"]} deg by the head rule')
        kp = P.weapon_z_fix(kp, sp)
        if behind: kp = [dict(j, z_index=0) if j['label'].startswith('sword') else j for j in kp]
        else: kp = [dict(j, z_index=4) if j['label'].startswith('sword') or j['label'] in ('right_wrist', 'right_elbow') else j for j in kp]
        if cfg.get('rest_z'):   # keep the back-3/4 draw order of the base (v1 flipped to a front view where mocap twist swapped near/far limbs)
            kp = [j if (j['label'].startswith('sword') or j['label'] in ('right_wrist', 'right_elbow')) else dict(j, z_index=Z0[j['label']]) for j in kp]
        out.append(kp); xy_all.append({k: v.tolist() for k, v in xy.items() if not k.startswith('_')})
    ticks = [f[6] for f in cfg['frames']]
    start = np.cumsum([0] + ticks[:-1]).tolist()
    tip = [x['sword_tip'] for x in xy_all]
    # check: each stroke's tip path goes down, cut 1 leftward, cut 2 rightward
    chk = []
    for n_, (s0, s1) in enumerate(cfg['strokes']):
        ys = [tip[j][1] for j in range(s0, s1 + 1)]; xs = [tip[j][0] for j in range(s0, s1 + 1)]
        chk.append(dict(stroke=n_ + 1, frames=[s0, s1], tip_y=[round(y, 1) for y in ys], tip_x=[round(x, 1) for x in xs],
                        down=all(b > a for a, b in zip(ys, ys[1:])), dx=round(xs[-1] - xs[0], 1)))
    info = dict(motion=name, anims=cfg['anims'], facing=FACING, src=[(f[0], f[1]) for f in cfg['frames']], roles=[f[7] for f in cfg['frames']],
                frames=keys, ticks=ticks, start_tick=start, total_ticks=sum(ticks), hit_key_index=cfg['hits'], hit_ticks=[start[h] for h in cfg['hits']],
                strokes=cfg['strokes'], stroke_check=chk, blade_angle=[f[3] for f in cfg['frames']], rw=[list(f[2]) for f in cfg['frames']],
                fs=[f[4] for f in cfg['frames']], behind=[f[5] for f in cfg['frames']],
                tip=tip, hilt=[x['sword_hilt'] for x in xy_all], wrist=[x['right_wrist'] for x in xy_all],
                head_r=head_r, k_scale=ks, warnings=warn, keypoints=out, first_frame_keypoints=sp['est'], times=[f[1] for f in cfg['frames']])
    json.dump(info, open(P.D + f'skel/{name}_keys.json', 'w'), ensure_ascii=False)
    z0 = {j['label']: j['z_index'] for j in json.load(open(mp.D + 'skel/send_combo.json'))['first']}
    json.dump(dict(rig=sp['rig'], first=P.weapon_z_fix(P.first_frame(sp, z0), sp), kp=[P.to_json_frame(k) for k in out]),
              open(P.D + f'skel/send_{name}.json', 'w'))
    # design sheet: puppets (4x crop + 1x), stroke tip paths in yellow
    ims = [puppet.draw(sp['est'], head_r * 0.95, 'hum')] + [puppet.draw(kp, head_r * 0.95, 'hum') for kp in out]
    cols = 7; rows = (len(ims) + cols - 1) // cols; SH = Image.new('RGB', (cols * 200, rows * 340), (40, 40, 40))
    for i, im in enumerate(ims):
        d = ImageDraw.Draw(im)
        for s0, s1 in cfg['strokes']:
            pts = [(tip[j][0] * 4, tip[j][1] * 4) for j in range(s0, min(s1, i - 1) + 1)]
            if len(pts) > 1: d.line(pts, fill=(255, 240, 120), width=3)
        c = im.crop((48, 48, 304, 368)).resize((200, 250), Image.NEAREST); x, y = (i % cols) * 200, (i // cols) * 340
        SH.paste(c, (x, y)); SH.paste(im.resize((96, 96), Image.BOX).crop((12, 8, 84, 92)), (x + 4, y + 254))
        hit = (i - 1) in cfg['hits']
        ImageDraw.Draw(SH).text((x + 80, y + 262), ('base' if i == 0 else f'#{i-1} t{start[i-1]}') + (' HIT' if hit else ''), fill=(255, 255, 0) if hit else (230, 230, 230))
        if i > 0: ImageDraw.Draw(SH).text((x + 80, y + 278), cfg['frames'][i - 1][7][:18], fill=(200, 200, 200))
    SH.save(P.D + f'work/design_{name}.png')
    print(name, 'keys', keys, 'ticks', ticks, 'hits', cfg['hits'], 'hit ticks', info['hit_ticks'], 'total', sum(ticks))
    print(' warn', warn); print(' strokes', json.dumps(chk))
    return info

if __name__ == '__main__':
    for n in sys.argv[1:]: build(n)
