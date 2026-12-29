"""Ten more lands for models.py: desert, graveyard, lava, crystal, storm; wind, fort, thorn, worldtree, dragon. A card of 2.04 x 1.48 on which a country grows.
Bodies walk within x +-.82, y +-.55 on ground GROUND high; whatever is tall stands outside of that. y grows away from the player."""
import math
import __main__
from __main__ import face, lathe, block, plate, arch, rgb, mix, rnd, cobble, tuft, mound, lantern, tower, wall, flower, STONES, METAL, PLAIN, STONE, WOOD, ROCK, GLOW, GOLD, OAK, DARK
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

def both(q, c, kind=PLAIN): # a thin thing seen from two sides; the back lies a little apart, or Blender welds the two together
    u, v = ([b - a for a, b in zip(q[0], p)] for p in (q[1], q[2])); n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]; l = math.hypot(*n) or 1
    face(q, c, kind); face([tuple(a - .0016 * b / l for a, b in zip(p, n)) for p in q][::-1], c, kind)
def streamer(x, y, z, l, w, c, wave=0.0, drop=.05, n=9): # a long cloth that the wind holds out to the right
    P = lambda i, s: (x + l * i / n, y + .028 * math.sin(i * 1.1 + wave) * i / n * 2, z - drop * (i / n) ** 2 + .016 * math.sin(i * 1.4 + wave) + s * w * (1 - .62 * i / n) / 2)
    for i in range(n): both([P(i, -1), P(i + 1, -1), P(i + 1, 1), P(i, 1)], mix(c, WHITE, .12 * (i % 2)))
def rock(x, y, z, r, h, c, turn=0.0, n=9): # a crag with a flat, broken head
    wob = lambda i, k: r * (.16 * math.sin(k * 2.3 + turn * 5) + .08 * math.sin(k * 4.1 + i * 1.7)); lathe(x, y, [(r * 1.12, z), (r, z + h * .3), (r * .86, z + h * .34), (r * .8, z + h * .68), (r * .62, z + h * .73), (r * .5, z + h)], c, ROCK, n, turn, True, wob)

def wind():
    grass, pale, way = rgb('#8fb56a'), rgb('#c3d08a'), rgb('#c9b48c')
    def colour(x, y): w = .5 + .5 * math.sin(y * 26 + 2.2 * math.sin(x * 3) + x * 2); lane = math.exp(-((y - .10 * math.sin(x * 3.2)) / .13) ** 2); return mix(mix(grass, pale, .55 * w), way, .8 * lane + .08 * rnd.random())
    z = ground(colour, rgb('#6f7a5a')); stone = rgb('#a3a79c')
    for x, y, r, h in ((-.86, .60, .16, .62), (-.62, .64, .13, .40), (-.95, .36, .09, .34), (.86, .60, .17, .70), (.60, .65, .12, .36), (.96, .34, .09, .30), (-.40, .67, .08, .16), (.42, .68, .07, .13)): # the two sides of the pass
        c = mix(stone, rgb('#7f8b86'), rnd.random() * .7); rock(x, y, z(x, y) - .03, r, h, c, x * 7); lathe(x, y, [(r * .56, z(x, y) - .03 + h), (r * .3, z(x, y) - .01 + h), (0, z(x, y) + h)], mix(grass, rgb('#5d8a4c'), .5), PLAIN, 9)
    a, b = (-.84, .56, .60), (.84, .56, .68) # a line of small flags from cliff to cliff
    line = [tuple(u + (v - u) * t - (.20 * math.sin(pi * t) if k == 2 else 0) for k, (u, v) in enumerate(zip(a, b))) for t in (i / 16 for i in range(17))]; tube(line, [.0045] * 17, OAK, 5)
    for i, p in enumerate(line[1:-1]): h = ('#d9534a', '#f2c14e', '#3fa8a0', '#f4efe2', '#5b7fd0')[i % 5]; both([(p[0], p[1], p[2]), (p[0] + .062, p[1] - .012, p[2] - .012), (p[0] + .085, p[1] - .03, p[2] - .052), (p[0] + .026, p[1] - .012, p[2] - .062)], rgb(h))
    for x, y, h, c in ((-.24, .62, .74, '#2f9c93'), (.10, .645, .60, '#e0674a'), (-.93, -.34, .46, '#2f9c93'), (.88, -.52, .34, '#f0b942')): # poles with long pennants
        g = z(x, y) - .01; l = min(.50 * h / .6, .98 - x + .1); tube([(x, y, g), (x + .012, y, g + h * .5), (x + .045, y, g + h)], [.014, .012, .009], OAK, 7, WOOD); streamer(x + .042, y, g + h - .045, l, .085, rgb(c), x * 4); streamer(x + .03, y, g + h - .15, l * .6, .05, mix(rgb(c), WHITE, .55), x * 4 + 2); lathe(x + .046, y, [(.012, g + h), (.016, g + h + .012), (0, g + h + .03)], GOLD, PLAIN, 7)
    for x, y in ((-.92, -.62), (.93, -.02), (-.94, .08)): # cairns
        for k in range(4): block(x + .006 * math.sin(k * 3), y, z(x, y) + k * .024, .085 - k * .017, .07 - k * .014, .022, mix(stone, WHITE, .1 * (k % 2)), ROCK, k * .8)
    for i in range(70): # grass that lies in the wind
        x = rnd.choice((-1, 1)) * rnd.uniform(.80, .97) if i % 3 else rnd.uniform(-.95, .95); y = rnd.uniform(-.66, .6) if i % 3 else rnd.choice((-1, 1)) * rnd.uniform(.60, .68); g = z(x, y); h = rnd.uniform(.035, .06); c = mix(grass, rgb('#d8dc9a'), rnd.random())
        for s in (-1, 0, 1): both([(x + s * .010, y - .005, g), (x + s * .010, y + .005, g), (x + s * .010 + h * 1.1, y + s * .008, g + h * .7)], c)
    for i in range(12): x = rnd.uniform(-.95, .95); flower(x, rnd.choice((-.64, -.67, .60)), GROUND, rnd.choice(('#f4f0e6', '#8fa8f0')))

