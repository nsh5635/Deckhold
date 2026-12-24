"""Models for the table, built and baked in Blender: three castles on decks of cards, and the things that lie on the table.  python castle.py OUT stone|crag|spell|props|bridge|path|lane|gangway [jade|rust] [--size 2048]
Writes OUT/<name>.glb and <name>.jpg, <name>.png (a close look). 1 unit = 100 points of the table."""
import math, random, sys, os
import bpy, numpy as np
from mathutils import Vector
OUT, KIND = os.path.abspath(sys.argv[1]), sys.argv[2]; TEAM = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3][0] != '-' else 'jade'
SIZE = int(sys.argv[sys.argv.index('--size') + 1]) if '--size' in sys.argv else 2048
os.makedirs(OUT, exist_ok=True); rnd = random.Random(11); pi = math.pi
def rgb(h, k=1.0): return tuple(min(1, ((v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4)) * k) for v in (int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)))
mix = lambda a, b, t: tuple(u + (v - u) * t for u, v in zip(a, b))
PLAIN, STONE, ROOF, WOOD, ROCK, GLOW = range(6)
J = TEAM == 'jade'
STONES = {'stone': rgb('#cbbfa6') if J else rgb('#8d7468'), 'crag': rgb('#d8cdb6') if J else rgb('#94796a'), 'spell': rgb('#8f9aa8') if J else rgb('#6d5a62')}.get(KIND, rgb('#b9a88c'))
TILE = {'stone': rgb('#2f7f74') if J else rgb('#8a3324'), 'crag': rgb('#2c7a86') if J else rgb('#9a3a22'), 'spell': rgb('#24596a') if J else rgb('#5e2230')}.get(KIND, rgb('#b9a88c'))
CLOTH = rgb('#1f8a72') if J else rgb('#b03a22'); GOLD = rgb('#d6a847'); DARK = rgb('#2a2228'); OAK = rgb('#7a5434'); LIT = rgb('#ffd27a'); MAGIC = rgb('#59f0d8') if J else rgb('#ff6a3c')
V, F, C, K, U = [], [], [], [], []
def face(p, c, kind=PLAIN, uv=None):
    n = len(V); V.extend(p); F.append(tuple(range(n, n + len(p)))); C.append(c); K.append(kind); U.append(uv or [(0, 0)] * len(p))
def lathe(x, y, rings, c, kind=STONE, n=20, turn=0, cap=True, wob=None):
    """rings: (radius, height) from the foot up"""
    big = max(r for r, _ in rings); pts = []; v = 0; vs = []
    for i, (r, z) in enumerate(rings):
        if i: v += math.dist(rings[i - 1], (r, z))
        vs.append(v); pts.append([(x + (r + (wob(i, k) if wob else 0)) * math.cos(turn + k * 2 * pi / n), y + (r + (wob(i, k) if wob else 0)) * math.sin(turn + k * 2 * pi / n), z) for k in range(n)])
    s = 2 * pi * big / n
    for i in range(len(rings) - 1):
        for k in range(n):
            j = (k + 1) % n; q = [pts[i][k], pts[i][j], pts[i + 1][j], pts[i + 1][k]]; uv = [(k * s, vs[i]), ((k + 1) * s, vs[i]), ((k + 1) * s, vs[i + 1]), (k * s, vs[i + 1])]
            if rings[i + 1][0] < 1e-3: q, uv = q[:3], uv[:3]
            face(q, c, kind, uv)
    if cap and rings[-1][0] > 1e-3: face(pts[-1], mix(c, (1, 1, 1), .06), PLAIN)
def block(x, y, z, w, d, h, c, kind=STONE, turn=0, taper=1, top=None):
    a, b = math.cos(turn), math.sin(turn); P = lambda u, v, e, k=1: (x + (u * a - v * b) * k, y + (u * b + v * a) * k, z + e); w, d = w / 2, d / 2
    q = [(-w, -d), (w, -d), (w, d), (-w, d)]; face([P(*o, h, taper) for o in q], top or mix(c, (1, 1, 1), .06), PLAIN); s = 0
    for i in range(4):
        o, r = q[i], q[(i + 1) % 4]; L = math.dist(o, r); face([P(*o, 0), P(*r, 0), P(*r, h, taper), P(*o, h, taper)], c, kind, [(s, z), (s + L, z), (s + L, z + h), (s, z + h)]); s += L
def plate(pts, x, y, z, turn, c, th=.008, kind=PLAIN, edge=None):
    """a flat shape standing upright, looking toward `turn` (0 = the player)"""
    a, b = math.cos(turn), math.sin(turn); P = lambda u, v, w: (x + u * a + w * b, y + u * b - w * a, z + v)
    face([P(u, v, th) for u, v in pts], c, kind, pts)
    for i in range(len(pts)):
        o, r = pts[i], pts[(i + 1) % len(pts)]; face([P(*o, 0), P(*r, 0), P(*r, th), P(*o, th)], edge or c)
def arch(w, h, n=8, sharp=0): # half width, height of the straight part
    top = [(w * math.cos(a), h + w * (1 + sharp) * math.sin(a)) for a in (i * pi / n for i in range(n + 1))]
    return [(-w, 0), (w, 0)] + top
def window(x, y, z, turn, w=.018, h=.045, lit=True, sharp=0):
    plate(arch(w * 1.55, h, sharp=sharp), x, y, z - .008, turn, mix(STONES, (1, 1, 1), .28), .008); plate(arch(w, h, sharp=sharp), x, y, z, turn, LIT if lit else DARK, .0125, GLOW if lit else PLAIN)
    if lit: plate([(-.0018, 0), (.0018, 0), (.0018, h + w * .9), (-.0018, h + w * .9)], x, y, z, turn, DARK, .0145)
def slit(x, y, z, turn): plate([(-.006, 0), (.006, 0), (.006, .05), (-.006, .05)], x, y, z, turn, DARK, .004)
def roundroof(x, y, z, r, h, n=20, flare=1.22, c=None):
    c = c or TILE; lathe(x, y, [(r * .9, z - .004), (r * flare, z), (r * flare, z + .008), (r * .86, z + h * .22), (r * .5, z + h * .54), (r * .2, z + h * .84), (0, z + h)], c, ROOF, n)
    lathe(x, y, [(.011, z + h * .95), (.013, z + h + .005), (.004, z + h + .02), (.004, z + h + .05), (0, z + h + .06)], GOLD, PLAIN, 8)
def flag(x, y, z, h=.16, turn=0, s=1):
    lathe(x, y, [(.005, z), (.004, z + h), (0, z + h + .012)], GOLD, PLAIN, 6)
    a, b = math.cos(turn), math.sin(turn); q = [(0, h), (.045 * s, h - .008), (.09 * s, h + .004), (.13 * s, h - .008), (.10 * s, h - .034 * s), (.13 * s, h - .062 * s), (.09 * s, h - .056 * s), (.045 * s, h - .07 * s), (0, h - .062 * s)]
    for side in (1, -1): p = [(x + u * a + .001 * side * b, y + u * b - .001 * side * a, z + v) for u, v in q]; face(p if side > 0 else p[::-1], CLOTH)
def banner(x, y, z, turn, w=.036, h=.17):
    plate([(-w, 0), (0, -.03), (w, 0), (w, h), (-w, h)], x, y, z, turn, CLOTH, .010, edge=mix(CLOTH, (0, 0, 0), .4)); plate([(-w * 1.2, h), (w * 1.2, h), (w * 1.2, h + .01), (-w * 1.2, h + .01)], x, y, z, turn, GOLD, .014)
    plate([(-w * .45, h * .52), (0, h * .36), (w * .45, h * .52), (0, h * .68)], x, y, z, turn, GOLD, .013)
def crown(x, y, z, r, n=10, c=None, high=.036): # battlements of a round tower
    for i in range(n):
        a = (i + .5) * 2 * pi / n; block(x + r * math.cos(a), y + r * math.sin(a), z, 2 * pi * r / n * .56, .026, high, c or STONES, STONE, a + pi / 2)
