"""Tools to model a fighter piece by piece: curved sheets, tubes, domes, each with its own painted patch.
A patch holds colour, roughness, metal and height; sheet() packs all of them into one set of pictures.
Space: Blender's, x to the fighter's left, -y forward, z up, about one unit high. Right-hand parts are modelled, twin=True mirrors them."""
import math, numpy as np, cv2
DENSE = 1500 # picture points for one unit of length
rs = np.random.RandomState(5)
def ss(a, b, x): t = np.clip((x - a) / (b - a + 1e-12), 0, 1); return t * t * (3 - 2 * t)
def unit(v): v = np.asarray(v, float); return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)
def curve(rows, t): # soft curve through rows of (t, a, b, ..)
    from numpy import interp
    rows = np.asarray(rows, float); x = rows[:, 0]; out = []
    for k in range(1, rows.shape[1]):
        y = rows[:, k]; h = np.diff(x); d = np.diff(y) / h; m = np.r_[d[0], [0 if a * b <= 0 else 2 * a * b / (a + b) for a, b in zip(d, d[1:])], d[-1]]
        q = np.clip(t, x[0], x[-1]); i = np.clip(np.searchsorted(x, q, side='right') - 1, 0, len(x) - 2); s = (q - x[i]) / h[i]
        out.append(y[i] * (1 + 2 * s) * (1 - s) ** 2 + m[i] * h[i] * s * (1 - s) ** 2 + y[i + 1] * s * s * (3 - 2 * s) + m[i + 1] * h[i] * s * s * (s - 1))
    return out
def noise(h, w, cell, seed=0, octaves=3): # soft clouds, -1..1; cell in picture points
    r = np.random.RandomState(seed); out = np.zeros((h, w), np.float32); amp = 1; tot = 0
    for _ in range(octaves):
        a = r.rand(max(2, int(h / cell) + 3), max(2, int(w / cell) + 3)).astype(np.float32) * 2 - 1; big = cv2.resize(a, (int(a.shape[1] * cell) + 1, int(a.shape[0] * cell) + 1), interpolation=cv2.INTER_CUBIC); out += big[:h, :w] * amp if big.shape[0] >= h and big.shape[1] >= w else cv2.resize(a, (w, h), interpolation=cv2.INTER_CUBIC) * amp; tot += amp; amp *= .5; cell = max(2, cell / 2)
    return out / tot
def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)
def lerp(a, b, k): k = np.asarray(k)[..., None] if np.ndim(k) and np.ndim(a) != np.ndim(k) or np.ndim(k) == 2 else k; return a + (b - a) * k

