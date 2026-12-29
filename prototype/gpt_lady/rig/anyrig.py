"""One skeleton for every generated character: the library's bones put at measured joints, skin by distance through the body, clips carried over joint by joint.
A cast entry gives the joints in the model's own measure (z up, looks to -y): see who.py."""
import bpy, math, sys, os, json, numpy as np
sys.path[:0] = [os.environ.get('LIBDIR', '/tmp/rig')]
from mathutils import Vector, Quaternion, Matrix
from library import *
V = lambda p: Vector([float(q) for q in p])
def basis(a, b): a = a.normalized(); b = (b - a * b.dot(a)).normalized(); c = a.cross(b); return Matrix((a, b, c)).transposed()
def turn(a0, b0, a, b): return (basis(a, b) @ basis(a0, b0).transposed()).to_quaternion()
def flip(st): # the clip in a mirror
    L, d = st; o = lambda n: n[:-2] + {'_l': '_r', '_r': '_l'}[n[-2:]] if n[-2:] in ('_l', '_r') else n; return {b: Quaternion((L[o(b)].w, L[o(b)].x, -L[o(b)].y, -L[o(b)].z)) for b in L}, Vector((-d.x, d.y, d.z))
UP = dict(root=None, pelvis='root', spine='pelvis', chest='spine', neck='chest', head='neck')
for c in 'LR': UP |= {'arm' + c: 'chest', 'fore' + c: 'arm' + c, 'hand' + c: 'fore' + c, 'leg' + c: 'pelvis', 'shin' + c: 'leg' + c, 'foot' + c: 'shin' + c, 'toe' + c: 'foot' + c}
class Body:
    def __init__(s, J, lib, hand=None):
        h = s.head = {'root': Vector((0, 0, J['floor']))}; s.lib = lib; s.J = J
        for b in ('pelvis', 'spine', 'chest', 'neck', 'head'): h[b] = V(J[b])
        for c in 'LR':
            for b, k in (('arm', 'sh'), ('fore', 'el'), ('hand', 'wr'), ('leg', 'hip'), ('shin', 'kn'), ('foot', 'an'), ('toe', 'toe')): h[b + c] = V(J[k + c])
        s.up = dict(UP); s.order = list(UP); s.tip = {c: V(J['tip' + c]) for c in 'LR'}; s.dir = {}
        for c in 'LR':
            s.dir['arm' + c] = h['fore' + c] - h['arm' + c]; s.dir['fore' + c] = h['hand' + c] - h['fore' + c]; s.dir['leg' + c] = h['shin' + c] - h['leg' + c]; s.dir['shin' + c] = h['foot' + c] - h['shin' + c]
        s.thumb = {c: V(J.get('thumb' + c, (0, -1, 0))) for c in 'LR'}; s.hinge = {}
        for c, m in (('L', 1), ('R', -1)): # the axis the elbow bends about
            q = s.dir['arm' + c].normalized().cross(s.dir['fore' + c].normalized()); s.hinge[c] = q.normalized() if q.length > .25 else (s.dir['arm' + c].normalized().cross(Vector((0, -1, 0))) + q).normalized()
        R = lib.rest; s.k = (s.dir['legL'].length + s.dir['shinL'].length) / ((R['calf_l'] - R['thigh_l']).length + (R['foot_l'] - R['calf_l']).length); s.hand = hand
        if hand: s.order.append('weapon'); s.up['weapon'] = 'hand' + hand; h['weapon'] = V(J['grip']); s.way = V(J['way']).normalized()
    def wear(s, st, p):
        """p: feet, out (degrees the arms are held off), swing 0..1 (the weapon out of the fist's thumb side, or as it hangs)"""
        lib, h, up, k = s.lib, s.head, s.up, s.k; W, P = lib.stand(st); R = lib.rest; D, pos = {}, {}
        def put(b, q, at=None): D[b] = q; pos[b] = at if at is not None else pos[up[b]] + D[up[b]] @ (h[b] - h[up[b]])
        side = (('L', '_l', 1), ('R', '_r', -1)); put('root', Quaternion(), h['root'].copy()); place = h['pelvis'] + (P['pelvis'] - R['pelvis']) * k + Z * p.get('up', 0); goals = {}; J = s.J; wide = J.get('wide', 0)
        for c, e, m in side:
            goals[c] = h['foot' + c] + ((p['feet'][c] if 'feet' in p else P['foot' + e]) - R['foot' + e]) * k - Vector((m * J.get('narrow', 0), 0, 0)) + Z * p.get('up', 0); hip = place + W['pelvis'] @ (h['leg' + c] - h['pelvis'])
            goals[c].z = max(goals[c].z, h['foot' + c].z * .9) # no foot in the ground
            long = (s.dir['leg' + c].length + s.dir['shin' + c].length) * .994; v = hip - goals[c]; over = v.z - math.sqrt(max(0, long * long - v.x * v.x - v.y * v.y)); place.z -= SOFT * math.log(1 + math.exp(min(60, over / SOFT)))
        put('pelvis', W['pelvis'], place); put('spine', W['spine_01'].slerp(W['spine_02'], .5)); put('chest', W['spine_03']); put('neck', W['neck_01']); put('head', W['Head'])
        for c, e, m in side:
            sh = pos['chest'] + D['chest'] @ (h['arm' + c] - h['chest']) + (P['upperarm' + e] - P['spine_03'] - W['spine_03'] @ (R['upperarm' + e] - R['spine_03'])) * k
            du, df = (P['lowerarm' + e] - P['upperarm' + e]).normalized(), (P['hand' + e] - P['lowerarm' + e]).normalized(); off = D['chest'] @ (X * m); a = rad(p.get('out', J.get('out', 10))) * max(0, 1 - max(0, du.dot(off)) * 1.4)
            du = (du + off * math.tan(a)).normalized(); hin = du.cross(df); hin = (hin + W['upperarm' + e] @ (Z * -m) * max(0, .3 - hin.length)).normalized()
            put('arm' + c, turn(s.dir['arm' + c], s.hinge[c], du, hin), sh); put('fore' + c, turn(s.dir['fore' + c], s.hinge[c], df, hin))
            hh, th = W['hand' + e] @ (X * m), W['hand' + e] @ -Y; q = turn(s.tip[c] - h['hand' + c], s.thumb[c], hh, th); put('hand' + c, q)
            w = q @ D['fore' + c].inverted(); v = Vector((w.x, w.y, w.z)); t = Quaternion((w.w, *(df * v.dot(df)))).normalized(); D['fore' + c] = Quaternion().slerp(t if t.w >= 0 else -t, .45) @ D['fore' + c]
            if c == s.hand:
                b = p.get('swing', 1.); f = (th + hh * .25).normalized(); g = turn(s.way, s.tip[c] - h['hand' + c] if abs((s.tip[c] - h['hand' + c]).normalized().dot(s.way)) < .9 else s.thumb[c], f, hh if abs((s.tip[c] - h['hand' + c]).normalized().dot(s.way)) < .9 else -hh); low = D['hand' + c] @ s.way; low = (low + V(p.get('aim', J.get('aim', (0, 0, -.6))))).normalized(); r = D['hand' + c]; r = (r @ s.way).rotation_difference(low) @ r; r = r.slerp(g, b) if b < 1 else g; d = r @ s.way; L_ = J.get('reach', 0); hz = pos['hand' + c].z + (D['hand' + c] @ (h['weapon'] - h['hand' + c])).z
                if L_ and hz + d.z * L_ < .015: # the point stays above the floor
                    z_ = max(-.98, min(.9, (.015 - hz) / L_)); f_ = Vector((d.x, d.y, 0)); f_ = f_.normalized() if f_.length > .05 else Vector((0, -1, 0)); r = d.rotation_difference(f_ * math.sqrt(1 - z_ * z_) + Vector((0, 0, z_))) @ r
                put('weapon', r)
            F = W['foot' + e]; hip = pos['pelvis'] + D['pelvis'] @ (h['leg' + c] - h['pelvis']); goal = goals[c]; l1, l2 = s.dir['leg' + c].length, s.dir['shin' + c].length; v = goal - hip; L = min(v.length, (l1 + l2) * .9985); v.normalize(); goal = hip + v * L
            pole = P['calf' + e] - (P['thigh' + e] + P['foot' + e]) * .5; pole = pole.normalized() * min(1, pole.length / .05) + W['thigh' + e] @ -Y * .35; pole = (pole - v * pole.dot(v)).normalized(); x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); knee = hip + v * x + pole * math.sqrt(max(0, l1 * l1 - x * x)); f0 = Vector((0, -1, 0)); un = Quaternion(Z, -m * J.get('toes', .15))
            put('leg' + c, turn(s.dir['leg' + c], f0, knee - hip, pole), hip); put('shin' + c, turn(s.dir['shin' + c], f0, goal - knee, pole)); put('foot' + c, F @ un); put('toe' + c, W['ball' + e] @ un)
        return D, pos
