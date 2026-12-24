"""What lies on the table, for models.py: coins, candles, bottles, a goblet, a dagger, dice, gems. Real materials: the kind of a face
also says how rough it is and whether it is metal; both go into the UV, the colour into the corners (shaders/prop.gdshader). x to the right, y away from the player; flames are view/table_props.gd's."""
import math
from __main__ import V, face, lathe, block, rgb, mix, rnd, book, open_book, scroll, chest, skull, quill, orb, PLAIN, WOOD, GOLD, OAK, DARK, METAL, GLOSS, WAX
pi = math.pi; WHITE = (1, 1, 1); BLACK = (0, 0, 0); SILVER = rgb('#c9ced8'); BRASS = rgb('#c8963e'); COPPER = rgb('#c4754a')

def moved(build, at, tilt=0, way=0, turn=0):
    """builds round the origin, then turns, tilts toward `way` and puts it down"""
    n = len(V); build()
    for i in range(n, len(V)):
        x, y, z = V[i]; x, y = x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn); u, v = x * math.cos(way) + y * math.sin(way), -x * math.sin(way) + y * math.cos(way)
        u, z = u * math.cos(tilt) - z * math.sin(tilt), u * math.sin(tilt) + z * math.cos(tilt); V[i] = (at[0] + u * math.cos(way) - v * math.sin(way), at[1] + u * math.sin(way) + v * math.cos(way), at[2] + z)
def raised(points, z, h, c, k=.86, kind=METAL): # a flat figure that stands out, with a slope all round
    cx, cy = (sum(p[i] for p in points) / len(points) for i in (0, 1)); up = [(cx + (x - cx) * k, cy + (y - cy) * k, z + h) for x, y in points]; low = [(x, y, z) for x, y in points]; face(up, c, kind)
    for i in range(len(points)): j = (i + 1) % len(points); face([low[i], low[j], up[j], up[i]], c, kind)
def coin(x, y, z=0, r=.105, c=GOLD, tilt=0, way=0):
    def one():
        e = .024
        if r < .08: lathe(0, 0, [(r, 0), (r, e), (r * .82, e), (r * .76, e - .006), (0, e - .005)], c, METAL, 12, cap=False); return # one of many in the chest
        n = 36 # a milled edge, a rim, a ring of pearls, a crown
        lathe(0, 0, [(r * .97, 0), (r, .003)], c, METAL, n, cap=False); lathe(0, 0, [(r, .003), (r, e - .003)], mix(c, BLACK, .15), METAL, n, cap=False, wob=lambda i, k: -.0022 * (k % 2)); lathe(0, 0, [(r, e - .003), (r * .975, e), (r * .90, e), (r * .87, e - .006), (0, e - .0055)], c, METAL, n, cap=False)
        for k in range(16): a = k * pi / 8; lathe(r * .79 * math.cos(a), r * .79 * math.sin(a), [(r * .050, e - .006), (0, e)], c, METAL, 5)
        s = r * .52; z0 = e - .006; raised([(-s, -s * .62), (s, -s * .62), (s, -s * .34), (-s, -s * .34)], z0, .0045, c)
        raised([(-s, -s * .26), (s, -s * .26), (s * 1.12, s * .62), (s * .52, s * .16), (0, s * .86), (-s * .52, s * .16), (-s * 1.12, s * .62)], z0, .0055, c, .82)
        for u, v in ((-1.12, .74), (0, .99), (1.12, .74)): lathe(u * s, v * s, [(s * .13, z0), (s * .10, z0 + .006), (0, z0 + .008)], c, METAL, 8)
    moved(one, (x, y, z), tilt, way, rnd.uniform(0, 6))
def pile(x, y, n, r=.10):
    for i in range(n): coin(x + rnd.uniform(-.012, .012), y + rnd.uniform(-.012, .012), .0245 * i, r, GOLD if i % 4 != 2 else mix(GOLD, COPPER, .3))
