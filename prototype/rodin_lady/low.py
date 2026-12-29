"""low.py: storm_mage_pbr.glb (500k) -> w/low.npz (30k, atlas uv), w/bake_*.png at SIZE; soles at -.95"""
import bpy,bmesh,math,numpy as np,cv2,xatlas
from mathutils import Vector
from mathutils.bvhtree import BVHTree
SIZE=2048;w='/tmp/sm/w/'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath='/tmp/sm/storm_mage_pbr.glb');S=bpy.context.scene;view=bpy.context.view_layer
hi=[o for o in S.objects if o.type=='MESH'][0];view.objects.active=hi;hi.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bm=bmesh.new();bm.from_mesh(hi.data);bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-6)
def pts(o): c=np.empty(len(o.data.vertices)*3,'f4');o.data.vertices.foreach_get('co',c);return c.reshape(-1,3).astype(float)
bm.to_mesh(hi.data);bm.free();c=pts(hi);print(len(c),c.min(0),c.max(0))
# the lids came out in splinters: rub the eyes smooth, the picture brings the lids
r=math.radians(12);f=np.array([math.sin(r),-math.cos(r),0]);sx=np.array([math.cos(r),math.sin(r),0]);O=np.array([.01,-.12,.775])
u=(c-O)@sx;v=c[:,2]-O[2];d=(c-O)@f;px=lambda x,y:((x-512)/1024*.30,(512-y)/1024*.30)
ed=np.empty(len(hi.data.edges)*2,'i4');hi.data.edges.foreach_get('vertices',ed);ed=ed.reshape(-1,2);deg=np.bincount(ed.ravel(),minlength=len(c))
W=np.zeros(len(c))
for x,y,rx,ry in((400,362,78,50),(658,345,84,52)):
    a,b=px(x,y);W=np.maximum(W,np.clip(1.6*(1-((u-a)/(rx/1024*.3))**2-((v-b)/(ry/1024*.3))**2),0,1)*(d>.0))
print('eye verts',(W>0).sum());c2=c.copy()
for i in range(60):
    s=np.stack([np.bincount(ed[:,0],c2[ed[:,1],k],len(c))+np.bincount(ed[:,1],c2[ed[:,0],k],len(c)) for k in range(3)],1)/deg[:,None];c2+=(s-c2)*(W*.6)[:,None]
print('moved',np.abs(c2-c).max());hi.data.vertices.foreach_set('co',c2.astype('f4').ravel());hi.data.update();c=c2
for a in ('custom_normal','sharp_edge'):
    if a in hi.data.attributes:hi.data.attributes.remove(hi.data.attributes[a])
for p in hi.data.polygons:p.use_smooth=True
face=(d>.0)&(v>-.105)&(v<.125)&(abs(u+.0)<.09)
handR=(c[:,0]<-.17)&(c[:,0]>-.33)&(c[:,2]>.36)&(c[:,2]<.52)&(c[:,1]<-.2);handL=(c[:,0]>.24)&(c[:,2]<.08)&(c[:,2]>-.18)&(c[:,1]<-.16)
hairtip=(c[:,2]>.3)&(c[:,0]>.27)
low=hi.copy();low.data=hi.data.copy();low.name='low';S.collection.objects.link(low)
g=low.vertex_groups.new(name='keep')
K=np.ones(len(c));K[face]=.12;K[handR|handL]=.25;K[(c[:,2]>.55)&~face]=.6;K[hairtip]=.5;K[(c[:,1]>.0)&(c[:,2]<.25)]=1.
for q in np.unique(K):g.add(np.nonzero(K==q)[0].tolist(),float(q),'REPLACE')
bpy.ops.object.select_all(action='DESELECT');low.select_set(True);view.objects.active=low
m=low.modifiers.new('d','DECIMATE');m.ratio=30000/len(low.data.polygons);m.vertex_group='keep';m.vertex_group_factor=1.;m.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier='d');low.vertex_groups.clear()
lc=pts(low);T=np.array([p.vertices[:] for p in low.data.polygons],np.uint32);print('low',len(lc),len(T))
cu=(lc-O)@sx;cd=(lc-O)@f;cv_=lc[:,2]-O[2];isf=(cd>-.02)&(cv_>-.13)&(cv_<.125)&(abs(cu)<.092);ft=isf[T].all(1);tc=lc[T].mean(1)
hd=((tc[:,0]<-.17)&(tc[:,0]>-.33)&(tc[:,2]>.36)&(tc[:,2]<.52)&(tc[:,1]<-.2))|((tc[:,0]>.24)&(tc[:,2]<.08)&(tc[:,2]>-.18)&(tc[:,1]<-.16))
nrm=np.cross(lc[T[:,1]]-lc[T[:,0]],lc[T[:,2]]-lc[T[:,0]]);under=(tc[:,2]<-.90)&(nrm[:,2]<0)
back=(tc[:,1]>.02)&(tc[:,2]<.3)
jobs=[(ft,3.4),(hd&~ft,1.7),(under&~ft&~hd,.25),(back&~under&~ft&~hd,.75),(~(ft|hd|under|back),1.)]
def lay(tpu):
    A=xatlas.Atlas()
    for q,s in jobs:
        t=T[q];un,inv=np.unique(t,return_inverse=True);A.add_mesh((lc[un]*s).astype('f4'),inv.reshape(-1,3).astype(np.uint32))
    co=xatlas.ChartOptions();co.max_cost=6.;co.max_iterations=4;co.normal_deviation_weight=1.;co.fix_winding=True;po=xatlas.PackOptions();po.resolution=SIZE;po.padding=4;po.bilinear=True;po.rotate_charts=True;po.texels_per_unit=tpu;A.generate(co,po);return A
