# bake views with Blender: textured flat, clay, position
import bpy,sys,math,mathutils,numpy as np
glb,out=sys.argv[-2:]
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=glb)
sc=bpy.context.scene;o=[o for o in sc.objects if o.type=='MESH'][0]
sc.render.engine='CYCLES';sc.cycles.samples=16;sc.cycles.use_denoising=True;sc.view_settings.view_transform='Standard'
w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True;bg=w.node_tree.nodes['Background'];bg.inputs[0].default_value=(.8,.82,.86,1);bg.inputs[1].default_value=.6
l=bpy.data.lights.new('s','SUN');l.energy=2.4;l.angle=.3;q=bpy.data.objects.new('s',l);sc.collection.objects.link(q);q.rotation_euler=(math.radians(50),0,math.radians(-35))
cam=bpy.data.cameras.new('c');cam.type='ORTHO';cam.ortho_scale=.30;co=bpy.data.objects.new('c',cam);sc.collection.objects.link(co);sc.camera=co
m=o.data.materials[0];nt=m.node_tree;clay=bpy.data.materials.new('clay');clay.use_nodes=True;clay.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.6,.55,.5,1)
flat=bpy.data.materials.new('flat');flat.use_nodes=True;n=flat.node_tree;im=[i.image for i in nt.nodes if i.type=='TEX_IMAGE' and 'diffuse' in i.image.name][0];t=n.nodes.new('ShaderNodeTexImage');t.image=im;e=n.nodes.new('ShaderNodeEmission');n.links.new(t.outputs[0],e.inputs[0]);n.links.new(e.outputs[0],n.nodes['Material Output'].inputs[0])
sc.render.resolution_x=sc.render.resolution_y=1024
for a in(0,):
    r=math.radians(a);t=mathutils.Vector((.043,-.09,.790))
    co.location=t+mathutils.Vector((math.sin(r),-math.cos(r),0))*2;co.rotation_euler=(math.radians(90),0,r)
    for k,mm in(('f',flat),('c',clay)):
        o.data.materials[0]=mm;sc.render.filepath=f'{out}_{k}{a}.png';bpy.ops.render.render(write_still=True)
