"""Five more lands for models.py: desert, graveyard, lava, crystal, storm. A card of 2.04 x 1.48 on which a country grows.
Bodies walk within x +-.82, y +-.55 on ground GROUND high; whatever is tall stands outside of that. y grows away from the player."""
import math
from __main__ import face, lathe, block, plate, arch, rgb, mix, rnd, cobble, tuft, mound, lantern, PLAIN, STONE, WOOD, ROCK, GLOW, GOLD, OAK, DARK
pi = math.pi; GROUND = .034; WHITE = (1, 1, 1); BLACK = (0, 0, 0)
smooth = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(max(0, min(1, (v - a) / (b - a))))
hills = lambda x, y: .05 * smooth(.56, .72, y) * (1 + .5 * math.sin(x * 5)) + .03 * smooth(.84, 1.0, abs(x)) * smooth(-.2, .5, y)
def ground(color, side, rise=hills, nx=50, ny=36, kind=PLAIN):
    block(0, 0, 0, 2.04, 1.48, .010, rgb('#efe2c0'), PLAIN); block(0, 0, .010, 2.015, 1.455, .006, GOLD, PLAIN); block(0, 0, .016, 1.99, 1.43, .012, side, PLAIN)
    X = lambda i: -.995 + 1.99 * i / nx; Y = lambda j: -.715 + 1.43 * j / ny; Z = lambda i, j: GROUND - .006 * (i in (0, nx) or j in (0, ny)) + rise(X(i), Y(j)) + .0022 * math.sin(i * 1.7 + j * 2.3)
    for i in range(nx):
        for j in range(ny): face([(X(a), Y(b), Z(a, b)) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))], color((X(i) + X(i + 1)) / 2, (Y(j) + Y(j + 1)) / 2), kind)
    for i in range(nx):
        for j, s in ((0, 1), (ny, -1)): q = [(X(i), Y(j), .028), (X(i + 1), Y(j), .028), (X(i + 1), Y(j), Z(i + 1, j)), (X(i), Y(j), Z(i, j))]; face(q[::s], side)
    for j in range(ny):
        for i, s in ((0, -1), (nx, 1)): q = [(X(i), Y(j), .028), (X(i), Y(j + 1), .028), (X(i), Y(j + 1), Z(i, j + 1)), (X(i), Y(j), Z(i, j))]; face(q[::s], side)
    return lambda x, y: GROUND + rise(x, y)
def tube(points, radii, c, n=7, kind=PLAIN): # a bent limb through points
    rings = []
    for i, p in enumerate(points):
        a, b = points[max(0, i - 1)], points[min(len(points) - 1, i + 1)]; d = [v - u for u, v in zip(a, b)]; l = math.hypot(*d) or 1; d = [v / l for v in d]
        u = (1, 0, 0) if abs(d[0]) < .8 else (0, 1, 0); s = [d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0]]; l = math.hypot(*s); s = [v / l for v in s]; t = [d[1] * s[2] - d[2] * s[1], d[2] * s[0] - d[0] * s[2], d[0] * s[1] - d[1] * s[0]]
        rings.append([tuple(p[k] + radii[i] * (math.cos(w) * s[k] + math.sin(w) * t[k]) for k in range(3)) for w in (2 * pi * k / n for k in range(n))])
    for a, b in zip(rings, rings[1:]):
        for k in range(n): j = (k + 1) % n; face([a[k], a[j], b[j], b[k]], c, kind)
    face(rings[-1], c, kind)
def pool(x, y, z, rx, ry, c, rim, n=20, kind=PLAIN):
    r = [1 + .12 * math.sin(k * 1.9) for k in range(n)]; P = lambda k, s, h: (x + rx * s * r[k % n] * math.cos(2 * pi * k / n), y + ry * s * r[k % n] * math.sin(2 * pi * k / n), z + h)
    face([P(k, 1, .004) for k in range(n)], c, kind)
    for k in range(n): face([P(k, 1.16, 0), P(k + 1, 1.16, 0), P(k + 1, 1.02, .012), P(k, 1.02, .012)], rim, ROCK); face([P(k, 1.02, .012), P(k + 1, 1.02, .012), P(k + 1, .97, .004), P(k, .97, .004)], mix(rim, BLACK, .2))
