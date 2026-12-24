"""python3 build.py [clips...] : joins parts, bow, quiver and arrow to the skeleton and writes elf_moves.glb, elf_moves.json, elf_moves.blend"""
import bpy, sys, json, time, numpy as np
from mathutils import Vector
import parts
from elf import *
from rig import Rig, frames, BK, ARROW, BRACE, NOCK_Z, LIMB
from acts import ACTS, QUIVER
t0 = time.time(); rig = Rig(); BOW = '/tmp/work/elf/bow.glb'
sets = {0: [], 1: [], 2: []}
for p, g, t, m, w in parts.OUT: sets[m].append((to(p), np.asarray(g), np.asarray(t, float), w))
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=BOW); o = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]; me = o.data; me.calc_loop_triangles()
P = np.array([(o.matrix_world @ v.co)[:] for v in me.vertices]) * 1.05 * S; G = np.array([q.vertices[:] for q in me.loop_triangles]); L = np.array([q.loops[:] for q in me.loop_triangles]); uv = np.array([q.uv[:] for q in me.uv_layers[0].data])[L]
string = (uv[:, :, 0].mean(1) > .78); Q = np.stack([P[:, 1], -P[:, 0], P[:, 2]], 1); park = np.array(rig.park[:]) # string behind (+y), upper limb up
use, i = np.unique(G[~string], return_inverse=True); q = Q[use]; f = np.clip((abs(q[:, 2]) - LIMB * .55) / (LIMB * 1.0), 0, 1); f = f * f * (3 - 2 * f); sets[2].append((q + park, i.reshape(-1, 3), uv[~string], [{'bow': 1 - a, 'limbU' if z > 0 else 'limbD': a} if a > 0 else {'bow': 1.} for a, z in zip(f, q[:, 2])]))
def tube(a, b, r, uvbox, n=6, bone=None, taper=1., rows=2):
    a, b = np.array(a, float), np.array(b, float); d = unit(b - a); x = unit(np.cross(d, [.3, 1, .2])); y = np.cross(d, x); th = np.arange(n) / n * 2 * np.pi; V, F, T = [], [], []
    for j in range(rows + 1): k = j / rows; V += [a + (b - a) * k + (x * np.cos(q) + y * np.sin(q)) * r * (1 + (taper - 1) * k) for q in th]
    uu = lambda i, j: (uvbox[0] + (uvbox[1] - uvbox[0]) * i / n, uvbox[2] + (uvbox[3] - uvbox[2]) * j / rows)
    for j in range(rows):
        for i in range(n): c, e = j * n + i, j * n + (i + 1) % n; F += [(c, e, e + n), (c, e + n, c + n)]; T += [(uu(i, j), uu(i + 1, j), uu(i + 1, j + 1)), (uu(i, j), uu(i + 1, j + 1), uu(i, j + 1))]
    for base, flip in ((0, 1), (rows * n, 0)):
        for i in range(1, n - 1): F.append((base, base + i + 1, base + i) if flip else (base, base + i, base + i + 1)); T.append((uu(0, 0),) * 3)
    sets[2].append((np.array(V), np.array(F), np.array(T), [{bone: 1.}] * len(V)))
unit = lambda q: np.asarray(q, float) / np.linalg.norm(q)
for sg, n in ((1, 'strU'), (-1, 'strD')): tip = park + [0, BRACE, sg * NOCK_Z]; tube(tip, tip * [1, 1, 0] + [0, 0, park[2]], .0009, (.82, .93, .2, .8), 5, n)
WOOD, GREEN, BRASS, CREAM = (.02, .10, .62, .84), (.05, .6, .47, .53), (.1, .6, .4265, .4285), (.82, .93, .2, .8)
def arrow(at, d, bone, tail=1., head=True): # from the nock along d
    at, d = np.array(at, float), unit(d); tube(at, at + d * ARROW * .95 * tail, .0021, WOOD, 6, bone); tube(at, at + d * .008, .0027, CREAM, 6, bone); x = unit(np.cross(d, [.2, .3, 1])); y = np.cross(d, x)
    for k in range(3):
        q = x * np.cos(k * 2.094) + y * np.sin(k * 2.094); a = at + d * .012; pts = np.array([a, a + q * .0125 + d * .004, a + q * .011 + d * .030, a + d * .052]); T = np.array([[(.2, .47), (.5, .47), (.5, .50)], [(.2, .47), (.5, .50), (.2, .53)]]); sets[2].append((pts, np.array([(0, 1, 2), (0, 2, 3)]), T, [{bone: 1.}] * 4))
    if head: tip = at + d * ARROW; b = at + d * ARROW * .93; pts = np.array([tip, b + x * .0062, b - x * .0062, b + y * .0026, b - y * .0026, b - d * .010]); F = np.array([(0, 1, 3), (0, 3, 2), (0, 2, 4), (0, 4, 1), (5, 3, 1), (5, 2, 3), (5, 4, 2), (5, 1, 4)]); sets[2].append((pts, F, np.tile([[(.2, .427), (.3, .427), (.3, .428)]], (8, 1, 1)).astype(float), [{bone: 1.}] * 6))
