"""Cuts the characters out of their pictures for the last scene: units/<card>/hero.webp, down to the belt, clear all round.
The pictures stay in the project folder and never go into the repository.

    python cut_heroes.py <picture> <card> [--softer]      --softer: the ground of the picture is not quite even"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

UNITS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'units')
PART = .66  # of the figure, from the top
MOST = (560, 640)


def ground_of(a):
    """The background as a smooth surface through the edge of the picture"""
    h, w, _ = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.zeros((h, w), bool)
    k = max(6, w // 60)
    edge[:int(h * .75), :k] = edge[:int(h * .75), -k:] = edge[:k] = True  # below, the figure may touch the edge

    def terms(x, y):
        return np.stack([np.ones_like(x), x, y, x * x, y * y, x * y], -1)

    points, seen = terms(xx[edge] / w, yy[edge] / h), a[edge]
    fit = np.linalg.lstsq(points, seen, rcond=None)[0]
    off = np.abs(points @ fit - seen).max(1)
    good = off < np.percentile(off, 80)
    fit = np.linalg.lstsq(points[good], seen[good], rcond=None)[0]
    return terms(xx / w, yy / h).astype(np.float32) @ fit.astype(np.float32)


def outside(away, near, hole):
    """What is joined to the edge, and the closed gaps between arm and body"""
    h, w = away.shape
    wide = Image.new('L', (w + 2, h + 2), 255)
    wide.paste(Image.fromarray(((away < near) * 255).astype(np.uint8)), (1, 1))
    ImageDraw.floodfill(wide, (0, 0), 128)
    found = np.asarray(wide)[1:-1, 1:-1]
    out = found == 128
    left = np.where(found == 255, 255, 0).astype(np.uint8)
    for y, x in np.argwhere((left == 255) & (away < hole))[::97]:
        if left[y, x] != 255:
            continue
        gap = Image.fromarray(left)
        ImageDraw.floodfill(gap, (int(x), int(y)), 77)
        gap = np.asarray(gap) == 77
        if gap.sum() > 700 and away[gap].mean() < hole:
            out |= gap
        left = np.where(gap, 0, left).astype(np.uint8)
    return out


def main():
    softer = '--softer' in sys.argv
    picture, card = [a for a in sys.argv[1:] if a != '--softer']
    im = Image.open(picture).convert('RGB')
    im.thumbnail((1100, 1500))
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(.8))).astype(np.float32)
    away = np.sqrt(((a - ground_of(a)) ** 2).sum(2))
    out = outside(away, 34 if softer else 20, 26 if softer else 9)
    solid = Image.fromarray((~out * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1))
    alpha = np.asarray(solid)
    whole = np.dstack([np.asarray(im), alpha])
    whole[alpha == 0] = 0
    ys, xs = np.where(alpha.max(1) > 128)[0], np.where(alpha.max(0) > 128)[0]
    foot = int(ys[0] + (ys[-1] - ys[0]) * PART)
    cut = Image.fromarray(whole).crop((max(0, xs[0] - 4), max(0, ys[0] - 4), min(im.width, xs[-1] + 4), foot))
    cut.thumbnail(MOST)
    cut.save(os.path.join(UNITS, card, 'hero.webp'), quality=88)
    print(card, cut.size)


main()
