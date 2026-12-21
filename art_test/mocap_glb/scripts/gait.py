"""gait metrics of an in-place loop: foot forward offset rel. pelvis, foot height, stance speed. python3 -I gait.py GLB ANIM"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, glb_to_keypoints as gk
glb, anim = sys.argv[1:3]
M = gk.load_motion(glb, anim, 60); P = M['P']; m = M['m']; U, Fv, Lv, h = M['axes']
pel = P[:, m['pelvis']]
for sd in ('RIGHT', 'LEFT'):
    toe = P[:, M['names'].index('ball_' + ('r' if sd == 'RIGHT' else 'l'))]
    f = (P[:, m[sd + ' LEG']] - pel) @ Fv; hh = P[:, m[sd + ' LEG']] @ U; th = toe @ U
    low = (hh < hh.min() + 0.02) | (th < th.min() + 0.01)
    v = np.gradient(f) * M['fps']
    print(sd, 'fwd range %.3f..%.3f' % (f.min(), f.max()), 'stance frac %.2f' % low.mean(), 'stance speed med %.3f m/s' % np.median(-v[low]))
    print('  f:', ' '.join('%+.2f' % x for x in f[::6]))
    print('  h:', ' '.join('%.2f' % x for x in hh[::6]))
print('dur', M['dur'], 'leg len', np.linalg.norm(P[0, m['RIGHT HIP']] - P[0, m['RIGHT KNEE']]) + np.linalg.norm(P[0, m['RIGHT KNEE']] - P[0, m['RIGHT LEG']]))
print('first-last pose diff', np.abs(P[0] - P[-1]).max())
