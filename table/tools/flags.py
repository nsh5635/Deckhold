"""Draws the flags beside the languages, art/flags/<tongue>.png, from their plain geometry. python3 tools/flags.py"""
import math, os
from PIL import Image, ImageDraw

W, H, K = 96, 64, 6
OUT = os.path.join(os.path.dirname(__file__), "..", "art", "flags")


def star(d, x, y, r, color, turn=-90.0, points=5, inner=0.382):
    d.polygon([(x + math.cos(math.radians(turn + i * 180 / points)) * (r if i % 2 == 0 else r * inner),
                y + math.sin(math.radians(turn + i * 180 / points)) * (r if i % 2 == 0 else r * inner)) for i in range(points * 2)], fill=color)


def sheet(color="#ffffff"):
    im = Image.new("RGB", (W * K, H * K), color)
    return im, ImageDraw.Draw(im)


def bands(colors, down):
    im, d = sheet()
    all_ = sum(n for _, n in colors)
    at = 0
    for color, n in colors:
        if down:
            d.rectangle([0, at * H * K / all_, W * K, (at + n) * H * K / all_], fill=color)
        else:
            d.rectangle([at * W * K / all_, 0, (at + n) * W * K / all_, H * K], fill=color)
        at += n
    return im


def korea():
    im, d = sheet()
    red, blue = "#cd2e3a", "#0047a0"
    w, h = W * K, H * K
    r = h / 4
    c = (w / 2, h / 2)
    disc = Image.new("RGBA", (w, h))
    e = ImageDraw.Draw(disc)
    box = lambda x, q: [x - q, c[1] - q, x + q, c[1] + q]
    e.pieslice(box(c[0], r), 180, 360, fill=red)
    e.pieslice(box(c[0], r), 0, 180, fill=blue)
    e.ellipse(box(c[0] - r / 2, r / 2), fill=red)
    e.ellipse(box(c[0] + r / 2, r / 2), fill=blue)
    lean = math.degrees(math.atan2(2, 3))
    im.paste(disc.rotate(-lean, center=c, resample=Image.BICUBIC), (0, 0), disc.rotate(-lean, center=c, resample=Image.BICUBIC))
    # three bars each: geon, gam, ri, gon; 1 whole, 0 broken, from the middle outward
    far = r + r / 2 + r / 3
    for sx, sy, bars in [(-1, -1, (1, 1, 1)), (1, -1, (0, 1, 0)), (-1, 1, (1, 0, 1)), (1, 1, (0, 0, 0))]:
        way = math.atan2(sy * 2, sx * 3)
        out = (math.cos(way), math.sin(way))
        side = (-out[1], out[0])
        for i, whole in enumerate(bars):
            q = far + (i - 1) * r * 0.25
            for a, b in ([(-1, 1)] if whole else [(-1, -0.08), (0.08, 1)]):
                p = []
                for s, t in [(a, -1), (b, -1), (b, 1), (a, 1)]:
                    p.append((c[0] + out[0] * (q + t * r / 12) + side[0] * s * r / 2, c[1] + out[1] * (q + t * r / 12) + side[1] * s * r / 2))
                d.polygon(p, fill="#000000")
    return im


def usa():
    im, d = sheet()
    h = H * K / 13
    for i in range(0, 13, 2):
        d.rectangle([0, i * h, W * K, (i + 1) * h], fill="#b22234")
    w, high = W * K * 0.42, 7 * h
    d.rectangle([0, 0, w, high], fill="#3c3b6e")
    for row in range(9):
        for n in range(6 if row % 2 == 0 else 5):
            star(d, w * (2 * n + (1 if row % 2 == 0 else 2)) / 12, high * (row + 1) / 10, h * 0.36, "#ffffff")
    return im


def japan():
    im, d = sheet()
    r = H * K * 0.3
    d.ellipse([W * K / 2 - r, H * K / 2 - r, W * K / 2 + r, H * K / 2 + r], fill="#bc002d")
    return im


def china():
    im, d = sheet("#ee1c25")
    u = H * K / 20
    star(d, 5 * u, 5 * u, 3 * u, "#ffff00")
    for x, y in [(10, 2), (12, 4), (12, 7), (10, 9)]:
        star(d, x * u, y * u, u, "#ffff00", math.degrees(math.atan2(5 - y, 5 - x)))
    return im


def taiwan():
    im, d = sheet("#fe0000")
    w, h = W * K / 2, H * K / 2
    d.rectangle([0, 0, w, h], fill="#000095")
    c, r = (w / 2, h / 2), w / 8
    star(d, *c, r * 2, "#ffffff", -90, 12, 0.56)
    for q, color in [(r * 17 / 15, "#000095"), (r, "#ffffff")]:
        d.ellipse([c[0] - q, c[1] - q, c[0] + q, c[1] + q], fill=color)
    return im


os.makedirs(OUT, exist_ok=True)
for name, im in {"ko": korea(), "en": usa(), "ja": japan(), "zh_CN": china(), "zh_TW": taiwan(),
                 "fr": bands([("#002654", 1), ("#ffffff", 1), ("#ce1126", 1)], False),
                 "es": bands([("#aa151b", 1), ("#f1bf00", 2), ("#aa151b", 1)], True),
                 "de": bands([("#000000", 1), ("#dd0000", 1), ("#ffce00", 1)], True)}.items():
    im.resize((W, H), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))
