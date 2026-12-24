import os; W = os.environ["KNIGHT_DIR"]
import bpy
bpy.ops.wm.open_mainfile(filepath=W + '/low.blend'); s=bpy.context.scene; lo=bpy.data.objects['low']; hi=[o for o in s.objects if o.type=='MESH' and o!=lo][0]
nt=lo.data.materials[0].node_tree; bpy.context.view_layer.objects.active=lo; lo.select_set(True); s.render.bake.margin=8
def tex(n,size,flt):
  im=bpy.data.images.new(n,size,size,is_data=True,float_buffer=flt); t=nt.nodes.new('ShaderNodeTexImage'); t.image=im; nt.nodes.active=t; return im
im=tex('CAV',2048,False); hi.select_set(True); s.render.bake.use_selected_to_active=True; s.world.light_settings.distance=.012; s.cycles.samples=16; bpy.ops.object.bake(type='AO'); im.filepath_raw=W + '/CAV.png'; im.file_format='PNG'; im.save()
hi.select_set(False); s.render.bake.use_selected_to_active=False; im=tex('POS',1024,True); g=nt.nodes.new('ShaderNodeNewGeometry'); e=nt.nodes.new('ShaderNodeEmission'); o=nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(g.outputs['Position'],e.inputs[0]); nt.links.new(e.outputs[0],o.inputs[0]); s.cycles.samples=1; bpy.ops.object.bake(type='EMIT')
import numpy as np; a=np.empty(1024*1024*4,np.float32); im.pixels.foreach_get(a); np.save(W + '/pos.npy',a.reshape(1024,1024,4)[::-1,:,:3].copy())
