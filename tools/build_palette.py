"""master68 팔레트를 만듦: 예전 RealmBlitz B맵 팔레트 59색(unitpal.npy) + 팀 색 5개 + 이펙트 새 색 4개.
출력: game/data/palette/ master68.hex · .gpl · .png(68x1) · master68_preview.png · palette.json
사용: python3 tools/build_palette.py [--src /home/claude/realmblitz/tools/px_units/unitpal.npy]
      python3 tools/build_palette.py --arena snow   # arena_snow.hex 검사만 (master68 파일은 안 바꿈)"""
import argparse
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from palette_lib import (BASE_COUNT, FX_GROUP, MASTER_NAME, PALETTE_DIR, ROOT, TEAM_GROUP, hex_to_rgb,
                         load_arena, oklab, rgb_to_hex)

DEFAULT_SRC = '/home/claude/realmblitz/tools/px_units/unitpal.npy'
FONT = os.path.join(ROOT, 'game', 'ui', 'fonts', 'Galmuri11-Bold.ttf')

# 59색 각각의 그룹 (unitpal.npy 순서 그대로; 0~39 = 초원 B맵에서 뽑은 지형색, 40~58 = 유닛용 추가색)
GROUPS_59 = [
    'sand', 'sand', 'grass', 'grass', 'grass', 'grass', 'dirt', 'grass',      # 0-7
    'grass', 'dirt', 'stone', 'grass', 'water', 'grass', 'water', 'grass',    # 8-15
    'dirt', 'dirt', 'stone', 'dirt', 'stone', 'grass', 'grass', 'grass',      # 16-23
    'grass', 'water', 'grass', 'red', 'red', 'shadow', 'grass', 'water',      # 24-31
    'shadow', 'water', 'shadow', 'shadow', 'shadow', 'shadow', 'shadow', 'shadow',  # 32-39
    'skin', 'skin', 'snow', 'metal', 'purple', 'purple', 'red', 'red',        # 40-47
    'gold', 'gold', 'metal', 'shadow', 'metal', 'grass', 'grass', 'grass',    # 48-55
    'grass', 'grass', 'grass',                                                # 56-58
]

# 팀 색 5개 (59~63; OKLab 기준 지형 59색과 최소 0.068 이상 떨어짐; 59색끼리 가장 가까운 쌍은 0.023)
TEAM = [
    ('2f6bff', 'team_blue_mid'),    # 물색(2b73bc)보다 훨씬 진한 채도 C0.23 → 물과 구별
    ('2a2fc0', 'team_blue_dark'),   # 남보라 쪽으로 돌린 진한 파랑, 깊은 물(184c95)과 0.094
    ('ff4433', 'team_red_mid'),     # 맵 빨강(c83c3c)보다 밝고 채도 높은 주홍빨강
    ('b4144a', 'team_red_dark'),    # 크림슨 쪽 진한 빨강, 지붕 빨강(8c2828·852638)과 구별
    ('fff1b0', 'neutral_highlight'),  # 흰금색 하이라이트(왕관·선택 테두리·승리), 맵 크림색보다 밝음
]

# 이펙트 새 색 4개 (64~67; 2026-12-21 결정 = 2안). 유닛·타일·건물에는 쓰지 않음.
FX_NEW = [
    ('ff8a1e', 'fx_fire_orange'),
    ('5ee0ff', 'fx_ice_cyan'),
    ('c8f6ff', 'fx_ice_light'),
    ('b4f03c', 'fx_poison_neon'),
]

# fx16: 이펙트가 쓸 수 있는 16색 (불 7 · 흰 1 · 얼음 5 · 독 3). 예전 bright16 규칙을 대신함.
FX16 = ['4c2728', 'c83c3c', 'ff4433', 'ff8a1e', 'e6b43c', 'aa7828', 'fff1b0', 'f5f5eb',
        '184c95', '3491cf', '2f6bff', '5ee0ff', 'c8f6ff', '6e3278', 'a0b94b', 'b4f03c']

GROUP_ORDER = ['shadow', 'water', 'grass', 'dirt', 'sand', 'stone', 'metal', 'snow',
               'skin', 'red', 'purple', 'gold']


