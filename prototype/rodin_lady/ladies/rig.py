"""python3 rig_storm.py : w/full.npz + pictures -> rig/storm_mage_rig.blend, storm_mage.glb, storm_mage.json
Her standing pose is the rest pose; every move is laid on top of it, so sleeves, cape and hair keep their shape."""
import bpy,bmesh,json,math,os,sys,numpy as np,heapq
from mathutils import Vector,Matrix,Quaternion
from mathutils.kdtree import KDTree
from cls import P,T,UV,k,cf,who,I
OUT=f'/tmp/{who}/rig';os.makedirs(OUT,exist_ok=True);w=f'/tmp/{who}/w/';V=lambda *a:Vector(a)
SC=1/1.9;CY=cf.get('cy',-.03);X0=cf['O'][0];OFF=np.array([X0,-.02,-.948]);to=lambda p:(np.asarray(p)-OFF)*SC
bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene
# ---- the mesh: long triangles of dress and cape are split so that cloth can bend
me=bpy.data.meshes.new(I);me.from_pydata(P.tolist(),[],T.tolist());u=me.uv_layers.new(name='atlas');u.data.foreach_set('uv',UV.astype('f4').ravel());at=me.attributes.new('kind','INT','FACE');fk=np.array([np.bincount(k[t]).argmax() for t in T]);
for f,kk in enumerate(k[T]): # a corner of staff makes the face staff only when all agree
    if len(set(kk))>1 and 8 in kk:fk[f]=[c for c in kk if c!=8][0]
at.data.foreach_set('value',fk.astype(np.int32))
va=me.attributes.new('vk','INT','POINT');va.data.foreach_set('value',k.astype(np.int32))
bm=bmesh.new();bm.from_mesh(me);loosev=[v for v in bm.verts if not v.link_faces];bmesh.ops.delete(bm,geom=loosev,context='VERTS');lay=bm.verts.layers.int['vk'];old=set(bm.verts)
for r in range(3):
    e=[e for e in bm.edges if e.calc_length()>.085 and not any(v[lay] in(2,3,6,7,8,9) for v in e.verts)]
    if not e:break
    for q in e:pass
    keep={v for v in bm.verts};bmesh.ops.subdivide_edges(bm,edges=e,cuts=1);bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>3])
    fl=bm.faces.layers.int['kind']
    for v in bm.verts:
        if v not in keep:v[lay]=np.bincount([f[fl] for f in v.link_faces]).argmax()
def close(edges): # a cut is closed on both sides with the colour beside it
    ul=bm.loops.layers.uv.active;have=set(bm.faces);edges=[e for e in edges if e.is_valid and len(e.link_faces)==1];r=bmesh.ops.holes_fill(bm,edges=edges,sides=0)['faces'];r=bmesh.ops.triangulate(bm,faces=r)['faces'] if r else []
    import cv2;im=cv2.GaussianBlur(cv2.imread(w+I+'_color.png').astype('f4'),(0,0),1.5);rs=set(r);seen=set()
    for f0 in r:
        if f0 in seen:continue
        grp=[];st=[f0];seen.add(f0)
        while st:
            f=st.pop();grp.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g in rs and g not in seen:seen.add(g);st.append(g)
        uv=[l[ul].uv*.6+(l.link_loop_next[ul].uv+l.link_loop_prev[ul].uv)*.2 for f in grp for v in f.verts for l in v.link_loops if l.face in have]
        if not uv:continue
        c=np.array([im[min(2047,int((1-q.y)*2048)),min(2047,int(q.x*2048))] for q in uv]);best=uv[int(np.linalg.norm(c-np.median(c,0),axis=1).argmin())]
        for f in grp:
            f.smooth=True
            for i,l in enumerate(f.loops):l[ul].uv=(best.x+(i==1)*4e-4,best.y+(i==2)*4e-4)
    bmesh.ops.recalc_face_normals(bm,faces=r);print('closed with',len(r))