def fort():
    grass, slab = rgb('#8d9a62'), rgb('#b7a88c')
    def colour(x, y): i, j = math.floor(x * 7 + (.5 if math.floor(y * 9) % 2 else 0)), math.floor(y * 9); worn = math.sin(i * 12.9 + j * 78.2) * 43758.5 % 1; return mix(mix(slab, rgb('#978a78'), worn * .55), grass, (.85 if worn > .80 else .10) + .1 * rnd.random())
    z = ground(colour, rgb('#7d705c'), nx=70, ny=50); st = STONES; low = GROUND - .004; __main__.TILE = rgb('#4f6684')
    wall(-.86, .62, -.30, .62, low, .27, .07); wall(.30, .62, .62, .62, low, .27, .07); wall(.62, .62, .80, .62, low, .12, .07) # the wall behind, broken at the right
    for i, h in enumerate((.20, .15, .09)): block(.655 + i * .05, .62, low, .05, .07, h, mix(st, BLACK, .04 * i), STONE, .05 * i)
    tower(-.88, .58, low, .105, .50, .20, 16); tower(.90, .56, low, .10, .24, 0, 16) # one tower stands, of the other only the foot
    for s in (-1, 1): tower(s * .235, .62, low, .072, .38, 0, 14)
    block(0, .635, low, .36, .11, .33, st, STONE); [block((j - 1.5) * .09, .59, low + .33, .05, .03, .04, st, STONE) for j in range(4)] # the gate house
    iron = rgb('#4a4650'); plate(arch(.112, .13), 0, .580, low, 0, mix(st, WHITE, .3), .006); plate(arch(.094, .13), 0, .580, low, 0, DARK, .010)
    for k in range(6): u = (k - 2.5) * .032; h = .13 + math.sqrt(max(0, .094 ** 2 - u * u)); plate([(u - .005, 0), (u + .005, 0), (u + .005, h), (u - .005, h)], 0, .580, low, 0, iron, .018, METAL)
    for e in (.03, .08, .13, .18): w = .094 if e <= .13 else math.sqrt(max(0, .094 ** 2 - (e - .13) ** 2)); plate([(-w, e), (w, e), (w, e + .009), (-w, e + .009)], 0, .580, low, 0, iron, .020, METAL)
    blue = rgb('#4a6fa8') # a torn banner and a flag nobody took down
    plate([(-.045, .02), (-.02, -.02), (0, .03), (.018, -.03), (.045, .01), (.045, .17), (-.045, .17)], -.56, .585, .10, 0, blue, .012); plate([(-.014, .08), (0, .055), (.014, .08), (0, .105)], -.56, .585, .10, 0, GOLD, .015); tube([(-.88, .58, .73), (-.88, .58, .96)], [.007, .005], OAK, 6, WOOD); streamer(-.88, .58, .90, .26, .11, blue, 1)
    for x, y in [(s * .92, v) for s in (-1, 1) for v in (-.36, -.18, 0, .18, .34)]: # stakes that point outward
        s = 1 if x > 0 else -1
        for k in (-1, 1): tube([(x - s * .03, y + k * .035, low), (x + s * .045, y - k * .02, low + .15)], [.013, .002], mix(OAK, rgb('#a67844'), rnd.random()), 6, WOOD)
        block(x + s * .012, y, low + .06, .014, .16, .014, OAK, WOOD)
    for i in range(34): # what fell from the walls
        x, y = (rnd.uniform(.56, .96), rnd.uniform(.44, .56)) if i < 14 else (rnd.uniform(-.96, .96), rnd.uniform(-.69, -.61)) if i < 26 else (rnd.choice((-1, 1)) * rnd.uniform(.86, .96), rnd.uniform(-.62, .5)); q = rnd.uniform(.022, .055); block(x, y, z(x, y) - .006, q * 1.4, q, q * .8, mix(st, rgb('#8a7d6c'), rnd.random()), STONE, rnd.uniform(0, 3))
    tube([(-.80, -.63, .05), (-.52, -.655, .06)], [.030, .034], mix(st, WHITE, .1), 10, STONE); lathe(-.44, -.655, [(.046, GROUND), (.046, GROUND + .02), (.034, GROUND + .03), (.034, GROUND + .10), (.026, GROUND + .12)], mix(st, WHITE, .1), STONE, 12) # a column that lies in two
    for i in range(46): s = rnd.choice((-1, 1)); x, y = (s * rnd.uniform(.84, .97), rnd.uniform(-.66, .5)) if i % 2 else (rnd.uniform(-.9, .9), .54 + .02 * rnd.random()); tuft(x, y, z(x, y) - .002, rnd.uniform(.035, .06), mix(grass, rgb('#5f8f45'), rnd.random()))
    for x, y in ((-.36, .565), (.40, .565)): lantern(x, y, GROUND, .20, 1)

