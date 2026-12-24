# render glb with body/cloth pictures: python3 pv.py file out "[(yaw,pitch,cx,cy,cz,size)]"
import bpy,sys,math,numpy as np,cv2; from mathutils import Vector
E_='/tmp/work/elf/'; src,out=sys.argv[1:3]; views=eval(sys.argv[3])
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src)
def mat(p,alpha):
  m=bpy.data.materials.new(p); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.65
  t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(p+'_color.webp'); nt.links.new(t.outputs[0],b.inputs['Base Color'])
  if alpha: nt.links.new(t.outputs[1],b.inputs['Alpha'])
  k=nt.nodes.new('ShaderNodeNormalMap'); i=nt.nodes.new('ShaderNodeTexImage'); i.image=bpy.data.images.load(p+'_normal.webp'); i.image.colorspace_settings.name='Non-Color'; nt.links.new(i.outputs[0],k.inputs[1]); nt.links.new(k.outputs[0],b.inputs['Normal']); return m
M=[mat(E_+'elf',0),mat(E_+'rig/cloth',1)]
for o in bpy.context.scene.objects:
  if o.type=='MESH': o.data.materials.clear(); o.data.materials.append(M[1 if o.name.startswith(('m1','cloth')) else 0])
s=bpy.context.scene; w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.7,.7,.7,1)
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; c=bpy.data.objects.new('c',cam); s.collection.objects.link(c); s.camera=c
l=bpy.data.lights.new('l','SUN'); l.energy=3; l.angle=.3; lo=bpy.data.objects.new('l',l); s.collection.objects.link(lo)
s.render.engine='CYCLES'; s.cycles.samples=10; s.cycles.use_denoising=True; s.cycles.max_bounces=2; s.cycles.transparent_max_bounces=8; s.render.image_settings.file_format='JPEG'; s.render.resolution_x=400; s.render.resolution_y=800; s.view_settings.view_transform='Standard'
for i,(yaw,pit,x,y,z,size) in enumerate(views):
  a,p=math.radians(yaw),math.radians(pit); d=Vector((math.sin(a)*math.cos(p),-math.cos(a)*math.cos(p),math.sin(p))); r=Vector((math.cos(a),math.sin(a),0))
  c.location=Vector((x,y,z))+d*4; c.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); lo.rotation_euler=(-(d-r*.6+Vector((0,0,.8)))).to_track_quat('-Z','Y').to_euler(); cam.ortho_scale=size; s.render.filepath=f'{out}{i}.jpg'; bpy.ops.render.render(write_still=True)
cv2.imwrite(out+'.jpg',np.hstack([cv2.imread(f'{out}{i}.jpg') for i in range(len(views))]))