def rim(faces):return {e for f in faces for e in f.edges}
bm.verts.index_update();X=np.array([v.co[:] for v in bm.verts]);K=np.array([v[lay] for v in bm.verts]);ed=[(e.verts[0].index,e.verts[1].index) for e in bm.edges];nv=len(X);nb=[[] for _ in range(nv)]
for a,b in ed:nb[a].append(b);nb[b].append(a)
def dist(seeds,pen=None):
    d=np.full(nv,9.);h=[]
    for s in seeds:d[s]=0;h.append((0.,s))
    heapq.heapify(h)
    while h:
        q,a=heapq.heappop(h)
        if q>d[a]:continue
        for b in nb[a]:
            if K[b] in(8,1,2,9):continue
            z=q+np.linalg.norm(X[a]-X[b])
            if z<d[b]:d[b]=z;heapq.heappush(h,(z,b))
    return d
x,y,z=X.T;x=x-X0;dR=dist(np.where(K==6)[0]);dL=dist(np.where(K==7)[0]);wz=cf['waist'];dB=dist(np.where((K==0)&(abs(x)<.09)&(z<wz+.32))[0])
J=cf['J'];sgR=np.array(J['armR']);bx=cf['bodyx']
lineR=lambda A:A;half=lambda zz:np.interp(zz,[wz-.1,wz,wz+.2,J['armR'][2]],bx)
# what is arm and what is dress: the free side of the skirt tells how wide the skirt is under the hanging sleeve
def seg(P_,A,B):
    A=np.array([A[0]+X0,*A[1:]]);B=np.array([B[0]+X0,*B[1:]]);t=np.clip((P_-A)@(B-A)/((B-A)@(B-A)),0,1);return np.linalg.norm(P_-A-t[:,None]*(B-A),axis=1)
for sd,kh,ks,A,E_2,Hn,zl in((-1,6,4,J['armR'],J['foreR'],J['handR'],cf['sleeve'][0]),(1,7,5,J['armL'],J['foreL'],J['handL'],cf['sleeve'][1])):
    d1=np.minimum(seg(X,A,E_2),seg(X,E_2,Hn));sx=x*sd;tb=cf['edge'][sd>0];out=sx>np.interp(z,*tb);hd=np.array(cf['hands'][0 if sd<0 else 1]);dh=np.linalg.norm(X-hd,axis=1)
    m=(K==0)&out&(sx>0)&(z>zl)&(z<A[2]+.03)&(d1<cf.get('thick',(.25,.12))[sd>0]);K[m]=ks
    if sd>0:m=((K==0)|(K==5))&(sx>np.interp(z,*tb)-cf.get('curl',0)*(y<CY-.1))&(sx>hd[0]-X0-cf.get('fing',.075))&(dh<.19)&(z<hd[2]+.02);K[m]=7
    far_=(K==ks)&(z>wz+.05)&(seg(X,A,E_2)>cf.get('lock',9))&(y>0);K[far_]=2
if (K==8).any():K[(K==0)&(np.linalg.norm(X-np.array(cf['hands'][0]),axis=1)<.24)&(y<-.2)&(z>.3)&(x<-.27)]=8
_e=np.array(ed)
for it in range(4): # ragged borders between arm and dress are evened out
    vote=np.zeros((nv,9));np.add.at(vote,(_e[:,0],K[_e[:,1]]),1);np.add.at(vote,(_e[:,1],K[_e[:,0]]),1);vote[np.arange(nv),K]+=1.2;n_=vote.argmax(1);ch=np.isin(K,(0,4,5,7,6))&np.isin(n_,(0,4,5,7,6));K[ch]=n_[ch]
