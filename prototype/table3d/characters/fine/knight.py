"""The mace knight, built plate by plate. The design is that of ../art/human.png; every part here is a real shape with its own material."""
import math, numpy as np, cv2
from kit import *
STEEL, DARK, BRASS, CREAM_, TEAL, HIDE, WOOD = map(rgb, ('#b9bcc4', '#4b4e58', '#d9a347', '#f4e8cc', '#0f6b62', '#7d4526', '#a86a35'))
R = -1 # the right side is -x
J = dict(root=(0, 0, 0), hips=(0, 0, .565), spine=(0, .004, .625), chest=(0, .006, .70), head=(0, .0, .888), sh=(-.152, .006, .815), el=(-.232, .010, .672), wr=(-.290, -.034, .553), hd=(-.313, -.053, .509), hip=(-.074, 0, .535), kn=(-.092, -.012, .298), an=(-.098, .016, .072), toe=(-.112, -.10, .02))
J = {k: np.array(v, float) for k, v in J.items()}

# ---------- materials ----------
def grit(p, cell, k=1): return noise(p.h, p.w, cell, p.seed + 3) * k
def steel(p, tint=1.0, worn='lrtb', hammer=1.0):
    big, fine = noise(p.h, p.w, 60, p.seed + 1), noise(p.h, p.w, 9, p.seed + 2, 2)
    c = lerp(STEEL * .86, STEEL * 1.08, ss(-.6, .6, big)); warm = ss(0, .7, noise(p.h, p.w, 110, p.seed + 9)); c = lerp(c, c * np.float32([1.06, 1.0, .92]), warm); p.color = (c * tint).astype(np.float32); p.metal[:] = 1; p.rough = .40 + .07 * fine + .07 * big; p.high = (big * .55 + fine * .05) * hammer
    lines = [] # old cuts
    q = np.random.RandomState(p.seed + 11)
    for _ in range(int(p.lu * p.lv * 700) + 1): a, x, y, l = q.rand() * 6.3, (q.rand() - .5) * p.lu, (q.rand() - .5) * p.lv, .004 + q.rand() * .012; lines.append([(x, y), (x + math.cos(a) * l, y + math.sin(a) * l)])
    m = p.ink(lines, .0009); p.put(m * .7, STEEL * 1.25, .3, None, -.18)
    if worn: e = 1 - ss(.0, .007, p.edge(worn) + .0016 * fine); p.put(e * .55, STEEL * 1.22, .28)
def brass(p):
    n = noise(p.h, p.w, 30, p.seed); f = noise(p.h, p.w, 6, p.seed + 1, 2); p.color = lerp(BRASS * .84, BRASS * 1.12, ss(-.6, .6, n)); p.metal[:] = 1; p.rough = .34 + .08 * f + .05 * n; p.high = f * .05
def iron(p): steel(p, .92, ''); p.rough -= .05
def black(p): p.color[:] = .012; p.rough[:] = 1
def spiral(x, y, a, r, turns, side, n=34): # one tendril that rolls up
    t = np.linspace(0, 1, n); k = r * (1 - t * .86); th = a + side * t * turns * 2 * np.pi; step = 2 * np.pi * turns * r / n; px = x + np.cumsum(np.cos(th) * k / r * step); py = y + np.cumsum(np.sin(th) * k / r * step); return list(zip(px, py))
def vine(w, h, n, k=1.0): # a stem with tendrils to both sides, in the middle of a patch w wide, h high
    out = [[(math.sin(t * 6.28) * w * .03, (t - .5) * h * .86) for t in np.linspace(0, 1, 30)]]
    for i in range(n):
        y = (-.43 + .80 * i / n) * h; r = min(w * .17, h * .5 / n) * k * (1 - .25 * i / n)
        for s in (1, -1): out += [spiral(0, y, math.pi / 2 - s * .75, r, 1.15, -s), spiral(s * r * 1.1, y + r * 1.4, math.pi / 2 - s * .2, r * .55, .8, s)]
    return out
def engrave(p, lines, width=.0015): # cut, darkened in the groove, gilt beside it
    m = p.ink(lines, width); halo = soft(p.ink(lines, width * 2.6), 1.2); p.put(np.clip(halo * 1.5, 0, 1) * .8, BRASS * .95, .34); p.put(m, DARK * 1.0, .55, None, -.75)
def plate(n=0, k=1.0, frame=True, tint=1.0, worn='lrtb', wide=.0015):
    def f(p):
        steel(p, tint, worn)
        if frame: d = p.edge(); g = np.exp(-((d - .0105) / .0011) ** 2); p.put(g, DARK * 1.2, .5, None, -.5)
        if n: engrave(p, vine(p.lu, p.lv, n, k), wide)
    return f
def mail(p): # rows of rings, each hooked into the next
    s = .0092; nx, ny = max(2, round(p.lu / s)), max(2, round(p.lv / (s * .62))); x, y = p.u * nx, p.v * ny; high = np.zeros_like(x)
    for o in (0, 1):
        yy = (y + o) / 2; row = np.floor(yy); fx = (x + .5 * o) % 1 - .5; fy = (yy % 1 - .5) * 1.16; r = np.hypot(fx, fy * 1.02); ring = np.clip(1 - ((r - .37) / .145) ** 2, 0, 1) ** .5; tilt = .35 * (fx * (1 if o else -1)); high = np.maximum(high, ring * (1 + tilt))
    b = noise(p.h, p.w, 50, p.seed + 1); p.high = high * 1.25; p.metal = .25 + .75 * ss(.1, .5, high); p.rough = .62 - .24 * ss(.2, .9, high); p.color = lerp(rgb('#14151a'), rgb('#8d929e') * (1 + .12 * b)[..., None], ss(.12, .8, high))
def weave(p, c, k=1.0): # cloth: threads, a little dye unevenness, darker toward the hem
    nx, ny = p.lu / .0034, p.lv / .0034; a, b = np.sin(p.u * nx * np.pi), np.sin(p.v * ny * np.pi); th = np.where((np.floor(p.u * nx) + np.floor(p.v * ny)) % 2 > 0, np.abs(a), np.abs(b)); n, f = noise(p.h, p.w, 90, p.seed + 1), noise(p.h, p.w, 14, p.seed + 2); tone = 1 + .07 * n + .035 * f + .035 * (th - .6)
    p.color = (np.asarray(c, np.float32) * tone[..., None] * lerp(np.float32([1.02, 1.0, .97]), np.float32([.97, 1.0, 1.03]), ss(-.5, .5, n))).astype(np.float32); p.rough = .88 - .05 * th; p.metal[:] = 0; p.high = th * .16 * k + f * .12
def folds(p, n, high, bend=.3, down=1.0, slant=0.0): # soft drapery: long ridges that wander, stronger toward the hem
    w = noise(p.h, p.w, max(20, p.w / n * 1.3), p.seed + 21, 2); x = p.u * n + bend * w + slant * p.v; f = .5 + .5 * np.sin(x * 2 * np.pi); f = f ** 1.5; k = ss(-.1, .5, p.v) if down else 1; p.high += f * high * k; p.color *= (1 - .16 * (1 - f) * k)[..., None]
def lace(p, d, w=.0155, at=.004): # a woven border along the distance d: green with golden leaves between two cords; x: how far along
    x = p.along; m = ss(at - .0006, at, d) * (1 - ss(at + w, at + w + .0006, d)); p.put(m, TEAL * .92, .8, None, .35); t = (d - at) / w
    for c in (.09, .91): g = np.exp(-(((t - c) / .085) ** 2)) * m; rope = .5 + .5 * np.sin(x / .0032 * np.pi * 2 + t * 5); p.put(np.clip(g * 1.4, 0, 1), BRASS * (1.0), .42, .75, .5); p.high += g * rope * .35
    q = (x / .0135) % 1 - .5; side = np.where(np.floor(x / .0135) % 2 > 0, 1, -1); u, v = q * .0135, (t - .5) * w; leaf = 1 - ss(.75, 1.0, np.hypot((u * .8 + v * side * .55) / .0046, (v - u * side * .7) / .0021)); stem = np.exp(-((v - side * .0012 * np.cos(q * np.pi)) / .0007) ** 2); g = np.clip(leaf + stem * .9, 0, 1) * m * (np.abs(t - .5) < .36); p.put(g, BRASS * 1.02, .4, .75, .5)
