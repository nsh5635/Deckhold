"""Builds the card table in Blender: cloth, five land cards, two decks with a paper
castle each. Everything is cut paper: flat shapes with a little thickness.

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
    def __init__(s, name): s.name, s.v, s.f, s.c = name, [], [], []
    def face(s, pts, color):
        n = len(s.v); s.v += pts; s.f.append(tuple(range(n, n + len(pts)))); s.c.append(color)
    def sheet(s, shape, put, th, color, edge=None, back=False):
        """A cut sheet. put(u, v, w) places it: u, v on the sheet, w = 0..th through it."""
        edge = edge or tuple(min(1, x * 1.35 + .04) for x in color)
        for p in (shape.geoms if hasattr(shape, 'geoms') else [shape]):
            if p.geom_type != 'Polygon' or p.area < 1e-5: continue
            p = p.simplify(.002)
            for t in constrained_delaunay_triangles(p).geoms:
                q = list(t.exterior.coords)[:3]
                if not t.exterior.is_ccw: q.reverse()
                s.face([put(x, y, th) for x, y in q], color)
                if back: s.face([put(x, y, 0) for x, y in reversed(q)], color)
            for ring in [p.exterior, *p.interiors]:
                q = list(ring.coords)
                if ring.is_ccw == (ring is not p.exterior): q.reverse()
                for (x0, y0), (x1, y1) in zip(q, q[1:]):
                    s.face([put(x0, y0, 0), put(x1, y1, 0), put(x1, y1, th), put(x0, y0, th)], edge)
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

rrect = lambda w, h, r: sbox(-w / 2 + r, -h / 2 + r, w / 2 - r, h / 2 - r).buffer(r, quad_segs=5)
def blob(cx, cy, rx, ry, jag=.12, n=26, seed=None):
    r = random.Random(seed if seed is not None else rnd.random())
    ph = [(k, r.uniform(0, 6.3), r.uniform(.3, 1) * jag / k ** .5) for k in (2, 3, 5, 7)]
    q = []
    for i in range(n):
        a = i / n * 2 * math.pi; m = 1 + sum(g * math.sin(k * a + p) for k, p, g in ph)
        q.append((cx + rx * m * math.cos(a), cy + ry * m * math.sin(a)))
    return Polygon(q).buffer(0)

W, H = 1.96, 1.40
FIELD = rrect(W - .15, H - .15, .05)
TOP = .047 # height of the ground of a card
CREAM, GOLD = rgb('#e6d8b4'), rgb('#c99a3a')

def card(name, ground):
    p = Piece(name)
    p.lay(rrect(W, H, .1), 0, .035, CREAM)
    p.lay(rrect(W - .085, H - .085, .075).difference(rrect(W - .115, H - .115, .065)), .035, .003, GOLD)
    p.lay(FIELD, .035, .012, ground)
    return p
cut = lambda s: s.intersection(FIELD)

def pine(p, x, y, h, tone, turn):
    greens = ['#3f7a55', '#55905c', '#336650']
    sil = []
    tiers, w = 4, h * .34
    left = [(-.03 * h, 0), (-.03 * h, h * .14)]
    for i in range(tiers):
        b, k = h * (.14 + i * .2), 1 - i * .23
        left += [(-w * k, b), (-w * k * .62, b + h * .035), (-w * k * .34, b + h * .2)]
    left.append((0, h))
    shape = Polygon(left + [(-u, v) for u, v in reversed(left[:-1])]).buffer(0)
    trunk = sbox(-.03 * h, 0, .03 * h, h * .14)
    for i in range(3):
        a = turn + i * math.pi / 3
        p.stand(shape.difference(trunk), x, y, TOP, rgb(greens[(tone + i) % 3]), a, .012)
    p.block(x, y, TOP, .045 * h + .012, .045 * h + .012, h * .16, rgb('#5a4030'))

def tuft(p, x, y, h, color, n=5, spread=.10, head=None, turn=0): # blades, or stalks with heads
    for i in range(n):
        u = (i / (n - 1) - .5) * 2; tip = (u * spread * 1.5, h * (1 - .28 * u * u) * rnd.uniform(.88, 1.08)); b = u * spread * .5
        t = .012 if head else .018
        blade = Polygon([(b - t, 0), (b + t, 0), (tip[0] + .003, tip[1]), (tip[0] - .003, tip[1])])
        p.stand(blade, x, y + rnd.uniform(-.02, .02), TOP, color, turn, .008)
        if head:
            kind, hc = head
            if kind == 'reed': s = affinity.rotate(LineString([(0, 0), (0, h * .2)]).buffer(.016, quad_segs=3), -u * 14, origin=(0, 0))
            else:
                g = [(0, 0)]
                for k in range(5): g += [(.026, .02 + k * .03), (.012, .035 + k * .03)]
                g += [(0, .19)]; s = affinity.rotate(Polygon(g + [(-a, b2) for a, b2 in reversed(g[1:-1])]), -u * 20, origin=(0, 0))
            p.stand(affinity.translate(s, tip[0], tip[1] - .03), x, y - .008, TOP, hc, turn, .012)

def forest(name):
    p = card(name, rgb('#5f8a57'))
    for i, (c, s) in enumerate((('#6f9a5e', 1), ('#86ab66', .72))):
        p.lay(cut(blob(0, -.05, .82 * s, .5 * s, .1, seed=3 + i)), TOP + i * .012, .012, rgb(c))
    p.lay(cut(LineString([(-1, -.35), (-.4, -.2), (.1, -.1), (.5, .12), (1.1, .1)]).buffer(.1).difference(LineString([(0, 0), (0, .001)]).buffer(.001))), TOP + .024, .008, rgb('#b79f6c'))
    spots = [(-.78, .5, .62), (-.52, .56, .72), (-.22, .54, .58), (.1, .57, .7), (.42, .53, .6), (.74, .5, .74), (-.82, .16, .52), (.82, .2, .5), (-.8, -.5, .4), (.8, -.42, .42)]
    for i, (x, y, h) in enumerate(spots): pine(p, x, y, h, i, rnd.uniform(0, 1))
    for x, y in ((-.5, -.52), (.5, -.54), (.1, -.56), (.62, .2)): tuft(p, x, y, .13, rgb('#7fae62'), 7, .11)
    return p

def wheat(name):
    p = card(name, rgb('#d3a546'))
    for i in range(9): # furrows
        x = -1.1 + i * .27
        p.lay(cut(LineString([(x, -.8), (x + .1, -.3), (x + .28, .1), (x + .62, .75)]).buffer(.055)), TOP, .008, rgb('#e2bd62' if i % 2 else '#c2923a'))
    p.lay(cut(blob(0, -.06, .5, .3, .08, seed=5)), TOP + .008, .008, rgb('#e6c878'))
    hill = lambda h, k, ph: Polygon([(-.9, 0)] + [(-.9 + i * .1, h * (.55 + .45 * math.sin(i * k + ph))) for i in range(19)] + [(.9, 0)])
    p.stand(hill(.3, .42, .4), 0, .6, TOP, rgb('#b98a3c'), th=.016); p.stand(hill(.2, .5, 2.4), 0, .54, TOP, rgb('#dcae52'), th=.016)
    for x, y in ((-.62, .36), (.7, .33)): # sheaves, round paper drums
        for k in range(12):
            a, b = k * math.pi / 6, (k + 1) * math.pi / 6; r = .1
            q = [(x + r * math.cos(a), y - .07, TOP + r + r * math.sin(a)), (x + r * math.cos(b), y - .07, TOP + r + r * math.sin(b))]
            p.face([q[0], q[1], (q[1][0], y + .09, q[1][2]), (q[0][0], y + .09, q[0][2])][::-1], rgb('#c4943a'))
            p.face([q[1], q[0], (x, y - .07, TOP + r)][::-1], rgb('#ecd08a'))
    gold = [rgb('#d9a83f'), rgb('#b98327'), rgb('#e8c469')]
    for i, (x, y) in enumerate([(-.82, -.52), (-.62, -.57), (-.8, -.28), (.62, -.57), (.82, -.5), (.8, -.24), (-.85, .1), (.86, .06), (.4, -.6), (-.38, -.6)]):
        tuft(p, x, y, rnd.uniform(.3, .4), gold[1], 5, .1, ('ear', gold[i % 3]))
    return p

def canyon(name):
    p = card(name, rgb('#c56a42'))
    p.lay(cut(blob(0, 0, .62, .36, .1, seed=9)), TOP, .01, rgb('#dd8d5c'))
    p.lay(cut(LineString([(-1, .12), (-.5, .2), (-.1, .33), (.35, .28), (1, .42)]).buffer(.055)), TOP, .012, rgb('#7c3a2b'))
    bands = ['#a84e33', '#c9693f', '#93402b', '#d98455', '#b2573a', '#e39a68', '#a84e33', '#eab07c']
    for cx, cy, rx, ry, n, sd in ((-.62, .47, .34, .2, 8, 1), (.18, .56, .3, .13, 5, 2), (.72, .4, .24, .22, 7, 3), (-.84, -.1, .15, .2, 4, 4), (.8, -.44, .2, .18, 5, 5), (-.68, -.55, .22, .12, 3, 6)):
        for i in range(n):
            k = 1 - i * .055 - (.10 if i >= n // 2 else 0)
            p.lay(cut(blob(cx + .01 * math.sin(i * 2), cy, rx * k, ry * k, .16, 22, seed=sd * 10 + i // 2)), TOP + i * .058, .058, rgb(bands[i % 8]), rgb(bands[i % 8], 1.15))
    for i in range(9):
        x, y = rnd.uniform(-.5, .6), rnd.choice((-.5, -.42, .2)) + rnd.uniform(-.05, .05); r = rnd.uniform(.02, .045)
        p.lay(blob(x, y, r, r * .8, .2, 6), TOP + .01, r, rgb('#b2573a'))
    return p

def ice(name):
    p = card(name, rgb('#5d93ab'))
    pts = [(rnd.uniform(-1, 1), rnd.uniform(-.7, .7)) for _ in range(26)]
    for i, c in enumerate(voronoi_diagram(MultiPoint(pts), envelope=sbox(-1.2, -.9, 1.2, .9)).geoms):
        p.lay(cut(c.buffer(-.012)), TOP, .012 + .008 * (i % 3), rgb(('#a9d0de', '#bfdfe8', '#93c0d2')[i % 3]))
    for cx, cy, rx, ry, n, sd in ((-.6, .52, .42, .16, 5, 1), (.55, .54, .44, .15, 6, 2), (-.86, -.42, .16, .26, 3, 3), (.84, -.5, .22, .2, 4, 4), (0, -.66, .3, .08, 2, 5)):
        for i in range(n):
            p.lay(cut(blob(cx, cy, rx * (1 - i * .1), ry * (1 - i * .1), .14, 15, seed=sd * 7 + i // 2)), TOP + .02 + i * .045, .045, rgb('#f4f8f8' if i % 2 else '#d5e8ee'), rgb('#b4d5e2'))
    for x, y, h, t in ((-.42, .42, .42, .2), (-.3, .45, .26, -.3), (.3, .44, .34, .25), (.86, .28, .44, -.2), (.76, .32, .26, .3), (-.86, .1, .3, .2)): # crystals
        base = [(x + .055 * math.cos(k * math.pi / 3), y + .045 * math.sin(k * math.pi / 3), TOP + .01) for k in range(6)]
        mid = [(a + (a - x) * .3 + t * h * .5, b + (b - y) * .3, TOP + h * .68) for a, b, _ in base]; tip = (x + t * h * .8, y, TOP + h)
        for k in range(6):
            col = rgb(('#e3f3f8', '#9fcbdd', '#7fb3ca')[k % 3]); m = (k + 1) % 6
            p.face([base[k], base[m], mid[m], mid[k]], col); p.face([mid[k], mid[m], tip], rgb('#f3fbfd'))
    return p

def swamp(name):
    p = card(name, rgb('#5f5580'))
    p.lay(cut(blob(-.1, .02, .85, .5, .12, seed=21)), TOP, .01, rgb('#675688'))
    for i, (cx, cy, rx, ry) in enumerate(((-.45, .28, .38, .16), (.5, -.3, .42, .17), (-.55, -.4, .28, .13), (.62, .3, .24, .12))):
        b = cut(blob(cx, cy, rx, ry, .15, seed=30 + i))
        p.lay(b.buffer(.025), TOP + .01, .01, rgb('#3f3658')); p.lay(b, TOP + .012, .012, rgb('#4f8584'))
        p.lay(cut(blob(cx + .04, cy + .02, rx * .55, ry * .5, .2, seed=40 + i)), TOP + .024, .006, rgb('#6fa59b'))
        for k in range(3):
            x, y = cx + rnd.uniform(-.7, .7) * rx, cy + rnd.uniform(-.6, .6) * ry
            p.lay(Point(x, y).buffer(.045, quad_segs=4).difference(Polygon([(x, y), (x + .08, y + .02), (x + .08, y - .03)])), TOP + .032, .008, rgb('#8aa15b'))
    def branch(x0, z0, a, l, w): # a dead tree
        x1, z1 = x0 + l * math.sin(a), z0 + l * math.cos(a)
        parts = [Polygon([(x0 - w * math.cos(a), z0 + w * math.sin(a)), (x0 + w * math.cos(a), z0 - w * math.sin(a)), (x1 + w * .5 * math.cos(a), z1 - w * .5 * math.sin(a)), (x1 - w * .5 * math.cos(a), z1 + w * .5 * math.sin(a))])]
        if l > .07:
            for d in (-.55, .5): parts += branch(x1, z1, a + d + rnd.uniform(-.2, .2), l * .66, w * .55)
        return parts
    from shapely.ops import unary_union
    for x, y, l, t in ((-.74, .48, .24, .1), (.78, .5, .21, -.1), (.12, .57, .16, .2)):
        s = unary_union([q.buffer(.004) for q in branch(0, 0, t, l, .035)])
        p.stand(s, x, y, TOP, rgb('#3a2f45'), 0, .018); p.stand(affinity.scale(s, .8, .85, origin=(0, 0)), x, y, TOP, rgb('#4a3c58'), math.pi / 2, .018)
    for x, y in ((-.85, -.15), (-.8, -.55), (-.3, -.6), (.86, -.1), (.8, -.56), (.35, .52), (-.4, .55)):
        tuft(p, x, y, rnd.uniform(.3, .42), rgb('#57684f'), 5, .09, ('reed', rgb('#5b3a2c')))
    return p

def deck(name, wall, roof, sheet, edge, dark, grim):
    p = Piece(name); w, d, n, t = 1.16, 1.02, 15, .024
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
        s = .1 if grim else .085; p.block(x, y, z, s, s, wh + .07, wall, math.atan2(y, x))
        if grim:
            for q in range(4): a = math.atan2(y, x) + math.pi / 4 + q * math.pi / 2; p.block(x + .05 * math.cos(a), y + .05 * math.sin(a), z + wh + .07, .034, .034, .035, wall, a)
        else: p.spire(x, y, z + wh + .07, .075, .11, roof)
    p.block(0, -R * .93, z, .2, .1, wh + .09, wall); door(0, -R * .93 - .055, z, .045, .09) # the gate
    for u in (-.075, 0, .075): p.block(u, -R * .93, z + wh + .09, .04, .1, .03, wall)
    def tower(x, y, s, h, r, turn=0):
        p.block(x, y, z, s, s, h, wall, turn); p.block(x, y, z + h, s + .04, s + .04, .035, wall, turn)
        p.spire(x, y, z + h + .035, (s + .06) * .72, r, roof, 4, math.pi / 4 + turn)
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
    me = bpy.data.meshes.new(p.name); me.from_pydata(p.v, [], p.f)
    col = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); k = 0
    for f, c in zip(p.f, p.c):
        for _ in f: col.data[k].color = (*c, 1); k += 1
    ob = bpy.data.objects.new(p.name, me); sc.collection.objects.link(ob); ob.location = at; ob.rotation_euler[2] = turn
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=1e-5)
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

def figure(name, height, th=.03):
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
    for t in constrained_delaunay_triangles(shape).geoms:
        q = list(t.exterior.coords)[:3]
        if t.exterior.is_ccw: q.reverse() # y points down in the picture
        add([P(p, -th / 2) for p in q], [T(p) for p in q]); add([P(p, th / 2) for p in q[::-1]], [T(p) for p in q[::-1]])
    q = list(shape.exterior.coords)
    if shape.exterior.is_ccw: q.reverse()
    for a0, b0 in zip(q, q[1:]): add([P(a0, -th / 2), P(b0, -th / 2), P(b0, th / 2), P(a0, th / 2)][::-1], [T(a0), T(b0), T(b0), T(a0)][::-1])
    me = bpy.data.meshes.new('figure_' + name); me.from_pydata(v, [], f); l = me.uv_layers.new(name='UVMap')
    for i, t in enumerate(uv): l.data[i].uv = t
    m = bpy.data.materials.new('figure_' + name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .9
    t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(path); m.node_tree.links.new(t.outputs[0], b.inputs['Base Color']); me.materials.append(m)
    ob = bpy.data.objects.new('figure_' + name, me); sc.collection.objects.link(ob); print(ob.name, 'triangles', sum(len(p.vertices) - 2 for p in me.polygons))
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