def candle(x, y, z, h, r=.075):
    wax = rgb('#f4e3bd'); warm = rgb('#ffbf62'); rows = 5; n = 22; low = [0] * n
    lip = [.012 * math.sin(k * .9 + x * 9) + .010 * math.sin(k * 2.1 + y * 7) for k in range(n)] # the rim has melted unevenly
    P = lambda i, k: ((r * (1.05 - .05 * i / rows) + .0025 * math.sin(k * 1.7 + i * .8)), z + h * i / rows + (lip[k % n] if i == rows else 0))
    pt = lambda q, k: (x + q[0] * math.cos(k * 2 * pi / n), y + q[0] * math.sin(k * 2 * pi / n), q[1])
    for i in range(rows):
        for k in range(n): t = (i + .5) / rows; face([pt(P(i, k), k), pt(P(i, k + 1), k + 1), pt(P(i + 1, k + 1), k + 1), pt(P(i + 1, k), k)], mix(wax, warm, .75 * t ** 5 + .06), WAX)
    ring = lambda s, d: [pt((r * s, z + h + lip[k] * (s > .8) - d), k) for k in range(n)]; a, b, c = ring(1.0, 0), ring(.84, .002), ring(.62, .024) # and the hollow round the wick
    for u, v, t in ((a, b, .7), (b, c, .9)):
        for k in range(n): j = (k + 1) % n; face([u[k], u[j], v[j], v[k]], mix(wax, warm, t), WAX)
    face(c, rgb('#ffd98a'), GLOSS)
    for k in range(7): # drops that ran down and stopped, each one its own way
        a = k * .9 + x * 5; l = h * rnd.uniform(.18, .72); w = rnd.uniform(.009, .015); m = 5; path = [(a + .05 * math.sin(i * 1.1 + k), z + h - l * i / m) for i in range(m + 1)]; rad = [w * (.75 + .1 * math.sin(i)) for i in range(m)] + [w * 1.5]; rings = []
        for (b, e), q in zip(path, rad): rings.append([(x + (r * 1.01 + q * .75 * math.cos(t)) * math.cos(b) - q * math.sin(t) * math.sin(b), y + (r * 1.01 + q * .75 * math.cos(t)) * math.sin(b) + q * math.sin(t) * math.cos(b), e) for t in (-1.9 + 3.8 * i / 6 for i in range(7))])
        for i in range(m):
            for j in range(6): face([rings[i + 1][j], rings[i + 1][j + 1], rings[i][j + 1], rings[i][j]], mix(wax, warm, .3 * (1 - i / m)), WAX)
        b, e = path[-1]; lathe(x + (r + w * .4) * math.cos(b), y + (r + w * .4) * math.sin(b), [(0, e - w * 1.6), (w * 1.1, e - w * .9), (w * 1.45, e), (w, e + w * .9), (0, e + w)], wax, WAX, 9)
    for i in range(5): t = i / 5; lathe(x + .006 * math.sin(t * 2.4), y, [(.0065, z + h - .024 + .013 * i), (.006, z + h - .009 + .013 * i)], rgb('#2a1c1a') if i < 4 else rgb('#ff7a2a'), PLAIN, 7)
def foot(x, y, z, r): # wax that has run together below
    n = 28; w = [r * (1 + .16 * math.sin(k * 1.3 + x * 8) + .10 * math.sin(k * 2.9)) for k in range(n)]; P = lambda s, e: [(x + w[k] * s * math.cos(k * 2 * pi / n), y + w[k] * s * math.sin(k * 2 * pi / n), z + e) for k in range(n)]; rings = [P(1, 0), P(.97, .012), P(.86, .020), P(.55, .024)]
    for a, b in zip(rings, rings[1:]):
        for k in range(n): j = (k + 1) % n; face([a[k], a[j], b[j], b[k]], rgb('#f1dfb8'), WAX)
def saucer(x, y, r, c=BRASS): # a brass dish with a wavy brim, and a ring to carry it
    lathe(x, y, [(r * .55, 0), (r * .60, .012), (r * .74, .018), (r * .98, .052), (r * 1.02, .060), (r, .066), (r * .96, .062), (r * .74, .030), (r * .62, .024), (0, .024)], c, METAL, 36, cap=False, wob=lambda i, k: .008 * math.cos(k * pi / 3) if 2 < i < 7 else 0)
    for k in range(24): a = k * pi / 12; lathe(x + r * .85 * math.cos(a), y + r * .85 * math.sin(a), [(.012, .040), (.009, .050), (0, .053)], c, METAL, 7)
    n, m, R, q = 16, 6, .085, .016; cx, cy = x + (r + R * .9) * math.cos(-.9), y + (r + R * .9) * math.sin(-.9)
    for i in range(n):
        for j in range(m):
            f = lambda i, j: (cx + (R + q * math.cos(j * 2 * pi / m)) * math.cos(i * 2 * pi / n), cy + (R + q * math.cos(j * 2 * pi / m)) * math.sin(i * 2 * pi / n), .05 + q * math.sin(j * 2 * pi / m)); face([f(i, j), f(i + 1, j), f(i + 1, j + 1), f(i, j + 1)], c, METAL)