def thorn():
    soil, moss_ = rgb('#5b5140'), rgb('#6c8048'); vine = (rgb('#4c5a34'), rgb('#6a4a44'), rgb('#3f4a34')); bone = rgb('#f0e2c0')
    def colour(x, y): w = .5 + .5 * math.sin(x * 7 + 3 * math.sin(y * 5)); v = abs(math.sin(x * 5 + 2.4 * math.sin(y * 4.2))); return mix(mix(soil, moss_, .85 * w), rgb('#3c3a2c'), .45 * math.exp(-(v / .16) ** 2) + .08 * rnd.random())
    z = ground(colour, rgb('#43382e'), nx=70, ny=50)
    def bramble(points, r, c, thorns=1.6): # a bent stem, thick in the middle, with long thorns all round
        fine = []; m = len(points) - 1; n = 6 * m
        for i in range(n + 1):
            t = i / n * m; k = min(m - 1, int(t)); f = t - k; p = [points[max(0, k - 1)], points[k], points[k + 1], points[min(m, k + 2)]]
            fine.append(tuple(.5 * (2 * p[1][j] + (p[2][j] - p[0][j]) * f + (2 * p[0][j] - 5 * p[1][j] + 4 * p[2][j] - p[3][j]) * f * f + (3 * p[1][j] - p[0][j] - 3 * p[2][j] + p[3][j]) * f ** 3) for j in range(3)))
        size = [r * (1 - .75 * abs(i / n - .3) ** 1.3) for i in range(n + 1)]; tube(fine, size, c, 8, WOOD)
        for i in range(1, n, 1):
            p, q = fine[i], fine[i + 1]; d = [v - u for u, v in zip(p, q)]; a = i * 2.4; o = [math.cos(a), .8 * math.sin(a), .9 * math.sin(a + 1)]; dot = sum(u * v for u, v in zip(o, d)) / (sum(v * v for v in d) or 1); o = [u - dot * v for u, v in zip(o, d)]; l = math.hypot(*o) or 1; o = [u / l for u in o]; s = size[i]; e = tuple(p[j] + o[j] * (s + thorns * r ** .5 * .16) + d[j] * .5 for j in range(3))
            if e[2] > .03: tube([tuple(p[j] + o[j] * s * .7 for j in range(3)), e], [s * .42, .0012], mix(bone, c, .15), 5)
    bramble([(-.96, .30, .0), (-.90, .56, .36), (-.52, .64, .62), (-.10, .62, .50), (.10, .60, .20), (.26, .64, .02)], .052, vine[0])
    bramble([(.96, .22, .0), (.93, .54, .30), (.62, .66, .56), (.20, .64, .64), (-.18, .66, .40), (-.40, .66, .02)], .046, vine[1])
    bramble([(-.70, .66, .0), (-.55, .60, .24), (-.22, .66, .33), (.14, .68, .24), (.44, .64, .34), (.74, .66, .02)], .034, vine[2])
    for s in (-1, 1): bramble([(s * .93, -.66, .0), (s * .97, -.44, .17), (s * .90, -.22, .20), (s * .95, .0, .10), (s * .92, .14, .0)], .026, vine[s > 0]); bramble([(s * .30, -.68, .0), (s * .48, -.65, .07), (s * .68, -.67, .08), (s * .90, -.64, .0)], .015, vine[2], 1.1)
    def rose(x, y, h, r, c):
        for k in range(3):
            n = 6 - k; q = r * (1 - .28 * k)
            for i in range(n): a = 2 * pi * i / n + k * .6; w = 1.25 * pi / n; P = lambda b, e, v: (x + q * e * math.cos(b), y + q * e * math.sin(b) * .9, h + v * r); both([P(a, .1, 0), P(a - w, .85, .30 + .22 * k), P(a, 1.08, .42 + .25 * k), P(a + w, .85, .30 + .22 * k)], mix(c, WHITE, .10 * k + .06 * (i % 2)))
        mound(x, y, h + r * .3, r * .34, mix(c, BLACK, .3))
    red = rgb('#c92a3e')
    for x, y, h, r in ((-.52, .575, .64, .062), (-.80, .53, .43, .050), (.60, .60, .585, .064), (.20, .57, .665, .050), (.86, .49, .27, .046), (-.12, .56, .52, .046), (.44, .58, .37, .040), (-.93, -.36, .20, .042), (.92, -.24, .215, .044), (-.60, -.66, .09, .034), (.56, -.66, .09, .034)): rose(x, y, h, r, mix(red, rgb('#e8506a'), rnd.random() * .5))
    for i in range(70): # leaves
        x = rnd.choice((-1, 1)) * rnd.uniform(.84, .97) if i % 2 else rnd.uniform(-.95, .95); y = rnd.uniform(-.66, .6) if i % 2 else rnd.uniform(.60, .69); h = z(x, y) + rnd.uniform(.0, .05); a = rnd.uniform(0, 6.3); l = rnd.uniform(.03, .05); ca, sa = math.cos(a) * l, math.sin(a) * l; both([(x, y, h), (x + ca * .5 - sa * .35, y + sa * .5 + ca * .35, h + l * .5), (x + ca, y + sa, h + l * .35), (x + ca * .5 + sa * .35, y + sa * .5 - ca * .35, h + l * .5)], mix(rgb('#4f7a3a'), rgb('#93a850'), rnd.random()))
    lathe(-.06, -.655, [(.070, GROUND), (.066, GROUND + .012), (.022, GROUND + .020), (.020, GROUND + .034), (0, GROUND + .038)], rgb('#8d5a3c'), WOOD, 16); steel = rgb('#c4c8d2') # a shield and a sword that nobody fetched
    tube([(.13, -.60, .038), (.135, -.62, .19)], [.013, .010], steel, 4, METAL); block(.135, -.622, .185, .075, .016, .013, GOLD, METAL); tube([(.135, -.622, .198), (.137, -.625, .245)], [.008, .008], OAK, 6, WOOD); mound(.137, -.625, .24, .013, GOLD)

