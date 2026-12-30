import bpy,sys,math,numpy as np
from mathutils import Vector
sys.path.insert(0,'/tmp/ladies');from cfg import C as CF;who,mode=sys.argv[-2:];w=f'/tmp/{who}/w/';out=w+'s';I=CF[who]['id'];Oz=CF[who]['O']
bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene;z=np.load(w+'full.npz')
me=bpy.data.meshes.new('l');me.from_pydata(z['P'].tolist(),[],z['T'].tolist());u=me.uv_layers.new(name='atlas');u.data.foreach_set('uv',z['UV'].astype('f4').ravel());[setattr(p,'use_smooth',True) for p in me.polygons];o=bpy.data.objects.new('l',me);S.collection.objects.link(o)
m=bpy.data.materials.new('m');m.use_nodes=True;me.materials.append(m);t=m.node_tree;b=t.nodes['Principled BSDF'];L=t.links.new
q={k:t.nodes.new('ShaderNodeTexImage') for k in('color','orm','normal')}
for k,n in q.items():n.image=bpy.data.images.load(w+f'{I}_{k}.png');n.image.colorspace_settings.name='sRGB' if k=='color' else 'Non-Color'
s=t.nodes.new('ShaderNodeSeparateColor');nm=t.nodes.new('ShaderNodeNormalMap');L(q['color'].outputs[0],b.inputs['Base Color']);L(q['orm'].outputs[0],s.inputs[0]);L(s.outputs[1],b.inputs['Roughness']);L(s.outputs[2],b.inputs['Metallic']);b.inputs['Specular IOR Level'].default_value=.3;L(q['normal'].outputs[0],nm.inputs[1]);L(nm.outputs[0],b.inputs['Normal'])
S.render.engine='CYCLES';S.cycles.samples=12;S.cycles.use_denoising=True;S.view_settings.view_transform='Standard';W=bpy.data.worlds.new('w');S.world=W;W.use_nodes=True;g=W.node_tree.nodes['Background'];g.inputs[0].default_value=(.75,.78,.85,1);g.inputs[1].default_value=.75
for e,rx,rz in((2.0,50,-25),(.7,60,150)):l=bpy.data.lights.new('s','SUN');l.energy=e;l.angle=.5;k=bpy.data.objects.new('s',l);S.collection.objects.link(k);k.rotation_euler=(math.radians(rx),0,math.radians(rz))
cam=bpy.data.cameras.new('c');co=bpy.data.objects.new('c',cam);S.collection.objects.link(co);S.camera=co
def shot(n,t,d,a,lens,rx,ry):
    r=math.radians(a);t=Vector(t);cam.lens=lens;co.location=t+Vector((math.sin(r),-math.cos(r),0))*d;co.rotation_euler=(t-co.location).to_track_quat('-Z','Y').to_euler();S.render.resolution_x=rx;S.render.resolution_y=ry;S.render.filepath=f'{out}_{n}.png';bpy.ops.render.render(write_still=True)
if 'h' in mode:
    for i,a in enumerate((0,-28,40,88)):shot(f'h{i}',(Oz[0],-.08,Oz[2]),2.4,a,190,600,600)
if 'b' in mode:
    for i,a in enumerate((0,40,-90,180)):shot(f'b{i}',(0,0,0),5.9,a,100,500,720)
