"""python3 -I debug_seq.py OUT.png key [key...]  every 2nd frame of candidate sequences"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import figs, candidates as CD
from PIL import Image, ImageDraw
out = sys.argv[1]; keys = sys.argv[2:]; S = 30; CW = 60; CH = 95; rows = []
for k in keys:
    c = CD.find(k); seq = CD.build(c); rows.append((k, seq, list(range(0, len(seq['times']), 2))))
W = CW * max(len(r[2]) for r in rows); H = (CH + 14) * len(rows)
im = Image.new('RGB', (W, H), (20, 22, 30)); dr = ImageDraw.Draw(im)
for i, (k, seq, fr) in enumerate(rows):
    y0 = i * (CH + 14); figs.text(dr, (2, y0), k)
    for j, f in enumerate(fr):
        ox = j * CW + CW // 2; oy = y0 + 14 + CH - 6
        hit = any(s['fh'] in (f, f + 1) for s in seq['strokes'])
        dr.rectangle([j * CW, y0 + 14, j * CW + CW - 1, y0 + 14 + CH - 1], outline=(255, 216, 0) if hit else (50, 50, 60))
        tp = [figs.scr(seq['pts']['tip'][q], S, ox, oy)[:2] for q in range(max(0, f - 4), f + 1)]
        figs.draw_pose(dr, seq, f, S, ox, oy)
        if len(tp) > 1: dr.line([tuple(map(float, q)) for q in tp], fill=(255, 216, 0))
        dr.text((j * CW + 2, y0 + 15), f'{seq["times"][f]:.2f}', fill=(150, 150, 150))
im.save(out); print(out, im.size)
