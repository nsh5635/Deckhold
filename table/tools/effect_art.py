"""White pictures that the effects colour: circle.png (a magic circle), slash.png (the cut of a blade).   python effect_art.py <folder>"""
import math, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1]; N, S = 512, 3; M = N * S; im = Image.new('L', (M, M)); d = ImageDraw.Draw(im); c = M / 2
P = lambda r, a: (c + r * c * math.cos(a), c + r * c * math.sin(a))
def ring(r, w): d.ellipse([c - r * c, c - r * c, c + r * c, c + r * c], outline=255, width=int(w * c))
def line(q, w): d.line(q, fill=255, width=int(w * c), joint='curve')
for r, w in ((.93, .022), (.88, .009), (.66, .009), (.62, .018), (.24, .012)): ring(r, w)
for t in (0, math.pi / 3): line([P(.62, t + k * 2 * math.pi / 3 - math.pi / 2) for k in range(4)], .013)
for k in range(24): # signs between the rings
    a = k * math.pi / 12; q = [(0, 0, 0, 1), (0, .1, 1, .5), (1, .5, 0, .8)] if k % 3 == 0 else [(0, 0, 1, 1), (1, 0, 0, 1)] if k % 3 == 1 else [(.5, 0, .5, 1), (0, .3, 1, .3)]
    for x0, y0, x1, y1 in q: line([P(.70 + .14 * y0, a + (x0 - .5) * .10), P(.70 + .14 * y1, a + (x1 - .5) * .10)], .011)
for k in range(6): x, y = P(.62, k * math.pi / 3 - math.pi / 2); d.ellipse([x - .05 * c, y - .05 * c, x + .05 * c, y + .05 * c], fill=255)
a = im.resize((N, N), Image.LANCZOS); g = a.filter(ImageFilter.GaussianBlur(7)); v = np.clip(np.asarray(a, float) + np.asarray(g, float) * 1.1, 0, 255).astype('uint8')
Image.merge('LA', (Image.new('L', (N, N), 255), Image.fromarray(v))).convert('RGBA').save(f'{out}/circle.png')
y, x = np.mgrid[0:256, 0:256] / 128 - 1.0 # a crescent, brightest at its outer edge
r1 = np.hypot(x, y + .25); r2 = np.hypot(x, y + .52); k = np.clip((.98 - r1) / .03, 0, 1) * np.clip((r2 - .86) / .20, 0, 1) * np.clip((y + .25) * 6, 0, 1)
v = k * (.35 + .65 * np.clip((r1 - .72) / .24, 0, 1)); Image.merge('LA', (Image.new('L', (256, 256), 255), Image.fromarray((np.clip(v, 0, 1) * 255).astype('uint8')))).convert('RGBA').save(f'{out}/slash.png')