def cross(p, x0, y0, w, h, arm): # flared arms, stitched on
    c = arm * .5
    polys = [[(x0 - c, y0), (x0 - c * 1.75, y0 + h * .42), (x0 + c * 1.75, y0 + h * .42), (x0 + c, y0)], [(x0 - c, y0), (x0 - c * 1.35, y0 - h), (x0 + c * 1.35, y0 - h), (x0 + c, y0)], [(x0, y0 - c), (x0 - w, y0 - c * 1.75), (x0 - w, y0 + c * 1.75), (x0, y0 + c)], [(x0, y0 - c), (x0 + w, y0 - c * 1.75), (x0 + w, y0 + c * 1.75), (x0, y0 + c)]]
    m = p.area(polys); keep = p.high.copy(); tone = p.color.mean(2) / CREAM_.mean(); p.color = p.color + (TEAL * 1.05 * tone[..., None] - p.color) * m[..., None]; e = np.clip(soft(m, 2.2) * (1 - soft(m, 2.2)) * 4, 0, 1) * m; p.high = keep + soft(m, 1.2) * .55; p.put(e * .5, TEAL * .6)
def leather(p, holes=0, stitch=True):
    n, f = noise(p.h, p.w, 40, p.seed), noise(p.h, p.w, 5, p.seed + 1, 2); p.color = lerp(HIDE * .72, HIDE * 1.2, ss(-.6, .6, n + f * .3)); p.rough = .56 + .1 * f + .06 * n; p.metal[:] = 0; p.high = f * .28 + n * .2; d = p.edge('tb') if p.lu > p.lv else p.edge('lr'); e = 1 - ss(0, .0028, d); p.put(e * .8, HIDE * 1.45, .5, None, -.35)
    if stitch: x = (p.u * p.lu if p.lu > p.lv else p.v * p.lv); s = np.exp(-((d - .0052) / .0008) ** 2) * (np.abs((x / .0062) % 1 - .5) < .32); p.put(s, rgb('#e8cf98'), .8, None, .5); p.high -= np.exp(-((d - .0052) / .0014) ** 2) * .3
def wood(p, planks=0, along='v'):
    a, b = (p.v * p.lv, p.u * p.lu) if along == 'v' else (p.u * p.lu, p.v * p.lv); w = noise(p.h, p.w, 70, p.seed); g = np.sin((b + .004 * w) / .0011 + 3 * w + 2 * np.sin(a * 24)); f = noise(p.h, p.w, 7, p.seed + 1, 2); p.color = lerp(WOOD * .66, WOOD * 1.14, ss(-1.2, 1.2, g + w + f * .6)); p.rough = .66 + .08 * f; p.high = g * .13 + f * .1; p.metal[:] = 0
    if planks: q = np.abs((p.u * planks) % 1 - .5); gap = ss(.47, .492, q); p.put(gap, WOOD * .2, .9, None, -1.6)

# ---------- shape helpers ----------
def limb(o, e, bow=(0, 0)): # frame of a limb: point at t along, with forward f and outward s
    o, e = np.asarray(o), np.asarray(e); d = unit(e - o); f = unit(np.array([0, -1., 0]) - d * -d[1]); s = np.cross(d, f); s = s if s[0] * R > 0 else -s; L = np.linalg.norm(e - o); return o, d, f, s, L
def lofted(fr, rows, sq=2.0, bump=None): # rows: (t, forward radius, back radius, side radius, forward shift); a = 0 in front, + outward
    o, d, f, s, L = fr
    def at(a, t):
        rf, rb, rs_, sh = curve(rows, t); c, n = np.cos(a), np.sin(a); e = 2 / sq; c, n = np.sign(c) * np.abs(c) ** e, np.sign(n) * np.abs(n) ** e; k = 1 + (bump(a, t) if bump else 0)
        return o + d * (t * L)[..., None] + f * (np.where(c > 0, rf, rb) * c * k + sh)[..., None] + s * (rs_ * n * k)[..., None]
    return at
def span(at, a0, a1, t0, t1): return lambda u, v: at(np.radians(a0(v) + (a1(v) - a0(v)) * u) if callable(a0) else np.radians(a0 + (a1 - a0) * u), (t0(u) if callable(t0) else t0) + ((t1(u) if callable(t1) else t1) - (t0(u) if callable(t0) else t0)) * v)
def border(G, which='lrtb'): # the rim of a grid as one path
    q = []; top, right, bottom, left = G[0], G[:, -1], G[-1][::-1], G[:, 0][::-1]
    for c, r in zip('trbl', (top, right, bottom, left)):
        if c in which: q += list(r if not q else r[1:])
    return np.array(q)
def out(fn, u, v): e = 1e-3; p = np.asarray(fn(np.array([[u]]), np.array([[v]])))[0, 0]; a, b = np.asarray(fn(np.array([[u + e]]), np.array([[v]])))[0, 0] - p, np.asarray(fn(np.array([[u]]), np.array([[v + e]])))[0, 0] - p; return p, unit(np.cross(a, b))