arrow(rig.head['arrow'][:], (0, -1, 0), 'arrow')
qd = unit([QUIVER[0], -QUIVER[1], QUIVER[2]]); qt = to((XC - .205, .075, .165)); tube(qt, qt + qd * .185, .0185, GREEN, 14, 'hips', .72, 6); tube(qt - qd * .002, qt + qd * .010, .0200, BRASS, 14, 'hips', 1., 1); tube(qt + qd * .150, qt + qd * .158, .0158, BRASS, 14, 'hips', 1., 1)
for dx, dy in ((.006, .004), (-.007, .003), (.001, -.008), (-.004, .009)): arrow(qt - qd * (.050 + dx) + np.array([dx, dy, 0]), qd, 'hips', .4, False)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.fps = 30; obs = []
arm = bpy.data.armatures.new('bones'); ro = bpy.data.objects.new('elf_rig', arm); sc.collection.objects.link(ro); bpy.context.view_layer.objects.active = ro; bpy.ops.object.mode_set(mode='EDIT')
for b in rig.order: e = arm.edit_bones.new(b); e.head = rig.head[b]; e.tail = rig.head[b] + Vector((0, 0, .04)); e.roll = 0; e.parent = arm.edit_bones[rig.up[b]] if rig.up[b] else None
bpy.ops.object.mode_set(mode='OBJECT')
for m, name in ((0, 'body'), (1, 'cloth'), (2, 'bow')):
    n = 0; V, F, T, W = [], [], [], []
    for p, g, t, w in sets[m]: V.append(p); F.append(g + n); T.append(t); W += w; n += len(p)
    V, F, T = map(np.concatenate, (V, F, T)); me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F.tolist()); me.uv_layers.new(name='UVMap').data.foreach_set('uv', T.astype(np.float32).ravel()); me.polygons.foreach_set('use_smooth', [True] * len(F)); ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob); obs.append(ob); ob.parent = ro; vg = {b: ob.vertex_groups.new(name=b) for b in rig.order}
    for i, w in enumerate(W):
        w = dict(sorted(w.items(), key=lambda q: -q[1])[:4]); k = sum(w.values())
        for b, q in w.items(): vg[b].add([i], q / k, 'REPLACE')
    if m < 2: # sew the pieces where they meet
        bpy.context.view_layer.objects.active = ob; ob.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=1e-5); bpy.ops.object.mode_set(mode='OBJECT'); ob.select_set(False)
    ob.modifiers.new('bones', 'ARMATURE').object = ro; print(name, len(me.vertices), 'points', len(me.polygons), 'faces')
keep = arm.bones['root'].matrix_local.to_quaternion(); ro.animation_data_create(); notes = {}; turn = lambda v: keep.inverted() @ v; print('ready', round(time.time() - t0), 's')
for pb in ro.pose.bones: pb.rotation_mode = 'QUATERNION'
for clip, mv in ACTS.items():
    if len(sys.argv) > 1 and clip not in sys.argv[1:]: continue
    ps = frames(rig, mv); act = bpy.data.actions.new(clip); act.use_fake_user = True; ro.animation_data.action = act; prev = {}; K = {}
    for i, (D, pos) in enumerate(ps):
        for b in rig.order:
            up = rig.up[b]; q = keep.inverted() @ ((D[up].inverted() @ D[b]) if up else D[b]) @ keep
            if b in prev and prev[b].dot(q) < 0: q.negate()
            prev[b] = q; K.setdefault((b, 'rotation_quaternion'), []).append(q[:])
            if b in rig.free: K.setdefault((b, 'location'), []).append(turn(D[up].inverted() @ (pos[b] - pos[up]) - (rig.head[b] - rig.head[up]) if up else pos[b] - rig.head[b])[:])
            if b in ('strU', 'strD', 'arrow'): k = D['scale'][b]; k = turn(Vector(k)); K.setdefault((b, 'scale'), []).append([abs(q) for q in k])
    slot = act.slots.new(id_type='OBJECT', name='elf') if hasattr(act, 'slots') and not act.slots else None
    if slot: ro.animation_data.action_slot = slot
    fc = lambda path, i: act.fcurve_ensure_for_datablock(ro, path, index=i) if hasattr(act, 'fcurve_ensure_for_datablock') else act.fcurves.new(path, index=i)
    for (b, ch), vals in K.items():
        vals = np.array(vals)
        for i in range(vals.shape[1]):
            c = fc(f'pose.bones["{b}"].{ch}', i); c.keyframe_points.add(len(vals)); c.keyframe_points.foreach_set('co', np.stack([np.arange(len(vals)), vals[:, i]], 1).astype(np.float32).ravel()); c.keyframe_points.foreach_set('interpolation', [1] * len(vals)); c.update()
    notes[clip] = {'len': round((len(ps) - 1) / 30, 3), 'hit': [round(q / 30, 3) for q in mv['hit']], 'loop': mv['loop'], 'stop': [round(q / 30, 3) for q in mv['stop']]}; print(clip, round(time.time() - t0), 's', flush=True)
json.dump(notes, open('elf_moves.json', 'w')); print(json.dumps(notes))
for o in sc.objects: o.select_set(o in (ro, *obs))
bpy.ops.export_scene.gltf(filepath='elf_moves.glb', export_format='GLB', use_selection=True, export_animations=True, export_animation_mode='ACTIONS', export_materials='NONE', export_optimize_animation_size=True, export_force_sampling=True, export_yup=True, export_skins=True, export_all_influences=False)
bpy.ops.wm.save_as_mainfile(filepath='elf_moves.blend', compress=True); print('done', round(time.time() - t0), 's')
