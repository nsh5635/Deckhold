"""raw sticks for one facing at chosen times. python3 -I debug_strip.py GLB ANIM FACING t0 t1 n out.png [side]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
import mocap_core as mc, glb_to_keypoints as gk
glb, anim, fc, t0, t1, n, out = sys.argv[1:8]; side = sys.argv[8] if len(sys.argv) > 8 else 'r'
M = gk.load_motion(glb, anim, 30); wp, _ = gk.weapon_points(M['g'], M['P'], side)
mo, meta = mc.coco18(M['P'], M['Rrel'], M['m'], fc, 32, 0.0, extra=wp, axes=M['axes'])
ts = np.linspace(float(t0), float(t1), int(n)); idx = [int(round(t * 30)) for t in ts]
C = 100; cols = min(int(n), 12); rows = (int(n) + cols - 1) // cols
im = Image.new('RGB', (C * cols, (C + 12) * rows), (30, 28, 36)); d = ImageDraw.Draw(im); s = 55 / meta['height']
L = [('NECK', 'RIGHT SHOULDER'), ('RIGHT SHOULDER', 'RIGHT ELBOW'), ('RIGHT ELBOW', 'RIGHT ARM'), ('NECK', 'LEFT SHOULDER'),
     ('LEFT SHOULDER', 'LEFT ELBOW'), ('LEFT ELBOW', 'LEFT ARM'), ('pelvis', 'NECK'), ('pelvis', 'RIGHT HIP'), ('RIGHT HIP', 'RIGHT KNEE'),
     ('RIGHT KNEE', 'RIGHT LEG'), ('pelvis', 'LEFT HIP'), ('LEFT HIP', 'LEFT KNEE'), ('LEFT KNEE', 'LEFT LEG'), ('NECK', 'head_c')]
for j, t in enumerate(idx):
    t = min(t, len(M['times']) - 1); ox, oy = (j % cols) * C + C / 2, (j // cols) * (C + 12) + 12 + 58
    P = lambda k: (ox + mo[k][t, 0] * s, oy + mo[k][t, 1] * s)
    for a, b in sorted(L, key=lambda l: mo[l[0]][t, 2] + mo[l[1]][t, 2]):
        d.line([P(a), P(b)], fill=(255, 96, 72) if 'RIGHT' in b else (90, 180, 255) if 'LEFT' in b else (240, 240, 230), width=2)
    hc = P('head_c'); hr = 0.085 * meta['height'] * s; d.ellipse([hc[0] - hr, hc[1] - hr, hc[0] + hr, hc[1] + hr], outline=(240, 240, 230))
    d.line([P('w_hilt'), P('w_tip')], fill=(255, 60, 200), width=2)
    d.text(((j % cols) * C + 2, (j // cols) * (C + 12)), f'{t} {M["times"][t]:.2f}', fill=(230, 230, 230))
im.save(out)