def build(M):
    B_ = M.strip('brass', brass); I_ = M.strip('iron', iron, long=.3); K_ = M.strip('black', black, long=.03); L_ = M.strip('leather', lambda p: leather(p, stitch=False), .012, .2)
    def panel(name, fn, nu, nv, paint, w, rim=None, rim_r=.0032, rivets=(), rivet_r=.0036, middle=None, **k):
        G = M.sheet_of(fn, nu, nv, paint, w, name=name, **k); tw = k.get('twin', False); mid = middle if middle is not None else G.reshape(-1, 3).mean(0)
        if rim: q = border(G, rim); loop = rim == 'trbl'; q = q[:-1] if loop and np.linalg.norm(q[0] - q[-1]) < 1e-5 else q; M.tube(q, rim_r, B_ if k.get('gilt', True) else I_, w, closed=loop, twin=tw, sides=6, name=name + '_rim')
        for u, v in rivets: p, n = out(fn, u, v); n = n if (p - mid) @ n > 0 else -n; M.dome(p, n, rivet_r, B_, w, twin=tw)
        return G
    ringed = lambda G, w, r=.0034, twin=False, rows=(0, -1), st=B_: [M.tube(G[j][:-1], r, st, w, closed=True, twin=twin, name='ring') for j in rows]

    # ----- helmet: a great helm with a keel in front
    def helm(a, z): # z 0 top .. 1 bottom
        rx, ry = curve([(0, .0585, .0665), (.5, .0605, .069), (1, .0625, .072)], z); keel = np.exp(-(a / .20) ** 2) * .0075 * ss(-.1, .5, z); c, n = np.cos(a), np.sin(a); e = 2 / 2.35; X = rx * np.sign(n) * np.abs(n) ** e; Y = -ry * np.sign(c) * np.abs(c) ** e; low = .912 - .030 * np.exp(-(np.abs(a) / .95) ** 2.2); y0 = 1.046; return np.stack([-X, Y - keel - .002, y0 + (low - y0) * z], -1)
    def face(p):
        steel(p, 1.0, 'tb'); x, y = (p.u - .5) * 360, p.v
        front = 1 - ss(70, 71.5, np.abs(x)); p.high += front * 2.2; p.put(np.exp(-((np.abs(x) - 70.5) / 1.2) ** 2), DARK, .6)
        for c in np.linspace(-2, 2, 5):
            for r in range(3):
                if (r == 2 and abs(c) == 2) or abs(c) < .5: continue
                X, Y = c * 12.5, .655 + r * .085; d = np.hypot((x - X) / 360 * p.lu, (y - Y) * p.lv); p.put(1 - ss(.0037, .0043, d), rgb('#08080a'), 1, 0, -2.5); p.put(np.exp(-((d - .0051) / .0009) ** 2), BRASS, .4, None, .5)
        slit = (1 - ss(.0050, .0056, np.abs(y - .425) * p.lv)) * (1 - ss(47, 48, np.abs(x))) * ss(3.0, 4.2, np.abs(x)); p.put(slit, rgb('#050506'), 1, 0, -3)
    at = lambda u, v: helm((u - .5) * 2 * np.pi, v)
    M.sheet_of(at, 56, 14, face, 'head', closed=True, name='helm', vs=np.linspace(0, 1, 15))
    M.sheet_of(lambda u, v: helm(u * 2 * np.pi, 0 * u) * np.stack([1 - v, 1 - v, 1 + 0 * v], -1) + np.stack([0 * u, 0 * u, .013 * (1 - (1 - v) ** 2)], -1), 40, 5, lambda p: steel(p, .96, 't'), 'head', closed=True, name='crown', dense=.6)
    ang = np.linspace(-np.pi, np.pi, 57)[:-1]; ring = lambda z, g=0: np.array([helm(np.array(a), np.array(z)) * [1 + g, 1 + g, 1] for a in ang])
    for z, r in ((.0, .0042), (1.0, .0046)): M.tube(ring(z), r, B_, 'head', closed=True)
    band = lambda z0, z1, g: (lambda u, v: helm((u - .5) * 2 * np.pi, z0 + (z1 - z0) * v) * np.array([1 + g, 1 + g, 1]))
    def gilt(p): brass(p); d = p.edge('tb'); p.put(np.exp(-((d - .003) / .0009) ** 2), BRASS * .5, .5, None, -.6)
    M.sheet_of(band(.012, .125, .03), 56, 1, gilt, 'head', closed=True, dense=.8); M.sheet_of(band(.90, .992, .034), 56, 1, gilt, 'head', closed=True, dense=.8)
    for z, g in ((.068, .034), (.947, .038)):
        for a in np.linspace(-np.pi, np.pi, 17)[:-1]: q = helm(np.array(a), np.array(z)); M.dome(q * [1 + g, 1 + g, 1], [q[0], q[1], 0], .0038, B_, 'head')
    for s in (1, -1): # the gilt straps at the sides of the face, and the frame of the sight
        fn = lambda u, v, s=s: helm(np.radians(s * 71 + (u - .5) * 9), .125 + .775 * v) * np.array([1.05, 1.05, 1]); M.sheet_of(fn, 2, 8, gilt, 'head', flip=None, name='strap')
        for v in np.linspace(.08, .92, 6): q = fn(np.array(.5), np.array(v)); M.dome(q, [q[0], q[1], 0], .0034, B_, 'head')
    sight = [(math.radians(a), .425 + dz) for a, dz in [(a, -.062) for a in np.linspace(-49, 49, 23)] + [(52.5, 0)] + [(a, .062) for a in np.linspace(49, -49, 23)] + [(-52.5, 0)]]
    M.tube([helm(np.array(a), np.array(z)) * [1.035, 1.03, 1] for a, z in sight], .0036, B_, 'head', closed=True)
    M.sheet_of(lambda u, v: helm(np.radians((u - .5) * 7), .13 + .76 * v) * np.array([1.0, 1.045, 1]), 4, 8, gilt, 'head', name='keel')

    # ----- neck and shoulders of mail
    def coif(u, v): a = (u - .5) * 2 * np.pi; rx, ry, y0, z = curve([(0, .050, .054, 0, .935), (.3, .060, .063, .002, .893), (.62, .080, .070, .005, .866), (1, .092, .074, .006, .840)], v); w = 1 + .045 * np.sin(v * 17 + 1.2 * np.sin(a * 3)) * ss(.05, .3, v) * (1 - .6 * v); return np.stack([-np.sin(a) * rx * w, y0 - np.cos(a) * ry * w, z], -1)
    M.sheet_of(coif, 36, 14, mail, lambda P: [{'head': float(ss(.875, .915, p[2])) * .8, 'chest': 1 - .8 * float(ss(.875, .915, p[2]))} for p in P], closed=True, name='coif', dense=.9)

    # ----- the surcoat over chest and belly
    TR = [(0, .092, .074, .004, .852), (.10, .122, .089, .006, .835), (.28, .146, .100, .004, .79), (.52, .138, .097, .003, .72), (.80, .104, .083, .003, .645), (1, .093, .077, .003, .598)]
    def chest(a, v, g=0.0):
        rx, ry, y0, z = curve(TR, v); fold = .0042 * np.sin(a * 9 + v * 7) * ss(.45, 1, v) + .0042 * np.sin(a * 4 + 5 * v + 1) * ss(.3, .9, v) * (1 - ss(.9, 1, v)) + .0050 * np.sin(v * 24 + 3.4 * np.cos(a * 2 + .4) + 1.5 * np.sin(a * 5)) * ss(.42, .75, v) * (1 - ss(.92, 1, v)) + .010 * np.exp(-((v - .36) / .16) ** 2) * np.exp(-((np.abs(a) - .62) / .40) ** 2) - .004 * np.exp(-(a / .16) ** 2) * np.exp(-((v - .4) / .2) ** 2)
        c, n = np.cos(a), np.sin(a); e = 2 / 2.3; return np.stack([-(rx + fold + g) * np.sign(n) * np.abs(n) ** e, y0 - (ry + fold + g) * np.sign(c) * np.abs(c) ** e, z + 0 * a], -1)
    def coat(p):
        weave(p, CREAM_); w = p.lu; p.along = p.u * p.lu
        for s in (-.5, 0, .5): # front in the middle, back split over the seam
            keep = p.color.copy(), p.high.copy(); cross(p, s * w, p.lv * .10, .068, p.lv * .62, .030)
        lace(p, p.v * p.lv, .0145, .004); folds(p, 7, 2.6, .35, 1); folds(p, 5, 2.2, .7, 1.0, -.5)
    def upper(P): 
        out_ = []
        for p in P: z = p[2]; a = float(ss(.585, .64, z)); b = float(ss(.65, .74, z)); out_.append({'hips': 1 - a, 'spine': a * (1 - b), 'chest': a * b})
        return out_
    M.sheet_of(lambda u, v: chest((u - .5) * 2 * np.pi, v), 48, 22, coat, upper, closed=True, name='coat')
    bp = [chest(np.array(a), np.array(0.0)) for a in ang]; M.tube(bp, .0032, B_, 'chest', closed=True)
    # belt, buckle, strap over the back
    belt = lambda g: (lambda u, v: chest((u - .5) * 2 * np.pi, .885 + .115 * v, g)); 
    G = M.sheet_of(lambda u, v: belt(.0065)(u, v) + np.stack([0 * u, 0 * u, .004 - .010 * v], -1), 44, 2, leather, upper, closed=True, name='belt')
    for j in (0, -1): M.tube(G[j][:-1], .0022, L_, upper, closed=True, sides=5)
    c = chest(np.array(0.0), np.array(.945), .0125) + [0, 0, .0]; box = lambda w, h, n=5: [(w * x, h * z) for x, z in [(-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)]]
    M.tube([c + [x, 0, z] for x, z in box(.0185, .0175)], .0036, B_, 'hips', closed=True, sides=7); M.tube([c + [-.004, -.002, 0], c + [.012, -.0035, 0], c + [.021, -.003, 0]], .0024, B_, 'hips')
    def back(u, v): t = v; a = np.radians(180 - 62 + t * 118) + 0 * u; q = chest(a, .03 + .84 * t, .008 + .0016 * np.sin(np.pi * u)); k = chest(a, .03 + .84 * t + .02, .008) - chest(a - .02, .03 + .84 * t, .008); return q + (u - .5)[..., None] * np.stack([.017 * np.ones_like(u), 0 * u, .013 * np.ones_like(u)], -1)
    panel('baldric', back, 3, 22, leather, upper); q = back(np.array(.5), np.array(.42)); M.tube([q + [x * .9 + .3 * z, .004, z * .9 - .5 * x] for x, z in box(.0135, .0125)], .003, B_, 'chest', closed=True)

    # ----- hip plates: two rows on each side
    for i, (z0, z1, r0, r1, a0, a1) in enumerate(((.553, .492, .109, .140, 26, 158), (.600, .528, .098, .132, 22, 162))):
        def fauld(u, v, z0=z0, z1=z1, r0=r0, r1=r1, a0=a0, a1=a1): a = np.radians(a0 + (a1 - a0) * u); sag = .013 * np.sin(np.pi * np.clip((u * 3) % 1, 0, 1)) * v + .012 * np.sin(np.pi * u) * v; r = r0 + (r1 - r0) * v ** .8 + .006 * np.sin(np.pi * v); return np.stack([-np.sin(a) * r * 1.03, .003 - np.cos(a) * r * .84, z0 + (z1 - z0) * v - sag], -1)
        def pf(p, i=i): steel(p); d = p.edge('tb'); p.put(np.exp(-((d - .0095) / .001) ** 2), DARK, .5, None, -.5); engrave(p, [[(x + k * p.lu / 3, y) for x, y in l] for k in (-1, 0, 1) for l in [[(y_, x_) for x_, y_ in q] for q in vine(p.lv * .8, p.lu / 3, 2, .95)]], .0014); [p.put(np.exp(-(((p.u - k) * p.lu) / .0016) ** 2), DARK * .6, .6, None, -1.4) for k in (1 / 3, 2 / 3)]
        panel(f'fauld{i}', fauld, 24, 5, pf, lambda P: [{'hips': 1 - .32 * float(ss(.57, .48, p[2])) * float(ss(.05, .10, abs(p[0]))), 'legR': .32 * float(ss(.57, .48, p[2])) * float(ss(.05, .10, abs(p[0])))} for p in P], rim='rbl', rim_r=.0034, rivets=[(x, .2) for x in (.03, .3, .363, .637, .70, .97)], middle=np.array([0, 0, .54]), twin=True)

    # ----- skirt: one swinging bell, several layers on it (weights come from the cloth bones)
    skirt(M, B_, L_, I_)

    # ----- legs
    th, sh = limb(J['hip'], J['kn']), limb(J['kn'], J['an'])
    G = panel('cuisse', span(lofted(th, [(0, .060, .058, .060, 0), (.35, .061, .060, .058, .002), (.75, .049, .047, .046, .001), (1, .041, .040, .041, 0)], 2.15), 180, -180, .02, .97), 26, 8, lambda p: (steel(p, .97), engrave(p, vine(p.lu * .42, p.lv, 3, .9))), 'legR', twin=True, closed=True); ringed(G, 'legR', twin=True, rows=(-1,))
    cf = [(0, .046, .044, .046, .002), (.08, .046, .052, .046, 0), (.30, .046, .064, .051, -.004), (.55, .040, .055, .043, -.002), (.82, .032, .035, .032, 0), (1, .036, .038, .036, 0)]
    G = panel('greave', span(lofted(sh, cf, 2.1, lambda a, t: .10 * np.exp(-(a / .24) ** 2)), 180, -180, .07, .97), 30, 12, lambda p: (steel(p), engrave(p, vine(p.lu * .5, p.lv, 4, 1.0)), [p.put(np.exp(-(((p.u - k) * p.lu) / .0013) ** 2), DARK * .7, .6, None, -1) for k in (.27, .73)]), 'shinR', twin=True, closed=True); ringed(G, 'shinR', twin=True, r=.0040)
    kn = J['kn']; fk = unit(np.array([.10 * R, -1, .02]))
    def cop(u, v): # knee: a keeled dome
        a, b = np.radians((u - .5) * 214), (v - .5) * 2; r = .0535 * (1 - .20 * np.abs(b) ** 2.4) + .012 * np.exp(-(a / .30) ** 2) * (1 - b * b); return kn + np.stack([R * np.sin(a) * r * .98, -np.cos(a) * r - .004, -b * .047 - .010 * np.exp(-(a / .5) ** 2) * b ** 3], -1)
    panel('poleyn', cop, 22, 9, plate(1, 1.0, False), 'kneeR', rim='trbl', rim_r=.0036, middle=kn, twin=True)
    for s in (1, -1):
        def wing(u, v, s=s): a = np.radians(-75 + 150 * u); k = np.sqrt(v); return kn + np.array([R * s * .052, .010, 0]) + np.stack([R * s * (.012 * (1 - v)), -np.cos(a) * -.036 * k, np.sin(a) * .040 * k * (1 + .12 * np.cos(a * 5))], -1)
        panel('wing', wing, 14, 3, lambda p: steel(p, 1.02, 'b'), 'kneeR', rim='b', rim_r=.0032, middle=kn, twin=True, dense=.8); M.dome(kn + [R * s * .063, .010, 0], [R * s, 0, 0], .0085, B_, 'kneeR', twin=True, sides=9)
    for i, (z, r) in enumerate(((.050, .054), (-.051, .0495))): # the plates above and below the knee
        fn = lambda u, v, z=z, r=r: kn + np.stack([R * np.sin(np.radians((u - .5) * 190)) * r * (1 - .05 * v), -np.cos(np.radians((u - .5) * 190)) * r - .002, z * .62 + z * .62 * v * 1.0 + 0 * u], -1); panel(f'kn{i}', fn, 16, 2, lambda p: steel(p, .96), 'legR' if z > 0 else 'shinR', rim='rbl', rim_r=.0028, middle=kn, twin=True, dense=.8)
    foot(M, B_, I_)

    # ----- arms
    ar, fo = limb(J['sh'], J['el']), limb(J['el'], J['wr'])
    M.sheet_of(span(lofted(ar, [(-.25, .046, .046, .044, 0), (.1, .054, .053, .052, 0), (.5, .047, .045, .046, .001), (.85, .041, .041, .041, 0), (1.22, .038, .038, .038, 0)], 2, lambda a, t: .035 * np.sin(t * 34 + np.sin(a * 2)) * ss(.45, .75, t)), 180, -180, -.25, 1.22), 22, 14, mail, lambda P: [arm_w(p) for p in P], closed=True, twin=True, name='sleeve')
    sc = J['sh'] + np.array([.004 * R, 0, .004]); ax = ar[1]
    def dome(u, v): # shoulder: a big shell, higher toward the neck
        a = np.radians(-146 + 292 * u); b = v; th_ = np.radians(.4 + 97.6 * b ** .92); side = unit(np.array([R * .80, 0, .60])); f = np.array([0, -1., 0]); up = np.cross(side, f); up = up if up[2] > 0 else -up; r = .0835 + .006 * np.sin(np.pi * b) + .0035 * np.exp(-((b - .8) / .1) ** 2)
        down = -up; d = np.cos(a)[..., None] * down + np.sin(a)[..., None] * f; return sc + side * (np.cos(th_) * r * .90 - .012)[..., None] + d * (np.sin(th_) * r * (1.05 + .10 * np.cos(a) + .10 * np.clip(-np.cos(a), 0, 1)))[..., None]
    def pauldron(p):
        steel(p); d = (1 - p.v) * p.lv; p.put(np.exp(-((d - .012) / .0012) ** 2), DARK, .5, None, -.8); lines = []
        for k in np.linspace(-.36, .36, 5): lines += [[(x + k * p.lu, y - p.lv * .14) for x, y in l] for l in vine(p.lu * .24, p.lv * .55, 2, 1.0)]
        engrave(p, lines, .0016)
    G = panel('pauldron', dome, 34, 10, pauldron, 'padR', rim='rbl', rim_r=.0046, rivets=[(x, .90) for x in np.linspace(.05, .95, 11)], rivet_r=.0040, middle=sc, twin=True)
    for i, t in enumerate((.42, .62)): # plates down the arm
        fn = span(lofted(ar, [(t - .14, .0555 - i * .001, .055 - i * .001, .057 - i * .001, 0), (t + .16, .0635 - i * .003, .062 - i * .003, .066 - i * .003, 0)]), -52, 232, t - .13, lambda u, t=t: t + .10 + .05 * np.sin(np.pi * u)); panel(f'lame{i}', fn, 20, 3, plate(0), 'armR' if i else {'armR': .75, 'padR': .25}, rim='rbl', rim_r=.0034, rivets=[(.06, .5), (.94, .5)], middle=J['sh'] + ax * t * ar[4], twin=True)
    el = J['el']; hinge_out = unit(np.array([R * .8, .62, .12])) # the point of the elbow looks back and out
    def couter(u, v): a, b = np.radians((u - .5) * 230), (v - .5) * 2; e1 = np.array([0, 1., 0]); d = unit(ar[1] + fo[1]); e1 = unit(e1 - d * (e1 @ d)); e2 = np.cross(d, e1); e2 = e2 if e2[0] * R > 0 else -e2; r = .0525 * (1 - .20 * np.abs(b) ** 2.2) + .014 * np.exp(-(a / .42) ** 2 - (b / .55) ** 2); return el + (np.cos(a) * r)[..., None] * e1 + (np.sin(a) * r)[..., None] * e2 + (b * .040)[..., None] * d
    panel('couter', couter, 20, 9, plate(1, 1.0, False), 'elbowR', rim='trbl', rim_r=.0036, middle=el, twin=True)
    def ew(u, v): a = np.radians(-80 + 160 * u); k = np.sqrt(v); d = unit(ar[1] + fo[1]); return el + np.array([R * .050, .006, 0]) + np.stack([R * .010 * (1 - v), np.cos(a) * -.034 * k, 0 * a], -1) + (np.sin(a) * .040 * k)[..., None] * d
    panel('elbow_wing', ew, 14, 3, lambda p: steel(p, 1.02, 'b'), 'elbowR', rim='b', rim_r=.0032, middle=el, twin=True, dense=.8); M.dome(el + [R * .061, .006, 0], [R, 0, 0], .0085, B_, 'elbowR', twin=True, sides=9)
    G = panel('vambrace', span(lofted(fo, [(.10, .0425, .0425, .042, 0), (.3, .0440, .045, .0445, 0), (.7, .0365, .037, .0375, 0), (1.0, .034, .034, .035, 0)], 2.1), 180, -180, .12, .98), 24, 8, lambda p: (steel(p), engrave(p, vine(p.lu * .55, p.lv, 3, 1.0)), [p.put(np.exp(-(((p.u - k) * p.lu) / .0013) ** 2), DARK * .7, .6, None, -1) for k in (.2, .8)]), 'foreR', twin=True, closed=True); ringed(G, 'foreR', twin=True, r=.0040)
    hand(M, B_, I_, fo); shield(M, B_, I_); mace(M, B_, I_)

