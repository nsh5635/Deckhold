"""Catalogue every sword / melee attack clip of the UAL 1+2 GLBs (data only, pure python; run with python3 -I).

Body frame = REST pose axes of the library (up +Y, forward +Z, character's left +X; verified: toes point +Z,
thigh_l at +X), origin = the pelvis ground point of the same frame (root travel removed, reported separately).
Weapon = the right hand (the library's sword hand: hand_r is a closed fist in every Sword_ clip, hand_l open);
blade axis derived from the hand (mocap_glb notes: index_01 - pinky_01 + 0.25 * finger direction, 0.9 m).
For bare-hand clips the more active hand is analysed with the same virtual blade.

  python3 -I analyse_clips.py OUT.json
"""
import json, math, os, sys
import numpy as np
sys.path.insert(0, '/home/claude/deckhold/art_test/mocap_glb/scripts')
import glb_to_keypoints as gk
import mocap_core as mc

UAL2 = '/mnt/user-data/uploads/모션/Universal Animation Library 2[Source]/Unreal-Godot/UAL2.glb'
UAL1 = '/mnt/user-data/uploads/모션/Universal Animation Library[Standard]/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb'
FPS = 30.0
EXTRA = {'TreeChopping_Loop', 'OverhandThrow', 'Zombie_Scratch'}
PITCH = 32.0

def wanted(name):
    return name.startswith(('Sword_', 'Melee_', 'Shield_')) or name in EXTRA

# ------------------------------------------------------------------ helpers
def body(P, U, Fv, Lv, pel):
    """world points [T,3] -> body frame (f, l, v): forward, left(=inner for a right-hand weapon), height above ground"""
    g = pel.copy(); g = g - (g @ U)[:, None] * U          # pelvis ground point
    r = P - g
    return np.stack([r @ Fv, r @ Lv, r @ U], -1)

def screen_ne(fb):
    """body-frame (f, l, v) -> NE-view screen (x right, y down) using the shared camera"""
    fx, fy, lx, ly = mc.facing_vectors('north-east'); p = math.radians(PITCH)
    gx = fb[..., 0] * fx + fb[..., 1] * lx; gy = fb[..., 0] * fy + fb[..., 1] * ly
    return np.stack([gx, gy * math.sin(p) - fb[..., 2] * math.cos(p)], -1)