def bottle(x, y, s, liquid, round_=True, label=None):
    n = 28; glass = mix(liquid, WHITE, .10); body = [(.10, .0), (.125, .010), (.185, .055), (.215, .11), (.222, .16), (.205, .22), (.160, .275), (.105, .315), (.068, .345), (.055, .38), (.052, .45)] if round_ else [(.125, 0), (.140, .012), (.145, .03), (.145, .24), (.138, .275), (.105, .315), (.066, .345), (.054, .38), (.052, .45)]
    body = [p for (r0, z0), (r1, z1) in zip(body, body[1:]) for p in ((r0, z0), ((r0 + r1) / 2 + (.004 if round_ and z0 < .3 else 0), (z0 + z1) / 2))] + body[-1:]
    for (r0, z0), (r1, z1) in zip(body, body[1:]): # dark at the foot, light where the drink ends, bare glass above it
        t = z0 / .3; c = mix(mix(liquid, BLACK, .62), mix(liquid, WHITE, .10), min(1, t) ** 1.2) if z0 < .235 else mix(liquid, WHITE, .42) if z0 < .245 else mix(liquid, rgb('#b8d4d0'), .45); lathe(x, y, [(r0 * s, z0 * s), (r1 * s, z1 * s)], c, GLOSS, n, cap=False)
    for k in range(9): a = rnd.uniform(3.6, 5.8); e = rnd.uniform(.06, .22); rr = (.214 if round_ else .146) * s * (1 - 2.2 * (e - .15) ** 2 * (8 if round_ else 0) / 3); q = rnd.uniform(.004, .009) * s; k < 6 and lathe(x + rr * math.cos(a), y + rr * math.sin(a), [(0, e * s - q), (q, e * s), (0, e * s + q)], mix(liquid, WHITE, .75), GLOSS, 7) # bubbles
    lathe(x, y, [(u * s, v * s) for u, v in [(.052, .445), (.074, .450), (.080, .462), (.078, .476), (.064, .486), (.046, .488)]], mix(liquid, rgb('#e8f4f0'), .6), GLOSS, n, cap=False)
    lathe(x, y, [(u * s, v * s) for u, v in [(.045, .47), (.048, .53), (.052, .555), (.046, .562), (0, .563)]], rgb('#b98a58'), WOOD, 20, wob=lambda i, k: .0012 * math.sin(k * 2.3))
    for e in (.352, .364, .376): lathe(x, y, [(u * s, v * s) for u, v in [(.060, e - .006), (.069, e), (.060, e + .006)]], rgb('#c9a56a'), WOOD, n, cap=False) # a cord
    if label: # a paper tag that hangs from it
        w, h = .052 * s, .085 * s; r = (.150 if not round_ else .226) * s; X = lambda u, v, d=0: (x + u, y - r - d - .012 * s, .135 * s + v); face([X(-w, -h), X(w, -h), X(w, h * .7), (X(0, h)), X(-w, h * .7)], rgb('#ead9ae'), WOOD); star = [X((.032 if k % 2 else .014) * s * math.sin(k * pi / 5), -.012 * s + (.032 if k % 2 else .014) * s * math.cos(k * pi / 5), .002) for k in range(10)]; face(star[::-1], mix(liquid, BLACK, .3))
        face([X(-.004, h), X(.004, h), (x + .03 * s, y - .06 * s, .36 * s), (x + .02 * s, y - .06 * s, .36 * s)], rgb('#c9a56a'), WOOD)
def goblet(x, y, h):
    c = GOLD; prof = [(.165, 0), (.172, .012), (.168, .026), (.13, .046), (.062, .085), (.040, .15), (.036, .24), (.044, .29), (.074, .32), (.076, .345), (.046, .375), (.040, .42), (.085, .47), (.170, .55), (.225, .66), (.250, .80), (.262, .95), (.268, 1.0), (.254, 1.002), (.246, .95), (.232, .80), (.20, .70)]
    lathe(x, y, [(u * h, v * h) for u, v in prof], c, METAL, 32, cap=False); lathe(x, y, [(0, .82 * h), (.234 * h, .821 * h)][::-1], rgb('#6e1024'), GLOSS, 32)
    for k in range(12): # leaves round the bowl
        a = k * pi / 6; t = lambda u, v: (x + (.17 + (v - .55) * .55 + .012) * h * math.cos(a + u), y + (.17 + (v - .55) * .55 + .012) * h * math.sin(a + u), v * h); face([t(0, .53), t(.17, .60), t(0, .73), t(-.17, .60)], mix(c, WHITE, .12), METAL)
    for k in range(6): a = k * pi / 3 + .2; gem(x + .262 * h * math.cos(a), y + .262 * h * math.sin(a), .885 * h, .030 * h, (rgb('#d8243c'), rgb('#2a78e0'))[k % 2], a)
