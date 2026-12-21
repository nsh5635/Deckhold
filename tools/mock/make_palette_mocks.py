"""팔레트 결정용 시안 3장 + 수치(JSON) 만들기.
사용: python3 tools/mock/make_palette_mocks.py
출력: docs/mock/palette_A_meadow.png, palette_B_other_arenas.png, palette_C_fx16.png, numbers.json
모든 그림은 440x956(1px=1도트)에 그린 뒤 NEAREST 3배 → 1320x2868 (아이폰 17 Pro Max)."""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..'))
from palette_lib import ROOT, hex_to_rgb, load_palette, nearest_index, oklab, palette_rgb, rgb_to_hex  # noqa: E402

OUT = os.path.join(ROOT, 'docs', 'mock')
MAPS = '/home/claude/realmblitz/art/maps_px'
FONT = os.path.join(ROOT, 'game', 'ui', 'fonts', 'Galmuri11-Bold.ttf')
W, H, SCALE = 440, 956, 3

BG = (28, 28, 33)
PANEL = (40, 40, 47)
FG = (236, 236, 236)
DIM = (150, 150, 160)
ACC = (255, 210, 90)

# ---------------------------------------------------------------- colour helpers
_M1i = np.array([[4.0767416621, -3.3077115913, 0.2309699292],
                 [-1.2684380046, 2.6097574011, -0.3413193965],
                 [-0.0041960863, -0.7034186147, 1.7076147010]])
_M2i = np.array([[1.0, 0.3963377774, 0.2158037573],
                 [1.0, -0.1055613458, -0.0638541728],
                 [1.0, -0.0894841775, -1.2914855480]])


def oklab_to_rgb(lab):
    lms = (np.asarray(lab, float) @ _M2i.T) ** 3
    lin = np.clip(lms @ _M1i.T, 0, 1)
    c = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)
    return np.clip(np.round(c * 255), 0, 255).astype(np.uint8)


def remap(img_rgb, pal_rgb):
    """→ (remapped rgb, per-pixel OKLab error)."""
    h, w = img_rgb.shape[:2]
    lab = oklab(img_rgb.reshape(-1, 3))
    pl = oklab(pal_rgb)
    idx = nearest_index(lab, pl)
    err = np.sqrt(((lab - pl[idx]) ** 2).sum(1))
    return pal_rgb[idx].reshape(h, w, 3), err.reshape(h, w)


def kmeans_addon(lab, weight, k=8, iters=30, seed=0):
    rng = np.random.default_rng(seed)
    # k-means++ (weighted)
    cent = [lab[rng.choice(len(lab), p=weight / weight.sum())]]
    for _ in range(k - 1):
        d = np.min(((lab[:, None, :] - np.array(cent)[None]) ** 2).sum(-1), 1) * weight
        cent.append(lab[rng.choice(len(lab), p=d / d.sum())])
    cent = np.array(cent)
    for _ in range(iters):
        a = nearest_index(lab, cent)
        for j in range(k):
            m = a == j
            if m.any():
                cent[j] = (lab[m] * weight[m, None]).sum(0) / weight[m].sum()
    return cent


# ---------------------------------------------------------------- drawing helpers
_fonts = {}


def font(size=12):
    if size not in _fonts:
        _fonts[size] = ImageFont.truetype(FONT, size)
    return _fonts[size]


def text(im, xy, s, fill=FG, size=12, anchor='la'):
    """1비트 마스크로 그림 (안티에일리어싱 없음)."""
    f = font(size)
    l, t, r, b = f.getbbox(s, anchor=anchor)
    mask = Image.new('1', (r - l + 2, b - t + 2), 0)
    d = ImageDraw.Draw(mask)
    d.fontmode = '1'
    d.text((-l + 1, -t + 1), s, fill=1, font=f, anchor=anchor)
    im.paste(Image.new('RGB', mask.size, fill), (xy[0] + l - 1, xy[1] + t - 1), mask)
    return r - l  # width


