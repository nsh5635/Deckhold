"""raw mocap stick strip at given times, one facing.  python3 -I raw_strip.py GLB ANIM facing out.png t0 t1 n"""
import sys
sys.path.insert(0, '/home/claude/deckhold/art_test/mocap_glb/scripts')
import numpy as np
from PIL import Image, ImageDraw
import mocap_core as mc, glb_to_keypoints as gk
glb, anim, fc, out = sys.argv[1:5]; t0, t1, n = float(sys.argv[5]), float(sys.argv[6]), int(sys.argv[7])
M = gk.load_motion(glb, anim, 60)
mo, meta = mc.coco18(M['P'], M['Rrel'], M['m'], fc, 32, 1.0, axes=M['axes'])
ts = np.linspace(t0, t1, n); C = 110; im = Image.new('RGB', (C * n, C + 14), (30, 28, 36)); d = ImageDraw.Draw(im)
L = [('NECK', 'RIGHT SHOULDER'), ('RIGHT SHOULDER', 'RIGHT ELBOW'), ('RIGHT ELBOW', 'RIGHT ARM'), ('NECK', 'LEFT SHOULDER'),
     ('LEFT SHOULDER', 'LEFT ELBOW'), ('LEFT ELBOW', 'LEFT ARM'), ('pelvis', 'NECK'), ('pelvis', 'RIGHT HIP'), ('RIGHT HIP', 'RIGHT KNEE'),
     ('RIGHT KNEE', 'RIGHT LEG'), ('pelvis', 'LEFT HIP'), ('LEFT HIP', 'LEFT KNEE'), ('LEFT KNEE', 'LEFT LEG'), ('NECK', 'head_c')]
s = 55 / meta['height']
for c, tt in enumerate(ts):
    t = min(int(round(tt * 60)), len(M['times']) - 1); ox, oy = c * C + C / 2, 14 + 70
    P = lambda k: (ox + mo[k][t, 0] * s, oy + mo[k][t, 1] * s)
    for a, b in sorted(L, key=lambda l: mo[l[0]][t, 2] + mo[l[1]][t, 2]):
        d.line([P(a), P(b)], fill=(255, 96, 72) if 'RIGHT' in b else (90, 180, 255) if 'LEFT' in b else (240, 240, 230), width=2)
    hc = P('head_c'); hr = 0.085 * meta['height'] * s; d.ellipse([hc[0] - hr, hc[1] - hr, hc[0] + hr, hc[1] + hr], outline=(240, 240, 230))
    nn = P('NOSE'); d.rectangle([nn[0] - 1, nn[1] - 1, nn[0] + 1, nn[1] + 1], fill=(255, 230, 60))
    d.line([(c * C, oy + 0.0), (c * C + C, oy)], fill=(70, 70, 70))
    d.text((c * C + 3, 1), f'{tt:.2f}s', fill=(230, 230, 230))
im.save(out)
