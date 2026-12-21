"""그림을 master68 팔레트로 바꿈 (OKLab 에서 가장 가까운 색). 쓸 수 있는 색은 종류별 규칙을 따름:
  기본(--kind unit) · --kind building : 0~63 (fx 새 색 64~67 은 절대 안 나옴)
  --no-team 또는 --kind tile (지형)    : 0~58 (팀 색 59~63, fx 64~67 안 나옴)
  --kind fx                            : fx16 만
  --arena <이름>                       : tile·building 에 arena_<이름>.hex 8색 추가
사용: python3 tools/quantize_to_master.py <in.png> <out.png> [--dither] [--no-team] [--kind ...] [--arena 이름] [--alpha-threshold 128]
투명도: 128 이상 → 255, 미만 → 0 (투명 픽셀 RGB 는 0). 기본은 디더링 없음, --dither 는 OKLab Floyd–Steinberg."""
import argparse
import sys

import numpy as np
from PIL import Image

from palette_lib import KINDS, PALETTE_JSON, allowed_colors, load_palette, nearest_index, oklab, palette_rgb


def quantize(rgba, pal_rgb, dither=False, alpha_threshold=128):
    h, w = rgba.shape[:2]
    alpha = np.where(rgba[..., 3] >= alpha_threshold, 255, 0).astype(np.uint8)
    pal_lab = oklab(pal_rgb)
    lab = oklab(rgba[..., :3].reshape(-1, 3)).reshape(h, w, 3)
    if not dither:
        idx = nearest_index(lab.reshape(-1, 3), pal_lab).reshape(h, w)
    else:
        idx = np.zeros((h, w), dtype=np.int64)
        buf = lab.copy()
        opaque = alpha > 0
        for y in range(h):
            for x in range(w):
                if not opaque[y, x]:
                    continue
                v = buf[y, x]
                k = int(((pal_lab - v) ** 2).sum(1).argmin())
                idx[y, x] = k
                err = v - pal_lab[k]
                for dx, dy, wt in ((1, 0, 7 / 16), (-1, 1, 3 / 16), (0, 1, 5 / 16), (1, 1, 1 / 16)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < w and yy < h and opaque[yy, xx]:
                        buf[yy, xx] += err * wt
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[..., :3] = pal_rgb[idx]
    out[..., 3] = alpha
    out[alpha == 0, :3] = 0
    return out


def main(argv=None):
    ap = argparse.ArgumentParser(description='Remap an image to Deckhold master68 (OKLab nearest colour)')
    ap.add_argument('inp')
    ap.add_argument('out')
    ap.add_argument('--dither', action='store_true', help='Floyd-Steinberg error diffusion in OKLab')
    ap.add_argument('--alpha-threshold', type=int, default=128)
    ap.add_argument('--no-team', action='store_true', help='terrain: same as --kind tile (no team 59-63, no fx 64-67)')
    ap.add_argument('--kind', choices=KINDS, default=None, help='colour rule to follow (default unit: indices 0-63)')
    ap.add_argument('--arena', help='add game/data/palette/arena_<name>.hex (tile/building only)')
    ap.add_argument('--palette', default=PALETTE_JSON)
    a = ap.parse_args(argv)
    if a.no_team and a.kind not in (None, 'tile'):
        ap.error('--no-team means --kind tile; do not combine it with --kind %s' % a.kind)
    kind = 'tile' if a.no_team else (a.kind or 'unit')
    try:
        colors = allowed_colors(load_palette(a.palette, a.arena), kind)
    except (OSError, ValueError) as e:
        print('palette error:', e)
        return 2
    pal_rgb = palette_rgb(colors)
    rgba = np.array(Image.open(a.inp).convert('RGBA'))
    out = quantize(rgba, pal_rgb, a.dither, a.alpha_threshold)
    Image.fromarray(out, 'RGBA').save(a.out)
    used = len(np.unique(out[out[..., 3] > 0][:, :3], axis=0))
    print('wrote %s (%dx%d, kind %s, %d of %d allowed colours used)' % (a.out, out.shape[1], out.shape[0], kind, used, len(colors)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
