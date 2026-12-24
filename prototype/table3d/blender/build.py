"""Builds the card table in Blender: cloth, five land cards, two decks with a paper
castle each. A soft paper diorama: rolling ground, round edges, nothing with a hard corner.

  python build.py OUT_DIR [--size 1024] [--samples 24] [--preview]

Pictures of units: figures/<name>.png with a clear background; each becomes a standing
paper cut-out with a cream rim. Change a picture, run again, and the figure changes.

Writes OUT_DIR/table.glb (one mesh and one baked picture per piece, so that a phone
draws it in about ten calls) and, with --preview, preview.png.
Needs the `bpy` and `shapely` packages. 1 unit = 100 points of the 2D prototype.
"""
import math, random, sys, os
import bpy
from shapely.geometry import Polygon, LineString, Point, box as sbox, MultiPolygon
from shapely.ops import voronoi_diagram
from shapely.geometry import MultiPoint
from shapely import constrained_delaunay_triangles, affinity

OUT = os.path.abspath(sys.argv[1]); os.makedirs(OUT, exist_ok=True)
opt = lambda name, d: int(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else d
SIZE, SAMPLES = opt('--size', 1024), opt('--samples', 24)
rnd = random.Random(7)

def rgb(h, k=1.0):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(min(1, (v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4) * k) for v in c)

class Piece:
    """Collects faces with a colour each; becomes one mesh."""
    def __init__(s, name, soft=True): s.name, s.soft, s.v, s.f, s.c = name, soft, [], [], []
    def face(s, pts, color):
        n = len(s.v); s.v += pts; s.f.append(tuple(range(n, n + len(pts)))); s.c.append(color)
    def sheet(s, shape, put, th, color, edge=None, back=False):
        """A cut sheet. put(u, v, w) places it: u, v on the sheet, w = 0..th through it."""
        edge = edge or tuple(min(1, x * 1.35 + .04) for x in color)
        for p in (shape.geoms if hasattr(shape, 'geoms') else [shape]):
            if p.geom_type != 'Polygon' or p.area < 1e-5: continue
            p = p.simplify(.002)
            b = min(.014, th * .6) if s.soft else 0; inner = p.buffer(-b, quad_segs=2) if b else p # the rim slopes down
            if inner.is_empty or inner.geom_type != 'Polygon': b, inner = 0, p
            low = {(round(x, 6), round(y, 6)) for g in [p.exterior, *p.interiors] for x, y in g.coords} if b else set()
            for part in ([inner, p.difference(inner)] if b else [p]):
                for t in constrained_delaunay_triangles(part).geoms:
                    q = list(t.exterior.coords)[:3]
                    if not t.exterior.is_ccw: q.reverse()
                    s.face([put(x, y, th - b * ((round(x, 6), round(y, 6)) in low)) for x, y in q], color)
            for t in (constrained_delaunay_triangles(p).geoms if back else ()):
                q = list(t.exterior.coords)[:3]
                if not t.exterior.is_ccw: q.reverse()
                if back: s.face([put(x, y, 0) for x, y in reversed(q)], color)
            for ring in [p.exterior, *p.interiors]:
                q = list(ring.coords)
                if ring.is_ccw == (ring is not p.exterior): q.reverse()
                for (x0, y0), (x1, y1) in zip(q, q[1:]):
                    s.face([put(x0, y0, 0), put(x1, y1, 0), put(x1, y1, th - b), put(x0, y0, th - b)], edge)
    def lay(s, shape, z, th, color, edge=None): # lying on the card
        s.sheet(shape, lambda u, v, w: (u, v, z + w), th, color, edge)
    def stand(s, shape, x, y, z, color, turn=0, th=.014, lean=0, edge=None): # standing, seen from the player's side
        c, n = math.cos(turn), math.sin(turn)
        def put(u, v, w):
            d = w - th / 2 - v * lean
            return (x + u * c + d * n, y + u * n - d * c, z + v)
        s.sheet(shape, put, th, color, edge, back=True)
    def block(s, x, y, z, w, d, h, color, turn=0, top=None):
        c, n = math.cos(turn), math.sin(turn)
        P = lambda a, b, e: (x + a * c - b * n, y + a * n + b * c, z + e)
        w, d = w / 2, d / 2
        s.face([P(-w, -d, h), P(w, -d, h), P(w, d, h), P(-w, d, h)], top or color)
        for a, b in (((-w, -d), (w, -d)), ((w, -d), (w, d)), ((w, d), (-w, d)), ((-w, d), (-w, -d))):
            s.face([P(*a, 0), P(*b, 0), P(*b, h), P(*a, h)], color)
    def lathe(s, x, y, rings, color, n=12, wave=0, turn=0): # rings: (radius, height) from the foot up; wave ruffles the first ring
        pts = []
        for k, (rad, z) in enumerate(rings):
            pts.append([(x + rad * (1 + (wave * math.cos(i * math.pi) if k < 2 else 0)) * math.cos(turn + i * 2 * math.pi / n), y + rad * (1 + (wave * math.cos(i * math.pi) if k < 2 else 0)) * math.sin(turn + i * 2 * math.pi / n), z) for i in range(n)])
        for a, b in zip(pts, pts[1:]):
            for i in range(n):
                j = (i + 1) % n
                s.face([a[i], a[j], b[i]] if math.dist(b[i], b[j]) < 1e-6 else [a[i], a[j], b[j], b[i]], color)
        if rings[-1][0] > 1e-4: s.face(pts[-1], color)
    def ball(s, x, y, z, r, color, squash=.8, n=9):
        s.lathe(x, y, [(max(1e-5 if i == 6 else 0, r * math.cos(a)), z + r * squash * (1 + math.sin(a))) for i, a in ((i, -math.pi / 3 + i * (math.pi * 5 / 6) / 6) for i in range(7))], color, n)
    def spire(s, x, y, z, r, h, color, n=4, turn=math.pi / 4):
        ring = [(x + r * math.cos(turn + i * 2 * math.pi / n), y + r * math.sin(turn + i * 2 * math.pi / n), z) for i in range(n)]
        for i in range(n):
            s.face([ring[i], ring[(i + 1) % n], (x, y, z + h)], tuple(v * (.92 if i % 2 else 1.06) for v in color))
    def gable(s, x, y, z, w, d, h, color, wall, turn=0):
        c, n = math.cos(turn), math.sin(turn)
        P = lambda a, b, e: (x + a * c - b * n, y + a * n + b * c, z + e)
        o = .025; w2, d2 = w / 2 + o, d / 2 + o
        s.face([P(-w2, -d2, -o), P(w2, -d2, -o), P(w2, 0, h), P(-w2, 0, h)], color)
        s.face([P(w2, d2, -o), P(-w2, d2, -o), P(-w2, 0, h), P(w2, 0, h)], color)
        for q in (1, -1):
            tri = [P(q * w / 2, -d / 2 * q, 0), P(q * w / 2, d / 2 * q, 0), P(q * w / 2, 0, h - .02)]
            s.face(tri, wall)

ROOF = lambda r, z, h: [(r * .9, z), (r, z + .004), (r * .72, z + h * .22), (r * .4, z + h * .55), (r * .13, z + h * .88), (1e-5, z + h)] # flares at the eaves
rrect = lambda w, h, r: sbox(-w / 2 + r, -h / 2 + r, w / 2 - r, h / 2 - r).buffer(r, quad_segs=5)
def blob(cx, cy, rx, ry, jag=.10, n=40, seed=None):
    r = random.Random(seed if seed is not None else rnd.random())
    ph = [(k, r.uniform(0, 6.3), r.uniform(.3, 1) * jag / k ** .5) for k in (2, 3, 4)]
    q = []
    for i in range(n):
        a = i / n * 2 * math.pi; m = 1 + sum(g * math.sin(k * a + p) for k, p, g in ph)
        q.append((cx + rx * m * math.cos(a), cy + ry * m * math.sin(a)))
    return Polygon(q).buffer(0)

W, H = 1.96, 1.40
FIELD = rrect(W - .15, H - .15, .05)
TOP = .047 # height of the ground of a card
CREAM, GOLD = rgb('#e6d8b4'), rgb('#c99a3a')

def smooth(a, b, v): v = max(0, min(1, (v - a) / (b - a))); return v * v * (3 - 2 * v)
def card(name, ground, height=None, paint=None):
    """The card with its field. height(x, y) raises soft ground around the open middle; paint(x, y) colours it."""
    p = Piece(name)
    p.lay(rrect(W, H, .1), 0, .035, CREAM)
    p.lay(rrect(W - .085, H - .085, .075).difference(rrect(W - .115, H - .115, .065)), .035, .004, GOLD)
    p.lay(FIELD, .035, .012, ground)
    p.z = lambda x, y: TOP
    if height:
        fx, fy, nx, ny = W / 2 - .08, H / 2 - .08, 60, 44
        def z(x, y):
            rim = min(smooth(0, .09, fx - abs(x)), smooth(0, .09, fy - abs(y)))
            return TOP + .002 + rim * max(0, height(x, y)) * smooth(.35, 1.0, math.hypot(x / .85, (y + .04) / .58))
        p.z = z
        q = [[(-fx + 2 * fx * i / nx, -fy + 2 * fy * j / ny) for i in range(nx + 1)] for j in range(ny + 1)]
        for j in range(ny):
            for i in range(nx):
                c = [q[j][i], q[j][i + 1], q[j + 1][i + 1], q[j + 1][i]]
                p.face([(x, y, z(x, y)) for x, y in c], paint(sum(x for x, _ in c) / 4, sum(y for _, y in c) / 4))
    return p
def blend(a, b, t): return tuple(u + (v - u) * t for u, v in zip(a, b))
def waves(x, y, k=1): return .5 + .25 * math.sin(3.1 * x * k + 1.3) + .25 * math.sin(4.3 * y * k + 2.1 * x * k)
cut = lambda s: s.intersection(FIELD)

def pine(p, x, y, h, tone, turn):
    greens = ['#4f9060', '#66a366', '#417d5c']; z = p.z(x, y) - .01
    p.lathe(x, y, [(.032 * h + .012, z), (.026 * h + .008, z + h * .3)], rgb('#6b4a36'), 8)
    for i in range(4): # soft skirts, one over the other
        b, k = z + h * (.14 + i * .2), 1 - i * .22
        p.lathe(x, y, [(.10 * h * k, b + .03 * h), (.27 * h * k, b), (.215 * h * k, b + .07 * h), (.11 * h * k, b + .2 * h), (.012, b + (.27 + (.03 if i == 3 else 0)) * h)], blend(rgb(greens[tone % 3]), rgb('#a9cf83'), i * .13), 14, .07, turn + i * .4)
def bush(p, x, y, r, color):
    for dx, dy, k in ((0, 0, 1), (.8, .15, .72), (-.75, .1, .66), (.1, -.5, .6)): p.ball(x + dx * r, y + dy * r, p.z(x, y) - .3 * r, r * k, blend(color, rgb('#dfe9a8'), .12 * (1 - k)))

def tuft(p, x, y, h, color, n=5, spread=.10, head=None, turn=0): # blades, or stalks with heads
    for i in range(n):
        u = (i / (n - 1) - .5) * 2; tip = (u * spread * 1.9, h * (1 - .28 * u * u) * rnd.uniform(.88, 1.08)); b = u * spread * .5
        t = .012 if head else .018
        bow = [(b + (tip[0] - b) * (k / 6) ** 2.2, tip[1] * k / 6) for k in range(7)] # stalks bend outward
        blade = Polygon([(a - t * (1 - k / 7.5), c) for k, (a, c) in enumerate(bow)] + [(a + t * (1 - k / 7.5), c) for k, (a, c) in reversed(list(enumerate(bow)))]).buffer(0)
        p.stand(blade, x, y + rnd.uniform(-.02, .02), p.z(x, y) - .005, color, turn, .008)
        if head:
            kind, hc = head
            if kind == 'reed': s = affinity.rotate(LineString([(0, 0), (0, h * .2)]).buffer(.016, quad_segs=3), -u * 14, origin=(0, 0))
            else:
                g = [(0, 0)]
                for k in range(5): g += [(.026, .02 + k * .03), (.012, .035 + k * .03)]
                g += [(0, .19)]; s = affinity.rotate(Polygon(g + [(-a, b2) for a, b2 in reversed(g[1:-1])]), -u * 20, origin=(0, 0))
            p.stand(affinity.translate(s, tip[0], tip[1] - .03).buffer(.004), x, y - .008, p.z(x, y), hc, turn, .022)

def forest(name):
    path = LineString([(-1, -.35), (-.7, -.3), (-.4, -.17), (0, -.12), (.35, 0), (.7, .1), (1.1, .08)])
    def paint(x, y):
        c = blend(rgb('#5f9358'), rgb('#9dbf6e'), waves(x, y, 1.6)); d = path.distance(Point(x, y))
        return blend(rgb('#cdb27a'), c, smooth(.06, .11, d))
    p = card(name, rgb('#5f8a57'), lambda x, y: .05 + .11 * waves(x, y) + .08 * smooth(.1, .6, y), paint)
    spots = [(-.76, .47, .62), (-.5, .53, .74), (-.2, .5, .6), (.12, .54, .72), (.43, .49, .62), (.74, .47, .76), (-.8, .14, .5), (.82, .24, .5), (-.8, -.46, .42), (.8, -.42, .44)]
    for i, (x, y, h) in enumerate(spots): pine(p, x, y, h, i, rnd.uniform(0, 1))
    for x, y, r in ((-.55, -.53, .07), (.5, -.55, .08), (.62, .3, .06), (-.63, .3, .06)): bush(p, x, y, r, rgb('#78ad62'))
    for x, y in ((-.3, -.56), (.2, -.57), (-.84, -.15), (.86, -.08)): tuft(p, x, y, .13, rgb('#8fbd6a'), 7, .08)
    for x, y in ((-.36, -.5), (.32, -.52), (.72, -.2)): # mushrooms
        z = p.z(x, y); p.lathe(x, y, [(.012, z - .01), (.01, z + .04)], CREAM, 7); p.lathe(x, y, [(.012, z + .035), (.036, z + .036), (.03, z + .055), (1e-5, z + .07)], rgb('#c9573f'), 10)
    return p

def wheat(name):
    def paint(x, y):
        row = .5 + .5 * math.sin((x - .35 * y - .3 * y * y) * 34); mid = smooth(.5, .8, math.hypot(x / .85, (y + .04) / .58))
        return blend(rgb('#ecd08a'), blend(rgb('#c9973a'), rgb('#e9c566'), row), mid)
    p = card(name, rgb('#d3a546'), lambda x, y: .03 + .07 * waves(x, y) + .2 * smooth(.15, .55, y) * (.7 + .3 * math.sin(x * 4 + .6)), paint)
    for x, y, a in ((-.55, .34, .3), (.68, .28, -.5)): # sheaves
        z = p.z(x, y); c, n = math.cos(a), math.sin(a); k = 14
        at = lambda q, w, e: (x + c * w - n * .1 * math.cos(q) * e, y + n * w + c * .1 * math.cos(q) * e, z + .085 + .1 * math.sin(q) * e)
        for i in range(k):
            q0, q1 = i * 2 * math.pi / k, (i + 1) * 2 * math.pi / k
            for (w0, e0), (w1, e1) in zip([(-.1, .0), (-.1, .8), (-.08, 1), (.08, 1), (.1, .8)], [(-.1, .8), (-.08, 1), (.08, 1), (.1, .8), (.1, .0)]):
                p.face([at(q0, w0, e0), at(q1, w0, e0), at(q1, w1, e1), at(q0, w1, e1)][::-1] if e0 else [at(q0, w1, e1), at(q1, w1, e1), at(q0, w0, 0)], rgb('#edd28c' if abs(w0 + w1) > .17 else '#cd9c40'))
    gold = [rgb('#dcab42'), rgb('#bd8a2d'), rgb('#eccb72')]
    for i, (x, y) in enumerate([(-.82, -.52), (-.62, -.57), (-.8, -.28), (.62, -.57), (.82, -.5), (.8, -.24), (-.85, .1), (.86, .02), (.4, -.58), (-.38, -.58), (-.2, .52), (.15, .55), (.42, .5)]):
        tuft(p, x, y, rnd.uniform(.28, .4), gold[1], 5, .085, ('ear', gold[i % 3]))
    return p

def canyon(name):
    river = LineString([(-1, .02), (-.6, .16), (-.2, .24), (.3, .2), (.6, .1), (1, .12)])
    p = card(name, rgb('#c56a42'), lambda x, y: .03 + .1 * waves(x, y, 1.3),
             lambda x, y: blend(rgb('#e0a070'), rgb('#c8734a'), waves(x, y, 1.8) * smooth(.4, .9, math.hypot(x / .85, y / .58))))
    bands = ['#b5613f', '#cf7d52', '#a95338', '#dc9468', '#bd6a48', '#e6ab7c', '#b5613f', '#edbd90']
    for cx, cy, rx, ry, n, sd in ((-.62, .46, .34, .2, 8, 1), (.16, .53, .3, .14, 5, 2), (.72, .4, .23, .22, 7, 3), (-.82, -.14, .14, .18, 4, 4), (.78, -.42, .19, .17, 5, 5), (-.66, -.52, .22, .12, 3, 6)):
        for i in range(n): # weathered: every layer swells and narrows a little
            k = 1 - i * .062 + .035 * math.sin(i * 2.2 + sd)
            p.lay(cut(blob(cx + .012 * math.sin(i * 1.4), cy, rx * k, ry * k, .10, 34, seed=sd * 10)), TOP + i * .056, .062, rgb(bands[i % 8]), rgb(bands[i % 8], 1.08))
    for i in range(9):
        x, y = rnd.uniform(-.5, .6), rnd.choice((-.52, -.45, .26)) + rnd.uniform(-.05, .05); p.ball(x, y, p.z(x, y) - .015, rnd.uniform(.022, .045), rgb('#c0704c'), .7, 8)
    for x, y in ((.42, -.5), (-.36, .3)): tuft(p, x, y, .12, rgb('#a6a05a'), 6, .06)
    return p

def ice(name):
    snow = lambda x, y: .10 * waves(x, y, 1.2) + .17 * smooth(.2, .6, y) * (.6 + .4 * math.sin(x * 5)) + .05 * smooth(-.3, -.6, y) - .035
    p = card(name, rgb('#6fa5bc'))
    for i, c in enumerate(voronoi_diagram(MultiPoint([(rnd.uniform(-1, 1), rnd.uniform(-.7, .7)) for _ in range(17)]), envelope=sbox(-1.2, -.9, 1.2, .9)).geoms):
        p.lay(cut(c.buffer(-.05, quad_segs=4).buffer(.036, quad_segs=5)), TOP, .02, rgb(('#b4d8e4', '#c9e5ec', '#a1cbdb')[i % 3]))
    q = card('snow', CREAM, lambda x, y: snow(x, y) + .06, lambda x, y: blend(rgb('#cfe4ee'), rgb('#fbfdfd'), waves(x, y, 1.7)))
    for f, c in zip(q.f, q.c): # only the drifts, not the sheet of ice in the middle
        pts = [q.v[k] for k in f]; m = [sum(v) / len(pts) for v in zip(*pts)]
        if len(f) == 4 and math.hypot(m[0] / .80, (m[1] + .03) / .50) > 1 and m[2] > TOP + .02: p.face(pts, c)
    p.z = q.z
    for x, y, h, t in ((-.42, .42, .42, .2), (-.3, .45, .26, -.3), (.3, .44, .34, .25), (.86, .28, .44, -.2), (.76, .32, .26, .3), (-.86, .1, .3, .2)): # crystals
        z = p.z(x, y) - .03; ring = lambda k, e, d: [(x + d + k * .055 * math.cos(i * math.pi / 3), y + k * .045 * math.sin(i * math.pi / 3), z + e) for i in range(6)]
        rows = [ring(1, 0, 0), ring(1.12, h * .62, t * h * .5), ring(.6, h * .86, t * h * .68), ring(.12, h, t * h * .78)]
        for a, b in zip(rows, rows[1:]):
            for k in range(6): m = (k + 1) % 6; p.face([a[k], a[m], b[m], b[k]], rgb(('#e3f3f8', '#b3d8e6', '#97c6d9')[k % 3]))
        p.face(rows[-1], rgb('#ffffff'))
    for x, y, r in ((-.72, -.5, .09), (.7, -.48, .11), (.45, -.56, .06)): p.ball(x, y, TOP - .01, r, rgb('#f2f8fa'), .55, 12)
    return p

def swamp(name):
    p = card(name, rgb('#5f5580'), lambda x, y: .02 + .07 * waves(x, y, 1.4) + .06 * smooth(.2, .6, y), lambda x, y: blend(rgb('#5c5080'), rgb('#8a78a8'), waves(x, y, 1.5)))
    for i, (cx, cy, rx, ry) in enumerate(((-.45, .28, .38, .16), (.5, -.3, .42, .17), (-.55, -.4, .28, .13), (.62, .3, .24, .12))):
        b = cut(blob(cx, cy, rx, ry, .15, seed=30 + i))
        zz = max(p.z(cx + a * rx, cy + e * ry) for a in (-.9, -.5, 0, .5, .9) for e in (-.9, 0, .9)) - TOP
        p.lay(cut(b.buffer(.03)), TOP, zz + .012, rgb('#6d5f8e')); p.lay(b, TOP + zz + .008, .012, rgb('#5a9492'))
        p.lay(cut(blob(cx + .04, cy + .02, rx * .55, ry * .5, .2, seed=40 + i)), TOP + zz + .018, .006, rgb('#7fb5aa'))
        for k in range(3):
            x, y = cx + rnd.uniform(-.7, .7) * rx, cy + rnd.uniform(-.6, .6) * ry
            p.lay(Point(x, y).buffer(.045, quad_segs=4).difference(Polygon([(x, y), (x + .08, y + .02), (x + .08, y - .03)])), TOP + zz + .022, .012, rgb('#9ab567'))
    def branch(x0, z0, a, l, w): # a dead tree
        x1, z1 = x0 + l * math.sin(a), z0 + l * math.cos(a)
        parts = [Polygon([(x0 - w * math.cos(a), z0 + w * math.sin(a)), (x0 + w * math.cos(a), z0 - w * math.sin(a)), (x1 + w * .5 * math.cos(a), z1 - w * .5 * math.sin(a)), (x1 - w * .5 * math.cos(a), z1 + w * .5 * math.sin(a))])]
        if l > .07:
            for d in (-.55, .5): parts += branch(x1, z1, a + d + rnd.uniform(-.2, .2), l * .66, w * .55)
        return parts
    from shapely.ops import unary_union
    for x, y, l, t in ((-.74, .48, .24, .1), (.78, .5, .21, -.1), (.12, .57, .16, .2)):
        s = unary_union([q.buffer(.004) for q in branch(0, 0, t, l, .035)])
        s = s.buffer(.012).buffer(-.008); p.stand(s, x, y, p.z(x, y) - .02, rgb('#4d4058'), 0, .034); p.stand(affinity.scale(s, .8, .85, origin=(0, 0)), x, y, p.z(x, y) - .02, rgb('#5b4c68'), math.pi / 2, .034)
    for x, y in ((-.85, -.15), (-.8, -.55), (-.3, -.6), (.86, -.1), (.8, -.56), (.35, .52), (-.4, .55)):
        tuft(p, x, y, rnd.uniform(.3, .42), rgb('#57684f'), 5, .09, ('reed', rgb('#5b3a2c')))
    return p

def deck(name, wall, roof, sheet, edge, dark, grim):
    p = Piece(name, soft=False); w, d, n, t = 1.16, 1.02, 15, .024
    for i in range(n):
        s = affinity.translate(affinity.rotate(rrect(w, d, .09), rnd.uniform(-1.4, 1.4)), rnd.uniform(-.012, .012), rnd.uniform(-.012, .012))
        p.lay(s, i * t, t * .8, sheet, edge if i % 2 else sheet)
    z = n * t
    p.lay(rrect(w - .09, d - .09, .07).difference(rrect(w - .115, d - .115, .06)), z - t * .2, .003, GOLD)
    k = 6 if grim else 8; R = .43 # the ring wall
    ring = [(R * 1.08 * math.cos(a), R * math.sin(a)) for a in [(i + .5) * 2 * math.pi / k - math.pi / 2 for i in range(k)]]
    wh = .17 if grim else .13
    for (x0, y0), (x1, y1) in zip(ring, ring[1:] + ring[:1]):
        L, a, mx, my = math.hypot(x1 - x0, y1 - y0), math.atan2(y1 - y0, x1 - x0), (x0 + x1) / 2, (y0 + y1) / 2
        p.block(mx, my, z, L, .035, wh, wall, a)
        m = max(3, round(L / .062))
        for j in range(m):
            u = (j + .5) / m - .5; p.block(mx + u * L * math.cos(a), my + u * L * math.sin(a), z + wh, L / m * .55, .035, .032, wall, a)
    door = lambda x, y, zz, w2, h2, turn=0: p.stand(Polygon([(-w2, 0), (w2, 0), (w2, h2), (0, h2 + w2 * 1.2), (-w2, h2)]), x, y, zz, dark, turn, .006, edge=dark)
    for x, y in ring:
        s = .1 if grim else .085; e = z + wh + .07; p.lathe(x, y, [(s * .58, z), (s * .5, z + .05), (s * .5, e - .03), (s * .62, e - .01), (s * .62, e)], wall, 12)
        if grim:
            for q in range(4): a = math.atan2(y, x) + math.pi / 4 + q * math.pi / 2; p.block(x + .05 * math.cos(a), y + .05 * math.sin(a), z + wh + .07, .034, .034, .035, wall, a)
        else: p.lathe(x, y, ROOF(.068, e, .12), roof, 12)
    p.block(0, -R * .93, z, .2, .1, wh + .09, wall); door(0, -R * .93 - .055, z, .045, .09) # the gate
    for u in (-.075, 0, .075): p.block(u, -R * .93, z + wh + .09, .04, .1, .03, wall)
    def tower(x, y, s, h, r, turn=0):
        s *= 1.08
        p.lathe(x, y, [(s * .6, z), (s * .5, z + .07), (s * .47, z + h - .05), (s * .6, z + h - .01), (s * .6, z + h + .03)], wall, 16); p.lathe(x, y, ROOF(s * .68, z + h + .025, r), roof, 16)
        for zz in (h * .38, h * .72):
            for q in range(4):
                a = turn + q * math.pi / 2; door(x + (s / 2 + .003) * math.sin(a), y - (s / 2 + .003) * math.cos(a), z + zz, .013, .04, a)
    if grim:
        tower(.02, .06, .26, .66, .26); tower(-.2, -.1, .15, .4, .15); tower(.23, .17, .13, .5, .18)
        p.block(.02, .04, z, .42, .36, .16, wall)
    else:
        tower(.0, .13, .18, .68, .34); tower(-.21, .17, .11, .48, .25); tower(.22, .18, .11, .43, .24)
        for x, y, a, w2 in ((-.14, -.1, .12, .24), (.15, -.09, -.75, .24)):
            p.block(x, y, z, w2, .16, .13, wall, a); p.gable(x, y, z + .13, w2, .16, .12, roof, wall, a)
            for u in (-.06, .05): door(x + u * math.cos(a) + .083 * math.sin(a), y + u * math.sin(a) - .083 * math.cos(a), z + .04, .014, .035, a)
    return p

# ---- to Blender
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = SAMPLES
sc.world = bpy.data.worlds.new('w'); sc.view_settings.view_transform = 'Standard'

def paper(name, image):
    """Painted paper: the face's own colour, washes, fibres and soft shade in the folds."""
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); N, L = t.nodes.new, t.links.new
    def noise(scale, detail, lo, hi, stretch=(1, 1, 1)):
        g, mp, n, r = N('ShaderNodeTexCoord'), N('ShaderNodeMapping'), N('ShaderNodeTexNoise'), N('ShaderNodeMapRange')
        mp.inputs['Scale'].default_value = stretch; n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail
        r.inputs['From Min'].default_value, r.inputs['From Max'].default_value = .3, .7
        r.inputs['To Min'].default_value, r.inputs['To Max'].default_value = lo, hi
        L(g.outputs['Object'], mp.inputs[0]); L(mp.outputs[0], n.inputs['Vector']); L(n.outputs[0], r.inputs[0]); return r.outputs[0]
    at = N('ShaderNodeAttribute'); at.attribute_name = 'Col'
    ao = N('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = .22; ao.samples = 12
    rm = N('ShaderNodeMapRange'); rm.inputs['From Min'].default_value = .15; rm.inputs['From Max'].default_value = .95; rm.inputs['To Min'].default_value = .42; rm.inputs['To Max'].default_value = 1.04
    L(ao.outputs['AO'], rm.inputs[0])
    out = at.outputs['Color']
    for k in (noise(3.2, 3, .80, 1.18), noise(14, 5, .90, 1.10), noise(70, 2, .93, 1.07, (1, .3, 1)), rm.outputs[0]):
        x = N('ShaderNodeVectorMath'); x.operation = 'SCALE'; L(out, x.inputs[0]); L(k, x.inputs['Scale']); out = x.outputs[0]
    e, o = N('ShaderNodeEmission'), N('ShaderNodeOutputMaterial'); L(out, e.inputs[0]); L(e.outputs[0], o.inputs[0])
    i = N('ShaderNodeTexImage'); i.image = image; t.nodes.active = i
    return m

def finish(p, at, turn=0):
    if p.name.startswith('land'): p.v = [(x, y, z + .06 * (abs(x) / .98) ** 3 * (abs(y) / .7) ** 3) for x, y, z in p.v] # corners curl up
    me = bpy.data.meshes.new(p.name); me.from_pydata(p.v, [], p.f)
    col = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); k = 0
    for f, c in zip(p.f, p.c):
        for _ in f: col.data[k].color = (*c, 1); k += 1
    ob = bpy.data.objects.new(p.name, me); sc.collection.objects.link(ob); ob.location = at; ob.rotation_euler[2] = turn
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=1e-5); bpy.ops.object.mode_set(mode='OBJECT')
    if not p.soft:
        b = ob.modifiers.new('round', 'BEVEL'); b.width = .007; b.segments = 2; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(50); bpy.ops.object.modifier_apply(modifier='round')
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(62)); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=.0015); bpy.ops.object.mode_set(mode='OBJECT')
    im = bpy.data.images.new(p.name, SIZE, SIZE); me.materials.append(paper(p.name, im)); return ob, im