def worldtree():
    grass, gold = rgb('#86b556'), rgb('#e9cf6a')
    def colour(x, y): d = math.hypot(x, (y - .62) * 1.1); ring = max(0, math.sin(d * 15)) ** 3; return mix(mix(grass, rgb('#5f9648'), .5 + .5 * math.sin(x * 5 + 2 * math.sin(y * 6))), gold, .38 * ring + .10 * rnd.random() + .5 * math.exp(-(d / .28) ** 2))
    z = ground(colour, rgb('#6b5233'), nx=70, ny=50); bark, light_ = rgb('#8a6440'), rgb('#ffe27a'); X, Y = 0, .60
    for k in range(9): a = k * 2 * pi / 9; tube([(X + .13 * math.cos(a), Y + .05 * math.sin(a), .0), (X + .105 * math.cos(a + .25), Y + .045 * math.sin(a + .25), .22), (X + .075 * math.cos(a + .55), Y + .04 * math.sin(a + .55), .44), (X + .10 * math.cos(a + .9), Y + .05 * math.sin(a + .9), .66)], [.062, .050, .042, .030], mix(bark, rgb('#6a4a34') if k % 2 else rgb('#a98050'), .4), 8, WOOD) # a trunk of many strands
    roots = (((-.10, .56), (-.34, .60), (-.62, .58), (-.88, .50), (-.95, .22), (-.93, -.10)), ((.10, .56), (.36, .61), (.64, .58), (.89, .48), (.95, .16), (.92, -.16)), ((-.12, .62), (-.40, .67), (-.72, .67), (-.95, .60)), ((.12, .62), (.42, .67), (.74, .67), (.95, .58)))
    for q, r in zip(roots, (.055, .055, .040, .040)): n = len(q); tube([(x, y, z(x, y) + r * (.9 if i % 2 == 0 else .35) * (1 - i / n)) for i, (x, y) in enumerate(q)], [r * (1 - .82 * i / (n - 1)) for i in range(n)], mix(bark, rgb('#5f8f45'), .22), 8, WOOD)
    for a, l, h in ((.15, .50, .80), (2.95, .52, .78), (.75, .34, .98), (2.35, .34, 1.0), (1.55, .10, 1.06)): tube([(X, Y, .56), (X + l * .45 * math.cos(a), Y - .02, .56 + (h - .56) * .62), (X + l * math.cos(a), Y - .03, h)], [.05, .034, .016], bark, 7, WOOD)
    leaf = (rgb('#4f8f3e'), rgb('#7fb84a'), rgb('#b9cf52'), rgb('#eccb55')) # the crown: clouds of leaves, gold above
    def cloud(x, y, h, r, c): wob = lambda i, k: r * .13 * math.sin(k * 2.7 + i * 1.9 + x * 9); lathe(x, y, [(r * .30, h - r * .42), (r * .82, h - r * .30), (r, h), (r * .80, h + r * .38), (r * .42, h + r * .60), (0, h + r * .68)], c, ROCK, 11, x * 5, False, wob); face([(x + r * .30 * math.cos(-a), y + r * .30 * math.sin(-a), h - r * .42) for a in (i * 2 * pi / 11 for i in range(11))], mix(c, BLACK, .35))
    for x, y, h, r, c in ((-.50, .57, .80, .17, 0), (.49, .57, .82, .17, 0), (-.27, .52, .84, .17, 1), (.26, .52, .85, .17, 1), (0, .50, .86, .17, 1), (-.62, .62, .88, .13, 1), (.61, .62, .90, .13, 1), (-.40, .60, .97, .17, 1), (.39, .60, .98, .17, 2), (-.15, .56, 1.02, .18, 2), (.15, .56, 1.03, .18, 2), (0, .60, 1.15, .17, 3), (-.27, .62, 1.10, .12, 3), (.27, .62, 1.11, .12, 3)): cloud(x, y, h, r, mix(leaf[c], leaf[min(3, c + 1)], rnd.random() * .5))
    for i in range(26): a, b = rnd.uniform(-.62, .62), rnd.uniform(0, 1); mound(a, .43 + .10 * abs(a), .80 + .20 * b * (1 - abs(a)), .012, light_, ) if i % 2 else lathe(a, .42 + .10 * abs(a), [(0, .70), (.012, .715), (0, .735)], light_, GLOW, 6) # fruit of light
    plate(arch(.062, .11, sharp=.6), X, .492, GROUND - .004, 0, mix(bark, WHITE, .25), .010); plate(arch(.046, .10, sharp=.6), X, .490, GROUND - .004, 0, light_, .014, GLOW) # the door in its foot
    for x, h, s in ((-.035, .30, 1), (.03, .36, -1), (-.01, .45, 1)): plate([(-.006, 0), (.006, 0), (.006, .025), (.020 * s, .042), (.006, .036), (.006, .062), (-.006, .062)], x, .502 + (h - .3) * .18, h, 0, light_, .006, GLOW) # runes
    pool(-.42, .59, z(-.42, .59) + .004, .15, .06, rgb('#6fdce8'), rgb('#b9b29a'), 18, GLOW); pool(.42, .59, z(.42, .59) + .004, .13, .055, rgb('#6fdce8'), rgb('#b9b29a'), 18, GLOW)
    st = rgb('#d8d2c0')
    for x, y, h in ((-.93, -.40, .20), (-.93, -.60, .11), (.93, -.42, .16), (.93, -.61, .22)): lathe(x, y, [(.040, GROUND - .004), (.040, GROUND + .014), (.027, GROUND + .022), (.025, GROUND + h), (.034, GROUND + h + .012), (.034, GROUND + h + .024)], st, STONE, 12); mound(x + .01, y, GROUND + h + .012, .022, rgb('#6f9a4a')) # an old temple stood here
    for i in range(44): s = rnd.choice((-1, 1)); x, y = (s * rnd.uniform(.84, .97), rnd.uniform(-.66, .3)) if i % 2 else (rnd.uniform(-.9, .9), rnd.uniform(-.69, -.62)); (tuft(x, y, z(x, y) - .002, rnd.uniform(.04, .065), mix(grass, rgb('#c8d86a'), rnd.random())) if i % 3 else flower(x, y, z(x, y), rnd.choice(('#fff6d8', '#ffd45a', '#f4a8c0'))))

