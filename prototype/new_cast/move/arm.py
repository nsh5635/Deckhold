"""python3 arm.py who... : puts the weapon into the hand of the light model, one set of pictures for both -> /tmp/arm/<who>.blend"""
import bpy,sys,json,os,numpy as np
from PIL import Image
from mathutils import Vector,Matrix
from cast2 import ARM
A=json.load(open('/tmp/rig/auto.json')); os.makedirs('/tmp/arm',exist_ok=True); V=Vector
for who in sys.argv[1:]:
    J=A[who]; q=ARM.get(who); bpy.ops.wm.open_mainfile(filepath=f'/tmp/low/{who}_low.blend'); s=bpy.context.scene; me=[o for o in bpy.data.objects if o.type=='MESH'][0]
    for o in list(bpy.data.objects):
        if o!=me: bpy.data.objects.remove(o)
    me.data.transform(me.matrix_world); me.matrix_world=Matrix(); me.name=who; H=J['top'][2]-J['floor']; im={k:Image.open(f'/tmp/low/{who}_{k}.png').convert('RGB') for k in('color','normal','orm')}; note={}
    me.data.attributes.new('held','INT','POINT')
    if q:
        S=2048; Bd=1600 if q.get('shield') else 1792; St=S-Bd; wp=Image.open(f"/tmp/wp/{q['w']}_color.png").convert('RGB'); k=min((St-16)/wp.width,(S-64)/wp.height,2); wp=wp.resize((round(wp.width*k),round(wp.height*k)),Image.LANCZOS); fill=dict(color=tuple(int(c) for c in np.array(wp).reshape(-1,3).mean(0)),normal=(128,128,255),orm=(255,125,70 if q['w'] in('sword','sabre','dagger','axe','hook','lance') else 0))
        for n in im: a=Image.new('RGB',(S,S),fill[n]); a.paste(im[n].resize((Bd,Bd),Image.LANCZOS),(0,0)); im[n]=a
        X0=Bd+8; b=np.array(wp); im['color'].paste(wp.resize((wp.width+12,wp.height+12)),(X0-6,2)); im['color'].paste(wp,(X0,8)); uv=me.data.uv_layers.active.data; z=np.empty(len(uv)*2,np.float32); uv.foreach_get('uv',z); z=z.reshape(-1,2)*(Bd/S); z[:,1]+=1-Bd/S; uv.foreach_set('uv',z.ravel()); name=me.data.uv_layers.active.name
        hands=[q.get('hand','R')]+(['L'] if q.get('two') else []); parts=[me]
        for i,c in enumerate(hands):
            with bpy.data.libraries.load(f"/tmp/wp/{q['w']}.blend") as (a,b_): b_.objects=[q['w']]
            w=b_.objects[0]; s.collection.objects.link(w); w.data=w.data.copy(); L=q['n']*H
            for u in w.data.uv_layers.active.data: u.uv=((X0+u.uv[0]*wp.width)/S,1-(8+(1-u.uv[1])*wp.height)/S)
            w.data.uv_layers.active.name=name; wr,ti,el=V(J['wr'+c]),V(J['tip'+c]),V(J['el'+c]); m=1 if c=='L' else -1
            if q.get('shield'): c='L'; m=1; wr,el=V(J['wrL']),V(J['elL']); z_=(el-wr).normalized(); y_=(V((-1,0,0))-z_*z_.dot(V((-1,0,0)))).normalized(); x_=y_.cross(z_); at=wr.lerp(el,.45)+V((.055,0,0))*H; M=Matrix((x_,y_,z_)).transposed().to_4x4(); w.data.transform(Matrix.Translation(at)@M@Matrix.Scale(L,4)@Matrix.Translation((0,0,-.5))); tag=2; note=dict(on2='foreL')
            else:
                z_=V((0,-1,0)); x_=(ti-wr).normalized(); x_=(x_-z_*x_.dot(z_)).normalized(); y_=z_.cross(x_); M=Matrix((x_,y_,z_)).transposed().to_4x4(); at=wr.lerp(ti,.62); co=np.array([v.co for v in w.data.vertices]); near=co[np.argsort(abs(co[:,2]-q['g']))[:24]]; gx=float((near[:,0].max()+near[:,0].min())/2) if q['w'] not in('bow','bonebow') else float(near[:,0].max())-.045; w.data.transform(Matrix.Translation(at)@M@Matrix.Scale(L,4)@Matrix.Translation((-gx,0,-q['g']))); tag=1+i
                if i==0: note=dict(grip=at[:],way=(0,-1,0),hand=c)
                else: note['on2']='handL'
            w.data.attributes.new('held','INT','POINT'); w.data.attributes['held'].data.foreach_set('value',[tag]*len(w.data.vertices)); parts.append(w)
        mat=me.data.materials[0]
        for w in parts[1:]: w.data.materials.clear(); w.data.materials.append(mat)
        bpy.ops.object.select_all(action='DESELECT'); [w.select_set(True) for w in parts]; bpy.context.view_layer.objects.active=me; bpy.ops.object.join(); note|={k:q[k] for k in('aim','noflip') if k in q}
    for n in im: im[n].save(f'/tmp/arm/{who}_{n}.png')
    for t in me.data.materials[0].node_tree.nodes:
        if t.type=='TEX_IMAGE':
            n=next((n for n in('color','normal','orm') if n in t.image.name.lower() or n in t.image.filepath.lower()),None) or ('normal' if 'NORMAL' in t.image.name else 'color'); i=bpy.data.images.load(f'/tmp/arm/{who}_{n}.png'); i.name=f'{who}_{n}'; i.colorspace_settings.name='sRGB' if n=='color' else 'Non-Color'; t.image=i
    J=dict(J); J.update(note); J['src']=f'/tmp/arm/{who}.blend'; json.dump(J,open(f'/tmp/arm/{who}.json','w')); bpy.ops.wm.save_as_mainfile(filepath=f'/tmp/arm/{who}.blend'); print(who,note,len(me.data.polygons))
