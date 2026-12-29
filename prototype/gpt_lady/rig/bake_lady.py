"""python3 bake_lady.py <lady_gpt.py> <name> <out folder> : one mesh, one picture. -> <name>.blend, <name>_color.png, _orm.png, _normal.png, joints.json"""
import bpy, bmesh, json, os, sys, numpy as np
SRC, NAME, OUT = sys.argv[1:4]; OUT = os.path.abspath(OUT); SIZE = int(sys.argv[4]) if len(sys.argv) > 4 else 2048; os.makedirs(OUT, exist_ok=True); D = os.path.dirname(os.path.abspath(SRC)); sys.path[:0] = [D, os.path.dirname(D)]
bpy.ops.wm.read_factory_settings(use_empty=True); told = __import__(os.path.splitext(os.path.basename(SRC))[0]).build(NAME, D); S = bpy.context.scene
json.dump({k: told[k] for k in ('joints', 'parents') if k in told}, open(f'{OUT}/joints.json', 'w'), default=lambda a: np.asarray(a).tolist())
me = [o for o in S.objects if o.type == 'MESH']; view = bpy.context.view_layer; HEAD = np.array(told['joints']['neck'])[2]
for o in list(S.objects):
    if o.type != 'MESH': bpy.data.objects.remove(o)
for o in me:
    view.objects.active = o
    for m in list(o.modifiers): bpy.ops.object.modifier_apply({'object': o}, modifier=m.name) if False else bpy.ops.object.modifier_apply(modifier=m.name)
    for u in o.data.uv_layers:
        if u.active_render: was = u.name; u.name = 'own'; [setattr(n, 'uv_map', 'own') for q in o.material_slots for n in q.material.node_tree.nodes if n.type in ('UVMAP', 'NORMAL_MAP', 'TANGENT') and n.uv_map == was] # the pictures must follow the new name
    if not o.data.uv_layers: o.data.uv_layers.new(name='own')
    o.data.transform(o.matrix_world); o.matrix_world.identity(); a = o.data.attributes.new('face_area', 'FLOAT', 'FACE'); g = o.name.lower(); pics = ' '.join(n.image.name.lower() for q in o.material_slots for n in q.material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image); near = ('face' in pics or 'iris' in pics or 'body' in g or 'head' in g or 'face' in g or 'skin' in g or 'eye' in g or 'lash' in g or 'brow' in g)
    c = np.array([p.center for p in o.data.polygons]); a.data.foreach_set('value', np.where(near & (c[:, 2] > HEAD) & (c[:, 1] < (-.02 if 'face' in pics else 0)), 3.6 if 'face' in pics else 2., 1.).astype('f4'))
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in me]; view.objects.active = me[0]
if len(me) > 1: bpy.ops.object.join()
o = view.objects.active; o.name = NAME; o.data.name = NAME; new = o.data.uv_layers.new(name='atlas'); o.data.uv_layers.active = new
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=.0015); bpy.ops.uv.average_islands_scale(); bm = bmesh.from_edit_mesh(o.data); uv = bm.loops.layers.uv['atlas']; big = bm.faces.layers.float['face_area']
for f in bm.faces:
    k = f[big]
    for l in f.loops: l[uv].uv = l[uv].uv * k # islands of the head are cut apart from the others by the threshold, a little stretch at the border does no harm
bmesh.update_edit_mesh(o.data); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(margin=.0025, rotate=True); bpy.ops.object.mode_set(mode='OBJECT')
S.render.engine = 'CYCLES'; S.cycles.samples = 1; S.cycles.use_denoising = False; S.render.bake.margin = 6; S.render.bake.use_pass_direct = S.render.bake.use_pass_indirect = False; S.render.bake.use_pass_color = True; P = {}
def bake(kind, name, plain=True):
    im = bpy.data.images.new(name, SIZE, SIZE, float_buffer=False); im.colorspace_settings.name = 'sRGB' if name in ('color', 'emit') else 'Non-Color'
    for s in o.material_slots: t = s.material.node_tree; n = t.nodes.new('ShaderNodeTexImage'); n.image = im; t.nodes.active = n; n.select = True
    bpy.ops.object.bake(type=kind); a = np.empty(SIZE * SIZE * 4, 'f4'); im.pixels.foreach_get(a); P[name] = a.reshape(SIZE, SIZE, 4)[::-1, :, :3].copy()
for s in o.material_slots:
    for n in s.material.node_tree.nodes: 
        if n.type == 'BSDF_PRINCIPLED' and not n.inputs['Metallic'].is_linked: s.material['metal'] = n.inputs['Metallic'].default_value; n.inputs['Metallic'].default_value = 0
bake('DIFFUSE', 'color'); bake('EMIT', 'emit'); bake('ROUGHNESS', 'rough'); bake('NORMAL', 'normal')
for s in o.material_slots: # the metal, sent through the emission
    t = s.material.node_tree
    for n in t.nodes:
        if n.type == 'BSDF_PRINCIPLED': v = s.material.get('metal', 0.); [t.links.remove(l) for l in list(n.inputs['Emission Color'].links) + list(n.inputs['Emission Strength'].links)]; n.inputs['Emission Color'].default_value = (v, v, v, 1); n.inputs['Emission Strength'].default_value = 1
bake('EMIT', 'metal'); from PIL import Image
to = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype('u1')); E = P['emit']; to(np.maximum(P['color'], E)).save(f'{OUT}/{NAME}_color.png'); to(P['normal']).save(f'{OUT}/{NAME}_normal.png'); to(np.stack([np.ones((SIZE, SIZE)), P['rough'][..., 0], P['metal'][..., 0]], 2)).save(f'{OUT}/{NAME}_orm.png')
o.data.materials.clear(); m = bpy.data.materials.new(NAME); m.use_nodes = True; o.data.materials.append(m); t = m.node_tree; b = t.nodes['Principled BSDF']; q = {k: t.nodes.new('ShaderNodeTexImage') for k in ('color', 'orm', 'normal')}
for k, n in q.items(): n.image = bpy.data.images.load(f'{OUT}/{NAME}_{k}.png'); n.image.name = f'{NAME}_{k}'; n.image.colorspace_settings.name = 'sRGB' if k == 'color' else 'Non-Color'
s_ = t.nodes.new('ShaderNodeSeparateColor'); nm = t.nodes.new('ShaderNodeNormalMap'); L = t.links.new; L(q['color'].outputs[0], b.inputs['Base Color']); L(q['orm'].outputs[0], s_.inputs[0]); L(s_.outputs[1], b.inputs['Roughness']); b.inputs['Specular IOR Level'].default_value = .25; L(s_.outputs[2], b.inputs['Metallic']); L(q['normal'].outputs[0], nm.inputs[1]); L(nm.outputs[0], b.inputs['Normal'])
for u in [u.name for u in o.data.uv_layers if u.name != 'atlas']: o.data.uv_layers.remove(o.data.uv_layers[u])
o.data.materials[0].use_backface_culling = True; bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{NAME}.blend'); print('baked', len(o.data.polygons), 'triangles', len(o.vertex_groups), 'groups')
