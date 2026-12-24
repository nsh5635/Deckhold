"""python3 build_real.py rig.blend out_dir [moves...] : puts the plays on the elf of rig.blend (made by build.py) and writes elf_real.glb and real.js"""
import sys, json, time, os, pickle
from plays import *
SRC, OUT, only = sys.argv[1], sys.argv[2], sys.argv[3:]; t0 = time.time(); CLIPS = [['Bow_Notch', 'Bow_Shoot'], ['Idle_Loop', 'Walk_Loop', 'Walk_Formal_Loop', 'Hit_Chest', 'Death01']]
I = os.environ.get('UAL', os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../art_src/units/goblin_warrior/input'))
lib = Library([f'{I}/UAL2.glb', f'{I}/UAL1_Standard.glb'], CLIPS); rig = Real(lib)
bpy.ops.wm.open_mainfile(filepath=SRC); sc = bpy.context.scene; sc.render.fps = FPS; ro = bpy.data.objects['elf_rig']; ro.animation_data_clear()
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
ro.animation_data_create(); keep = ro.data.bones['root'].matrix_local.to_quaternion(); back = keep.inverted(); notes = {}; report = {}
for n, (fn, long, loop, hits) in plays(rig).items():
    if only and n not in only: continue
    ps = record(rig, fn, long, loop, 2.3 if n == 'walk' else 0); act = bpy.data.actions.new(n); act.use_fake_user = True; ro.animation_data.action = act; prev, K = {}, {}
    for D, pos in ps:
        for b in rig.order:
            u = rig.up[b]; q = back @ ((D[u].inverted() @ D[b]) if u else D[b]) @ keep
            if b in prev and prev[b].dot(q) < 0: q.negate()
            prev[b] = q; K.setdefault((b, 'rotation_quaternion'), []).append(q[:])
            if b in rig.free: K.setdefault((b, 'location'), []).append((back @ (D[u].inverted() @ (pos[b] - pos[u]) - (rig.head[b] - rig.head[u]) if u else pos[b] - rig.head[b]))[:])
            if b in ('strU', 'strD', 'arrow'): K.setdefault((b, 'scale'), []).append([abs(q) for q in back @ Vector(D['scale'][b])])
    slot = act.slots.new(id_type='OBJECT', name='elf'); ro.animation_data.action_slot = slot
    for (b, ch), v in K.items():
        v = np.array(v)
        for i in range(v.shape[1]): c = act.fcurve_ensure_for_datablock(ro, f'pose.bones["{b}"].{ch}', index=i); c.keyframe_points.add(len(v)); c.keyframe_points.foreach_set('co', np.stack([np.arange(len(v)), v[:, i]], 1).astype(np.float32).ravel()); c.keyframe_points.foreach_set('interpolation', [1] * len(v)); c.update()
    notes[n] = {'len': round((len(ps) - 1) / FPS, 3), 'hit': [round(q, 3) for q in hits], 'loop': loop, 'stop': []}; report[n] = [({b: tuple(D[b]) for b in ('hips', 'chest', 'head', 'armR', 'foreR', 'handR', 'armL', 'foreL', 'footL', 'footR')}, {b: tuple(pos[b]) for b in ('hips', 'head', 'handR', 'handL', 'footL', 'footR', 'toeL', 'toeR')}) for D, pos in ps]; print(n, len(ps), 'frames', round(time.time() - t0), 's', flush=True)
pickle.dump(report, open(f'{OUT}/report.pkl', 'wb')); open(f'{OUT}/real.js', 'w').write('// lengths and moments of release in seconds, written by build_real.py\nexport const REAL = ' + json.dumps(notes, separators=(',', ':')) + ';\n')
for o in sc.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f'{OUT}/elf_real.glb', export_format='GLB', use_selection=True, export_animations=True, export_animation_mode='ACTIONS', export_materials='NONE', export_optimize_animation_size=True, export_force_sampling=True, export_yup=True, export_skins=True, export_all_influences=False)
bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/elf_real.blend', compress=True); print('done', round(time.time() - t0), 's')
