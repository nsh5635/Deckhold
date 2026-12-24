"""Puts the library's clips on the knight: every joint keeps the timing of the original, his fist closes round the mace, the shield sits on the forearm, the feet stay where the clip plants them, the skirt hangs as in ../hyper_knight/rig.py."""
import os, sys; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, '../hyper_knight'), os.path.join(HERE, '../real_motion')]
import math, numpy as np
from mathutils import Vector, Quaternion
from library import *
from rig import Rig, turn
from knight import to
SHIELD = to((.75, 0, .1)); TOES = math.atan2(.03, .165) # where build.py parked the shield; how far his feet point outward at rest
class Wear(Rig):
    def __init__(s, lib):
        super().__init__(SHIELD); h, R = s.head, lib.rest; s.lib = lib
        s.k = ((h['shinL'] - h['legL']).length + (h['footL'] - h['shinL']).length) / ((R['calf_l'] - R['thigh_l']).length + (R['foot_l'] - R['calf_l']).length)
    def wear(s, st, p):
        """p: feet {R, L: place in the library's measure}, out: how far the arms are held off the armour (degrees)"""
        lib, h, up, k = s.lib, s.head, s.up, s.k; W, P = lib.stand(st); R = lib.rest; D, pos = {}, {}
        def put(b, q, at=None): D[b] = q; pos[b] = at if at is not None else pos[up[b]] + D[up[b]] @ (h[b] - h[up[b]])
        side = (('L', '_l', 1), ('R', '_r', -1)); put('root', Quaternion(), h['root'].copy()); place = h['hips'] + (P['pelvis'] - R['pelvis']) * k; goals = {}
        for c, e, m in side:
            goals[c] = h['foot' + c] + ((p['feet'][c] if 'feet' in p else P['foot' + e]) - R['foot' + e]) * k; hip = place + W['pelvis'] @ (h['leg' + c] - h['hips'])
            long = ((h['shin' + c] - h['leg' + c]).length + (h['foot' + c] - h['shin' + c]).length) * .994; v = hip - goals[c]; over = v.z - math.sqrt(max(0, long * long - v.x * v.x - v.y * v.y)); place.z -= SOFT * math.log(1 + math.exp(min(60, over / SOFT)))
        put('hips', W['pelvis'], place); put('spine', W['spine_01'].slerp(W['spine_02'], .5)); put('chest', W['spine_03']); put('head', W['neck_01'].slerp(W['Head'], .75))
        for c, e, m in side:
            sh = pos['chest'] + D['chest'] @ (h['arm' + c] - h['chest']) + (P['upperarm' + e] - P['spine_03'] - W['spine_03'] @ (R['upperarm' + e] - R['spine_03'])) * k
            du, df = (P['lowerarm' + e] - P['upperarm' + e]).normalized(), (P['hand' + e] - P['lowerarm' + e]).normalized(); off = D['chest'] @ (X * m); a = rad(p.get('out', OUT)) * max(0, 1 - max(0, du.dot(off)) * 1.4) # plate is thicker than a wooden man
            du = (du + off * math.tan(a)).normalized(); hin = du.cross(df); hin = (hin + W['upperarm' + e] @ (Z * -m) * max(0, .3 - hin.length)).normalized()
            put('arm' + c, turn(s.dirs['arm' + c], s.hinge[c], du, hin), sh); put('pad' + c, D['chest'].slerp(D['arm' + c], .55), sh.copy()); put('fore' + c, turn(s.dirs['fore' + c], s.hinge[c], df, hin)); put('elbow' + c, D['arm' + c].slerp(D['fore' + c], .5))
            hh, th = W['hand' + e] @ (X * m), W['hand' + e] @ -Y; g = s.G[c]; th = (th + hh * .25).normalized() if c == 'R' else th; hh = (hh - th * hh.dot(th)).normalized(); q = turn(g['h'], g['t'], hh, th); put('hand' + c, q)
            w = q @ D['fore' + c].inverted(); v = Vector((w.x, w.y, w.z)); t = Quaternion((w.w, *(df * v.dot(df)))).normalized(); D['fore' + c] = Quaternion().slerp(t if t.w >= 0 else -t, .45) @ D['fore' + c]
            for b in ('grip1', 'grip2', 'thumb'): put(b + c, D['hand' + c])
            if c == 'L': s.look, s.top = W['hand_l'] @ Z, W['hand_l'] @ -Y
            F = W['foot' + e]; un = Quaternion(Z, -m * TOES); hip = pos['hips'] + D['hips'] @ (h['leg' + c] - h['hips']); goal = goals[c]; l1, l2 = (h['shin' + c] - h['leg' + c]).length, (h['foot' + c] - h['shin' + c]).length; v = goal - hip; L = min(v.length, (l1 + l2) * .9985); v.normalize(); goal = hip + v * L
            pole = P['calf' + e] - (P['thigh' + e] + P['foot' + e]) * .5; pole = pole.normalized() * min(1, pole.length / .05) + W['thigh' + e] @ -Y * .35; pole = (pole - v * pole.dot(v)).normalized(); x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); knee = hip + v * x + pole * math.sqrt(max(0, l1 * l1 - x * x)); f0 = Vector((0, -1, 0))
            put('leg' + c, turn(s.dirs['leg' + c], f0, knee - hip, pole), hip); put('shin' + c, turn(s.dirs['shin' + c], f0, goal - knee, pole)); put('knee' + c, D['leg' + c].slerp(D['shin' + c], .5)); put('foot' + c, F @ un); put('toe' + c, W['ball' + e] @ un)
        put('weapon', D['handR']); look, top = s.look, s.top; mid = pos['foreL'] + (pos['handL'] - pos['foreL']) * .62; fist = pos['handL'] + D['handL'] @ (s.G['L']['at'] - h['handL']); mid = mid.lerp(fist, .45)
        put('shield', turn(Vector((0, -1, 0)), Z, look, top), mid + look * max(.062, (fist - mid).dot(look) + .052)); return D, pos
OUT = 14
