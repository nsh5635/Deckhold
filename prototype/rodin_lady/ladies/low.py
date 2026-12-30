"""low.py: storm_mage_pbr.glb (500k) -> w/low.npz (30k, atlas uv), w/bake_*.png at SIZE; soles at -.95"""
import bpy,bmesh,math,numpy as np,cv2,xatlas
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import sys;sys.path.insert(0,'/tmp/ladies');from cfg import C as CF;who=sys.argv[-1];cf=CF[who];SIZE=2048;w=f'/tmp/{who}/w/'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=f'/tmp/{who}/{who}_pbr.glb');S=bpy.context.scene;view=bpy.context.view_layer
hi=[o for o in S.objects if o.type=='MESH'][0];view.objects.active=hi;hi.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bm=bmesh.new();bm.from_mesh(hi.data);bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-6)
def pts(o): c=np.empty(len(o.data.vertices)*3,'f4');o.data.vertices.foreach_get('co',c);return c.reshape(-1,3).astype(float)
bm.to_mesh(hi.data);bm.free();c=pts(hi);print(len(c),c.min(0),c.max(0))
# the lids came out in splinters: rub the eyes smooth, the picture brings the lids
r=0.;f=np.array([math.sin(r),-math.cos(r),0]);sx=np.array([math.cos(r),math.sin(r),0]);c_orig=c.copy();O=np.array(cf['O'])
u=(c-O)@sx;v=c[:,2]-O[2];d=(c-O)@f;px=lambda x,y:((x-512)/1024*.30,(512-y)/1024*.30)
ed=np.empty(len(hi.data.edges)*2,'i4');hi.data.edges.foreach_get('vertices',ed);ed=ed.reshape(-1,2);deg=np.bincount(ed.ravel(),minlength=len(c))
c2=c.copy()
for x,y,rx,ry,k_,n_ in cf['smooth']:
    a,b=px(x,y);W=np.clip(1.6*(1-((u-a)/(rx/1024*.3))**2-((v-b)/(ry/1024*.3))**2),0,1)*(d>-.03);near=W>0;e_=ed[near[ed].any(1)]
    for i in range(n_):
        s_=np.zeros_like(c2);[np.add.at(s_,e_[:,0],c2[e_[:,1]]),np.add.at(s_,e_[:,1],c2[e_[:,0]])];dg=np.bincount(e_.ravel(),minlength=len(c));q=near;c2[q]+=(s_[q]/dg[q][:,None]-c2[q])*(W[q]*k_)[:,None]
print('moved',np.abs(c2-c).max());hi.data.vertices.foreach_set('co',c2.astype('f4').ravel());hi.data.update();c=c2
if 'cut' in cf: # a loose strand stuck to the cheek: taken off, the hole closed
    a_=math.radians(55);n_=np.array([-math.sin(a_),-math.cos(a_),0]);t_=np.array([math.cos(a_),-math.sin(a_),0]);x0,x1,y0,y1=cf['cut'];U=u/.3*1024+512;V_=512-v/.3*1024
    m=(U>x0-25)&(U<x1+40)&(V_>y0-20)&(V_<y1+20)&(c[:,1]<-.03);q=np.where(m)[0];p_=c[q]-O;h=p_@n_;t=p_@t_;zz=p_[:,2];B_=np.c_[np.ones(len(q)),t,zz,t*t,t*zz,zz*zz,t**3,zz**3,t*t*zz,t*zz*zz];ok_=np.ones(len(q),bool)
    for i in range(25):
        co_=np.linalg.lstsq(B_[ok_],h[ok_],rcond=None)[0];rs=h-B_@co_;ok_=(rs<.0012)&(rs>-.004)
    bad=np.zeros(len(c),bool);bad[q[(rs>.0013)&(U[q]>x0)&(U[q]<x1)&(V_[q]>y0)&(V_[q]<y1)]]=True;print('strand',bad.sum(),'of',len(q))
    for i in range(3):g_=bad[ed].any(1);bad[ed[g_].ravel()]=True
    bm=bmesh.new();bm.from_mesh(hi.data);bm.verts.ensure_lookup_table();dv=[bm.verts[i] for i in np.where(bad)[0]];near_=set()
    for w_ in dv:
        for e in w_.link_edges:near_.add(e.other_vert(w_))
    bmesh.ops.delete(bm,geom=dv,context='VERTS');near_=[w_ for w_ in near_ if w_.is_valid];ee=list({e for w_ in near_ for e in w_.link_edges if len(e.link_faces)==1});r_=bmesh.ops.holes_fill(bm,edges=ee,sides=0)['faces'];r2=bmesh.ops.triangulate(bm,faces=r_)['faces'];print('closed',len(r_),len(r2))
    ul=bm.loops.layers.uv.active;rs_=set(r2)
    for f_ in r2:
        for l_ in f_.loops:
            o_=[k_ for k_ in l_.vert.link_loops if k_.face not in rs_]
            if o_:l_[ul].uv=o_[0][ul].uv
        uv_=f_.loops[0][ul].uv.copy();
        for j_,l_ in enumerate(f_.loops):l_[ul].uv=(uv_.x+(j_==1)*1e-4,uv_.y+(j_==2)*1e-4)
    # islands that hung on the strand
    seen=set();best_=[]
    for w_ in bm.verts:
        if w_ in seen:continue
        st=[w_];seen.add(w_);g_=[]
        while st:
            a1=st.pop();g_.append(a1)
            for e in a1.link_edges:
                b1=e.other_vert(a1)
                if b1 not in seen:seen.add(b1);st.append(b1)
        best_.append(g_)
    best_.sort(key=len);print('islands',[len(g_) for g_ in best_][-6:]);[bmesh.ops.delete(bm,geom=g_,context='VERTS') for g_ in best_[:-1] if len(g_)<400]
    bm.to_mesh(hi.data);bm.free();c=pts(hi);u=(c-O)@sx;v=c[:,2]-O[2];d=(c-O)@f;c_orig=c.copy()
