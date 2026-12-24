import os; W = os.environ["KNIGHT_DIR"]
import bpy,sys,time,bmesh,numpy as np
t=time.time(); N=int(sys.argv[1])
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=os.environ['KNIGHT_GLB'])
hi=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]; bpy.context.view_layer.objects.active=hi; hi.select_set(True)
if hi.parent: bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
for i in bpy.data.images:
  if i.size[0]: i.filepath_raw=fW + '/{i.name}.png'; i.file_format='PNG'; i.save()
lo=hi.copy(); lo.data=hi.data.copy(); lo.name='low'; bpy.context.collection.objects.link(lo)
hi.select_set(False); lo.select_set(True); bpy.context.view_layer.objects.active=lo
if lo.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=1e-6); bpy.ops.object.mode_set(mode='OBJECT')
# connected pieces
import collections
me=lo.data; par=list(range(len(me.vertices)))
def f(a):
  while par[a]!=a: par[a]=par[par[a]]; a=par[a]
  return a
for e in me.edges:
  a,b=map(f,e.vertices); par[a]=b
c=collections.Counter(f(p.vertices[0]) for p in me.polygons); print('verts',len(me.vertices),'pieces',len(c),c.most_common(12))
m=lo.modifiers.new('d','DECIMATE'); m.ratio=N/len(me.polygons); bpy.ops.object.modifier_apply(modifier='d'); bpy.ops.object.shade_smooth(); print('low',len(lo.data.polygons),time.time()-t)
s=bpy.context.scene; s.render.engine='CYCLES'
mat=bpy.data.materials.new('k'); mat.use_nodes=True; lo.data.materials.clear(); lo.data.materials.append(mat); nt=mat.node_tree
hi.select_set(True); s.render.bake.use_selected_to_active=True; s.render.bake.cage_extrusion=.006; s.render.bake.max_ray_distance=.02; s.render.bake.margin=8
w=bpy.data.worlds.new('w'); s.world=w
for kind,size,sp in (('NORMAL',2048,1),('AO',1024,48)):
  im=bpy.data.images.new(kind,size,size,is_data=True); n=nt.nodes.new('ShaderNodeTexImage'); n.image=im; nt.nodes.active=n
  s.cycles.samples=sp; w.light_settings.distance=.12
  bpy.ops.object.bake(type=kind); im.filepath_raw=fW + '/{kind}.png'; im.file_format='PNG'; im.save(); print(kind,time.time()-t,flush=True)
hi.select_set(False); nt.nodes.clear()
bpy.ops.wm.save_as_mainfile(filepath=W + '/low.blend')
bpy.ops.export_scene.gltf(filepath=W + '/hyper.glb',use_selection=True,export_materials='NONE',export_tangents=False)