def gem(x, y, z, r, c, out=None): # set in metal, looking outward; lying loose without `out`
    if out is not None: lathe(x, y, [(0, z - r * 1.2), (r * .9, z - r * .5), (r * 1.1, z), (r * .9, z + r * .5), (0, z + r * 1.2)], c, GLOSS, 8); return
    n = 8; g = [(r * .55, r * .78), (r, r * .42), (0, -r * .45)]; P = lambda q, k, o=0: (x + q[0] * math.cos((k + o) * 2 * pi / n), y + q[0] * math.sin((k + o) * 2 * pi / n), z + r * .5 + q[1])
    face([P(g[0], k) for k in range(n)], mix(c, WHITE, .35), GLOSS)
    for k in range(n): face([P(g[1], k, .5), P(g[1], k + 1, .5), P(g[0], k + 1)], mix(c, WHITE, .15 * (k % 3)), GLOSS); face([P(g[1], k, .5), P(g[0], k + 1), P(g[0], k)], mix(c, BLACK, .12 * (k % 3)), GLOSS); face([P(g[2], 0), P(g[1], k + 1, .5), P(g[1], k, .5)], mix(c, BLACK, .35), GLOSS)
def dagger(x, y, turn, s):
    def one():
        L = .74; e = .034; steel = SILVER; out = [(.05, .046), (.36, .050), (.56, .040), (L, 0)] # a blade with a groove
        for k in (1, -1):
            for (u, w), (p, q) in zip(out, out[1:]):
                a, b = [(u, k * w, e - .016), (p, k * q, e - .016)], [(u, k * .014 * (u < L), e), (p, k * .014 * (p < L), e if p < L else e - .012)]; f = [a[0], a[1], b[1], b[0]]; face(f if k < 0 else f[::-1], mix(steel, WHITE if k > 0 else BLACK, .12), METAL)
        face([(.05, -.014, e), (.56, -.014, e), (L, 0, e - .012), (.56, .014, e), (.05, .014, e)], mix(steel, BLACK, .22), METAL)
        for k in range(9): v = (k - 4) * .034; w = .030 - .0018 * abs(k - 4); lathe(.026 + .05 * (v / .14) ** 2, v, [(w * .5, e - .026), (w, e - .010), (w * .8, e + .008), (0, e + .015)], GOLD, METAL, 12)
        for k in range(15): u = -.012 - k * .0165; lathe(u, 0, [(.016, e - .024), (.030 + .004 * math.sin(k * .45), e - .008), (.026, e + .012), (0, e + .021)], rgb('#6b2430') if k % 3 else mix(GOLD, BLACK, .1), WOOD if k % 3 else METAL, 12)
        lathe(-.285, 0, [(.030, e - .030), (.052, e - .008), (.044, e + .016), (.026, e + .024)], GOLD, METAL, 20); gem(-.285, 0, e + .008, .030, rgb('#e0243c'))
        gem(.028, 0, e + .006, .018, rgb('#e0243c'))
    n = len(V); moved(one, (x, y, 0), turn=turn)
    for i in range(n, len(V)): V[i] = (x + (V[i][0] - x) * s, y + (V[i][1] - y) * s, V[i][2] * s)
