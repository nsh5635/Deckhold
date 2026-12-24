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
