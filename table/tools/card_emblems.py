"""Pictures for the spell and the enchantment cards, drawn by code: a raised emblem on a glowing ground.
A painted picture of the same name in art/cards replaces them.   python card_emblems.py <folder>"""
import math, sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N, S = 384, 3 # size of a picture, drawn this much larger
TRIBE = {'human': ('#14284a', '#5f97dc'), 'elf': ('#0b3b34', '#46c79e'), 'goblin': ('#3a3208', '#c9b93a'), 'dark': ('#221040', '#9a5be0'), 'fire': ('#3b0d08', '#ff7a2a')}
GOLD, STEEL, RED, GREEN, BONE, BLUE, VIOLET, BROWN = '#f0bf4e', '#cdd8e6', '#d8402c', '#5fbf62', '#efe3c4', '#5fb4ff', '#b06cf0', '#8a5a34'
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)
at = lambda x, y: (x * N * S, y * N * S)


class Art:
    def __init__(self): self.parts = []
    def part(self, color, draw, height=1.0):
        m = Image.new('L', (N * S, N * S)); draw(ImageDraw.Draw(m)); self.parts.append((color, m.resize((N, N), Image.LANCZOS), height)); return self
    def poly(self, color, pts, h=1.0): return self.part(color, lambda d: d.polygon([at(*p) for p in pts], fill=255), h)
    def disc(self, color, x, y, r, h=1.0, hole=0, cut=None):
        def go(d):
            d.ellipse([*at(x - r, y - r), *at(x + r, y + r)], fill=255)
            if hole: d.ellipse([*at(x - hole, y - hole), *at(x + hole, y + hole)], fill=0)
            if cut: d.ellipse([*at(cut[0] - cut[2], cut[1] - cut[2]), *at(cut[0] + cut[2], cut[1] + cut[2])], fill=0)
        return self.part(color, go, h)
    def line(self, color, pts, w, h=1.0):
        def go(d):
            d.line([at(*p) for p in pts], fill=255, width=int(w * N * S), joint='curve')
            for x, y in (pts[0], pts[-1]): d.ellipse([*at(x - w / 2, y - w / 2), *at(x + w / 2, y + w / 2)], fill=255)
        return self.part(color, go, h)

    def save(self, file, tribe):
        lo, hi = (rgb(c) for c in TRIBE[tribe]); y, x = np.mgrid[0:N, 0:N] / N - .5; r = np.hypot(x, y); a = np.arctan2(y, x)
        k = np.clip(1 - r * 1.55, 0, 1) ** 1.3; rays = (.5 + .5 * np.cos(a * 14)) ** 3 * np.clip(.62 - r, 0, 1) * .55
        img = lo + (hi - lo) * np.clip(k * .85 + rays, 0, 1)[..., None]
        whole = np.zeros((N, N), 'uint8')
        for _, m, _ in self.parts: whole = np.maximum(whole, np.asarray(m))
        whole = Image.fromarray(whole)
        halo = np.asarray(whole.resize((96, 96)).filter(ImageFilter.GaussianBlur(7)).resize((N, N), Image.BICUBIC), float)[..., None] / 255
        img = img + (hi * .6 + 100) * halo * .55
        shade = np.asarray(whole.filter(ImageFilter.GaussianBlur(7)), float) / 255; img *= (1 - .55 * np.roll(shade, (9, 5), (0, 1)))[..., None]
        edge = np.asarray(whole.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(1)), float)[..., None] / 255
        img = img * (1 - edge) + rgb('#1c0f1c') * edge
        for color, m, h in self.parts:
            f = np.asarray(m, float) / 255
            tall = sum(np.asarray(m.filter(ImageFilter.GaussianBlur(s)), float) / 255 * s for s in (3, 7, 14)) * h
            gy, gx = np.gradient(tall); nz = 1 / np.sqrt(gx * gx + gy * gy + 1); nx, ny = -gx * nz, -gy * nz
            lit = np.clip(nx * -.5 + ny * -.62 + nz * .6, 0, 1); gloss = np.clip(nx * -.36 + ny * -.45 + nz * .82, 0, 1) ** 26
            c = rgb(color) * (.34 + .86 * lit)[..., None] + 255 * .5 * gloss[..., None]
            rim = np.asarray(m.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(1.2)), float)[..., None] / 255
            c = c * (.55 + .45 * rim); img = img * (1 - f[..., None]) + c * f[..., None]
        rnd = np.random.default_rng(len(file)) # specks of light
        for _ in range(26):
            px, py = rnd.uniform(.06, .94, 2); q = np.hypot(x + .5 - px, y + .5 - py); img += (hi * .5 + 120)[None, None] * np.exp(-(q / rnd.uniform(.004, .012)) ** 2)[..., None] * .8
        Image.fromarray(np.clip(img, 0, 255).astype('uint8')).save(file, quality=90)


