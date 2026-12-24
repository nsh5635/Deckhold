"""The table top: planks of dark wood, and the embroidered mat the lands lie on.   python mat.py <folder>
mat.jpg shows 5.0 x 8.0 units of the table, the player's side below; mat_edge.png is where the mat ends."""
import math, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1]; rng = np.random.default_rng(5)
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32)
def noise(w, h, a, b): return np.asarray(Image.fromarray(rng.random((b, a), np.float32)).resize((w, h), Image.BICUBIC))

# ---- wood
N = 1024; img = np.zeros((N, N, 3), np.float32); y = 0
for j in range(6):
    h = N // 6 + (N % 6 if j == 5 else 0); x = 0; off = int(rng.integers(200, 800))
    for a, b in ((0, off), (off, N)):
        g = noise(b - a, h, 5, 44) * .5 + noise(b - a, h, 12, 110) * .3 + noise(b - a, h, 3, 9) * .5; c = rgb('#4a2a1e') * rng.uniform(.82, 1.2)
        yy, xx = np.mgrid[0:h, 0:b - a]; edge = np.minimum(np.minimum(yy, h - 1 - yy), np.minimum(xx, b - a - 1 - xx)); k = (.62 + .62 * g) * (.35 + .65 * np.clip(edge / 5, 0, 1)) * (1 + .22 * np.exp(-((yy - 7) / 3.) ** 2))
        kx, ky, kr = rng.uniform(40, b - a - 40), rng.uniform(40, h - 40), rng.uniform(9, 16); d = np.hypot((xx - kx) * .55, yy - ky); k *= 1 - .45 * np.exp(-(d / kr) ** 2) * (.6 + .4 * np.sin(d * .9))
        for px in (14, b - a - 14):
            for py in (22, h - 22): k *= 1 - .7 * np.exp(-(np.hypot(xx - px, yy - py) / 4.) ** 4)
        img[y:y + h, a:b] = c * k[..., None]
    y += h
Image.fromarray(np.clip(img, 0, 255).astype('uint8')).save(f'{out}/wood.jpg', quality=88)

# ---- mat
W, H, S = 1000, 1600, 2; U = W / 5.0 # points to a unit
gold = Image.new('L', (W * S, H * S)); d = ImageDraw.Draw(gold); thin = Image.new('L', (W * S, H * S)); t = ImageDraw.Draw(thin)
P = lambda x, y: ((x + 2.5) * U * S, (y + 4.0) * U * S)
def box(D, m, w, r, v=255): D.rounded_rectangle([*P(-2.5 + m, -4 + m), *P(2.5 - m, 4 - m)], r * U * S, outline=v, width=int(w * U * S))
def line(D, pts, w, v=255): D.line([P(*p) for p in pts], fill=v, width=max(1, int(w * U * S)), joint='curve')
def ring(D, x, y, r, w, v=255): D.ellipse([*P(x - r, y - r), *P(x + r, y + r)], outline=v, width=max(1, int(w * U * S)))
def dot(D, x, y, r, v=255): D.ellipse([*P(x - r, y - r), *P(x + r, y + r)], fill=v)
box(d, .05, .05, .3); box(d, .14, .014, .24); box(d, .40, .014, .14); box(d, .43, .03, .13)
def curl(D, x, y, r, a, turns, side, w): # a spiral of thread
    q = [(x + r * (1 - i / 40 * .86) * math.cos(a + side * i / 40 * turns * 2 * math.pi), y + r * (1 - i / 40 * .86) * math.sin(a + side * i / 40 * turns * 2 * math.pi)) for i in range(41)]; line(D, q, w); dot(D, *q[-1], w * 1.4)
def along(n, at, turn): # a vine between the two borders
    for i in range(n):
        x, y, a = at((i + .5) / n); s = 1 if i % 2 else -1; curl(d, x, y, .085, a + s * 1.2, 1.1, s, .016); x2, y2, a2 = at((i + 1) / n)
        if i < n - 1: dot(d, x2, y2, .022); [dot(d, x2 + math.cos(a2 + q) * .045, y2 + math.sin(a2 + q) * .045, .014) for q in (1.57, -1.57)]
for s in (1, -1): along(15, lambda k: (-1.95 + 3.9 * k, s * 3.73, 0), 0); along(27, lambda k: (s * 2.23, -3.45 + 6.9 * k, math.pi / 2), 0)
for sx in (1, -1):
    for sy in (1, -1):
        x, y = sx * 2.23, sy * 3.73; ring(d, x, y, .12, .02); dot(d, x, y, .05); X = lambda u, v: (sx * (1.98 - u), sy * (3.48 - v))
        for a, b in ((.0, .55), (.55, .0)): line(d, [X(a * i / 20 + b * .10 * math.sin(i / 20 * math.pi), b * i / 20 + a * .10 * math.sin(i / 20 * math.pi)) for i in range(21)], .02)
        for u, v, r, q in ((.62, .1, .1, 1), (.1, .62, .1, -1), (.28, .28, .13, 1)): curl(d, *X(u, v), r, 1 + q, 1.2, q * sx * sy, .017)
