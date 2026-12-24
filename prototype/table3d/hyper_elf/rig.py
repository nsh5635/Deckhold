"""Skeleton, poses, bow and hanging things of the elf archer. Built on the way the knight's rig works (../hyper_knight/rig.py)."""
import math, numpy as np
from mathutils import Vector, Quaternion, Matrix, Euler
from elf import *
from canon import PHI
U = 1 / 900; rad = math.radians; VV = lambda p: Vector([float(q) for q in p]); way = lambda v: Vector((v[0], -v[1], v[2])).normalized()
deg = lambda e: Euler((rad(e[0]), rad(e[2]), rad(e[1])), 'YXZ').to_quaternion()
def basis(a, b): a = a.normalized(); b = (b - a * b.dot(a)).normalized(); return Matrix((a, b, a.cross(b))).transposed()
def turn(a0, b0, a, b): return (basis(a, b) @ basis(a0, b0).transposed()).to_quaternion()
BK = 1.05 * S; BRACE = .1615 * BK; NOCK_Z = .5735 * BK; LIMB = .16 * BK  # the bow: string behind the grip, height of the nocks, where a limb starts to bend
ARROW = .74 * S
class Rig:
    def __init__(s):
        h = s.head = {k: VV(J[k]) for k in ('root', 'hips', 'spine', 'chest', 'neck', 'head')}; up = s.up = {'root': None, 'hips': 'root', 'spine': 'hips', 'chest': 'spine', 'neck': 'chest', 'head': 'neck'}; pel = VV(to((XC, 0, 0)))
        shift = VV(J['shR']) - Vector((-J['sh'][0], J['sh'][1], J['sh'][2])); s.dirs, s.hinge = {}, {}
        for c in 'RL':
            arm = (lambda p: VV(p)) if c == 'L' else (lambda p: Vector((-p[0], p[1], p[2])) + shift); leg = (lambda p: VV(p)) if c == 'L' else (lambda p: Vector((2 * pel.x - p[0], p[1], p[2]))); a = PHI if c == 'L' else -PHI
            toe = VV(J['an']) + Quaternion((0, 0, 1), PHI) @ Vector((0, -.072 * S, -.085 * S)); s.fwd = getattr(s, 'fwd', {}); s.fwd[c] = Quaternion((0, 0, 1), a) @ Vector((0, -1, 0))
            for n, p, q in (('pad', arm(J['sh']), 'chest'), ('arm', arm(J['sh']), 'chest'), ('elbow', arm(J['el']), 'arm'), ('fore', arm(J['el']), 'arm'), ('hand', arm(J['wr']), 'fore'), ('leg', leg(J['hip']), 'hips'), ('knee', leg(J['kn']), 'leg'), ('shin', leg(J['kn']), 'leg'), ('foot', leg(J['an']), 'shin'), ('toe', leg(toe), 'foot')): h[n + c] = p; up[n + c] = q + (c if q not in ('chest', 'hips') else '')
            s.dirs['arm' + c] = (h['fore' + c] - h['arm' + c]).normalized(); s.dirs['fore' + c] = (h['hand' + c] - h['fore' + c]).normalized(); s.dirs['leg' + c] = (h['shin' + c] - h['leg' + c]).normalized(); s.dirs['shin' + c] = (h['foot' + c] - h['shin' + c]).normalized(); s.hinge[c] = s.dirs['arm' + c].cross(s.dirs['fore' + c]).normalized()
            s.fist = getattr(s, 'fist', {}); s.fist[c] = arm(J['fist']); m = 1 if c == 'L' else -1; g = (s.fist[c] - h['hand' + c]).normalized(); th = Quaternion((0, 0, 1), a) @ Vector((0, -1, 0)); s.gr = getattr(s, 'gr', {}); s.gr[c] = (g, (th - g * th.dot(g)).normalized()) # along the hand, and through the closed fingers to the front
            for i in range(4): h[f'b{c}{i}'] = VV(to(BR[c][i])); up[f'b{c}{i}'] = f'b{c}{i - 1}' if i else 'chest'
        s.nets = {}
        for n, fn, C, R, par in (('c', cape, COLS, ROWS, 'chest'), ('h', hair, HC, HR, 'head')):
            u, t = np.meshgrid(np.linspace(-1, 1, C), np.linspace(0, 1, R + 1), indexing='ij'); N = to(fn(u, t)); s.nets[n] = (N, C, R, par)
            for i in range(C):
                for j in range(R): h[f'{n}{i}_{j}'] = VV(N[i, j]); up[f'{n}{i}_{j}'] = par
        far = Vector((2, 0, .5)); s.park = far # the bow and the arrow rest beside her until they are posed
        for n, p, q in (('bow', far, 'root'), ('limbU', far + Vector((0, 0, LIMB)), 'bow'), ('limbD', far - Vector((0, 0, LIMB)), 'bow'), ('strU', far + Vector((0, BRACE, NOCK_Z)), 'root'), ('strD', far + Vector((0, BRACE, -NOCK_Z)), 'root'), ('arrow', far + Vector((.3, 0, 0)), 'root')): h[n] = p; up[n] = q
        s.order = list(up); s.free = {b for b in up if b in ('root', 'hips', 'padR', 'padL', 'armR', 'armL', 'bow', 'strU', 'strD', 'arrow') or b[0] in 'ch' and b[1].isdigit()}
        s.len = {c: ((h['fore' + c] - h['arm' + c]).length, (h['hand' + c] - h['fore' + c]).length) for c in 'RL'}
    def reach(s, c, sh, wrist, pole): # two bones to a point
        l1, l2 = s.len[c]; v = wrist - sh; L = min(max(v.length, abs(l1 - l2) + .02), (l1 + l2) * .999); v.normalize(); pole = (pole - v * pole.dot(v)).normalized(); x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); el = sh + v * x + pole * math.sqrt(max(0, l1 * l1 - x * x)); return (el - sh).normalized(), (sh + v * L - el).normalized()
    def pose(s, p):
        h, up, D, pos = s.head, s.up, {}, {}; scale = {}
        def put(b, q, at=None): D[b] = q; pos[b] = at if at is not None else pos[up[b]] + D[up[b]] @ (h[b] - h[up[b]])
        r = p['root']; R0 = deg((r[0], r[1], 0)); D['root'] = R0; pos['root'] = h['root'] + Vector((0, 0, r[2] * U)); k = p['hip']
        put('hips', R0 @ deg(p['body']), pos['root'] + R0 @ (h['hips'] - h['root'] + Vector((k[0], -k[1], k[2] + 18)) * U)); c = p['chest']; put('spine', D['hips'] @ deg([q * .45 for q in c])); put('chest', D['spine'] @ deg([q * .55 for q in c])); put('neck', D['chest'] @ deg([q * .4 for q in p['head']])); put('head', D['neck'] @ deg([q * .6 for q in p['head']]))
        aim = R0 @ way(p['aim'][:3]); pull = p['pull'][0]; hold = p['hold'][0]  # hold: how far the arms follow the bow instead of the given ways
        sh, el, fo, hand = {}, {}, {}, {}
        for c in 'RL':
            m = -1 if c == 'R' else 1; q = p[c]; du, df = R0 @ way(q[:3]), R0 @ way(q[3:]); lift = max(0, du.z + .25) * (1 - hold) + hold * .22; fwd = -du.y * (1 - hold)
            sh[c] = pos['chest'] + D['chest'] @ (h['arm' + c] - h['chest'] + Vector((-m * .016 * lift, -.012 * max(0, fwd) + (.024 * hold * pull if c == 'R' else 0), .018 * lift))); el[c] = du; fo[c] = df
        # the bow in her left hand
        gL, tL = s.gr['L']; gR, tR = s.gr['R']; w = R0 @ way(p['w'][:3]); sd = R0 @ way(p['w'][3:]) # where the upper limb points, and where the string lies
        if hold > 0:
            lat = aim.cross(Vector((0, 0, 1))).normalized(); near = (pos['head'] - sh['L']).dot(lat) + .030; lenL = sum(s.len['L']) * .975; wristL = sh['L'] + (aim + Vector((0, 0, .16)) + lat * max(-.5, min(.5, near / lenL))).normalized() * lenL; d1, d2 = s.reach('L', sh['L'], wristL, Vector((0, 0, -1)) + aim.cross(Vector((0, 0, 1))) * -.6); el['L'] = el['L'].lerp(d1, hold).normalized(); fo['L'] = fo['L'].lerp(d2, hold).normalized(); up_ = (Vector((0, 0, 1)) - aim * aim.z + aim.cross(Vector((0, 0, 1))) * -.10).normalized(); w = w.lerp(up_, hold).normalized(); sd = sd.lerp(-aim, hold).normalized()
        def arm(c):
            hint = s.dirs['arm' + c].rotation_difference(el[c]) @ s.hinge[c]; hin = el[c].cross(fo[c]); hin = (hin + hint * max(0, .25 - hin.length) * 2).normalized(); put('arm' + c, turn(s.dirs['arm' + c], s.hinge[c], el[c], hin), sh[c]); put('pad' + c, D['chest'].slerp(D['arm' + c], .5), sh[c].copy()); put('fore' + c, turn(s.dirs['fore' + c], s.hinge[c], fo[c], hin)); put('elbow' + c, D['arm' + c].slerp(D['fore' + c], .5))
        def fist(c, th, bend=None): # th: what runs through the closed fingers, toward the thumb
            df = fo[c]; a = math.acos(max(-1, min(1, th.dot(df)))); lo, hi = rad(40), rad(140); t = th
            if not lo < a < hi: side = (t - df * t.dot(df)).normalized(); a = min(hi, max(lo, a)); t = df * math.cos(a) + side * math.sin(a)
            hh = (df - t * df.dot(t)).normalized()
            if bend is not None: hh = hh.lerp(bend, .5); hh = (hh - t * hh.dot(t)).normalized()
            q = turn(s.gr[c][0], s.gr[c][1], hh, t); put('hand' + c, q); twist = q @ D['fore' + c].inverted(); v = Vector((twist.x, twist.y, twist.z)); tw = Quaternion((twist.w, *(df * v.dot(df)))).normalized(); D['fore' + c] = Quaternion().slerp(tw, .5) @ D['fore' + c]
        arm('L'); fist('L', w); hole = pos['handL'] + D['handL'] @ (s.fist['L'] - h['handL']); sd = (sd - w * sd.dot(w)).normalized(); B = turn(Vector((0, 0, 1)), Vector((0, 1, 0)), w, sd); put('bow', B, hole)
        # the string: the limbs give as it is drawn
        full = ARROW * .85 - BRACE; mid = hole + sd * (BRACE + full * pull) + w * .012; give = pull * rad(17); buzz = p['buzz'][0]
        for n, z, sg in (('U', 1, 1), ('D', -1, -1)):
            ax = B @ Vector((1, 0, 0)); L = Quaternion(ax, -sg * give) @ B; put('limb' + n, L); tip = pos['limb' + n] + L @ (Vector((0, BRACE, z * NOCK_Z)) - Vector((0, 0, z * LIMB))); to_ = mid + ax * buzz * .02; v = to_ - tip; put('str' + n, turn(Vector((0, 0, -z)), Vector((1, 0, 0)), v, ax), tip); scale['str' + n] = (1, 1, v.length / NOCK_Z)
        # her right hand: free, at the quiver behind her back, or on the string
        on = p['on'][0]
        nock = mid.copy(); shaft = (hole + w * .012 - nock).normalized()
        if on > 0: # three fingers round the string: the hand lies along the arrow, the string runs through the fingers
            wr = nock - shaft * (s.fist['R'] - h['handR']).length * .96 + w * -.004; pole = shaft.cross(w) * .75 - shaft * .75 - w * .15; d1, d2 = s.reach('R', sh['R'], wr, pole); el['R'] = el['R'].lerp(d1, on).normalized(); fo['R'] = fo['R'].lerp(d2, on).normalized()
        arm('R'); f = R0 @ way(p['f']); f = f.lerp(w, on).normalized(); fist('R', f, shaft if on > .5 else None); pin = pos['handR'] + D['handR'] @ (s.fist['R'] - h['handR'])
        # the arrow: in the fingers (turned about them), or on the string, or not there
        a = p['arrow']; spin = a[1]; held = R0 @ way(p['shaft']); side = held.cross(D['handR'] @ s.gr['R'][0]).normalized(); held = Quaternion(D['handR'] @ s.gr['R'][1], rad(spin)) @ held; gripAt = a[2]
        d = held.lerp(shaft, on).normalized(); at = pin.lerp(nock, on) - d * ARROW * gripAt * (1 - on); put('arrow', turn(Vector((0, -1, 0)), Vector((0, 0, 1)), d, w if abs(w.dot(d)) < .9 else Vector((1, 0, 0))), at); q = max(.001, a[0]); scale['arrow'] = (q, q, q); s.pin = pin
        for c in 'RL':
            m = -1 if c == 'R' else 1; q = p['f' + c]; yaw = rad(m * p['toes'][0 if c == 'R' else 1]); F = R0 @ Quaternion((0, 0, 1), yaw); ball = F @ Vector((0, -.072 * S, -.085 * S)); pitch = rad(q[3]); foot = F @ Quaternion((1, 0, 0), pitch); base = Vector((m * .045, .012, h['footL'].z))
            goal = pos['root'] + R0 @ (base + Vector((q[0] * m, -q[1], q[2])) * U)
            if pitch > 0: goal = goal + ball - foot @ Vector((0, -.072 * S, -.085 * S))
            hip = pos['hips'] + D['hips'] @ (h['leg' + c] - h['hips']); l1, l2 = (h['shin' + c] - h['leg' + c]).length, (h['foot' + c] - h['shin' + c]).length; v = goal - hip; L = min(v.length, (l1 + l2) * .9985); v.normalize(); goal = hip + v * L; pole = (F @ Vector((.05 * m, -1, 0))) * .7 + (D['hips'] @ Vector((.05 * m, -1, 0))) * .3; pole = (pole - v * pole.dot(v)).normalized()
            x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); knee = hip + v * x + pole * math.sqrt(max(0, l1 * l1 - x * x)); f0 = s.fwd[c]; put('leg' + c, turn(s.dirs['leg' + c], f0, knee - hip, pole), hip); put('shin' + c, turn(s.dirs['shin' + c], f0, goal - knee, pole)); put('knee' + c, D['leg' + c].slerp(D['shin' + c], .5)); unyaw = Quaternion((0, 0, 1), -m * PHI); put('foot' + c, foot @ unyaw); put('toe' + c, (F if pitch > 0 else foot) @ unyaw)
        D['scale'] = scale; return D, pos
    # -- hair, cape and plaits: nets and strings of points, held off her body
    def hang_all(s, poses, fps=30, sub=8):
        M = lambda q: np.array(q.to_matrix()); dt = 1 / fps / sub; g = np.array([0, 0, -6.0]); A = lambda v: np.array(v)
        def caps(D, pos): # (from, to, radius at both ends)
            hp = D['hips'] ; ch = D['chest']; o = lambda b, q, v: pos[b] + q @ VV(v); out = [(o('hips', hp, (0, .002, -.05)), o('spine', D['spine'], (0, -.004, .0)), .099, .074, 1), (o('spine', D['spine'], (0, -.004, 0)), o('chest', ch, (0, .004, .03)), .074, .080, 1), (o('chest', ch, (0, .012, .03)), o('chest', ch, (0, .016, .10)), .078, .062, 1), (o('chest', ch, (-.05, .018, .105)), o('chest', ch, (.05, .018, .105)), .045, .045, 1)]
            for c in 'RL': out += [(pos['leg' + c], pos['shin' + c], .055, .044, 0), (pos['shin' + c], pos['foot' + c], .044, .030, 0), (pos['arm' + c], pos['fore' + c], .030, .026, 2)]
            return [(A(a), A(b), r0, r1, k) for a, b, r0, r1, k in out]
        X = {}; Old = {}; last = None; out = []; info = {}
        for n, (N, C, R, par) in s.nets.items(): info[n] = (np.linalg.norm(np.diff(N, axis=1), axis=2), np.linalg.norm(np.diff(N, axis=0), axis=2))
        braids = {c: to(BR[c]) for c in 'RL'}
        def solve(n, home, cp, C, R):
            down, wide = info[n]; x = X[n]; v = (x - Old[n]) * (.985 if n == 'c' else .975); Old[n] = x.copy(); x = x + v + g * dt * dt; blow = getattr(s, 'wind', 0) * (1 if n == 'c' else .45); x[..., 1] += blow * dt * dt; k = np.array([1, .30, .10, .04, .02, .012, .008][:R + 1]) * (1 if n == 'c' else .8); x += (home - x) * k[None, :, None]
            for _ in range(5):
                x[:, 0] = home[:, 0]
                for j in range(R): d = x[:, j + 1] - x[:, j]; l = np.linalg.norm(d, axis=1, keepdims=True); e = d * (1 - down[:, j:j + 1] / l); x[:, j + 1] -= e * (.5 if j else 1); x[:, j] += e * (.5 if j else 0)
                d = x[1:] - x[:-1]; l = np.linalg.norm(d, axis=2, keepdims=True); w = wide[..., None]; e = np.where(l > w * 1.05, 1 - w * 1.05 / l, np.where(l < w * .72, 1 - w * .72 / l, 0)) * d * .5; e[:, 0] = 0; x[:-1] += e; x[1:] -= e
                push(x[:, 1:], cp, .008 if n == 'c' else .034, (0, 1) if n == 'c' else (1,)); x[..., 2] = np.maximum(x[..., 2], .014 if n == 'c' else .03)
            X[n] = x
        def push(x, cp, more, kinds):
            for a, b, r0, r1, k in cp:
                if k not in kinds: continue
                ab = b - a; t = np.clip(((x - a) @ ab) / (ab @ ab), 0, 1); q = x - a - t[..., None] * ab; l = np.linalg.norm(q, axis=-1); need = r0 + (r1 - r0) * t + more; hit = l < need; x[hit] = (a + t[..., None] * ab + q / (l[..., None] + 1e-6) * need[..., None])[hit]
        for D, pos in poses:
            cp = caps(D, pos); T = {n: (M(D[par]), A(pos[par])) for n, (N, C, R, par) in s.nets.items()}; T['b'] = (M(D['chest']), A(pos['chest']))
            if last is None:
                last = (cp, T)
                for n, (N, C, R, par) in s.nets.items(): X[n] = T[n][1] + (N - A(s.head[par])) @ T[n][0].T; Old[n] = X[n].copy()
                for c in 'RL': X['b' + c] = T['b'][1] + (braids[c] - A(s.head['chest'])) @ T['b'][0].T; Old['b' + c] = X['b' + c].copy()
            for k in range(1, sub + 1):
                f = k / sub; now = [(a0 + (a1 - a0) * f, b0 + (b1 - b0) * f, r0, r1, q) for (a0, b0, _, _, _), (a1, b1, r0, r1, q) in zip(last[0], cp)]; at = lambda n: (last[1][n][0] + (T[n][0] - last[1][n][0]) * f, last[1][n][1] + (T[n][1] - last[1][n][1]) * f)
                for n, (N, C, R, par) in s.nets.items(): m, o = at(n); solve(n, o + (N - A(s.head[par])) @ m.T, now, C, R)
                m, o = at('b')
                for c in 'RL':
                    n = 'b' + c; home = o + (braids[c] - A(s.head['chest'])) @ m.T; x = X[n]; v = (x - Old[n]) * .97; Old[n] = x.copy(); x = x + v + g * dt * dt; x[:, 1] += getattr(s, 'wind', 0) * .3 * dt * dt; x += (home - x) * np.array([1, .05, .02, .01, .006])[:, None]
                    for _ in range(4):
                        x[0] = home[0]
                        for j in range(4): d = x[j + 1] - x[j]; l = np.linalg.norm(d); e = d * (1 - np.linalg.norm(braids[c][j + 1] - braids[c][j]) / l); x[j + 1] -= e * (.5 if j else 1); x[j] += e * (.5 if j else 0)
                        push(x[1:], now, .010, (1,)); x[:, 2] = np.maximum(x[:, 2], .02)
                    X[n] = x
            last = (cp, T); out.append({n: q.copy() for n, q in X.items()})
        return out
    def hang(s, D, pos, X):
        for n, (N, C, R, par) in s.nets.items():
            x = X[n]; g = lambda q: np.concatenate([(q[1] - q[0])[None], q[2:] - q[:-2], (q[-1] - q[-2])[None]]); a, b = g(x), g(N)
            for i in range(C):
                for j in range(R): k = f'{n}{i}_{j}'; pos[k] = VV(x[i, j]); D[k] = turn(VV(N[i, j + 1] - N[i, j]), VV(b[i, j] + b[i, j + 1]), VV(x[i, j + 1] - x[i, j]), VV(a[i, j] + a[i, j + 1]))
        for c in 'RL':
            r = to(BR[c]); x = X['b' + c]; last = D['chest']
            for j in range(4): k = f'b{c}{j}'; now = last @ VV(r[j + 1] - r[j]); D[k] = now.rotation_difference(VV(x[j + 1] - x[j])) @ last; pos[k] = VV(x[j]); last = D[k]
