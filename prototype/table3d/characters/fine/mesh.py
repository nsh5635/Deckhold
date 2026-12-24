"""Joins the pieces of a kit.Model into one mesh, gives every face its right side, and lays occlusion into the pictures."""
import numpy as np, bpy, cv2
from mathutils import Vector
from knight import J
REF = {'wing': ('kn', (0, .01, 0)), 'elbow_wing': ('el', (0, .006, 0)), 'haute': ('sh', (.02, 0, 0)), 'palm': ('hd', (-.05, 0, 0))}
def faces(M, p):
    P, T = p['P'], p['T']; n = p['name']; A = np.array([P[t[0]] for t in T]); B, C = np.array([P[t[1]] for t in T]), np.array([P[t[2]] for t in T]); D = np.array([P[t[-1]] for t in T]); N = np.cross(B - D, C - A) if len(T[0]) == 4 else np.cross(B - A, C - A); c = (A + C) / 2
    if n in REF: ref = J[REF[n][0]] + REF[n][1]
    elif n.startswith('shield') and n != 'shield_rim' or n == 'armstrap': ref = M.shield_at + [0, .3, 0]
    elif p['flip'] == 'down': ref = P.mean(0) + [0, 0, 1]
    elif n.split('_in')[0] in ('mailskirt', 'green', 'drape', 'strip0', 'strip1', 'tail', 'coat', 'belt', 'baldric') or n.startswith('fauld'): ref = c * [0, 0, 1]
    else: ref = P.mean(0)
    s = (N * (c - ref)).sum(); bad = (s < 0) != (p['flip'] in ('in', 'back'))
    return [t[::-1] for t in T] if bad else T
def join(M, mirror=True):
    V, F, UV, W, copy = [], [], [], [], []; swap = lambda k: k[:-1] + 'L' if k[-1] == 'R' else k
    def sw(k): # the cloth: column c on the right becomes its mirror
        if k[0] == 'c' and k[1].isdigit(): c, r = k[1:].split('_'); return f'c{(-int(c)) % 14}_{r}'
        return swap(k)
    for p in M.pieces:
        T = faces(M, p); uv = M.uv(p); same = {b: a for a, b in p['weld']}; w = M.weights(p['P'], p['w'])
        for side in ((0, 1) if p['twin'] else (0,)):
            m = len(V); V += (p['P'] * ([-1, 1, 1] if side else 1)).tolist(); W += [{sw(k): v for k, v in q.items()} for q in w] if side else w
            for t in T:
                t2 = t[::-1] if side else t; F.append([m + same.get(i, i) for i in t2]); UV += [uv[i] for i in t2]; copy.append(side)
    ok = [i for i, f in enumerate(F) if len(set(f)) == len(f)]; loops = np.cumsum([0] + [len(f) for f in F]); UV = [u for i in ok for u in UV[loops[i]:loops[i + 1]]]; F = [F[i] for i in ok]; copy = [copy[i] for i in ok]
    used = sorted({i for f in F for i in f}); new = {o: i for i, o in enumerate(used)}; return [V[i] for i in used], [[new[i] for i in f] for f in F], np.array(UV, np.float32), [W[i] for i in used], np.array(copy)
def make(name, M):
    V, F, UV, W, copy = join(M); me = bpy.data.meshes.new(name); me.from_pydata(V, [], F); me.uv_layers.new(name='UVMap').data.foreach_set('uv', UV.ravel()); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    print(name, len(V), 'points', sum(len(f) - 2 for f in F), 'triangles'); return ob, W, copy
def image(name, a, color=False):
    h, w = a.shape[:2]; im = bpy.data.images.new(name, w, h, float_buffer=False); im.colorspace_settings.name = 'sRGB' if color else 'Non-Color'; q = np.ones((h, w, 4), np.float32); q[..., :3] = a if a.ndim == 3 else a[..., None]; im.pixels.foreach_set(q[::-1].ravel()); im.update(); im.pack(); return im
def material(S, ao=None):
    m = bpy.data.materials.new('fine'); m.use_nodes = True; nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    def tex(n, a, c=False): t = nt.nodes.new('ShaderNodeTexImage'); t.image = image(n, a, c); return t.outputs[0]
    nt.links.new(tex('color', np.clip(S['color'], 0, 1), True), b.inputs['Base Color']); nt.links.new(tex('rough', S['rough']), b.inputs['Roughness']); nt.links.new(tex('metal', S['metal']), b.inputs['Metallic']); nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tex('normal', S['normal']), nm.inputs['Color']); nt.links.new(nm.outputs[0], b.inputs['Normal']); return m
def occlusion(ob, copy, size=1024, samples=24): # how shut in each spot is; mirrored halves only cast
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = samples; keep = ob.data.copy(); one = bpy.data.objects.new('bake', keep); sc.collection.objects.link(one); import bmesh
    for o, drop in ((one, 1), ): bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(copy == drop)[0]], context='FACES'); bm.to_mesh(o.data); bm.free()
    rest = bpy.data.objects.new('rest', ob.data.copy()); sc.collection.objects.link(rest); bm = bmesh.new(); bm.from_mesh(rest.data); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(copy == 0)[0]], context='FACES'); bm.to_mesh(rest.data); bm.free(); ob.hide_render = True
    im = bpy.data.images.new('ao', size, size, float_buffer=True); m = bpy.data.materials.new('ao'); m.use_nodes = True; t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = im; m.node_tree.nodes.active = t; one.data.materials.clear(); one.data.materials.append(m)
    if sc.world is None: sc.world = bpy.data.worlds.new('w')
    sc.world.light_settings.distance = .10; bpy.ops.object.select_all(action='DESELECT'); one.select_set(True); bpy.context.view_layer.objects.active = one; sc.render.bake.margin = 4; bpy.ops.object.bake(type='AO')
    a = np.empty(size * size * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(size, size, 4)[::-1, :, 0]; [bpy.data.objects.remove(o) for o in (one, rest)]; ob.hide_render = False; return cv2.GaussianBlur(a, (0, 0), .8)
