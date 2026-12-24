"""Real movement for the elf: clips of the Universal Animation Library (CC0, art_src/units/goblin_warrior/input) carried over to her skeleton.
A clip is read as turns of the library's bones. Clips are cut, blended and layered there (Seq), and only then put on her (Real.wear), so every joint keeps the timing of the original.
Hers alone: the hand that takes an arrow from the quiver at her hip, the bow, the string and the arrow. Hair, cape and plaits hang as in rig.py."""
import math, numpy as np, bpy
from mathutils import Vector, Quaternion, Matrix
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../hyper_elf"))
from rig import Rig, turn, rad, BRACE, NOCK_Z, LIMB, ARROW
from elf import *
FPS = 60
BONES = ['root', 'pelvis', 'spine_01', 'spine_02', 'spine_03', 'neck_01', 'Head'] + [b + c for c in ('_l', '_r') for b in ('clavicle', 'upperarm', 'lowerarm', 'hand', 'thigh', 'calf', 'foot', 'ball')]
SOFT = .003; X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)); smooth = lambda t: (lambda t: t * t * t * (t * (6 * t - 15) + 10))(max(0., min(1., t)))
class Library:
    """turns against the T-pose, in the space of the parent bone"""
    def __init__(s, files, want):
        s.clips = {}; s.rest = None
        for f, names in zip(files, want):
            bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f); sc = bpy.context.scene; ro = [o for o in sc.objects if o.type == 'ARMATURE'][0]; fps = sc.render.fps; M = ro.matrix_world
            if s.rest is None:
                s.rest = {b: M @ ro.data.bones[b].head_local for b in BONES}; s.up = {b: ro.data.bones[b].parent.name if b != 'root' else None for b in BONES}
            R0 = {b: (M @ ro.data.bones[b].matrix_local).to_quaternion() for b in BONES}
            for n in names:
                a = next(q for q in bpy.data.actions if q.name == n or q.name.startswith(n + '_Arm') or q.name.startswith(n + '.')); ro.animation_data.action = a
                if a.slots: ro.animation_data.action_slot = a.slots[0]
                f0, f1 = a.frame_range; N = round((f1 - f0) / fps * FPS); out = []
                for i in range(N + 1):
                    t = f0 + (f1 - f0) * i / N; sc.frame_set(int(t), subframe=t % 1); W = {b: (M @ ro.pose.bones[b].matrix).to_quaternion() @ R0[b].inverted() for b in BONES}
                    out.append(({b: (W[s.up[b]].inverted() @ W[b] if s.up[b] else W[b]) for b in BONES}, M @ ro.pose.bones['pelvis'].head - s.rest['pelvis']))
                s.clips[n] = soften(out)
    def at(s, n, t, loop=False): # t in seconds
        c = s.clips[n]; N = len(c) - 1; q = t * FPS; q = q % N if loop else max(0, min(N, q)); i = min(int(q), N - 1); return mix(c[i], c[i + 1], q - i)
    def stand(s, st): # places and turns of all bones in the world
        L, d = st; W, P = {}, {}
        for b in BONES:
            u = s.up[b]; W[b] = W[u] @ L[b] if u else L[b].copy(); P[b] = P[u] + W[u] @ (s.rest[b] - s.rest[u]) if u else s.rest[b].copy()
            if b == 'pelvis': P[b] = s.rest[b] + d
        return W, P
def soften(c, w=(.06, .24, .4, .24, .06)): # the library holds straight lines between its keys: round off the corners
    N = len(c); out = []
    for i in range(N):
        q = {b: Quaternion((0, 0, 0, 0)) for b in BONES}; d = Vector()
        for j, a in enumerate(w):
            L, e = c[max(0, min(N - 1, i + j - 2))]; d += e * a
            for b in BONES: q[b] = q[b] + L[b] * (a if L[b].dot(c[i][0][b]) >= 0 else -a)
        out.append(({b: v.normalized() for b, v in q.items()}, d))
    return out
def mix(a, b, k): return ({n: a[0][n].slerp(b[0][n] if a[0][n].dot(b[0][n]) >= 0 else -b[0][n], k) for n in a[0]}, a[1].lerp(b[1], k))
def layer(base, now, first, amount=1., only=None): # what a clip does since its first frame, on top of another
    I = Quaternion(); L = {n: base[0][n] @ I.slerp(first[0][n].inverted() @ now[0][n], amount) if (only is None or n in only) else base[0][n] for n in base[0]}; return L, base[1] + (now[1] - first[1]) * amount
def bend(st, **more): # a lasting change of one joint, degrees about (x, y, z) of the world at rest
    L = dict(st[0])
    for n, (x, y, z) in more.items(): L[n] = L[n] @ (Quaternion(Z, rad(z)) @ Quaternion(X, rad(x)) @ Quaternion(Y, rad(y)))
    return L, st[1]
