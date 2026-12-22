"""Deckhold 도트 그림 규격 검사.
사용: python3 tools/spec_check.py <png 또는 폴더> --kind unit|tile|building|fx [--arena <이름>]
색 규칙은 palette_lib.allowed_colors 한 곳에서 정함 (unit·building 0~63, tile 0~58, fx = fx16).
파일마다 PASS/FAIL 과 이유를 출력, FAIL 이 하나라도 있으면 종료 코드 1."""
import argparse
import glob
import json
from pathlib import Path
import os
import sys

import numpy as np
from PIL import Image

from palette_lib import KINDS, PALETTE_JSON, allowed_colors, load_palette, oklab, palette_rgb, rule_label

UNIT_FRAME = 96
UNIT_HEIGHTS = {'small': 36, 'medium': 48, 'large': 57, 'huge': 66, 'giant': 90}
UNIT_DATA = Path(__file__).resolve().parents[1] / 'game/data/units'
UNIT_MAX_COLORS = 16
OUTLINE_MIN_PCT = 90.0
TILE = 24
BUILDING_SIZES = [(72, 96), (96, 128)]
FX_FRAMES = (32, 48, 96)


def pack(rgb):
    rgb = rgb.astype(np.uint32)
    return (rgb[..., 0] << 16) | (rgb[..., 1] << 8) | rgb[..., 2]


class Palette:
    """종류별 허용 색 집합 (packed RGB). 규칙 자체는 palette_lib.allowed_colors 에 있음."""

    def __init__(self, path=PALETTE_JSON, arena=None):
        colors = load_palette(path, arena)
        self.allowed = {k: set(pack(palette_rgb(allowed_colors(colors, k))).tolist()) for k in KINDS}
        self.label = {k: rule_label(k, arena) for k in KINDS}

    def check(self, img, kind, reasons):
        return check_colours(img, self.allowed[kind], self.label[kind], reasons)


def load_rgba(path):
    return np.array(Image.open(path).convert('RGBA'))


def check_alpha_binary(a, reasons):
    bad = int(((a != 0) & (a != 255)).sum())
    if bad:
        reasons.append('alpha not 0/255 in %d px (values e.g. %s)' % (bad, sorted(set(a[(a != 0) & (a != 255)].tolist()))[:5]))


def check_colours(img, allowed, label, reasons):
    vis = img[..., 3] > 0
    cols = pack(img[..., :3][vis])
    used = set(np.unique(cols).tolist())
    off = used - allowed
    if off:
        reasons.append('%d colour(s) not in %s: %s' % (len(off), label, ' '.join('#%06x' % c for c in sorted(off)[:6])))
    return used


def check_multiple(w, h, step, reasons, what):
    if w % step or h % step or w == 0 or h == 0:
        reasons.append('size %dx%d is not a multiple of %d (%s)' % (w, h, step, what))


def outline_ratio(img, darkest):
    """테두리(투명/바깥과 4방향으로 닿은 불투명 픽셀) 중 가장 어두운 색인 비율. 96 프레임 경계는 바깥으로 침."""
    op = img[..., 3] > 0
    h, w = op.shape
    pad = np.pad(op, 1)
    border = op & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    # 프레임 경계에 닿은 픽셀도 테두리로 봄
    border |= op & ((np.arange(h)[:, None] % UNIT_FRAME == 0) | (np.arange(h)[:, None] % UNIT_FRAME == UNIT_FRAME - 1)
                    | (np.arange(w)[None, :] % UNIT_FRAME == 0) | (np.arange(w)[None, :] % UNIT_FRAME == UNIT_FRAME - 1))
    n = int(border.sum())
    if n == 0:
        return 0.0, 0
    ok = int((pack(img[..., :3])[border] == darkest).sum())
    return 100.0 * ok / n, n


def check_strip(img, reasons):
    h, w = img.shape[:2]
    if h != UNIT_FRAME or not w or w % UNIT_FRAME:
        reasons.append('size %dx%d (expected a horizontal strip of 96x96 frames)' % (w, h))