def tower(x, y, z, r, h, roof=0, n=20, slits=True, flare=.018, look=None):
    """a round tower on corbels; roof = height of its cone, 0 = open, with battlements"""
    e = z + h; lathe(x, y, [(r * 1.22, z), (r * 1.16, z + .03), (r, z + h * .16), (r * .96, e - .06)], STONES, STONE, n, cap=False)
    lathe(x, y, [(r * .97, z + h * .5), (r * 1.05, z + h * .5 + .004), (r * 1.05, z + h * .5 + .014), (r * .97, z + h * .5 + .018)], mix(STONES, (1, 1, 1), .2), PLAIN, n, cap=False)
    m = max(8, round(2 * pi * r / .034))
    for i in range(m): a = i * 2 * pi / m; block(x + (r + .003) * math.cos(a), y + (r + .003) * math.sin(a), e - .064, .013, .03, .03, mix(STONES, (0, 0, 0), .12), PLAIN, a + pi / 2)
    lathe(x, y, [(r + flare, e - .035), (r + flare, e)], STONES, STONE, n)
    if roof: roundroof(x, y, e + .001, r + flare, roof, n)
    else: crown(x, y, e, r + flare - .013, max(7, round(2 * pi * r / .058)))
    if slits:
        t = look if look is not None else 0
        for a, q in ((t - .5, .3), (t + .5, .62), (t + 2, .4), (t - 2, .6)): slit(x + r * .985 * math.sin(a), y - r * .985 * math.cos(a), z + h * q, a)
def wall(x0, y0, x1, y1, z, h, t=.05):
    L, a, mx, my = math.hypot(x1 - x0, y1 - y0), math.atan2(y1 - y0, x1 - x0), (x0 + x1) / 2, (y0 + y1) / 2
    block(mx, my, z, L, t, h, STONES, STONE, a); block(mx, my, z, L, t + .022, .035, mix(STONES, (0, 0, 0), .1), STONE, a); m = max(2, round(L / .056))
    for j in range(m):
        u = ((j + .5) / m - .5) * L
        for s in (1, -1): block(mx + u * math.cos(a) + s * (t / 2 - .008) * math.sin(a), my + u * math.sin(a) - s * (t / 2 - .008) * math.cos(a), z + h, L / m * .56, .018, .034, STONES, STONE, a)
def hall(x, y, z, w, d, h, roof, turn=0, lit=True):
    block(x, y, z, w, d, h, STONES, STONE, turn); a, b = math.cos(turn), math.sin(turn); P = lambda u, v, e: (x + u * a - v * b, y + u * b + v * a, z + h + e); o = .02; w2, d2 = w / 2 + o, d / 2 + o; s = math.hypot(d2, roof)
    for q in (1, -1):
        p = [P(-w2 * q, -d2 * q, -.012), P(w2 * q, -d2 * q, -.012), P(w2 * q, 0, roof), P(-w2 * q, 0, roof)]; face(p, TILE, ROOF, [(0, 0), (2 * w2, 0), (2 * w2, s), (0, s)])
        face([P(q * w / 2, -d / 2 * q, 0), P(q * w / 2, d / 2 * q, 0), P(q * w / 2, 0, roof - .02)], STONES, STONE, [(0, 0), (d, 0), (d / 2, roof)])
    face([P(-w2, d2, -.02), P(w2, d2, -.02), P(w2, -d2, -.02), P(-w2, -d2, -.02)], DARK); block(x, y, z + h + roof - .012, 2 * w2, .02, .02, mix(TILE, (0, 0, 0), .3), PLAIN, turn)
    if lit:
        m = max(1, int(w / .1))
        for j in range(m):
            u = ((j + .5) / m - .5) * w
            for q in (0, pi): k = 1 if q == 0 else -1; window(x + u * a + k * d / 2 * b, y + u * b - k * d / 2 * a, z + h * .35, turn + q)
def gate(x, y, z, w, h, r):
    for s in (1, -1): tower(x + s * (w / 2 + r * .7), y, z, r, h + .06, 0, 16)
    block(x, y + .02, z, w, r * 1.7, h, STONES); block(x, y + .02 - r * .85, z + h - .03, w, .03, .03, mix(STONES, (0, 0, 0), .15), PLAIN)
    for j in range(3): block(x + (j - 1) * w * .33, y + .02 - r * .85, z + h, w * .19, .026, .036, STONES)
    f = y + .02 - r * .85; g = w * .33; plate(arch(g * 1.3, h * .34), x, f, z, 0, mix(STONES, (1, 1, 1), .28), .010); plate(arch(g, h * .34), x, f, z, 0, OAK, .013, WOOD)
    for j in range(5): u = (j - 2) * g * .38; plate([(u - .0022, 0), (u + .0022, 0), (u + .0022, h * .34 + math.sqrt(max(0, g * g - u * u))), (u - .0022, h * .34 + math.sqrt(max(0, g * g - u * u)))], x, f, z, 0, DARK, .017)
    for e in (.3, .62, .95): plate([(-g, h * .34 * e), (g, h * .34 * e), (g, h * .34 * e + .005), (-g, h * .34 * e + .005)], x, f, z, 0, DARK, .016)
def pine(x, y, z, h, i=0):
    lathe(x, y, [(.03 * h, z), (.02 * h, z + .3 * h)], OAK, PLAIN, 6)
    for k in range(4): s = 1 - k * .22; b = z + h * (.14 + k * .2); lathe(x, y, [(.1 * h * s, b + .03 * h), (.27 * h * s, b), (.2 * h * s, b + .08 * h), (0, b + .28 * h)], mix(rgb('#3f8058'), rgb('#9cc77c'), k * .14 + i % 2 * .08), PLAIN, 11, k * .4)
def crystal(x, y, z, r, h, c=None):
    lathe(x, y, [(0.0008, z), (r, z + h * .38), (r * .86, z + h * .55), (0, z + h)], c or MAGIC, GLOW, 6, .3)
def rrect(w, d, r, turn=0, n=6):
    q = [];
    for cx, cy, s in ((w / 2 - r, d / 2 - r, 0), (-w / 2 + r, d / 2 - r, 1), (-w / 2 + r, -d / 2 + r, 2), (w / 2 - r, -d / 2 + r, 3)):
        for i in range(n + 1): a = (s + i / n) * pi / 2; q.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return [(u * math.cos(turn) - v * math.sin(turn), u * math.sin(turn) + v * math.cos(turn)) for u, v in q]
N, T = 13, .024; Z = N * T
def deck():
    sheet, edge = (rgb('#256b59'), rgb('#dccfa8')) if J else (rgb('#a3482a'), rgb('#e3b98c'))
    for i in range(N):
        q = rrect(1.2, 1.06, .09, math.radians(rnd.uniform(-1.4, 1.4))); dx, dy = rnd.uniform(-.011, .011), rnd.uniform(-.011, .011); z0, z1 = i * T, i * T + T * .84; c = edge if i % 2 else sheet
        for a, b in zip(q, q[1:] + q[:1]): face([(a[0] + dx, a[1] + dy, z0), (b[0] + dx, b[1] + dy, z0), (b[0] + dx, b[1] + dy, z1), (a[0] + dx, a[1] + dy, z1)], c)
        face([(a[0] + dx, a[1] + dy, z1) for a in q], sheet)
    for s, t, w in ((1.1, .96, .008), (1.07, .93, .003)):
        o, i = rrect(s, t, .07), rrect(s - 2 * w, t - 2 * w, .07 - w)
        for k in range(len(o)): j = (k + 1) % len(o); face([(*o[k], Z + .001), (*o[j], Z + .001), (*i[j], Z + .001), (*i[k], Z + .001)], GOLD)
def hillside(R, zf, n=44, rings=14, c=None, kind=ROCK, seed=3):
    """a crag: zf(t) = height of ring t (1 = foot, 0 = middle)"""
    r = random.Random(seed); ph = [(k, r.uniform(0, 6), r.uniform(.4, 1)) for k in (3, 5, 8, 13)]
    P = []
    for i in range(rings + 1):
        t = 1 - i / rings; row = []
        for k in range(n):
            a = k * 2 * pi / n; w = sum(g * math.sin(q * a + p + t * 4) / q ** .6 for q, p, g in ph) * .09 * t; e = zf(t) + (r.uniform(-.018, .018) if 0 < i < rings - 3 else 0); row.append((R * 1.12 * (t + w * .8) * math.cos(a), R * (t + w * .8) * math.sin(a), e))
        P.append(row)
    for i in range(rings):
        for k in range(n):
            j = (k + 1) % n; q = [P[i][k], P[i][j], P[i + 1][j], P[i + 1][k]]; nz = (Vector(q[1]) - Vector(q[0])).cross(Vector(q[2]) - Vector(q[0])).normalized().z if i < rings - 1 else 1
            g = min(1, max(0, (nz - .62) * 5)); col = mix(rgb('#8f8478') if J else rgb('#6d5048'), rgb('#7fa65c') if J else rgb('#8a6a48'), g); face(q if i < rings - 1 else q[:3], col, ROCK, None)

