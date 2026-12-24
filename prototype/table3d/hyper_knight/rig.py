"""Skeleton, poses and cloth of the fine knight; build.py uses it. Everything is worked out in plain vectors, then handed to Blender as keys."""
import math, numpy as np
from mathutils import Vector, Quaternion, Matrix, Euler
from knight import J, GRIP, COLS, ROWS, TOP_, LOW_, bell
U = 1 / 900; rad = math.radians; VV = lambda p: Vector([float(q) for q in p]); mirror = lambda p: Vector((-p[0], p[1], p[2]))
way = lambda v: Vector((v[0], -v[1], v[2])).normalized()
deg = lambda e: Euler((rad(e[0]), rad(e[2]), rad(e[1])), 'YXZ').to_quaternion()
def basis(a, b): a = a.normalized(); b = (b - a * b.dot(a)).normalized(); return Matrix((a, b, a.cross(b))).transposed()
def turn(a0, b0, a, b): return (basis(a, b) @ basis(a0, b0).transposed()).to_quaternion() # what carries the pair a0, b0 to a, b
class Rig:
    def __init__(s, shield_at):
        h = s.head = {k: VV(J[k]) for k in ('root', 'hips', 'spine', 'chest', 'head')}; up = s.up = {'root': None, 'hips': 'root', 'spine': 'hips', 'chest': 'spine', 'head': 'chest'}
        G = {k: VV(v) for k, v in GRIP.items()}; s.G = {'R': G, 'L': {k: mirror(v) for k, v in G.items()}}
        for c in 'RL':
            f = (lambda p: VV(p)) if c == 'R' else (lambda p: mirror(VV(p)))
            for n, p, q in (('pad', 'sh', 'chest'), ('arm', 'sh', 'chest'), ('elbow', 'el', 'arm'), ('fore', 'el', 'arm'), ('hand', 'wr', 'fore'), ('leg', 'hip', 'hips'), ('knee', 'kn', 'leg'), ('shin', 'kn', 'leg'), ('foot', 'an', 'shin'), ('toe', 'toe', 'foot')): h[n + c] = f(J[p]); up[n + c] = q + (c if q not in ('chest', 'hips') else '')
            h['toe' + c] = f([J['an'][0] - .012, J['an'][1] - .076, .022]); g = s.G[c]
            for n, k, q in (('grip1', 'k1', 'hand'), ('grip2', 'k2', 'grip1'), ('thumb', 'th', 'hand')): h[n + c] = g[k]; up[n + c] = q + c
        h['weapon'] = s.G['R']['at']; up['weapon'] = 'handR'; h['shield'] = VV(shield_at); up['shield'] = 'chest'
        s.a = np.arange(COLS) / COLS * 2 * np.pi; s.z = np.linspace(TOP_, LOW_, ROWS + 1); rx, ry = bell(s.a[:, None], s.z[None, :]); s.N0 = np.stack([-np.sin(s.a)[:, None] * rx, .003 - np.cos(s.a)[:, None] * ry, np.broadcast_to(s.z, (COLS, ROWS + 1))], -1)
        for i in range(COLS):
            for j in range(ROWS): h[f'c{i}_{j}'] = VV(s.N0[i, j]); up[f'c{i}_{j}'] = 'hips'
        s.free = {b for b in up if b in ('root', 'hips', 'padR', 'padL', 'armR', 'armL', 'shield') or b[0] == 'c' and b[1].isdigit()}
        s.order = list(up); d = s.dirs = {}
        for c in 'RL': d['arm' + c] = (h['fore' + c] - h['arm' + c]).normalized(); d['fore' + c] = (h['hand' + c] - h['fore' + c]).normalized(); d['leg' + c] = (h['shin' + c] - h['leg' + c]).normalized(); d['shin' + c] = (h['foot' + c] - h['shin' + c]).normalized()
        s.hinge = {c: d['arm' + c].cross(d['fore' + c]).normalized() for c in 'RL'}
    def pose(s, p):
        h, up, D, pos = s.head, s.up, {}, {}
        def put(b, q, at=None): D[b] = q; pos[b] = at if at is not None else pos[up[b]] + D[up[b]] @ (h[b] - h[up[b]])
        r = p['root']; R0 = deg((r[0], r[1], 0)); D['root'] = R0; pos['root'] = h['root'] + Vector((0, 0, r[2] * U)); k = p['hip']
        put('hips', R0 @ deg(p['body']), pos['root'] + R0 @ (h['hips'] - h['root'] + Vector((k[0], -k[1], k[2])) * U)); c = p['chest']; put('spine', D['hips'] @ deg([q * .45 for q in c])); put('chest', D['spine'] @ deg([q * .55 for q in c])); put('head', D['chest'] @ deg(p['head']))
        for c in 'RL':
            m = -1 if c == 'R' else 1; q = p[c]; du, df = R0 @ way(q[:3]), R0 @ way(q[3:]); lift = max(0, du.z + .25); fwd = -du.y
            sh = pos['chest'] + D['chest'] @ (h['arm' + c] - h['chest'] + Vector((-m * .022 * lift, -.018 * max(0, fwd), .030 * lift))) # the collar bone goes along
            swing = s.dirs['arm' + c].rotation_difference(du); hint = swing @ s.hinge[c]; hin = du.cross(df); hin = (hin + hint * max(0, .25 - hin.length) * 2).normalized()
            put('arm' + c, turn(s.dirs['arm' + c], s.hinge[c], du, hin), sh); put('pad' + c, D['chest'].slerp(D['arm' + c], .55), sh.copy()); put('fore' + c, turn(s.dirs['fore' + c], s.hinge[c], df, hin)); put('elbow' + c, D['arm' + c].slerp(D['fore' + c], .5)); g = s.G[c]
            if c == 'R': # the fist closes across the haft; the wrist can only give so much
                w = R0 @ way(p['w']); a = math.acos(max(-1, min(1, w.dot(df)))); low, high = rad(44), rad(136)
                if not low < a < high: side = (w - df * w.dot(df)).normalized(); a = min(high, max(low, a)); w = df * math.cos(a) + side * math.sin(a)
                th = w
            else: look, top = R0 @ way(p['sh'][:3]), R0 @ way(p['sh'][3:]); palm = -look; palm = (palm - df * palm.dot(df)).normalized(); th = palm.cross(df)
            hh = (df - th * df.dot(th)).normalized(); q = turn(g['h'], g['t'], hh, th); put('hand' + c, q)
            twist = q @ D['fore' + c].inverted(); ax = df; v = Vector((twist.x, twist.y, twist.z)); t = Quaternion((twist.w, *(ax * v.dot(ax)))).normalized(); D['fore' + c] = Quaternion().slerp(t, .45) @ D['fore' + c] # half of the turn is in the forearm
            o = rad(p['g'][0]) * (1 if c == 'R' else .4) * m; put('grip1' + c, D['hand' + c] @ Quaternion(g['t'], o)); put('grip2' + c, D['grip1' + c] @ Quaternion(g['t'], o * .8)); put('thumb' + c, D['hand' + c] @ Quaternion(g['h'], o * .5))
            # the leg: hip and foot are given, the knee follows, over the toes
            q = p['f' + c]; yaw = rad(m * (16 if c == 'L' else 26)); F = R0 @ Quaternion((0, 0, 1), yaw); ball = F @ Vector((0, -.085, -.055)); pitch = rad(q[3]); foot = F @ Quaternion((1, 0, 0), pitch)
            goal = pos['root'] + R0 @ (h['foot' + c] - h['root'] + Vector((q[0] * m, -q[1], q[2])) * U)
            if pitch > 0: goal = goal + ball - foot @ Vector((0, -.085, -.055))
            hip = pos['hips'] + D['hips'] @ (h['leg' + c] - h['hips']); l1, l2 = (h['shin' + c] - h['leg' + c]).length, (h['foot' + c] - h['shin' + c]).length; v = goal - hip; L = min(v.length, (l1 + l2) * .998); v.normalize(); goal = hip + v * L; pole = (F @ Vector((.18 * m, -1, 0))) * .7 + (D['hips'] @ Vector((.3 * m, -1, 0))) * .3; pole = (pole - v * pole.dot(v)).normalized()
            x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); knee = hip + v * x + pole * math.sqrt(max(0, l1 * l1 - x * x)); f0 = Vector((0, -1, 0)); put('leg' + c, turn(s.dirs['leg' + c], f0, knee - hip, pole), hip); put('shin' + c, turn(s.dirs['shin' + c], f0, goal - knee, pole)); put('knee' + c, D['leg' + c].slerp(D['shin' + c], .5)); put('foot' + c, foot); put('toe' + c, F if pitch > 0 else foot)
        put('weapon', D['handR']); mid = pos['foreL'] + (pos['handL'] - pos['foreL']) * .62; look, top = R0 @ way(p['sh'][:3]), R0 @ way(p['sh'][3:]); fist = pos['handL'] + D['handL'] @ (s.G['L']['at'] - h['handL']); mid = mid.lerp(fist, .45); put('shield', turn(Vector((0, -1, 0)), Vector((0, 0, 1)), look, top), mid + look * max(.062, (fist - mid).dot(look) + .052)); return D, pos # in front of the fist that holds its strap
    # -- the skirt: a net of points hung from the hips, held off the legs
    def cloth(s, poses, fps=30, sub=10):
        N0 = s.N0; M = lambda q: np.array(q.to_matrix()); H = np.array(s.head['hips']); X = None; out = []; g = np.array([0, 0, -5.2]); dt = 1 / fps / sub; last = None
        # how near the resting cloth is to each leg: it is never pushed off further than that by a leg that hangs still
        rest = []
        for e in 'RL':
            for a, b in (('leg', 'shin'), ('shin', 'foot')): p, q = np.array(s.head[a + e]), np.array(s.head[b + e]); ab = q - p; t = np.clip(((N0 - p) @ ab) / (ab @ ab), 0, 1); rest.append(np.linalg.norm(N0 - p - t[..., None] * ab, axis=2) * .97)
        down = np.linalg.norm(np.diff(N0, axis=1), axis=2); round_ = np.linalg.norm(np.roll(N0, -1, 0) - N0, axis=2)
        for D, pos in poses:
            A, c = M(D['hips']), np.array(pos['hips']); caps = [(np.array(pos[a + e]), np.array(pos[b + e]), r0, r1) for e in 'RL' for a, b, r0, r1 in (('leg', 'shin', .108, .108), ('shin', 'foot', .104, .066))]
            if X is None: X = c + (N0 - H) @ A.T; O = X.copy(); last = (A, c, caps)
            for k in range(1, sub + 1):
                f = k / sub; At = last[0] + (A - last[0]) * f; ct = last[1] + (c - last[1]) * f; home = ct + (N0 - H) @ At.T; V = (X - O) * .985; O = X.copy(); X = X + V + g * dt * dt; X += (home - X) * np.array([1, .018, .0055, .0022])[None, :, None] # it was sewn as a bell
                for _ in range(5):
                    X[:, 0] = home[:, 0]
                    for j in range(ROWS): d = X[:, j + 1] - X[:, j]; l = np.linalg.norm(d, axis=1, keepdims=True); e = d * (1 - down[:, j:j + 1] / l); X[:, j + 1] -= e * (.5 if j else 1); X[:, j] += e * (.5 if j else 0)
                    d = np.roll(X, -1, 0) - X; l = np.linalg.norm(d, axis=2, keepdims=True); w = round_[..., None]; e = np.where(l > w * 1.06, 1 - w * 1.06 / l, np.where(l < w * .62, 1 - w * .62 / l, 0)) * d * .5; e[:, 0] = 0; X += e; X -= np.roll(e, 1, 0)
                    for (a0, b0, _, _), (a1, b1, r0, r1), far in zip(last[2], caps, rest):
                        a, b = a0 + (a1 - a0) * f, b0 + (b1 - b0) * f; ab = b - a; t = np.clip(((X - a) @ ab) / (ab @ ab), 0, 1); q = X - (a + t[..., None] * ab); l = np.linalg.norm(q, axis=2); need = np.minimum(r0 + (r1 - r0) * t, np.maximum(far, .066)); hit = (l < need); hit[:, 0] = False; X = np.where(hit[..., None], a + t[..., None] * ab + q / (l[..., None] + 1e-6) * need[..., None], X)
                    Q = (X - ct) @ At; over = np.maximum(0, Q[..., 2] - (N0 - H)[..., 2] - np.array([0, .012, .045, .095])); X -= over[..., None] * At[:, 2] # heavy cloth: it swings out but never turns up
                    X[..., 2] = np.maximum(X[..., 2], .012)
            last = (A, c, caps); out.append(X.copy())
        return out
    def hang(s, D, pos, X): # the net becomes turns of the cloth bones
        side = np.roll(X, -1, 0) - np.roll(X, 1, 0); s0 = np.roll(s.N0, -1, 0) - np.roll(s.N0, 1, 0)
        for i in range(COLS):
            for j in range(ROWS): b = f'c{i}_{j}'; pos[b] = VV(X[i, j]); D[b] = turn(VV(s.N0[i, j + 1] - s.N0[i, j]), VV(s0[i, j] + s0[i, j + 1]), VV(X[i, j + 1] - X[i, j]), VV(side[i, j] + side[i, j + 1]))