def deadtree(x, y, z, h, c, lean=.1):
    top = (x + lean * h, y, z + h); tube([(x, y, z), (x + lean * h * .3, y + .01, z + h * .35), (x + lean * h * .2, y, z + h * .65), top], [h * .085, h * .06, h * .045, h * .012], c, 7, WOOD)
    for k, (t, a, l) in enumerate(((.42, .3, .42), (.55, 2.7, .46), (.7, -.4, .34), (.78, 3.4, .28))):
        p = (x + lean * h * .25, y, z + h * t); q = (p[0] + l * h * math.cos(a), p[1] + .06 * h * math.sin(a * 3), p[2] + l * h * .55); m = tuple((u + v) / 2 for u, v in zip(p, q)); m = (m[0], m[1], m[2] - .03 * h); tube([p, m, q], [h * .035, h * .025, h * .007], c, 5, WOOD)
        tube([m, (m[0] + l * h * .2 * math.cos(a), m[1], m[2] + l * h * .42)], [h * .02, h * .005], c, 5, WOOD)

def desert():
    sand, dusk = rgb('#f0cd84'), rgb('#d59a52')
    def colour(x, y): w = .5 + .5 * math.sin((y + .12 * math.sin(x * 4)) * 34 + math.sin(x * 9)); return mix(mix(sand, dusk, .12 + .32 * w), rgb('#fbe6b0'), .3 * rnd.random())
    z = ground(colour, rgb('#b98046'))
    for x, y, r, k in ((-.15, .64, .34, .32), (.45, .66, .28, .30), (.93, .28, .13, .4), (-.94, -.1, .11, .4)): lathe(x, y, [(r, .03), (r * .8, .03 + r * k * .45), (r * .5, .03 + r * k * .80), (r * .2, .03 + r * k * .96), (0, .03 + r * k)], mix(sand, dusk, .3), PLAIN, 18, wob=lambda i, k: (.02 if i < 2 else 0) * math.sin(k * 1.3))
    for k in range(7): block(-.62, .52, .04 + k * .062, .56 - k * .075, .38 - k * .05, .064, mix(rgb('#e2b46c'), rgb('#c98a48'), k % 2 * .5), STONE) # a stepped pyramid
    block(-.62, .52, .474, .05, .035, .05, GOLD, PLAIN, taper=.2); plate(arch(.035, .06), -.62, .325, .04, 0, DARK, .012); [plate([(-.012, 0), (.012, 0), (0, .03)], -.62 + s * .09, .325, .06, 0, GOLD, .012) for s in (-1, 1)]
    def cactus(x, y, h, c=rgb('#5d9a4e')):
        g = z(x, y); ribs = lambda i, k: .006 * (k % 2); lathe(x, y, [(h * .13, g), (h * .15, g + h * .5), (h * .13, g + h * .88), (h * .06, g + h)], c, PLAIN, 12, wob=ribs)
        for s, a in ((1, .45), (-1, .3)): tube([(x, y, g + h * a), (x + s * h * .27, y, g + h * (a + .02)), (x + s * h * .30, y, g + h * (a + .34))], [h * .07, h * .08, h * .05], c, 8)
        lathe(x, y, [(.018, g + h), (.026, g + h + .012), (0, g + h + .016)], rgb('#f0679a'), PLAIN, 6)
    cactus(.62, .60, .34); cactus(.90, -.40, .24); cactus(-.90, -.58, .17)
    pool(.80, .42, z(.7, .42), .13, .10, rgb('#3fc6c0'), rgb('#cfa060'))
    for a, h in ((.3, .44), (-.35, .34)): # palms that lean over the water
        x, y, g = .90, .52, z(.9, .52); t = (x - math.sin(a) * h * .5, y - .03, g + h); tube([(x, y, g), (x - math.sin(a) * h * .16, y, g + h * .5), t], [.020, .016, .012], rgb('#9a6a3c'), 7, WOOD)
        for k in range(7):
            b = k * 2 * pi / 7; m = (t[0] + .09 * math.cos(b), t[1] + .09 * math.sin(b), t[2] + .035); e = (t[0] + .18 * math.cos(b), t[1] + .18 * math.sin(b), t[2] - .03); s = (.026 * math.sin(b), -.026 * math.cos(b)); g_ = mix(rgb('#5fae4c'), rgb('#96cc58'), k % 2)
            for q in ([t, (m[0] + s[0], m[1] + s[1], m[2]), e, (m[0] - s[0], m[1] - s[1], m[2])],): face(q, g_); face(q[::-1], g_)
    sk = rgb('#f3ead2'); mound(-.40, -.62, GROUND - .005, .045, sk); [tube([(-.40 + s * .03, -.62, .06), (-.40 + s * .085, -.62, .075), (-.40 + s * .10, -.63, .12)], [.013, .010, .003], sk, 6) for s in (-1, 1)]; [mound(-.40 + s * .017, -.655, .042, .011, DARK) for s in (-1, 1)] # a skull with horns
    for x, y, r in ((.3, -.63, .05), (.38, -.60, .03), (-.95, .3, .06), (.05, .60, .04)): mound(x, y, z(x, y) - .006, r, rgb('#c08a52'))
    for i in range(12): tuft(rnd.choice((-1, 1)) * rnd.uniform(.86, .96), rnd.uniform(-.6, .5), GROUND, .05, rgb('#b9a24e'))

