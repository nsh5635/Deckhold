#!/usr/bin/env python3
"""How each kind of magic eats up its own card: art/casts/<element>.webp and data/casts.json.

  python3 table/tools/cast_maps.py

The picture holds for every spot of the paper: red = when it is reached (0 first, 1 last), green = cracks or fine grain,
blue = rough grain or frost. data/casts.json holds the outlines of the pieces it falls into, in shares of the card.
ui/spent_view.gd and shaders/spent.gdshader play it. Needs numpy and opencv.
"""
import json, os
import cv2
import numpy as np

TABLE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 352, 493
K = 2.0  # pixels for one point of the screen
Y, X = np.mgrid[0:H, 0:W].astype(np.float32)


def noise(cell, seed, octaves=4):
    r, out, k, whole = np.random.default_rng(seed), np.zeros((H, W), np.float32), 1.0, 0.0
    for _ in range(octaves):
        g = r.random((int(H / cell) + 4, int(W / cell) + 4)).astype(np.float32)
        out += k * cv2.remap(g, X / cell + 1, Y / cell + 1, cv2.INTER_CUBIC)
        whole, k, cell = whole + k, k / 2, max(cell / 2, 1.5)
    out /= whole
    return np.clip((out - out.mean()) / (out.std() * 5) + .5, 0, 1)


def even(a):
    a = a - np.percentile(a, .4)
    return np.clip(a / np.percentile(a, 99.7), 0, 1)


def split(n, seed, warp, cell, stretch=1.0):
    """Which piece each spot belongs to, and how far it is from the next one"""
    r = np.random.default_rng(seed)
    g = int(np.sqrt(n * W / H * stretch)); m = max(1, n // g)
    points = [((x + .5 + r.uniform(-.48, .48)) * W / g, (y + .5 + r.uniform(-.48, .48)) * H / m) for y in range(m) for x in range(g)]
    x, y = X + warp * (noise(cell, seed + 1) - .5), Y + warp * (noise(cell, seed + 2) - .5)
    d1 = np.full((H, W), 1e9, np.float32); d2 = d1.copy(); which = np.zeros((H, W), np.int32)
    for i, (px, py) in enumerate(points):
        d = np.sqrt((x - px) ** 2 + ((y - py) * stretch) ** 2); near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d)); which[near] = i; d1 = np.where(near, d, d1)
    return which, d2 - d1


def rim():
    return np.minimum(np.minimum(X, W - X), np.minimum(Y, H - Y)) / K


def tear(seed, parts):
    """A ragged line from the top to the bottom: how far right of it each spot lies, in points"""
    at = np.full(H, W / K / 2)
    for i, (cell, much) in enumerate(parts):
        g = np.random.default_rng(seed + i).random(int(H / K / cell) + 4) - .5
        at += much * np.interp(np.arange(H) / K / cell, np.arange(len(g)), g)
    return X / K - at[:, None]


def fire():
    side = tear(3, [(34, 46), (11, 15), (3.2, 5), (1.3, 1.8)])
    fine, mid = noise(7, 24, 3), noise(34, 23)
    when = np.abs(side) / 46 + (noise(120, 22, 3) - .5) * 2 + (mid - .5) * .75 + (fine - .5) * .1 - .12 * (1 - Y / H)
    return even(when), fine, mid, (side > 0).astype(np.int32)


def ice():
    which, edge = split(80, 11, 6, 40)
    fern = np.clip(1 - np.abs(noise(26, 34) - .5) * 9, 0, 1) ** 2 + .6 * np.clip(1 - np.abs(noise(11, 35, 3) - .5) * 8, 0, 1) ** 2
    return even(rim() / 70 + (noise(60, 31) - .5) * 1.5 + (noise(18, 32) - .5) * .45 - fern * .06), np.exp(-(edge / 2.2) ** 2), np.clip(fern / 1.3, 0, 1), which


def lightning():
    side = tear(8, [(60, 70), (17, 40), (6, 12), (2, 3)])
    fine = noise(6, 63, 3)
    return even(np.abs(side) / 70 + (noise(70, 61) - .5) * 1.3 + (noise(20, 62) - .5) * .7 + (fine - .5) * .12), fine, np.exp(-np.abs(side) / 3), (side > 0).astype(np.int32)


def earth():
    which, edge = split(70, 15, 46, 34)
    a, b, c = noise(70, 71), noise(20, 72), noise(6, 73)
    gy, gx = np.gradient(.5 * a + .35 * b + .25 * c)
    return even((1 - Y / H) * .5 + (a - .5) * .42 + (b - .5) * .12), np.exp(-(edge / 2.6) ** 2), np.clip(.45 + (-gx - gy) * 9, 0, 1), which


def wind():
    which, edge = split(120, 17, 26, 20, .75)
    return 1 - even(np.hypot((X - W / 2) / W, (Y - H / 2) / H) + (noise(40, 90) - .5) * .25), np.exp(-(edge / 1.6) ** 2), noise(9, 91), which


def light():
    when = np.hypot((X - W / 2) / W, (Y - H * .36) / H) * .75 + (noise(64, 81) - .5) * .75 + (noise(22, 82) - .5) * .25
    return even(when), noise(6, 83, 3), noise(22, 82), np.zeros((H, W), np.int32)


def outlines(which):
    out = []
    for i in range(which.max() + 1):
        found = cv2.findContours(np.pad((which == i).astype(np.uint8), 1), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0]
        if not found:
            continue
        big = max(found, key=cv2.contourArea)
        if cv2.contourArea(big) < 30:
            continue
        line = cv2.approxPolyDP(big, 1.0 if which.max() < 2 else 1.4, True)[:, 0, :] - 1
        if len(line) > 2:
            out.append([round(float(v), 4) for x, y in line for v in ((x + .5) / W, (y + .5) / H)])
    return out


def main():
    pieces = {}
    for name, make in (("fire", fire), ("ice", ice), ("lightning", lightning), ("earth", earth), ("wind", wind), ("light", light)):
        r, g, b, which = make()
        picture = np.dstack([b, g, r])
        cv2.imwrite(f"{TABLE}/art/casts/{name}.webp", (np.clip(picture, 0, 1) * 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 101])
        pieces[name] = outlines(which)
    with open(f"{TABLE}/data/casts.json", "w") as f:
        f.write("{\n" + ",\n".join(f'"{k}": {json.dumps(v, separators=(",", ":"))}' for k, v in pieces.items()) + "\n}\n")


main()