def arm_w(p):
    a, e = J['sh'], J['el']; t = ((p - a) @ (e - a)) / ((e - a) @ (e - a)); k = float(ss(.80, 1.10, t)); c = float(ss(.10, -.22, t)) * .6; return {'chest': c, 'armR': (1 - k) * (1 - c), 'foreR': k}

# ---------- the skirt ----------
COLS, ROWS, TOP_, LOW_ = 14, 3, .560, .232
def bell(a, z): # the resting surface: a = 0 in front, + to the right
    t = np.clip((TOP_ - z) / (TOP_ - LOW_), 0, 1.1); return .0985 + .066 * t ** .7, .080 + .070 * t ** .72 # half widths to the side and to the front
def cloth_w(P):
    out_ = []; zs = np.linspace(TOP_, LOW_, ROWS + 1)
    for x, y, z in P:
        a = math.atan2(-x, -y) / (2 * math.pi) * COLS % COLS; i = int(a); f = a - i; f = f * f * (3 - 2 * f); r = (TOP_ - z) / (TOP_ - LOW_) * ROWS - .5; w = {}
        for c, k in ((i % COLS, 1 - f), ((i + 1) % COLS, f)):
            if r <= -.5: w['hips'] = w.get('hips', 0) + k; continue
            j = int(math.floor(r)); g = r - j
            for q, h in ((j, 1 - g), (j + 1, g)): n = 'hips' if q < 0 else f'c{c}_{min(q, ROWS - 1)}'; w[n] = w.get(n, 0) + k * h
        out_.append(w)
    return out_
