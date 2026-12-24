"""Measures of the generated elf, taken from cuts through the trunk turned square (canon.py). S brings her to 1.027, a little under the knight."""
import numpy as np
S = .5405; Z0 = .9494; XC = -.02; YC = .03
def to(p): p = np.asarray(p, float); return (p - [XC, YC, -Z0]) * S
from canon import canon, PHI
_c = lambda p: canon(np.array([p], float), PHI)[0]
P = dict(hips=(XC, .0, .07), spine=(XC, -.005, .20), chest=(XC, .01, .36), neck=(XC - .005, .055, .635), head=(XC - .012, .04, .715), sh=(.130, .085, .585), el=_c((.199, .017, .295)), wr=_c((.268, -.036, .088)), fist=_c((.305, -.060, .018)),
         hip=(XC + .092, .0, .03), kn=_c((.172, -.066, -.41)), an=_c((.298, -.040, -.82)), shR=(-.170, .09, .585))
J = {k: to(v) for k, v in P.items()}; J['root'] = np.zeros(3)
COLS, ROWS = 7, 6; HC, HR = 5, 5   # cape and loose hair: columns and lengths of the nets
def cape(u, t): # u -1..1 to her left, t 0..1 down
    w = .150 + .185 * t ** 1.15; return np.stack([XC + u * w, .120 + .050 * np.sin(np.minimum(t * 2.6, 1) * np.pi / 2) + .060 * t - (.045 + .02 * t) * u ** 2, .605 - 1.315 * t - .03 * u ** 2 * (1 - t) * (t < 2)], -1)
def hair(u, t):
    w = np.interp(t, [0, .125, .3, .6, 1], [.070, .122, .134, .122, .098]); y = np.interp(t, [0, .06, .125, .3, .6, 1], [.140, .176, .196, .204, .200, .206]); return np.stack([XC - .012 * (1 - t) + u * w, y - (.022 * u ** 2 + .085 * u ** 6 * np.clip(t * 5 - .4, 0, 1)) * (1 - .4 * t), .755 - .765 * t], -1)
BR = {'R': [(-.118, -.105, .50), (-.115, -.148, .38), (-.111, -.150, .27), (-.110, -.156, .16), (-.10, -.158, .05)], 'L': [(.082, -.095, .50), (.075, -.120, .38), (.072, -.120, .27), (.074, -.130, .16), (.077, -.136, .05)]}
