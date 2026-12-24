"""Measures of the generated knight for rig.py (which was written for the Blender-made one). Scaled so that both are 1.06 high."""
import numpy as np
S = .5576; Z0 = .9493
def to(p): p = np.asarray(p, float); return (p + [0, 0, Z0]) * S
J = {k: to(p) for k, p in dict(root=(0, 0, -Z0), hips=(0, 0, .08), spine=(0, .004, .20), chest=(0, .01, .33), head=(0, .02, .64), sh=(-.238, .012, .485), el=(-.332, .022, .27), wr=(-.386, -.035, .035), hip=(-.118, 0, .01), kn=(-.150, -.018, -.415), an=(-.160, .045, -.815), toe=(-.19, -.12, -.91)).items()}
unit = lambda q: np.asarray(q, float) / np.linalg.norm(q)
HAND = np.array([-.396, -.045, -.045]) # middle of the closed fist
_h = unit(HAND - [-.386, -.035, .035]); _t = unit(np.array([0, -1., 0]) - _h * (-_h[1]))
GRIP = dict(at=to(HAND), h=_h, t=_t, k1=to(HAND + [-.03, 0, .02]), k2=to(HAND + [-.03, 0, -.02]), th=to(HAND + [.03, 0, .02]))
COLS, ROWS, TOP_, LOW_ = 14, 3, (-.06 + Z0) * S, (-.53 + Z0) * S
def bell(a, z): t = np.clip((TOP_ - z) / (TOP_ - LOW_), 0, 1.1); return (.250 + .060 * t) * S, (.190 + .042 * t) * S