def shield(a, c, s=1.0, x=.5, y=.5, h=1.0):
    p = [(-.25, -.27), (0, -.33), (.25, -.27), (.25, .02)] + [(.25 * math.cos(t), .02 + .32 * math.sin(t) ** 1.0) for t in np.linspace(.1, math.pi - .1, 14)] + [(-.25, .02)]
    return a.poly(c, [(x + u * s, y + v * s) for u, v in p], h)
def turn(pts, deg, x=.5, y=.5):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg)); return [(x + u * c - v * s, y + u * s + v * c) for u, v in pts]
def arrow(a, deg, x=.5, y=.5, k=1.0, shaft=BROWN, head=STEEL, tail=BONE):
    a.poly(shaft, turn([(-.34 * k, -.013), (.28 * k, -.013), (.28 * k, .013), (-.34 * k, .013)], deg, x, y)); a.poly(head, turn([(.24 * k, -.065 * k), (.4 * k, 0), (.24 * k, .065 * k), (.28 * k, 0)], deg, x, y))
    for s in (1, -1): a.poly(tail, turn([(-.36 * k, 0), (-.4 * k, s * .07 * k), (-.27 * k, s * .07 * k), (-.2 * k, 0)], deg, x, y))
    return a
def sword(a, deg, x=.5, y=.5, k=1.0, blade=STEEL, hilt=GOLD):
    a.poly(blade, turn([(-.1 * k, -.042 * k), (.3 * k, -.042 * k), (.4 * k, 0), (.3 * k, .042 * k), (-.1 * k, .042 * k)], deg, x, y), 1.3); a.poly(hilt, turn([(-.13 * k, -.12 * k), (-.08 * k, -.12 * k), (-.08 * k, .12 * k), (-.13 * k, .12 * k)], deg, x, y))
    a.poly(BROWN, turn([(-.29 * k, -.022 * k), (-.12 * k, -.022 * k), (-.12 * k, .022 * k), (-.29 * k, .022 * k)], deg, x, y)); return a.disc(hilt, *turn([(-.31 * k, 0)], deg, x, y)[0], .04 * k)
def flame(a, x, y, k, colors=('#e8431e', '#ff9a2c', '#ffe58a')):
    base = [(0, -.4), (.07, -.24), (.2, -.12), (.24, .06), (.17, .22), (0, .28), (-.17, .22), (-.24, .06), (-.17, -.06), (-.12, -.2), (-.05, -.13)]
    n = len(base); smooth = []
    for i in range(n):
        p0, p1, p2, p3 = (np.array(base[(i + j - 1) % n]) for j in range(4))
        for t in np.linspace(0, 1, 7)[:-1]: smooth.append(tuple(.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)))
    for c, s, d in zip(colors, (1, .66, .36), (0, .07, .15)): a.poly(c, [(x + u * s * k, y + (v * s + d) * k) for u, v in smooth], .8)
    return a
def leaf(a, x, y, k, deg, c=GREEN):
    p = [(math.cos(t) * .2 * k * 1.0, math.sin(t) * .085 * k * (1 + .4 * math.cos(t))) for t in np.linspace(0, 2 * math.pi, 26)]; a.poly(c, turn(p, deg, x, y)); return a.line('#2f7a45', turn([(-.2 * k, 0), (.15 * k, 0)], deg, x, y), .009)
def star(a, x, y, r, c, n=8, q=.4, h=1.0): return a.poly(c, [(x + (r if i % 2 == 0 else r * q) * math.sin(i * math.pi / n), y - (r if i % 2 == 0 else r * q) * math.cos(i * math.pi / n)) for i in range(2 * n)], h)
def drop(a, x, y, k, c): return a.poly(c, [(x, y - .2 * k)] + [(x + .11 * k * math.cos(t), y + .05 * k + .11 * k * math.sin(t)) for t in np.linspace(-.5, math.pi + .5, 20)], 1.2)
def skull(a, x, y, k):
    a.disc(BONE, x, y - .04 * k, .2 * k, 1.2); a.poly(BONE, [(x - .11 * k, y + .08 * k), (x + .11 * k, y + .08 * k), (x + .095 * k, y + .24 * k), (x - .095 * k, y + .24 * k)])
    for s in (1, -1): a.disc('#2a1626', x + s * .08 * k, y - .01 * k, .055 * k, .4)
    a.poly('#2a1626', [(x, y + .06 * k), (x + .025 * k, y + .115 * k), (x - .025 * k, y + .115 * k)], .4)
    for j in (-1, 0, 1): a.line('#2a1626', [(x + j * .045 * k, y + .17 * k), (x + j * .045 * k, y + .23 * k)], .012 * k, .3)
    return a