def monotone(x, y, q):
    x, y = np.asarray(x, float), np.asarray(y, float); h = np.diff(x); d = np.diff(y) / h; m = np.zeros(len(x)); m[0] = m[-1] = 0
    for i in range(1, len(x) - 1): m[i] = 0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
    q = np.clip(q, x[0], x[-1]); i = int(np.clip(np.searchsorted(x, q) - 1, 0, len(x) - 2)); t = (q - x[i]) / h[i]; return y[i] * (1 + 2 * t) * (1 - t) ** 2 + m[i] * h[i] * t * (1 - t) ** 2 + y[i + 1] * t * t * (3 - 2 * t) + m[i + 1] * h[i] * t * t * (t - 1)
def smoothloop(x, y, q, n): x, y = np.asarray(x, float), np.asarray(y, float); X = np.r_[x[:-1] - n, x, x[1:] + n]; Y = np.r_[y[:-1], y, y[1:]]; i = int(np.searchsorted(X, q, side='right') - 1); h = X[i + 1] - X[i]; t = (q - X[i]) / h; m0, m1 = (Y[i + 1] - Y[i - 1]) / (X[i + 1] - X[i - 1]), (Y[i + 2] - Y[i]) / (X[i + 2] - X[i]); return Y[i] * (1 + 2 * t) * (1 - t) ** 2 + m0 * h * t * (1 - t) ** 2 + Y[i + 1] * t * t * (3 - 2 * t) + m1 * h * t * t * (t - 1)
LAG = {'chest': .5, 'head': 1.0, 'L': .6, 'sh': .8} # the trunk leads, the rest comes a little later
def frames(rig, mv):
    ks = mv['keys']; ts = [k[0] for k in ks]; n = ts[-1]; flat = {c: np.array([np.concatenate([np.ravel(x) for x in k[1][c]]) for k in ks], float) for c in ks[0][1]}
    def at(t):
        if mv['loop']: return {c: [smoothloop(ts, v[:, i], (t - LAG.get(c, 0)) % n, n) for i in range(v.shape[1])] for c, v in flat.items()}
        return {c: [monotone(ts, v[:, i], max(0, t - LAG.get(c, 0) * min(1, (n - t) / 3))) for i in range(v.shape[1])] for c, v in flat.items()}
    lead = 24; seq = [at(t) for t in (range(-n * 2, n + 1) if mv['loop'] else [0] * lead + list(range(n + 1)))]; ps = [rig.pose(p) for p in seq]; X = rig.cloth(ps); k = n + 1; ps, Y = ps[-k:], X[-k:]
    if mv['loop']: # the last frames slide into the first
        b = 8
        for i in range(b + 1): f = i / b; j = n - b + i; Y[j] = Y[j] * (1 - f) + X[-k - b + i if i < b else -k] * f
    for (D, pos), x in zip(ps, Y): rig.hang(D, pos, x)
    return ps
