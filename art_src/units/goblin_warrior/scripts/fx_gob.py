"""Post-made fx overlays (separate transparent layers, fx16 colours only, hard pixels):
spin -> motion ring (3 streaks round the waist, 45 deg per frame; back half hidden behind the body);
fall -> little stars circling the head from frame c['fx_from'] on."""
import math
import numpy as np
W = (0xf5, 0xf5, 0xeb); Y = (0xff, 0xf1, 0xb0); G = (0xe6, 0xb4, 0x3c); O = (0xff, 0x8a, 0x1e)

def _put(img, x, y, col, mask=None):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < img.shape[1] and 0 <= y < img.shape[0]:
        if mask is not None and mask[y, x]: return
        img[y, x, :3] = col; img[y, x, 3] = 255

def ring(frame, i, n=8):
    op = frame[..., 3] > 0; ys = np.where(op.any(1))[0]; yb = ys[-1]
    xs = np.where(op[yb - 5:yb + 1].any(0))[0]; cx = (xs.min() + xs.max()) / 2
    cy = yb - 17; rx, ry = 27, 8
    out = np.zeros_like(frame)
    for s in range(3):                       # three streaks, 120 deg apart, each 50 deg long with a fading tail
        a0 = math.radians(i * 360 / n + s * 120)
        for k in range(26):
            a = a0 - math.radians(k * 2)
            x, y = cx + rx * math.cos(a), cy + ry * math.sin(a)
            back = math.sin(a) < 0               # upper half of the ellipse is behind the goblin
            col = W if k < 8 else Y if k < 17 else G
            for dy in ((0, 1) if k < 8 else (0,)):
                _put(out, x, y + dy, col, op if back else None)
    return out

STAR = [((0, 0), 'c'), ((1, 0), 'a'), ((-1, 0), 'a'), ((0, 1), 'a'), ((0, -1), 'a')]
def stars(frame, i, n_stars=3):
    op = frame[..., 3] > 0; ys = np.where(op.any(1))[0]; y0 = ys[0]
    xs = np.where(op[y0:y0 + 10].any(0))[0]; cx = (xs.min() + xs.max()) / 2
    out = np.zeros_like(frame)
    for s in range(n_stars):
        a = math.radians(i * 50 + s * 120)
        x, y = cx + 11 * math.cos(a), y0 - 2 + 3 * math.sin(a)
        front = math.sin(a) >= 0
        for (dx, dy), kind in STAR:
            col = (W if kind == 'c' else Y) if front else (Y if kind == 'c' else G)
            _put(out, x + dx, y + dy, col, None if front else op)
        if front: _put(out, x + 2, y - 2, O)     # tiny orange glint
    return out

def make(name, frames, c):
    if name == 'spin':
        return [ring(f, i, len(frames)) for i, f in enumerate(frames)]
    if name == 'fall':
        k0 = c.get('fx_from', 0)
        return [stars(f, i - k0) if i >= k0 else np.zeros_like(f) for i, f in enumerate(frames)]
    return None
