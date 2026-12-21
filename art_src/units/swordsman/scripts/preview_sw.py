"""preview.png: 440x956 canvas, x3 NEAREST -> 1320x2868. Galmuri11-Bold 12 px, 1-bit. Layout as goblin_warrior preview."""
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFont
O = '/home/claude/deckhold/game/art/units/swordsman/'; D = '/home/claude/deckhold/art_src/units/swordsman/'
FONT = ImageFont.truetype('/home/claude/deckhold/game/ui/fonts/Galmuri11-Bold.ttf', 12)
M = json.load(open(O + 'unit.json'))
BG, INK, HI, DIM = (30, 28, 36, 255), (245, 245, 235, 255), (230, 180, 60, 255), (150, 150, 140, 255)
G1, G2 = (86, 142, 47, 255), (102, 150, 51, 255)
W, H = 440, 956
cv = Image.new('RGBA', (W, 1400), BG); d = ImageDraw.Draw(cv); d.fontmode = '1'
def text(xy, t, fill=INK): d.text(xy, t, font=FONT, fill=fill)
def grass(w, h):
    g = Image.new('RGBA', (w, h), G1); gd = ImageDraw.Draw(g)
    for ty in range(h // 24 + 2):
        for tx in range(w // 24 + 2):
            if (tx + ty) % 2: gd.rectangle([tx * 24, ty * 24, tx * 24 + 23, ty * 24 + 23], fill=G2)
    return g
def frames(clip, f, team='blue', fx=True):
    c = M['clips'][clip][f]; st = Image.open(O + c['file'][team]).convert('RGBA'); n = st.width // 96
    fxi = Image.open(O + c['fx']).convert('RGBA') if (fx and c['fx']) else None
    out = []
    for i in range(n):
        im = st.crop((96 * i, 0, 96 * i + 96, 96))
        if fxi: im.alpha_composite(fxi.crop((96 * i, 0, 96 * i + 96, 96)))
        out.append(im)
    return out
def bbox(ims):
    a = np.zeros((96, 96), bool)
    for im in ims: a |= np.array(im)[..., 3] > 0
    ys = np.where(a.any(1))[0]; xs = np.where(a.any(0))[0]; return xs[0], ys[0], xs[-1] + 1, ys[-1] + 1
text((6, 4), '검사'); text((40, 4), '노란 테두리 = 타격 장 · 칼 잔상 fx 포함', DIM)
y0 = 22
bases = {(f, t): frames('idle', f, t)[0] for f in ('sw', 'ne') for t in ('red', 'blue')}
text((6, y0), '1배 (남서 / 북동 × 빨강 / 파랑)', DIM)
x = 6; yb = y0 + 14; tallest = 0
cells = []
for t in ('red', 'blue'):
    for f in ('sw', 'ne'):
        c = bases[(f, t)].crop(bbox([bases[(f, 'red')], bases[(f, 'blue')]])); cells.append(c)
bh = max(c.height for c in cells) + 2
g = grass(sum(c.width + 2 for c in cells), bh)
xx = 0
for c in cells: g.alpha_composite(c, (xx + 1, bh - c.height - 1)); xx += c.width + 2
cv.alpha_composite(g, (6, yb))
X = 6 + g.width + 8; text((X, y0), '2배', DIM)
for c in cells[:2]:
    gg = grass(c.width + 2, c.height + 2); gg.alpha_composite(c, (1, 1)); gg = gg.resize((gg.width * 2, gg.height * 2), Image.NEAREST)
    cv.alpha_composite(gg, (X, yb)); X += gg.width + 2
y = yb + max(bh, 2 * (cells[0].height + 2)) + 6
NAMES = {'idle': '대기', 'walk': '걷기', 'attack': '베기', 'special': 'X자 2연속', 'hit': '맞음', 'knockback': '밀림', 'death': '죽음'}
for f, fname in (('ne', '북동 (아군, 화면 위로)'), ('sw', '남서 (적, 앞모습) — 대기만')):
    d.line([(6, y), (W - 7, y)], fill=DIM); y += 3; text((6, y), fname, HI); y += 15
    x = 6; rowh = 0
    for clip in ['idle', 'walk', 'attack', 'special', 'hit', 'knockback', 'death']:
        if f not in M['clips'][clip]: continue
        ims = frames(clip, f); cx0, cy0, cx1, cy1 = bbox(ims)
        hits = set(M['clips'][clip][f]['hit_frames'])
        crops = []
        for i, im in enumerate(ims):
            a = np.array(im)[..., 3] > 0; xs = np.where(a.any(0))[0]
            crops.append((im.crop((xs[0], cy0, xs[-1] + 1, cy1)), i in hits))
        label = NAMES[clip]; lw = int(d.textlength(label, font=FONT)) + 3
        if x + lw + crops[0][0].width > W - 6: y += rowh + 2; x = 6; rowh = 0
        text((x, y + 1), label); x += lw
        for c, hit in crops:
            if x + c.width + 1 > W - 6: y += rowh + 2; x = 10; rowh = 0
            gg = grass(c.width, c.height); gg.alpha_composite(c); cv.alpha_composite(gg, (x, y))
            if hit: d.rectangle([x, y, x + c.width - 1, y + c.height - 1], outline=HI)
            x += c.width + 1; rowh = max(rowh, c.height)
        x += 6
    y += rowh + 6
text((6, y), '빨강팀 북동 (팀색 바꿈 확인)', DIM); y += 15; x = 6; rowh = 0
for clip in ['walk', 'attack', 'hit', 'death']:
    ims = frames(clip, 'ne', 'red'); cx0, cy0, cx1, cy1 = bbox(ims)
    for im in ims[::2]:
        a = np.array(im)[..., 3] > 0; xs = np.where(a.any(0))[0]; c = im.crop((xs[0], cy0, xs[-1] + 1, cy1))
        if x + c.width > W - 6: y += rowh + 2; x = 6; rowh = 0
        gg = grass(c.width, c.height); gg.alpha_composite(c); cv.alpha_composite(gg, (x, y)); x += c.width + 1; rowh = max(rowh, c.height)
y += rowh + 4
print('content ends at y', y, 'of', H)
assert y <= H, 'layout overflow'
cv = cv.crop((0, 0, W, H))
cv.save(D + 'work/preview_1x.png')
out = cv.convert('RGB').resize((W * 3, H * 3), Image.NEAREST)
out.save(O + 'preview.png.tmp', format='PNG')
import os; os.replace(O + 'preview.png.tmp', O + 'preview.png')
