"""per-frame metrics: root travel, blade tip reach, tip speed; foot heights. python3 -I analyse.py GLB ANIM [side]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, glb_to_keypoints as gk
glb, anim = sys.argv[1:3]; side = sys.argv[3] if len(sys.argv) > 3 else 'r'
M = gk.load_motion(glb, anim, 30); P = M['P']; m = M['m']; U, Fv, Lv, h = M['axes']
wp, _ = gk.weapon_points(M['g'], P, side)
pel = P[:, m['pelvis']]; ch = P[:, M['names'].index('spine_03')]
tip = wp['w_tip']; reach = np.linalg.norm(((tip - ch) - ((tip - ch) @ U)[:, None] * U), axis=1)
sp = np.r_[0, np.linalg.norm(np.diff(tip, axis=0), axis=1) * 30]
for i, t in enumerate(M['times']):
    tr = pel[i] - pel[0]
    print(f'{i:3d} {t:5.2f} fwd {tr@Fv:+.2f} left {tr@Lv:+.2f} up {tr@U:+.2f} | reach {reach[i]:.2f} tipspd {sp[i]:5.1f} tipH {tip[i]@U:+.2f} | footR {P[i,m["RIGHT LEG"]]@U:.2f} footL {P[i,m["LEFT LEG"]]@U:.2f}')