PLACES = [ # name, builder, x, y, turn: as the lands lie in the 2D prototype
    ('land_wheat', wheat, -1.1, -1.62, .02), ('land_forest', forest, 1.1, -1.62, -.025), ('land_canyon', canyon, 0, 0, .012),
    ('land_swamp', swamp, -1.1, 1.62, -.02), ('land_ice', ice, 1.1, 1.62, .028)]
made = [finish(f(n), (x, y, 0), a) for n, f, x, y, a in PLACES]
made.append(finish(deck('deck_jade', rgb('#e9dcbd'), rgb('#3f8f7d'), rgb('#256b59'), rgb('#dccfa8'), rgb('#3a322c'), False), (-1.25, -3.0, 0), .03))
made.append(finish(deck('deck_rust', rgb('#7a4636'), rgb('#4a3a3c'), rgb('#b1532f'), rgb('#e3b98c'), rgb('#1f1518'), True), (1.25, 2.95, 0), -.04))
for ob, im in made:
    sc.render.bake.margin = 4
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type='EMIT')
    m = bpy.data.materials.new(ob.name + '_baked'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .92
    b.inputs['Specular IOR Level'].default_value = .2
    t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = im; m.node_tree.links.new(t.outputs[0], b.inputs['Base Color'])
    ob.data.materials[0] = m; ob.data.color_attributes.remove(ob.data.color_attributes['Col'])
    print(ob.name, 'triangles', sum(len(q.vertices) - 2 for q in ob.data.polygons), flush=True)

def figure(name, height, th=.022):
    """A cut-out with the printed picture on both sides. Its feet stand at the origin."""
    import cv2, numpy as np
    src = cv2.imread(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'figures', name + '.png'), cv2.IMREAD_UNCHANGED)
    k = 440 / src.shape[0]; src = cv2.resize(src, None, fx=k, fy=k, interpolation=cv2.INTER_AREA)
    src = cv2.copyMakeBorder(src, 14, 14, 14, 14, cv2.BORDER_CONSTANT, value=(0, 0, 0, 0))
    a = src[:, :, 3:].astype(float) / 255; cream = np.array([196, 222, 236.])
    flat = (src[:, :, :3] * a + cream * (1 - a)).astype(np.uint8); path = f'{OUT}/figure_{name}.jpg'; cv2.imwrite(path, flat, [1, 90])
    mask = cv2.dilate((a[:, :, 0] > .4).astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (15, 15)))
    rings = [c[:, 0, :] for c in cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0] if cv2.contourArea(c) > 400]
    hh, ww = mask.shape; u = height / hh
    shape = Polygon(max(rings, key=len)).buffer(1.5).buffer(-1.5).simplify(1.1)
    if shape.geom_type != 'Polygon': shape = max(shape.geoms, key=lambda g: g.area)
    foot = shape.bounds[3]; cx = shape.centroid.x; v, f, uv = [], [], []
    P = lambda q, y: ((q[0] - cx) * u, y, (foot - q[1]) * u); T = lambda q: (q[0] / ww, 1 - q[1] / hh)
    def add(pts, tex): n = len(v); v.extend(pts); f.append(tuple(range(n, n + len(pts)))); uv.extend(tex)
    # both faces swell softly toward the middle, like a cushion
    from mathutils import Vector
    from mathutils.geometry import delaunay_2d_cdt
    deep = cv2.distanceTransform(mask, cv2.DIST_L2, 5); rim = [Vector(q) for q in list(shape.exterior.coords)[:-1]]
    inside = [Vector((x + (y // 13 % 2) * 6.5, y)) for y in range(6, hh, 13) for x in range(6, ww, 13) if shape.buffer(-5).contains(Point(x + (y // 13 % 2) * 6.5, y))]
    vs, _, fs, *_ = delaunay_2d_cdt(rim + inside, [(i, (i + 1) % len(rim)) for i in range(len(rim))], [], 1, 1e-5)
    puff = lambda q: .045 * min(1, deep[min(hh - 1, int(q[1])), min(ww - 1, int(q[0]))] / 42) ** .6 if shape.exterior.distance(Point(q)) > .5 else 0
    for t in fs:
        q = [tuple(vs[k]) for k in t]
        if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(q, q[1:] + q[:1])) > 0: q.reverse()
        add([P(p, -th / 2 - puff(p)) for p in q], [T(p) for p in q]); add([P(p, th / 2 + puff(p)) for p in q[::-1]], [T(p) for p in q[::-1]])
    q = list(shape.exterior.coords)
    if shape.exterior.is_ccw: q.reverse()
    for a0, b0 in zip(q, q[1:]): add([P(a0, -th / 2), P(b0, -th / 2), P(b0, th / 2), P(a0, th / 2)][::-1], [T(a0), T(b0), T(b0), T(a0)][::-1])
    me = bpy.data.meshes.new('figure_' + name); me.from_pydata(v, [], f); l = me.uv_layers.new(name='UVMap')
    for i, t in enumerate(uv): l.data[i].uv = t
    m = bpy.data.materials.new('figure_' + name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .9
    t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(path); m.node_tree.links.new(t.outputs[0], b.inputs['Base Color']); me.materials.append(m)
    ob = bpy.data.objects.new('figure_' + name, me); sc.collection.objects.link(ob)
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.remove_doubles(threshold=1e-5); bpy.ops.object.mode_set(mode='OBJECT'); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(75)); print(ob.name, 'triangles', sum(len(p.vertices) - 2 for p in me.polygons))
for n, h in (('human', .68), ('elf', .70), ('goblin', .92), ('dark', .74)): figure(n, h)

bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT + '/table.glb', export_format='GLB', export_image_format='JPEG', export_jpeg_quality=86, use_selection=True)
print('glb', os.path.getsize(OUT + '/table.glb') // 1024, 'KB')

if '--preview' in sys.argv:
    from mathutils import Vector
    bpy.ops.mesh.primitive_plane_add(size=30); m = bpy.data.materials.new('cloth'); m.use_nodes = True
    m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*rgb('#3d2340'), 1); bpy.context.object.data.materials.append(m)
    li = bpy.data.lights.new('sun', 'SUN'); li.energy = 3.4; li.angle = .06; li.color = (1, .9, .76); o = bpy.data.objects.new('sun', li); sc.collection.objects.link(o)
    o.rotation_euler = Vector((-3, 2.2, 5)).to_track_quat('Z', 'Y').to_euler()
    sc.world.use_nodes = True; sc.world.node_tree.nodes['Background'].inputs[0].default_value = (.32, .3, .45, 1)
    cam = bpy.data.cameras.new('c'); cam.angle = math.radians(38); o = bpy.data.objects.new('c', cam); sc.collection.objects.link(o)
    o.location = (0, -8.6, 9.6); o.rotation_euler = (Vector(o.location) - Vector((0, -.35, 0))).to_track_quat('Z', 'Y').to_euler(); sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = 760, 1100; sc.render.filepath = OUT + '/preview.png'; bpy.ops.render.render(write_still=True)