a,b=100.,1500.
for _ in range(8):
    k=(a+b)/2;A=lay(k)
    if A.atlas_count==1:a=k;best=A
    else:b=k
print('texels/unit',a,'charts',best.chart_count,best.width,best.height)
UV=np.zeros((len(T),3,2))
for j,(q,s) in enumerate(jobs):
    vm,ind,uv=best[j];uv=np.asarray(uv);uv=uv*np.array([best.width,best.height])/SIZE if uv.max()<=1.001 else uv/SIZE;UV[q]=uv[ind]
for x in[x.name for x in low.data.uv_layers]:low.data.uv_layers.remove(low.data.uv_layers[x])
l=low.data.uv_layers.new(name='atlas');l.data.foreach_set('uv',UV.astype('f4').ravel());low.data.update()
for p in low.data.polygons:p.use_smooth=True
S.render.engine='CYCLES';S.cycles.samples=1;S.cycles.use_denoising=False;Kb=S.render.bake;Kb.margin=6;Kb.use_selected_to_active=True;Kb.use_pass_direct=Kb.use_pass_indirect=False;Kb.use_pass_color=True;Kb.cage_extrusion=.006;Kb.max_ray_distance=.02
nt=hi.data.materials[0].node_tree;bs=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0];src=bs.inputs['Metallic'].links[0].from_socket if bs.inputs['Metallic'].is_linked else None
tm=bpy.data.materials.new('t');tm.use_nodes=True;nd=tm.node_tree.nodes.new('ShaderNodeTexImage');tm.node_tree.nodes.active=nd;low.data.materials.clear();low.data.materials.append(tm)
bpy.ops.object.select_all(action='DESELECT');hi.select_set(True);low.select_set(True);view.objects.active=low
def bake(kind,name):
    im=bpy.data.images.new(name,SIZE,SIZE);im.colorspace_settings.name='sRGB' if name=='color' else 'Non-Color';nd.image=im;bpy.ops.object.bake(type=kind);x=np.empty(SIZE*SIZE*4,'f4');im.pixels.foreach_get(x);x=x.reshape(SIZE,SIZE,4)[::-1,:,:3];cv2.imwrite(w+f'bake_{name}.png',(np.clip(x[:,:,::-1],0,1)*255+.5).astype('u1'));print('baked',name,flush=True)
bake('ROUGHNESS','rough');bake('NORMAL','normal')
if src:
    [nt.links.remove(x) for x in list(bs.inputs['Emission Color'].links)];nt.links.new(src,bs.inputs['Emission Color']);bs.inputs['Emission Strength'].default_value=1;bake('EMIT','metal');[nt.links.remove(x) for x in list(bs.inputs['Emission Color'].links)];bs.inputs['Emission Strength'].default_value=0;[nt.links.remove(x) for x in list(bs.inputs['Metallic'].links)];bs.inputs['Metallic'].default_value=0
bake('DIFFUSE','color')
nn=np.empty(len(lc)*3,'f4');low.data.vertices.foreach_get('normal',nn);np.savez(w+'low.npz',P=lc,T=T,UV=UV,N=nn.reshape(-1,3),hiP=c)
