"""glb_sheet.png: 440x956 (1x) -> x3 nearest 1320x2868 (iPhone 17 Pro Max). Galmuri11-Bold 12 only, 1-bit."""
import sys, os, json
sys.path.insert(0, '/home/claude/deckhold/art_test/two_heads_duel'); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import grass, text, BG, INK, HI, hx
from PIL import Image, ImageDraw
import numpy as np
import make_poses as mp
D = mp.D
W, H = 440, 956
GREY = hx('9a9aa4'); CELLBG = (40, 38, 48, 255)
sheet = Image.new('RGBA', (W, H), BG); dr = ImageDraw.Draw(sheet)
LINES = mp.LINES
def lc(c): return (255, 96, 72, 255) if 'RIGHT' in c else (90, 180, 255, 255) if 'LEFT' in c else (245, 245, 235, 255)

def strip(n):
    st = Image.open(D + f'quant/{n}_strip_qo.png').convert('RGBA'); return [st.crop((96 * i, 0, 96 * i + 96, 96)) for i in range(st.width // 96)]

def stick_cells(name, w, h):
    info, pa, rx, M, mo, sp = mp.run(name)
    keys = info['frames']; height = M['axes'][3]
    sc = (h - 6) / (height * 1.15)
    allx = np.concatenate([mo[k][keys, 0] for k in mp.LINES[0][:1] + ('pelvis',)])
    out = []
    for t in keys:
        im = Image.new('RGBA', (w, h), CELLBG); d = ImageDraw.Draw(im)
        ox = w / 2 - mo['pelvis'][keys[0], 0] * sc; oy = h - 3 - max(mo['RIGHT LEG'][keys[0], 1], mo['LEFT LEG'][keys[0], 1]) * sc
        P = lambda q: (round(ox + mo[q][t, 0] * sc), round(oy + mo[q][t, 1] * sc))
        for a, c in sorted(LINES, key=lambda l: mo[l[0]][t, 2] + mo[l[1]][t, 2]): d.line([P(a), P(c)], fill=lc(c))
        d.line([P('w_hilt'), P('w_tip')], fill=(255, 60, 200, 255))
        hc = P('head_c'); r = max(2, round(0.085 * height * sc)); d.ellipse([hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r], outline=(245, 245, 235, 255))
        out.append(im)
    return info, out

def union_box(frames, pad=1):
    bb = [f.getbbox() for f in frames]
    return (min(b[0] for b in bb) - pad, min(b[1] for b in bb) - pad, max(b[2] for b in bb) + pad, max(b[3] for b in bb) + pad)

def row(cells, x0, y, gap, outline=(), labels=None, grassbg=False):
    x = x0; hmax = max(c.height for c in cells)
    for i, c in enumerate(cells):
        if grassbg:
            g = grass(c.width, c.height, grid=True); g.alpha_composite(c); c = g
        sheet.alpha_composite(c, (x, y))
        if i in outline: dr.rectangle([x - 1, y - 1, x + c.width, y + c.height], outline=HI)
        if labels: text(dr, (x + 1, y + c.height - 12), labels[i], GREY)
        x += c.width + gap
    return y + hmax

MOT = [
    ('walk', '1. 인간 걷기 Walk_Loop · 북동', 'hum'),
    ('combo', '2. 인간 칼 연속공격 Sword_Regular_Combo · 북동', 'hum'),
    ('zwalk', '3. 해골 좀비걸음 Zombie_Walk_Fwd_Loop · 남서', 'sk'),
    ('knock', '4. 해골 넉백 Hit_Knockback · 남서', 'sk'),
]
SUB = {
    'walk': '8장 = 한 걸음 주기 1.33초 (27틱), 이어짐',
    'combo': '13장, 원본 0.30~2.30초 · 노랑 = 타격(4·10번째)',
    'zwalk': '8장 = 한 주기 1.33초 (27틱), 이어짐',
    'knock': '9장, 원본 0.00~0.62초 (13틱)',
}
y = 4
text(dr, (6, y), '전투 모션(GLB) → 2등신 도트 시험', INK); y += 16
text(dr, (6, y), '위: 모션캡처 뼈대(분홍=무기)  아래: 생성 1배, 24도트 칸', GREY); y += 18
for name, title, kind in MOT:
    info = json.load(open(D + f'skel/{name}_keys.json'))
    text(dr, (6, y), title, INK); y += 14
    text(dr, (6, y), SUB[name], GREY); y += 15
    fr = strip(name); n = len(fr)
    bx = union_box(fr); cw, ch = bx[2] - bx[0], bx[3] - bx[1]
    per = max(1, min(n, (W - 12 + 3) // (cw + 3)))
    sw = min(32, (W - 12) // n - 2); _, sticks = stick_cells(name, sw, 40)
    y = row(sticks, 6, y, 2) + 3
    hits = info.get('hit_key_index', [])
    crops = [f.crop(bx) for f in fr]
    for r0 in range(0, n, per):
        y = row(crops[r0:r0 + per], 6, y, 3, outline=[i - r0 for i in hits if r0 <= i < r0 + per], grassbg=True,
                labels=None) + 3
    y += 6
# bottom strip: mocap hit frames vs hand-authored duel hit frames
text(dr, (6, y), '타격 장 비교', INK); y += 15
mc_ = strip('combo'); hits = json.load(open(D + 'skel/combo_keys.json'))['hit_key_index']
duel = Image.open('/home/claude/deckhold/art_test/two_heads_duel/quant/hum_strip_qo.png').convert('RGBA')
dh = [duel.crop((96 * i, 0, 96 * i + 96, 96)) for i in (3, 8)]
A = [mc_[i] for i in hits] ; bx = union_box(A + dh)
cells = [c.crop(bx) for c in A + dh]
x0 = 6; cw = bx[2] - bx[0]
text(dr, (x0, y), '모션캡처', GREY); text(dr, (x0 + 2 * (cw + 3) + 14, y), '손으로 잡은 자세', GREY); y += 14
for i, c in enumerate(cells):
    g = grass(c.width, c.height, grid=True); g.alpha_composite(c)
    x = x0 + i * (cw + 3) + (14 if i >= 2 else 0); sheet.alpha_composite(g, (x, y)); dr.rectangle([x - 1, y - 1, x + c.width, y + c.height], outline=HI)
y += cells[0].height + 4
text(dr, (6, y), '모캡: 찌르기 2번(같은 방향)  손: X자 베기', GREY); y += 14
print('used height', y)
sheet.save(D + 'work/glb_sheet_1x.png')
sheet.resize((W * 3, H * 3), Image.NEAREST).save(D + 'glb_sheet.png')