def monotone(x, y, q):
    x, y = np.asarray(x, float), np.asarray(y, float); h = np.diff(x); d = np.diff(y) / h; m = np.zeros(len(x))
    for i in range(1, len(x) - 1): m[i] = 0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
    q = np.clip(q, x[0], x[-1]); i = int(np.clip(np.searchsorted(x, q) - 1, 0, len(x) - 2)); t = (q - x[i]) / h[i]; return y[i] * (1 + 2 * t) * (1 - t) ** 2 + m[i] * h[i] * t * (1 - t) ** 2 + y[i + 1] * t * t * (3 - 2 * t) + m[i + 1] * h[i] * t * t * (t - 1)
def smoothloop(x, y, q, n): x, y = np.asarray(x, float), np.asarray(y, float); X = np.r_[x[:-1] - n, x, x[1:] + n]; Y = np.r_[y[:-1], y, y[1:]]; i = int(np.searchsorted(X, q, side='right') - 1); h = X[i + 1] - X[i]; t = (q - X[i]) / h; m0, m1 = (Y[i + 1] - Y[i - 1]) / (X[i + 1] - X[i - 1]), (Y[i + 2] - Y[i]) / (X[i + 2] - X[i]); return Y[i] * (1 + 2 * t) * (1 - t) ** 2 + m0 * h * t * (1 - t) ** 2 + Y[i + 1] * t * t * (3 - 2 * t) + m1 * h * t * t * (t - 1)
LAG = {'chest': .5, 'head': 1.0}; SNAP = {'pull', 'on', 'arrow', 'buzz'}
def frames(rig, mv):
    rig.wind = mv.get('wind', 0); ks = mv['keys']; ts = [k[0] for k in ks]; n = ts[-1]; flat = {c: np.array([np.concatenate([np.ravel(x) for x in k[1][c]]) for k in ks], float) for c in ks[0][1]}
    def at(t):
        if mv['loop']: return {c: [smoothloop(ts, v[:, i], (t - LAG.get(c, 0)) % n, n) for i in range(v.shape[1])] for c, v in flat.items()}
        return {c: [monotone(ts, v[:, i], max(0, t - LAG.get(c, 0) * min(1, (n - t) / 3))) for i in range(v.shape[1])] for c, v in flat.items()}
    lead = 30; seq = [at(t) for t in (range(-n * 2, n + 1) if mv['loop'] else [0] * lead + list(range(n + 1)))]; ps = [rig.pose(p) for p in seq]; X = rig.hang_all(ps); k = n + 1; full = X; ps, Y = ps[-k:], [dict(q) for q in X[-k:]]
    if mv['loop']:
        b = 8
        for i in range(b + 1):
            f = i / b; j = n - b + i; other = full[-k - b + i] if i < b else full[-k]
            for q in Y[j]: Y[j][q] = Y[j][q] * (1 - f) + other[q] * f
    for (D, pos), x in zip(ps, Y): rig.hang(D, pos, x)
    return ps
