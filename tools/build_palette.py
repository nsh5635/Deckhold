"""master64 팔레트를 만듦: 예전 RealmBlitz B맵 팔레트 59색(unitpal.npy) + 팀 색 5개.
출력: game/data/palette/ master64.hex · .gpl · .png · _preview.png · palette.json
사용: python3 tools/build_palette.py [--src /home/claude/realmblitz/tools/px_units/unitpal.npy]"""
import argparse
import json
import os

import numpy as np
from PIL import Image, ImageDraw

from palette_lib import PALETTE_DIR, hex_to_rgb, oklab, rgb_to_hex

DEFAULT_SRC = '/home/claude/realmblitz/tools/px_units/unitpal.npy'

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

# 팀 색 5개 (OKLab 기준 지형 59색과 최소 0.068 이상 떨어짐; 59색끼리 가장 가까운 쌍은 0.023)
TEAM = [
    ('2f6bff', 'team', 'team_blue_mid'),    # 물색(2b73bc)보다 훨씬 진한 채도 C0.23 → 물과 구별
    ('2a2fc0', 'team', 'team_blue_dark'),   # 남보라 쪽으로 돌린 진한 파랑, 깊은 물(184c95)과 0.094
    ('ff4433', 'team', 'team_red_mid'),     # 맵 빨강(c83c3c)보다 밝고 채도 높은 주홍빨강
    ('b4144a', 'team', 'team_red_dark'),    # 크림슨 쪽 진한 빨강, 지붕 빨강(8c2828·852638)과 구별
    ('fff1b0', 'team', 'neutral_highlight'),  # 흰금색 하이라이트(왕관·선택 테두리·승리), 맵 크림색보다 밝음
]

GROUP_ORDER = ['shadow', 'water', 'grass', 'dirt', 'sand', 'stone', 'metal', 'snow',
               'skin', 'red', 'purple', 'gold', 'team']


def build(src):
    p59 = np.load(src).astype(int)
    assert p59.shape == (59, 3), p59.shape
    hexes = [rgb_to_hex(c) for c in p59] + [t[0] for t in TEAM]
    groups = GROUPS_59 + [t[1] for t in TEAM]
    names = [''] * 59 + [t[2] for t in TEAM]
    assert len(set(hexes)) == 64, 'duplicate colour'
    lab = oklab(np.array([hex_to_rgb(h) for h in hexes]))
    order_l = np.argsort(-lab[:, 0], kind='stable')
    bright = set(order_l[:16].tolist())
    colors = []
    for i, h in enumerate(hexes):
        colors.append({'index': i, 'hex': h, 'group': groups[i], 'name': names[i] or '%s_%02d' % (groups[i], i),
                       'oklab_L': round(float(lab[i, 0]), 4), 'bright16': i in bright,
                       'source': 'realmblitz unitpal.npy[%d]' % i if i < 59 else 'deckhold team colour'})
    return colors, lab


def write_outputs(colors, lab, out):
    os.makedirs(out, exist_ok=True)
    hexes = [c['hex'] for c in colors]
    with open(os.path.join(out, 'master64.hex'), 'w') as f:
        f.write('\n'.join(hexes) + '\n')
    with open(os.path.join(out, 'master64.gpl'), 'w') as f:
        f.write('GIMP Palette\nName: Deckhold master64\nColumns: 8\n#\n')
        for c in colors:
            r, g, b = hex_to_rgb(c['hex'])
            f.write('%3d %3d %3d\t%s\n' % (r, g, b, c['name']))
    strip = Image.new('RGB', (64, 1))
    strip.putdata([hex_to_rgb(h) for h in hexes])
    strip.save(os.path.join(out, 'master64.png'))
    # preview: 그룹 순서대로, 그룹 안은 어두움→밝음; 팀 5색은 마지막 줄 오른쪽 끝
    non_team = [c for c in colors if c['group'] != 'team']
    non_team.sort(key=lambda c: (GROUP_ORDER.index(c['group']), c['oklab_L']))
    team = [c for c in colors if c['group'] == 'team']
    cells = non_team + team
    cell = 32
    img = Image.new('RGB', (8 * cell, 8 * cell), (0, 0, 0))
    d = ImageDraw.Draw(img)
    for k, c in enumerate(cells):
        x, y = (k % 8) * cell, (k // 8) * cell
        d.rectangle([x, y, x + cell - 1, y + cell - 1], fill=hex_to_rgb(c['hex']))
        if c['bright16']:  # bright16 표시: 왼쪽 위 작은 점
            d.rectangle([x + 2, y + 2, x + 4, y + 4], fill=(0, 0, 0))
    # 팀 색 구역 테두리 (마지막 줄 3~7칸)
    d.rectangle([3 * cell, 7 * cell, 8 * cell - 1, 8 * cell - 1], outline=(255, 255, 255))
    img.save(os.path.join(out, 'master64_preview.png'))
    meta = {'name': 'Deckhold master64', 'count': len(colors),
            'source': 'indices 0-58 = RealmBlitz tools/px_units/unitpal.npy ("B맵 팔레트") in stored order; 59-63 = team colours',
            'distance_space': 'OKLab', 'preview_order': [c['index'] for c in cells], 'colors': colors}
    with open(os.path.join(out, 'palette.json'), 'w', encoding='utf-8') as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--src', default=DEFAULT_SRC)
    ap.add_argument('--out', default=PALETTE_DIR)
    a = ap.parse_args()
    colors, lab = build(a.src)
    write_outputs(colors, lab, a.out)
    d = np.sqrt(((lab[:, None] - lab[None]) ** 2).sum(-1))
    np.fill_diagonal(d, 9)
    for i in range(59, 64):
        j = int(d[i].argmin())
        print('%s %-18s nearest #%s (%s) dOK=%.3f' % (colors[i]['hex'], colors[i]['name'], colors[j]['hex'], colors[j]['group'], d[i, j]))
    print('min pair distance within original 59: %.3f' % d[:59, :59].min())
    print('bright16:', ' '.join(c['hex'] for c in colors if c['bright16']))
    print('wrote', a.out)


if __name__ == '__main__':
    main()