br=[f for f in bm.faces if 0 in (q_:={int(K[v.index]) for v in f.verts}) and q_&{4,5,6,7} and f.calc_center_median().z<cf['cutz']];print('sleeve to dress',len(br),'verts',nv,'faces',len(bm.faces),np.bincount(K));rb_=rim(br);bmesh.ops.delete(bm,geom=br,context='FACES_ONLY');close([e for e in bm.edges if len(e.link_faces)==1 and all(K[v.index] in(0,4,5,6,7) for v in e.verts)]);bm.verts.index_update()
if cf.get('clean'): # what the filler left open: every ring on its own, in the green of the skirt beside it
    ul=bm.loops.layers.uv.active;import cv2;im=cv2.GaussianBlur(cv2.imread(w+I+'_color.png').astype('f4'),(0,0),3);bm.verts.ensure_lookup_table()
    def grow(edges):
        free=set(edges);made=[]
        while free:
            e=free.pop();path=[e.verts[0],e.verts[1]];
            while True:
                nx=[q for q in path[-1].link_edges if q in free]
                if not nx:break
                q=nx[0];free.discard(q);v=q.other_vert(path[-1])
                if v in path:
                    i=path.index(v);ring=path[i:]
                    if len(ring)>2:
                        try:made.append(bm.faces.new(ring))
                        except ValueError:pass
                    path=path[:i+1]
                    if len(path)<2:break
                else:path.append(v)
        return made
    r=grow([e for e in bm.edges if len(e.link_faces)==1]);r=bmesh.ops.triangulate(bm,faces=r)['faces'];bmesh.ops.recalc_face_normals(bm,faces=r);print('rings',len(r),'open',sum(len(e.link_faces)==1 for e in bm.edges))
    cand=[(l[ul].uv.copy(),l.vert) for f in bm.faces if f not in set(r) for l in f.loops if K[l.vert.index]==0 and X[l.vert.index][0]>.1 and -.3<X[l.vert.index][2]<.15 and l.vert.normal.x>.3]
    c=np.array([im[min(2047,int((1-q.y)*2048)),min(2047,int(q.x*2048))] for q,_ in cand]);L_=c.mean(1);t_=np.median(c[L_>np.percentile(L_,45)],0);uvb=cand[int(np.linalg.norm(c-t_,axis=1).argmin())][0];print('green',t_)
    patch=set(r)|{f for f in bm.faces if all(K[v.index]==0 for v in f.verts) and max((f.loops[i][ul].uv-f.loops[0][ul].uv).length for i in range(3))<7e-4 and f.calc_center_median().z<.3 and f.calc_center_median().x>.05}
    for f in patch:
        f.smooth=True
        if K[f.verts[0].index]==0:
            for i,l in enumerate(f.loops):l[ul].uv=(uvb.x+(i==1)*4e-4,uvb.y+(i==2)*4e-4)
    bm.verts.index_update()
nb=[[] for _ in range(nv)]
for e in bm.edges:
    if cf.get('clean') and not e.link_faces:continue
    a,b=e.verts[0].index,e.verts[1].index;nb[a].append(b);nb[b].append(a)
bm.to_mesh(me);bm.free();ob=bpy.data.objects.new(I,me);S.collection.objects.link(ob)
for p in me.polygons:p.use_smooth=True
# ---- bones
H={**dict(pelvis=(0,CY+.01,wz-.04),spine=(0,CY+.01,wz+.08),chest=(0,CY+.01,wz+.2)),**J};H={b:(p[0]+X0,p[1],p[2]) for b,p in H.items()};PAR=dict(pelvis=None,spine='pelvis',chest='spine',neck='chest',head='neck',armR='chest',foreR='armR',handR='foreR',weapon='handR',armL='chest',foreL='armL',handL='foreL')
SA=[-157.5,-112.5,-67.5,-22.5,22.5,67.5,112.5,157.5];rs=cf['skirt'];SK=[(a,X0+rs[0]*math.sin(math.radians(a)),CY-rs[0]*math.cos(math.radians(a))) for a in SA]
for i,(a,px,py) in enumerate(SK):
    for j,(zz,o) in enumerate(((wz-.10,1),(-.42,rs[1]))):b=f'skirt{i}_{j}';H[b]=(X0+(px-X0)*o,CY+(py-CY)*o,zz);PAR[b]='pelvis' if j==0 else f'skirt{i}_0'