def skirt(M, B_, L_, I_):
    def layer(a, z, g, pleat=0.0, n=0, ph=0.0): # g: how far outside the bell
        rx, ry = bell(a, z); g = g - .012 * ss(.44, .50, z); t = np.clip((TOP_ - z) / (TOP_ - LOW_), 0, 1); w = g + pleat * t ** 1.1 * np.sin(n * a + ph + .6 * np.sin(a * 3)); return np.stack([-np.sin(a) * (rx + w), .003 - np.cos(a) * (ry + w), z + 0 * a], -1)
    def two(name, fn, nu, nv, paint, inside, closed=False, twin=False, rim=None, **k): # cloth with an inner side
        G = M.sheet_of(fn, nu, nv, paint, cloth_w, closed=closed, twin=twin, name=name, **k); e = lambda u, v: fn(u, v) - unit(np.asarray(fn(u, v)) * [1, 1, 0]) * .0035; M.sheet_of(e, nu, nv, inside, cloth_w, closed=closed, twin=twin, flip='in', dense=.35, name=name + '_in')
        if rim: q = border(G, rim); M.tube(q, .0026, M.strip('cord', lambda p: (brass(p), setattr(p, 'high', p.high + .5 * np.sin(p.u * 260 + p.v * 9)), setattr(p, 'metal', p.metal * .7))), cloth_w, closed=closed, twin=twin, sides=5)
        return G
    two('mailskirt', lambda u, v: layer((u - .5) * 2 * np.pi, .548 - .20 * v, -.013, .004, 9), 44, 8, mail, mail, closed=True, dense=.8)
    hem = lambda a: .243 + .010 * np.sin(a * 5 + 1) * 1.0
    def green(p): weave(p, TEAL); folds(p, 23, 2.6, .5); p.along = p.u * p.lu; lace(p, (1 - p.v) * p.lv, .0165, .004); f = noise(p.h, p.w, 60, 4); p.color *= (1 - .22 * ss(.55, 1, 1 - p.v) + .05 * f)[..., None]
    dark = lambda p: (weave(p, TEAL * .55))
    two('green', lambda u, v: layer((u - .5) * 2 * np.pi, .545 + (hem((u - .5) * 2 * np.pi) - .545) * v, .004, .0175, 11), 88, 11, green, dark, closed=True, dense=.9)
    def drape(u, v): a = np.radians(40 + 118 * u); low = .262 + .165 * np.clip(1 - u / .62, 0, 1) ** 1.25 + .05 * np.clip((u - .75) / .25, 0, 1) ** 1.5; z = .550 + (low - .550) * v; return layer(a, z, .003 + .026 * ss(.50, .41, z), .0130, 9, .7)
    def cream(p): weave(p, CREAM_); folds(p, 6, 3.4, .5, 1, -1.2); d = (1 - p.v) * p.lv; p.along = p.u * p.lu; lace(p, d, .0150, .004)
    two('drape', drape, 30, 11, cream, lambda p: weave(p, CREAM_ * .7), twin=True, rim='rbl')
    for back in (0, 1): # the long strips before and behind
        def strip(u, v, b=back):
            half = (.066 if not b else .070) * (1 + .12 * v); x = (u - .5) * 2; z = .600 + (.250 - .018 * (1 - np.abs(x)) * 1.2 + .004 * np.cos(x * 9) - .600) * v; rx, ry = bell(0, z); X = x * half; Y = ry * np.sqrt(np.clip(1 - (X / rx) ** 2, .05, 1)) + .0215 * ss(.60, .54, z) + (.0070 * np.sin(x * 5.2 + .7) + .0045 * np.sin(x * 11 + 2)) * v ** .8; return np.stack([-X if not b else X, .003 - Y if not b else .003 + Y, z], -1)
        def sp(p, b=back):
            weave(p, CREAM_); folds(p, 3, 2.4, .5, 1, .3); d = p.edge('lrb'); side = p.edge('lr'); low = p.edge('b'); p.along = np.where(side < low, p.v * p.lv, p.u * p.lu); lace(p, d, .0145, .0035)
            if b: m = p.area([[(-.013, p.lv / 2), (-.0165, p.lv * .08), (.0165, p.lv * .08), (.013, p.lv / 2)]]); p.put(m, TEAL * 1.05, None, None, .5)
            y = -p.lv * .36; s = .021; petals = [[(s * (.0 + .34 * math.sin(t) * (1 - .3 * math.cos(t))), y + s * (.35 - .85 * math.cos(t))) for t in np.linspace(0, 6.28, 24)]]
            for k in (1, -1): petals.append([(k * s * q[0], y + s * q[1]) for q in ((.12, -.2), (.35, .35), (.72, .62), (1.0, .35), (.92, .02), (.72, .0), (.78, .28), (.62, .32), (.42, -.05), (.3, -.4))]); petals.append([(k * s * q[0], y + s * q[1]) for q in ((0, -.45), (.28, -.62), (.5, -1.0), (.16, -.85), (0, -1.15))])
            petals.append([(-s * .55, y - s * .42), (s * .55, y - s * .42), (s * .55, y - s * .22), (-s * .55, y - s * .22)]); p.put(p.area(petals), BRASS, .4, .75, .7)
        two(f'strip{back}', strip, 12, 14, sp, lambda p: weave(p, CREAM_ * .7), rim='rbl', flip=None)
    def tail(u, v): x = (u - .5) * .026 * (1 - .75 * ss(.93, 1, v)); z = .590 - .180 * v; rx, ry = bell(0, z); return np.stack([-x, .003 - ry - .0295 * ss(.61, .55, z) + 0 * u - .002 * np.sin(np.pi * u), z], -1)
    def tp(p): leather(p); [p.put(1 - ss(.0021, .0027, np.hypot((p.u - .5) * p.lu, (p.v - k) * p.lv)), rgb('#120a06'), .9, 0, -1.2) for k in (.38, .52, .66, .80)]; [p.put(np.exp(-((np.hypot((p.u - .5) * p.lu, (p.v - k) * p.lv) - .0034) / .0008) ** 2), BRASS, .4, .9, .5) for k in (.38, .52, .66, .80)]
    G = M.sheet_of(tail, 3, 12, tp, cloth_w, name='tail'); M.tube(border(G, 'rbl'), .0022, L_, cloth_w, sides=5)

