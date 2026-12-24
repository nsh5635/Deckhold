"""Builds the card table in Blender: cloth, five land cards, two decks with a paper
castle each. A soft paper diorama: rolling ground, round edges, nothing with a hard corner.

  python build.py OUT_DIR [--size 1024] [--samples 24] [--preview]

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
    """Collects faces with a colour each, or a list with one for every corner; becomes one mesh."""
    def __init__(s, name, soft=True): s.name, s.soft, s.v, s.f, s.c = name, soft, [], [], []
    def face(s, pts, color):
        n = len(s.v); s.v += pts; s.f.append(tuple(range(n, n + len(pts)))); s.c.append(color)
    def sheet(s, shape, put, th, color, edge=None, back=False, hollow=False):
        """A cut sheet. put(u, v, w) places it: u, v on the sheet, w = 0..th through it."""
        edge = edge or tuple(min(1, x * 1.35 + .04) for x in color)
        for p in (shape.geoms if hasattr(shape, 'geoms') else [shape]):
            if p.geom_type != 'Polygon' or p.area < 1e-5: continue
            p = p.simplify(.002)
            b = min(.014, th * .6) if s.soft else 0; inner = p.buffer(-b, quad_segs=2) if b else p # the rim slopes down
            if inner.is_empty or inner.geom_type != 'Polygon': b, inner = 0, p
            low = {(round(x, 6), round(y, 6)) for g in [p.exterior, *p.interiors] for x, y in g.coords} if b else set()
            for part in ([p.difference(p.buffer(-.05))] if hollow else [inner, p.difference(inner)] if b else [p]):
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
    def lay(s, shape, z, th, color, edge=None, hollow=False): # lying on the card; hollow = the middle is covered, leave it out
        s.sheet(shape, lambda u, v, w: (u, v, z + w), th, color, edge, hollow=hollow)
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
ROADS = { # from the open middle to where the next land begins, in the land's own measure
    'land_wheat': [[(0, 0), (.3, .3), (.5, .75)], [(0, 0), (.5, .04), (1, 0)], [(0, 0), (-.06, -.4), (-.1, -.75)]],
    'land_forest': [[(0, 0), (-.34, .28), (-.5, .75)], [(0, 0), (-.5, -.05), (-1, 0)]],
    'land_canyon': [[(0, 0), (-.32, -.34), (-.5, -.75)], [(0, 0), (.32, -.34), (.5, -.75)], [(0, 0), (-.3, .36), (-.5, .75)], [(0, 0), (.3, .36), (.5, .75)]],
    'land_swamp': [[(0, 0), (.36, -.34), (.6, -.75)], [(0, 0), (.5, .05), (1, 0)]],
    'land_ice': [[(0, 0), (-.36, -.34), (-.6, -.75)], [(0, 0), (-.5, .05), (-1, 0)], [(0, 0), (.1, .4), (.1, .75)]]}
SOIL = {'land_wheat': '#e9cf97', 'land_forest': '#d2b982', 'land_canyon': '#efbf92', 'land_swamp': '#a58fae', 'land_ice': '#dfe9ee'}
def curve(q, n=9): # a soft bend through three points
    a, b, c = q; m = tuple(2 * v - .5 * (u + w) for u, v, w in zip(a, b, c))
    return [tuple((1 - t) ** 2 * u + 2 * t * (1 - t) * v + t * t * w for u, v, w in zip(a, m, c)) for t in (i / n for i in range(n + 1))]
def card(name, ground, height=None, paint=None):
    """The card with its field. height(x, y) raises soft ground around the open middle; paint(x, y) colours it."""
    p = Piece(name)
    p.lay(rrect(W, H, .1), 0, .035, CREAM, hollow=True)
    p.lay(rrect(W - .085, H - .085, .075).difference(rrect(W - .115, H - .115, .065)), .035, .004, GOLD)
    p.lay(FIELD, .035, .012, ground, hollow=height is not None and name != 'land_ice')
    p.z = lambda x, y: TOP
    from shapely.geometry import MultiLineString
    road = MultiLineString([curve(q) for q in ROADS[name]]) if name in ROADS else None
    p.road = lambda x, y: road.distance(Point(x, y)) if road else 9
    if height:
        fx, fy, nx, ny = W / 2 - .08, H / 2 - .08, 84, 60
        def z(x, y):
            rim = min(smooth(0, .09, fx - abs(x)), smooth(0, .09, fy - abs(y)))
            return TOP + .002 + rim * max(0, height(x, y)) * smooth(.35, 1.0, math.hypot(x / .85, (y + .04) / .58)) * smooth(.07, .24, p.road(x, y))
        p.z = z
        def ground_at(x, y):
            d = p.road(x, y) + .02 * math.sin(x * 23 + y * 9); c = paint(x, y)
            if name not in SOIL: return c
            return blend(blend(rgb(SOIL[name]), rgb(SOIL[name], .72), smooth(.045, .075, d)), c, smooth(.075, .115, d))
        q = [[(-fx + 2 * fx * i / nx, -fy + 2 * fy * j / ny) for i in range(nx + 1)] for j in range(ny + 1)]
        for j in range(ny):
            for i in range(nx):
                c = [q[j][i], q[j][i + 1], q[j + 1][i + 1], q[j + 1][i]]
                p.face([(x, y, z(x, y)) for x, y in c], [ground_at(x, y) for x, y in c]) # a colour at each corner: no steps along a road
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

def home(p, x, y, r, h, wall, roof, tall=1.0, lit='#ffd98a', turn=0, z=None):
    z = p.z(x, y) - .02 if z is None else z
    p.lathe(x, y, [(r, z), (r * .96, z + h * .5), (r * 1.02, z + h)], wall, 14)
    p.lathe(x, y, ROOF(r * 1.42, z + h - .03, r * 1.9 * tall), roof, 14, .03)
    def on(a, w, zz, hh, col): # a door or a window on the round wall, looking toward a
        p.stand(Polygon([(-w, 0), (w, 0), (w, hh), (0, hh + w), (-w, hh)]), x + (r + .008) * math.sin(a), y - (r + .008) * math.cos(a), z + zz, rgb(col), a, .012, edge=rgb('#6b4a36'))
    on(turn, r * .24, .02, h * .5, '#7a5238')
    for a in (-1.0, 1.0, 2.4): on(turn + a, r * .17, h * .42, h * .2, lit)
    c, n = x + r * .6, y + r * .35; p.lathe(c, n, [(.018, z + h), (.017, z + h + r * 1.35), (.024, z + h + r * 1.4), (.024, z + h + r * 1.52)], rgb('#a98d78'), 8)
def fence(p, pts, color):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        a = math.atan2(y1 - y0, x1 - x0); L = math.hypot(x1 - x0, y1 - y0)
        z = (p.z(x0, y0) + p.z(x1, y1)) / 2
        for e in (.035, .07): p.block((x0 + x1) / 2, (y0 + y1) / 2, z + e, L, .012, .014, color, a)
    for x, y in pts: p.lathe(x, y, [(.012, p.z(x, y) - .01), (.012, p.z(x, y) + .1), (1e-5, p.z(x, y) + .115)], color, 7)
def flower(p, x, y, color):
    z = p.z(x, y); p.lathe(x, y, [(.004, z - .005), (.004, z + .05)], rgb('#6e9b4f'), 5); p.ball(x, y, z + .045, .017, color, .7, 7)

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
    def paint(x, y):
        return blend(blend(rgb('#5f9a5e'), rgb('#a9c874'), waves(x, y, 1.6)), rgb('#c5d98a'), .35 * waves(x + 2, y, 5))
    p = card(name, rgb('#5f8a57'), lambda x, y: .05 + .11 * waves(x, y) + .08 * smooth(.1, .6, y), paint)
    spots = [(-.8, .5, .6), (-.74, .27, .44), (-.24, .53, .62), (-.05, .57, .74), (.16, .5, .58), (.4, .55, .7), (.82, .52, .72), (.85, .22, .48), (-.82, -.46, .44), (.83, -.44, .46), (.62, -.56, .34)]
    for i, (x, y, h) in enumerate(spots): pine(p, x, y, h, i, rnd.uniform(0, 1))
    for x, y, r in ((-.55, -.53, .07), (.5, -.55, .08), (.62, .3, .06), (-.63, .3, .06)): bush(p, x, y, r, rgb('#78ad62'))
    for x, y in ((-.3, -.56), (.2, -.57), (-.84, -.15), (.86, -.08)): tuft(p, x, y, .13, rgb('#8fbd6a'), 7, .08)
    home(p, .6, .36, .115, .13, rgb('#f0e2c2'), rgb('#cf6b50'), .8, turn=-.3) # a mushroom cottage
    for a, e, k in ((.62, .24, .02), (.51, .3, .016), (.68, .34, .016)): p.ball(a, e, p.z(a, e) + .19 + k, k, rgb('#fbf1da'), .5, 7)
    for i in range(16):
        x, y = rnd.uniform(-.8, .8), rnd.uniform(-.6, -.32)
        if p.road(x, y) > .12: flower(p, x, y, rgb(('#f3d36b', '#f0a6b4', '#fff3e0', '#c9a7e6')[i % 4]))
    for x, y, a in ((-.52, -.36, .4),): # a log
        z = p.z(x, y); p.block(x, y, z, .2, .06, .05, rgb('#8a6244'), a)
    for x, y in ((-.36, -.5), (.32, -.52), (.72, -.2)): # mushrooms
        z = p.z(x, y); p.lathe(x, y, [(.012, z - .01), (.01, z + .04)], CREAM, 7); p.lathe(x, y, [(.012, z + .035), (.036, z + .036), (.03, z + .055), (1e-5, z + .07)], rgb('#c9573f'), 10)
    return p

def wheat(name):
    def paint(x, y):
        row = .5 + .5 * math.sin((x - .35 * y - .3 * y * y) * 34); mid = smooth(.5, .8, math.hypot(x / .85, (y + .04) / .58))
        return blend(rgb('#ecd08a'), blend(rgb('#c9973a'), rgb('#e9c566'), row), mid)
    p = card(name, rgb('#d3a546'), lambda x, y: .03 + .07 * waves(x, y) + .2 * smooth(.15, .55, y) * (.7 + .3 * math.sin(x * 4 + .6)), paint)
    z = p.z(-.56, .4) - .03 # the mill; its sails are a piece of their own
    p.lathe(-.56, .4, [(.15, z), (.125, z + .14), (.1, z + .34), (.115, z + .35), (.115, z + .37)], rgb('#f2e6c9'), 16); p.lathe(-.56, .4, ROOF(.135, z + .36, .17), rgb('#b9573f'), 16)
    p.stand(Polygon([(-.03, 0), (.03, 0), (.03, .07), (0, .1), (-.03, .07)]), -.56, .4 - .146, z + .02, rgb('#7a5238'), 0, .012)
    for e in (.17, .27): p.stand(Point(0, 0).buffer(.02), -.56, .4 - .125 + e * .06, z + e, rgb('#ffd98a'), 0, .012, edge=rgb('#6b4a36'))
    home(p, .78, .42, .1, .11, rgb('#f0e2c2'), rgb('#d59a48'), .85, turn=-.4)
    fence(p, [(-.9, -.02), (-.78, .06), (-.66, .1), (-.52, .12)], rgb('#a97c50')); fence(p, [(.6, .2), (.72, .18), (.84, .2), (.92, .24)], rgb('#a97c50'))
    for i in range(12):
        x, y = rnd.uniform(-.8, .8), rnd.uniform(-.6, -.4)
        if p.road(x, y) > .12: flower(p, x, y, rgb(('#e2543f', '#6f93d6', '#fff3e0')[i % 3])) # poppies and cornflowers
    for x, y, a in ((-.3, .42, .3), (.7, -.22, -.5)): # sheaves
        z = p.z(x, y); c, n = math.cos(a), math.sin(a); k = 14
        at = lambda q, w, e: (x + c * w - n * .1 * math.cos(q) * e, y + n * w + c * .1 * math.cos(q) * e, z + .085 + .1 * math.sin(q) * e)
        for i in range(k):
            q0, q1 = i * 2 * math.pi / k, (i + 1) * 2 * math.pi / k
            for (w0, e0), (w1, e1) in zip([(-.1, .0), (-.1, .8), (-.08, 1), (.08, 1), (.1, .8)], [(-.1, .8), (-.08, 1), (.08, 1), (.1, .8), (.1, .0)]):
                p.face([at(q0, w0, e0), at(q1, w0, e0), at(q1, w1, e1), at(q0, w1, e1)][::-1] if e0 else [at(q0, w1, e1), at(q1, w1, e1), at(q0, w0, 0)], rgb('#edd28c' if abs(w0 + w1) > .17 else '#cd9c40'))
    gold = [rgb('#dcab42'), rgb('#bd8a2d'), rgb('#eccb72')]
    for i, (x, y) in enumerate([(-.82, -.52), (-.62, -.57), (-.8, -.28), (.62, -.57), (.82, -.5), (.8, -.24), (-.85, .1), (.86, .02), (.4, -.58), (-.38, -.58), (-.12, .52), (.12, .56)]):
        tuft(p, x, y, rnd.uniform(.28, .4), gold[1], 5, .085, ('ear', gold[i % 3]))
    return p

def canyon(name):
    river = LineString([(-1, .02), (-.6, .16), (-.2, .24), (.3, .2), (.6, .1), (1, .12)])
    p = card(name, rgb('#c56a42'), lambda x, y: .03 + .1 * waves(x, y, 1.3),
             lambda x, y: blend(rgb('#e0a070'), rgb('#c8734a'), waves(x, y, 1.8) * smooth(.4, .9, math.hypot(x / .85, y / .58))))
    bands = ['#b5613f', '#cf7d52', '#a95338', '#dc9468', '#bd6a48', '#e6ab7c', '#b5613f', '#edbd90']
    for cx, cy, rx, ry, n, sd in ((-.8, .46, .2, .2, 8, 1), (0, .57, .27, .12, 6, 2), (.81, .42, .17, .22, 7, 3), (-.84, -.08, .12, .16, 4, 4), (.83, -.4, .15, .17, 5, 5), (-.8, -.52, .17, .12, 3, 6), (0, -.6, .2, .08, 2, 7)):
        for i in range(n): # weathered: every layer swells and narrows a little
            k = 1 - i * .062 + .035 * math.sin(i * 2.2 + sd)
            p.lay(cut(blob(cx + .012 * math.sin(i * 1.4), cy, rx * k, ry * k, .10, 34, seed=sd * 10)), TOP + i * .056, .062, rgb(bands[i % 8]), rgb(bands[i % 8], 1.08))
    for i in range(9):
        x, y = rnd.uniform(-.5, .6), rnd.choice((-.52, -.45, .26)) + rnd.uniform(-.05, .05); p.ball(x, y, p.z(x, y) - .015, rnd.uniform(.022, .045), rgb('#c0704c'), .7, 8)
    for x, y, h in ((.56, -.14, .26), (-.6, -.3, .2), (.52, .3, .17), (-.55, .2, .22)): # cactuses
        z, g = p.z(x, y) - .01, rgb('#7fa765'); p.lathe(x, y, [(.028, z), (.034, z + h * .5), (.03, z + h * .9), (.015, z + h), (1e-5, z + h * 1.01)], g, 9)
        for q in (1, -1):
            a = x + q * .055; e = z + h * (.42 if q > 0 else .3); p.block(x + q * .035, y, e, .05, .026, .026, g); p.lathe(a, y, [(.016, e), (.02, e + h * .2), (.012, e + h * .33), (1e-5, e + h * .34)], g, 8)
        p.ball(x, y, z + h, .013, rgb('#ef8fa0'), .7, 6)
    x, y = .3, -.5; z = p.z(x, y) - .01 # a traveller's tent
    p.lathe(x, y, [(.13, z), (.02, z + .19), (1e-5, z + .2)], rgb('#f0dcb4'), 8); p.lathe(x, y, [(.093, z + .07), (.07, z + .11)], rgb('#c4503c'), 8); p.lathe(x, y, [(.132, z), (.118, z + .025)], rgb('#c4503c'), 8)
    p.stand(Polygon([(-.03, 0), (.03, 0), (0, .1)]), x, y - .118, z + .005, rgb('#5a3a30'), 0, .01, lean=-.55)
    for x, y in ((.42, -.56), (-.42, .3), (-.2, -.48)): tuft(p, x, y, .12, rgb('#b3aa62'), 6, .06)
    return p

def ice(name):
    snow = lambda x, y: .10 * waves(x, y, 1.2) + .17 * smooth(.2, .6, y) * (.6 + .4 * math.sin(x * 5)) + .05 * smooth(-.3, -.6, y) - .035
    p = card(name, rgb('#6fa5bc'))
    for i, c in enumerate(voronoi_diagram(MultiPoint([(rnd.uniform(-1, 1), rnd.uniform(-.7, .7)) for _ in range(17)]), envelope=sbox(-1.2, -.9, 1.2, .9)).geoms):
        p.lay(cut(c.buffer(-.05, quad_segs=4).buffer(.036, quad_segs=5)), TOP, .02, rgb(('#b4d8e4', '#c9e5ec', '#a1cbdb')[i % 3]))
    q = card('land_snow', CREAM, lambda x, y: snow(x, y) + .06, lambda x, y: blend(rgb('#cfe4ee'), rgb('#fbfdfd'), waves(x, y, 1.7)))
    for f, c in zip(q.f, q.c): # only the drifts, not the sheet of ice in the middle
        pts = [q.v[k] for k in f]; e = [math.hypot(x / .80, (y + .03) / .50) for x, y, _ in pts]
        if len(f) == 4 and min(e) > .84: p.face([(x, y, z - .05 * (1 - smooth(.92, 1.1, k))) for (x, y, z), k in zip(pts, e)], c) # its edge dips under the ice, which draws a soft shore
    p.z = q.z
    for i in range(10): # a trodden path over the ice
        for road in ROADS['land_ice'][:2]:
            x, y = curve(road, 10)[i + 1]; p.lay(cut(blob(x, y, .05, .034, .15, 14)), TOP + .018, .01, rgb('#f3f9fb'))
    for x, y, h, t in ((.3, .46, .34, .25), (.36, .4, .2, -.3), (.86, .28, .44, -.2), (.76, .32, .26, .3), (-.88, .02, .26, .2), (.86, -.2, .2, .1)): # crystals
        z = p.z(x, y) - .03; ring = lambda k, e, d: [(x + d + k * .055 * math.cos(i * math.pi / 3), y + k * .045 * math.sin(i * math.pi / 3), z + e) for i in range(6)]
        rows = [ring(1, 0, 0), ring(1.12, h * .62, t * h * .5), ring(.6, h * .86, t * h * .68), ring(.12, h, t * h * .78)]
        for a, b in zip(rows, rows[1:]):
            for k in range(6): m = (k + 1) % 6; p.face([a[k], a[m], b[m], b[k]], rgb(('#e3f3f8', '#b3d8e6', '#97c6d9')[k % 3]))
        p.face(rows[-1], rgb('#ffffff'))
    x, y = -.62, .3; z = p.z(x, y) - .03 # an igloo
    p.ball(x, y, z - .05, .17, rgb('#f4fafb'), .95, 16); p.lathe(x + .06, y - .15, [(.07, z), (.066, z + .05), (.04, z + .085), (1e-5, z + .095)], rgb('#e3f0f5'), 10)
    p.stand(Polygon([(-.038, 0), (.038, 0), (.036, .04), (0, .065), (-.036, .04)]), x + .075, y - .226, z + .01, rgb('#3f5f78'), .1, .012)
    for x, y, h in ((.56, .5, .4), (-.86, .5, .44), (-.24, .56, .34)): # pines under snow
        z = p.z(x, y) - .02
        p.lathe(x, y, [(.02, z), (.016, z + .1)], rgb('#6b4a36'), 7)
        for i in range(3):
            b, k = z + h * (.16 + i * .24), 1 - i * .26; p.lathe(x, y, [(.1 * h, b + .02), (.29 * h * k, b), (.24 * h * k, b + .06 * h)], rgb('#6fa39b'), 12, .06, i); p.lathe(x, y, [(.245 * h * k, b + .055 * h), (.12 * h * k, b + .2 * h), (.012, b + .31 * h)], rgb('#f8fcfd'), 12, .06, i)
    for x, y, r in ((-.72, -.5, .09), (.7, -.48, .11), (.45, -.56, .06)): p.ball(x, y, TOP - .01, r, rgb('#f2f8fa'), .55, 12)
    return p

def swamp(name):
    p = card(name, rgb('#5f5580'), lambda x, y: .02 + .07 * waves(x, y, 1.4) + .06 * smooth(.2, .6, y), lambda x, y: blend(rgb('#5c5080'), rgb('#8a78a8'), waves(x, y, 1.5)))
    for i, (cx, cy, rx, ry) in enumerate(((-.45, .3, .36, .15), (.74, -.34, .19, .16), (-.5, -.42, .34, .14), (.6, .32, .27, .12))):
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
    for x, y, l, t in ((-.8, .5, .24, .1), (.86, .53, .2, -.1), (.52, .57, .15, .2)):
        s = unary_union([q.buffer(.004) for q in branch(0, 0, t, l, .035)])
        s = s.buffer(.012).buffer(-.008); p.stand(s, x, y, p.z(x, y) - .02, rgb('#4d4058'), 0, .034); p.stand(affinity.scale(s, .8, .85, origin=(0, 0)), x, y, p.z(x, y) - .02, rgb('#5b4c68'), math.pi / 2, .034)
    for x, y in ((-.85, -.15), (-.8, -.55), (-.3, -.6), (.86, -.1), (.9, -.58), (-.12, .55), (-.55, .57)):
        tuft(p, x, y, rnd.uniform(.26, .36), rgb('#6f8560'), 5, .09, ('reed', rgb('#6b4636')))
    return p

def finish_swamp(p):
    x, y = .22, .44; z = p.z(x, y) # a crooked hut on stilts
    for a, b in ((-.08, -.07), (.08, -.07), (-.08, .07), (.08, .07)): p.lathe(x + a, y + b, [(.014, z - .02), (.011, z + .13)], rgb('#6a5248'), 6)
    p.lathe(x, y, [(.14, z + .11), (.145, z + .135)], rgb('#8a6a52'), 12)
    home(p, x, y, .1, .13, rgb('#b79f8c'), rgb('#4f7a78'), 1.25, '#ffcf6a', .2, z + .13)
    for x, y in ((-.18, .3), (-.72, .1), (.36, -.52), (-.05, -.5)): # glowing toadstools
        z = p.z(x, y); p.lathe(x, y, [(.011, z - .01), (.009, z + .05)], rgb('#e9dcf2'), 7); p.lathe(x, y, [(.01, z + .045), (.036, z + .046), (.028, z + .066), (1e-5, z + .08)], rgb('#e08ad0'), 10)
    return p

def links(name):
    """What joins the lands: the ground of one runs over the gap and turns into the next."""
    p = Piece(name); p.z = lambda x, y: .06
    def ground(a, b, ca, cb, soil_a, soil_b, half=.27, seed=0):
        L = math.dist(a, b); dx, dy = (b[0] - a[0]) / L, (b[1] - a[1]) / L; nu, nv = 34, 22
        def at(i, j):
            u, v = i / nu, j / nv * 2 - 1; w = half * (1 + .16 * math.sin(u * 7 + seed) + .1 * math.sin(u * 13 + 2 * seed)) * (.72 + .28 * math.sin(math.pi * u))
            end = min(smooth(0, .2, u), smooth(0, .2, 1 - u)); z = .004 + .048 * (1 - abs(v) ** 5) + .022 * end * (1 - v * v) + .012 * end * smooth(.4, .7, abs(v)) * (1 - abs(v)) * 3
            return (a[0] + dx * u * L - dy * v * w, a[1] + dy * u * L + dx * v * w, z)
        def tone(i, j):
            u, v = i / nu, j / nv * 2 - 1; t = smooth(.25, .75, u + .14 * math.sin(v * 5 + seed) + .06 * math.sin(v * 17))
            c = blend(rgb(ca), rgb(cb), t); so = blend(rgb(soil_a), rgb(soil_b), t); d = abs(v + .1 * math.sin(u * 6)); w = waves(u * 3 + seed, v * 2, 2)
            return blend(blend(so, tuple(k * .72 for k in so), smooth(.2, .32, d)), tuple(k * (.86 + .28 * w) for k in c), smooth(.32, .46, d))
        for i in range(nu):
            for j in range(nv):
                p.face([at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)], [tone(i, j), tone(i + 1, j), tone(i + 1, j + 1), tone(i, j + 1)])
        side = lambda u, v: (a[0] + dx * u * L - dy * v * half, a[1] + dy * u * L + dx * v * half)
        return side
    G = {'wheat': '#d9ad4e', 'forest': '#7fb065', 'canyon': '#d08152', 'swamp': '#75669a', 'ice': '#eef6f9'}
    S = {k: SOIL['land_' + k] for k in G}
    g = lambda a, b, ka, kb, **k: ground(a, b, G[ka], G[kb], S[ka], S[kb], **k)
    q = g((-.66, -1.12), (-.42, -.52), 'wheat', 'canyon', seed=1)
    for u, v in ((.35, -.8), (.5, .85), (.28, .7)): x, y = q(u, v); tuft(p, x, y, .16, rgb('#c79335'), 4, .05, ('ear', rgb('#dcab42')))
    for u, v, k in ((.62, -.75, .035), (.74, .7, .045), (.55, -.95, .025)): x, y = q(u, v); p.ball(x, y, .045, k, rgb('#bd6a48'), .75, 8)
    q = g((.66, -1.12), (.42, -.52), 'forest', 'canyon', seed=2)
    for u, v, h in ((.3, .85, .24), (.42, -.85, .2), (.52, .9, .15)): x, y = q(u, v); pine(p, x, y, h, 1, .3)
    for u, v, k in ((.66, .72, .04), (.72, -.8, .035)): x, y = q(u, v); p.ball(x, y, .045, k, rgb('#bd6a48'), .75, 8)
    q = g((-.42, .52), (-.56, 1.12), 'canyon', 'swamp', seed=3)
    for i in range(9): # planks where the ground turns to bog
        x, y = q(.38 + i * .06, 0); p.block(x, y, .078 + .004 * (i % 2), .23 + .02 * (i % 3), .03, .014, rgb('#a97c56' if i % 2 else '#8d6547'), .2 + rnd.uniform(-.06, .06))
    for u, v in ((.72, .9), (.6, -.95)): x, y = q(u, v); tuft(p, x, y, .2, rgb('#6f8560'), 4, .05, ('reed', rgb('#6b4636')))
    q = g((.42, .52), (.56, 1.12), 'canyon', 'ice', seed=4)
    for u, v, k in ((.5, .8, .05), (.66, -.8, .06), (.8, .75, .045)): x, y = q(u, v); p.ball(x, y, .04, k, rgb('#f6fbfc'), .6, 9)
    for u, v, k in ((.3, -.8, .04), (.36, .85, .03)): x, y = q(u, v); p.ball(x, y, .045, k, rgb('#bd6a48'), .75, 8)
    # a brook between the field and the wood, with a bridge
    b = affinity.translate(LineString([(.02, .62), (-.05, .3), (.04, 0), (-.03, -.3), (.03, -.62)]).buffer(.085, quad_segs=6), 0, -1.62)
    p.lay(b.buffer(.03), .002, .012, rgb('#8fae72')); p.lay(b, .008, .012, rgb('#5fa6b8')); p.lay(affinity.scale(b, .45, .94), .016, .008, rgb('#9fd3d8'))
    for i in range(13):
        u = i / 12 * 2 - 1; p.block(u * .27, -1.62, .05 + .075 * (1 - u * u), .038, .24, .016, rgb('#b98a5c' if i % 2 else '#a4764c'))
        if i % 3 == 0:
            for e in (-.12, .12): p.lathe(u * .27, -1.62 + e, [(.011, .05 + .075 * (1 - u * u)), (.011, .16 + .075 * (1 - u * u)), (1e-5, .172 + .075 * (1 - u * u))], rgb('#8d6547'), 7)
        if i < 12:
            u2 = (i + 1) / 12 * 2 - 1; m = (u + u2) / 2
            for e in (-.12, .12): p.block(m * .27, -1.62 + e, .135 + .075 * (1 - m * m), .05, .014, .014, rgb('#8d6547'))
    # the bog freezes over toward the ice
    q = g((-.3, 1.62), (.3, 1.62), 'swamp', 'ice', half=.3, seed=5)
    for u, v, k in ((.55, .75, .05), (.7, -.75, .055)): x, y = q(u, v); p.ball(x, y, .04, k, rgb('#f6fbfc'), .6, 9)
    for u, v in ((.3, .85), (.38, -.85)): x, y = q(u, v); tuft(p, x, y, .2, rgb('#6f8560'), 4, .05, ('reed', rgb('#6b4636')))
    # steps down from each deck
    for x, y0, d, c, e in ((-1.2, -2.5, 1, '#e9dcbd', '#3f8f7d'), (1.2, 2.45, -1, '#8d5442', '#4a3a3c')):
        for i in range(6): p.block(x, y0 + d * i * .042, .0, .26, .05, .36 - i * .056, rgb(c), 0, rgb(c, 1.12))
    return p

def sails(name):
    p = Piece(name)
    for k in range(4):
        a = k * math.pi / 2 + .3; c, n = math.cos(a), math.sin(a)
        def put(u, v, w): return (u * c - v * n, -w, u * n + v * c)
        p.sheet(sbox(-.006, .01, .006, .26), put, .012, rgb('#7a5238'), back=True); p.sheet(rrect(.055, .17, .012).intersection(sbox(-1, -1, 1, 1)), lambda u, v, w: put(u + .034, v + .165, w), .008, rgb('#fbf1da'), back=True)
    p.lathe(0, 0, [(1e-5, -.001), (.001, 0)], rgb('#7a5238'), 5)
    return p

def deck(name, wall, roof, sheet, edge, dark, grim):
    p = Piece(name, soft=False); w, d, n, t = 1.16, 1.02, 15, .024
    for i in range(n):
        s = affinity.translate(affinity.rotate(rrect(w, d, .09), rnd.uniform(-1.4, 1.4)), rnd.uniform(-.012, .012), rnd.uniform(-.012, .012))
        p.lay(s, i * t, t * .8, sheet, edge if i % 2 else sheet, hollow=i < n - 1)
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
    near = N('ShaderNodeAmbientOcclusion'); near.inputs['Distance'].default_value = .03; near.samples = 12
    line = N('ShaderNodeMapRange'); line.inputs['From Min'].default_value = .30; line.inputs['From Max'].default_value = .62; line.inputs['To Min'].default_value = .55; line.inputs['To Max'].default_value = 0
    L(near.outputs['AO'], line.inputs[0]); ink = N('ShaderNodeMix'); ink.data_type = 'RGBA'; L(line.outputs[0], ink.inputs[0]); L(out, ink.inputs[6]); ink.inputs[7].default_value = (*rgb('#4a2f36'), 1); out = ink.outputs[2]
    wave, co = N('ShaderNodeTexWave'), N('ShaderNodeTexCoord'); wave.bands_direction = 'DIAGONAL'; wave.inputs['Scale'].default_value = 17; wave.inputs['Distortion'].default_value = 2.2; wave.inputs['Detail'].default_value = 2; wave.inputs['Detail Scale'].default_value = 1.5
    L(co.outputs['Object'], wave.inputs['Vector']); st = N('ShaderNodeMapRange'); st.inputs['From Min'].default_value = .72; st.inputs['From Max'].default_value = .95; st.inputs['To Max'].default_value = .20; L(wave.outputs[1], st.inputs[0])
    shade = N('ShaderNodeMapRange'); shade.inputs['From Min'].default_value = .95; shade.inputs['From Max'].default_value = .55; shade.inputs['To Min'].default_value = .25; L(ao.outputs['AO'], shade.inputs[0])
    k = N('ShaderNodeMath'); k.operation = 'MULTIPLY'; L(st.outputs[0], k.inputs[0]); L(shade.outputs[0], k.inputs[1])
    pen = N('ShaderNodeMix'); pen.data_type = 'RGBA'; L(k.outputs[0], pen.inputs[0]); L(out, pen.inputs[6]); pen.inputs[7].default_value = (*rgb('#5a3b40'), 1); out = pen.outputs[2]
    e, o = N('ShaderNodeEmission'), N('ShaderNodeOutputMaterial'); L(out, e.inputs[0]); L(e.outputs[0], o.inputs[0])
    i = N('ShaderNodeTexImage'); i.image = image; t.nodes.active = i
    return m

def finish(p, at, turn=0):
    size = {'land': SIZE * 3 // 2, 'link': SIZE, 'deck': SIZE}.get(p.name[:4], 128)
    me = bpy.data.meshes.new(p.name); me.from_pydata(p.v, [], p.f)
    col = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); k = 0
    for f, c in zip(p.f, p.c):
        for i in range(len(f)): col.data[k].color = (*(c[i] if type(c) is list else c), 1); k += 1
    ob = bpy.data.objects.new(p.name, me); sc.collection.objects.link(ob); ob.location = at; ob.rotation_euler[2] = turn
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=1e-5); bpy.ops.object.mode_set(mode='OBJECT')
    if not p.soft:
        b = ob.modifiers.new('round', 'BEVEL'); b.width = .007; b.segments = 2; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(50); bpy.ops.object.modifier_apply(modifier='round')
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(62)); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=.0015); bpy.ops.object.mode_set(mode='OBJECT')
    im = bpy.data.images.new(p.name, size, size); me.materials.append(paper(p.name, im)); return ob, im

PLACES = [ # name, builder, x, y, turn: as the lands lie in the 2D prototype
    ('land_wheat', wheat, -1.1, -1.62, .02), ('land_forest', forest, 1.1, -1.62, -.025), ('land_canyon', canyon, 0, 0, .012),
    ('land_swamp', swamp, -1.1, 1.62, -.02), ('land_ice', ice, 1.1, 1.62, .028)]
made = [finish(f(n), (x, y, 0), a) for n, f, x, y, a in PLACES]
made += [finish(links('links'), (0, 0, 0)), finish(sails('sails'), (-1.1 - .565, -1.62 + .4 - .15, .47))]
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
