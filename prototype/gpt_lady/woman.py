"""The base body: a grown woman of real proportions with clean faces, eyes, lashes, fingers, joints and skin weights (MakeHuman base mesh, CC0).
    w = Woman(folder)
    co = w.shape({'head-oval': .4, 'eye-scale-incr': .5, 'mouth-angles-up': .3})   # n x 3; one high, soles at z 0, looks to -y, HER left is +x. T-like stance, arms a little down
        'eye-...' without l-/r- in front moves both sides. All names: print(w.morphs)
    w.joints(co)            -> {'head': xyz, 'armL': xyz, ...} for exactly this shape
    w.faces('body')         -> (m x 4 vertices, m x 4 uv indices); groups: print(w.groups). A triangle repeats its last corner
    w.weights[i]            -> weight of vertex i for w.bones
'helper-hair', 'helper-skirt', 'helper-tights' are loose shells round the body: good starts for hair, skirt and tight clothes, with weights."""
import os, numpy as np
class Woman:
    def __init__(s, folder):
        z = np.load(os.path.join(folder, 'woman.npz')); s.v, s.f, s.ft, s.g, s.uv = z['v'], z['f'], z['ft'], z['g'], z['t']; s.groups = [str(q) for q in z['gn']]; s.weights = z['w']; s.bones = [str(q) for q in z['bones']]
        s._j = {str(n): [i for i in q if i >= 0] for n, q in zip(z['jn'], z['jv'])}; i, d, k = z['mi'], z['md'], z['mk']; s._m = {str(n): (i[k[a]:k[a + 1]], d[k[a]:k[a + 1]]) for a, n in enumerate(z['mn'])}
        s.morphs = sorted({n[2:] if n[:2] in ('l-', 'r-') else n for n in s._m})
    def shape(s, how={}):
        co = s.v.astype(float).copy()
        for n, a in how.items():
            for q in ([n] if n in s._m else ['l-' + n, 'r-' + n]): i, d = s._m[q]; co[i] += d * a
        return co
    def joints(s, co): return {n: co[i].mean(0) for n, i in s._j.items()}
    def faces(s, group): k = s.g == s.groups.index(group); return s.f[k], s.ft[k]