class Real(Rig):
    def __init__(s, lib):
        super().__init__(); h = s.head; s.lib = lib; s.k = ((h['shinL'] - h['legL']).length + (h['footL'] - h['shinL']).length) / ((lib.rest['calf_l'] - lib.rest['thigh_l']).length + (lib.rest['foot_l'] - lib.rest['calf_l']).length); s.quiver = VV_(to((XC - .205, .075, .165))); s.qd = Vector((.10, .52, -.85)).normalized()
    def wear(s, st, p):
        """p: on (fingers on the string), pull (0..1 or None: from how far apart the hands are), arrow (size, held how far from its nock, how much it lies along the quiver), take (how much the right hand follows path), path (place seen from her hips), feet {R, L: more (x, y, z)}, buzz, drop"""
        lib, h, up, k = s.lib, s.head, s.up, s.k; W, P = lib.stand(st); R = lib.rest; D, pos, scale = {}, {}, {}
        def put(b, q, at=None): D[b] = q; pos[b] = at if at is not None else pos[up[b]] + D[up[b]] @ (h[b] - h[up[b]])
        side = (('L', '_l', 1), ('R', '_r', -1)); goals = {c: ((p['feet'][c] if 'feet' in p else P['foot' + e]) - R['foot' + e]) * k + Vector((q * .049, h['footL'].y - .02, h['footL'].z)) for c, e, q in side}
        put('root', Quaternion(), h['root'].copy()); place = h['hips'] + (P['pelvis'] - R['pelvis']) * k; place.z += p.get('rise', .018)
        for c, e, q in side: # no higher than her legs reach, so that the feet stay where they stand
            hip = place + W['pelvis'] @ (h['leg' + c] - h['hips']); long = ((h['shin' + c] - h['leg' + c]).length + (h['foot' + c] - h['shin' + c]).length) * .994; v = hip - goals[c]; over = v.z - math.sqrt(max(0, long * long - v.x * v.x - v.y * v.y)); place.z -= SOFT * math.log(1 + math.exp(min(60, over / SOFT)))
        put('hips', W['pelvis'], place); put('spine', W['spine_01'].slerp(W['spine_02'], .5)); put('chest', W['spine_03']); put('neck', W['neck_01']); put('head', W['Head'])
        sh, el, fo, hh, th, hin, m = {}, {}, {}, {}, {}, {}, {'L': 1, 'R': -1}
        for c, e in (('L', '_l'), ('R', '_r')):
            sh[c] = pos['chest'] + D['chest'] @ (h['arm' + c] - h['chest']) + (P['upperarm' + e] - P['spine_03'] - W['spine_03'] @ (R['upperarm' + e] - R['spine_03'])) * k; el[c] = (P['lowerarm' + e] - P['upperarm' + e]).normalized(); fo[c] = (P['hand' + e] - P['lowerarm' + e]).normalized(); hh[c] = W['hand' + e] @ (X * m[c]); th[c] = W['hand' + e] @ -Y; hin[c] = W['upperarm' + e] @ (Z * -m[c])
        def arm(c):
            q = el[c].cross(fo[c]); q = (q + hin[c] * max(0, .3 - q.length)).normalized(); put('arm' + c, turn(s.dirs['arm' + c], s.hinge[c], el[c], q), sh[c]); put('pad' + c, D['chest'].slerp(D['arm' + c], .5), sh[c].copy()); put('fore' + c, turn(s.dirs['fore' + c], s.hinge[c], fo[c], q)); put('elbow' + c, D['arm' + c].slerp(D['fore' + c], .5))
        def fist(c, d, t): # d along the hand, t what runs through the closed fingers, toward the thumb
            d = (d - t * d.dot(t)).normalized(); q = turn(s.gr[c][0], s.gr[c][1], d, t); put('hand' + c, q); f = fo[c]; w = q @ D['fore' + c].inverted(); v = Vector((w.x, w.y, w.z)); tw = Quaternion((w.w, *(f * v.dot(f)))).normalized(); D['fore' + c] = Quaternion().slerp(tw if tw.w >= 0 else -tw, .5) @ D['fore' + c]
        grip = lambda c: pos['hand' + c] + D['hand' + c] @ (s.fist[c] - h['hand' + c])
        # the bow stands in her left fist; while the fingers are on the string it looks where the two hands point
        arm('L'); on = p.get('on', 0); lean = p.get('lean', 0); t = th['L']; hole = pos['foreL'] + D['foreL'] @ (h['handL'] - h['foreL']) + hh['L'] * (s.fist['L'] - h['handL']).length; free = sh['R'] + el['R'] * s.len['R'][0] + fo['R'] * s.len['R'][1]; line = (free + hh['R'] * .03 - hole).normalized(); aim = -line
        upright = (Z - aim * aim.z + aim.cross(Z) * -.10).normalized(); t = t.lerp(upright, on).normalized() if on else t
        if lean and on < 1: t = t.lerp((Z * .8 - Y * .6), lean * (1 - on)).normalized()
        fist('L', hh['L'].lerp(aim, on * .6), t); hole = grip('L'); w = t; sd = (-hh['L']).lerp(line, on); sd = (sd - w * sd.dot(w)).normalized(); B = turn(Z, Y, w, sd); put('bow', B, hole)
        apart = (P['hand_r'] - P['hand_l']).length; pull = p.get('pull'); pull = max(0, min(1, (apart - .37) / (.795 - .37))) if pull is None else pull; s.apart = apart; full = ARROW * .85 - BRACE; mid = hole + sd * (BRACE + full * pull) + w * .012; give = pull * rad(17); buzz = p.get('buzz', 0)
        for n, z, sg in (('U', 1, 1), ('D', -1, -1)):
            ax = B @ X; L = Quaternion(ax, -sg * give) @ B; put('limb' + n, L); tip = pos['limb' + n] + L @ (Vector((0, BRACE, z * NOCK_Z)) - Vector((0, 0, z * LIMB))); v = mid + ax * buzz * .02 - tip; put('str' + n, turn(Vector((0, 0, -z)), X, v, ax), tip); scale['str' + n] = (1, 1, v.length / NOCK_Z)
        shaft = (hole + w * .012 - mid).normalized(); take = p.get('take', 0); f = th['R'].copy(); d = hh['R'].copy(); pole = el['R'] - (el['R'] * s.len['R'][0] + fo['R'] * s.len['R'][1]) * .5 / s.len['R'][0]
        def lead(wr, a, pole): e1, e2 = s.reach('R', sh['R'], wr, pole); el['R'] = el['R'].slerp(e1, a) if a < 1 else e1; fo['R'] = fo['R'].slerp(e2, a) if a < 1 else e2
        if take: g = pos['hips'] + D['hips'] @ (p['path'] - h['hips']); q = D['hips'] @ -s.qd; dn = (Vector((0, .25, -1)) - q * q.dot(Vector((0, .25, -1)))).normalized(); dn = (dn + (D['hips'] @ -X) * -.2).normalized(); lead(g - dn * (s.fist['R'] - h['handR']).length, take, Vector((-.5, 1, .1))); a = p.get('along', take); f = f.slerp(q, a) if a < 1 else q; d = d.slerp(dn, a) if a < 1 else dn
        if on: lead(mid - shaft * (s.fist['R'] - h['handR']).length * .96 - w * .004, on, pole + Z * .05); f = f.lerp(w, on).normalized(); d = d.lerp(shaft, on).normalized()
        now = [el['R'], fo['R'], d, f]; C = D['chest']
        if on >= 1: s.last = [C.inverted() @ v for v in now]
        elif p.get('cling'): now = [v.slerp(C @ u, p['cling']) for v, u in zip(now, s.last)]; el['R'], fo['R'], d, f = now # the hand leaves the string, it does not jump off
        arm('R'); fist('R', d, f); pin = grip('R'); s.pin = pin; size, held, lie = p.get('arrow', (0, .12, 0)); A = p.get('point', aim); q = D['hips'] @ s.qd; q = q.slerp(A, 1 - lie).lerp(shaft, on).normalized(); put('arrow', turn(-Y, Z, q, w if abs(w.dot(q)) < .9 else X), pin.lerp(mid, on) - q * ARROW * held * (1 - on)); scale['arrow'] = (max(.001, size),) * 3
        s.info = dict(aim=aim, pull=pull, apart=apart)
        for c, e in (('L', '_l'), ('R', '_r')):
            F = W['foot' + e]; un = Quaternion(Z, -m[c] * PHI); goal = goals[c]
            hip = pos['hips'] + D['hips'] @ (h['leg' + c] - h['hips']); l1, l2 = (h['shin' + c] - h['leg' + c]).length, (h['foot' + c] - h['shin' + c]).length; v = goal - hip; L = min(v.length, (l1 + l2) * .9985); v.normalize(); goal = hip + v * L
            pole = P['calf' + e] - (P['thigh' + e] + P['foot' + e]) * .5; pole = pole.normalized() * min(1, pole.length / .05) + (W['thigh' + e] @ -Y) * .35; pole = (pole - v * pole.dot(v)).normalized(); x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); knee = hip + v * x + pole * math.sqrt(max(0, l1 * l1 - x * x)); f0 = s.fwd[c]
            put('leg' + c, turn(s.dirs['leg' + c], f0, knee - hip, pole), hip); put('shin' + c, turn(s.dirs['shin' + c], f0, goal - knee, pole)); put('knee' + c, D['leg' + c].slerp(D['shin' + c], .5)); put('foot' + c, F @ un); put('toe' + c, W['ball' + e] @ un)
        D['scale'] = scale; return D, pos
VV_ = lambda p: Vector([float(q) for q in p])