def die(x, y, a, up, turn): # rounded bone with hollow pips
    bone = rgb('#efe2c4'); b = a * .80; pips = {1: [(0, 0)], 2: [(-.4, -.4), (.4, .4)], 3: [(-.42, -.42), (0, 0), (.42, .42)], 4: [(-.4, -.4), (.4, .4), (-.4, .4), (.4, -.4)], 5: [(-.42, -.42), (.42, .42), (-.42, .42), (.42, -.42), (0, 0)], 6: [(-.4, -.45), (-.4, 0), (-.4, .45), (.4, -.45), (.4, 0), (.4, .45)]}
    def one():
        axes = [((1, 0, 0), (0, 1, 0), (0, 0, 1)), ((0, 1, 0), (0, 0, 1), (1, 0, 0)), ((0, 0, 1), (1, 0, 0), (0, 1, 0))]; f = lambda u, v, w, p: tuple(u[i] * p[0] + v[i] * p[1] + w[i] * p[2] + (a if i == 2 else 0) for i in range(3))
        for i, (u, v, w) in enumerate(axes):
            for s in (1, -1):
                q = [f(u, v, w, (p * b, r * b, s * a)) for p, r in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; face(q[::s], bone, GLOSS); val = up if (i, s) == (0, 1) else 7 - up if i == 0 else [(up + 1) % 6 + 1, (up + 3) % 6 + 1][i - 1]; val = val if val != up or i == 0 else 3
                for pu, pv in pips[val]: q = [f(u, v, w, (pu * a + a * .15 * math.cos(t), pv * a + a * .15 * math.sin(t), s * (a + .0006))) for t in (k * pi / 6 for k in range(12))]; face(q[::s], rgb('#8c1c24'), GLOSS)
        for sx in (1, -1): # the edges and corners
            for sy in (1, -1):
                for (u, v, w) in axes: q = [f(u, v, w, p) for p in ((sx * a, sy * b, -b), (sx * b, sy * a, -b), (sx * b, sy * a, b), (sx * a, sy * b, b))]; face(q[::sx * sy], mix(bone, WHITE, .3), GLOSS)
                for sz in (1, -1): q = [(sx * a, sy * b, a + sz * b), (sx * b, sy * a, a + sz * b), (sx * b, sy * b, a + sz * a)]; face(q[::sx * sy * sz], mix(bone, WHITE, .3), GLOSS)
    moved(one, (x, y, 0), turn=turn)

def props():
    import __main__; __main__.coin = coin # the chest is full of them
    red, blue, green = rgb('#d81830'), rgb('#1f6fe8'), rgb('#1fa868')
    open_book(.5, -4.35, .66, .92, -.16); quill(1.52, -4.12)
    bottle(-.62, -4.02, 1.05, red, label=True); bottle(-.34, -4.32, .8, blue, False); bottle(-.93, -4.36, .75, green, False, True)
    saucer(-1.60, -4.33, .40)
    for x, y, h, r in ((-1.72, -4.3, .52, .085), (-1.5, -4.22, .34, .08), (-1.56, -4.5, .22, .08)): foot(x, y, .024, r * 1.45); candle(x, y, .03, h + .02, r)
    dagger(-.62, -4.92, .22, .95); scroll(1.35, -5.1, .3); goblet(1.95, -3.72, .5)
    coin(1.62, -3.78); coin(1.47, -3.90, 0, .10, SILVER); coin(1.56, -3.83, .026, tilt=.10, way=1)
    chest(-2.15, 3.45, .35); orb(.05, 3.85); book(2.45, 3.6, 0, .8, .58, .15, rgb('#7a2a34'), .2); book(2.42, 3.62, .15, .7, .5, .12, rgb('#2a4a7a'), -.12); skull(2.42, 3.62, .27, .15, -.25)
    book(-1.1, 4.55, 0, .8, .56, .14, rgb('#3a5a3a'), -.3); foot(-1.1, 4.55, .14, .11); candle(-1.1, 4.55, .14, .36, .08); saucer(1.3, 4.6, .24); foot(1.3, 4.6, .024, .12); candle(1.3, 4.6, .02, .58, .09)
    saucer(-.95, 3.35, .30); foot(-.95, 3.35, .024, .16); candle(-.95, 3.35, .03, .48, .11)
    for x, y, c, r in ((-2.36, -.62, red, .06), (2.4, .5, blue, .055), (-2.42, 1.0, green, .06), (2.36, -1.3, red, .05), (.2, -3.62, green, .06), (1.05, -3.70, blue, .045)): gem(x, y, .018, r, c)
    for x, y in ((-2.3, -.75), (2.32, .62), (2.4, .7), (-2.4, 1.14), (2.42, -1.42)): coin(x, y)
    pile(.45, -2.95, 4); coin(.70, -3.10, tilt=0); coin(.62, -2.96, .0, .105, GOLD, .62, .3); coin(.32, -3.25, 0, .10, SILVER); coin(.84, -2.93, 0, .09, COPPER)
    die(1.72, -3.2, .085, 5, .5); die(1.46, -3.42, .085, 3, 1.2)
