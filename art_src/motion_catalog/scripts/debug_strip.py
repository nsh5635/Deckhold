"""python3 -I debug_strip.py OUT.png SRC:NAME[:t0:t1] ...  every 2nd frame, NE view, tip path in yellow"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, figs
from PIL import Image, ImageDraw
out = sys.argv[1]; specs = sys.argv[2:]
S = 30; CW = 60; CH = 90; rows = []
for sp in specs:
    p = sp.split(':'); src, name = p[0], p[1]; c = figs.load(src, name)
    t0 = float(p[2]) if len(p) > 2 else 0; t1 = float(p[3]) if len(p) > 3 else c['dur']
    fr = [f for f in range(len(c['times'])) if t0 - 1e-6 <= c['times'][f] <= t1 + 1e-6][::2]
    rows.append((name, c, fr))
W = CW * max(len(r[2]) for r in rows); H = (CH + 14) * len(rows)
im = Image.new('RGB', (W, H), (20, 22, 30)); dr = ImageDraw.Draw(im)
for i, (name, c, fr) in enumerate(rows):
    y0 = i * (CH + 14)
    figs.text(dr, (2, y0), name)
    for j, f in enumerate(fr):
        ox = j * CW + CW // 2; oy = y0 + 14 + CH - 6
        dr.rectangle([j * CW, y0 + 14, j * CW + CW - 1, y0 + 14 + CH - 1], outline=(50, 50, 60))
        lo = max(0, f - 4)
        tp = [figs.scr(c['pts']['tip'][k], S, ox, oy)[:2] for k in range(lo, f + 1)]
        figs.draw_pose(dr, c, f, S, ox, oy)
        if len(tp) > 1: dr.line([tuple(map(float, q)) for q in tp], fill=(255, 216, 0))
        dr.text((j * CW + 2, y0 + 15), f'{c["times"][f]:.2f}', fill=(150, 150, 150))
im = im.resize((W * 2, H * 2), Image.NEAREST); im.save(out)
print(out, im.size)
