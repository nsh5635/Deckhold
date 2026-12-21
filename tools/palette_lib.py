"""Deckhold 팔레트 공용 모듈 — master68 읽기, 전장 추가 색(arena) 읽기, 종류별 허용 색 규칙,
OKLab 변환, 가장 가까운 색 찾기.
spec_check.py · quantize_to_master.py · build_palette.py 가 함께 씀 (네트워크 사용 없음).

색 규칙은 여기 한 곳에만 있음 (allowed_colors). 다른 도구는 이 함수를 불러 씀.
  unit     : 0~63 (팀 색 59~63 포함), fx 새 색 64~67 안 됨, 전장 색 안 됨
  building : 0~63 (팀 색 포함) + 전장 색
  tile     : 0~58 (팀 색 59~63 안 됨, fx 새 색 안 됨) + 전장 색
  fx       : fx16 16색만 (전장 색 안 됨)
"""
import json
import os
import re

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
PALETTE_DIR = os.path.join(ROOT, 'game', 'data', 'palette')
MASTER_NAME = 'master68'
PALETTE_JSON = os.path.join(PALETTE_DIR, 'palette.json')

BASE_COUNT = 64          # 0~63: 유닛·타일·건물 바탕 색 (59~63 = 팀 색)
ARENA_COUNT = 8          # 전장 추가 파일 하나의 색 수
TEAM_GROUP = 'team'
FX_GROUP = 'fx'
ARENA_GROUP = 'arena'
KINDS = ('unit', 'tile', 'building', 'fx')

_M1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929],
                [0.2119034982, 0.6806995451, 0.1073969566],
                [0.0883024619, 0.2817188376, 0.6299787005]])
_M2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468],
                [1.9779984951, -2.4285922050, 0.4505937099],
                [0.0259040371, 0.7827717662, -0.8086757660]])
_HEX = re.compile(r'^[0-9a-fA-F]{6}$')


def hex_to_rgb(h):
    h = h.strip().lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def rgb_to_hex(rgb):
    return '%02x%02x%02x' % tuple(int(v) for v in rgb)


def oklab(rgb):
    """sRGB 0..255 (..., 3) → OKLab (..., 3)."""
    c = np.asarray(rgb, dtype=float) / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return np.cbrt(c @ _M1.T) @ _M2.T


def arena_path(name, palette_dir=PALETTE_DIR):
    if not re.match(r'^[a-z0-9_]+$', name or ''):
        raise ValueError('arena name must be [a-z0-9_]+, got %r' % name)
    return os.path.join(palette_dir, 'arena_%s.hex' % name)


def load_arena(name, first_index, palette_dir=PALETTE_DIR):
    """arena_<name>.hex (한 줄에 hex 하나, '#' 뒤는 주석, 정확히 8색) → colour dicts, index = first_index 부터."""
    path = arena_path(name, palette_dir)
    if not os.path.exists(path):
        raise FileNotFoundError('arena palette not found: %s' % path)
    hexes = []
    with open(path, encoding='utf-8') as f:
        for line in f:
            s = line.split('#', 1)[0].strip()   # '#' 뒤는 주석 (hex 앞에 # 붙이지 않음)
            if not s:
                continue
            if not _HEX.match(s):
                raise ValueError('%s: bad hex %r' % (path, s))
            hexes.append(s.lower())
    if len(hexes) != ARENA_COUNT or len(set(hexes)) != ARENA_COUNT:
        raise ValueError('%s: need exactly %d distinct colours, got %d' % (path, ARENA_COUNT, len(hexes)))
    lab = oklab(np.array([hex_to_rgb(h) for h in hexes]))
    return [{'index': first_index + k, 'hex': h, 'group': ARENA_GROUP, 'arena': name,
             'name': 'arena_%s_%d' % (name, k), 'oklab_L': round(float(lab[k, 0]), 4), 'fx16': False,
             'source': os.path.basename(path)} for k, h in enumerate(hexes)]


def load_palette(path=PALETTE_JSON, arena=None):
    """palette.json → list of dicts (index, hex, group, fx16, ...). arena='snow' 이면 arena_snow.hex 8색을 뒤에 붙임."""
    with open(path, encoding='utf-8') as f:
        colors = json.load(f)['colors']
    if arena:
        extra = load_arena(arena, len(colors), os.path.dirname(os.path.abspath(path)))
        base_hex = {c['hex'] for c in colors}
        dup = [c['hex'] for c in extra if c['hex'] in base_hex]
        if dup:
            raise ValueError('arena %s repeats master colours: %s' % (arena, ' '.join(dup)))
        colors = colors + extra
    return colors


def allowed_colors(colors, kind):
    """종류(unit/tile/building/fx)별로 쓸 수 있는 색만 골라 줌. 규칙은 모듈 설명 참고."""
    if kind == 'fx':
        return [c for c in colors if c.get('fx16')]
    if kind == 'unit':
        return [c for c in colors if c['index'] < BASE_COUNT]
    if kind == 'building':
        return [c for c in colors if c['index'] < BASE_COUNT or c['group'] == ARENA_GROUP]
    if kind == 'tile':
        return [c for c in colors if (c['index'] < BASE_COUNT and c['group'] != TEAM_GROUP) or c['group'] == ARENA_GROUP]
    raise ValueError('unknown kind %r (use one of %s)' % (kind, ', '.join(KINDS)))


def rule_label(kind, arena=None):
    base = {'unit': 'master68 #0-63', 'building': 'master68 #0-63', 'tile': 'master68 #0-58 (no team)',
            'fx': 'fx16'}[kind]
    if arena and kind in ('building', 'tile'):
        base += ' + arena_%s' % arena
    return base


def palette_rgb(colors):
    return np.array([hex_to_rgb(c['hex']) for c in colors], dtype=np.uint8)


def nearest_index(lab_pixels, lab_palette):
    """lab_pixels (N,3), lab_palette (K,3) → (N,) index of nearest palette colour."""
    out = np.empty(len(lab_pixels), dtype=np.int64)
    step = 65536
    for s in range(0, len(lab_pixels), step):
        chunk = lab_pixels[s:s + step]
        d = ((chunk[:, None, :] - lab_palette[None, :, :]) ** 2).sum(-1)
        out[s:s + step] = d.argmin(1)
    return out
