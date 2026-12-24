"""look.py who outjpg : a strip of moments per move, from the front three-quarter"""
import bpy, sys, math, mathutils, json, os
from PIL import Image, ImageDraw
who,out=sys.argv[1:3]; ang=float(sys.argv[3]) if len(sys.argv)>3 else 35
bpy.ops.wm.open_mainfile(filepath=f'/tmp/rig/out/{who}.blend'); s=bpy.context.scene; arm=bpy.data.objects['rig']; N={k:v for k,v in json.load(open(f'/tmp/rig/out/{who}.json')).items() if isinstance(v,dict) and 'len' in v}
for t in arm.animation_data.nla_tracks: t.mute=True
s.render.engine='CYCLES'; s.cycles.samples=6; s.cycles.use_denoising=False; s.render.resolution_x=s.render.resolution_y=260; s.view_settings.view_transform='Standard'
w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.75,.75,.78,1)
sun=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); sun.data.energy=2.2; s.collection.objects.link(sun); cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); cam.data.type='ORTHO'; cam.data.ortho_scale=1.55; s.collection.objects.link(cam); s.camera=cam
r=math.radians(ang); d=mathutils.Vector((math.sin(r),-math.cos(r),.25)); cam.location=mathutils.Vector((0,-.05,.58))+d*6; cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); sun.rotation_euler=(math.radians(50),0,r+.6)
K=8; im=Image.new('RGB',(K*260,len(N)*260)); dr=ImageDraw.Draw(im)
for j,(n,q) in enumerate(N.items()):
    arm.animation_data.action=bpy.data.actions[n]
    for i in range(K):
        s.frame_set(round(i/(K if q['loop'] else K-1)*q['len']*60)); s.render.filepath='/tmp/rig/_f'+who+'.png'; bpy.ops.render.render(write_still=True); im.paste(Image.open('/tmp/rig/_f'+who+'.png').convert('RGB'),(i*260,j*260))
    dr.text((5,j*260+5),n+' '+str(q.get('hit') or ''),fill='red')
    for h in q.get('hit') or []: x=h/q['len']*(K-1)*260+130; dr.line((x,j*260+246,x,j*260+260),fill='red',width=5)
im.save(out,quality=88)
