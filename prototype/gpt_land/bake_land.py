"""Builds, bakes and photographs one land.  python bake_land.py <land script> <worldtree|fort> <out folder> [--size 2048] [--quick]
The land script has build(kind, folder): it puts mesh objects with materials into the empty scene. Pictures it uses lie in `folder`, beside the script."""
import sys, os, math, importlib.util, time
import bpy, numpy as np
from mathutils import Vector
SRC, KIND, OUT = os.path.abspath(sys.argv[1]), sys.argv[2], os.path.abspath(sys.argv[3]); os.makedirs(OUT, exist_ok=True)
QUICK = '--quick' in sys.argv; SIZE = int(sys.argv[sys.argv.index('--size') + 1]) if '--size' in sys.argv else (1024 if QUICK else 2048); T = time.time()
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.view_settings.view_transform = 'Standard'; sc.world = bpy.data.worlds.new('w')
spec = importlib.util.spec_from_file_location('land', SRC); mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod); mod.build(KIND, os.path.dirname(SRC))
obs = [o for o in sc.objects if o.type == 'MESH']; [bpy.data.objects.remove(o) for o in list(sc.objects) if o.type != 'MESH']
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active = obs[0]
for o in obs: o.data = o.data.copy() if o.data.users > 1 else o.data
bpy.ops.object.convert(target='MESH'); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
plain = bpy.data.materials.new('plain')
for o in obs:
    if not o.data.materials: o.data.materials.append(plain)
    for i, m in enumerate(o.data.materials):
        if m is None: o.data.materials[i] = plain
for o in obs: # every part keeps its own UV under one name
    u = o.data.uv_layers
    if u: (u.active or u[0]).name = 'src'
    else: u.new(name='src')
len(obs) > 1 and bpy.ops.object.join(); ob = bpy.context.view_layer.objects.active; ob.name = 'land'; me = ob.data
for u in [u.name for u in me.uv_layers if u.name != 'src']: me.uv_layers.remove(me.uv_layers[u])
me.uv_layers.new(name='bake'); me.uv_layers.active = me.uv_layers['bake']
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.0012); bpy.ops.object.mode_set(mode='OBJECT')
me.uv_layers['src'].active_render = True
for m in me.materials: # pictures without a UV node read 'src'
    m.use_nodes = True; n = m.node_tree
    for t in [t for t in n.nodes if t.type == 'TEX_IMAGE' and not t.inputs[0].is_linked]: v = n.nodes.new('ShaderNodeUVMap'); v.uv_map = 'src'; n.links.new(v.outputs[0], t.inputs[0])
def bake(kind, samples, **kw):
    im = bpy.data.images.new(kind + str(kw), SIZE, SIZE, float_buffer=True); sc.cycles.samples = samples
    for m in me.materials: t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = im; v = m.node_tree.nodes.new('ShaderNodeUVMap'); v.uv_map = 'bake'; m.node_tree.links.new(v.outputs[0], t.inputs[0]); m.node_tree.nodes.active = t
    me.uv_layers.active = me.uv_layers['bake']; bpy.ops.object.bake(type=kind, margin=6, uv_layer='bake', **kw); a = np.empty(SIZE * SIZE * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(SIZE, SIZE, 4)[..., :3]
colour = bake('DIFFUSE', 1 if QUICK else 4, pass_filter={'COLOR'}); glow = bake('EMIT', 1); sc.world.light_settings.distance = .22; ao = bake('AO', 8 if QUICK else 32)
shade = np.clip(.40 + .66 * ao, 0, 1.05); warm = np.array([1.0, .93, .97]) ** (1 - np.clip(ao, 0, 1)); a = np.clip(colour * shade * warm + glow, 0, 1)
im = bpy.data.images.new('land', SIZE, SIZE); s = np.where(a <= .0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - .055); im.pixels.foreach_set(np.dstack([s, np.ones((SIZE, SIZE))]).astype(np.float32).ravel()); im.filepath_raw = f'{OUT}/{KIND}.jpg'; im.file_format = 'JPEG'; im.save()
b = bpy.data.materials.new('baked'); b.use_nodes = True; n = b.node_tree; bs = n.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value = .9; bs.inputs['Specular IOR Level'].default_value = .1; x = n.nodes.new('ShaderNodeTexImage'); x.image = im; n.links.new(x.outputs[0], bs.inputs['Base Color'])
me.materials.clear(); me.materials.append(b); me.polygons.foreach_set('material_index', [0] * len(me.polygons)); me.uv_layers.remove(me.uv_layers['src'])
[me.color_attributes.remove(c) for c in list(me.color_attributes)]
bpy.ops.export_scene.gltf(filepath=f'{OUT}/{KIND}.glb', export_format='GLB', use_selection=True, export_materials='NONE', export_vertex_color='NONE')
co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); inside = co[(abs(co[:, 0]) < .80) & (co[:, 1] > -.53) & (co[:, 1] < .53)]
print('RESULT', KIND, 'triangles', sum(len(p.vertices) - 2 for p in me.polygons), 'min', co.min(0).round(3), 'max', co.max(0).round(3), 'highest point where units walk', inside[:, 2].max().round(3) if len(inside) else None, f'{time.time() - T:.0f}s')
li = bpy.data.lights.new('s', 'SUN'); li.energy = 3; li.angle = .1; li.color = (1, .9, .75); o = bpy.data.objects.new('s', li); sc.collection.objects.link(o); o.rotation_euler = Vector((-3, -1.6, 5)).to_track_quat('Z', 'Y').to_euler()
sc.world.use_nodes = True; bg = sc.world.node_tree.nodes.get('Background') or sc.world.node_tree.nodes.new('ShaderNodeBackground'); bg.inputs[0].default_value = (.45, .42, .52, 1)
w = sc.world.node_tree; ow = next((q for q in w.nodes if q.type == 'OUTPUT_WORLD'), None) or w.nodes.new('ShaderNodeOutputWorld'); w.links.new(bg.outputs[0], ow.inputs[0])
bpy.ops.mesh.primitive_plane_add(size=30); p = bpy.data.materials.new('c'); p.use_nodes = True; p.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.07, .015, .05, 1); bpy.context.object.data.materials.append(p)
sc.cycles.use_denoising = False
for name, at, to, lens, wide, high in (('game', (.25, -3.5, 2.7), (0, .05, .28), 58, 900, 800), ('near', (-.55, -1.75, .75), (0, .5, .42), 42, 900, 800)):
    ca = bpy.data.cameras.new(name); ca.lens = lens; o = bpy.data.objects.new(name, ca); sc.collection.objects.link(o); o.location = at; o.rotation_euler = (Vector(at) - Vector(to)).to_track_quat('Z', 'Y').to_euler(); sc.camera = o
    sc.cycles.samples = 12 if QUICK else 32; sc.render.resolution_x, sc.render.resolution_y = wide, high; sc.render.filepath = f'{OUT}/{KIND}_{name}.png'; bpy.ops.render.render(write_still=True)
print('done', f'{time.time() - T:.0f}s')