def stone():
    a = .47; b = .40; h = .2; base = Z
    for x, y in ((-a, -b), (a, -b), (a, b), (-a, b)): tower(x, y, base, .088, .34, 0, look=0 if y < 0 else pi)
    wall(-a, -b, -.17, -b, base, h); wall(.17, -b, a, -b, base, h); wall(a, -b, a, b, base, h); wall(-a, -b, -a, b, base, h); wall(-a, b, a, b, base, h)
    gate(0, -b, base, .16, .29, .07)
    for s in (1, -1): banner(s * .30, -b - .027, base + .035, 0, .032, .13)
    # the keep: a square giant with four turrets
    kx, ky, w, H = 0, .10, .42, .56; block(kx, ky, base, w * 1.06, w * .96, .07, STONES); block(kx, ky, base, w, w * .9, H, STONES)
    for j in range(9):
        for s in (1, -1): u = ((j + .5) / 9 - .5) * w; block(kx + u, ky + s * w * .45, base + H - .035, .014, .03, .032, mix(STONES, (0, 0, 0), .12), PLAIN); block(kx + s * w / 2, ky + u * .9, base + H - .035, .03, .014, .032, mix(STONES, (0, 0, 0), .12), PLAIN)
    block(kx, ky, base + H, w + .05, w * .9 + .05, .035, STONES)
    for j in range(6):
        for s in (1, -1): u = ((j + .5) / 6 - .5) * w; block(kx + u, ky + s * (w * .45 + .012), base + H + .035, .036, .024, .036, STONES); block(kx + s * (w / 2 + .012), ky + u * .9, base + H + .035, .024, .036, .036, STONES)
    for sx in (1, -1):
        for sy in (1, -1): tower(kx + sx * w / 2, ky + sy * w * .45, base, .062, H + .13, .17, 16, look=0 if sy < 0 else pi)
    q = base + H + .035; block(kx, ky, q, .27, .24, .10, STONES)
    for s in (1, -1): window(kx + s * .06, ky - .12, q + .03, 0, .014, .03)
    r = .025; P = [(kx - .155, ky - .14, q + .1), (kx + .155, ky - .14, q + .1), (kx + .155, ky + .14, q + .1), (kx - .155, ky + .14, q + .1)]; t0, t1 = (kx - .05, ky, q + .30), (kx + .05, ky, q + .30)
    face([P[0], P[1], t1, t0], TILE, ROOF, [(0, 0), (.31, 0), (.2, .25), (.1, .25)]); face([P[2], P[3], t0, t1], TILE, ROOF, [(0, 0), (.31, 0), (.2, .25), (.1, .25)]); face([P[1], P[2], t1], TILE, ROOF, [(0, 0), (.28, 0), (.14, .25)]); face([P[3], P[0], t0], TILE, ROOF, [(0, 0), (.28, 0), (.14, .25)])
    flag(kx, ky, q + .29, .17, .2, 1.25)
    f = ky - w * .45; plate(arch(.05, .1, sharp=.4), kx, f, base + .07, 0, mix(STONES, (1, 1, 1), .28), .01); plate(arch(.037, .1, sharp=.4), kx, f, base + .07, 0, OAK, .013, WOOD)
    for x in (-.12, .12): window(kx + x, f, base + .2, 0); window(kx + x * .5, f, base + .37, 0)
    banner(kx - .125, f, base + .31, 0, .03, .15); banner(kx + .125, f, base + .31, 0, .03, .15); plate([(0, -.035), (.035, 0), (0, .035), (-.035, 0)], kx, f, base + .47, 0, GOLD, .012)
    for s in (1, -1):
        for u in (-.1, .1): window(kx + s * w / 2, ky + u, base + .32, s * pi / 2)
    hall(-.33, -.02, base, .26, .15, .13, .11, pi / 2 - .05); hall(.33, .02, base, .28, .15, .13, .11, pi / 2 + .05)