def dragon():
    ash, dark = rgb('#5c4c4c'), rgb('#3a2e34'); ember = rgb('#ff8a2a')
    def crack(x, y): return abs(math.sin(x * 4.3 + 2.1 * math.sin(y * 3.7 + 1))) + abs(.5 * math.sin(y * 9 + x * 3))
    def colour(x, y): w = .5 + .5 * math.sin(x * 9 + 3 * math.sin(y * 7)); return mix(mix(ash, dark, .8 * w), rgb('#c2512a'), .75 * math.exp(-(crack(x, y) / .16) ** 2) + .10 * rnd.random())
    z = ground(colour, rgb('#2c2228'), nx=58, ny=42); wood = (rgb('#4a3630'), rgb('#6a4c3a'), rgb('#33282a')); bone = rgb('#eaddbd')
    def edge(t): # a point of the ring of the nest, t from 0 to 1 all round
        a = 2 * pi * t; c, s = math.cos(a), math.sin(a); return (.915 * (abs(c) ** .45) * (1 if c > 0 else -1), .635 * (abs(s) ** .45) * (1 if s > 0 else -1))
    for i in range(96): # branches laid round and round, high behind, low in front
        t = i / 96 + rnd.uniform(-.01, .01); l = rnd.uniform(.05, .085); a, b = edge(t - l / 2), edge(t + l / 2); m = edge(t); back = smooth(-.15, .62, m[1]); lay = rnd.random(); h = .040 + lay * (.045 + .17 * back); j = lambda v, k: max(-k, min(k, v + rnd.uniform(-.025, .025))); r = rnd.uniform(.012, .025) * (1 + .4 * back)
        tube([(j(a[0], .975), j(a[1], .70), h + rnd.uniform(-.02, .035)), (j(m[0], .955), j(m[1], .68), h + .012), (j(b[0], .975), j(b[1], .70), h + rnd.uniform(-.02, .05))], [r * .8, r, r * .3], mix(wood[i % 3], BLACK, .2 * rnd.random()), 5, WOOD)
    for i in range(16): t = i / 16 * .5 + .01; x, y = edge(t); tube([(x, y, .10), (x * 1.01, y + .02, .26 + .08 * rnd.random()), (min(.98, max(-.98, x * 1.06)), min(.71, y + .05), .36 + .10 * rnd.random())], [.017, .012, .002], wood[i % 3], 6, WOOD) # some stick out
    for i in range(80): a = rnd.uniform(0, 2 * pi); q = math.sqrt(rnd.random()); x, y = .40 * q * math.cos(a), .565 + .11 * q * math.sin(a); lathe(x, y, [(.020, .034 + .10 * (1 - q)), (.020, .042 + .10 * (1 - q)), (0, .043 + .10 * (1 - q))], mix(GOLD, rgb('#ffe08a'), rnd.random() * .7), METAL, 6) # gold under the eggs
    lathe(0, .575, [(.42, .030), (.30, .075), (.14, .115), (0, .125)], rgb('#b98a34'), PLAIN, 22, wob=lambda i, k: (.42, .30, .14, 0)[i] * (1 / math.hypot(1, 2.4 * math.sin(2 * pi * k / 22)) - 1) + .012 * math.sin(k * 1.7) * (i < 2))
    for x, c in ((-.33, '#d23a4a'), (.36, '#3fb8c8'), (.16, '#7ad06a')): lathe(x, .48, [(0, .055), (.017, .070), (0, .088)], rgb(c), GLOW, 6)
    def egg(x, y, r, h, c, lean, lit):
        ring = [(r * math.sin(pi * t) ** .8 * (1.06 - .30 * t), h + r * 2.7 * t) for t in (i / 11 for i in range(1, 11))]; n = 16; at = lambda i, k: (x + lean * (ring[i][1] - h) + ring[i][0] * math.cos(2 * pi * k / n), y + ring[i][0] * math.sin(2 * pi * k / n), ring[i][1])
        for i in range(9):
            for k in range(n):
                hot = lit and abs((k + (i % 2) * .8 + 1.2 * math.sin(i * 2)) % n - 12) < .9 and 2 < i; q = [at(i, k), at(i, k + 1), at(i + 1, k + 1), at(i + 1, k)]
                if hot: face(q, rgb('#ffd45a'), GLOW)
                else: s = tuple(sum(p[j] for p in q) / 4 for j in range(3)); d = (s[0] - x - lean * (s[2] - h), s[1] - y); l = math.hypot(*d) or 1; o = (s[0] + d[0] / l * r * .10, s[1] + d[1] / l * r * .10, s[2] - r * .05); m = mix(c, WHITE, .16 * ((i + k) % 2)); [face([q[j], q[(j + 1) % 4], o], mix(m, BLACK, .10 * (j == 0))) for j in range(4)] # scales
        face([at(9, k) for k in range(n)], mix(c, WHITE, .2))
    egg(0, .60, .130, .10, rgb('#b8402c'), 0, True); egg(-.24, .575, .100, .07, rgb('#8a3a5a'), -.12, False); egg(.24, .58, .105, .07, rgb('#c8742c'), .14, True)
    for s in (-1, 1): # ribs of an old meal
        for k in range(4): y = -.44 + k * .13; tube([(s * .955, y, .03), (s * 1.0, y, .13), (s * .955, y + .012, .23), (s * .875, y + .02, .275 - .02 * k)], [.015, .014, .010, .003], bone, 7)
        tube([(s * .955, -.50, .045), (s * .965, -.20, .05), (s * .955, .02, .045)], [.017, .020, .012], mix(bone, BLACK, .1), 7)
    x, y = -.50, -.655; mound(x, y, GROUND + .01, .048, bone); block(x + .06, y - .005, GROUND + .004, .07, .05, .035, bone, PLAIN, 0, .8); [tube([(x - .02, y + s * .025, .085), (x - .07, y + s * .045, .12), (x - .11, y + s * .04, .16)], [.013, .009, .002], bone, 6) for s in (-1, 1)]; mound(x + .018, y - .036, GROUND + .032, .012, DARK) # the skull of a smaller one
    for x, y, r in ((.62, -.655, .035), (.72, -.66, .022), (.18, -.67, .025), (-.16, -.665, .018), (-.90, .40, .03), (.90, .40, .03)): lathe(x, y, [(r, z(x, y)), (r * .8, z(x, y) + r * .5), (0, z(x, y) + r * .8)], mix(ember, rgb('#ffd45a'), rnd.random()), GLOW, 7); [cobble(x + r * 1.2 * math.cos(a), y + r * 1.0 * math.sin(a), z(x, y) - .006, r * .5, .03, dark) for a in (k * 1.05 for k in range(6))] # embers