# ---------- foot, hand, shield, mace ----------
def foot(M, B_, I_):
    a, k = J['an'], math.radians(9) * R; f = np.array([math.sin(k), -math.cos(k), 0]); s = np.array([R * math.cos(k), R * math.sin(k) * -1 * -1, 0]); s = unit(s - f * (s @ f)); base = np.array([a[0], a[1], 0])
    def body(l, w): # l: along the foot, -.045 heel .. .140 toe; w: 0..1 across, over the instep
        hw, hh, toe = curve([(-.054, .002, .020, 0), (-.050, .018, .036, 0), (-.03, .036, .058, 0), (0, .0395, .078, 0), (.03, .041, .068, 0), (.07, .046, .050, .002), (.105, .044, .037, .003), (.13, .030, .027, .002), (.143, .014, .018, 0), (.150, .001, .004, 0)], l); th = np.pi * (1 - w); c = np.cos(th); n = np.sin(th) ** .8; return base + f * l[..., None] + s * (hw * np.sign(c) * np.abs(c) ** .8 + toe)[..., None] + np.stack([0 * l, 0 * l, .004 + hh * n], -1)
    w = lambda P: [{'footR': 1 - float(ss(.062, .088, (p - base) @ f)), 'toeR': float(ss(.062, .088, (p - base) @ f))} for p in P]
    M.sheet_of(lambda u, v: body(-.054 + .068 * v ** 1.4, u), 16, 6, lambda p: steel(p), 'footR', twin=True, name='heel')
    cuts = [(.122, .150), (.100, .127), (.078, .105), (.055, .083), (.030, .060), (.002, .035)]
    for i, (l0, l1) in enumerate(cuts):
        g = .0016 * (i + 1); fn = lambda u, v, l0=l0, l1=l1, g=g: body(l0 + (l1 - l0 + .006 * np.sin(np.pi * u)) * v, u) + (np.stack([0 * u, 0 * u, g * np.sin(np.pi * u)], -1) + s * (np.cos(np.pi * (1 - u)) * g)[..., None]); G = M.sheet_of(fn, 16, 5 if i == 0 else 3, lambda p: (steel(p, 1.0 if i % 2 else .95, 'b'), p.put(np.exp(-(((1 - p.v) * p.lv - .005) / .0009) ** 2), DARK, .5, None, -.5)), w, twin=True, name='lame'); M.tube(G[-1] if i else G[0], .0021, B_ if i == 5 else I_, w, twin=True, sides=5)
    M.dome(base + f * .010 + s * .040 + [0, 0, .056], s, .007, B_, 'footR', twin=True); M.dome(base + f * .010 - s * .040 + [0, 0, .056], -s, .007, B_, 'footR', twin=True)
    sole = [base + f * l + s * (hw * q + .002) + [0, 0, .0045] for l, hw, q in [(-.049, .012, 1), (-.03, .037, 1), (.0, .041, 1), (.04, .044, 1), (.075, .048, 1), (.105, .046, 1), (.13, .032, 1), (.146, .010, 1), (.146, .010, -1), (.13, .030, -1), (.105, .043, -1), (.075, .046, -1), (.04, .043, -1), (.0, .041, -1), (-.03, .037, -1), (-.049, .012, -1)]]; M.tube(sole, .0055, B_, w, closed=True, twin=True, up=(0, 0, 1), sides=6)
    c = np.mean(sole, 0); M.sheet_of(lambda u, v: np.stack([np.interp(u, np.linspace(0, 1, 17), [q[i] for q in sole + sole[:1]]) * v + c[i] * (1 - v) if i < 2 else 0 * u + .001 for i in range(3)], -1), 16, 1, lambda p: leather(p, stitch=False), w, twin=True, flip='down', dense=.3, name='sole')