def skin(co, faces, body, J):
    """weights by the way through the body: a grid of filled cells, the shortest way from each bone"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import dijkstra; from scipy import ndimage as N; from scipy.spatial import cKDTree
    q = .016; lo = co.min(0) - 3 * q; n = np.ceil((co.max(0) - lo) / q).astype(int) + 3; full = np.zeros(n, bool); T = co[faces]; r = np.random.default_rng(1)
    e = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; m = np.maximum(3, (e / (q * q) * 9).astype(int)); i = np.repeat(np.arange(len(T)), m); a, b = r.random((2, len(i))); f = a + b > 1; a[f], b[f] = 1 - a[f], 1 - b[f]; p = T[i, 0] + (T[i, 1] - T[i, 0]) * a[:, None] + (T[i, 2] - T[i, 0]) * b[:, None]
    full[tuple(((p - lo) / q).astype(int).T)] = True; full = N.binary_fill_holes(full); id_ = np.full(n, -1); cells = np.argwhere(full); id_[full] = np.arange(len(cells)); I, K, Wt = [], [], []
    for d in np.ndindex(3, 3, 3):
        d = np.array(d) - 1
        if tuple(d) <= (0, 0, 0): continue
        t = id_[tuple((cells + d).T)]; ok = t >= 0; I.append(np.where(ok)[0]); K.append(t[ok]); Wt.append(np.full(ok.sum(), np.linalg.norm(d) * q))
    g = coo_matrix((np.concatenate(Wt), (np.concatenate(I), np.concatenate(K))), (len(cells),) * 2).tocsr(); mid = lo + (cells + .5) * q; tree = cKDTree(mid); h = body.head
    end = dict(pelvis=h['pelvis'].lerp(h['spine'], .8), spine=h['chest'], chest=h['neck'], neck=h['head'], head=V(J['top'])); bones = ['pelvis', 'spine', 'chest', 'neck', 'head']
    for c in 'LR': end |= {'arm' + c: h['fore' + c], 'fore' + c: h['hand' + c], 'hand' + c: body.tip[c], 'leg' + c: h['shin' + c], 'shin' + c: h['foot' + c], 'foot' + c: h['toe' + c], 'toe' + c: h['toe' + c] + Vector((0, -.05, 0))}; bones += [b + c for b in ('arm', 'fore', 'hand', 'leg', 'shin', 'foot', 'toe')]
    dist = np.empty((len(co), len(bones))); _, near = tree.query(co)
    for j, b in enumerate(bones):
        a, z = np.array(h[b]), np.array(end[b]); t = np.linspace(.12, .9, 14)[:, None]; seeds = np.unique(tree.query(a + (z - a) * t)[1]); dist[:, j] = dijkstra(g, False, seeds, min_only=True)[near]
    dist[~np.isfinite(dist)] = 9; fat = J.get('fat', {}); w = np.stack([1 / (dist[:, j] / fat.get(b.rstrip('LR'), 1) + .012) ** 5 for j, b in enumerate(bones)], 1)
    for c, s_ in (('L', 1), ('R', -1)): # the arms take nothing of the skirt they hang beside, the body nothing of the arms
        z, x = np.array(J['gap' + c]).T; o = np.argsort(z); lim = np.interp(co[:, 2], z[o], x[o]); arm = (co[:, 0] * s_ > lim) & (co[:, 2] < z.max()) & (co[:, 1] < J.get('back', 9)); down = co[:, 2] < z.max()
        for j, b in enumerate(bones):
            if b in ('arm' + c, 'fore' + c, 'hand' + c): w[down & ~arm, j] = 0
            else: w[arm, j] = 0
    w /= w.sum(1, keepdims=True); E = np.r_[faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]; A = coo_matrix((np.ones(len(E) * 2), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (len(co),) * 2).tocsr(); A.data[:] = 1; deg = np.asarray(A.sum(1)).ravel() + 1e-9
    for _ in range(J.get('soft', 6)): w = .5 * w + .5 * (A @ w) / deg[:, None]
    top = np.argsort(-w, 1)[:, 4:]; np.put_along_axis(w, top, 0, 1); return bones, w / w.sum(1, keepdims=True)
