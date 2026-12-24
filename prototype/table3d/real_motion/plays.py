"""The elf's moves, cut together from real ones. Each play returns, for a moment t in seconds, the state of the body and what bow and arrow do (see Real.wear)."""
import math
from real import *
DRAWN, HOLD = .80, .15; SHOT = DRAWN + HOLD   # the bow is drawn after .8 s, held for a breath, and let go
ramp = lambda t, a, b: smooth((t - a) / (b - a))
def plays(rig):
    lib = rig.lib; G = rig.quiver - rig.qd * .045; OUT = G - rig.qd * .20 + Vector((-.02, -.05, 0)); REST = VV_((-.20, .02, .53))
    def idle(t): # the weight goes slowly from one leg to the other while she breathes
        a = math.sin(t / 5 * 2 * math.pi); L, d = bend(lib.at('Idle_Loop', t, True), **IDLE); st = bend((L, d + Vector((-.012 + .022 * a, -.045, .004))), pelvis=(0, -2.2 - 1.6 * a, 1.5 * a), spine_02=(0, 1.6 + 1.2 * a, -1. * a), spine_03=(0, 1.4 + 1. * a, -1. * a), Head=(0, -.8 * a, 6 * math.sin(t / 5 * 2 * math.pi - .7))); return st, dict(lean=.55, feet=STAND)
    def walk(t): return bend(lib.at('Walk_Formal_Loop', t * PACE, True), **WALK), dict(lean=.55, rise=.012)
    def guard(t): return bend(lib.at('Idle_Loop', t, True), **GUARD), dict(lean=.55, rise=.010)
    def notch(q): # q: time in the clip
        take = ramp(q, .0, .17) * (1 - ramp(q, .36, .56)); a, b = ramp(q, .02, .20), ramp(q, .24, .46); path = REST.lerp(G, a).lerp(OUT, b); w = ramp(q, .45, .8); st = bend(lib.at('Bow_Notch', q), spine_01=(0, 0, TURN * w)); g = 1 - ramp(q, 0, .45); st = bend(st, **{n: tuple(x * g for x in v) for n, v in GUARD.items()})
        on = ramp(q, .50, .61); return st, dict(on=on, pull=None if on >= 1 else 0, take=take, along=ramp(q, .0, .17) * (1 - ramp(q, .40, .54)), path=path, arrow=(1 if q > .235 else 0, .12 * (1 - on), 1 - ramp(q, .34, .54)), lean=.55 * (1 - ramp(q, .1, .5)), rise=.010)
    def shoot(q):
        q = q if q < .3 else .3 + (q - .3) * .8 # she lets the bow down a little more slowly
        w = 1 - ramp(q, .15, .6); st = bend(lib.at('Bow_Shoot', q), spine_01=(0, 0, TURN * w)); g = ramp(q, .25, .67); st = bend(st, **{n: tuple(x * g for x in v) for n, v in GUARD.items()}); return st, dict(on=0, cling=1 - ramp(q, -.02, .13), pull=0, buzz=math.exp(-q * 11) * math.cos(q * 2 * math.pi * 14), lean=.55 * ramp(q, .25, .67), rise=.010)
    def clip(t): return t / DRAWN * .94 if t < DRAWN else .94 + (t - DRAWN)
    def atk1(t): return notch(clip(t)) if t < SHOT else shoot(t - SHOT)
    again = SHOT + .14; second = again + .66 + .10 # the hand goes straight back for the next arrow
    def atk2(t):
        if t < again: return atk1(t)
        if t >= second: return shoot(t - second)
        q = .10 + (t - again) / .66 * .84 if t < again + .66 else .94 + (t - again - .66); st, p = notch(q); k = ramp(t, again, again + .24); a, b = shoot(t - SHOT); p['buzz'] = b['buzz']; p['take'] *= k; p['along'] *= k; p['cling'] = b['cling'] if p['on'] < 1 else 0; return mix(a, st, k), p
    def hit(t): # the clip begins at the blow, bent back, and ends at rest; the blow goes a little further into her body
        b, p = guard(0); P = lib.stand(b)[1]; stay = dict(L=P['foot_l'], R=P['foot_r']); e = ramp(t, -.02, .08) * (1 - ramp(t, .10, .46)); L, d = layer(b, lib.at('Hit_Chest', t * .8), lib.clips['Hit_Chest'][-1], ramp(t, -.02, .07)); return bend((L, d + Vector((0, .055, -.03)) * e), spine_02=(-9 * e, 0, 0), spine_03=(-8 * e, 0, 6 * e), Head=(-6 * e, 0, 0)), dict(p, feet=stay)
    def fall(t): b, p = guard(0); k = ramp(t, 0, .22); p['lean'] = .55 * (1 - k); return mix(b, lib.at('Death01', t * 1.15), k), p
    def ready(t):
        a, p = idle(t); b, _ = guard(t - READY); k = ramp(t, .08, .85); B = lib.stand(b)[1]; feet = {}
        for c, e, u, v in (('L', 'foot_l', .10, .48), ('R', 'foot_r', .40, .82)): q = ramp(t, u, v); feet[c] = STAND[c].lerp(B[e], q) + Vector((0, 0, .11 * math.sin(math.pi * max(0, min(1, (t - u) / (v - u)))) ** 1.5))
        return mix(a, b, k), dict(p, feet=feet, rise=.018 - .008 * k)
    READY = 1.0
    return dict(idle=(idle, 5., True, []), walk=(walk, 4 / 3 / PACE, True, []), guard=(guard, 2.5, True, []), ready=(ready, READY, False, []), atk1=(atk1, SHOT + .77, False, [SHOT]), atk2=(atk2, second + .77, False, [SHOT, second]), hit=(hit, .65, False, []), fall=(fall, 2.4 / 1.15, False, []))
TURN = -7.7; PACE = 1.01
# the library's man stoops; she stands straight (degrees about x, y, z: back is minus x)
GUARD = dict(spine_02=(-4, 0, 0), spine_03=(-9, 0, 0), neck_01=(6, 0, 0), Head=(-14, 0, 0)); WALK = dict(spine_02=(-5, 0, 0), spine_03=(-9, 0, 0), neck_01=(5, 0, 0), Head=(-11, 0, 0)); IDLE = dict(GUARD, pelvis=(3, 0, 8), spine_03=(-10, 0, 0), Head=(-14, 0, -4))
STAND = dict(L=Vector((.115, -.03, .104)), R=Vector((-.085, .10, .104)))  # her feet at rest, in the library's measure
def record(rig, fn, long, loop, wind=0):
    n = 2 * round(long * FPS / 2); rig.wind = wind; T = lambda i: i / n * long
    seq = [fn(T(i)) for i in range(n + 1)]; ps = [rig.wear(*q) for q in seq]
    if loop: ps[-1] = ps[0]
    lead = (ps[:-1] * 2 if loop else [ps[0]] * 45); X = rig.hang_all(lead + ps, fps=FPS, sub=4); k = n + 1; Y = [dict(q) for q in X[-k:]]
    if loop:
        b = 16
        for i in range(b + 1):
            f = i / b; other = X[-k - b + i] if i < b else X[-k]
            for q in Y[n - b + i]: Y[n - b + i][q] = Y[n - b + i][q] * (1 - f) + other[q] * f
    out = [(dict(D), dict(pos)) for D, pos in ps]
    for (D, pos), x in zip(out, Y): rig.hang(D, pos, x)
    return out
