"""Take the fused figure apart and make it whole again: trunk and head, left arm and leg with their mirror images, fresh thighs, back, cape and loose hair."""
import numpy as np
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
from canon import v0, v, f, uv, fc, ss, PHI
from elf import *
G_, LEG, GOLD, BOOT, HAIR, SKIN, CAPE, CROWN = range(8); c = v[f].mean(1); c0 = v0[f].mean(1); X, Y, Z = c.T; unit = lambda q: np.asarray(q, float) / np.linalg.norm(q)
def pieces(sel):
    g = f[sel]; n = len(v); _, l = connected_components(coo_matrix((np.ones(2 * len(g)), (np.r_[g[:, 0], g[:, 1]], np.r_[g[:, 1], g[:, 2]])), (n, n)), False); return l[g[:, 0]]
def piece(sel, near): # the connected bit of sel that comes nearest to a point (in the first pose)
    l = pieces(sel); d = np.linalg.norm(c0[sel] - near, axis=1); out = np.zeros(len(f), bool); out[np.flatnonzero(sel)[l == l[d.argmin()]]] = True; return out
def far(q, *k): # how far from a chain of points
    d = np.full(len(q), 9.)
    for a, b in zip(k, k[1:]): a, b = np.array(a), np.array(b); t = np.clip((q - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1); d = np.minimum(d, np.linalg.norm(q - a - t[:, None] * (b - a), axis=1))
    return d
legL = piece((v[f][:, :, 2].min(1) < -.235) & (fc != CAPE) & (far(c0, (.10, -.07, -.2), (.172, -.068, -.41), (.298, -.05, -.82), (.31, -.05, -.95), (.32, -.22, -.95)) < .105), (.31, -.1, -.92)); armL = piece((Z < .444) & (fc != HAIR) & (far(c, P['sh'], P['el'], P['wr'], P['fist']) < .075), (.31, -.06, .02))
braid = (fc == HAIR) & (Y < -.01) & (Z < .60) & (Z > -.05); braid = braid | (Z < .47) & (Z > -.02) & (Y < -.10) & (np.minimum(np.linalg.norm(c[:, :2] - [-.112, -.152], axis=1), np.linalg.norm(c[:, :2] - [.075, -.128], axis=1)) < .024) & (fc == HAIR)
drop = (Z < -.105) | ((Z < .13) & ((fc == LEG) & (Y > -.02) | (fc == CAPE))) | (Z < -.02) & (fc == LEG)
drop |= (Z < .675) & (fc == HAIR) & (Y > 0) | (Z < .62) & (Y > .135) & (abs(X - XC) < .125) | (Z < .4) & (Y > .085) & (abs(X - XC) < .19)
drop |= (Z < .44) & (X > .118) & (Z > .17)
drop |= (Z < .505) & ((Z > .16) & (X < -.150) | np.isin(fc, (SKIN, BOOT)) & (X < -.13) & (Z < .3)) | (Z < .16) & (Z > -.1) & (X < -.225)
trunk = ~drop & ~legL & ~armL; l = pieces(trunk); u, n = np.unique(l, return_counts=True); small = np.isin(l, u[n < 150]); trunk[np.flatnonzero(trunk)[small]] = False; print('faces: trunk', trunk.sum(), 'arm', armL.sum(), 'leg', legL.sum(), 'braids', (braid & trunk).sum())
OUT = []  # (points, faces, uv per corner, material, weights)
def take(sel, pts=v): use, i = np.unique(f[sel], return_inverse=True); return pts[use], i.reshape(-1, 3), uv[sel], use
def plug(P, G, U, most=60): # close the small holes with the colour at their rim
    e = np.sort(np.r_[G[:, :2], G[:, 1:], G[:, [2, 0]]], 1); own = np.tile(np.arange(len(G)), 3); d = np.r_[G[:, :2], G[:, 1:], G[:, [2, 0]]]; _, ix, k = np.unique(e, axis=0, return_index=True, return_counts=True); rim = ix[k == 1]; nxt = {int(d[i, 1]): (int(d[i, 0]), own[i]) for i in rim}; newG, newU, P = [], [], list(P)
    while nxt:
        s = next(iter(nxt)); loop, q, faces = [], s, []
        while q in nxt: p, o = nxt.pop(q); loop.append(q); faces.append(o); q = p
        if 2 < len(loop) <= most:
            m = len(P); P.append(np.mean([P[i] for i in loop], 0)); t = U[faces[0]][0]
            for a, b in zip(loop, loop[1:] + loop[:1]): newG.append((a, b, m)); newU.append((t, t, t))
    if newG: G, U = np.r_[G, np.array(newG)], np.r_[U, np.array(newU)]
    return np.array(P), G, U
def smooth(W, G, times): # W: points x bones
    n = len(W); a = coo_matrix((np.ones(6 * len(G)), (G[:, [0, 1, 2, 1, 2, 0]].ravel(), G[:, [1, 2, 0, 0, 1, 2]].ravel())), (n, n)).tocsr(); a.data[:] = 1; d = np.maximum(np.asarray(a.sum(1)).ravel(), 1)[:, None]
    for _ in range(times): W = .4 * W + .6 * (a @ W) / d
    return W
B = ['hips', 'spine', 'chest', 'neck', 'head', 'padR', 'armR', 'elbowR', 'foreR', 'handR', 'padL', 'armL', 'elbowL', 'foreL', 'handL', 'legR', 'legL'] + [f'b{c}{j}' for c in 'RL' for j in range(4)] + ['kneeR', 'shinR', 'footR', 'toeR', 'kneeL', 'shinL', 'footL', 'toeL']; ID = {b: i for i, b in enumerate(B)}
def ramp(x, stops): # stops: (place, bone, bone ...) along x, each bone full at its place
    W = np.zeros((len(x), len(B))); at = [s[0] for s in stops]; k = np.clip(np.searchsorted(at, x) - 1, 0, len(at) - 2); t = np.clip((x - np.take(at, k)) / (np.take(at, k + 1) - np.take(at, k)), 0, 1); t = t * t * (3 - 2 * t); b = np.array([ID[s[1]] for s in stops]); i = np.arange(len(x)); W[i, b[k]] += 1 - t; W[i, b[k + 1]] += t; return W
def dicts(W): return [{B[i]: float(w[i]) for i in np.argsort(-w)[:4] if w[i] > .01} for w in W]
def limb(Q, a, m, e, names): # weights along a two-part limb: distance past the joint, measured on the bisector
    d1, d2 = unit(m - a), unit(e - m); return (Q - m) @ unit(d1 + d2)
def arm_w(Q, c): # below the shoulder
    sh, el, wr = [np.array(P[k]) for k in ('sh', 'el', 'wr')]; s = limb(Q, sh, el, wr, None); w = ramp(s, [(-.055, 'arm' + c), (0, 'elbow' + c), (.055, 'fore' + c), (.5, 'fore' + c)]); d = unit(np.array(P['fist']) - wr); t = ss(-.022, .022, (Q - wr) @ unit(d + unit(wr - el)))[:, None]; h = np.zeros_like(w); h[:, ID['hand' + c]] = 1; return w * (1 - t) + h * t
# -- trunk and head
K = trunk.copy(); p, g, t, use = take(K); p, g, t = plug(p, g, t); x, y, z = p.T
W = ramp(z, [(.05, 'hips'), (.20, 'spine'), (.36, 'chest'), (.60, 'chest'), (.66, 'neck'), (.735, 'head'), (1, 'head')])
back_hair = np.zeros(len(p), bool); bh = np.unique(g[: K.sum()][(fc[K] == HAIR) & (c[K][:, 2] > .60) & ((c[K][:, 1] > .02) | (c[K][:, 2] > .69))]); W[bh] = 0; W[bh, ID['head']] = ss(.60, .69, z[bh]); W[bh, ID['neck']] = 1 - ss(.60, .69, z[bh])
for c_, s in (('L', 1), ('R', -1)): # shoulders
    q = (x - XC) * s; line = .100 + (.62 - z) * .22; a = ss(-.012, .045, q - line) * ss(.44, .49, z) * (z < .66); b = ss(.02, .075, q - line); A = np.zeros_like(W); A[:, ID['pad' + c_]] = 1 - b; A[:, ID['arm' + c_]] = b; W = W * (1 - a[:, None]) + A * a[:, None]
down = 1 - ss(-.09, .10, z); side = ss(-.10, .10, x - XC) # the skirt goes half way with the thighs
A = np.zeros_like(W); A[:, ID['legL']] = side; A[:, ID['legR']] = 1 - side; W = W * (1 - .62 * down[:, None]) + A * .62 * down[:, None]
W = smooth(W, g, 10)
bv = np.unique(g[: K.sum()][braid[K]]); 
for c_, s in (('L', 1), ('R', -1)):
    i = bv[((x[bv] - XC) * s > 0) & (z[bv] < .60)]; r = ramp(-z[i], [(-.50, 'chest'), (-.43, f'b{c_}0'), (-.325, f'b{c_}1'), (-.215, f'b{c_}2'), (-.10, f'b{c_}3'), (.1, f'b{c_}3')]); W[i] = r
OUT.append((p, g, t, 0, dicts(W))); FRONT = (p, g, t, W)
# -- left arm, and its mirror image from the arm ring down
p, g, t, use = take(armL); p, g, t = plug(p, g, t, 200); OUT.append((p, g, t, 0, dicts(arm_w(p, 'L'))))
whole = armL | trunk & (X > .095) & (Z > .44) & (Z <= .60) & (fc != HAIR); sh, el, wr = [np.array(P[k]) for k in ('sh', 'el', 'wr')]; ax = unit(el - sh); s = (c - sh) @ ax; off = np.linalg.norm(c - sh - s[:, None] * ax, axis=1); low = whole & (s > .066) & ((off < .062) | (Z < .44)); lab = pieces(low); u, n = np.unique(lab, return_counts=True); low[np.flatnonzero(low)[lab != u[n.argmax()]]] = False
p, g, t, use = take(low); shR = np.array(P['shR']); m = np.array([-1, 1, 1.]); OUT.append(((p - sh) * m + shR, g[:, ::-1], t[:, ::-1], 0, [{k.replace('L', 'R'): q for k, q in d.items()} for d in dicts(arm_w(p, 'L'))]))
# -- left leg with a fresh thigh, and its mirror image
def slice_(P, G, U, z): # keep what is under z, with a clean edge
    P, seen, g2, u2 = list(P), {}, [], []
    def mid(a, b, ua, ub):
        t = (z - P[a][2]) / (P[b][2] - P[a][2]); k = (min(a, b), max(a, b))
        if k not in seen: seen[k] = len(P); P.append(P[a] + (P[b] - P[a]) * t)
        return seen[k], ua + (ub - ua) * t
    for q, w in zip(G.tolist(), U):
        poly = []
        for i in range(3):
            a, b, ua, ub = q[i], q[(i + 1) % 3], w[i], w[(i + 1) % 3]; ia, ib = P[a][2] <= z, P[b][2] <= z
            if ia: poly.append((a, ua))
            if ia != ib: poly.append(mid(a, b, ua, ub))
        for i in range(1, len(poly) - 1): g2.append((poly[0][0], poly[i][0], poly[i + 1][0])); u2.append((poly[0][1], poly[i][1], poly[i + 1][1]))
    P = np.array(P); use, i = np.unique(np.array(g2), return_inverse=True); return P[use], i.reshape(-1, 3), np.array(u2)
hip, kn, an = [np.array(P[k]) for k in ('hip', 'kn', 'an')]; p, g, t, use = take(legL); p, g, t = slice_(p, g, t, -.236); p0, g0, t0 = p, g, t; e = np.sort(np.r_[g[:, :2], g[:, 1:], g[:, [2, 0]]], 1); q_, k = np.unique(e, axis=0, return_counts=True); rim = np.unique(q_[k == 1]); rim = rim[abs(p[rim, 2] + .236) < 1e-6]; m0 = p[rim].mean(0); print('thigh rim', len(rim), m0.round(3), (p[rim] - m0).std(0).round(3))
def _tone(ids):
    import cv2; im = G_im = cv2.imread('/tmp/work/elf/elf_color.webp')[..., ::-1]; im = cv2.GaussianBlur(im, (0, 0), 2); at = {}; [at.setdefault(int(q), w) for q, w in zip(g.ravel(), t.reshape(-1, 2))]; w = np.array([at[int(i)] for i in ids]); return im[np.clip(((1 - w[:, 1]) * 2048).astype(int), 0, 2047), np.clip((w[:, 0] * 2048).astype(int), 0, 2047)].T.astype(float)
N = 40; R = 14; an_ = np.arctan2(p[rim, 1] - m0[1], p[rim, 0] - m0[0]); o = np.argsort(an_); th = np.linspace(-np.pi, np.pi, N, endpoint=False); rad = np.interp(th, np.r_[an_[o][-1] - 2 * np.pi, an_[o], an_[o][0] + 2 * np.pi], np.r_[np.linalg.norm(p[rim] - m0, axis=1)[o][-1], np.linalg.norm(p[rim] - m0, axis=1)[o], np.linalg.norm(p[rim] - m0, axis=1)[o][0]]); rows = []
for j in range(R + 1): q = j / R; mid = m0 + [0, 0, -.004] + (hip + [0, 0, .05] - m0) * q; r = rad * (1 - ss(0, .5, q)) + (.066 + .012 * q) * ss(0, .5, q); r = r * (1.0 - .006 * (1 - ss(0, .12, q))) ; rows.append(np.stack([mid[0] + np.cos(th) * r, mid[1] + np.sin(th) * r, np.full(N, mid[2])], 1))
np.save('rim.npy', np.stack([(an_[o] + np.pi) / 2 / np.pi, *_tone(rim[o])], 1)); tp = np.concatenate(rows); tg, tu = [], []
for j in range(R):
    for i in range(N): a, b = j * N + i, j * N + (i + 1) % N; q = lambda i, j: (.76 + .23 * i / N, .01 + .22 * j / R); tg += [(a, b, b + N), (a, b + N, a + N)]; tu += [(q(i, j), q(i + 1, j), q(i + 1, j + 1)), (q(i, j), q(i + 1, j + 1), q(i, j + 1))]
tg, tu = np.array(tg), np.array(tu)
def leg_w(Q, c):
    s = limb(Q, hip, kn, an, None); w = ramp(s, [(-.06, 'leg' + c), (0, 'knee' + c), (.06, 'shin' + c), (1, 'shin' + c)]); t = ss(-.03, .03, an[2] - .01 - Q[:, 2])[:, None]; h = np.zeros_like(w); d = Rz(-LEGYAW) @ (Q - an).T; e = ss(-.02, .02, -d[1] - TOE); h[:, ID['foot' + c]] = 1 - e; h[:, ID['toe' + c]] = e; return w * (1 - t) + h * t
Rz = lambda a: np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]]); LEGYAW = PHI; TOE = .072
pel = np.array([XC, 0, 0]); flip = lambda q: (q - pel) * m + pel
lower = [(p0, g0, t0, 0), (tp, tg, tu, 1)]
for c_ in 'LR':
    for p, g, t, mat in lower: w = [{k.replace('L', c_) if k[-1] == 'L' else k: q for k, q in d.items()} for d in dicts(leg_w(p, 'L'))]; OUT.append((p, g, t, mat, w) if c_ == 'L' else (flip(p), g[:, ::-1], t[:, ::-1], mat, w))