def check_unit(img, pal, height=None, strict=False):
    reasons, info = [], []
    check_strip(img, reasons)
    check_alpha_binary(img[..., 3], reasons)
    used = pal.check(img, 'unit', reasons)
    if len(used) > UNIT_MAX_COLORS:
        reasons.append('%d distinct colours (max %d incl. outline)' % (len(used), UNIT_MAX_COLORS))
    info.append('%d colours' % len(used))
    f0 = img[:UNIT_FRAME, :UNIT_FRAME, 3] > 0
    rows = np.nonzero(f0.any(1))[0]
    if len(rows) == 0:
        reasons.append('first frame is empty')
    else:
        vh = int(rows[-1] - rows[0] + 1)
        info.append('height %dpx' % vh)
        if height is not None and vh != height:
            reasons.append('visible height %dpx in first frame (need %d)' % (vh, height))
    if used:
        arr = np.array(sorted(used), dtype=np.uint32)
        rgb = np.stack([(arr >> 16) & 255, (arr >> 8) & 255, arr & 255], 1)
        darkest = int(arr[oklab(rgb)[:, 0].argmin()])
        pct, n = outline_ratio(img, darkest)
        info.append('outline %.1f%% of %d border px = #%06x' % (pct, n, darkest))
        if pct < OUTLINE_MIN_PCT:
            message = 'outline: only %.1f%% of border px are the darkest colour #%06x (need >= %.0f%%)' % (pct, darkest, OUTLINE_MIN_PCT)
            if strict:
                reasons.append(message)
            else:
                info.append('WARN ' + message)
    return reasons, info


def check_tile(img, pal):
    reasons = []
    h, w = img.shape[:2]
    check_multiple(w, h, TILE, reasons, '24px tiles')
    check_alpha_binary(img[..., 3], reasons)
    used = pal.check(img, 'tile', reasons)
    return reasons, ['%d colours' % len(used)]


def check_building(img, pal):
    reasons = []
    h, w = img.shape[:2]
    if (w, h) not in BUILDING_SIZES:
        reasons.append('size %dx%d (must be 72x96 or 96x128)' % (w, h))
    check_alpha_binary(img[..., 3], reasons)
    used = pal.check(img, 'building', reasons)
    return reasons, ['%d colours' % len(used)]


def check_fx(img, pal):
    reasons = []
    h, w = img.shape[:2]
    if not any(h % f == 0 and w % f == 0 and w and h for f in FX_FRAMES):
        reasons.append('size %dx%d is not a multiple of a 32/48/96 square frame' % (w, h))
    used = pal.check(img, 'fx', reasons)
    return reasons, ['%d colours' % len(used)]


CHECKS = {'unit': check_unit, 'tile': check_tile, 'building': check_building, 'fx': check_fx}


def check_file(path, args, pal):
    img = load_rgba(path)
    if args.kind != 'unit':
        return CHECKS[args.kind](img, pal)
    name = path.name.lower()
    if name.endswith('_fx.png'):
        reasons, info = check_fx(img, pal)
        check_strip(img, reasons)
        return reasons, ['fx'] + info
    height = None
    if name.startswith('idle_') or name == 'idle.png':
        size = args.size_class
        data = UNIT_DATA / (path.parent.name + '.json')
        if not size and data.is_file():
            size = json.loads(data.read_text(encoding='utf8'))['size_class']
        height = UNIT_HEIGHTS[size or 'medium']
    return check_unit(img, pal, height, args.strict_outline)


def collect(target):
    if os.path.isdir(target):
        return sorted(glob.glob(os.path.join(target, '**', '*.png'), recursive=True))
    return [target]


def main(argv=None):
    ap = argparse.ArgumentParser(description='Deckhold pixel-art spec checker')
    ap.add_argument('target', help='PNG file or folder (searched recursively)')
    ap.add_argument('--kind', required=True, choices=sorted(CHECKS))
    ap.add_argument('--palette', default=PALETTE_JSON)
    ap.add_argument('--arena', help='also allow game/data/palette/arena_<name>.hex (tile/building only)')
    ap.add_argument('--size-class', choices=UNIT_HEIGHTS, help='override idle size class')
    ap.add_argument('--strict-outline', action='store_true')
    a = ap.parse_args(argv)
    try:
        pal = Palette(a.palette, a.arena)
    except (OSError, ValueError) as e:
        print('palette error:', e)
        return 2
    files = collect(a.target)
    if a.kind == 'unit' and os.path.isdir(a.target):
        files = [f for f in files if Path(f).name.lower() != 'preview.png']
    if not files:
        print('no PNG files found in', a.target)
        return 2
    fails = 0
    for f in files:
        try:
            reasons, info = check_file(Path(f), a, pal)
        except Exception as e:  # 깨진 파일 등
            reasons, info = ['cannot read: %s' % e], []
        tag = 'FAIL' if reasons else 'PASS'
        fails += bool(reasons)
        print('%s %s [%s]%s' % (tag, f, ', '.join(info), ''.join('\n    - ' + r for r in reasons)))
    print('%d file(s), %d FAIL' % (len(files), fails))
    return 1 if fails else 0


if __name__ == '__main__':
    sys.exit(main())