def crag():
    H = .34
    hillside(.52, lambda t: Z - .012 + H * (1 - max(0, min(1, (t - .55) / .45))) ** .62 if t > .55 else Z - .012 + H + .02 * (1 - t))
    top = Z + H - .01
    tower(0, .1, top, .115, .50, .36, 22); tower(-.17, .06, top - .03, .066, .36, .24); tower(.17, .12, top - .03, .07, .28, .22); tower(.075, -.055, top - .02, .046, .50, .20, 14); tower(-.09, .24, top - .04, .05, .52, .22, 14)
    hall(-.07, -.075, top - .03, .2, .13, .15, .13, .12)
    for x, y, a in ((0, .1, 0),):
        for q in (-.55, 0, .55): window(x + .113 * math.sin(q), y - .113 * math.cos(q), top + .33, q, .017, .045)
    pts = [(-.29, -.13), (-.10, -.235), (.12, -.235), (.29, -.10), (.29, .16), (.1, .3), (-.16, .3), (-.3, .14)]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        if (x0, y0) != (-.10, -.235): wall(x0, y0, x1, y1, top - .05, .14, .034)
    for i, (x, y) in enumerate(pts):
        if i not in (1, 2): tower(x, y, top - .10, .043, .27, .12 if i % 2 else 0, 14)
    gate(.01, -.235, top - .05, .11, .19, .046)
    # the road, hewn into the rock, from the gate down to the cards
    def road(t): a = -pi / 2 + .02 - 1.35 * t; r = .30 + .27 * t ** .8; return (1.12 * r * math.cos(a), r * math.sin(a), top - .045 - (H - .045) * smooth(t))
    n = 22; smooth = lambda t: t * t * (3 - 2 * t)
    for i in range(n):
        p, q = road(i / n), road((i + 1) / n); a = math.atan2(q[1] - p[1], q[0] - p[0]); block((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, p[2] - .10, math.dist(p, q) * 1.5, .085, .11, rgb('#a89478') if J else rgb('#8a6a58'), ROCK, a, top=rgb('#cdb48a') if J else rgb('#a98468'))
        if i % 3 == 1: o = a - pi / 2; block(p[0] - .037 * math.cos(o), p[1] - .037 * math.sin(o), p[2] + .008, .008, .008, .035, OAK, PLAIN, a)
    # a brook falls beside it
    w = rgb('#9fdcea') if J else rgb('#ff8a3c'); q = [(.30 + .0 * k, 0, 0) for k in range(1)]; fall = [(.255, -.27, top - .06), (.285, -.325, top - .075), (.315, -.375, top - .16), (.33, -.41, Z + .13), (.345, -.45, Z + .03), (.36, -.485, Z + .012)]
    for p, r in zip(fall, fall[1:]):
        for s in (.032,): face([(p[0] - s, p[1] - .014, p[2] + .012), (r[0] - s, r[1] - .014, r[2] + .012), (r[0] + s, r[1] + .008, r[2] + .012), (p[0] + s, p[1] + .008, p[2] + .012)], w if fall.index(p) % 2 else mix(w, (1, 1, 1), .4), PLAIN)
    face([(.36 + .085 * math.cos(a), -.475 + .04 * math.sin(a), Z + .008) for a in (i * pi / 8 for i in range(16))], w)
    for i, (x, y, h) in enumerate(((-.50, -.30, .20), (-.43, -.41, .15), (.50, -.34, .17), (.53, .05, .2), (.47, .27, .24), (-.52, .1, .22), (-.42, .35, .25), (.2, .44, .22), (-.15, .45, .2), (-.55, -.12, .15))): pine(x, y, Z - .005, h, i)
    flag(0, .1, top + .87, .13, .2, 1.2); flag(-.29, -.13, top + .17, .11, .3, .8)

def spell():
    R = .46; n = 6; ring = [(R * 1.05 * math.cos(pi / 6 + i * pi / 3 + pi / 6 * 0), R * .95 * math.sin(pi / 6 + i * pi / 3)) for i in range(n)]
    lathe(0, 0, [(.52, Z), (.515, Z + .03), (.49, Z + .035)], STONES, STONE, 6, pi / 6); base = Z + .035; global MAGIC
    # signs of light in the floor
    for r in (.44, .33): 
        for i in range(48): a, b = i * 2 * pi / 48, (i + .8) * 2 * pi / 48; face([(r * math.cos(a), r * math.sin(a), base + .002), (r * math.cos(b), r * math.sin(b), base + .002), ((r - .007) * math.cos(b), (r - .007) * math.sin(b), base + .002), ((r - .007) * math.cos(a), (r - .007) * math.sin(a), base + .002)][::-1][::-1], MAGIC, GLOW)
    # spires round the heart, joined by flying arches
    for i, (x, y) in enumerate(ring):
        back = y > .1; h = .42 if back else .26; r = .058
        lathe(x, y, [(r * 1.5, base), (r * 1.35, base + .05), (r, base + .08), (r * .92, base + h), (r * 1.25, base + h + .02), (r * 1.25, base + h + .045)], STONES, STONE, 8, pi / 8)
        lathe(x, y, [(r * 1.4, base + h + .045), (r * .8, base + h + .11), (r * .28, base + h + .22), (0, base + h + .33)], TILE, ROOF, 8, pi / 8); lathe(x, y, [(.009, base + h + .30), (.012, base + h + .33), (0, base + h + .37)], GOLD, PLAIN, 6)
        o = math.atan2(y, x) + pi / 2
        for q in (o, o + pi): window(x + r * .93 * math.sin(q), y - r * .93 * math.cos(q), base + h * .58, q, .011, .05, True, .8)
        L = math.hypot(x, y); m = 9
        for j in range(m): # the flying arch
            t0, t1 = j / m, (j + 1) / m; f = lambda t: (x * (1 - t * .62), y * (1 - t * .62), base + h * .72 + .16 * math.sin(t * pi * .62)); p, q = f(t0), f(t1); block((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, min(p[2], q[2]) - .012, math.dist(p, q) * 1.06, .024, .036, STONES, STONE, math.atan2(y, x))
    for i in range(n):
        if i == 4: continue
        (x0, y0), (x1, y1) = ring[i], ring[(i + 1) % n]; wall(x0, y0, x1, y1, base, .13, .036)
    gate(ring[4][0] * 0 + 0, -R * .84, base, .15, .2, .05)
    # the heart: a slender tower that opens into a crown of stone round a floating crystal
    lathe(0, .05, [(.215, base), (.20, base + .05), (.16, base + .09), (.135, base + .34), (.125, base + .46), (.18, base + .53), (.18, base + .56)], STONES, STONE, 8, pi / 8)
    for i in range(8):
        a = i * pi / 4; q = a + pi / 2
        if i % 2 == 0: window(.142 * math.sin(a), .05 - .142 * math.cos(a), base + .2, a, .022, .11, True, .8)
        else: block(.17 * math.sin(a), .05 - .17 * math.cos(a), base, .028, .07, .36, STONES, STONE, a, .8)
        for j in range(5): # claws
            t0, t1 = j / 5, (j + 1) / 5; f = lambda t: (.165 + .05 * math.sin(t * pi * .8) - .045 * t, base + .55 + .26 * t); (r0, z0), (r1, z1) = f(t0), f(t1); w0, w1 = .021 * (1 - t0 * .8), .021 * (1 - t1 * .8); X = lambda r, s, d: ((r + d) * math.sin(a) + s * math.cos(a), .05 - (r + d) * math.cos(a) + s * math.sin(a))
            A = [(*X(r0, -w0, -w0), z0), (*X(r0, w0, -w0), z0), (*X(r0, w0, w0), z0), (*X(r0, -w0, w0), z0)]; B = [(*X(r1, -w1, -w1), z1), (*X(r1, w1, -w1), z1), (*X(r1, w1, w1), z1), (*X(r1, -w1, w1), z1)]
            for k in range(4): o = (k + 1) % 4; face([A[o], A[k], B[k], B[o]], mix(STONES, GOLD, .15 * j), PLAIN)
    crystal(0, .05, base + .60, .075, .36)
    for i in range(5): a = i * 2 * pi / 5 + .5; crystal(.135 * math.cos(a), .05 + .135 * math.sin(a), base + .92 + .03 * (i % 2), .014, .06)
    f = .05 - .19; plate(arch(.05, .08, sharp=.8), 0, f, base, 0, mix(STONES, (1, 1, 1), .28), .012); plate(arch(.036, .08, sharp=.8), 0, f, base, 0, MAGIC, .016, GLOW)
    for s in (1, -1): banner(s * .235, -.363, base + .0, s * .0, .0001, .0001) if False else None

def cup(x, y, h, c, n=22): lathe(x, y, [(0, .001), (.15 * h, .001), (.17 * h, .03 * h), (.05 * h, .12 * h), (.035 * h, .3 * h), (.07 * h, .36 * h), (.035 * h, .42 * h), (.12 * h, .5 * h), (.24 * h, .66 * h), (.27 * h, .85 * h), (.29 * h, h), (.26 * h, h), (.24 * h, .84 * h), (0, .8 * h)], c, PLAIN, n)
def coin(x, y, z=0, r=.085, c=None): lathe(x, y, [(r, z), (r * 1.04, z + .006), (r * 1.04, z + .018), (r * .94, z + .024), (r * .8, z + .024), (r * .76, z + .018), (0, z + .018)], c or GOLD, PLAIN, 18)
def bottle(x, y, s, liquid, round_=True):
    cork, glass = rgb('#a97c4c'), mix(liquid, (1, 1, 1), .28)
    low = [(0, .002), (.10, .002), (.19, .06), (.22, .15), (.19, .25), (.10, .32)] if round_ else [(0, .002), (.13, .002), (.14, .02), (.14, .27), (.10, .33)]
    lathe(x, y, [(u * s, v * s) for u, v in low + [(.055, .36), (.05, .45)]], liquid, GLOW, 20); lathe(x, y, [(u * s, v * s) for u, v in [(.05, .45), (.075, .455), (.075, .485), (.05, .49)]], glass, PLAIN, 16)
    lathe(x, y, [(u * s, v * s) for u, v in [(.045, .48), (.05, .55), (0, .555)]], cork, WOOD, 12); lathe(x, y, [(u * s, v * s) for u, v in [(.058, .345), (.066, .355), (.066, .372), (.058, .38)]], GOLD, PLAIN, 16)
def candle(x, y, z, h, r=.075):
    wax = rgb('#f1e2c0'); lathe(x, y, [(r, z), (r * 1.02, z + h * .8), (r * 1.08, z + h), (r * .8, z + h - .01), (0, z + h - .02)], wax, PLAIN, 16)
    for a, l in ((.4, .5), (2.3, .7), (4.2, .35)): lathe(x + r * math.cos(a), y + r * math.sin(a), [(.004, z + h * (1 - l)), (.017, z + h * (1 - l) + .02), (.012, z + h * .97), (0, z + h)], wax, PLAIN, 7)
    lathe(x, y, [(.006, z + h - .02), (.004, z + h + .035)], DARK, PLAIN, 6)
def skull(x, y, z, r, turn=0):
    bone = rgb('#e6d9bb'); n = 18; a, b = math.cos(turn), math.sin(turn); W = lambda p: (x + p[0] * a - p[1] * b, y + p[0] * b + p[1] * a, z + p[2])
    rows = [[(r * .92 * math.sin(t) * math.cos(u), r * 1.12 * math.sin(t) * math.sin(u), r * (1.05 + .92 * math.cos(t))) for u in (k * 2 * pi / n for k in range(n))] for t in (i * pi / 10 for i in range(1, 10))]
    for i in range(8):
        for k in range(n): j = (k + 1) % n; face([W(rows[i + 1][k]), W(rows[i + 1][j]), W(rows[i][j]), W(rows[i][k])], bone)
    face([W(p) for p in rows[0]], bone); face([W(p) for p in rows[-1][::-1]], bone)
    jaw = [(-.5, 0), (.5, 0), (.58, .55), (-.58, .55)]; F0 = lambda u, v, w: W((u * r, -(.86 + w) * r, v * r))
    face([F0(u, v, .12) for u, v in jaw], bone)
    for i in range(4): o, q = jaw[i], jaw[(i + 1) % 4]; face([F0(*o, -.7), F0(*q, -.7), F0(*q, .12), F0(*o, .12)], bone)
    for s in (1, -1): face([F0(s * .4 + .25 * math.cos(t), .98 + .24 * math.sin(t), .27 - .1 * abs(s * .4 + .25 * math.cos(t))) for t in (k * pi / 6 for k in range(12))], DARK)
    face([F0(u, v, .3) for u, v in ((-.1, .58), (.1, .58), (0, .8))], DARK)
    for k in range(-3, 4): face([F0(k * .13 + u, v, .135) for u, v in ((-.012, .04), (.012, .04), (.012, .38), (-.012, .38))], DARK)
def book(x, y, z, w, d, h, c, turn=0): # closed, lying
    page = rgb('#e8dab4'); block(x, y, z, w, d, h * .14, c, PLAIN, turn); block(x, y, z + h * .14, w * .94, d * .94, h * .72, page, PLAIN, turn, 1, page); block(x, y, z + h * .86, w, d, h * .14, c, PLAIN, turn, 1, c)
    a, b = math.cos(turn), math.sin(turn); block(x - w / 2 * a, y - w / 2 * b, z, .02, d, h, mix(c, (0, 0, 0), .2), PLAIN, turn)
    for s in (1, -1): block(x - s * d * .3 * b, y + s * d * .3 * a, z + h, w * .92, .02, .003, GOLD, PLAIN, turn)
def open_book(x, y, w, d, turn):
    a, b = math.cos(turn), math.sin(turn); W = lambda u, v, e: (x + u * a - v * b, y + u * b + v * a, e); page = rgb('#efe0b8'); ink = rgb('#6a4a3a')
    block(x, y, 0, w * 2.06, d * 1.06, .03, rgb('#5a2a3a'), PLAIN, turn)
    up = lambda t: .03 + .11 * math.sin(min(1, t * 1.25) * pi * .62 + .25) * (1 - t * .55) # height of a page, t = from the fold
    n = 10
    for s in (1, -1):
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n; q = [W(s * w * t0, -d / 2, up(t0)), W(s * w * t1, -d / 2, up(t1)), W(s * w * t1, d / 2, up(t1)), W(s * w * t0, d / 2, up(t0))]; face(q if s > 0 else q[::-1], page)
            for v in (-d / 2, d / 2):
                q = [W(s * w * t0, v, .03), W(s * w * t1, v, .03), W(s * w * t1, v, up(t1)), W(s * w * t0, v, up(t0))]; face(q if (v < 0) == (s > 0) else q[::-1], mix(page, ink, .22))
        q = [W(s * w, -d / 2, .03), W(s * w, d / 2, .03), W(s * w, d / 2, up(1)), W(s * w, -d / 2, up(1))]; face(q if s > 0 else q[::-1], mix(page, ink, .22))
    def mark(pts, c, k=PLAIN, side=1): face([W(side * w * u, d * v, up(u) + .004) for u, v in (pts if side > 0 else pts[::-1])], c, k)
    for j in range(9): # lines of writing
        v = .34 - j * .085
        for i in range(8 if j % 4 != 3 else 5): u = .12 + i * .095; mark([(u, v), (u + .08, v), (u + .08, v + .028), (u, v + .028)], ink)
    m = 24 # a circle of light on the other page
    for r0, r1 in ((.36, .385), (.27, .285)):
        for k in range(m): t0, t1 = k * 2 * pi / m, (k + 1) * 2 * pi / m; c = lambda r, t: (.54 - r * math.cos(t) * d / w * 1.0, r * math.sin(t)); mark([c(r0, t0), c(r1, t0), c(r1, t1), c(r0, t1)][::-1], MAGIC, GLOW, -1)
    for tri in (0, pi / 3):
        P = [(.27 * math.cos(tri + k * 2 * pi / 3 + pi / 2), .27 * math.sin(tri + k * 2 * pi / 3 + pi / 2)) for k in range(3)]
        for o, q in zip(P, P[1:] + P[:1]):
            L_ = math.dist(o, q); nx, ny = -(q[1] - o[1]) / L_ * .007, (q[0] - o[0]) / L_ * .007
            for e in range(6): f = lambda t, s: (.54 - (o[0] + (q[0] - o[0]) * t + s * nx) * d / w, o[1] + (q[1] - o[1]) * t + s * ny); g = [f(e / 6, -1), f((e + 1) / 6, -1), f((e + 1) / 6, 1), f(e / 6, 1)]; mark(g[::-1], MAGIC, GLOW, -1)
    face([W(.03, -d / 2 - .16, .012), W(.09, -d / 2 - .16, .012), W(.09, -d / 2 + .02, up(.1) + .004), W(.03, -d / 2 + .02, up(.03) + .004)], rgb('#b03a22')) # a ribbon
def chest(x, y, turn):
    a, b = math.cos(turn), math.sin(turn); W = lambda u, v: (x + u * a - v * b, y + u * b + v * a); iron = rgb('#c79a48')
    block(x, y, 0, .74, .46, .30, OAK, WOOD, turn, 1, GOLD)
    for u in (-.33, 0, .33): block(*W(u, 0), 0, .06, .485, .31, iron, PLAIN, turn, 1, GOLD)
    for v in (.22, -.22): block(*W(0, v), .27, .76, .04, .045, iron, PLAIN, turn)
    n = 8 # the lid stands open behind
    for i in range(n):
        t0, t1 = (i / n * pi, (i + 1) / n * pi); P = lambda t, k: (.26 + .17 * k * math.sin(t), .32 + .23 * (1 - math.cos(t)) * 1.0 - (1 - k) * .0)
        for k, o in ((1, 1), (.8, -1)):
            (v0, z0), (v1, z1) = P(t0, k), P(t1, k); q = [(*W(-.37, v0), z0), (*W(.37, v0), z0), (*W(.37, v1), z1), (*W(-.37, v1), z1)]; face(q[::-1] if o > 0 else q, OAK if o > 0 else mix(OAK, (0, 0, 0), .45), WOOD)
    for i in range(46):
        u, v = rnd.uniform(-.3, .3), rnd.uniform(-.17, .17); coin(*W(u, v), .28 + .15 * (1 - (u / .34) ** 2) * (1 - (v / .24) ** 2) * rnd.uniform(.7, 1), .06)
    for u, v, c in ((-.18, -.06, '#e0344a'), (.15, .02, '#37b6ff'), (.02, -.1, '#46d98a')): lathe(*W(u, v), [(0, .38), (.05, .42), (.035, .45), (0, .452)], rgb(c), GLOW, 7)
    for u, v in ((-.5, -.2), (-.42, -.34), (.5, -.3), (.1, -.42), (.22, -.36)): coin(*W(u, v))
def dagger(x, y, turn, s=1.0):
    a, b = math.cos(turn), math.sin(turn); W = lambda u, v, e: (x + (u * a - v * b) * s, y + (u * b + v * a) * s, e)
    steel = rgb('#c3ccd6')
    for k in (1, -1): q = [W(0, 0, .035), W(.62, 0, .018), W(.5, k * .05, .012), W(0, k * .055, .014)]; face(q if k < 0 else q[::-1], mix(steel, (1, 1, 1) if k > 0 else (0, 0, 0), .15))
    block(*W(-.02, 0, 0)[:2], 0, .05 * s, .26 * s, .05, GOLD, PLAIN, turn); block(*W(-.15, 0, 0)[:2], .004, .24 * s, .05 * s, .042, rgb('#6a2a34'), WOOD, turn); lathe(*W(-.29, 0, 0)[:2], [(0, 0), (.04 * s, .01), (.045 * s, .03), (.03 * s, .055), (0, .06)], rgb('#d8344a'), GLOW, 10)
def quill(x, y):
    lathe(x, y, [(0, .001), (.13, .001), (.14, .03), (.12, .12), (.06, .16), (.06, .20), (.08, .21), (.05, .21), (0, .18)], rgb('#33284a'), PLAIN, 18); white = rgb('#f3ecdc'); n = 9
    P = lambda t: (x - .02 - .26 * t, y + .03 + .12 * t, .16 + .62 * t - .12 * t * t)
    for i in range(n):
        t0, t1 = .12 + .88 * i / n, .12 + .88 * (i + 1) / n; w = lambda t: .075 * math.sin(min(1, (t - .1) / .9 * 1.05) * pi) ** .6 if t < .99 else .004; p, q = P(t0), P(t1)
        for s in (1, -1): g = [p, q, (q[0] + .3 * w(t1) * s, q[1] - w(t1) * s, q[2] - .03), (p[0] + .3 * w(t0) * s, p[1] - w(t0) * s, p[2] - .03)]; c = mix(white, rgb('#8fb8d8'), .5 * (i % 2)); face(g, c); face(g[::-1], c)
def orb(x, y):
    for k in range(3): a = k * 2 * pi / 3 + .5; block(x + .15 * math.cos(a), y + .15 * math.sin(a), 0, .09, .05, .1, GOLD, PLAIN, a, .7)
    lathe(x, y, [(.2, .08), (.22, .10), (.2, .13), (.15, .12)], GOLD, PLAIN, 22); n = 14
    lathe(x, y, [(.27 * math.sin(t) + (0 if 0 < i < n else 0), .36 - .27 * math.cos(t)) for i, t in enumerate(k * pi / n for k in range(n + 1))], mix(MAGIC, rgb('#3a49c8'), .45), GLOW, 24)
def scroll(x, y, turn, w=.62):
    a, b = math.cos(turn), math.sin(turn); W = lambda u, v, e: (x + u * a - v * b, y + u * b + v * a, e); page = rgb('#e2cf9e'); n = 12
    for r, v0 in ((.055, 0), (.045, -.34)):
        for k in range(n):
            t0, t1 = k * 2 * pi / n, (k + 1) * 2 * pi / n; f = lambda t, u: W(u, v0 + r * math.cos(t), r + r * math.sin(t)); face([f(t0, -w / 2), f(t0, w / 2), f(t1, w / 2), f(t1, -w / 2)][::-1], page)
        for s in (1, -1): q = [W(s * w / 2, v0 + r * math.cos(k * 2 * pi / n), r + r * math.sin(k * 2 * pi / n)) for k in range(n)]; face(q if s > 0 else q[::-1], mix(page, OAK, .4))
    face([W(-w / 2, -.34, .008), W(w / 2, -.34, .008), W(w / 2, 0, .008), W(-w / 2, 0, .008)], page); ink = rgb('#7a3a2a')
    for i in range(7): u = -.24 + i * .075; face([W(u, -.19 + .05 * math.sin(i * 1.3), .011), W(u + .045, -.19 + .05 * math.sin(i * 1.3 + .7), .011), W(u + .045, -.17 + .05 * math.sin(i * 1.3 + .7), .011), W(u, -.17 + .05 * math.sin(i * 1.3), .011)], ink)
    for s in (1, -1): p = [(.2 - s * .035, -.24), (.2 - s * .035 + .015, -.24), (.2 + s * .035 + .015, -.16), (.2 + s * .035, -.16)]; face([W(*o, .012) for o in p], rgb('#c0281e'))
def props(): # x to the right, y away from the player; the flames are view/table_props.gd's
    red, blue, green = rgb('#e0283c'), rgb('#2f8cff'), rgb('#3fd98a')
    open_book(.5, -4.35, .66, .92, -.16); quill(1.52, -4.12)
    bottle(-.62, -4.02, 1.05, red); bottle(-.34, -4.32, .8, blue, False); bottle(-.93, -4.36, .75, green, False)
    lathe(-1.62, -4.32, [(0, 0), (.40, 0), (.43, .03), (.40, .05), (.12, .05), (0, .05)], GOLD, PLAIN, 26); candle(-1.72, -4.3, .05, .52, .085); candle(-1.5, -4.22, .05, .34, .08); candle(-1.56, -4.5, .05, .22, .08)
    dagger(-.75, -4.9, .25, .9); scroll(1.35, -5.1, .3); cup(1.95, -3.72, .5, GOLD); coin(1.62, -3.75); coin(1.5, -3.86, .0); coin(1.56, -3.8, .024)
    chest(-2.15, 3.45, .35); orb(.05, 3.85); book(2.45, 3.6, 0, .8, .58, .15, rgb('#7a2a34'), .2); book(2.42, 3.62, .15, .7, .5, .12, rgb('#2a4a7a'), -.12); skull(2.42, 3.62, .27, .15, -.25)
    book(-1.1, 4.55, 0, .8, .56, .14, rgb('#3a5a3a'), -.3); candle(-1.1, 4.55, .14, .36, .08); candle(1.3, 4.6, 0, .6, .09)
    for x, y, c in ((-2.36, -.62, red), (2.4, .5, blue), (-2.42, 1.0, green), (2.36, -1.3, red), (.2, -3.62, green)): lathe(x, y, [(0, .001), (.05, .03), (.036, .06), (0, .062)], c, GLOW, 7)
    for x, y in ((-2.3, -.75), (2.32, .62), (2.4, .7), (-2.4, 1.14), (2.42, -1.42)): coin(x, y)

def lantern(x, y, z, h, arm=0): # a post with a lamp; arm = which way it reaches
    iron = rgb('#3a3440'); block(x, y, z, .034, .034, .02, rgb('#8c8478'), ROCK); lathe(x, y, [(.009, z), (.007, z + h)], iron, PLAIN, 7)
    if arm: block(x + arm * .025, y, z + h - .012, .055, .008, .008, iron, PLAIN); x += arm * .046; h -= .06
    else: h -= .002
    lathe(x, y, [(.012, z + h - .002), (.02, z + h + .004), (.022, z + h + .04)], rgb('#ffd98a'), GLOW, 6, cap=False); lathe(x, y, [(.030, z + h + .038), (.012, z + h + .058), (0, z + h + .072)], iron, PLAIN, 6)
    for k in range(6): a = k * pi / 3; block(x + .0215 * math.cos(a), y + .0215 * math.sin(a), z + h, .004, .004, .042, iron, PLAIN)
def cobble(x, y, z, r, h=.014, c=None):
    n = rnd.choice((5, 6, 7)); t = rnd.uniform(0, 6); q = [(r * rnd.uniform(.82, 1.1) * math.cos(t + k * 2 * pi / n), r * rnd.uniform(.82, 1.1) * math.sin(t + k * 2 * pi / n)) for k in range(n)]
    c = c or mix(rgb('#a69c8e'), rgb(rnd.choice(('#c4b59c', '#86808a', '#b08f78'))), rnd.uniform(.2, .8)); lo = [(x + u, y + v, z) for u, v in q]; up = [(x + u * .78, y + v * .78, z + h) for u, v in q]
    face(up, mix(c, (1, 1, 1), .1))
    for k in range(n): j = (k + 1) % n; face([lo[k], lo[j], up[j], up[k]], mix(c, (0, 0, 0), .18))
def tuft(x, y, z, h, c=None):
    for k in range(6):
        a = k * 1.05 + rnd.uniform(0, .5); l = h * rnd.uniform(.7, 1.1); w = .007; b = (x + l * .45 * math.cos(a), y + l * .45 * math.sin(a), z + l); q = [(x - w * math.sin(a), y + w * math.cos(a), z), (x + w * math.sin(a), y - w * math.cos(a), z), b]; g = mix(c or rgb('#6fa04c'), rgb('#a9c65e'), rnd.random() * .6); face(q, g); face(q[::-1], g)
def flower(x, y, z, c): lathe(x, y, [(.003, z), (.003, z + .04)], rgb('#5c8a40'), PLAIN, 4); lathe(x, y, [(.004, z + .036), (.016, z + .046), (.008, z + .052), (0, z + .052)], rgb(c), PLAIN, 6)
def mound(x, y, z, r, c): lathe(x, y, [(r, z), (r * .92, z + r * .42), (r * .55, z + r * .74), (0, z + r * .82)], c, ROCK, 8, rnd.random())
def bridge(): # a small arched bridge of stone; the way is .36 wide
    L, W2, n = .20, .19, 8; top = lambda v: .058 + .016 * math.cos(v / L * pi / 2); wallc = rgb('#a79c8c')
    for i in range(n):
        v0, v1 = -L + 2 * L * i / n, -L + 2 * L * (i + 1) / n; z0, z1 = top(v0), top(v1); arch_ = lambda v: max(0, .044 * math.sqrt(max(0, 1 - (v / .12) ** 2)))
        face([(-W2 - .03, v0, z0 - .006), (W2 + .03, v0, z0 - .006), (W2 + .03, v1, z1 - .006), (-W2 - .03, v1, z1 - .006)], rgb('#6b6058'), ROCK)
        for s in (1, -1): q = [(s * (W2 + .03), v0, arch_(v0)), (s * (W2 + .03), v1, arch_(v1)), (s * (W2 + .03), v1, z1), (s * (W2 + .03), v0, z0)]; face(q if s > 0 else q[::-1], wallc, STONE, [(v0, arch_(v0)), (v1, arch_(v1)), (v1, z1), (v0, z0)])
    for j in range(8): # paving, row after row
        v = -L + .025 + j * .049; m = 7
        for i in range(m): u = ((i + .5 + (.25 if j % 2 else -.25)) / m - .5) * 2 * W2; cobble(max(-W2 + .02, min(W2 - .02, u)), v, top(v) - .008, .029, .012)
    for s in (1, -1): # low walls with a coping, and stronger ends
        for j in range(6): v = -L + .05 + j * .06; block(s * (W2 + .018), v, top(v) - .01, .034, .058, .052, wallc, STONE); block(s * (W2 + .018), v, top(v) + .042, .046, .056, .013, mix(wallc, (1, 1, 1), .22), ROCK)
        for v in (-L, L): block(s * (W2 + .02), v, 0, .062, .062, .135, wallc, STONE); block(s * (W2 + .02), v, .135, .076, .076, .016, mix(wallc, (1, 1, 1), .22), ROCK)
        for v in (-.10, -.03, .06, .12): lathe(s * (W2 + .036), v, [(.016, top(v) - .03 + .04 * abs(v)), (.011, top(v) + .012)], rgb('#6f9a4a'), ROCK, 6) # moss
        lantern(s * (W2 + .02), -L * s, .15, .13)
        for k in range(5): tuft(s * (W2 + .06 + rnd.uniform(-.01, .02)), rnd.uniform(-L, L), 0, .05)
        for k in range(4): cobble(s * (W2 + .07 + rnd.uniform(0, .04)), rnd.uniform(-L, L), 0, rnd.uniform(.018, .032), .02)
def gangway(): # a drawbridge on chains, from the castle
    L, W2 = .16, .17; iron = rgb('#4a4450')
    for j in range(7): v = -L + .022 + j * .046; block(rnd.uniform(-.004, .004), v, .046 + rnd.uniform(0, .004), 2 * W2, .040, .018, mix(OAK, rgb('#a8794a'), rnd.uniform(.1, .7)), WOOD, rnd.uniform(-.02, .02))
    for s in (1, -1):
        block(s * (W2 - .03), 0, .064, .022, 2 * L, .006, iron, PLAIN); block(s * (W2 - .02), 0, .02, .03, 2 * L, .03, mix(OAK, (0, 0, 0), .3), WOOD)
        for v in (-L, L): block(s * (W2 + .012), v, 0, .036, .036, .16, mix(OAK, (0, 0, 0), .15), WOOD); lathe(s * (W2 + .012), v, [(.024, .16), (.016, .178), (0, .186)], GOLD, PLAIN, 8)
        for k in range(13): # a chain that hangs
            t = k / 12; v = -L + 2 * L * t; block(s * (W2 + .012), v, .135 - .055 * math.sin(pi * t), .008 if k % 2 else .016, .034, .008 if k % 2 == 0 else .016, rgb('#8a8494'), PLAIN)
    for v in (-.11, 0, .11):
        for s in (1, -1): lathe(s * (W2 - .03), v, [(.008, .07), (.006, .075), (0, .076)], rgb('#b8b0c0'), PLAIN, 6)
def post_and_fence(side):
    x, y = side(-.28, -1, .22), -.28; block(x, y, .03, .022, .022, .22, OAK, WOOD) # a signpost
    for z, t, c in ((.20, .25, '#b98a52'), (.155, 2.7, '#a67844')): plate([(-.02, 0), (.09, 0), (.115, .017), (.09, .034), (-.02, .034)], x, y - .012, .0 + z, t if t < 1 else t, rgb(c), .012, WOOD)
    for i in range(6): # a fence of rough rails
        v = .20 + i * .08; block(side(v, 1, .235), v, .03, .014, .014, .085, OAK, WOOD, .2)
        if i < 5: [block(side(v + .04, 1, .235), v + .04, z, .009, .088, .011, mix(OAK, (1, 1, 1), .12), WOOD, -.1) for z in (.066, .092)]
def lane(): path(.56, .7) # from a castle to the farther land
def path(L=.92, wide=1): # the long way round: cobbles on a strip of meadow
    mid = lambda v: .045 * math.sin(v * 3.6); half = lambda v, k: .27 * wide + .035 * math.sin(v * 9 + k) + .02 * math.sin(v * 21 + k * 2); n = round(L * 42); grass, earth = rgb('#7fa552'), rgb('#6a4c38')
    for i in range(n):
        v0, v1 = -L + 2 * L * i / n, -L + 2 * L * (i + 1) / n; e = lambda v: min(1, (L - abs(v)) * 14 + .25)
        a, b, c, d = mid(v0) - half(v0, 0) * e(v0), mid(v0) + half(v0, 2) * e(v0), mid(v1) + half(v1, 2) * e(v1), mid(v1) - half(v1, 0) * e(v1); lanes = [(a, d), (mid(v0) - .15 * wide, mid(v1) - .15 * wide), (mid(v0) + .15 * wide, mid(v1) + .15 * wide), (b, c)]
        for k in range(3): (p, q), (r_, t_) = lanes[k], lanes[k + 1]; face([(p, v0, .032), (r_, v0, .032), (t_, v1, .032), (q, v1, .032)], rgb('#a08a68') if k == 1 else grass, ROCK)
        face([(a, v1 * 0 + v0, 0), (a, v0, .032), (d, v1, .032), (d, v1, 0)], earth, ROCK); face([(b, v0, .032), (b, v0, 0), (c, v1, 0), (c, v1, .032)], earth, ROCK)
    for s in (1, -1): v = s * L; q = [(mid(v) - .07, v, 0), (mid(v) + .07, v, 0), (mid(v) + .07, v, .032), (mid(v) - .07, v, .032)]; face(q if s < 0 else q[::-1], earth, ROCK)
    for j in range(int(2 * L / .048)):
        v = -L + .03 + j * .048
        for i in range(6): u = ((i + .5 + (.25 if j % 2 else -.25)) / 6 - .5) * .28 * wide + rnd.uniform(-.005, .005); (rnd.random() < .94) and cobble(mid(v) + u, v + rnd.uniform(-.006, .006), .028, rnd.uniform(.021, .028) * (.6 + .4 * wide), .012)
        for s in (1, -1): rnd.random() < .8 and cobble(mid(v) + s * (.165 * wide + rnd.uniform(-.006, .008)), v, .026, rnd.uniform(.018, .027), .022, rgb('#8c8590')) # the kerb
    side = lambda v, s, d: mid(v) + s * d * wide
    for v, s in ((-.62, 1), (.05, -1), (.68, 1)) if wide == 1 else ((-.3, 1), (.3, -1)): lantern(side(v, s, .215), v, .03, .22, -s)
    if wide == 1: post_and_fence(side)
    for v, s, r in ((-.80, -1, .05), (.36, -1, .06), (.44, -1, .035), (-.05, 1, .045), (.86, -1, .045)): abs(v) < L - .06 and mound(side(v, s, .22), v, .028, r, rgb('#8f8790') if r < .04 or v == -.05 else rgb('#5f8f45'))
    for i in range(round(50 * L)): v, s = rnd.uniform(-L + .06, L - .06), rnd.choice((1, -1)); tuft(side(v, s, rnd.uniform(.195, .255)), v, .03, rnd.uniform(.03, .055))
    for i in range(round(22 * L)): v, s = rnd.uniform(-L + .06, L - .06), rnd.choice((1, -1)); flower(side(v, s, rnd.uniform(.195, .25)), v, .03, rnd.choice(('#f4f0e6', '#f2c14e', '#e0687a', '#8fa8f0')))

ALONE = KIND in ('props', 'bridge', 'path', 'lane', 'gangway')
if not ALONE: deck()
globals()[KIND]()
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 16; sc.world = bpy.data.worlds.new('w'); sc.view_settings.view_transform = 'Standard'
me = bpy.data.meshes.new('castle'); me.from_pydata(V, [], F); col = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); kd = me.attributes.new('kind', 'FLOAT', 'FACE'); lay = me.uv_layers.new(name='lay')
cs, us = [], []
for f, c, u in zip(F, C, U):
    for i in range(len(f)): cs += [*c, 1]; us += u[i]
col.data.foreach_set('color', cs); kd.data.foreach_set('value', [float(k) for k in K]); lay.data.foreach_set('uv', us)
ob = bpy.data.objects.new('deck_' + TEAM, me); sc.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
me.uv_layers.new(name='UVMap'); me.uv_layers.active = me.uv_layers['UVMap']; me.uv_layers['UVMap'].active_render = True
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=1e-5); bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=.001); bpy.ops.object.mode_set(mode='OBJECT'); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
im = bpy.data.images.new('castle', SIZE, SIZE); m = bpy.data.materials.new('paint'); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); L = t.links.new
def nd(kind, **kw):
    n = t.nodes.new('ShaderNode' + kind)
    for k, v in kw.items(): setattr(n, k, v)
    return n