def build(src):
    p59 = np.load(src).astype(int)
    assert p59.shape == (59, 3), p59.shape
    hexes = [rgb_to_hex(c) for c in p59] + [t[0] for t in TEAM] + [t[0] for t in FX_NEW]
    groups = GROUPS_59 + [TEAM_GROUP] * len(TEAM) + [FX_GROUP] * len(FX_NEW)
    names = [''] * 59 + [t[1] for t in TEAM] + [t[1] for t in FX_NEW]
    assert len(hexes) == BASE_COUNT + len(FX_NEW) == 68
    assert len(set(hexes)) == len(hexes), 'duplicate colour'
    assert len(FX16) == 16 and len(set(FX16)) == 16 and set(FX16) <= set(hexes), 'fx16 must be 16 master colours'
    assert set(t[0] for t in FX_NEW) <= set(FX16)
    lab = oklab(np.array([hex_to_rgb(h) for h in hexes]))
    colors = []
    for i, h in enumerate(hexes):
        src_txt = ('realmblitz unitpal.npy[%d]' % i if i < 59 else
                   'deckhold team colour' if i < BASE_COUNT else 'deckhold fx colour (2026-12-21, 2안)')
        colors.append({'index': i, 'hex': h, 'group': groups[i], 'name': names[i] or '%s_%02d' % (groups[i], i),
                       'oklab_L': round(float(lab[i, 0]), 4), 'fx16': h in FX16, 'source': src_txt})
    return colors, lab


def preview_rows(colors):
    """미리보기 줄: 그룹마다 한 줄(어두움→밝음), 그다음 팀 줄, 그다음 fx 새 색 줄."""
    rows = []
    for g in GROUP_ORDER:
        rows.append((g, sorted([c for c in colors if c['group'] == g], key=lambda c: c['oklab_L'])))
    rows.append(('team', [c for c in colors if c['group'] == TEAM_GROUP]))
    rows.append(('fx new', [c for c in colors if c['group'] == FX_GROUP]))
    assert sum(len(r[1]) for r in rows) == len(colors), 'preview misses a group'
    return rows