def graveyard():
    soil, moss_ = rgb('#5a5a4c'), rgb('#66784c')
    def colour(x, y): w = math.sin(x * 6 + y * 3) * math.sin(y * 7 - x * 2); lane = math.exp(-((x + .10 * math.sin(y * 4)) / .16) ** 2); return mix(mix(soil, moss_, .5 + .5 * w), rgb('#8d8474'), .75 * lane + .1 * rnd.random())
    z = ground(colour, rgb('#3c3a3c')); st = rgb('#a9a6b0')
    def grave(x, y, k, lean, turn, s=1.0):
        g = z(x, y) - .01; c = mix(st, rgb('#7f8a7c'), rnd.random() * .6); w, h = .055 * s, .13 * s
        if k == 0: plate(arch(w, h), x, y, g, turn, c, .036 * s, PLAIN); plate(arch(w * .72, h * .92), x, y, g + .012, turn, mix(c, BLACK, .22), .039 * s)
        elif k == 1: block(x, y, g, .034 * s, .032 * s, .23 * s, c, PLAIN, turn); block(x, y, g + .13 * s, .13 * s, .032 * s, .034 * s, c, PLAIN, turn); block(x, y, g, .10 * s, .07 * s, .03, mix(c, BLACK, .15), STONE, turn)
        else: block(x, y, g, .09 * s, .08 * s, .05 * s, mix(c, BLACK, .12), STONE, turn); block(x, y, g + .05 * s, .06 * s, .055 * s, .21 * s, c, PLAIN, turn, taper=.55); block(x, y, g + .26 * s, .034 * s, .032 * s, .03 * s, c, PLAIN, turn, taper=.05)
        block(x, y - .085 * s, g + .004, .10 * s, .13 * s, .014, rgb('#4b4238'), ROCK, turn)
    for i, (x, y, k) in enumerate(((-.50, .60, 0), (-.27, .63, 1), (.62, .62, 2), (.88, .60, 0), (-.93, .30, 1), (-.92, .03, 0), (.93, .32, 0), (.93, .05, 1), (-.93, -.28, 2), (.92, -.28, 0), (-.72, -.62, 0), (.60, -.64, 0), (-.30, -.66, 0))): grave(x, y, k, 0, rnd.uniform(-.25, .25), .82 if y < -.5 else 1.1)
    x, y, g = .22, .58, z(.22, .6) - .02 # the crypt
    block(x, y, g, .44, .28, .035, mix(st, BLACK, .2), STONE); block(x, y + .01, g + .035, .36, .22, .24, mix(st, BLACK, .08), STONE); [lathe(x + s * .165, y - .12, [(.024, g + .035), (.018, g + .05), (.017, g + .25), (.026, g + .27)], st, PLAIN, 10) for s in (-1, 1)]; block(x, y - .01, g + .275, .43, .29, .03, st, PLAIN)
    face([(x - .215, y - .155, g + .305), (x + .215, y - .155, g + .305), (x, y - .155, g + .42)], st); face([(x + .215, y + .135, g + .305), (x - .215, y + .135, g + .305), (x, y + .135, g + .42)], st)
    for s in (-1, 1): q = [(x + s * .225, y - .165, g + .30), (x + s * .225, y + .145, g + .30), (x, y + .145, g + .435), (x, y - .165, g + .435)]; face(q if s > 0 else q[::-1], rgb('#5b5f78'), STONE, [(0, 0), (.3, 0), (.3, .25), (0, .25)])
    plate(arch(.055, .12), x, y - .10, g + .035, 0, rgb('#77ffb0'), .004, GLOW); plate([(-.004, 0), (.004, 0), (.004, .17), (-.004, .17)], x, y - .10, g + .035, 0, DARK, .010); [plate([(-.004, 0), (.004, 0), (.004, .14), (-.004, .14)], x + s * .03, y - .10, g + .035, 0, DARK, .010) for s in (-1, 1)]; mound(x, y - .16, g + .33, .028, rgb('#efe7d4'))
    deadtree(-.78, .60, z(-.78, .6) - .01, .55, rgb('#5a4650'), .15); deadtree(.95, -.56, GROUND, .30, rgb('#5a4650'), -.2)
    iron = rgb('#3a3644')
    for i in range(27): # the fence behind
        u = -.96 + i * .074
        if abs(u - .22) > .23: block(u, .695, z(u, .69) - .02, .010, .010, .19, iron, PLAIN); block(u, .695, z(u, .69) + .17, .02, .012, .026, iron, PLAIN, taper=.1); i < 26 and [block(u + .037, .695, z(u, .69) + e, .076, .006, .008, iron, PLAIN) for e in (.04, .13)]
    for x, y in ((-.62, -.64), (.88, -.63), (-.45, .52)): # pumpkins with a light in them
        lathe(x, y, [(.02, GROUND), (.042, GROUND + .016), (.044, GROUND + .034), (.024, GROUND + .056), (0, GROUND + .054)], rgb('#e8822c'), PLAIN, 12, wob=lambda i, k: -.004 * (k % 2)); block(x, y, GROUND + .05, .01, .01, .02, OAK, WOOD); [plate([(-.008, 0), (.008, 0), (0, .014)], x + s * .015, y - .036, GROUND + .032, 0, rgb('#ffe27a'), .008, GLOW) for s in (-1, 1)]; plate([(-.02, .008), (-.008, 0), (.008, 0), (.02, .008), (0, .004)], x, y - .036, GROUND + .016, 0, rgb('#ffe27a'), .009, GLOW)
    for i in range(26): s = rnd.choice((-1, 1)); tuft(s * rnd.uniform(.84, .96), rnd.uniform(-.6, .6), GROUND, .05, rgb('#6c7a4a'))

