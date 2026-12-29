"""Which clips each character wears. A play: t -> (state, p); p['swing'] 0 = the weapon hangs, 1 = it stands out of the fist."""
from anyrig import *
ramp = lambda t, a, b: smooth((t - a) / (b - a))
CL = {'UAL2.glb': ['Idle_No_Loop', 'Walk_Fwd_Loop', 'MonsterTransformation', 'Sword_Heavy_D', 'Sword_Heavy_A', 'Sword_Light_Combo', 'Zombie_Bite'], 'UAL1_Standard.glb': ['Idle_Loop', 'Walk_Formal_Loop', 'Spell_Simple_Shoot', 'Hit_Chest', 'Death01']}
def plays(who, lib):
    at = lib.at; clip = lambda n: (len(lib.clips[n]) - 1) / FPS; ogre = who == 'bone_ogre'; ID, WK, RD = ('Idle_No_Loop', 'Walk_Fwd_Loop', 'MonsterTransformation') if ogre else ('Idle_Loop', 'Walk_Formal_Loop', 'Spell_Simple_Shoot'); G = at(ID, 0)
    up = dict(spine_02=(-3, 0, 0), spine_03=(-4, 0, 0), Head=(-3, 0, 0))
    def idle(t): return bend(at(ID, t, True), **up), dict(swing=0)
    def walk(t): return bend(at(WK, t, True), **up), dict(swing=0)
    def cut(n, a, b, into=.14, back=.35, armed=True):
        long = b - a
        def f(t): return mix(mix(G, at(n, a + t), ramp(t, -into * .2, into)), G, ramp(t, long - back, long)), dict(swing=ramp(t, 0, .22) * (1 - ramp(t, long - .4, long)) if armed else 0)
        return f, long
    def hit(t): return mix(mix(G, at('Hit_Chest', t), ramp(t, 0, .06)), G, ramp(t, .3, .62)), dict(swing=0)
    def fall(t): return mix(G, at('Death01', t), ramp(t, 0, .2)), dict(swing=0)
    out = dict(idle=(idle, clip(ID), True), walk=(walk, clip(WK), True), hit=(hit, .62, False), fall=(fall, clip('Death01'), False), ready=(*cut(RD, 0, clip(RD), armed=False), False))
    if ogre: out |= dict(atk1=(*cut('Sword_Heavy_D', .2, min(2.1, clip('Sword_Heavy_D'))), False), atk2=(*cut('Sword_Heavy_A', 0, clip('Sword_Heavy_A')), False))
    else: out |= dict(atk1=(*cut('Sword_Light_Combo', 0, clip('Sword_Light_Combo')), False), atk2=(*cut('Zombie_Bite', 0, clip('Zombie_Bite'), armed=False), False))
    return out

from cast2 import ACT, clips, HOVER
import glob as _g
_old = plays
def pick(who): # the clips to read, by pack
    if who not in ACT: return CL
    u1 = {'Walk_Loop','Crouch_Fwd_Loop','Idle_Loop','Walk_Formal_Loop','Jog_Fwd_Loop','Sprint_Loop','Hit_Chest','Death01','Interact','Pistol_Aim_Neutral','Pistol_Shoot','Pistol_Reload','Dance_Loop','Driving_Loop','Spell_Simple_Enter','Spell_Simple_Shoot','Spell_Simple_Exit','Spell_Simple_Idle_Loop','Punch_Cross','Idle_Torch_Loop'}; c = clips(who); return {k: v for k, v in {'UAL1_Standard.glb': sorted(c & u1), 'UAL2.glb': sorted(c - u1)}.items() if v}
