"""stick-figure drawing in the north-east (three-quarter back) view, shared by the sheet and the gifs."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, '/home/claude/deckhold/art_test/mocap_glb/scripts')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb_to_keypoints as gk
import mocap_core as mc
import analyse_clips as A

FONT = '/home/claude/deckhold/game/ui/fonts/Galmuri11-Bold.ttf'
RED = (235, 70, 70); BLUE = (80, 140, 255); WHITE = (240, 240, 240); MAG = (255, 60, 230)
STROKE_COL = [(255, 216, 0), (0, 229, 255), (255, 140, 30), (120, 255, 90), (255, 120, 200)]
JOINTS = {'head': 'Head', 'neck': 'neck_01', 'pelvis': 'pelvis', 'sh_r': 'upperarm_r', 'el_r': 'lowerarm_r', 'ha_r': 'hand_r',
          'sh_l': 'upperarm_l', 'el_l': 'lowerarm_l', 'ha_l': 'hand_l', 'hip_r': 'thigh_r', 'kn_r': 'calf_r', 'ft_r': 'foot_r',
          'hip_l': 'thigh_l', 'kn_l': 'calf_l', 'ft_l': 'foot_l', 'toe_r': 'ball_r', 'toe_l': 'ball_l', 'chest': 'spine_03'}
BONES = [('pelvis', 'chest', 'c'), ('chest', 'neck', 'c'), ('neck', 'head', 'c'),
         ('neck', 'sh_r', 'r'), ('sh_r', 'el_r', 'r'), ('el_r', 'ha_r', 'r'),
         ('neck', 'sh_l', 'l'), ('sh_l', 'el_l', 'l'), ('el_l', 'ha_l', 'l'),
         ('pelvis', 'hip_r', 'r'), ('hip_r', 'kn_r', 'r'), ('kn_r', 'ft_r', 'r'), ('ft_r', 'toe_r', 'r'),
         ('pelvis', 'hip_l', 'l'), ('hip_l', 'kn_l', 'l'), ('kn_l', 'ft_l', 'l'), ('ft_l', 'toe_l', 'l')]
_cache = {}

def glb(src):
    if src not in _cache: _cache[src] = gk.Glb(A.UAL2 if src == 'UAL2' else A.UAL1)
    return _cache[src]

def load(src, name, fps=30.0):
    """body-frame points (f, l, v) per frame for every joint + blade, rest axes, pelvis ground point removed"""
    g = glb(src); dur = g.anim_info(name); times = np.arange(0.0, dur + 1e-6, 1.0 / fps)
    P, _ = gk.evaluate(g, name, times); P0, _ = gk.evaluate(g, None, np.zeros(1))
    m = mc.name_map(g.names, gk.ALIASES); U, Fv, Lv, h = mc.body_frame(P0, m, 0)
    pel = P[:, m['pelvis']]
    pts = {k: A.body(P[:, g.names.index(v)], U, Fv, Lv, pel) for k, v in JOINTS.items()}
    wp, _ = gk.weapon_points(g, P, 'r')
    pts['hilt'] = A.body(wp['w_hilt'], U, Fv, Lv, pel); pts['tip'] = A.body(wp['w_tip'], U, Fv, Lv, pel)
    pts['grip'] = A.body((P[:, g.names.index('hand_r')] + P[:, g.names.index('middle_01_r')]) / 2, U, Fv, Lv, pel)
    gpel = pel - (pel @ U)[:, None] * U
    hl = P[:, m['LEFT HIP']] - P[:, m['RIGHT HIP']]
    yaw = np.degrees(np.unwrap(np.arctan2(hl @ Fv, hl @ Lv)))
    return dict(pts=pts, times=times, dur=dur, yaw=yaw, travel=np.stack([(gpel - gpel[0]) @ Fv, (gpel - gpel[0]) @ Lv], -1))

def scr(p, s, ox, oy):
    """body point(s) -> pixel (x, y), depth toward camera"""
    q = A.screen_ne(np.asarray(p))
    fx, fy, lx, ly = mc.facing_vectors('north-east')
    d = np.asarray(p)[..., 0] * fy + np.asarray(p)[..., 1] * ly
    return ox + q[..., 0] * s, oy + q[..., 1] * s, d

def draw_pose(dr, clip, f, s, ox, oy, lw=1, blade=True, dim=1.0):
    pts = clip['pts']
    P = {k: scr(v[f], s, ox, oy) for k, v in pts.items()}
    col = {'c': WHITE, 'r': RED, 'l': BLUE}
    def c(x): return tuple(int(v * dim) for v in x)
    items = [(0.5 * (P[a][2] + P[b][2]), 'bone', a, b, side) for a, b, side in BONES]
    if blade: items.append((P['ha_r'][2] + 1e-3, 'blade', 'grip', 'tip', 'w'))
    for d, kind, a, b, side in sorted(items, key=lambda t: t[0]):
        if kind == 'blade':
            dr.line([P['grip'][0], P['grip'][1], P['tip'][0], P['tip'][1]], fill=c(MAG), width=lw + 1)
        else:
            dr.line([P[a][0], P[a][1], P[b][0], P[b][1]], fill=c(col[side]), width=lw)
    hx, hy, _ = P['head']; r = max(2, int(0.11 * s))
    hy2 = hy - 0.08 * s
    dr.ellipse([hx - r, hy2 - r, hx + r, hy2 + r], outline=c(WHITE), width=1)
    return P

def arrow(dr, xy, col, width=1, head=4):
    if len(xy) < 2: return
    dr.line(xy, fill=col, width=width)
    (x0, y0), (x1, y1) = xy[-2], xy[-1]
    k = len(xy) - 2
    while k > 0 and math.hypot(x1 - x0, y1 - y0) < 3: k -= 1; x0, y0 = xy[k]
    a = math.atan2(y1 - y0, x1 - x0)
    for da in (2.6, -2.6):
        dr.line([x1, y1, x1 + head * math.cos(a + da), y1 + head * math.sin(a + da)], fill=col, width=width)

def font(): return ImageFont.truetype(FONT, 12)

def text(dr, xy, t, col=WHITE):
    dr.fontmode = '1'
    dr.text(xy, t, font=font(), fill=col)
