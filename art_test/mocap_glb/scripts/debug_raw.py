"""raw mocap stick figures (no retarget) for sanity: rows = facings, columns = times. Right limbs red, left blue,
blade magenta (from the right hand grip axis), nose yellow.  python3 -I debug_raw.py GLB ANIM out.png [side]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
import mocap_core as mc, glb_to_keypoints as gk
glb, anim, out = sys.argv[1:4]; wside = sys.argv[4] if len(sys.argv) > 4 else 'r'
M = gk.load_motion(glb, anim, 30)
wp, _ = gk.weapon_points(M['g'], M['P'], wside)
cols = 10; idx = np.linspace(0, len(M['times']) - 1, cols).astype(int)
facings = ['south', 'east', 'north-east', 'south-west']
C = 110; im = Image.new('RGB', (C * cols, C * len(facings) + 14), (30, 28, 36)); d = ImageDraw.Draw(im)
L = [('NECK', 'RIGHT SHOULDER'), ('RIGHT SHOULDER', 'RIGHT ELBOW'), ('RIGHT ELBOW', 'RIGHT ARM'), ('NECK', 'LEFT SHOULDER'),
     ('LEFT SHOULDER', 'LEFT ELBOW'), ('LEFT ELBOW', 'LEFT ARM'), ('pelvis', 'NECK'), ('pelvis', 'RIGHT HIP'), ('RIGHT HIP', 'RIGHT KNEE'),
     ('RIGHT KNEE', 'RIGHT LEG'), ('pelvis', 'LEFT HIP'), ('LEFT HIP', 'LEFT KNEE'), ('LEFT KNEE', 'LEFT LEG'), ('NECK', 'head_c')]
for r, fc in enumerate(facings):
    mo, meta = mc.coco18(M['P'], M['Rrel'], M['m'], fc, 32, 0.0, extra=wp, axes=M['axes'])
    s = 60 / meta['height']
    for c, t in enumerate(idx):
        ox, oy = c * C + C / 2, r * C + 14 + 62
        P = lambda k: (ox + mo[k][t, 0] * s, oy + mo[k][t, 1] * s)
        for a, b in sorted(L, key=lambda l: mo[l[0]][t, 2] + mo[l[1]][t, 2]):
            d.line([P(a), P(b)], fill=(255, 96, 72) if 'RIGHT' in b else (90, 180, 255) if 'LEFT' in b else (240, 240, 230), width=2)
        hc = P('head_c'); hr = 0.085 * meta['height'] * s; d.ellipse([hc[0] - hr, hc[1] - hr, hc[0] + hr, hc[1] + hr], outline=(240, 240, 230))
        d.line([P('w_hilt'), P('w_tip')], fill=(255, 60, 200), width=2)
        n = P('NOSE'); d.rectangle([n[0] - 1, n[1] - 1, n[0] + 1, n[1] + 1], fill=(255, 230, 60))
        if r == 0: d.text((c * C + 3, 1), f'{M["times"][t]:.2f}s', fill=(230, 230, 230))
    d.text((2, r * C + 16), fc, fill=(230, 230, 0))
im.save(out); print('up', meta['up'], 'fwd', meta['forward'], 'left', meta['left'], 'height', round(meta['height'], 3), 'dur', M['dur'])