def smooth(x, k=3):
    if len(x) < k: return x
    return np.convolve(np.pad(x, (k // 2, k // 2), mode='edge'), np.ones(k) / k, mode='valid')

def zone(p, sh_h, hip_h):
    f, l, v = p
    hz = '위' if v >= sh_h - 0.05 else ('아래' if v < hip_h - 0.1 else '가운데')
    lz = '안쪽' if l > 0.15 else ('바깥' if l < -0.15 else '가운데')
    fz = '앞' if f > 0.3 else ('뒤' if f < -0.1 else '옆')
    return dict(h=hz, side=lz, depth=fz, txt=f'{hz}·{lz}·{fz}')

def classify(d, n):
    """3D displacement (f, l, v) -> label (korean) + key"""
    f, l, v = d
    hor = math.hypot(f, l)
    if n < 0.2: return 'small', '작은 움직임'
    if f > 0 and f > 1.6 * abs(l) and f > 1.3 * abs(v): return 'thrust', '앞으로 찌르기'
    if f < 0 and -f > 1.6 * abs(l) and -f > 1.3 * abs(v): return 'pull', '뒤로 당김'
    if abs(v) < 0.4 * abs(l): return ('sweep_in', '수평 안쪽 베기') if l > 0 else ('sweep_out', '수평 바깥 베기')
    if abs(l) < 0.4 * abs(v):
        if v < 0: return 'down_vert', '세로 내려찍기'
        return 'up_vert', '위로 들기(세로)'
    if v < 0: return ('down_in', '안쪽 내려베기') if l > 0 else ('down_out', '바깥 내려베기')
    return ('up_in', '안쪽 올려베기') if l > 0 else ('up_out', '바깥 올려베기')

def screen_label(s):
    dx, dy = s; n = math.hypot(dx, dy)
    if n < 1e-6: return '-'
    a = math.degrees(math.atan2(dy, dx))          # 0 = right, 90 = down
    names = ['→ 오른쪽(바깥)', '↘ 오른아래(바깥 내려)', '↓ 아래', '↙ 왼아래(안쪽 내려)', '← 왼쪽(안쪽)', '↖ 왼위(안쪽 올려)', '↑ 위', '↗ 오른위(바깥 올려)']
    return names[int(((a + 22.5) % 360) // 45)]

T_IN = np.array([0.0, 1.0, -1.0]) / math.sqrt(2)     # (f, l, v): down + inward
T_OUT = np.array([0.0, -1.0, -1.0]) / math.sqrt(2)
S_IN = np.array([-1.0, 1.0]) / math.sqrt(2)          # screen x right, y down: down-left
S_OUT = np.array([1.0, 1.0]) / math.sqrt(2)

def clip01(x): return float(min(1.0, max(0.0, x)))

def dir_score(d3, s2, which, p0=None, p1=None):
    """direction (3D 60 % + NE screen 40 %) x position (start high on one side, end low on the other, judged by the NE
    screen x of the tip relative to the pelvis: + = screen right = the sword arm's outer side)"""
    t3, t2 = (T_IN, S_IN) if which == 'in' else (T_OUT, S_OUT)
    c3 = float(d3 @ t3 / (np.linalg.norm(d3) + 1e-9)); c2 = float(s2 @ t2 / (np.linalg.norm(s2) + 1e-9))
    d = max(0.0, 0.6 * c3 + 0.4 * c2)
    if p0 is None: return d, c3, c2
    x0 = float(screen_ne(p0)[0]); x1 = float(screen_ne(p1)[0]); sg = 1.0 if which == 'in' else -1.0
    pos = (clip01(sg * x0 / 0.35) + clip01(-sg * x1 / 0.35) + clip01((p0[2] - 1.0) / 0.4) + clip01((1.0 - p1[2]) / 0.4)) / 4
    return d * (0.5 + 0.5 * pos), c3, c2

# ------------------------------------------------------------------ one clip
def analyse(g, src, anim):
    dur = g.anim_info(anim)
    times = np.arange(0.0, dur + 1e-6, 1.0 / FPS)
    P, R = gk.evaluate(g, anim, times)
    P0, _ = gk.evaluate(g, None, np.zeros(1))
    m = mc.name_map(g.names, gk.ALIASES)
    U, Fv, Lv, height = mc.body_frame(P0, m, 0)
    ix = g.names.index
    pel = P[:, m['pelvis']]
    sh_h = float(((P0[0, ix('upperarm_r')] + P0[0, ix('upperarm_l')]) / 2) @ U)
    hip_h = float(P0[0, m['pelvis']] @ U)
    sh_w = float(np.linalg.norm(P0[0, ix('upperarm_r')] - P0[0, ix('upperarm_l')]))

    tips = {}; hands = {}
    for s in 'rl':
        wp, _ = gk.weapon_points(g, P, s)
        tips[s] = body(wp['w_tip'], U, Fv, Lv, pel); hands[s] = body(P[:, ix('hand_' + s)], U, Fv, Lv, pel)
    # curl of fingers: closed fist = holds something
    curl = {s: float(np.mean(np.linalg.norm(P[:, ix('index_03_' + s)] - P[:, ix('hand_' + s)], axis=1))) for s in 'rl'}
    act = {s: float(np.sum(np.linalg.norm(np.diff(hands[s], axis=0), axis=1))) for s in 'rl'}
    weapon_clip = anim.startswith(('Sword_', 'Shield_')) or anim == 'TreeChopping_Loop'
    wside = 'r' if (weapon_clip or act['r'] >= act['l']) else 'l'
    tip = tips[wside]
    if wside == 'l': tip = tip * np.array([1, -1, 1])       # mirror so 'inner' always = toward the body centre line
    spd = smooth(np.r_[0, np.linalg.norm(np.diff(tip, axis=0), axis=1) * FPS], 3)

    # hands: one/two-handed
    hd = np.linalg.norm(hands['r'] - hands['l'], axis=1)
    vr = np.diff(hands['r'], axis=0); vl = np.diff(hands['l'], axis=0)
    active = spd > 0.3 * spd.max()
    act_idx = np.where(active)[0]
    a_lo, a_hi = (int(act_idx[0]), int(act_idx[-1])) if len(act_idx) else (0, len(times) - 1)
    hd_act = float(np.median(hd[a_lo:a_hi + 1])) / sh_w
    vv = slice(max(a_lo - 1, 0), max(a_hi, a_lo + 1))
    nr = np.linalg.norm(vr[vv], axis=1); nl = np.linalg.norm(vl[vv], axis=1)
    cosv = np.sum(vr[vv] * vl[vv], 1) / (nr * nl + 1e-9)
    follow = float(np.sum(cosv * nr * nl) / (np.sum(nr * nl) + 1e-12))     # weighted velocity agreement
    off_amp = float(np.sum(nl if wside == 'r' else nr) / (np.sum(nr if wside == 'r' else nl) + 1e-9))
    two_hand = hd_act < 0.75 and follow > 0.6
    grip = '양손' if two_hand else '한손'

    # body: root travel, jump, spin, steps
    gpel = pel - (pel @ U)[:, None] * U
    trav = gpel - gpel[0]
    travel = float(np.linalg.norm(trav[-1])); travel_max = float(np.max(np.linalg.norm(trav, axis=1)))
    fr = P[:, m['RIGHT LEG']]; fl = P[:, m['LEFT LEG']]
    f0 = float(min(P0[0, m['RIGHT LEG']] @ U, P0[0, m['LEFT LEG']] @ U))
    lowfoot = np.minimum(fr @ U, fl @ U) - f0
    jump = float(lowfoot.max())
    hipv = pel[:, :] - pel[:, :]  # noqa
    hl = P[:, m['LEFT HIP']] - P[:, m['RIGHT HIP']]
    yaw = np.degrees(np.unwrap(np.arctan2(hl @ Fv, hl @ Lv)))       # 0 = square to the front
    yaw_rng = float(yaw.max() - yaw.min())
    step = 0.0
    for fj in (fr, fl):
        gp = fj - (fj @ U)[:, None] * U
        step = max(step, float(np.max(np.linalg.norm(gp - gp[0], axis=1))))
    pelv = pel @ U - P0[0, m['pelvis']] @ U
    body_tags = []
    if jump > 0.12: body_tags.append(f'점프({jump:.2f}m)')
    if yaw_rng > 120: body_tags.append(f'회전({yaw_rng:.0f}°)')
    if step > 0.25: body_tags.append(f'발 디딤({step:.2f}m)')
    if travel_max > 0.4: body_tags.append(f'이동({travel_max:.2f}m)')

    # strokes = speed peaks
    pk = [i for i in range(1, len(spd) - 1) if spd[i] >= spd[i - 1] and spd[i] > spd[i + 1] and spd[i] >= max(0.35 * spd.max(), 2.0)]
    merged = []
    for i in pk:
        if merged and (i - merged[-1]) / FPS < 0.17:
            if spd[i] > spd[merged[-1]]: merged[-1] = i
        else: merged.append(i)
    strokes = []
    for i in merged:
        a = i
        while a > 0 and spd[a - 1] < spd[a] and spd[a - 1] > 0.15 * spd[i]: a -= 1
        b = i
        while b < len(spd) - 1 and spd[b + 1] < spd[b] and spd[b + 1] > 0.15 * spd[i]: b += 1
        if strokes and a < strokes[-1]['f1']: a = strokes[-1]['f1']
        b_full = b
        # the cut itself: from the highest tip point before the speed peak to the lowest one after it. A wind-up that
        # flips the blade over the head inside the same speed hump would otherwise hide the real direction.
        ca, cb = a, b
        hi = a + int(np.argmax(tip[a:i + 1, 2])); lo = i + int(np.argmin(tip[i:min(b + 3, len(tip) - 1) + 1, 2]))
        if tip[hi, 2] - tip[lo, 2] > 0.6: ca, cb = hi, lo
        a_full = a; a, b = ca, cb
        d = tip[b] - tip[a]; n = float(np.linalg.norm(d))
        path = float(np.sum(np.linalg.norm(np.diff(tip[a:b + 1], axis=0), axis=1)))
        key, lab = classify(d, n)
        s2 = screen_ne(tip[b]) - screen_ne(tip[a])
        sin_, c3i, c2i = dir_score(d, s2, 'in', tip[a], tip[b]); sout, c3o, c2o = dir_score(d, s2, 'out', tip[a], tip[b])
        hit = key not in ('up_vert', 'up_in', 'up_out', 'small', 'pull')
        strokes.append(dict(f0=a, f1=b, fp=i, whole=[round(times[a_full], 3), round(times[b_full], 3)], t0=round(times[a], 3), t1=round(times[b], 3), t_peak=round(times[i], 3),
                            speed=round(float(spd[i]), 2), length=round(path, 2), disp=[round(float(x), 2) for x in d],
                            start=zone(tip[a], sh_h, hip_h)['txt'], end=zone(tip[b], sh_h, hip_h)['txt'],
                            key=key, label=lab, screen=[round(float(x), 2) for x in s2], screen_label=screen_label(s2),
                            score_in=round(sin_, 3), score_out=round(sout, 3), hit=hit,
                            jump_during=round(float(lowfoot[a:b + 1].max()), 2),
                            tip0=[round(float(x), 2) for x in tip[a]], tip1=[round(float(x), 2) for x in tip[b]],
                            scr0=[round(float(x), 2) for x in screen_ne(tip[a])], scr1=[round(float(x), 2) for x in screen_ne(tip[b])]))
    return dict(src=src, name=anim, dur=round(dur, 3), frames=len(times), weapon_hand=wside, curl=curl,
                grip=grip, hand_dist_rel=round(hd_act, 2), offhand_follow=round(follow, 2), offhand_amp=round(off_amp, 2),
                travel=round(travel, 2), travel_max=round(travel_max, 2), jump=round(jump, 2), yaw_range=round(yaw_rng, 0),
                step=round(step, 2), pelvis_drop=round(float(pelv.min()), 2), body_tags=body_tags,
                strokes=strokes, sh_h=sh_h, hip_h=hip_h, active=[round(times[a_lo], 3), round(times[a_hi], 3)])

# ------------------------------------------------------------------ scoring
def clip_score(c):
    hits = [s for s in c['strokes'] if s['hit']]
    onehand = 1.0 if c['grip'] == '한손' else 0.0
    grounded = 1.0 if c['jump'] < 0.12 else (0.5 if c['jump'] < 0.3 else 0.0)
    d = c['dur']; dur_ok = 1.0 if 1.2 <= d <= 2.5 else max(0.0, 1 - min(abs(d - 1.2), abs(d - 2.5)) / 1.0)
    nospin = 1.0 if c['yaw_range'] < 120 else 0.3
    best = None
    for i in range(len(hits) - 1):
        A, B = hits[i], hits[i + 1]
        span = B['t1'] - A['t0']
        if span > 2.0: continue
        dirsc = (A['score_in'] + B['score_out']) / 2
        if best is None or dirsc > best[0]: best = (dirsc, i, i + 1)
    if best is None:
        pair = 0.0; pa = None
    else:
        pair = best[0]; pa = [hits[best[1]], hits[best[2]]]
    score = 60 * pair + 15 * onehand + 10 * grounded + 10 * dur_ok + 5 * nospin
    c['pair'] = None if pa is None else dict(A=pa[0]['t_peak'], B=pa[1]['t_peak'], dirA=pa[0]['score_in'], dirB=pa[1]['score_out'],
                                               A_label=pa[0]['label'], B_label=pa[1]['label'])
    c['score'] = round(score, 1)
    c['parts'] = dict(pair=round(pair, 3), onehand=onehand, grounded=grounded, dur_ok=round(dur_ok, 2), nospin=nospin)
    return c

def main(out):
    res = []
    for src, path in (('UAL2', UAL2), ('UAL1', UAL1)):
        g = gk.Glb(path)
        for a in g.anims:
            if wanted(a): res.append(clip_score(analyse(g, src, a)))
    with open(out, 'w', encoding='utf-8') as f: json.dump(res, f, ensure_ascii=False, indent=1)
    for c in sorted(res, key=lambda c: -c['score']):
        print(f"{c['score']:5.1f} {c['src']} {c['name']:26s} {c['dur']:.2f}s {c['grip']} hand={c['weapon_hand']} hd={c['hand_dist_rel']} fol={c['offhand_follow']} jump={c['jump']} yaw={c['yaw_range']} {c['body_tags']}")
        for s in c['strokes']:
            print(f"      {s['t0']:.2f}-{s['t1']:.2f} pk{s['t_peak']:.2f} v{s['speed']:.1f} L{s['length']:.2f} {s['label']:10s} {s['start']} -> {s['end']}  scr {s['screen_label']}  in{s['score_in']:.2f} out{s['score_out']:.2f} d{s['disp']}")

if __name__ == '__main__':
    main(sys.argv[1])