def draw_preview(colors, path):
    rows = preview_rows(colors)
    cell, gap, label_w, per_row, pad = 28, 4, 64, 11, 8
    row_h = cell + 14  # 칸 아래에 색 번호
    font = ImageFont.truetype(FONT, 12) if os.path.exists(FONT) else ImageFont.load_default()
    lines = []  # (label, cells, section)  section 0=바탕 1=팀 2=fx
    for label, cs in rows:
        sec = 1 if label == 'team' else 2 if label == 'fx new' else 0
        for k in range(0, len(cs), per_row):
            lines.append((label if k == 0 else '', cs[k:k + per_row], sec))
    sep = 14  # 구역 사이 간격
    n_sep = 2
    w = pad * 2 + label_w + per_row * (cell + gap)
    h = pad * 2 + len(lines) * row_h + n_sep * sep + 18
    img = Image.new('RGB', (w, h), (58, 56, 66))  # 중간 회색 바탕: 가장 어두운 색도 보이게
    d = ImageDraw.Draw(img)
    y = pad
    prev_sec = 0
    boxes = {}
    for label, cs, sec in lines:
        if sec != prev_sec:
            y += sep
            prev_sec = sec
        col = (255, 255, 255) if sec == 0 else (120, 170, 255) if sec == 1 else (255, 170, 60)
        d.text((pad, y + cell // 2 - 7), label, fill=col, font=font)
        for k, c in enumerate(cs):
            x = pad + label_w + k * (cell + gap)
            d.rectangle([x, y, x + cell - 1, y + cell - 1], fill=hex_to_rgb(c['hex']))
            if c['fx16']:  # fx16 표시: 왼쪽 위 점 (흰 점 + 검은 테두리 → 어떤 색 위에서도 보임)
                d.rectangle([x + 2, y + 2, x + 7, y + 7], fill=(0, 0, 0))
                d.rectangle([x + 3, y + 3, x + 6, y + 6], fill=(255, 255, 255))
            d.text((x + 1, y + cell), str(c['index']), fill=(220, 220, 220), font=font)
            bx = boxes.setdefault(sec, [x, y, x, y])
            bx[0], bx[1] = min(bx[0], x), min(bx[1], y)
            bx[2], bx[3] = max(bx[2], x + cell - 1), max(bx[3], y + row_h - 2)
        y += row_h
    for sec, col in ((1, (120, 170, 255)), (2, (255, 170, 60))):
        if sec in boxes:
            x0, y0, x1, y1 = boxes[sec]
            d.rectangle([x0 - 3, y0 - 3, x1 + 3, y1 + 3], outline=col)
    d.rectangle([pad, y + 4, pad + 5, y + 9], fill=(0, 0, 0))
    d.rectangle([pad + 1, y + 5, pad + 4, y + 8], fill=(255, 255, 255))
    d.text((pad + 10, y), '= fx16  (%s %d colours)' % (MASTER_NAME, len(colors)), fill=(200, 200, 200), font=font)
    img.save(path)
    return [c['index'] for _, cs in rows for c in cs]


def write_outputs(colors, out):
    os.makedirs(out, exist_ok=True)
    hexes = [c['hex'] for c in colors]
    n = len(colors)
    with open(os.path.join(out, MASTER_NAME + '.hex'), 'w') as f:
        f.write('\n'.join(hexes) + '\n')
    with open(os.path.join(out, MASTER_NAME + '.gpl'), 'w') as f:
        f.write('GIMP Palette\nName: Deckhold %s\nColumns: 8\n#\n' % MASTER_NAME)
        for c in colors:
            r, g, b = hex_to_rgb(c['hex'])
            f.write('%3d %3d %3d\t%s\n' % (r, g, b, c['name']))
    strip = Image.new('RGB', (n, 1))
    strip.putdata([hex_to_rgb(h) for h in hexes])
    strip.save(os.path.join(out, MASTER_NAME + '.png'))
    order = draw_preview(colors, os.path.join(out, MASTER_NAME + '_preview.png'))
    meta = {'name': 'Deckhold ' + MASTER_NAME, 'count': n,
            'source': 'indices 0-58 = RealmBlitz tools/px_units/unitpal.npy ("B맵 팔레트") in stored order; '
                      '59-63 = team colours; 64-67 = fx colours (fire orange, ice cyan, light ice, poison neon)',
            'distance_space': 'OKLab',
            'rules': {'unit': '0-63 (team ok, fx 64-67 not allowed)',
                      'building': '0-63 (team ok, fx 64-67 not allowed) + arena add-on',
                      'tile': '0-58 (no team 59-63, no fx 64-67) + arena add-on',
                      'fx': 'fx16 only (colors with "fx16": true)'},
            'fx16': FX16,
            'arena_addon': 'optional game/data/palette/arena_<name>.hex, exactly 8 colours, appended as indices '
                           '%d-%d when a tool is run with --arena <name>' % (n, n + 7),
            'preview_order': order, 'colors': colors}
    with open(os.path.join(out, 'palette.json'), 'w', encoding='utf-8') as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)


def report_nearest(colors, lab, lo, hi):
    d = np.sqrt(((lab[:, None] - lab[None]) ** 2).sum(-1))
    np.fill_diagonal(d, 9)
    for i in range(lo, hi):
        j = int(d[i].argmin())
        print('#%d %s %-18s nearest #%d %s (%s) dOK=%.3f' % (i, colors[i]['hex'], colors[i]['name'], j,
                                                           colors[j]['hex'], colors[j]['group'], d[i, j]))
    return d


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--src', default=DEFAULT_SRC)
    ap.add_argument('--out', default=PALETTE_DIR)
    ap.add_argument('--arena', help='check game/data/palette/arena_<name>.hex against master68 (writes nothing)')
    a = ap.parse_args()
    colors, lab = build(a.src)
    if a.arena:
        extra = load_arena(a.arena, len(colors), a.out)
        allc = colors + extra
        lab2 = oklab(np.array([hex_to_rgb(c['hex']) for c in allc]))
        report_nearest(allc, lab2, len(colors), len(allc))
        return
    write_outputs(colors, a.out)
    d = report_nearest(colors, lab, 59, len(colors))
    print('min pair distance within original 59: %.3f' % d[:59, :59].min())
    print('fx16:', ' '.join(c['hex'] for c in colors if c['fx16']))
    print('wrote', a.out)


if __name__ == '__main__':
    main()
