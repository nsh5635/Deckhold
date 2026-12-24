"""python build.py OUT: the fine mace knight -> OUT/knight.glb (shape, bones, moves), knight_color.webp, knight_orm.webp, knight_normal.webp, knight.json, knight.blend
Needs bpy, numpy, opencv. knight.py: shapes and materials. acts.py: the moves. rig.py: skeleton, poses, cloth."""
import sys, os, json, time, numpy as np, cv2, bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit, knight, mesh
from rig import Rig, frames
from acts import ACTS
from mathutils import Vector
OUT = os.path.abspath(sys.argv[1]); os.makedirs(OUT, exist_ok=True); fast = '--fast' in sys.argv; t0 = time.time()
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.fps = 30
M = kit.Model(); knight.build(M); ob, W, copy = (lambda S: mesh.make('knight', M))(S := M.sheet(2048))
if not fast:
    ao = np.clip(mesh.occlusion(ob, copy) * 1.12, 0, 1); legs = np.zeros(ao.shape, np.uint8); uv = np.empty(len(ob.data.loops) * 2, np.float32); ob.data.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2) * [1, -1] + [0, 1]
    for f in ob.data.polygons: # the skirt hangs over the thighs only while he stands; they must not keep its shade
        if max(W[f.vertices[0]], key=W[f.vertices[0]].get)[:3] in ('leg', 'kne', 'shi'): cv2.fillPoly(legs, [np.int32(np.round(uv[list(f.loop_indices)] * 1024))], 255)
    legs = cv2.dilate(legs, np.ones((3, 3), np.uint8)) / 255; ao = ao * (1 - legs) + np.maximum(ao ** .3, .82) * legs; a2 = cv2.resize(ao, (2048, 2048)); S['color'] = np.clip(S['color'] * (np.float32([.52, .42, .40]) + (1 - np.float32([.52, .42, .40])) * a2[..., None]), 0, 1); orm = np.dstack([a2, S['rough'], S['metal']]); q = lambda a: np.clip(a[..., ::-1] * 255 + .5, 0, 255).astype(np.uint8)
    n = S['normal'] * 2 - 1; n /= np.linalg.norm(n, axis=2, keepdims=True)
    for k, a, v in (('color', S['color'], 90), ('orm', orm, 84), ('normal', n * .5 + .5, 90)): cv2.imwrite(f'{OUT}/knight_{k}.webp', q(a), [cv2.IMWRITE_WEBP_QUALITY, v])
ob.data.materials.append(mesh.material(S)) if not fast else None
rig = Rig(M.shield_at); arm = bpy.data.armatures.new('bones'); ro = bpy.data.objects.new('knight_rig', arm); sc.collection.objects.link(ro); bpy.context.view_layer.objects.active = ro; bpy.ops.object.mode_set(mode='EDIT')
for b in rig.order: e = arm.edit_bones.new(b); e.head = rig.head[b]; e.tail = rig.head[b] + Vector((0, 0, .04)); e.roll = 0; e.parent = arm.edit_bones[rig.up[b]] if rig.up[b] else None
bpy.ops.object.mode_set(mode='OBJECT'); ob.parent = ro; ob.modifiers.new('bones', 'ARMATURE').object = ro; vg = {b: ob.vertex_groups.new(name=b) for b in rig.order}
for i, w in enumerate(W):
    for b, v in w.items(): vg[b].add([i], v, 'REPLACE')
keep = arm.bones['root'].matrix_local.to_quaternion(); ro.animation_data_create(); notes = {}
for pb in ro.pose.bones: pb.rotation_mode = 'QUATERNION'
from bpy_extras import anim_utils
for clip, mv in ACTS.items():
    ps = frames(rig, mv); act = bpy.data.actions.new(clip); act.use_fake_user = True; ro.animation_data.action = act; prev = {}
    for i, (D, pos) in enumerate(ps):
        for b in rig.order:
            pb = ro.pose.bones[b]; up = rig.up[b]; q = keep.inverted() @ ((D[up].inverted() @ D[b]) if up else D[b]) @ keep
            if b in prev and prev[b].dot(q) < 0: q.negate()
            prev[b] = q; pb.rotation_quaternion = q; pb.keyframe_insert('rotation_quaternion', frame=i)
            if b in rig.free: pb.location = keep.inverted() @ (D[up].inverted() @ (pos[b] - pos[up]) - (rig.head[b] - rig.head[up]) if up else pos[b] - rig.head[b]); pb.keyframe_insert('location', frame=i)
    n = len(ps) - 1; notes[clip] = {'len': round(n / 30, 3), 'hit': [round(h / 30, 3) for h in mv['hit']], 'loop': mv['loop'], 'stop': [round(h / 30, 3) for h in mv['stop']]}
json.dump(notes, open(f'{OUT}/knight.json', 'w'))
if not fast: bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/knight.blend', compress=True)
ob.data.materials.clear()
for o in sc.objects: o.select_set(o in (ro, ob))
bpy.ops.export_scene.gltf(filepath=f'{OUT}/knight.glb', export_format='GLB', use_selection=True, export_animations=True, export_animation_mode='ACTIONS', export_materials='NONE', export_optimize_animation_size=True, export_force_sampling=True, export_yup=True, export_skins=True, export_all_influences=False)
print('done', round(time.time() - t0), 's', os.path.getsize(f'{OUT}/knight.glb') // 1024, 'KB')
