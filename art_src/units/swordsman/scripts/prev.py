"""prev.py out.png dir [dir...] : raw frames on grass x3, one row per dir."""
import sys, os
from PIL import Image
out = sys.argv[1]; rows = []
for d in sys.argv[2:]:
    fr = sorted(os.listdir(d), key=lambda s: int(s[1:-4])); rows.append([Image.open(f'{d}/{f}').convert('RGBA') for f in fr])
W = max(len(r) for r in rows); S = Image.new('RGBA', (96 * W, 96 * len(rows)), (86, 142, 47, 255))
for j, r in enumerate(rows):
    for i, im in enumerate(r): S.alpha_composite(im, (96 * i, 96 * j))
S.resize((S.width * 2, S.height * 2), Image.NEAREST).save(out)