def lava():
    hot = lambda x, y: mix(rgb('#e23c0c'), rgb('#ff9a24'), .5 + .5 * math.sin(x * 7 + 3 * math.sin(y * 5)))
    z = ground(hot, rgb('#3a2226'), kind=GLOW)
    black = lambda: mix(rgb('#4a3a40'), rgb('#6a4c48'), rnd.random())
    for j in range(13): # crusts that swim close together
        for i in range(17):
            x, y = -.94 + i * .118 + (.059 if j % 2 else 0) + rnd.uniform(-.014, .014), -.665 + j * .111 + rnd.uniform(-.014, .014)
            if x > .97: continue
            gap = 0 if abs(math.sin(x * 2.1 + y * 3.4)) > .16 else .022; cobble(x, y, z(x, y) - .012, .079 - gap, .022 + rnd.uniform(-.002, .003), black())
    x, y = -.42, .56; wob = lambda i, k: .025 * math.sin(k * 2.2 + i) * (i < 4) # the mountain
    rings = [(.40, .03), (.31, .13), (.21, .28), (.135, .43), (.10, .52), (.075, .50)]; lathe(x, y, rings, rgb('#5c4246'), ROCK, 18, cap=False, wob=wob); face([(x + .085 * math.cos(a), y + .085 * math.sin(a), .505) for a in (k * pi / 8 for k in range(16))], rgb('#ffd34a'), GLOW)
    for a, w in ((-1.45, .030), (-.55, .020), (-2.4, .017)): # what runs down it
        path = [(.10, .535), (.142, .435), (.222, .285), (.330, .135), (.43, .045)]
        for k, ((r, h), (q, e)) in enumerate(zip(path, path[1:])):
            b, c = a + .08 * math.sin(k * 2), a + .08 * math.sin(k * 2 + 2); P = lambda r, h, a, s: (x + r * math.cos(a) - s * w * (1 + k * .3) * math.sin(a), y + r * math.sin(a) + s * w * (1 + k * .3) * math.cos(a), h + .022); face([P(r, h, b, -1), P(r, h, b, 1), P(q, e, c, 1), P(q, e, c, -1)][::-1], mix(rgb('#ffcf3c'), rgb('#ff5a14'), k / 4), GLOW)
    for cx, cy, n in ((.55, .60, 9), (.93, .45, 6), (.94, -.52, 6), (-.94, -.50, 7), (-.95, .16, 4), (.12, .67, 4)): # pillars of basalt
        for i in range(n): a = i * 2.4; r = .036 * math.sqrt(i); h = .07 + (.27 if cy > .4 else .13) * rnd.random() * (1 - i / n / 1.6); lathe(max(-.96, min(.96, cx + r * math.cos(a) * 1.4)), min(.68, cy + r * math.sin(a)), [(.035, .025), (.033, .03 + h)], mix(rgb('#5a4850'), rgb('#7a5a58'), rnd.random()), ROCK, 6, cap=True)
    for px, py, r in ((.80, .10, .07), (-.80, -.62, .055), (.30, -.655, .05)): pool(px + (.1 if px > 0 else -.08) * (abs(px) > .5), py, GROUND + .010, r, r * .8, rgb('#ffd84a'), rgb('#4a363a'), 14, GLOW)
    deadtree(.74, .60, z(.74, .6), .34, rgb('#2e2226'), .2)

