"""low.py in.glb out_dir name faces : fewer faces, light of the full model baked into pictures (1024 base colour, normal, orm)"""
import bpy,sys,time,numpy as np
src,out,name,N=sys.argv[1:5]; N=int(N); t=time.time()
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src); s=bpy.context.scene
hi=[o for o in s.objects if o.type=='MESH'][0]; bpy.context.view_layer.objects.active=hi; hi.select_set(True)
if hi.parent: bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
lo=hi.copy(); lo.data=hi.data.copy(); lo.name=name; s.collection.objects.link(lo); hi.select_set(False); lo.select_set(True); bpy.context.view_layer.objects.active=lo
if lo.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=1e-6); bpy.ops.object.mode_set(mode='OBJECT')
m=lo.modifiers.new('d','DECIMATE'); m.ratio=N/len(lo.data.polygons); bpy.ops.object.modifier_apply(modifier='d')
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=1.15,island_margin=.003); bpy.ops.object.mode_set(mode='OBJECT'); bpy.ops.object.shade_smooth()
print('low',len(lo.data.polygons),time.time()-t,flush=True)
s.render.engine='CYCLES'; hm=hi.data.materials[0]; mat=bpy.data.materials.new('low'); mat.use_nodes=True; lo.data.materials.clear(); lo.data.materials.append(mat); nt=mat.node_tree
w=bpy.data.worlds.new('w'); s.world=w; w.light_settings.distance=.15; hi.select_set(True); s.render.bake.use_selected_to_active=True; s.render.bake.cage_extrusion=.012; s.render.bake.max_ray_distance=.03; s.render.bake.margin=8
b=[n for n in hm.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]; hn=hm.node_tree; mo=[n for n in hn.nodes if n.type=='OUTPUT_MATERIAL'][0]
def bake(kind,size,col,sp,feed=None):
    im=bpy.data.images.new(kind+str(feed),size,size,is_data=not col); n=nt.nodes.new('ShaderNodeTexImage'); n.image=im; nt.nodes.active=n; s.cycles.samples=sp; keep=None
    if feed is not None:
        e=hn.nodes.new('ShaderNodeEmission'); l=b.inputs[feed].links
        if l: hn.links.new(l[0].from_socket,e.inputs[0])
        else: v=b.inputs[feed].default_value; e.inputs[0].default_value=tuple(v) if hasattr(v,'__len__') else (v,v,v,1)
        hn.links.new(e.outputs[0],mo.inputs[0])
    bpy.ops.object.bake(type=kind)
    if feed is not None: hn.links.new(b.outputs[0],mo.inputs[0])
    a=np.empty(size*size*4,np.float32); im.pixels.foreach_get(a); print(kind,feed,time.time()-t,flush=True); return im,a.reshape(size,size,4)
D=2048
C,_=bake('EMIT',D,True,1,'Base Color'); Nn,_=bake('NORMAL',D,False,1); _,ao=bake('AO',D,False,24); _,me=bake('EMIT',D,False,1,'Metallic'); _,ro=bake('EMIT',D,False,1,'Roughness')
orm=np.dstack([ao[...,0],ro[...,0],me[...,0],np.ones((D,D))]).astype(np.float32); O=bpy.data.images.new('orm',D,D,is_data=True); O.pixels.foreach_set(orm.ravel())
for im,f in((C,'color'),(Nn,'normal'),(O,'orm')): im.filepath_raw=f'{out}/{name}_{f}.png'; im.file_format='PNG'; im.save()
nt.nodes.clear(); P=nt.nodes.new('ShaderNodeBsdfPrincipled'); o=nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(P.outputs[0],o.inputs[0])
def T(im): n=nt.nodes.new('ShaderNodeTexImage'); n.image=im; return n
nt.links.new(T(C).outputs[0],P.inputs['Base Color']); q=T(O); sp=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(q.outputs[0],sp.inputs[0]); nt.links.new(sp.outputs[1],P.inputs['Roughness']); nt.links.new(sp.outputs[2],P.inputs['Metallic']); nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(T(Nn).outputs[0],nm.inputs[1]); nt.links.new(nm.outputs[0],P.inputs['Normal'])
bpy.data.objects.remove(hi); bpy.ops.wm.save_as_mainfile(filepath=f'{out}/{name}_low.blend')
bpy.ops.export_scene.gltf(filepath=f'{out}/{name}_low.glb',export_image_format='WEBP'); print('done',time.time()-t)
