"""mocap_sheet.png: 440x956 (1x) -> x3 nearest 1320x2868 (iPhone 17 Pro Max). Galmuri11-Bold 12, 1-bit."""
import sys, json
sys.path.insert(0, '/home/claude/deckhold/art_test/two_heads_duel'); sys.path.insert(0, '/home/claude/deckhold/art_test/mocap_bvh/scripts')
from common import grass, shadow, text, FONT, BG, INK, HI, hx
from PIL import Image, ImageDraw
from bvh_to_keypoints import load_bvh, coco18
from make_poses import MOTIONS, LINES, lc
from build_gifs import frames, timing, TICK

D = '/home/claude/deckhold/art_test/mocap_bvh/'
W, H = 440, 956
GREY = hx('787882'); DIM = (30, 28, 36, 255)
sheet = Image.new('RGBA', (W, H), BG); dr = ImageDraw.Draw(sheet)

def stick_cell(mo, t, height, w, h):
    """1x stick figure, 1px lines, fits a w x h cell (feet 2px above the bottom)."""
    im = Image.new('RGBA', (w, h), (40, 38, 48, 255)); d = ImageDraw.Draw(im)
    sc = (h - 8) / (height * 1.12)
    ox = w / 2 - mo['pelvis'][0, 0] * sc; oy = h - 3 - mo['RIGHT LEG'][0, 1] * sc
    P = lambda q: (round(ox + mo[q][t, 0] * sc), round(oy + mo[q][t, 1] * sc))
    for a, c in sorted(LINES, key=lambda l: mo[l[0]][t, 2] + mo[l[1]][t, 2]): d.line([P(a), P(c)], fill=lc(a, c))
    hc = P('head_c'); r = max(2, round(0.085 * height * sc)); d.ellipse([hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r], outline=(245, 245, 235, 255))
    return im

def overlay_cell(base, kp, rigjoints, box):
    """retargeted skeleton (1px lines) over the dimmed base sprite at 1x, cropped to box."""
    g = Image.new('RGBA', (96, 96), (86, 142, 47, 255)); g.alpha_composite(base)
    g = Image.blend(g, Image.new('RGBA', (96, 96), DIM), 0.5); d = ImageDraw.Draw(g)
    P = {j['label']: (j['x'] * 96, j['y'] * 96) for j in kp}
    if rigjoints:
        for r in rigjoints:
            if r['parent']:
                col = (255, 60, 200, 255) if 'cleaver' in r['name'] else lc('', r['name'].upper().replace('_', ' ')) if ('left' in r['name'] or 'right' in r['name']) else (245, 245, 235, 255)
                d.line([P[r['parent']], P[r['name']]], fill=col)
    else:
        pel = ((P['RIGHT HIP'][0] + P['LEFT HIP'][0]) / 2, (P['RIGHT HIP'][1] + P['LEFT HIP'][1]) / 2)
        P['pelvis'] = pel; P['head_c'] = ((P['RIGHT EAR'][0] + P['LEFT EAR'][0]) / 2, (P['RIGHT EAR'][1] + P['LEFT EAR'][1]) / 2 - 2)
        for a, c in LINES: d.line([P[a], P[c]], fill=lc(a, c))
        d.point(P['NOSE'], fill=(255, 230, 60, 255))
    return g.crop(box)

def pack(imgs, x0, y, maxw, gap, k=1, labels=None, bg=None, bgpad=0):
    """greedy rows, shared top/bottom per row; returns new y."""
    rows, cur, w = [], [], 0
    for i, im in enumerate(imgs):
        iw = im.width * k
        if cur and w + gap + iw > maxw: rows.append(cur); cur, w = [], 0
        w += (gap if cur else 0) + iw; cur.append((i, im))
    rows.append(cur)
    for r in rows:
        rh = max(im.height for _, im in r) * k
        if bg is not None:
            rw = sum(im.width * k for _, im in r) + gap * (len(r) - 1)
            gb = grass(rw + 2 * bgpad, rh + 2 * bgpad, grid=False); sheet.alpha_composite(gb, (x0 - bgpad, y - bgpad))
        x = x0
        for i, im in r:
            c = im.resize((im.width * k, im.height * k), Image.NEAREST) if k != 1 else im
            sheet.alpha_composite(c, (x, y + rh - c.height))
            if labels: text(dr, (x + 1, y + rh - 12), labels[i], GREY)
            x += c.width + gap
        y += rh + gap + 2 * bgpad
    return y, rows