def math_(op, a, b): n = nd('Math', operation=op); [L(v, n.inputs[i]) if hasattr(v, 'links') else setattr(n.inputs[i], 'default_value', v) for i, v in enumerate((a, b))]; return n.outputs[0]
def ramp(v, a, b, c, d): n = nd('MapRange'); L(v, n.inputs[0]); n.inputs[1].default_value, n.inputs[2].default_value, n.inputs[3].default_value, n.inputs[4].default_value = a, b, c, d; return n.outputs[0]
def scale(c, k): n = nd('VectorMath', operation='SCALE'); L(c, n.inputs[0]); L(k, n.inputs['Scale']); return n.outputs[0]
def over(k, a, b): n = nd('Mix', data_type='RGBA'); L(k, n.inputs[0]); L(a, n.inputs[6]); L(b, n.inputs[7]) if hasattr(b, 'links') else setattr(n.inputs[7], 'default_value', (*b, 1)); return n.outputs[2]
base = nd('Attribute', attribute_name='Col').outputs['Color']; kind = nd('Attribute', attribute_name='kind').outputs['Fac']; uv = nd('UVMap', uv_map='lay').outputs[0]; pos = nd('TexCoord').outputs['Object']
isk = lambda k: math_('COMPARE', kind, float(k))
def is_(k): n = nd('Math', operation='COMPARE'); L(kind, n.inputs[0]); n.inputs[1].default_value = k; n.inputs[2].default_value = .3; return n.outputs[0]
def noise(s, d, lo, hi): n = nd('TexNoise'); n.inputs['Scale'].default_value = s; n.inputs['Detail'].default_value = d; L(pos, n.inputs['Vector']); return ramp(n.outputs[0], .3, .7, lo, hi)
def bricks(w, h, mortar, offset=.5):
    n = nd('TexBrick', offset=offset); L(uv, n.inputs['Vector']); n.inputs['Scale'].default_value = 1; n.inputs['Mortar Size'].default_value = mortar; n.inputs['Mortar Smooth'].default_value = .5; n.inputs['Brick Width'].default_value = w; n.inputs['Row Height'].default_value = h
    n.inputs['Color1'].default_value = (0, 0, 0, 1); n.inputs['Color2'].default_value = (1, 1, 1, 1); n.inputs['Mortar'].default_value = (.5, .5, .5, 1); return n.outputs['Color'], n.outputs['Fac']