BIG = 1.14 # the size of the hands
GRIP = {} # where the fist closes, for the rig: point, knuckle way, thumb way
def hand(M, B_, I_, fo):
    h = fo[1]; t = np.array([0, -1., 0]); t = unit(t - h * (t @ h)); n = np.cross(t, h); n = n if n[0] * R < 0 else -n # h: toward the knuckles, t: toward the thumb, n: out of the palm (inward)
    w0 = J['wr']; P = lambda a, b, c: w0 + (h * np.asarray(a)[..., None] + t * np.asarray(b)[..., None] + n * np.asarray(c)[..., None]) * BIG
    # the flared cuff
    fr = (w0, h, t, -n, 1.0); G = M.sheet_of(span(lofted(fr, [(-.062, .0465, .0465, .044, 0), (-.03, .041, .041, .038, 0), (0, .0325, .0325, .030, 0), (.012, .034, .034, .027, 0)]), 180, -180, -.060, .012), 22, 5, lambda p: (steel(p, 1.03), p.put(np.exp(-((p.v * p.lv - .012) / .001) ** 2), DARK, .5, None, -.6)), 'handR', closed=True, twin=True, name='cuff'); [M.tube(G[j][:-1], r, B_, 'handR', closed=True, twin=True) for j, r in ((0, .0042), (-1, .003))]
    # back of the hand: three plates over the palm
    pal = lambda u, v, l0, l1, g: (lambda a, l: P(l, np.cos(a) * (.0315 + g + .004 * ss(0, .05, l)), -np.sin(a) * (.0175 + g) - .004))(np.pi * (1.12 - 1.24 * u), l0 + (l1 - l0) * v)
    for i, (l0, l1) in enumerate(((.036, .062), (.020, .044), (.004, .028))): G = M.sheet_of(lambda u, v: pal(u, v + .10 * np.sin(np.pi * u) * v, l0, l1, .0015 * (i + 1)), 14, 2, lambda p: steel(p, 1.0, 'b'), 'handR', twin=True, name='palm_plate', dense=.9); M.tube(G[-1], .002, I_, 'handR', twin=True, sides=5)
    M.sheet_of(lambda u, v: P(.004 + .054 * v, (u - .5) * .060, .0135 + .003 * np.sin(np.pi * v) + 0 * u), 4, 4, lambda p: leather(p, stitch=False), 'handR', twin=True, dense=.6, name='palm')
    # four fingers, each three plated joints round the grip
    c = np.array([.074, 0, .034]); rad = .0265 # middle of the grip, seen from the wrist
    for k in range(4):
        b = .0255 - k * .0168; big = (1.0, 1.06, 1.0, .88)[k]; r = .0104 * big; kn = np.array([.060 + (.002, .004, .002, -.003)[k], -.003]); ways = np.radians([-4, -78, -158]); L = [.034 * big, .025 * big, .021 * big]; q = kn
        M.dome(P(kn[0], b, kn[1] - .008), -n + h * .5, .0098 * big, I_, 'handR', high=.85, twin=True, sides=8)
        for j in range(3):
            d = np.array([math.cos(ways[j]), -math.sin(ways[j])]); e = q + d * L[j]; o = np.array([d[1], -d[0]]); bone = 'grip1R' if j == 0 else 'grip2R'
            def seg(u, v, q=q, e=e, o=o, r=r, j=j, b=b): a = 2 * np.pi * u; m = np.stack([q[i] + (e[i] - q[i]) * (v * 1.12 - .06) for i in range(2)], -1); taper = r * (1.06 - .10 * v - .06 * j) * np.where(v > .97, .72, 1) * (1 + .10 * np.sin(np.pi * v)); s1, s2 = np.cos(a) * taper, np.sin(a) * taper * .92; return P(m[..., 0] + o[0] * s1, b + s2, m[..., 1] + o[1] * s1)
            G = M.sheet_of(seg, 9, 4, lambda p: (steel(p, (1.04, .98, .94)[j], 'b'), p.put(np.exp(-((p.v * p.lv - .004) / .0011) ** 2), DARK * .7, .6, None, -.7)), bone, closed=True, twin=True, dense=.55, name='finger'); m = len(M.pieces)
            tip = G[-1][:-1].mean(0); M.dome(tip, G[-1][:-1].mean(0) - G[0][:-1].mean(0), r * .80, I_, bone, high=.6, twin=True, sides=8); q = e
    tq = [np.array(v) for v in ((.016, .026, .010), (.042, .043, .026), (.066, .040, .052), (.078, .022, .063))]
    for j in range(3):
        a0, a1 = P(*tq[j]), P(*tq[j + 1]); d = unit(a1 - a0); x = unit(np.cross(d, n)); y = np.cross(d, x); r = (.0145, .0125, .0110)[j]
        G = M.sheet_of(lambda u, v: a0 + (a1 - a0) * (v * 1.1 - .05)[..., None] + (x * np.cos(2 * np.pi * u)[..., None] + y * np.sin(2 * np.pi * u)[..., None]) * (r * (1.05 - .12 * v + .06 * np.sin(np.pi * v)) * BIG)[..., None], 9, 4, lambda p: steel(p, (1.0, 1.04, .97)[j], 'b'), 'handR' if j == 0 else 'thumbR', closed=True, twin=True, dense=.55, name='thumb'); M.dome(G[-1][:-1].mean(0), d, r * .86, I_, 'thumbR' if j else 'handR', high=.6, twin=True, sides=8)
    GRIP.update(at=P(c[0], 0., c[2]), h=h, t=t, n=n, k1=P(.060, 0., -.003), k2=P(.060 + .034, 0., -.001), th=P(*tq[1]))

