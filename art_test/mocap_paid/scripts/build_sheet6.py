"""paid_sheet.png: 440x956 (1x) -> x3 nearest 1320x2868 (iPhone 17 Pro Max). Galmuri11-Bold 12 only, 1-bit.
python3 -I build_sheet6.py"""
import sys, os, json
sys.path.insert(0, '/home/claude/deckhold/art_test/two_heads_duel'); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import grass, text, BG, INK, HI, hx
from PIL import Image, ImageDraw
import numpy as np
import paid as P, build6 as B6, footslip as FS
D = P.D; W, H = 440, 956
GREY = hx('9a9aa4'); YEL = hx('fff1b0'); ICE = hx('c8f6ff'); ORA = (255, 140, 60, 255); GOLD = (255, 230, 60, 255)
sheet = Image.new('RGBA', (W, H), BG); dr = ImageDraw.Draw(sheet)
R = json.load(open(D + 'work/gif_report.json'))

def cell_grass(w, h, ox, oy):
    return grass(w, h, grid=True, ox=-ox, oy=-oy)

def frames_row(fr, box, x0, y, gap, hits=(), per=None):
    cw, ch = box[2] - box[0], box[3] - box[1]; x = x0; per = per or len(fr); yy = y
    for i, f in enumerate(fr):
        if i and i % per == 0: x = x0; yy += ch + gap
        g = grass(cw, ch, grid=True); g.alpha_composite(f.crop(box))
        sheet.alpha_composite(g, (x, yy))
        if i in hits: dr.rectangle([x - 1, yy - 1, x + cw, yy + ch], outline=HI)
        x += cw + gap
    return yy + ch

y = 4
text(dr, (6, y), '유료 모션팩 시험 · 걷기 발 고정 + 검사 공격', INK); y += 16
text(dr, (6, y), 'UAL2 유료팩 + UAL1 · 인간 북동 · 20틱/초', GREY); y += 18