sc_, sf = bricks(.052, .024, .0022); rc, rf = bricks(.024, .021, .0018)
out = base
st = scale(out, ramp(sc_, 0, 1, .74, 1.16)); st = over(ramp(sf, .1, 1, 0, .75), st, rgb('#5a4a44')); out = over(is_(STONE), out, st)
sep = nd('SeparateXYZ'); L(uv, sep.inputs[0]); low = ramp(math_('FRACT', math_('DIVIDE', sep.outputs[1], .021), 0), 0, 1, .62, 1.22)
rt = scale(scale(out, ramp(rc, 0, 1, .72, 1.28)), low); rt = over(ramp(rf, .1, 1, 0, .6), rt, rgb('#1c1a22')); out = over(is_(ROOF), out, rt)
wd = nd('TexNoise'); mp = nd('Mapping'); mp.inputs['Scale'].default_value = (90, 90, 6); L(pos, mp.inputs[0]); L(mp.outputs[0], wd.inputs['Vector']); out = over(is_(WOOD), out, scale(out, ramp(wd.outputs[0], .3, .7, .6, 1.3)))
vo = nd('TexVoronoi', feature='DISTANCE_TO_EDGE'); vo.inputs['Scale'].default_value = 13; L(pos, vo.inputs['Vector']); out = over(is_(ROCK), out, scale(out, ramp(vo.outputs[0], 0, .10, .72, 1.05)))
out = scale(scale(scale(out, noise(4, 3, .84, 1.14)), noise(18, 5, .88, 1.1)), noise(80, 2, .93, 1.06))
xyz = nd('SeparateXYZ'); L(pos, xyz.inputs[0]); moss = math_('MULTIPLY', math_('MULTIPLY', ramp(xyz.outputs[2], 0 if KIND in ('bridge', 'path', 'lane') else Z, .1 if KIND in ('bridge', 'path', 'lane') else Z + .22, .6, 0), noise(9, 4, 0, 1)), is_(STONE)); out = over(moss, out, rgb('#6f8a4e') if J else rgb('#4a2a26'))
ao = nd('AmbientOcclusion', samples=16); ao.inputs['Distance'].default_value = .2; near = nd('AmbientOcclusion', samples=16); near.inputs['Distance'].default_value = .03
out = scale(out, ramp(ao.outputs['AO'], .1, .95, .36, 1.05)); out = over(ramp(near.outputs['AO'], .3, .62, .5, 0), out, rgb('#3a2830'))
out = over(is_(GLOW), out, base); e, o = nd('Emission'), nd('OutputMaterial'); L(out, e.inputs[0]); L(e.outputs[0], o.inputs[0]); i = nd('TexImage', image=im); t.nodes.active = i; me.materials.append(m)
sc.render.bake.margin = 4; bpy.ops.object.bake(type='EMIT')
b = bpy.data.materials.new('baked'); b.use_nodes = True; bs = b.node_tree.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value = .9; bs.inputs['Specular IOR Level'].default_value = .15
x = b.node_tree.nodes.new('ShaderNodeTexImage'); x.image = im; b.node_tree.links.new(x.outputs[0], bs.inputs['Base Color']); me.materials[0] = b
name = KIND if ALONE else f'{KIND}_{TEAM}'; im.filepath_raw = f'{OUT}/{name}.jpg'; im.file_format = 'JPEG'; im.save()
me.uv_layers.remove(me.uv_layers['lay']); me.color_attributes.remove(me.color_attributes['Col'])
bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', use_selection=True, export_materials='NONE')
print(name, 'triangles', sum(len(q.vertices) - 2 for q in me.polygons), 'top', max(v[2] for v in V))
if '--look' in sys.argv:
    li = bpy.data.lights.new('s', 'SUN'); li.energy = 3; li.angle = .1; li.color = (1, .88, .7); o = bpy.data.objects.new('s', li); sc.collection.objects.link(o); o.rotation_euler = Vector((-3, -1.6, 5)).to_track_quat('Z', 'Y').to_euler()
    sc.world.use_nodes = True; sc.world.node_tree.nodes['Background'].inputs[0].default_value = (.45, .42, .52, 1); bpy.ops.mesh.primitive_plane_add(size=30); p = bpy.data.materials.new('c'); p.use_nodes = True; p.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*rgb('#4a2440'), 1); bpy.context.object.data.materials.append(p)
    ca = bpy.data.cameras.new('c'); ca.lens = 60; o = bpy.data.objects.new('c', ca); sc.collection.objects.link(o); at, to = {'props': ((0, -8.6, 4.2), (0, -4.2, .1)), 'bridge': ((.55, -1.0, .75), (0, 0, .06)), 'gangway': ((.55, -1.0, .75), (0, 0, .06)), 'path': ((1.2, -3.2, 2.6), (0, 0, 0)), 'lane': ((.8, -1.9, 1.5), (0, 0, 0))}.get(KIND, ((.9, -3.0, 2.5), (0, 0, .62))); o.location = at; o.rotation_euler = (Vector(at) - Vector(to)).to_track_quat('Z', 'Y').to_euler(); sc.camera = o
    sc.cycles.samples = 24; sc.cycles.use_denoising = False; sc.render.resolution_x = sc.render.resolution_y = 760; sc.render.filepath = f'{OUT}/{name}.png'; bpy.ops.render.render(write_still=True)