def shield(M, B_, I_): # its own space: middle at 0, front -y, up z; put on the left forearm by the rig
    top, low = .150, -.205
    def half(v): return curve([(0, .100), (.12, .1075), (.42, .1085), (.66, .083), (.85, .046), (.96, .014), (1, .003)], v)[0]
    def sh(u, v, g=0.0): x = (u - .5) * 2; w = half(v); X = x * w; z = top + (low - top) * v + .020 * (1 - np.abs(x)) ** 1.0 * (1 - v) ** 3; return np.stack([X, -.022 * (1 - (X / .11) ** 2) - g - .006 * np.exp(-(X / .035) ** 2) * (1 - v), z], -1)
    X0 = np.array([.40, 0, .60]) # parked beside the body while the parts are made
    def paint(p):
        weave(p, TEAL * 1.0, .4); n = noise(p.h, p.w, 60, 8); f = noise(p.h, p.w, 10, 9); p.rough = .52 + .10 * f; p.color *= (1 + .10 * n)[..., None]; p.high += f * .15; w = half(p.v); x = (p.u - .5) * 2 * w; y = top + (low - top) * p.v
        q = lambda polys: ingrid(p, x, y, polys)
        G = BRASS * np.float32([1.03, 1.0, .92])
        tower = q([[(-.040, -.055), (-.034, .055), (.034, .055), (.040, -.055)]]); head = q([[(-.050, .055), (-.050, .082), (.050, .082), (.050, .055)]]); teeth = q([[(k * .0235 - .0068, .080), (k * .0235 - .0068, .100), (k * .0235 + .0068, .100), (k * .0235 + .0068, .080)] for k in (-2, -1, 0, 1, 2)]); foot_ = q([[(-.056, -.055), (-.052, -.040), (.052, -.040), (.056, -.055)], [(-.060, -.068), (-.060, -.054), (.060, -.054), (.060, -.068)]]); m = np.maximum.reduce([tower, head, teeth, foot_])
        p.put(m, G, .36, .9, 1.9); p.high += np.maximum(head, teeth) * .9 + foot_ * .8; rim_ = np.clip(soft(m, 3) * (1 - m) * 2.4, 0, 1); p.put(rim_ * .6, TEAL * .45)
        row = np.floor((y + .07) / .0135); br = np.abs(((y + .07) / .0135) % 1 - .5); bx = np.abs((x / .021 + .5 * (row % 2)) % 1 - .5); g = np.maximum(ss(.42, .47, br), ss(.455, .48, bx)) * m; p.put(g * .9, BRASS * .42, .6, .6, -.7); shade = ss(-.01, .045, x) * m; p.put(shade * .28, BRASS * .55)
        arch = lambda cx, cy, r, h: [(cx - r, cy - h), (cx - r, cy)] + [(cx - r * math.cos(t), cy + r * math.sin(t) * 1.25) for t in np.linspace(0, math.pi, 10)] + [(cx + r, cy - h)]
        d = q([arch(0, -.020, .0125, .032), arch(-.016, .032, .0048, .016), arch(.016, .032, .0048, .016)]); p.put(d, TEAL * .5, .8, 0, -2.4); e = np.clip(soft(d, 2) * 2.2, 0, 1) * (1 - d) * m; p.put(e * .8, BRASS * 1.2, .3, None, .5)
        edge = np.minimum((w - np.abs(x)), 9); fr = np.exp(-((np.minimum(edge, (top + .02 * (1 - np.abs(x / w)) - y)) - .021) / .0011) ** 2); p.put(fr * .9, BRASS, .4, .8, .4)
    fn = lambda u, v: sh(u, v) + X0; vs = np.r_[np.linspace(0, .9, 14), .94, .975, 1]; G = M.sheet_of(fn, 16, 16, paint, 'shield', vs=vs, flip=None, name='shield')
    bk = lambda u, v: sh(u, v, -.009) + X0; Gb = M.sheet_of(bk, 16, 16, lambda p: wood(p, 6), 'shield', vs=vs, flip='back', name='shield_back')
    # the steel edge: a wide rolled band with rivets
    us = np.linspace(0, 1, 13); path = [sh(np.array(u), np.array(0.0)) for u in us] + [sh(np.array(1.0), np.array(v)) for v in np.linspace(.05, .97, 20)] + [sh(np.array(.5), np.array(1.0)) + [0, 0, -.004]] + [sh(np.array(0.0), np.array(v)) for v in np.linspace(.97, .05, 20)]; path = np.array(path); mid = np.array([0, 0, 0]); t = unit(np.roll(path, -1, 0) - np.roll(path, 1, 0)); inn = np.cross(t, np.array([0, -1., 0])); inn = inn * np.sign(((mid - path) * inn).sum(1))[:, None]
    def edge(u, v): i = np.clip(np.round(u * len(path)).astype(int), 0, len(path)) % len(path); a = -np.pi * (v * 1.0) + .25; return path[i] + inn[i] * ((1 + np.cos(a)) * .0092 - .003)[..., None] + np.stack([0 * u, np.sin(a) * .0085 + .003, 0 * u], -1) + X0
    M.sheet_of(edge, len(path), 6, lambda p: steel(p, 1.0, ''), 'shield', closed=True, name='shield_rim', dense=.7)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([path, path[:1]]), axis=0), axis=1))]
    for q in np.arange(.012, s[-1], .0335): i = np.searchsorted(s, q) % len(path); M.dome(path[i] + inn[i] * .0068 + [0, -.0062, 0] + X0, [0, -1, 0], .0050, B_, 'shield')
    for z in (.052, -.052): # straps for the arm
        fn = lambda u, v, z=z: X0 + np.stack([(u - .5) * .118, .014 + .064 * np.sin(np.pi * u) ** .55, z + (v - .5) * .024], -1); G = M.sheet_of(fn, 14, 2, leather, 'shield', name='armstrap', flip='back'); [M.tube(G[j], .0018, L2(M), 'shield', sides=4) for j in (0, -1)]; [M.dome(X0 + [k * .060, .013, z], [0, 1, 0], .005, B_, 'shield') for k in (-1, 1)]
    M.shield_at = X0
def L2(M): return M.strip('leather', None)
def ingrid(p, x, y, polys): # polygons in true x, y on a patch whose columns are bent
    S = 2600; im = np.zeros((int(.40 * S), int(.26 * S)), np.uint8); [cv2.fillPoly(im, [np.round(np.array([[(a + .13) * S * 8, (.2 - b) * S * 8] for a, b in q])).astype(np.int32)], 255, cv2.LINE_AA, 3) for q in polys]; return cv2.remap(im, ((x + .13) * S).astype(np.float32), ((.2 - y) * S).astype(np.float32), cv2.INTER_LINEAR).astype(np.float32) / 255

def mace(M, B_, I_): # along the thumb of the right fist
    g, t = GRIP['at'], GRIP['t']; e1 = GRIP['h']; e2 = np.cross(t, e1); ring = lambda l, r: (lambda u: g + t * np.asarray(l)[..., None] + (e1 * np.cos(2 * np.pi * u)[..., None] + e2 * np.sin(2 * np.pi * u)[..., None]) * np.asarray(r)[..., None])
    rod = lambda rows: (lambda u, v: ring(rows[0][0] + (rows[-1][0] - rows[0][0]) * v, curve(rows, rows[0][0] + (rows[-1][0] - rows[0][0]) * v)[0])(u))
    M.sheet_of(rod([(-.055, .0125), (.05, .0135), (.19, .0125)]), 12, 6, lambda p: wood(p), 'weapon', closed=True, name='haft')
    def wrap(p): leather(p, stitch=False); s = np.abs((p.v * p.lv / .011 + p.u) % 1 - .5); p.put(ss(.40, .49, s), HIDE * .35, .8, None, -1.5); p.high += np.cos((s) * np.pi) * .8
    M.sheet_of(rod([(-.052, .0170), (.052, .0175)]), 12, 3, wrap, 'weapon', closed=True, name='wrap')
    for rows in ([(-.086, .001), (-.082, .012), (-.070, .0185), (-.060, .015), (-.055, .0175), (-.047, .0175)], [(.046, .0165), (.05, .019), (.058, .019), (.062, .015)], [(.172, .0150), (.177, .0205), (.186, .0205), (.191, .0165), (.200, .0165), (.204, .0215), (.214, .0225), (.222, .018)]): M.sheet_of(rod(rows), 14, 10, lambda p: brass(p), 'weapon', closed=True, dense=.6, name='collar')
    c, r = .258, .0465; M.sheet_of(lambda u, v: ring(c - np.cos(np.pi * v) * r, np.sin(np.pi * v) * r + 1e-5)(u), 24, 14, lambda p: (steel(p, .84, '', 2.2)), 'weapon', closed=True, name='ball')
    pts = [(0, 0, 1.0)] + [(math.cos(k * math.pi / 3 + o) * math.cos(e), math.sin(k * math.pi / 3 + o) * math.cos(e), math.sin(e)) for e, o in ((.72, 0), (0, math.pi / 6), (-.72, 0)) for k in range(6)]
    for x, y, z in pts:
        d = e1 * x + e2 * y + t * z; m = g + t * c + d * r; a = unit(np.cross(d, [.3, .5, .81])); b = np.cross(d, a); fn = lambda u, v: m + d * curve([(0, -.003), (.15, .004), (.25, .005), (1, .034)], v)[0][..., None] + (a * np.cos(2 * np.pi * u)[..., None] + b * np.sin(2 * np.pi * u)[..., None]) * curve([(0, .0125), (.15, .0125), (.25, .0095), (1, .0004)], v)[0][..., None]
        P = fn(*np.meshgrid(np.linspace(0, 1, 9), [0, .15, .25, .62, 1])); T = [(j * 9 + i, j * 9 + i + 1, j * 9 + i + 10, j * 9 + i + 9) for j in range(4) for i in range(8)]; M.add(P.reshape(-1, 3), np.stack([np.tile(np.linspace(.2, .5, 9), 5), np.repeat(np.linspace(.1, .9, 5), 9)], 1), T, B_[0], 'weapon', False, None, [], 'spike')