def firestorm(a):
    for x, y, k in ((.27, .3, .5), (.74, .24, .42)): a.line('#ff9a2c', [(x + .16, y - .2), (x, y)], .05 * k * 2); a.disc('#5a2a22', x, y, .1 * k * 1.6); a.disc('#ffb43c', x - .01, y + .02, .05 * k * 1.6)
    flame(a, .5, .6, 1.05)
def ward(a): shield(a, GOLD, 1.05); shield(a, '#3f72b8', .88); arrow(a, 205, .56, .44, .92)
def nullify(a): star(a, .5, .47, .36, VIOLET, 6, .5); shield(a, GOLD, .84); shield(a, '#dfe9f6', .69); star(a, .5, .48, .13, '#5f7fe0', 4, .35)
def steady(a): shield(a, STEEL, 1.12); shield(a, '#33507e', .95); a.line(GOLD, [(.5, .24), (.5, .74)], .06); a.line(GOLD, [(.32, .42), (.68, .42)], .06); a.disc(GOLD, .5, .42, .075, 1.3)
def banner(a): a.line(BROWN, [(.28, .14), (.28, .9)], .035); a.disc(GOLD, .28, .13, .04); a.poly(RED, [(.3, .18), (.8, .2), (.68, .36), (.8, .53), (.3, .55)]); star(a, .48, .365, .12, GOLD, 5, .42)
def breath(a): a.poly(RED, [(.5, .8)] + [(.5 + .34 * (16 * math.sin(t) ** 3) / 16, .45 - .34 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 17) for t in np.linspace(math.pi + .01, 3 * math.pi - .01, 60)], 1.2); a.line('#fff0d8', [(.16, .47), (.36, .47), (.44, .32), (.54, .62), (.61, .47), (.84, .47)], .034)
def longshot(a):
    a.poly('#fbf6e4', [(.5 + .38 * math.cos(t), .5 + .22 * math.sin(t) * (1 if math.sin(t) > 0 else 1.05)) for t in np.linspace(0, 2 * math.pi, 40)]); a.disc('#e8a820', .5, .49, .19); a.disc('#1a1220', .5, .49, .095, .5); a.disc('#ffffff', .44, .43, .032)
    a.line(BROWN, [(.1, .42), (.3, .26), (.55, .22), (.88, .3)], .05); a.poly(BROWN, [(.86, .27), (.96, .2), (.92, .36)])
def vines(a): arrow(a, -45, .5, .5, 1.05); [leaf(a, .5 + d * .7 + s * .1, .5 - d * .7 + s * .1, .62, -45 + s * 75) for d, s in ((-.22, 1), (-.08, -1), (.06, 1), (.17, -1))]
def renew(a): [leaf(a, .5 + .17 * math.cos(math.radians(t)), .5 + .17 * math.sin(math.radians(t)), 1.05, t, c) for t, c in zip(range(-90, 270, 60), (GREEN, '#8fd466') * 3)]; drop(a, .5, .49, .95, '#aef4ff')
def boots(a):
    a.poly(BROWN, [(.4, .2), (.63, .2), (.62, .52), (.8, .63), (.84, .76), (.38, .76)]); a.poly(GOLD, [(.38, .18), (.65, .18), (.65, .27), (.38, .27)]); a.poly(GOLD, [(.37, .74), (.86, .74), (.86, .81), (.37, .81)])
    for i in range(4): a.poly('#e9fbf4', [(.44, .36 + i * .05), (.1 + i * .06, .24 + i * .1), (.14 + i * .06, .35 + i * .09), (.44, .45 + i * .045)])
def cloak(a): a.poly('#23394a', [(.5, .12), (.68, .24), (.74, .46), (.86, .86), (.14, .86), (.26, .46), (.32, .24)]); a.poly('#0a141c', [(.5, .22), (.61, .31), (.6, .47), (.5, .56), (.4, .47), (.39, .31)], .4); [a.poly('#8ffbe0', [(.5 + s * .02, .4), (.5 + s * .085, .36), (.5 + s * .07, .41)], .5) for s in (1, -1)]; a.disc(GOLD, .5, .6, .045)
def rage(a):
    for s in (-1, 1): a.line(BROWN, [(.5 - s * .26, .84), (.5 + s * .22, .2)], .045); a.poly(RED if s > 0 else STEEL, [(.5 + s * .14, .16), (.5 + s * .4, .12), (.5 + s * .42, .42), (.5 + s * .25, .34), (.5 + s * .1, .33)], 1.2)
    flame(a, .5, .6, .5)
