"""the 6 candidates shown to the user (order = recommendation), as sequences of clip segments.
A segment after the first is cross-faded in from the previous segment's last frame (held) over `xfade` frames."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import figs

FPS = 30.0
# strokes: (segment index, t0, t1, t_hit) in the segment's own clip time; label shown in Korean
CANDS = [
    dict(key='x_assembled', mark='◎', title='조합: Sword_Attack(UAL1) + Sword_Heavy_D',
         segs=[('UAL1', 'Sword_Attack', 0.0, 0.60), ('UAL2', 'Sword_Heavy_D', 0.267, 1.20)], xfade=6,
         strokes=[(0, 0.267, 0.533, 0.433, '1타 안쪽 내려베기'), (1, 0.467, 0.70, 0.633, '2타 바깥 내려베기')],
         desc='1타 안쪽 내려베기 → 안쪽으로 들어 2타 바깥 내려베기'),
    dict(key='sword_attack', mark='◎', title='Sword_Attack (UAL1) · 기본 공격',
         segs=[('UAL1', 'Sword_Attack', 0.0, 1.533)], xfade=0,
         strokes=[(0, 0.267, 0.533, 0.433, '1타 안쪽 내려베기'), (0, 0.767, 0.967, 0.867, '복귀(바깥 올림)')],
         desc='1타 안쪽 내려베기 → 바깥으로 칼 올려 복귀'),
    dict(key='heavy_d', mark='○', title='Sword_Heavy_D (UAL2) · 2타감',
         segs=[('UAL2', 'Sword_Heavy_D', 0.0, 2.333)], xfade=0,
         strokes=[(0, 0.267, 0.467, 0.40, '(준비) 안쪽 뒤로 들기'), (0, 0.467, 0.70, 0.633, '바깥 내려베기')],
         desc='안쪽 뒤로 칼 들기 → 머리 위로 넘겨 바깥 아래로 내려베기'),
    dict(key='heavy_b_d', mark='○', title='조합: Heavy_Combo 0.7~1.3 + Heavy_D',
         segs=[('UAL2', 'Sword_Heavy_Combo', 0.70, 1.30), ('UAL2', 'Sword_Heavy_D', 0.20, 1.20)], xfade=4,
         strokes=[(0, 1.0, 1.30, 1.233, '1타 안쪽 내려베기'), (1, 0.467, 0.70, 0.633, '2타 바깥 내려베기')],
         desc='1타 안쪽 내려베기(몸이 크게 돎) → 2타 바깥 내려베기'),
    dict(key='heavy_combo', mark='△', title='Sword_Heavy_Combo (UAL2) 0.7~3.0초',
         segs=[('UAL2', 'Sword_Heavy_Combo', 0.70, 3.017)], xfade=0,
         strokes=[(0, 1.0, 1.30, 1.233, '1타 안쪽 내려베기'), (0, 1.733, 1.933, 1.833, '돌며 올려베기'), (0, 2.467, 2.70, 2.633, '바깥 내려베기')],
         desc='안쪽 내려베기 → 한 바퀴 돌며 올려베기 → 바깥 내려베기'),
    dict(key='regular_combo', mark='△', title='Sword_Regular_Combo (UAL2) · 지난번 것',
         segs=[('UAL2', 'Sword_Regular_Combo', 0.30, 2.30)], xfade=0,
         strokes=[(0, 0.667, 0.80, 0.733, '1타 바깥 올려베기'), (0, 1.033, 1.40, 1.20, '뛰며 돌기'), (0, 1.533, 1.733, 1.567, '2타 안쪽 내려베기')],
         desc='1타 바깥 올려베기 → 뛰며 한 바퀴 → 2타 안쪽 내려베기'),
]

ALT = [
    dict(key='x_uppercut', mark='○', title='조합: Sword_UpperCut + Sword_Heavy_D',
         segs=[('UAL2', 'Sword_UpperCut', 0.0, 0.50), ('UAL2', 'Sword_Heavy_D', 0.267, 1.20)], xfade=4,
         strokes=[(0, 0.233, 0.467, 0.367, '1타 안쪽 내려베기'), (1, 0.467, 0.70, 0.633, '2타 바깥 내려베기')],
         desc='(바깥 올려) → 1타 안쪽 내려베기 → 2타 바깥 내려베기'),
    dict(key='x_rec', mark='○', title='조합: Sword_Attack(UAL1) + Regular_A_Rec ×1.8',
         segs=[('UAL1', 'Sword_Attack', 0.0, 0.60), ('UAL2', 'Sword_Regular_A_Rec', 0.0, 0.967, 1.8)], xfade=6,
         strokes=[(0, 0.267, 0.533, 0.433, '1타 안쪽 내려베기'), (1, 0.133, 0.733, 0.40, '2타 바깥 내려베기')],
         desc='1타 안쪽 내려베기 → 안쪽 위로 들어 2타 바깥 내려베기(느린 복귀 동작을 1.8배)'),
]

def smoothstep(x): return x * x * (3 - 2 * x)

def find(key):
    return [x for x in CANDS + ALT if x['key'] == key][0]

def build(c):
    """-> dict(pts: key -> [F,3] (body frame), times [F] (sequence time), strokes: list of dict(f0, f1, fh, label), segs info)"""
    keys = None; frames = []; seg_start = []; info = []
    for si, sg in enumerate(c['segs']):
        src, name, t0, t1 = sg[:4]; spd = sg[4] if len(sg) > 4 else 1.0
        L = figs.load(src, name, FPS * spd)          # sampled denser -> played faster at FPS
        if keys is None: keys = list(L['pts'].keys())
        f0 = int(round(t0 * FPS * spd)); f1 = int(round(t1 * FPS * spd))
        seg = [{k: L['pts'][k][f] for k in keys} for f in range(f0, f1 + 1)]
        if si > 0 and c['xfade'] > 0:
            hold = frames[-1]
            for j in range(min(c['xfade'], len(seg))):
                w = smoothstep((j + 1) / (c['xfade'] + 1))
                seg[j] = blend(hold, seg[j], w)
        seg_start.append((len(frames), f0, spd)); info.append((src, name, t0, t1, spd))
        frames.extend(seg)
    pts = {k: np.array([fr[k] for fr in frames]) for k in keys}
    times = np.arange(len(frames)) / FPS
    strokes = []
    for si, a, b, h, lab in c['strokes']:
        base, f0, spd = seg_start[si]
        conv = lambda t: base + int(round(t * FPS * spd)) - f0
        strokes.append(dict(f0=conv(a), f1=conv(b), fh=conv(h), label=lab))
    return dict(pts=pts, times=times, strokes=strokes, segs=info, seg_start=seg_start, dur=len(frames) / FPS)

def blend(p, q, w):
    out = {k: (1 - w) * p[k] + w * q[k] for k in p}
    # blade: keep its length, blend the direction from the grip
    dp = p['tip'] - p['grip']; dq = q['tip'] - q['grip']; L = np.linalg.norm(dq)
    d = (1 - w) * dp / np.linalg.norm(dp) + w * dq / L; d /= np.linalg.norm(d) + 1e-9
    out['tip'] = out['grip'] + d * L
    dh = q['hilt'] - q['grip']; out['hilt'] = out['grip'] + d * np.linalg.norm(dh)
    return out

def key_frames(seq, n=8):
    F = len(seq['times']); must = []
    hits = [s for s in seq['strokes']]
    for s in hits: must += [s['f0'], s['fh'], s['f1']]
    must = sorted(set(max(0, min(F - 1, m)) for m in must))
    pick = set(must[:n])
    pick.add(0); pick.add(F - 1)
    while len(pick) > n:            # drop the start of strokes first, then ends
        for s in hits:
            if len(pick) > n and s['f0'] in pick and s['f0'] not in (0,): pick.discard(s['f0'])
        if len(pick) > n: pick.discard(sorted(pick)[-1] if sorted(pick)[-1] != F - 1 else sorted(pick)[-2])
    while len(pick) < n:
        sp = sorted(pick); gaps = [(sp[i + 1] - sp[i], i) for i in range(len(sp) - 1)]
        g, i = max(gaps)
        if g < 2: break
        pick.add(sp[i] + g // 2)
    return sorted(pick)