HX=[X0+q for q in cf['hx']];hz=cf['hz']
for i,cx in enumerate(HX):
    for j in range(3):b=f'hair{i}_{j}';H[b]=(X0+(cx-X0)*(1+.2*j),hz[j][1],hz[j][0]);PAR[b]='head' if j==0 else f'hair{i}_{j-1}'
order=list(H);ix={b:i for i,b in enumerate(order)};W=np.zeros((nv,len(order)));sm=lambda v,a,b:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
def cols(val,cs): # share between neighbouring columns
    cs=np.array(cs);o=np.zeros((len(val),len(cs)));v=np.clip(val,cs[0],cs[-1]);j=np.clip(np.searchsorted(cs,v)-1,0,len(cs)-2);t=(v-cs[j])/(cs[j+1]-cs[j]);t=t*t*(3-2*t);r=np.arange(len(val));o[r,j]=1-t;o[r,j+1]=t;return o
def put(m,b,v):W[m,ix[b]]+=v[m] if np.ndim(v) else v
zw=z-wz+.12;trunk=lambda m,s=1.:(put(m,'pelvis',(1-sm(zw,.1,.2))*s),put(m,'spine',sm(zw,.1,.2)*(1-sm(zw,.24,.38))*s),put(m,'chest',sm(zw,.24,.38)*s))
m=K==0;dn=sm(-z,-(wz-.04),-(wz-.40));trunk(m,1-dn);an=np.degrees(np.arctan2(x,-(y-CY)));q_=((an+157.5)%360)/45;i0_=q_.astype(int)%8;t_=q_-np.floor(q_);t_=t_*t_*(3-2*t_);c=np.zeros((nv,8));r_=np.arange(nv);c[r_,i0_]=1-t_;c[r_,(i0_+1)%8]+=t_;lo=sm(-z,.25,.65)
for i in range(8):put(m,f'skirt{i}_0',c[:,i]*dn*(1-lo));put(m,f'skirt{i}_1',c[:,i]*dn*lo)
m=(K==3)|(K==9);zn=cf['chin'];n1=sm(z,zn-.06,zn-.015);n2=sm(z,zn-.02,zn+.03);n2=np.where(K==9,1,n2);n1=np.where(K==9,1,n1);put(m,'chest',1-n1);put(m,'neck',n1*(1-n2));put(m,'head',n1*n2)
x=X[:,0];zh=hz[0][0];m=K==2;back=sm(y,-.03,.08);d0=sm(-z,-(zh+.04),-(zh-.08));d1=sm(-z,-(hz[1][0]+.07),-(hz[1][0]-.07));d2=sm(-z,-(hz[2][0]+.07),-(hz[2][0]-.07));c=cols(x,HX);fr=(1-back)*sm(-z,-(zh-.02),-(zh-.16));put(m,'head',(1-d0)*(1-fr));put(m,'chest',fr)
d0=d0*(1-fr)
s_=(1-d0)*0
for i in range(3):put(m,f'hair{i}_0',c[:,i]*d0*(1-d1));put(m,f'hair{i}_1',c[:,i]*d0*d1*(1-d2));put(m,f'hair{i}_2',c[:,i]*d0*d1*d2)
def limb(m,A,E,Hn,ba,bf,bh):
    A,E,Hn=map(np.array,(A,E,Hn));f=(Hn-E)/np.linalg.norm(Hn-E);s=(X-E)@f; up=(X-E)@((A-E)/np.linalg.norm(A-E)); t=sm(s-up*.9,-.10,.10);h=sm(s,np.linalg.norm(Hn-E)-.05,np.linalg.norm(Hn-E)+.02)*(K==(6 if bh=='handR' else 7));put(m,ba,1-t);put(m,bf,t*(1-h));put(m,bh,t*h)