def flame_(a): flame(a, .56, .42, 1.0); sword(a, -50, .44, .57, .98)
def bomb(a): a.line(BONE, [(.62, .3), (.7, .2), (.8, .22)], .03); star(a, .81, .21, .13, '#ffd24a', 7, .4); a.disc('#3c3340', .46, .57, .29, 1.3); a.poly('#6b5b52', turn([(-.07, -.05), (.07, -.05), (.07, .05), (-.07, .05)], 38, .62, .32)); star(a, .46, .58, .13, RED, 5, .45)
def double(a):
    for x, y, c in ((.36, .44, '#6f8a2a'), (.6, .55, '#a3c43a')):
        [a.poly(c, [(x + s * .13, y - .05), (x + s * .33, y - .15), (x + s * .15, y + .08)]) for s in (1, -1)]; a.disc(c, x, y, .18, 1.2); [a.disc('#fff3a8', x + s * .07, y - .03, .042, .5) for s in (1, -1)]; [a.disc('#2a1808', x + s * .07, y - .03, .018, .3) for s in (1, -1)]; a.line('#2a1808', [(x - .08, y + .08), (x, y + .11), (x + .08, y + .08)], .02, .3)
def loot(a): a.poly('#a8713a', [(.4, .3), (.6, .3), (.78, .62), (.72, .82), (.28, .82), (.22, .62)], 1.4); a.poly('#a8713a', [(.36, .16), (.64, .16), (.58, .3), (.42, .3)]); a.line(RED, [(.38, .31), (.62, .31)], .045); a.disc(GOLD, .5, .6, .13); a.disc('#c98f22', .5, .6, .085, .6); [a.disc(GOLD, x, y, .075) for x, y in ((.2, .83), (.82, .82), (.68, .88))]
def leech(a): sword(a, -52, .48, .5, 1.2, '#e6d3e4'); drop(a, .3, .3, 1.0, '#e02438'); drop(a, .74, .66, .8, '#e02438'); drop(a, .57, .8, .5, '#e02438')
def thorns(a): star(a, .5, .5, .43, '#7a5a9a', 11, .62); shield(a, '#3a2a4c', .84); [a.poly(STEEL, [(.5 + x - .045, .5 + y + .04), (.5 + x, .5 + y - .1), (.5 + x + .045, .5 + y + .04)], 1.3) for x, y in ((-.11, -.08), (.11, -.08), (0, .02), (-.08, .12), (.08, .12))]
def undying(a): a.poly('#8d8797', [(.24, .86), (.24, .4)] + [(.5 - .26 * math.cos(t), .4 - .28 * math.sin(t)) for t in np.linspace(0, math.pi, 20)] + [(.76, .4), (.76, .86)]); a.poly('#5c4a35', [(.12, .88), (.3, .8), (.7, .8), (.88, .88)]); a.line('#c6ffd0', [(.5, .26), (.5, .66)], .06); a.line('#c6ffd0', [(.37, .4), (.63, .4)], .06)
def moon(a):
    a.disc('#fff0b8', .52, .42, .31, .7); [a.disc('#e3cc86', x, y, r, .4) for x, y, r in ((.42, .34, .05), (.6, .5, .065), (.63, .28, .035))]
    a.poly('#2c1b44', [(.12, .92), (.22, .7), (.3, .62), (.3, .48), (.37, .54), (.43, .4), (.48, .55), (.56, .6), (.5, .68), (.6, .92)], 1.0)
def plague(a): [a.disc('#8fd14a', x, y, r) for x, y, r in ((.22, .3, .07), (.8, .36, .09), (.76, .74, .06), (.2, .7, .085), (.62, .14, .045))]; skull(a, .5, .48, 1.25)

ALL = {'firestorm': ('fire', firestorm), 'ward': ('human', ward), 'nullify': ('human', nullify), 'steady': ('human', steady), 'banner': ('human', banner), 'breath': ('human', breath), 'longshot': ('elf', longshot), 'vines': ('elf', vines),
    'renew': ('elf', renew), 'boots': ('elf', boots), 'cloak': ('elf', cloak), 'rage': ('goblin', rage), 'flame': ('goblin', flame_), 'bomb': ('goblin', bomb), 'double': ('goblin', double), 'loot': ('goblin', loot),
    'leech': ('dark', leech), 'thorns': ('dark', thorns), 'undying': ('dark', undying), 'moon': ('dark', moon), 'plague': ('dark', plague)}
if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for name, (tribe, draw) in ALL.items(): a = Art(); draw(a); a.save(f'{out}/{name}.jpg', tribe)