for a in ('custom_normal','sharp_edge'):
    if a in hi.data.attributes:hi.data.attributes.remove(hi.data.attributes[a])
for p in hi.data.polygons:p.use_smooth=True
import PIL.Image
lo_,hi_,wd=cf['face'];face=(d>-.03)&(v>lo_)&(v<hi_)&(abs(u)<wd)
im_=cv2.imread(f'/tmp/{who}/w/t1s.jpg')[:,:,::-1]/255.
z0=np.load(f'/tmp/{who}/w/m.npz');uv0=z0['U'];cc=im_[np.clip((uv0[:,1]*1000).astype(int),0,999),np.clip((uv0[:,0]*1000).astype(int),0,999)]
from scipy.spatial import cKDTree
ix=cKDTree(z0['P']).query(c0:=c_orig)[1];vc=cc[ix];skin=(vc[:,0]-vc[:,2]>.10)&(vc[:,0]>.5)&(vc[:,1]>.33)
hand=((c[:,0]<-.2)|(c[:,0]>.2))&skin&(c[:,2]<.62)&(c[:,2]>-.2);hc=[c[hand&(c[:,0]*s_>0)] for s_ in(-1,1)];print('hands',[(len(h_),h_.min(0).round(3),h_.max(0).round(3)) for h_ in hc])
np.savez(w+'hands.npz',L=np.r_[hc[0].min(0),hc[0].max(0)],R=np.r_[hc[1].min(0),hc[1].max(0)])
low=hi.copy();low.data=hi.data.copy();low.name='low';S.collection.objects.link(low)
g=low.vertex_groups.new(name='keep')
K=np.ones(len(c));K[face]=.12;K[hand]=.3;K[(c[:,2]>.52)&~face]=.7
if cf.get('side'):K[(d>-.115)&(d<=-.03)&(v>-.05)&(v<.05)&(u<-.07)&(u>-.115)]=.06;K[(d>-.03)&(v>-.05)&(v<.05)&(u<-.06)&(u>-.115)]=.04
for q in np.unique(K):g.add(np.nonzero(K==q)[0].tolist(),float(q),'REPLACE')
bpy.ops.object.select_all(action='DESELECT');low.select_set(True);view.objects.active=low
m=low.modifiers.new('d','DECIMATE');m.ratio=30000/len(low.data.polygons);m.vertex_group='keep';m.vertex_group_factor=1.;m.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier='d');low.vertex_groups.clear()
lc=pts(low);T=np.array([p.vertices[:] for p in low.data.polygons],np.uint32);print('low',len(lc),len(T))
cu=(lc-O)@sx;cd=(lc-O)@f;cv_=lc[:,2]-O[2];isf=(cd>-.03)&(cv_>lo_)&(cv_<hi_)&(abs(cu)<wd);ft=isf[T].all(1);tc=lc[T].mean(1)
hv=hand[cKDTree(c).query(lc)[1]];hd=hv[T].all(1)
nrm=np.cross(lc[T[:,1]]-lc[T[:,0]],lc[T[:,2]]-lc[T[:,0]]);under=(tc[:,2]<-.90)&(nrm[:,2]<0)
back=(tc[:,1]>.05)&(tc[:,2]<.35)
jobs=[(ft,3.),(hd&~ft,1.7),(under&~ft&~hd,.25),(back&~under&~ft&~hd,.75),(~(ft|hd|under|back),1.)]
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