limb((K==4)|(K==6),H['armR'],H['foreR'],H['handR'],'armR','foreR','handR');limb((K==5)|(K==7),H['armL'],H['foreL'],H['handL'],'armL','foreL','handL');m=K==6;W[m]=0;put(m,'handR',1.)
m=K==8;put(m,'handR',1.)
s=W.sum(1);print('no weight',(s<1e-6).sum());W[s<1e-6,ix['chest']]=1;W/=W.sum(1,keepdims=True)
fix=(K==8)|(K==6)|(K==9)|((K==3)&(z>cf['chin']+.08));i0=np.concatenate([[a]*len(n) for a,n in enumerate(nb)]).astype(int);i1=np.concatenate(nb).astype(int);cnt=np.maximum(np.bincount(i0,minlength=nv),1)[:,None]
ln=np.linalg.norm(X[i0]-X[i1],axis=1);
for it in range(26):
    A=np.zeros_like(W);np.add.at(A,i0,W[i1]);A/=cnt;A[np.bincount(i0,minlength=nv)==0]=W[np.bincount(i0,minlength=nv)==0];W=np.where(fix[:,None],W,.45*W+.55*A)
if cf.get('clean'): # the skirt never hangs on the arm
    lw=np.where((K==0)[:,None],sm(X[:,2],wz+.06,wz+.18)[:,None],1.)
    for b_ in('armL','foreL','handL','armR','foreR','handR'):W[:,ix[b_]]*=lw[:,0]
    zz_=W.sum(1)<1e-4;W[zz_,ix['pelvis']]=1;W/=W.sum(1,keepdims=True)
top=np.argsort(-W,1)[:,:4];W4=np.zeros_like(W);np.put_along_axis(W4,top,np.take_along_axis(W,top,1),1);W4[W4<.01]=0;W4/=W4.sum(1,keepdims=True)
co=to(X);me.vertices.foreach_set('co',co.astype('f4').ravel());me.update();h={b:Vector(to(H[b])) for b in order}
for b in order:
    g_=ob.vertex_groups.new(name=b)
    for v in np.where(W4[:,ix[b]]>0)[0]:g_.add([int(v)],float(W4[v,ix[b]]),'REPLACE')
mt=bpy.data.materials.new(I);mt.use_nodes=True;me.materials.append(mt);t=mt.node_tree;bs=t.nodes['Principled BSDF'];Ln=t.links.new;q={}
for n in('color','orm','normal'):
    q[n]=t.nodes.new('ShaderNodeTexImage');q[n].image=bpy.data.images.load(w+f'{I}_{n}.png');q[n].image.name=f'{I}_{n}'
    if n!='color':q[n].image.colorspace_settings.name='Non-Color'
sp=t.nodes.new('ShaderNodeSeparateColor');nm=t.nodes.new('ShaderNodeNormalMap');Ln(q['color'].outputs[0],bs.inputs['Base Color']);Ln(q['orm'].outputs[0],sp.inputs[0]);Ln(sp.outputs[1],bs.inputs['Roughness']);Ln(sp.outputs[2],bs.inputs['Metallic']);Ln(q['normal'].outputs[0],nm.inputs[1]);Ln(nm.outputs[0],bs.inputs['Normal'])
arm=bpy.data.objects.new('rig',bpy.data.armatures.new('rig'));S.collection.objects.link(arm);bpy.context.view_layer.objects.active=arm;bpy.ops.object.mode_set(mode='EDIT')
for b in order:e=arm.data.edit_bones.new(b);e.head=h[b];e.tail=e.head+Vector((0,.05,0));e.roll=0
for b in order:
    if PAR[b]:arm.data.edit_bones[b].parent=arm.data.edit_bones[PAR[b]]