# -- the back of the trunk, and the leaves of the skirt all the way round
zs = np.linspace(.625, .04, 26); depth = np.interp(zs, [.04, .12, .2, .3, .4, .46, .55, .625], [.12, .11, .088, .078, .112, .128, .135, .10]); half = np.interp(zs, [.04, .12, .2, .3, .4, .46, .55, .60, .625], [.175, .165, .150, .118, .125, .140, .150, .120, .085]); y0 = np.interp(zs, [.04, .2, .3, .4, .5, .625], [.03, .03, .035, .035, .04, .045]); th = np.linspace(0, np.pi, 31); bp = np.concatenate([np.stack([XC + np.cos(th) * h * .985, y + np.sin(th) ** .8 * (d - y), np.full(31, z)], 1) for z, d, h, y in zip(zs, depth, half, y0)]); bg, bu = [], []
for j in range(25):
    for i in range(30): a = j * 31 + i; q = lambda i, j: (.51 + .23 * i / 30, .24 - .23 * j / 25); bg += [(a, a + 1, a + 32), (a, a + 32, a + 31)]; bu += [(q(i, j), q(i + 1, j), q(i + 1, j + 1)), (q(i, j), q(i + 1, j + 1), q(i, j + 1))]
bg, bu = np.array(bg), np.array(bu); W = smooth(ramp(bp[:, 2], [(.05, 'hips'), (.20, 'spine'), (.36, 'chest'), (.60, 'chest'), (.66, 'neck'), (.735, 'head')]), bg, 2); OUT.append((bp, bg, bu, 1, dicts(W)))
sk = trunk & (Z < .165) & ~braid & (fc != HAIR) & (Y < .10); p, g, t, use = take(sk); p = p.copy(); W = FRONT[3][np.searchsorted(np.unique(f[trunk]), use)]; q = p.copy(); q[:, 0] = 2 * XC - p[:, 0]; q[:, 1] = .030 - p[:, 1] * .92; W = W.copy(); W[:, [ID['legL'], ID['legR']]] = W[:, [ID['legR'], ID['legL']]]; OUT.append((q, g, t, 0, dicts(W)))
fl = trunk & (X > XC + .075) & (Y > -.085) & (Z > .10) & (Z < .52) & (fc != HAIR) & ~braid & (far(c, P['sh'], P['el']) > .052); p, g, t, use = take(fl); W = FRONT[3][np.searchsorted(np.unique(f[trunk]), use)].copy(); q = p.copy(); q[:, 0] = XC - (p[:, 0] - XC) * .985 - .002; w = [{k[:-1] + {'L': 'R', 'R': 'L'}.get(k[-1], k[-1]) if k[-1] in 'LR' else k: x_ for k, x_ in d.items()} for d in dicts(W)]; OUT.append((q, g[:, ::-1], t[:, ::-1], 0, w)) # her right flank, which was grown into the arm, from the left one
# -- cape and loose hair: fine sheets on coarse nets
def sheet(fn, cols, rows, nu, nv, name, box, fold, layers=1):
    u, t = np.meshgrid(np.linspace(-1, 1, nu), np.linspace(0, 1, nv)); q = fold(fn(u, t), u, t).reshape(-1, 3); a, b = (u.ravel() + 1) / 2 * (cols - 1), t.ravel() * rows - .5; i = np.clip(a.astype(int), 0, cols - 2); s = np.clip(a - i, 0, 1); j = np.clip(np.floor(b).astype(int), 0, rows - 2); r = np.clip(b - j, 0, 1); w = [{f'{name}{i_}_{j_}': (1 - s_) * (1 - r_), f'{name}{i_ + 1}_{j_}': s_ * (1 - r_), f'{name}{i_}_{j_ + 1}': (1 - s_) * r_, f'{name}{i_ + 1}_{j_ + 1}': s_ * r_} for i_, j_, s_, r_ in zip(i, j, s, r)]
    g = []
    for k in range(nv - 1):
        for h in range(nu - 1): a = k * nu + h; g += [(a, a + nu + 1, a + 1), (a, a + nu, a + nu + 1)]
    g = np.array(g); U = np.stack([box[0] + (box[1] - box[0]) * (u.ravel() + 1) / 2, box[3] - (box[3] - box[2]) * t.ravel()], 1); OUT.append((q, g, U[g], 1, [{k: v for k, v in d.items() if v > .004} for d in w]))
