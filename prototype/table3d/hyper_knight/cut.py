"""Takes the one-piece knight apart: body, mace, shield. Coordinates are those of the generated model (z -.949 .. .949, he looks to -y)."""
import os, numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
D = os.environ['KNIGHT_DIR'] + '/'
v, f, uv, col = np.load(D + 'v.npy'), np.load(D + 'f.npy'), np.load(D + 'uv.npy').reshape(-1, 3, 2), np.load(D + 'fc.npy')
C = v[f].mean(1); x, y, z = C.T
mx, mn = col.max(1), col.min(1); sat = (mx - mn) / (mx + 1e-6)
brown = (col[:, 0] > col[:, 2] * 1.5) & (sat > .40); gray = sat < .28
def comps(keep): # connected pieces of the kept faces
    k = np.where(keep)[0]; F = f[k]; n = len(v); g = coo_matrix((np.ones(len(k) * 2), (np.r_[F[:, 0], F[:, 1]], np.r_[F[:, 1], F[:, 2]])), (n, n)); _, L = connected_components(g, False); out = np.full(len(f), -1); out[k] = L[F[:, 0]]; return out
def line(p, q, P): p, q = np.array(p), np.array(q); d = q - p; t = ((P - p) @ d) / (d @ d); return t, np.linalg.norm(P - p - t[:, None] * d, axis=1)
lab = np.zeros(len(f), int) # 0 body 1 mace 2 shield 3 gone
# mace: haft and ball under the right fist
t, r = line((-.383, -.053, -.10), (-.402, -.062, -.36), C); ball = np.linalg.norm(C - [-.408, -.064, -.462], axis=1)
mace = ((r < .040) & (z < -.088) & (z > -.42)) | ((ball < .135) & (x < -.300) & (gray | (ball < .085)))
Lm = comps(mace & ((ball > .085) & (sat < .16) | (ball < .085) | (r < .040) & (z > -.40))); lab[mace] = 3; lab[Lm == np.bincount(Lm[Lm >= 0]).argmax()] = 1
stub = (r < .05) & (z <= -.088) & (z > -.11) & False | ((np.linalg.norm(C - [-.385, -.05, -.05], axis=1) < .08) & brown); lab[stub & ~mace] = 3

from scipy.sparse.csgraph import maximum_flow, breadth_first_order
from scipy.sparse import csr_matrix
E = np.sort(np.r_[f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]], 1); own = np.tile(np.arange(len(f)), 3); o = np.lexsort(E.T); E, own = E[o], own[o]; same = (E[1:] == E[:-1]).all(1); A0, A1 = own[1:][same], own[:-1][same]; LEN = np.linalg.norm(v[E[1:][same][:, 0]] - v[E[1:][same][:, 1]], axis=1)
def part(src, dst, keep, cost=None): # the shortest cut line between two sure regions
    n = len(f); k = keep[A0] & keep[A1]; w = LEN[k] * (1 if cost is None else cost[k]); w = np.maximum(1, (w * 1e5).astype(np.int64)); a, b = A0[k], A1[k]; big = 10 ** 8; S, T = np.where(src & keep)[0], np.where(dst & keep)[0]
    I = np.r_[a, b, np.full(len(S), n), T]; J = np.r_[b, a, S, np.full(len(T), n + 1)]; W = np.r_[w, w, np.full(len(S) + len(T), big)].astype(np.int32)
    g = csr_matrix((W, (I, J)), (n + 2, n + 2)); g.sum_duplicates(); r = maximum_flow(g, n, n + 1); left = g - r.flow; left.data[left.data <= 0] = 0; left.eliminate_zeros(); seen = breadth_first_order(left, n, return_predecessors=False); out = np.zeros(n + 2, bool); out[seen] = True; print('cut length', r.flow_value / 1e5); return out[:n]
CUT = .352
tA, rA = line((.30, .0, .30), (.385, -.06, .02), C)
left = np.interp(z, [-.24, -.2, -.12, -.05, .02, .1, .2, .3, .4, .5, .54], [.38, .355, .28, .24, .20, .16, .13, .11, .105, .24, .28]) - .008
plate = (z > -.26) & (z < .57) & (x > left) & (y < np.interp(x, [.1, .25, .33, .42, .5], [-.185, -.185, -.14, -.07, .01])) # the board itself
sure = ((x < .17) | (z > .57) | (z < -.27)) & ~plate | (np.hypot(x / .225, y / .16) < 1) & ~plate
off = part(plate | ((rA < .09) & (z < .28) & (z > 0) & (x > .29)), sure, lab == 0)
# the arm must come off across the mail, not at the armpit
up_ = off & (z > CUT) & (y > -.13) & ~plate & (x < .43); lab[off & ~up_] = 4
np.save(D + 'off.npy', off)
nrm = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); area = np.linalg.norm(nrm, axis=1) / 2
near = csr_matrix((np.ones(len(A0) * 2), (np.r_[A0, A1], np.r_[A1, A0])), (len(f), len(f)))
s_ = np.where(plate | (brown & (rA > .05)), 1., 0.) * (lab == 4)
for _ in range(6): s_ = np.where(plate & (lab == 4), 1, (s_ + near @ s_) / (1 + near @ (lab == 4) + 1e-9)) * (lab == 4)
lab[(lab == 4) & (s_ > .5)] = 2; lab[lab == 4] = 3; L2_ = comps(lab == 2); lab[(lab == 2) & (L2_ != np.bincount(L2_[lab == 2]).argmax())] = 3
# below the belt: cloth or leg. Sure cloth: teal, cream, or outside; sure leg: inside the leg's own round
teal = (col[:, 2] > col[:, 0] * 1.35) & (sat > .3)
def leg_axis(z): return np.interp(z, [-.7, -.6, -.52, -.47, -.36, -.28, -.1], [.158, .144, .155, .152, .142, .125, .11]), np.interp(z, [-.7, -.6, -.52, -.47, -.36, -.28, -.1], [.04, .045, .01, -.012, -.02, -.01, .0])
lx, ly = leg_axis(z); rl = np.hypot((abs(x) - lx) / .085, (y - ly) / np.where(z < -.4, .105, .1))
low = (lab == 0) & (z < -.03) & (z > -.60) & ~((x < -.30) & (z > -.13) & (y < .05) & (y > -.12) & (x < -.33))
cloth = part(low & (z > -.56) & (teal | (rl > 1.45)) & (rl > 1.12), low & ((rl < .98) & ~teal & (z < -.30) | (z < -.575)), low)
cloth &= low; near0 = low & ~cloth
np.save(D + 'cloth.npy', cloth); lab2 = lab.copy(); lab2[cloth] = 5; lab2[near0] = 6
np.save(D + 'lab.npy', lab); np.save(D + 'lab2.npy', lab2); print(np.bincount(lab2))
