"""The least that build() does: the bare body, a few morphs, weights. Read it, then write your own."""
import bpy, os, sys, numpy as np
def build(name, folder):
    sys.path.insert(0, folder); from woman import Woman
    w = Woman(folder); co = w.shape({'head-oval': .5, 'chin-triangle': .3, 'eye-scale-incr': .5, 'mouth-angles-up': .25, 'neck-scale-vert-incr': .3}); J = w.joints(co)
    for g, c in (('body', (.80, .60, .50)), ('helper-l-eye', (.9, .9, .9)), ('helper-r-eye', (.9, .9, .9))):
        f, t = w.faces(g); used = np.unique(f); new = np.full(len(co), -1); new[used] = np.arange(len(used)); poly = [list(dict.fromkeys(q)) for q in new[f].tolist()]
        me = bpy.data.meshes.new(g); me.from_pydata(co[used].tolist(), [], poly); uv = me.uv_layers.new(name='uv'); k = 0
        for q, u in zip(f.tolist(), t.tolist()):
            for j in range(len(dict.fromkeys(q))): uv.data[k].uv = w.uv[u[j]]; k += 1
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); ob = bpy.data.objects.new(g, me); bpy.context.scene.collection.objects.link(ob)
        m = bpy.data.materials.new(g); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*c, 1); me.materials.append(m)
        for b, n in enumerate(w.bones):
            i = np.where(w.weights[used, b] > .004)[0]
            if len(i):
                vg = ob.vertex_groups.new(name=n)
                for a in i: vg.add([int(a)], float(w.weights[used[a], b]), 'REPLACE')
    return dict(joints={k: [float(q) for q in v] for k, v in J.items()}, head=J['head'], handR=J['handR'])