bpy.ops.object.mode_set(mode='POSE');[setattr(b,'rotation_mode','QUATERNION') for b in arm.pose.bones];ob.parent=arm;md=ob.modifiers.new('rig','ARMATURE');md.object=arm;arm.animation_data_create();FPS=60;S.render.fps=FPS
# ---- moves
D2=math.radians;sin=lambda a:math.sin(2*math.pi*a);cos=lambda a:math.cos(2*math.pi*a)
def R(ax=0,ay=0,az=0):return Quaternion((0,0,1),D2(az))@Quaternion((0,1,0),D2(ay))@Quaternion((1,0,0),D2(ax))
def keyed(t,ks): # smooth way through (time, value) pairs
    ks=[(a,np.atleast_1d(np.array(v,float))) for a,v in ks]
    if t<=ks[0][0]:return ks[0][1]
    for (a,p),(b,q) in zip(ks,ks[1:]):
        if t<=b:s=(t-a)/(b-a);s=s*s*(3-2*s);return p+(q-p)*s
    return ks[-1][1]
ROSE=float(who=='rose');HK=.55 if ROSE else 1.
exec(open('/tmp/ladies/moves.py').read())
def wear(fn,t,L,loop):
    st=fn(t);st2=dict(st);st2.update(loose(st,fn,t,L,loop));D={};pos={}
    for b in order:
        u=PAR[b];Q=D[u] if u else Quaternion();loc=Vector(st['move']) if u is None else Vector()
        q=R(*st2.get(b,(0,0,0)))
        D[b]=Q@q;pos[b]=(pos[u]+Q@(h[b]-h[u]) if u else h[b]+loc);st2['_'+b]=q
    return st2,D,pos
ACTS=dict(idle=(idle,4.,1,[]),walk=(walk,1.25,1,[]),atk1=(atk1,1.3,0,[.56]),atk2=(atk2,1.4,0,[.7]),ready=(ready,1.6,0,[.4]),hit=(hit,.62,0,[]),fall=(fall,1.8,0,[]));notes={}
for name,(fn,L,loop,hits) in ACTS.items():
    n=round(L*FPS);act=bpy.data.actions.new(name);act.use_fake_user=True;arm.animation_data.action=act;last={};low=[]
    for f in range(0,n+1,2) if n%2==0 else list(range(0,n,2))+[n]:
        st,D,pos=wear(fn,0 if loop and f==n else f/FPS,L,loop);low.append(pos['handR'].z)
        for b in order:
            q=st['_'+b].copy()
            if b in last and last[b].dot(q)<0:q.negate()
            last[b]=q;pb=arm.pose.bones[b];pb.rotation_quaternion=q;pb.keyframe_insert('rotation_quaternion',frame=f)
        arm.pose.bones['pelvis'].location=st['move'];arm.pose.bones['pelvis'].keyframe_insert('location',frame=f)
    notes[name]=dict(len=round(n/FPS,3),loop=bool(loop),hit=hits,low=round(float(np.argmin(low))*2/FPS,2));tk=arm.animation_data.nla_tracks.new();tk.name=name;tk.strips.new(name,0,act);tk.mute=True
notes['walk']['pace']=.46;notes['hand']=dict(tip=0,way=[0,-1,0]);notes['blows']=dict(one=['atk1','atk1','atk2'],many=['atk2']);notes['thud']=.95
arm.animation_data.action=None;bpy.ops.object.mode_set(mode='OBJECT');json.dump(notes,open(f'{OUT}/{I}.json','w'));bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{I}_rig.blend')
bpy.ops.export_scene.gltf(filepath=f'{OUT}/{I}.glb',export_animation_mode='NLA_TRACKS',export_force_sampling=False,export_optimize_animation_size=True,export_image_format='JPEG',export_jpeg_quality=92);print('done',os.path.getsize(f'{OUT}/{I}.glb')//1024,'KB',len(me.polygons),'faces')