def text_w(s, size=12):
    l, t, r, b = font(size).getbbox(s)
    return r - l


def text_c(im, cx, y, s, fill=FG, size=12):
    text(im, (cx - text_w(s, size) // 2, y), s, fill, size)


def rect(im, box, fill):
    ImageDraw.Draw(im).rectangle(box, fill=fill)


def swatch(im, x, y, rgb, s=8, border=(0, 0, 0)):
    rect(im, (x, y, x + s - 1, y + s - 1), tuple(int(v) for v in rgb))


def frame(im, x, y, w, h, col=(70, 70, 80)):
    ImageDraw.Draw(im).rectangle((x - 1, y - 1, x + w, y + h), outline=col)


def finish(im, name):
    assert im.size == (W, H)
    big = im.resize((W * SCALE, H * SCALE), Image.NEAREST)
    p = os.path.join(OUT, name)
    big.save(p)
    print('wrote', p, big.size)


def load_map(name):
    return np.array(Image.open(os.path.join(MAPS, name)).convert('RGB'))


# ---------------------------------------------------------------- data
# 시안은 결정 전(64색) 기준: master68 의 앞 64색만 씀. 예전 bright16 = 64색 중 OKLab 밝기 상위 16색.
COLORS = load_palette()[:64]
PAL64 = palette_rgb(COLORS)
NOTEAM = palette_rgb([c for c in COLORS if c['group'] != 'team'])
_L = oklab(PAL64)[:, 0]
BRIGHT16 = [COLORS[i] for i in sorted(np.argsort(-_L, kind='stable')[:16].tolist())]
ORDER = [i for i in json.load(open(os.path.join(ROOT, 'game', 'data', 'palette', 'palette.json'), encoding='utf-8'))['preview_order'] if i < 64]

numbers = {}


# ================================================================ image A
def image_a():
    m = load_map('full_map_v5.png')
    q, err = remap(m, NOTEAM)
    cx, cy = 180, 40
    crop_o = m[cy:cy + 400, cx:cx + 200]
    crop_q = q[cy:cy + 400, cx:cx + 200]
    e_all = float(err.mean())
    e_crop = float(err[cy:cy + 400, cx:cx + 200].mean())
    used = len(np.unique(q.reshape(-1, 3), axis=0))
    numbers['meadow'] = {'mean_err_full': e_all, 'mean_err_crop': e_crop, 'colours_used': used,
                         'p95_err_full': float(np.percentile(err, 95))}

    im = Image.new('RGB', (W, H), BG)
    text(im, (14, 12), '초원: 원본 / 64색', FG, 12)
    text(im, (14, 30), '같은 자리 200x400 · 팀색 5개 빼고 59색으로 바꿈', DIM, 12)
    y0 = 58
    x1, x2 = 14, 226
    text_c(im, x1 + 100, y0, '원본', FG)
    text_c(im, x2 + 100, y0, '64색', ACC)
    y1 = y0 + 18
    for x, c in ((x1, crop_o), (x2, crop_q)):
        frame(im, x, y1, 200, 400)
        im.paste(Image.fromarray(c), (x, y1))

    # 2x zoom of a detail (castle gate + flowers)
    zy = y1 + 400 + 16
    text(im, (14, zy), '확대 2배 (성문·꽃·길)', DIM, 12)
    zx, zyy, zw, zh = 10, 70, 100, 150  # inside crop
    zy2 = zy + 16
    for x, c in ((x1, crop_o), (x2, crop_q)):
        part = Image.fromarray(c[zyy:zyy + zh, zx:zx + zw]).resize((zw * 2, zh * 2), Image.NEAREST)
        frame(im, x, zy2, zw * 2, zh * 2)
        im.paste(part, (x, zy2))

    # swatches 64 (preview order), 16 per row, 8px, pitch 10 → 160 wide ... use 32 per row pitch 12
    sy = zy2 + zh * 2 + 18
    text(im, (14, sy), 'master64 (뒤 5칸 = 팀색, 이번엔 안 씀)', DIM, 12)
    sy += 16
    for n, i in enumerate(ORDER):
        r, cidx = divmod(n, 32)
        x = 14 + cidx * 13
        y = sy + r * 13
        swatch(im, x, y, PAL64[i], 10)
        if COLORS[i]['group'] == 'team':
            ImageDraw.Draw(im).line((x, y + 11, x + 9, y + 11), fill=DIM)
    ey = sy + 2 * 13 + 14
    text(im, (14, ey), '평균 오차(OKLab) 전체 지도 %.4f · 위 조각 %.4f' % (e_all, e_crop), FG, 12)
    text(im, (14, ey + 16), '실제로 쓰인 색 %d개 / 59개' % used, DIM, 12)
    numbers['_layout_A_bottom'] = ey + 30
    finish(im, 'palette_A_meadow.png')


# ================================================================ image B
ARENAS = [('눈', 'snow', 'snow_map.png'), ('용암', 'lava', 'lava_map.png'), ('사막', 'desert', 'desert_map.png')]
CROP_B = (318, 545, 130, 180)  # x, y, w, h — 폭포·강·땅


def image_b():
    im = Image.new('RGB', (W, H), BG)
    text(im, (14, 12), '눈·용암·사막', FG, 12)
    text(im, (14, 30), '같은 자리 130x180 · 오차 = 지도 전체 평균(OKLab)', DIM, 12)
    xs = [12, 155, 298]
    heads = [('원본', FG), ('64색만', ACC), ('64색+전장 8색', ACC)]
    hy = 52
    for x, (s, c) in zip(xs, heads):
        text_c(im, x + 65, hy, s, c, 12)
    y = hy + 24
    cx, cy, cw, ch = CROP_B
    for label, key, fn in ARENAS:
        m = load_map(fn)
        q1, e1 = remap(m, NOTEAM)
        lab = oklab(m.reshape(-1, 3))
        ef = e1.reshape(-1)
        thr = np.percentile(ef, 80)
        sel = ef >= thr
        # 같은 색 묶기 (속도) — 고유색과 개수
        cols, inv, cnt = np.unique(m.reshape(-1, 3)[sel], axis=0, return_inverse=True, return_counts=True)
        clab = oklab(cols)
        cerr = np.zeros(len(cols))
        np.add.at(cerr, inv.reshape(-1), ef[sel])
        cent = kmeans_addon(clab, cerr)  # 가중치 = 개수 x 오차 합
        add = oklab_to_rgb(cent)
        add = add[np.argsort(oklab(add)[:, 0])]
        pal2 = np.concatenate([NOTEAM, add])
        q2, e2 = remap(m, pal2)
        numbers[key] = {'mean_err_64': float(e1.mean()), 'mean_err_64p8': float(e2.mean()),
                        'p95_err_64': float(np.percentile(e1, 95)), 'p95_err_64p8': float(np.percentile(e2, 95)),
                        'addon8': [rgb_to_hex(c) for c in add]}
        text(im, (12, y), label, FG, 12)
        y += 17
        for x, img in zip(xs, (m, q1, q2)):
            frame(im, x, y, cw, ch)
            im.paste(Image.fromarray(img[cy:cy + ch, cx:cx + cw]), (x, y))
        y += ch + 6
        # numbers under col 2 and 3
        text(im, (xs[1], y), '오차 %.4f' % e1.mean(), FG, 12)
        text(im, (xs[2], y), '오차 %.4f' % e2.mean(), FG, 12)
        pct = (1 - e2.mean() / e1.mean()) * 100
        text(im, (xs[0], y), '줄어듦 %d%%' % round(pct), DIM, 12)
        y += 16
        text(im, (xs[0], y + 1), '전장 8색', DIM, 12)
        for j, c in enumerate(add):
            swatch(im, xs[1] + j * 16, y, c, 12)
        y += 22 + 30
    numbers['_layout_B_bottom'] = y
    finish(im, 'palette_B_other_arenas.png')


# ================================================================ image C
# 제안 fx16: (hex, 역할, master64 에서 가져올 index 또는 None=새 색)
FX16 = [
    ('4c2728', '불 어둠', 28),
    ('c83c3c', '불 빨강', 46),
    ('ff4433', '빨강팀·불', 61),
    ('ff8a1e', '불 주황', None),
    ('e6b43c', '불 노랑·금', 48),
    ('aa7828', '금 그림자', 49),
    ('fff1b0', '빛·불 심지', 63),
    ('f5f5eb', '흰색', 42),
    ('184c95', '얼음 깊음', 25),
    ('3491cf', '얼음 중간', 12),
    ('2f6bff', '파랑팀', 59),
    ('5ee0ff', '얼음 청록', None),
    ('c8f6ff', '얼음 밝음', None),
    ('6e3278', '독 어둠', 45),
    ('a0b94b', '독 중간', 53),
    ('b4f03c', '독 형광', None),
]


def fx_roles():
    return {k: hex_to_rgb(h) for k, (h, _, _) in zip(range(16), FX16)}


def _pts(cx, cy, r, n, rot=0.0):
    a = np.linspace(0, 2 * np.pi, n, endpoint=False) + rot
    return np.stack([cx + r * np.cos(a), cy + r * np.sin(a)], 1)


def draw_fire():
    """32x32, 값 = fx16 index, -1 = 투명."""
    g = -np.ones((32, 32), int)
    yy, xx = np.mgrid[0:32, 0:32]
    dx, dy = xx - 15.5, yy - 15.5
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    # 손으로 정한 불꽃 혀 9개 (각도별 반지름)
    tongue = 11 + 3.5 * np.abs(np.sin(ang * 4.5)) + 1.5 * np.sin(ang * 2 + 1)
    g[r < tongue] = 0          # 어둠 빨강 테두리
    g[r < tongue - 2] = 1      # 빨강
    g[r < tongue - 4] = 3      # 주황
    g[r < tongue * 0.45] = 4   # 노랑
    g[r < 4.2] = 6             # 심지
    g[r < 2.2] = 7             # 흰
    # 튀는 불똥
    for x, y, c in ((3, 6, 3), (28, 4, 4), (29, 26, 3), (4, 28, 1), (15, 1, 4), (1, 16, 3)):
        g[y, x] = c
    return g


def draw_ice():
    g = -np.ones((32, 32), int)
    yy, xx = np.mgrid[0:32, 0:32]
    dx, dy = xx - 15.5, yy - 15.5
    for k, L in enumerate([15.5, 11, 15.5, 11, 15.5, 11, 15.5, 11]):
        a = k * np.pi / 4 + np.pi / 8 * 0
        ux, uy = np.cos(a), np.sin(a)
        t = dx * ux + dy * uy           # 축 방향
        s = np.abs(-dx * uy + dy * ux)  # 옆 방향
        width = np.clip((L - t) / L, 0, 1) * (4.6 if L > 12 else 3.4)
        body = (t > 0) & (t < L) & (s < width)
        edge = body & (s >= width - 1.0)
        g[body] = np.where(g[body] < 0, 11, g[body])
        g[edge & (g == 11)] = 8
        hl = body & (s < 0.6) & (t > 2) & (t < L - 3)
        g[hl] = 12
    r = np.hypot(dx, dy)
    g[r < 4.5] = 9
    g[r < 3] = 12
    g[r < 1.5] = 7
    for x, y in ((6, 3), (26, 28), (3, 21), (28, 9)):
        g[y, x] = 12
    return g


def draw_spark():
    g = -np.ones((32, 32), int)
    yy, xx = np.mgrid[0:32, 0:32]
    dx, dy = np.abs(xx - 15.5), np.abs(yy - 15.5)
    # 4갈래 별 (마름모 두 개)
    star = (dx * 3 + dy < 16) | (dy * 3 + dx < 16)
    g[star] = 2
    g[(dx * 3 + dy < 12) | (dy * 3 + dx < 12)] = 4
    g[(dx * 3 + dy < 7) | (dy * 3 + dx < 7)] = 6
    g[(dx + dy) < 3] = 7
    # 대각 파편
    for k in range(5, 12):
        if k % 2:
            for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
                x, y = int(15.5 + sx * k), int(15.5 + sy * k)
                g[y, x] = 4 if k < 9 else 2
    return g


def image_c():
    roles = [hex_to_rgb(h) for h, _, _ in FX16]
    roles_np = np.array(roles, dtype=np.uint8)
    cur = palette_rgb(BRIGHT16)
    # 지금 팔레트로 그릴 때: 제안 색 → bright16 중 가장 가까운 색
    cur_map = cur[nearest_index(oklab(roles_np), oklab(cur))]

    # 제안색과 master64 거리
    lab64 = oklab(PAL64)
    info = []
    for h, role, src in FX16:
        lab = oklab(np.array([hex_to_rgb(h)]))
        d = np.sqrt(((lab64 - lab) ** 2).sum(1))
        j = int(d.argmin())
        info.append({'hex': h, 'role': role, 'from_master64': src, 'nearest_master64': j,
                     'nearest_hex': COLORS[j]['hex'], 'dist': float(d[j])})
    numbers['fx16'] = info
    numbers['fx16_new_count'] = sum(1 for _, _, s in FX16 if s is None)

    im = Image.new('RGB', (W, H), BG)
    text(im, (14, 12), '이펙트 16색: 지금 / 제안', FG, 12)
    text(im, (14, 30), '지금 = bright16(밝은 16색, 빨강·파랑 없음)', DIM, 12)
    y0 = 54
    lx, rx = 14, 200
    text(im, (lx, y0), '지금', FG, 12)
    text(im, (rx, y0), '제안', ACC, 12)
    y = y0 + 20
    rowh = 19
    for n, c in enumerate(BRIGHT16):
        yy = y + n * rowh
        swatch(im, lx, yy, hex_to_rgb(c['hex']), 13)
        text(im, (lx + 19, yy + 1), c['hex'], FG, 12)
        text(im, (lx + 74, yy + 1), '#%d' % c['index'], DIM, 12)
    for n, (h, role, src) in enumerate(FX16):
        yy = y + n * rowh
        swatch(im, rx, yy, hex_to_rgb(h), 13)
        text(im, (rx + 19, yy + 1), h, FG, 12)
        if src is None:
            tx = rx + 72
            tw = text_w('새 색', 12)
            rect(im, (tx, yy - 1, tx + tw + 4, yy + 13), (200, 50, 50))
            text(im, (tx + 2, yy + 1), '새 색', (255, 255, 255), 12)
            text(im, (rx + 112, yy + 1), role, FG, 12)
        else:
            text(im, (rx + 74, yy + 1), '#%d' % src, DIM, 12)
            text(im, (rx + 112, yy + 1), role, FG, 12)
    y = y + 16 * rowh + 6
    nnew = numbers['fx16_new_count']
    text(im, (rx, y), '새 색 %d개 · 나머지 %d개는 master64' % (nnew, 16 - nnew), ACC, 12)
    text(im, (lx, y), '빨강 0 · 파랑 0', DIM, 12)

    # 이펙트 비교
    effects = [('불꽃', draw_fire()), ('얼음', draw_ice()), ('타격', draw_spark())]
    m = load_map('full_map_v5.png')
    # 풀밭 띠: 지도 왼쪽 아래 풀밭에서 잘라 64색으로
    gq, _ = remap(m, NOTEAM)
    y += 30
    for title, cols, col in (('지금 팔레트로 (bright16)', cur_map, FG), ('제안 팔레트로 (fx16)', roles_np, ACC)):
        text(im, (14, y), title, col, 12)
        y += 18
        sh = 88
        strip = gq[GRASS_Y:GRASS_Y + sh // 2, GRASS_X:GRASS_X + 206]
        strip = np.array(Image.fromarray(strip).resize((412, sh), Image.NEAREST))
        im.paste(Image.fromarray(strip), (14, y))
        frame(im, 14, y, 412, sh)
        for k, (name, g) in enumerate(effects):
            spr = np.zeros((32, 32, 4), np.uint8)
            mask = g >= 0
            spr[mask, :3] = cols[g[mask]]
            spr[mask, 3] = 255
            s = Image.fromarray(spr, 'RGBA').resize((64, 64), Image.NEAREST)
            ex = 14 + 40 + k * 128
            im.paste(s, (ex, y + 12), s)
        y += sh + 4
        for k, (name, g) in enumerate(effects):
            text_c(im, 14 + 40 + k * 128 + 32, y, name, DIM, 12)
        y += 26
    y = note_c(im, y + 6)
    numbers['_layout_C_bottom'] = y
    finish(im, 'palette_C_fx16.png')


def note_c(im, y):
    text(im, (14, y), '고른 이유', FG, 12)
    y += 20
    lines = [
        ('불', '어둠빨강→빨강→빨강팀→주황(새)→금→심지→흰'),
        ('얼음', '물 파랑 2개 + 청록·밝은 얼음(새) + 흰'),
        ('금빛', '금 · 금 그림자 · 심지색(빛)'),
        ('독', '보라 어둠 + 풀색 중간 + 형광 연두(새)'),
        ('팀', '빨강팀 ff4433 · 파랑팀 2f6bff 그대로'),
    ]
    for k, v in lines:
        text(im, (14, y), k, ACC, 12)
        text(im, (58, y), v, FG, 12)
        y += 18
    y += 6
    text(im, (14, y), '새 색 = master64 에 가까운 색이 없음', DIM, 12)
    y += 18
    text(im, (14, y), '(OKLab 거리 0.058~0.120)', DIM, 12)
    return y + 18


GRASS_X, GRASS_Y = 0, 0  # set in main after search


def find_grass():
    """64색 초원 지도에서 풀만 있는 206x44 띠 찾기."""
    m = load_map('full_map_v5.png')
    q, _ = remap(m, NOTEAM)
    grass_rgb = palette_rgb([COLORS[i] for i in (3, 4, 5, 7, 8, 11, 13, 53, 54, 56, 57)])
    isg = (q.reshape(-1, 1, 3) == grass_rgb[None]).all(2).any(1).reshape(q.shape[:2])
    best = None
    ii = isg.astype(np.int32).cumsum(0).cumsum(1)
    ii = np.pad(ii, ((1, 0), (1, 0)))
    hh, ww = 44, 206
    for y in range(0, q.shape[0] - hh, 4):
        for x in range(0, q.shape[1] - ww, 4):
            s = 0
            for k in range(3):  # 이펙트 3개가 놓일 32x32 자리 + 띠 전체
                x0, y0 = x + 20 + 64 * k, y + 6
                s += 3 * (ii[y0 + 32, x0 + 32] - ii[y0, x0 + 32] - ii[y0 + 32, x0] + ii[y0, x0])
            s += ii[y + hh, x + ww] - ii[y, x + ww] - ii[y + hh, x] + ii[y, x]
            if best is None or s > best[0]:
                best = (s, x, y)
    return best[1], best[2], best[0] / (hh * ww + 9 * 32 * 32)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    GRASS_X, GRASS_Y, frac = find_grass()
    numbers['grass_strip'] = {'x': GRASS_X, 'y': GRASS_Y, 'grass_fraction': frac}
    image_a()
    image_b()
    image_c()
    with open(os.path.join(OUT, 'numbers.json'), 'w', encoding='utf-8') as f:
        json.dump(numbers, f, ensure_ascii=False, indent=1)
    print(json.dumps(numbers, ensure_ascii=False, indent=1))