def crystal():
    floor, deep = rgb('#7f7fb8'), rgb('#54508c')
    def colour(x, y): w = .5 + .5 * math.sin(x * 5 + 2 * math.sin(y * 4)) * math.sin(y * 6); return mix(mix(floor, deep, w * .7), rgb('#a8e6f0'), .10 * rnd.random() + .28 * math.exp(-((y - .3 * math.sin(x * 3)) / .10) ** 2))
    z = ground(colour, rgb('#3a3766')); hues = [rgb(h) for h in ('#6fe8f4', '#b48cf8', '#ff8fd8', '#7fb0ff', '#8ff6d0')]
    def gem(x, y, h, r, c, lean, turn): # six sides and a point
        g = z(x, y) - .02; ax = (lean * math.cos(turn), lean * math.sin(turn)); P = lambda k, s, t: (x + ax[0] * h * t + r * s * math.cos(k * pi / 3 + turn), y + ax[1] * h * t + r * s * math.sin(k * pi / 3 + turn), g + h * t)
        for k in range(6):
            t = mix(mix(c, BLACK, .16), WHITE, .16 + .34 * (k % 3) / 2); face([P(k, .8, 0), P(k + 1, .8, 0), P(k + 1, 1, .72), P(k, 1, .72)], t, GLOW); face([P(k, 1, .72), P(k + 1, 1, .72), P(0, 0, 1)], mix(t, WHITE, .35), GLOW)
    def cluster(x, y, h, n, c):
        for i in range(n): a = i * 2.4 + x * 3; d = .045 * math.sqrt(i) * (h / .3 + .3); k = 1 - .62 * i / n; gx, gy = max(-.95, min(.95, x + d * math.cos(a))), max(-.68, min(.67, y + d * math.sin(a))); gem(gx, gy, h * k * rnd.uniform(.85, 1.1), .036 * (h / .3) ** .6 * (.7 + .3 * k), mix(hues[c], hues[(c + 1) % 5], rnd.random() * .5), .10 + .34 * i / n, a)
    cluster(-.58, .60, .56, 11, 0); cluster(.05, .64, .34, 7, 2); cluster(.66, .60, .48, 10, 1); cluster(.93, .22, .26, 6, 3); cluster(-.93, .15, .28, 6, 4); cluster(.92, -.50, .22, 6, 0); cluster(-.92, -.52, .24, 6, 1); cluster(.25, -.66, .10, 4, 2); cluster(-.38, -.66, .09, 4, 3)
    rock = rgb('#5d5a92') # the broken mouth of the cave behind
    for i in range(15): a = pi * i / 14; mound(-.98 * math.cos(a) * .97, .665, .02 + .02 * math.sin(a), rnd.uniform(.055, .085), mix(rock, deep, rnd.random() * .6))
    for s in (-1, 1): tube([(s * .30, .67, .03), (s * .33, .67, .22), (s * .26, .67, .38), (s * .10, .67, .47)], [.075, .062, .055, .035], rock, 8, ROCK)
    pool(.36, .56, z(.36, .56), .12, .08, rgb('#7ff4ff'), rock, 16, GLOW)
    for x, y, h, c in ((-.80, .50, .10, '#7fffe0'), (-.74, .54, .07, '#7fffe0'), (.42, .67, .12, '#ffb0f0'), (.80, -.62, .08, '#7fffe0'), (.74, -.65, .055, '#7fffe0'), (-.70, -.64, .08, '#ffb0f0'), (-.95, -.2, .09, '#7fffe0'), (.95, -.1, .09, '#ffb0f0')): # mushrooms that shine
        g = z(x, y); lathe(x, y, [(.010, g), (.008, g + h * .8)], rgb('#e8e0f4'), PLAIN, 7); lathe(x, y, [(.034 * h / .1, g + h * .74), (.036 * h / .1, g + h * .84), (.022 * h / .1, g + h), (0, g + h * 1.06)], rgb(c), GLOW, 10)
    for i in range(30): s = rnd.choice((-1, 1)); x, y = s * rnd.uniform(.84, .96), rnd.uniform(-.66, .6); cobble(x, y, z(x, y) - .004, rnd.uniform(.014, .03), .02, mix(rock, floor, rnd.random()))