def plays(who, lib):
    if who not in ACT: return _old(who, lib)
    at = lib.at; clip = lambda n: (len(lib.clips[n]) - 1) / FPS; ID, WK, RD, AT = ACT[who]; from who import W as _w; AIM = Vector(_w[who].get('aim', (0, 0, -.6))); up = dict(spine_02=(-3, 0, 0), spine_03=(-4, 0, 0), Head=(-3, 0, 0)) if 'Zombie' not in ID else dict(spine_01=(-5, 0, 0), spine_02=(-9, 0, 0), spine_03=(-10, 0, 0), neck_01=(-5, 0, 0)); G = bend(at(ID, 0), **up)
    def loop(n): return lambda t: (bend(at(n, t, True), **up), dict(swing=0))
    def chain(ns, a=0, b=None, armed=1, into=.14, back=.3, spd=1.):
        T = [0]; [T.append(T[-1] + clip(n)) for n in ns]; b = b or T[-1]; long = (b - a) / spd
        def raw(t):
            t = min(max(t, 0), T[-1] - 1e-3); i = max(j for j in range(len(ns)) if T[j] <= t); st = at(ns[i], t - T[i])
            return mix(at(ns[i - 1], clip(ns[i - 1])), st, ramp(t - T[i], 0, .1)) if i and t - T[i] < .1 else st
        def f(t): return mix(mix(G, raw(a + t * spd), ramp(t, -into * .2, into)), G, ramp(t, long - back, long)), dict(swing=ramp(t, 0, .2) * (1 - ramp(t, long - .35, long)) if armed else 0)
        seg = [T[k + 1] - T[k] for k in range(len(ns))]; f.hits = [(max(.1, (T[k] - a) / spd), min(long, (T[k + 1] - a) / spd)) for k in range(len(ns)) if not ns[k].endswith('_Rec')]; f.hits = {'Shield_Dash': .47, 'Farm_PlantSeed': .8, 'Zombie_Bite': .42, 'Melee_Uppercut': .25, 'Shield_OneShot': .2}.get(ns[0], f.hits)
        return f, long
    def cast():
        a, b = clip('Spell_Simple_Enter'), clip('Spell_Simple_Shoot'); long = .3 + b + .45; E = at('Spell_Simple_Enter', a)
        def f(t): return mix(mix(mix(G, E, ramp(t, 0, .3)), at('Spell_Simple_Shoot', min(b, max(0, t - .3))), ramp(t, .27, .36)), G, ramp(t, long - .4, long)), dict(swing=0, aim=lean(ramp(t, .2, .38) * (1 - ramp(t, long - .45, long))))
        f.hits = .38; return f, long
    def lean(k): return tuple(AIM.lerp(Vector((0, -3.4, 3)), k))
    def lift():
        T = lambda t: flip(at('Idle_Torch_Loop', t, True))
        def f(t): k = ramp(t, 0, .4) * (1 - ramp(t, 1.0, 1.4)); return mix(G, T(t), k), dict(swing=0)
        f.hits = .45; return f, 1.4
    def thrust():
        b = clip('Punch_Cross'); long = b + .3
        def f(t): return mix(mix(G, at('Punch_Cross', max(0, t - .15)), ramp(t, 0, .2)), G, ramp(t, long - .35, long)), dict(swing=0, aim=tuple(AIM.lerp(Vector((0, -5, .2)), ramp(t, 0, .2) * (1 - ramp(t, long - .4, long)))))
        f.hits = .36; return f, long
    def fire():
        P, b = at('Pistol_Aim_Neutral', 0), clip('Pistol_Shoot'); t0 = .5; long = t0 + b + .55; A = Vector((0, -6, .1))
        def f(t):
            st = mix(G, P, ramp(t, 0, .34)); st = mix(st, at('Pistol_Shoot', min(b, max(0, t - t0))), ramp(t, t0 - .05, t0)); k = ramp(t, 0, .3) * (1 - ramp(t, long - .4, long)); r = ramp(t, t0, t0 + .06) * (1 - ramp(t, t0 + .1, t0 + .45))
            st = bend(st, spine_01=(-7 * r, 0, 0), spine_03=(-9 * r, 0, 0)); return mix(st, G, ramp(t, long - .42, long)), dict(swing=0, aim=tuple(AIM.lerp(A + Vector((0, 0, 2.6 * r)), k)))
        f.hits = t0; return f, long
    def bow(n):
        P, b = at('Bow_Aim_Neutral', .2), clip('Bow_Shoot'); r = clip('Bow_RapidShoot_Loop') if n > 1 else 0; t0 = .42; long = t0 + r * (n - 1) + b + .35
        def f(t):
            st = mix(G, P, ramp(t, 0, .32))
            if n > 1: st = mix(st, at('Bow_RapidShoot_Loop', max(0, t - t0), True), ramp(t, t0 - .05, t0 + .05))
            e = t0 + r * (n - 1); st = mix(st, at('Bow_Shoot', min(b, max(0, t - e))), ramp(t, e - .05, e + .05)); return mix(st, G, ramp(t, long - .4, long)), dict(swing=ramp(t, 0, .25) * (1 - ramp(t, long - .4, long)))
        f.hits = [t0 + .03 + r * k for k in range(n)]; return f, long
    def one(q): return fire() if q == 'fire' else lift() if q == 'lift' else thrust() if q == 'thrust' else cast() if q == 'cast' else bow(1) if q == 'shoot' else bow(2) if q == 'rapid' else chain(q[0].split('+'), *q[1:])
    def hit(t): return mix(mix(G, at('Hit_Chest', t), ramp(t, 0, .06)), G, ramp(t, .3, .62)), dict(swing=0)
    H0 = at('Hit_Chest', 0)
    if 'Zombie' in ID:
        def hit(t): return layer(G, at('Hit_Chest', t), H0, ramp(t, 0, .05) * (1 - ramp(t, .3, .62))), dict(swing=0)
    def fall(t): return mix(G, at('Death01', t), ramp(t, 0, .2)), dict(swing=0, aim=tuple(AIM.lerp(Vector((0, -1, -.5)), ramp(t, .25, .9))))
    out = dict(idle=(loop(ID), clip(ID), True), walk=(loop(WK), clip(WK), True), hit=(hit, .62, False), fall=(fall, clip('Death01'), False), ready=(*one(RD), False))
    for i, q in enumerate(AT): out[f'atk{i + 1}'] = (*one(q), False)
    if who in HOVER:
        hi, ln = HOVER[who]; TAU = 2 * math.pi; IL = 2.4
        def hang(t, l): s_ = bend(at(ID, t % clip(ID), True), pelvis=(l, 0, 0), thigh_l=(-14 - l * .3, 0, 0), calf_l=(34, 0, 0), thigh_r=(4 + l * .2, 0, 0), calf_r=(16, 0, 0), foot_l=(30, 0, 0), foot_r=(34, 0, 0)); return s_, dict(swing=0, up=hi + .02 * math.sin(t * TAU / IL))
        def air(fn, down=False):
            def f(t): st, p = fn(t); return st, p | dict(up=hi * (1 - (ramp(t, .1, .6) if down else 0)))
            f.hits = getattr(fn, 'hits', []); return f
        L0 = clip(ID); IL = L0; out = {k: (air(v[0], k == 'fall'), *v[1:]) for k, v in out.items()} | dict(idle=(lambda t: hang(t, 0), L0, True), walk=(lambda t: hang(t, ln), L0, True))
    return out