class Patch:
    """One painted patch: arrays h x w. u runs along the columns, v down the rows; lu, lv: its true size."""
    def __init__(s, h, w, lu, lv): s.h, s.w, s.lu, s.lv = h, w, lu, lv; s.v, s.u = np.mgrid[0:h, 0:w].astype(np.float32); s.u /= max(1, w - 1); s.v /= max(1, h - 1); s.color = np.zeros((h, w, 3), np.float32) + .5; s.rough = np.zeros((h, w), np.float32) + .6; s.metal = np.zeros((h, w), np.float32); s.high = np.zeros((h, w), np.float32) # high: thousandths of a unit
    def edge(s, sides='lrtb'): # true distance to the nearest named side
        d = np.full((s.h, s.w), 9, np.float32)
        for c, q in zip('lrtb', (s.u * s.lu, (1 - s.u) * s.lu, s.v * s.lv, (1 - s.v) * s.lv)):
            if c in sides: d = np.minimum(d, q)
        return d
    def put(s, m, color=None, rough=None, metal=None, high=None):
        if color is not None: s.color = s.color + (np.asarray(color, np.float32) - s.color) * m[..., None]
        for k, q in (('rough', rough), ('metal', metal)):
            if q is not None: setattr(s, k, getattr(s, k) + (q - getattr(s, k)) * m)
        if high is not None: s.high = s.high + high * m
    def ink(s, lines, width, closed=False): # lines in true size from the patch's middle, y up -> soft mask 0..1
        im = np.zeros((s.h * 2, s.w * 2), np.uint8); kx, ky = s.w * 2 / s.lu, s.h * 2 / s.lv
        for q in lines: p = np.array([[(x + s.lu / 2) * kx, (s.lv / 2 - y) * ky] for x, y in q]); cv2.polylines(im, [np.round(p * 8).astype(np.int32)], closed, 255, max(1, int(round(width * kx))), cv2.LINE_AA, 3)
        return cv2.resize(im, (s.w, s.h), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
    def area(s, polys):
        im = np.zeros((s.h * 2, s.w * 2), np.uint8); kx, ky = s.w * 2 / s.lu, s.h * 2 / s.lv
        for q in polys: p = np.array([[(x + s.lu / 2) * kx, (s.lv / 2 - y) * ky] for x, y in q]); cv2.fillPoly(im, [np.round(p * 8).astype(np.int32)], 255, cv2.LINE_AA, 3)
        return cv2.resize(im, (s.w, s.h), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
soft = lambda m, r: cv2.GaussianBlur(m, (0, 0), r)

class Model:
    def __init__(s): s.pieces = []; s.patches = []; s.strips = {}; s.bones = {}
    def sheet_of(s, fn, nu, nv, paint, w, closed=False, twin=False, flip=False, dense=1.0, seed=0, vs=None, us=None, name=''):
        """fn(u, v) -> points; w: a bone, a dict, or a function of the points giving weights."""
        us = np.linspace(0, 1, nu + 1) if us is None else np.asarray(us); vs = np.linspace(0, 1, nv + 1) if vs is None else np.asarray(vs); nu, nv = len(us) - 1, len(vs) - 1; V, UU = np.meshgrid(vs, us, indexing='ij'); P = np.asarray(fn(UU, V)).reshape(-1, 3)
        G = P.reshape(nv + 1, nu + 1, 3); lu = np.linalg.norm(np.diff(G, axis=1), axis=2).sum(1).max(); lv = np.linalg.norm(np.diff(G, axis=0), axis=2).sum(0).max(); W, H = max(8, int(lu * DENSE * dense)), max(8, int(lv * DENSE * dense))
        p = Patch(H, W, lu, lv); p.seed = seed; paint(p); s.patches.append(p); T = []
        for j in range(nv):
            for i in range(nu): a = j * (nu + 1) + i; T += [(a, a + nu + 1, a + nu + 2, a + 1)]
        weld = [(j * (nu + 1), j * (nu + 1) + nu) for j in range(nv + 1)] if closed else []
        s.add(P, np.stack([UU.ravel(), V.ravel()], 1), T, len(s.patches) - 1, w, twin, flip, weld, name)
        return G
    def strip(s, name, paint, wide=.02, long=.35):
        if name not in s.strips: p = Patch(int(wide * DENSE), int(long * DENSE), long, wide); p.seed = len(name); paint(p); s.patches.append(p); s.strips[name] = (len(s.patches) - 1, long)
        return s.strips[name]
    def tube(s, path, r, strip, w, closed=False, twin=False, sides=6, up=None, flat=1.0, caps=False, name=''): # a rolled edge, a wire; flat: thinner along `up`
        q = np.asarray(path, float); n = len(q); r = np.broadcast_to(np.asarray(r, float), (n,)); t = unit(np.roll(q, -1, 0) - np.roll(q, 1, 0)) if closed else unit(np.gradient(q, axis=0)); m = q.mean(0)
        a = unit(np.cross(t, unit(np.asarray(up, float)) if up is not None else (q - m) + 1e-6)); b = np.cross(t, a); P, uv, T = [], [], []; tile, long = strip; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([q, q[:1]]) if closed else q, axis=0), axis=1))]; N = n + 1 if closed else n
        for i in range(N):
            k = i % n; z = L[i] / long % 2; z = 2 - z if z > 1 else z
            for j in range(sides + 1): c = 2 * math.pi * j / sides; P.append(q[k] + a[k] * math.cos(c) * r[k] + b[k] * math.sin(c) * r[k] * flat); uv.append((.02 + .96 * z, j / sides))
        for i in range(N - 1):
            for j in range(sides): e = i * (sides + 1) + j; T.append((e, e + 1, e + sides + 2, e + sides + 1))
        if caps:
            for i, o in ((0, 0), (N - 1, 1)): f = [i * (sides + 1) + j for j in range(sides)]; T.append(tuple(f if o else f[::-1]))
        weld = [(i * (sides + 1), i * (sides + 1) + sides) for i in range(N)] + ([(j, (N - 1) * (sides + 1) + j) for j in range(sides + 1)] if closed else [])
        s.add(np.array(P), np.array(uv), T, tile, w, twin, None, weld, name)
    def dome(s, at, n, r, strip, w, high=.75, twin=False, sides=7): # a rivet
        at, n = np.asarray(at, float), unit(n); a = unit(np.cross(n, [.31, .2, .93])); b = np.cross(n, a); P, uv, T = [], [], []
        for k, (q, h) in enumerate(((1.0, -.15), (.86, .5), (.45, .9))):
            for j in range(sides): c = 2 * math.pi * j / sides; P.append(at + (a * math.cos(c) + b * math.sin(c)) * r * q + n * r * h * high); uv.append((.3 + .02 * math.cos(c), .5 + .2 * math.sin(c)))
        P.append(at + n * r * high); uv.append((.3, .5)); m = sides
        for k in range(2): T += [(k * m + j, k * m + (j + 1) % m, k * m + m + (j + 1) % m, k * m + m + j) for j in range(m)]
        T += [(2 * m + j, 2 * m + (j + 1) % m, 3 * m) for j in range(m)]; s.add(np.array(P), np.array(uv), T, strip[0], w, twin, None, [], 'rivet')
    def add(s, P, uv, T, tile, w, twin, flip, weld, name): s.pieces.append(dict(P=P, uv=uv, T=T, tile=tile, w=w, twin=twin, flip=flip, weld=weld, name=name))
    def weights(s, P, w):
        if isinstance(w, str): return [{w: 1.0}] * len(P)
        if isinstance(w, dict): return [w] * len(P)
        return [top4(q) for q in w(P)]
    def sheet(s, width=2048): # all patches on one square picture; mirrored parts share theirs
        G = 3; k = 1.0
        while True:
            size = [(max(6, int(p.h * k)), max(6, int(p.w * k))) for p in s.patches]; turn = [h > w * 1.0 for h, w in size]; box = [(w, h) if t else (h, w) for (h, w), t in zip(size, turn)]; order = sorted(range(len(box)), key=lambda i: -box[i][0]); x = y = row = 0; at = {}
            for i in order:
                h, w = box[i]
                if x + w + 2 * G > width: x, y, row = 0, y + row, 0
                at[i] = (x + G, y + G); x += w + 2 * G; row = max(row, h + 2 * G)
                if w + 2 * G > width: y = 1e9
            if y + row <= width: break
            k *= .985
        out = {n: np.zeros((width, width) + ((3,) if n in ('color', 'normal') else ()), np.float32) for n in ('color', 'rough', 'metal', 'normal')}; out['normal'][:] = (.5, .5, 1); s.at = []
        for i, p in enumerate(s.patches):
            (h, w), t = size[i], turn[i]; f = cv2.INTER_AREA if k < 1 else cv2.INTER_LINEAR; hi = p.high; gx = np.gradient(hi, axis=1) / 1000 * (p.w - 1) / p.lu; gy = np.gradient(hi, axis=0) / 1000 * (p.h - 1) / p.lv; N = np.dstack([-gx, gy, np.ones_like(hi)]); X, Y = at[i]
            if t: N = np.dstack([-N[..., 1], -N[..., 0], N[..., 2]]) # the patch lies turned: u runs down the sheet
            N /= np.linalg.norm(N, axis=2, keepdims=True)
            for n, im in (('color', p.color), ('rough', p.rough), ('metal', p.metal), ('normal', N * .5 + .5)):
                im = cv2.resize(im.astype(np.float32), (w, h), interpolation=f); im = im.swapaxes(0, 1) if t else im; bh, bw = im.shape[:2]; out[n][Y - G:Y + bh + G, X - G:X + bw + G] = cv2.copyMakeBorder(im, G, G, G, G, cv2.BORDER_REPLICATE)
            s.at.append((X, Y, h, w, t))
        s.k = k; s.width = width; print('sheet scale', round(k, 3), 'used', round(sum(h * w for h, w in size) / width ** 2, 2)); return out
    def uv(s, piece):
        X, Y, h, w, t = s.at[piece['tile']]; u, v = np.clip(piece['uv'][:, 0], 0, 1), np.clip(piece['uv'][:, 1], 0, 1); a, b = (X + .5 + v * (h - 1), Y + .5 + u * (w - 1)) if t else (X + .5 + u * (w - 1), Y + .5 + v * (h - 1)); return np.stack([a / s.width, 1 - b / s.width], 1)
def top4(w): q = sorted(((v, k) for k, v in w.items() if v > .004), reverse=True)[:4]; z = sum(v for v, _ in q) or 1; return {k: float(v / z) for v, k in q}