PICK = {'bunny': [1, 3, 4, 7, 9], 'proud': [0, 2, 4, 5, 7, 9]}
text(dr, (4, 3), '모션캡처(BVH) → 도트 시험'); text(dr, (210, 3), '60fps · 12장 고름 · 과장 ×1.3/×1.6', GREY)
y = 20
TITLES = {'bunny': ('토끼 귀 몸짓 · 해골 전사 · 남서(앞 3/4)', 'sk', True),
          'proud': ('자신만만 설득 · 인간 전사 · 남동(앞 3/4)', 'hum', False)}
for name in ('bunny', 'proud'):
    title, bn, isrig = TITLES[name]
    info, real, ticks = timing(name)
    b = load_bvh(D + MOTIONS[name]['bvh']); mo, meta = coco18(b, MOTIONS[name]['facing'], info['pitch'])
    fr = frames(name); base = Image.open(D + f'quant/{bn}_base_qo.png').convert('RGBA')
    dr.line([(4, y), (W - 5, y)], fill=GREY); y += 3
    text(dr, (4, y), title, HI)
    text(dr, (262, y), f'{len(b.frames)}프레임 {len(b.frames) * b.frame_time:.1f}초', GREY); y += 15
    # A: mocap stick key poses (12 x 36)
    text(dr, (4, y), '① 모션캡처 뼈대 (고른 12장 · 초)', INK); y += 14
    cw = 36; ch = 46
    for i, t in enumerate(info['frames']):
        sheet.alpha_composite(stick_cell(mo, t, meta['height'], cw - 1, ch), (4 + i * cw, y))
        text(dr, (4 + i * cw + 1, y + ch), f'{info["times"][i]:.1f}'[:4], GREY)
    y += ch + 13
    # B: retargeted skeleton over the sprite (1x)
    text(dr, (4, y), '② 도트 몸에 옮긴 뼈대 (1배)', INK); y += 14
    rig = json.load(open(D + 'skel/rig_sk_sw.json')) if isrig else None
    kps = json.load(open(D + f'skel/{name}_keys.json'))['keypoints']
    box = (22, 18, 76, 86) if isrig else (34, 32, 69, 86)
    cells = [overlay_cell(base, k, rig, box) for k in kps]
    y, _ = pack(cells, 4, y, W - 8, 1)
    # C: generated 1x on grass (tight crops)
    text(dr, (4, y), '③ 생성 결과 · 1배 (잔디)', INK); y += 15
    u = [f.getbbox() for f in fr]; top = min(bb[1] for bb in u) - 1; bot = max(bb[3] for bb in u) + 1
    crops = [f.crop((bb[0] - 1, top, bb[2] + 1, bot)) for f, bb in zip(fr, u)]
    y, _ = pack(crops, 7, y + 3, W - 14, 3, bg=True, bgpad=3)
    # D: 2x
    pick = PICK[name]
    text(dr, (4, y), f'④ 2배 · 대표 {len(pick)}장 (번호 = 생성 순서)', INK); y += 15
    y, _ = pack([crops[i] for i in pick], 4, y, W - 8, 6, k=2, labels=[str(i + 1) for i in pick])
    y += 2
print('used height', y, 'of', H)
sheet.save(D + 'work/mocap_sheet_1x.png'); sheet.resize((W * 3, H * 3), Image.NEAREST).save(D + 'mocap_sheet.png')