# ------------------------------------------------------------------ 1. walk with ground ruler
Iw = B6.info('walk'); fw = B6.strip('walk'); V = np.array(Iw['body_screen_px_per_frame']); N = len(fw)
marks, F, plan = B6.walk_marks('walk')
text(dr, (6, y), '1. 걷기 24도트/초 (1칸/초) · 8장 × 2틱', INK); y += 14
text(dr, (6, y), '보폭 9.6 · 주기 16틱 · 초당 2.5걸음', GREY); y += 15
CW, CH = 104, 66; OX, OY = 18, 22
for i in range(N):
    cx = 6 + (i % 4) * (CW + 2); cy = y + (i // 4) * (CH + 2)
    g = cell_grass(CW, CH, OX, OY); d = ImageDraw.Draw(g)
    # ground ruler: line along the walk direction through the left footprints, tick every step (9.6 ground px)
    lm = [m for sd, m, _ in marks if sd == 'left'][0] - [OX, OY]
    for t in np.linspace(-80, 80, 321):
        p = lm + V / np.linalg.norm(V) * t
        if int(t * 4) % 4 == 0: d.point((int(round(p[0])), int(round(p[1])) + 2), fill=(200, 230, 150, 255))
    step = V / np.linalg.norm(V) * (Iw['step_len'] * np.linalg.norm(P.ground_to_screen('north-east')[0]))
    for k in range(-6, 7):
        p = lm + step * k; d.line([(int(round(p[0])), int(round(p[1])) + 1), (int(round(p[0])), int(round(p[1])) + 3)], fill=(200, 230, 150, 255))
    for sd, m, i0 in marks:                       # footprints, fixed on the ground
        for cc in (-1, 0, 1):
            q = m + V * N * cc - [OX, OY]; x_, y_ = int(round(q[0])), int(round(q[1]))
            d.line([(x_ - 3, y_ + 2), (x_ + 3, y_ + 2)], fill=BG); d.line([(x_ - 3, y_ + 1), (x_ + 3, y_ + 1)], fill=GOLD if sd == 'left' else ORA)
    pos = V * i - [OX, OY]; g.alpha_composite(fw[i], (int(round(pos[0])), int(round(pos[1]))))
    sheet.alpha_composite(g, (cx, cy))
    st = [('왼' if sd == 'left' else '오') for sd in ('left', 'right') if plan[sd][i]]
    text(dr, (cx + 2, cy + 1), f'{i}', INK)
    text(dr, (cx + CW - 12 * len(st) - 2, cy + 1), ''.join(st), GOLD)
y += 2 * (CH + 2) + 2
gw = R['walk_generated']
text(dr, (6, y), '노랑·주황 = 디딘 발자리(땅에 고정)', GREY); y += 14
text(dr, (6, y), '보낸 뼈대: 장당 0.01도트 이하', INK); y += 14
text(dr, (6, y), f'생성 결과: 걸음당 {gw["left"]["step_slip"][0]:.1f}/{gw["right"]["step_slip"][0]:.1f}도트 (장당 최대 {max(gw["left"]["max_per_frame"], gw["right"]["max_per_frame"]):.1f})', YEL); y += 18

# ------------------------------------------------------------------ zombie walk
Iz = B6.info('zwalk'); fz = B6.strip('zwalk'); gz = R['zwalk_generated']
text(dr, (6, y), '해골 좀비걸음 12도트/초 · 8장 × 3틱', INK); y += 15
y = frames_row(fz, (24, 38, 62, 94), 6, y, 3) + 3
text(dr, (6, y), f'생성: 걸음당 {gz["mean_step_slip"]:.1f}도트 (식칼이 발을 가림)', GREY); y += 18

# ------------------------------------------------------------------ 2. single slash
Is = B6.info('slash'); fs = B6.strip('slash')
text(dr, (6, y), f'2. 기본 베기 · UAL1 Sword_Attack · {len(fs)}장', INK); y += 14
text(dr, (6, y), f'타격 {Is["hit_key_index"][0]}번 = {Is["hit_ticks"][0]}틱 · 전체 {Is["total_ticks"]}틱', GREY); y += 15
y = frames_row(fs, (18, 25, 72, 89), 6, y, 3, hits=Is['hit_key_index'], per=7) + 6

# ------------------------------------------------------------------ 3. X combo
Ix = B6.info('xcombo'); fx = B6.strip('xcombo')
text(dr, (6, y), f'3. X자 2연속 · Sword_Attack + Heavy_D · {len(fx)}장', INK); y += 14
text(dr, (6, y), f'타격 {Ix["hit_key_index"][0]}·{Ix["hit_key_index"][1]}번 = {Ix["hit_ticks"][0]}·{Ix["hit_ticks"][1]}틱 · 전체 {Ix["total_ticks"]}틱', GREY); y += 15
y = frames_row(fx, (19, 28, 77, 90), 6, y, 3, hits=Ix['hit_key_index'], per=7) + 4
# trail frames (post-made layer on the two downward strokes)
tl = B6.trail_frames('xcombo'); idx = [i for i, l in enumerate(tl) if l is not None]
trailed = []
for i in idx:
    im = fx[i].copy(); im.alpha_composite(tl[i]); trailed.append(im)
text(dr, (6, y), '칼 잔상 (후처리, 내려베는 장만)', GREY); y += 14
y = frames_row(trailed, (19, 28, 77, 90), 6, y, 3, hits=[idx.index(h) for h in Ix['hit_key_index']]) + 6

# ------------------------------------------------------------------ blade-tip path plot (from the sent skeletons)
text(dr, (6, y), '칼끝 길 (보낸 뼈대)', INK); y += 15
box = (12, 18, 82, 94); k = 2
bimg = Image.open(D + 'quant/hum_base_qo.png').convert('RGBA')
g = grass(96, 96, grid=False); gd = Image.new('RGBA', (96, 96), (30, 28, 36, 150)); g.alpha_composite(bimg); g.alpha_composite(gd)
g = g.crop(box).resize(((box[2] - box[0]) * k, (box[3] - box[1]) * k), Image.NEAREST); d = ImageDraw.Draw(g)
tip = [np.array(t) for t in Ix['tip']]
def tp(p): return (int(round((p[0] - box[0]) * k)), int(round((p[1] - box[1]) * k)))
(a0, a1), (b0, b1) = Ix['strokes']
for j in range(a0, a1): d.line([tp(tip[j]), tp(tip[j + 1])], fill=YEL, width=2)
for j in range(b0, b1): d.line([tp(tip[j]), tp(tip[j + 1])], fill=ICE, width=2)
for t in np.linspace(0, 1, 9)[::2]:                                    # the lift (no hit): dotted grey
    p = tip[a1] + (tip[b0] - tip[a1]) * t; d.point(tp(p), fill=GREY)
for j, c in ((a0, YEL), (b0, ICE)):
    p = tp(tip[j]); d.rectangle([p[0] - 2, p[1] - 2, p[0] + 2, p[1] + 2], outline=c)
for h, c in zip(Ix['hit_key_index'], (YEL, ICE)):
    p = tp(tip[h]); d.ellipse([p[0] - 3, p[1] - 3, p[0] + 3, p[1] + 3], outline=HI)
for j, c in ((a1, YEL), (b1, ICE)):                                  # arrow heads at the stroke ends
    p = np.array(tp(tip[j]), float); q = np.array(tp(tip[j - 1]), float); u = (p - q) / np.linalg.norm(p - q); n = np.array([-u[1], u[0]])
    d.polygon([tuple(p), tuple(p - u * 6 + n * 4), tuple(p - u * 6 - n * 4)], fill=c)
sheet.alpha_composite(g, (6, y))
import attacks3d as A3
td = A3.topdown(D + 'work/topdown_2x.png', k=2)
tx = 6 + g.width + 6; sheet.alpha_composite(td, (tx, y))
lx = tx + td.width + 6
text(dr, (lx, y + 2), '위에서 본 그림', INK)
text(dr, (lx, y + 20), '적 방향', (255, 90, 70, 255))
text(dr, (lx, y + 38), '1번 안쪽 내려베기', YEL)
text(dr, (lx, y + 56), '2번 바깥 내려베기', ICE)
text(dr, (lx, y + 76), '초록 = 몸 앞쪽', GREY)
text(dr, (lx, y + 92), '네모 시작', GREY)
text(dr, (lx, y + 108), '동그라미 타격', GREY)
text(dr, (6, y + g.height + 2), '왼쪽: 화면 칼끝 길 (점선 = 칼 들기)', GREY)
y += g.height + 18
print('used height', y)
sheet.save(D + 'work/paid_sheet_1x.png')
sheet.resize((W * 3, H * 3), Image.NEAREST).save(D + 'paid_sheet.png')