def cape_fold(q, u, t):
    a = ss(.02, .5, t); q = q.copy(); wave = np.cos(u * 11.5 + .5) * .6 + np.cos(u * 19 + 1.3 + t) * .35 + np.cos(u * 5 - .4) * .4; q[..., 1] += a * wave * (.012 + .020 * t); q[..., 0] += a * np.sin(u * 11.5 + .5) * .010 * t; q[..., 2] += .034 * ss(.8, 1, t) * np.abs(np.sin(u * 7.4 + .5)); return q
def hair_fold(inner):
    def go(q, u, t): q = q.copy(); q[..., 1] += .0045 * np.cos(u * 23 + 2 * np.sin(t * 3)) * ss(0, .2, t) + .004 * np.cos(u * 9 + t * 2) - .010 * (1 - ss(.0, .09, t)) - inner * (.018 - .006 * t); q[..., 0] = XC + (q[..., 0] - XC) * (1 - inner * .06); return q
    return go
sheet(cape, COLS, ROWS, 73, 49, 'c', (.505, .995, .255, .995), cape_fold)
sheet(hair, HC, HR, 41, 31, 'h', (.005, .495, .005, .995), hair_fold(0)); sheet(hair, HC, HR, 25, 21, 'h', (.055, .445, .035, .995), hair_fold(1))
if __name__ == '__main__': # a look at the parts, standing
    import bpy; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.object.select_all(action='DESELECT')
    for n, (p, g, t, mat, w) in enumerate(OUT):
        me = bpy.data.meshes.new(f'm{mat}_{n}'); me.from_pydata(p.tolist(), [], g.tolist()); me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.asarray(t, np.float32).ravel()); me.polygons.foreach_set('use_smooth', [True] * len(g)); o = bpy.data.objects.new(me.name, me); bpy.context.collection.objects.link(o); print(n, mat, len(p), len(g))
    bpy.ops.export_scene.gltf(filepath='parts.glb', export_materials='NONE')
