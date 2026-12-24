"""The knight's moves, the ones chosen on the page ../knight_moves. Each play returns, for a moment t in seconds, the state of the body and what wear() should know."""
from wear import *
ramp = lambda t, a, b: smooth((t - a) / (b - a))
CLIPS = {'UAL2.glb': ['Idle_Shield_Loop', 'Sword_Heavy_Combo', 'Shield_OneShot', 'Sword_Block'], 'UAL1_Standard.glb': ['Walk_Formal_Loop', 'Sword_Attack', 'Hit_Chest', 'Death01']}
STAND = dict(spine_01=(-3, 0, 0), spine_02=(-4, 0, 0), spine_03=(-4, 0, 0), Head=(-2, 0, 0)); WALK = dict(spine_02=(-4, 0, 0), spine_03=(-6, 0, 0), Head=(-6, 0, 0)) # he holds himself straighter than the library's man (degrees, back is minus x)
LEAD, FAST = .16, 1.35 # before the row of blows: time to raise the mace; how much faster than the clip
ROW = [.17, 1.17, 2.60] # the clip's three blows
def plays(rig):
    lib = rig.lib; at = lib.at; clip = lambda n: (len(lib.clips[n]) - 1) / FPS
    guard = lambda t: (at('Idle_Shield_Loop', t, True), {}); idle = lambda t: (bend(guard(t)[0], **STAND), {}); G = guard(0)[0]
    def cut(n, t, a, b, into, back, speed=1., stop=None): # a clip from second a to b, out of the guard and into it again
        long = (b - a) / speed; st = at(n, a + min(t * speed, b - a)); return mix(mix(G, st, ramp(t, -into * .2, into)), G, ramp(t, long - back, long))
    def walk(t): return bend(at('Walk_Formal_Loop', t, True), **WALK), {}
    def ready(t): k = ramp(t, 0, .3); return mix(idle(0)[0], cut('Shield_OneShot', max(0, t - .22), 0, clip('Shield_OneShot'), .12, .3), k), {}
    def atk1(t): return cut('Sword_Attack', t, 0, 1.3, .12, .32), {}
    def atk2(t): return (mix(G, at('Sword_Heavy_Combo', 0), ramp(t, 0, LEAD)), {}) if t < LEAD else (mix(at('Sword_Heavy_Combo', (t - LEAD) * FAST), G, ramp(t, LEAD + 4.33 / FAST - .4, LEAD + 4.33 / FAST)), {})
    def block(t): return cut('Sword_Block', t, 0, .75, .06, .4), {}
    def hit(t):
        P = lib.stand(G)[1]; e = ramp(t, -.02, .07) * (1 - ramp(t, .10, .44)); L, d = layer(G, at('Hit_Chest', t * .8), lib.clips['Hit_Chest'][-1], ramp(t, -.02, .07)); return bend((L, d + Vector((0, .05, -.03)) * e), spine_02=(-8 * e, 0, 0), spine_03=(-7 * e, 0, 5 * e), Head=(-5 * e, 0, 0)), dict(feet=dict(L=P['foot_l'], R=P['foot_r']))
    def fall(t): return mix(G, at('Death01', t * 1.15), ramp(t, 0, .22)), {}
    return dict(idle=(idle, 2.5, True, []), guard=(guard, 2.5, True, []), walk=(walk, 4 / 3, True, []), ready=(ready, .22 + clip('Shield_OneShot'), False, [.32, .65]), atk1=(atk1, 1.3, False, [.433]), atk2=(atk2, LEAD + 4.33 / FAST, False, [LEAD + q / FAST for q in ROW]), block=(block, .75, False, []), hit=(hit, .6, False, []), fall=(fall, 2.4 / 1.15, False, []))
