"""preview.png: 440x956 canvas, x3 NEAREST -> 1320x2868 (iPhone 17 Pro Max). Galmuri11-Bold 12 px, 1-bit."""
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFont
O = '/home/claude/deckhold/game/art/units/goblin_warrior/'; D = '/home/claude/deckhold/art_src/units/goblin_warrior/'
FONT = ImageFont.truetype('/home/claude/deckhold/game/ui/fonts/Galmuri11-Bold.ttf', 12)
M = json.load(open(O + 'unit.json'))
BG, INK, HI, DIM = (30, 28, 36, 255), (245, 245, 235, 255), (230, 180, 60, 255), (150, 150, 140, 255)
G1, G2 = (86, 142, 47, 255), (102, 150, 51, 255)
W, H = 440, 956
HH = 1200
cv = Image.new('RGBA', (W, HH), BG); d = ImageDraw.Draw(cv); d.fontmode = '1'
def text(xy, t, fill=INK): d.text(xy, t, font=FONT, fill=fill)
def grass(w, h, ox=0, oy=0):
    g = Image.new('RGBA', (w, h), G1); gd = ImageDraw.Draw(g)
    for ty in range(-1, h // 24 + 2):
        for tx in range(-1, w // 24 + 2):
            if (tx + ty) % 2: gd.rectangle([tx * 24 - ox, ty * 24 - oy, tx * 24 + 23 - ox, ty * 24 + 23 - oy], fill=G2)
    return g
def frames(clip, f, team='red'):
    st = Image.open(O + f'{clip}_{f}_{team}.png').convert('RGBA'); n = st.width // 96
    fxp = M['clips'][clip][f]['fx']; fx = Image.open(O + fxp).convert('RGBA') if fxp else None
    out = []
    for i in range(n):
        im = st.crop((96 * i, 0, 96 * i + 96, 96))
        if fx: im.alpha_composite(fx.crop((96 * i, 0, 96 * i + 96, 96)))
        out.append(im)
    return out
def bbox(ims):
    a = np.zeros((96, 96), bool)
    for im in ims: a |= np.array(im)[..., 3] > 0
    ys = np.where(a.any(1))[0]; xs = np.where(a.any(0))[0]; return xs[0], ys[0], xs[-1] + 1, ys[-1] + 1
# ---------------- title + bases
text((6, 4), '고블린 전사'); text((78, 4), '노란 테두리 = 타격 장 (회전: 1/4바퀴마다)', DIM)
y0 = 22
bases = {(f, t): frames('idle', f, t)[0] for f in ('sw', 'ne') for t in ('red', 'blue')}
x0, y0b, x1, y1 = bbox(list(bases.values())); x0 -= 2; x1 += 2; y0b -= 2; y1 += 2; bw, bh = x1 - x0, y1 - y0b
# 1x block (2x2: columns SW / NE, rows red / blue) | 2x SW red, SW blue | 2x NE red, NE blue  (all on 24-px grass)
def tight(f):
    ims = [bases[(f, t)] for t in ('red', 'blue')]; bx0, by0, bx1, by1 = bbox(ims); return bx0 - 1, y0b, bx1 + 1, y1
TB = {f: tight(f) for f in ('sw', 'ne')}
text((6, y0), '1배', DIM)
cw = {f: TB[f][2] - TB[f][0] for f in TB}
g = grass(cw['sw'] + cw['ne'] + 2, 2 * bh + 2)
for j, t in enumerate(('red', 'blue')):
    g.alpha_composite(bases[('sw', t)].crop(TB['sw']), (0, j * (bh + 2)))
    g.alpha_composite(bases[('ne', t)].crop(TB['ne']), (cw['sw'] + 2, j * (bh + 2)))
cv.alpha_composite(g, (6, y0 + 14))
X = 6 + g.width + 6; text((X, y0), '2배  남서 빨강·파랑 / 북동 빨강·파랑', DIM)
for f in ('sw', 'ne'):
    for t in ('red', 'blue'):
        c = bases[(f, t)].crop(TB[f]); gg = grass(c.width, c.height); gg.alpha_composite(c)
        gg = gg.resize((c.width * 2, c.height * 2), Image.NEAREST); cv.alpha_composite(gg, (X, y0 + 14)); X += gg.width + 2
y = y0 + 14 + 2 * bh + 4
y += 2
# ---------------- clips, flow layout per facing
NAMES = {'idle': '대기', 'attack': '공격', 'spin': '회전', 'fall': '꽈당', 'getup': '벌떡', 'hit': '맞음',
         'knockback': '밀림', 'death': '죽음'}
for f, fname in (('sw', '남서 (적, 화면 아래로)'), ('ne', '북동 (아군, 화면 위로)')):
    d.line([(6, y), (W - 7, y)], fill=DIM); y += 2
    x = 6; rowh = 0; first = True; LBL = []
    for clip in ['attack', 'spin', 'fall', 'getup', 'idle', 'hit', 'knockback', 'death']:
        ims = frames(clip, f); cx0, cy0, cx1, cy1 = bbox(ims); ch = cy1 - cy0 + 2
        hits = set(M['clips'][clip][f]['hit_frames'])
        crops = []
        for i, im in enumerate(ims):
            a = np.array(im)[..., 3] > 0; xs = np.where(a.any(0))[0]
            fx0, fx1 = (xs[0], xs[-1] + 1) if len(xs) else (cx0, cx1)
            crops.append((im.crop((fx0, cy0, fx1, cy1)), i in hits))
        label = NAMES[clip]
        if first: label = fname.split(' ')[0] + ' ' + label; first = False
        lw = int(d.textlength(label, font=FONT)) + 3
        if x + lw + crops[0][0].width > W - 6: y += rowh + 1; x = 6; rowh = 0
        text((x, y + 1), label, HI if ' ' in label else INK); x += lw
        for i, (c, hit) in enumerate(crops):
            need = c.width + 1
            if x + need > W - 6:      # wrap
                y += rowh + 1; x = 6 + 4; rowh = 0
            gg = grass(c.width, c.height); gg.alpha_composite(c); cv.alpha_composite(gg, (x, y))
            if hit: d.rectangle([x, y, x + c.width - 1, y + c.height - 1], outline=HI)
            x += need; rowh = max(rowh, c.height)
        x += 5
    LASTX, LASTY, LASTH = x, y, rowh
    y += rowh + 3
# old design inset (bottom)
olds = []
for n in ('walk_s', 'walk_ne'):
    old = Image.open(f'/home/claude/realmblitz/art/units_px/en_e7/{n}.png').convert('RGBA').crop((0, 0, 176, 176))
    old = old.crop(old.getbbox()); sc = 40 / old.height; olds.append(old.resize((max(1, round(old.width * sc)), 40), Image.BOX))
gi = grass(sum(o.width for o in olds) + 12, 56 - 12); xx = 3
for o in olds: gi.alpha_composite(o, (xx, 2)); xx += o.width + 6
if W - 6 - LASTX >= gi.width + 4 and LASTH >= 56:
    text((W - 6 - gi.width, LASTY - 1), '원본(옛 그림)', DIM); cv.alpha_composite(gi, (W - 6 - gi.width, LASTY + LASTH - gi.height)); yend = y
else:
    text((6, y), '원본(옛 그림, 같은 키로 축소)', DIM); cv.alpha_composite(gi, (6, y + 14)); yend = y + 14 + 56
print('content ends at y', yend, 'of', H)
assert yend <= H, 'layout overflow'
cv = cv.crop((0, 0, W, H))
cv.save(D + 'work/preview_1x.png')
cv.convert('RGB').resize((W * 3, H * 3), Image.NEAREST).save(O + 'preview.png')
