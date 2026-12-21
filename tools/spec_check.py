"""Deckhold 도트 그림 규격 검사.
사용: python3 tools/spec_check.py <png 또는 폴더> --kind unit|tile|building|fx
파일마다 PASS/FAIL 과 이유를 출력, FAIL 이 하나라도 있으면 종료 코드 1."""
import argparse
import glob
import os
import sys

import numpy as np
from PIL import Image

from palette_lib import PALETTE_JSON, load_palette, oklab, palette_rgb

UNIT_FRAME = 48
UNIT_H_MIN, UNIT_H_MAX = 28, 36
UNIT_MAX_COLORS = 16
OUTLINE_MIN_PCT = 90.0
TILE = 24
BUILDING_SIZES = [(72, 96), (96, 128)]
FX_FRAMES = (32, 48, 96)


def pack(rgb):
    rgb = rgb.astype(np.uint32)
    return (rgb[..., 0] << 16) | (rgb[..., 1] << 8) | rgb[..., 2]


class Palette:
    def __init__(self, path=PALETTE_JSON):
        colors = load_palette(path)
        rgb = palette_rgb(colors)
        self.all = set(pack(rgb).tolist())
        self.bright16 = set(pack(rgb[[c['bright16'] for c in colors]]).tolist())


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
    """테두리(투명/바깥과 4방향으로 닿은 불투명 픽셀) 중 가장 어두운 색인 비율. 48 프레임 경계는 바깥으로 침."""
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


def check_unit(img, pal):
    reasons, info = [], []
    h, w = img.shape[:2]
    check_multiple(w, h, UNIT_FRAME, reasons, '48px frames')
    check_alpha_binary(img[..., 3], reasons)
    used = check_colours(img, pal.all, 'master64', reasons)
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
        if not UNIT_H_MIN <= vh <= UNIT_H_MAX:
            reasons.append('visible height %dpx in first frame (need %d..%d)' % (vh, UNIT_H_MIN, UNIT_H_MAX))
    if used:
        arr = np.array(sorted(used), dtype=np.uint32)
        rgb = np.stack([(arr >> 16) & 255, (arr >> 8) & 255, arr & 255], 1)
        darkest = int(arr[oklab(rgb)[:, 0].argmin()])
        pct, n = outline_ratio(img, darkest)
        info.append('outline %.1f%% of %d border px = #%06x' % (pct, n, darkest))
        if pct < OUTLINE_MIN_PCT:
            reasons.append('outline: only %.1f%% of border px are the darkest colour #%06x (need >= %.0f%%)' % (pct, darkest, OUTLINE_MIN_PCT))
    return reasons, info


def check_tile(img, pal):
    reasons = []
    h, w = img.shape[:2]
    check_multiple(w, h, TILE, reasons, '24px tiles')
    check_alpha_binary(img[..., 3], reasons)
    used = check_colours(img, pal.all, 'master64', reasons)
    return reasons, ['%d colours' % len(used)]


def check_building(img, pal):
    reasons = []
    h, w = img.shape[:2]
    if (w, h) not in BUILDING_SIZES:
        reasons.append('size %dx%d (must be 72x96 or 96x128)' % (w, h))
    check_alpha_binary(img[..., 3], reasons)
    used = check_colours(img, pal.all, 'master64', reasons)
    return reasons, ['%d colours' % len(used)]


def check_fx(img, pal):
    reasons = []
    h, w = img.shape[:2]
    if not any(h % f == 0 and w % f == 0 and w and h for f in FX_FRAMES):
        reasons.append('size %dx%d is not a multiple of a 32/48/96 square frame' % (w, h))
    used = check_colours(img, pal.bright16, 'bright16', reasons)
    return reasons, ['%d colours' % len(used)]


CHECKS = {'unit': check_unit, 'tile': check_tile, 'building': check_building, 'fx': check_fx}


def collect(target):
    if os.path.isdir(target):
        return sorted(glob.glob(os.path.join(target, '**', '*.png'), recursive=True))
    return [target]


def main(argv=None):
    ap = argparse.ArgumentParser(description='Deckhold pixel-art spec checker')
    ap.add_argument('target', help='PNG file or folder (searched recursively)')
    ap.add_argument('--kind', required=True, choices=sorted(CHECKS))
    ap.add_argument('--palette', default=PALETTE_JSON)
    a = ap.parse_args(argv)
    pal = Palette(a.palette)
    files = collect(a.target)
    if not files:
        print('no PNG files found in', a.target)
        return 2
    fails = 0
    for f in files:
        try:
            reasons, info = CHECKS[a.kind](load_rgba(f), pal)
        except Exception as e:  # 깨진 파일 등
            reasons, info = ['cannot read: %s' % e], []
        tag = 'FAIL' if reasons else 'PASS'
        fails += bool(reasons)
        print('%s %s [%s]%s' % (tag, f, ', '.join(info), ''.join('\n    - ' + r for r in reasons)))
    print('%d file(s), %d FAIL' % (len(files), fails))
    return 1 if fails else 0


if __name__ == '__main__':
    sys.exit(main())