# the magic circle
for r, w in ((1.78, .03), (1.70, .010), (1.40, .010), (1.36, .022), (.62, .02), (.56, .008)): ring(t, 0, 0, r, w)
for tri in range(3): q = [(1.36 * math.sin(tri * math.pi / 6 + k * math.pi / 2), 1.36 * math.cos(tri * math.pi / 6 + k * math.pi / 2)) for k in range(5)]; line(t, q, .010)
for k in range(16): a = k * math.pi / 8; r = 1.0 if k % 4 == 0 else .72 if k % 2 == 0 else .5; t.polygon([P(math.sin(a) * r, math.cos(a) * r), P(math.sin(a + .16) * .24, math.cos(a + .16) * .24), P(0, 0), P(math.sin(a - .16) * .24, math.cos(a - .16) * .24)], fill=235 if k % 2 == 0 else 120)
RUNES = [[(0, 0, 0, 1), (0, 0, .5, .3), (.5, .3, 0, .55)], [(0, 0, 0, 1), (.5, 0, .5, 1), (0, .3, .5, .7)], [(.25, 0, .25, 1), (0, .3, .25, 0), (.5, .3, .25, 0)], [(0, 0, 0, 1), (0, 0, .5, .25), (0, .4, .5, .65)], [(0, 1, .25, 0), (.25, 0, .5, 1), (.1, .6, .4, .6)], [(0, 0, .5, .5), (.5, .5, 0, 1), (.5, 0, 0, .5)], [(.25, 0, .25, 1), (0, .2, .5, .2), (0, .8, .5, .8)]]
for k in range(28):
    a = k * 2 * math.pi / 28
    for x0, y0, x1, y1 in RUNES[(k * 5) % 7]:
        f = lambda u, v: ((1.45 + (1 - v) * .2) * math.sin(a + (u - .25) * .14), -(1.45 + (1 - v) * .2) * math.cos(a + (u - .25) * .14)); line(t, [f(x0, y0), f(x1, y1)], .018)
for s in (1, -1): # a crown before each deck
    for x in (s * 1.25,):
        y = s * 2.95; ring(t, -x, y, .5, .014); ring(t, -x, y, .45, .008); k = s; t.polygon([P(-x + u * .3, y - v * .3 * 1) for u, v in ((-1, -.6), (-1, .5), (-.5, 0), (0, .8), (.5, 0), (1, .5), (1, -.6))], fill=200)
g = np.asarray(gold.resize((W, H), Image.LANCZOS), np.float32) / 255; m = np.asarray(thin.resize((W, H), Image.LANCZOS), np.float32) / 255
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); u = xx / U - 2.5; v = yy / U - 4
jade, rust, mid = rgb('#12463f'), rgb('#5e1f1c'), rgb('#2a1a45'); k = np.clip(v / 3.2, -1, 1)[..., None]; base = np.where(k > 0, mid + (jade - mid) * k ** 1.1 if False else mid + (jade - mid) * np.abs(k), mid + (rust - mid) * np.abs(k))
inner = (np.maximum(np.abs(u) - 2.05, np.abs(v) - 3.55) < 0); base = np.where(inner[..., None], base, base * .62)
weave = 1 + .07 * np.sin(xx * math.pi * .5) * np.sin(yy * math.pi * .5) + .16 * (noise(W, H, 26, 40) - .5) + .10 * (noise(W, H, 250, 400) - .5)
damask = np.sin(u * 7.0) * np.sin(v * 7.0); base = base * (weave * (1 + .10 * np.tanh(damask * 6)) * (1.28 - .30 * np.hypot(u / 2.5, v / 4)))[..., None]
stitch = .82 + .3 * np.sin((xx + yy) * 1.5) * .5; gc = rgb('#d9a943')
shadow = np.asarray(Image.fromarray((np.maximum(g, m * .4) * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(3)), np.float32) / 255; base *= (1 - .5 * np.roll(shadow, (3, 2), (0, 1)))[..., None]
base = base * (1 - g[..., None]) + gc * (stitch * (1 + .3 * (g - np.roll(g, 2, 0))))[..., None] * g[..., None]
halo = np.asarray(Image.fromarray((m * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(9)), np.float32) / 255
base += (rgb('#7a5cff') * .30) * halo[..., None]; base = base * (1 - .62 * m[..., None]) + rgb('#e0b75c') * .62 * m[..., None]
Image.fromarray(np.clip(base, 0, 255).astype('uint8')).save(f'{out}/mat.jpg', quality=90)
