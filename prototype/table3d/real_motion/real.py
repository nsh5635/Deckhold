"""Real movement for the elf: clips of the Universal Animation Library (CC0, art_src/units/goblin_warrior/input) carried over to her skeleton.
A clip is read as turns of the library's bones. Clips are cut, blended and layered there (Seq), and only then put on her (Real.wear), so every joint keeps the timing of the original.
Hers alone: the hand that takes an arrow from the quiver at her hip, the bow, the string and the arrow. Hair, cape and plaits hang as in rig.py."""
import math, numpy as np, bpy
from mathutils import Vector, Quaternion, Matrix
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../hyper_elf"))
from rig import Rig, turn, rad, BRACE, NOCK_Z, LIMB, ARROW
from elf import *
from library import *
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