def storm():
    grass, dark = rgb('#6d8a72'), rgb('#445f5e')
    def colour(x, y): w = .5 + .5 * math.sin(x * 9 + y * 5 + 2 * math.sin(y * 3)); ring = math.exp(-((math.hypot(x * .9, y * 1.25) - .46) / .05) ** 2); return mix(mix(grass, dark, .75 * w), rgb('#a9a596'), .45 * ring + .10 * rnd.random())
    z = ground(colour, rgb('#38444c'), nx=70, ny=50); st = rgb('#9aa0ac')
    def menhir(x, y, h, w, turn, rune=True):
        g = z(x, y) - .02; block(x, y, g, w, w * .5, h, mix(st, rgb('#6c7484'), rnd.random() * .6), ROCK, turn, taper=.72)
        if rune: plate([(-.010, .0), (.004, .035), (-.004, .035), (.010, .08), (-.002, .048), (.006, .048)], x + math.sin(turn) * .0, y - w * .22, g + h * .38, turn, rgb('#8fe8ff'), .012, GLOW)
    for x, y, h in ((-.60, .60, .30), (-.36, .64, .36), (.60, .62, .34), (.84, .56, .26), (-.94, .28, .24), (.95, .20, .22), (-.94, -.55, .20), (.93, -.58, .22)): menhir(x, y, h, .10, rnd.uniform(-.3, .3))
    block(-.48, .62, .37, .40, .09, .06, mix(st, BLACK, .1), ROCK, .16) # a stone lies across two others
    x, y, g = .12, .60, z(.12, .6) - .02 # the tower that calls the lightning
    lathe(x, y, [(.17, g), (.15, g + .05), (.115, g + .10), (.105, g + .34), (.125, g + .37), (.125, g + .40)], mix(st, rgb('#5f6474'), .4), STONE, 14)
    for k in range(8): a = k * pi / 4; block(x + .11 * math.cos(a), y + .11 * math.sin(a), g + .40, .045, .03, .04, st, STONE, a + pi / 2)
    copper = rgb('#d98a4a'); lathe(x, y, [(.022, g + .40), (.012, g + .62), (.004, g + .70)], copper, PLAIN, 8); [lathe(x, y, [(.02, g + e), (r, g + e + .008), (.02, g + e + .016)], copper, PLAIN, 14) for e, r in ((.45, .062), (.51, .050), (.57, .038))]; lathe(x, y, [(.0, g + .69), (.026, g + .712), (.026, g + .728), (0, g + .75)], rgb('#bff4ff'), GLOW, 10)
    plate(arch(.034, .07), x, y - .118, g + .03, 0, OAK, .02, WOOD); plate(arch(.016, .04), x, y - .098, g + .22, 0, rgb('#bff4ff'), .012, GLOW)
    for x, y, h in ((-.86, .58, .36), (.93, .42, .26), (-.95, -.12, .24)): # pines bent by the wind
        g = z(x, y) - .01; tube([(x, y, g), (x + .02 * h / .3, y, g + h * .5), (x + .30 * h, y, g + h)], [h * .05, h * .04, h * .01], rgb('#5a463c'), 6, WOOD)
        for k in range(4):
            t = .30 + k * .2; cx, r, cz = x + .30 * h * t * t, h * (.25 - .05 * k), g + h * t; w = [(cx + r * math.cos(a) * (1.35 if math.cos(a) > 0 else .6), y + r * .7 * math.sin(a), cz - .02 * h) for a in (i * pi / 4 for i in range(8))]; tip = (cx + r * .9, y, cz + h * .26); c = mix(rgb('#2f6a58'), rgb('#5b9a72'), k / 4)
            for i in range(8): face([w[i], w[(i + 1) % 8], tip], c)
            face(w[::-1], mix(c, BLACK, .4))
    for i in range(46): s = rnd.choice((-1, 1)); x, y = s * rnd.uniform(.84, .96), rnd.uniform(-.66, .64); tuft(x, y, z(x, y) - .002, rnd.uniform(.05, .08), rgb('#58806a'))
    for x, y, r in ((.45, -.65, .05), (-.55, -.65, .06), (-.48, -.66, .035), (.40, .60, .06)): mound(x, y, z(x, y) - .006, r, st)
