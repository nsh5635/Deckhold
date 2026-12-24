"""python3 build_table.py elf_real.blend out_dir : the elf for the table page, with fewer faces and 30 keys a second -> elf.glb. Her light still falls as on the full model."""
import bpy, sys
SRC, OUT = sys.argv[1:3]; FACES = dict(body=13000, cloth=2600, bow=2400); KEEP = {'idle', 'walk', 'guard', 'ready', 'atk1', 'hit', 'fall'}
bpy.ops.wm.open_mainfile(filepath=SRC); sc = bpy.context.scene; ro = bpy.data.objects['elf_rig']; ro.data.pose_position = 'REST'
for a in list(bpy.data.actions):
    if a.name not in KEEP: bpy.data.actions.remove(a)
fine = []
for n, want in FACES.items():
    ob = bpy.data.objects[n]; had = len(ob.data.polygons); full = ob.copy(); full.data = ob.data.copy(); full.modifiers.clear(); sc.collection.objects.link(full); fine.append(full); bpy.context.view_layer.objects.active = ob
    if had > want:
        m = ob.modifiers.new('less', 'DECIMATE'); m.ratio = want / had; bpy.ops.object.modifier_move_to_index(modifier='less', index=0); bpy.ops.object.modifier_apply(modifier='less')
        m = ob.modifiers.new('light', 'DATA_TRANSFER'); m.object = full; m.use_loop_data = True; m.data_types_loops = {'CUSTOM_NORMAL'}; m.loop_mapping = 'POLYINTERP_NEAREST'; bpy.ops.object.modifier_move_to_index(modifier='light', index=0); bpy.ops.object.modifier_apply(modifier='light')
    print(n, had, '->', len(ob.data.polygons))
for o in fine: bpy.data.objects.remove(o)
ro.data.pose_position = 'POSE'
for o in sc.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f'{OUT}/elf.glb', export_format='GLB', use_selection=True, export_animations=True, export_animation_mode='ACTIONS', export_frame_step=2, export_materials='NONE', export_optimize_animation_size=True, export_force_sampling=True, export_yup=True, export_skins=True, export_all_influences=False)
