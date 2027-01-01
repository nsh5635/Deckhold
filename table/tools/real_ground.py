#!/usr/bin/env python3
"""Makes the photos that lie on the table and on the ground of the lands (art/real/) from GPT's pictures.

Usage: real_ground.py <folder with GPT's pictures: <land>.png, wood2.png or wood.png, stone.png>
The ground of a land is a rectangle in the picture of its model (LOTS in view/lands_view.gd); the photo is laid over it there.
"""
import pathlib
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

src = pathlib.Path(sys.argv[1])
out = pathlib.Path(__file__).resolve().parent.parent / "art/real"
# daylight pictures, toned for the evening on the table
TONE = {"desert": (.86, .84, .86), "graveyard": (.62, .68, .78), "crystal": (.72, .66, .78), "lava": (.85, .82, .82), "storm": (.68, .80, .86),
        "canyon": (.85, .8, .8), "dragon": (.9, .85, .88), "forest": (.75, .8, .75), "fort": (.8, .8, .78), "ice": (.72, .8, .88), "swamp": (.8, .78, .85),
        "thorn": (.75, .82, .8), "wheat": (.8, .78, .74), "wind": (.72, .8, .76), "worldtree": (.72, .78, .7)}


def save(a, name):
    Image.fromarray(np.clip(a, 0, 255).astype("u1")).save(out / f"{name}.webp", quality=92, method=6)


def even(a):  # takes the large light and dark places out, so that a repeated picture does not show
    low = np.stack([gaussian_filter(a[..., c], len(a) / 5, mode="wrap") for c in range(3)], -1)
    return a / low * low.mean((0, 1))


for name, tone in TONE.items():
    if (src / f"{name}.png").exists():
        im = Image.open(src / f"{name}.png").convert("RGB")
        w, h = im.size
        im = im.crop((int(w * .018), int(h * .012), int(w * .98), int(h * .988))).resize((800, 1100), 3)
        save(np.asarray(im) * np.array(tone), name)

old = src / "wood2.png"
im = Image.open(old if old.exists() else src / "wood.png").convert("RGB").resize((1400, 1400), 3)
a = even(np.asarray(im).astype(float))
n = len(a)
k = np.clip(np.minimum(np.arange(n), n - 1 - np.arange(n)) / (n * .05), 0, 1)[None, :, None]
a = a * k + np.roll(a, n // 2, 1) * (1 - k)
if not old.exists():
    a = (a * .72 + a.mean(-1, keepdims=True) * .28) * np.array([.60, .56, .54])
    gap = np.clip((np.minimum(np.arange(n), n - 1 - np.arange(n)) - 2) / 4, .12, 1)
    a *= gap[:, None, None]
save(a, "wood")
light = a.mean(-1) / 255
fine = light - gaussian_filter(light, 12, mode="wrap")
save(np.stack([.6 + fine * 2.2, np.clip(.45 - fine * 1.5 - (light - light.mean()) * .3, .2, 1), .6 + fine * 2.2], -1) * 255, "wood_h")

g = even(np.asarray(Image.open(src / "stone.png").convert("RGB").resize((1024, 1024), 3)).astype(float)).mean(-1)
g = (g - g.mean()) / g.std() * 40 + 128
save(np.stack([g] * 3, -1), "stone")
