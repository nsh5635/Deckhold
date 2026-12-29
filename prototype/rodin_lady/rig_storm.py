"""python3 rig_storm.py : w/full.npz + pictures -> rig/storm_mage_rig.blend, storm_mage.glb, storm_mage.json
Her standing pose is the rest pose; every move is laid on top of it, so sleeves, cape and hair keep their shape."""
import bpy,bmesh,json,math,os,sys,numpy as np,heapq
from mathutils import Vector,Matrix,Quaternion
from mathutils.kdtree import KDTree
from cls import P,T,UV,k,B
OUT='/tmp/sm/rig';os.makedirs(OUT,exist_ok=True);w='/tmp/sm/w/';V=lambda *a:Vector(a)
SC=1/1.9;OFF=np.array([.03,-.02,-.945]);to=lambda p:(np.asarray(p)-OFF)*SC
bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene
# ---- the mesh: long triangles of dress and cape are split so that cloth can bend
me=bpy.data.meshes.new('storm_mage');me.from_pydata(P.tolist(),[],T.tolist());u=me.uv_layers.new(name='atlas');u.data.foreach_set('uv',UV.astype('f4').ravel());at=me.attributes.new('kind','INT','FACE');fk=np.array([np.bincount(k[t]).argmax() for t in T]);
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
# staff and hem meet the dress nowhere but in the hand
cut=[f for f in bm.faces if len({v[lay]==8 for v in f.verts})>1 and not any(v[lay] in(6,) for v in f.verts) and (f.calc_center_median()-V(-.26,-.31,.43)).length>.12];rc=list({e for f in cut for e in f.edges});bmesh.ops.delete(bm,geom=cut,context='FACES_ONLY');print('cut from staff',len(cut))

def close(edges): # a cut is closed on both sides with the colour beside it
    ul=bm.loops.layers.uv.active;have=set(bm.faces);edges=[e for e in edges if e.is_valid and len(e.link_faces)==1];r=bmesh.ops.holes_fill(bm,edges=edges,sides=0)['faces'];r=bmesh.ops.triangulate(bm,faces=r)['faces'] if r else []
    import cv2;im=cv2.GaussianBlur(cv2.imread(w+'storm_mage_color.png').astype('f4'),(0,0),1.5);rs=set(r);seen=set()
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
        pt=np.load(w+'patch.npy')
        c=np.array([im[min(2047,int((1-q.y)*2048)),min(2047,int(q.x*2048))] for q in uv]);best=uv[int(np.linalg.norm(c-np.median(c,0),axis=1).argmin())]
        for f in grp:
            f.smooth=True
            for i,l in enumerate(f.loops):v_=l.vert.co;l[ul].uv=(pt[0]+pt[2]*(2*min(1,max(0,(v_.y-pt[3])/(pt[4]-pt[3])))-1),pt[1]+pt[2]*(2*min(1,max(0,(v_.z-pt[5])/(pt[6]-pt[5])))-1))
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
x,y,z=X.T;dR=dist(np.where(K==6)[0]);dL=dist(np.where(K==7)[0]);dB=dist(np.where((K==0)&(abs(x-.03)<.07)&(y<-.05)&(z<.45))[0])
sR=(K!=1)&(K!=8)&(K!=2)&(((K==4)|(K==0))&(x<-.1)&(z>-.08)&(z<.5)&(dR<dB*1.35));sL=(((K==5)|(K==0)|((K==1)&(y<.02)&(z<.1)&(z>-.02)&(x<.40)))&(x>.17)&(z>-.16)&(z<.5)&(dL<dB*1.35));K[(K==4)|(K==5)]=0;K[sR]=4;K[sL]=5
br=[f for f in bm.faces if {v[lay]*0+K[v.index] for v in f.verts} in({0,4},{0,5}) and f.calc_center_median().z<.33];print('sleeve to dress',len(br),'verts',nv,'faces',len(bm.faces),np.bincount(K));rb_=rim(br);bmesh.ops.delete(bm,geom=br,context='FACES_ONLY');close([e for e in bm.edges if len(e.link_faces)==1 and all(K[v.index] in(0,4,5) for v in e.verts)]);bm.verts.index_update()
nb=[[] for _ in range(nv)]
for e in bm.edges:a,b=e.verts[0].index,e.verts[1].index;nb[a].append(b);nb[b].append(a)
bm.to_mesh(me);bm.free();ob=bpy.data.objects.new('storm_mage',me);S.collection.objects.link(ob)
for p in me.polygons:p.use_smooth=True
# ---- bones
H=dict(pelvis=(.03,-.02,.08),spine=(.03,-.02,.2),chest=(.03,-.02,.34),neck=(.02,.0,.60),head=(.015,-.03,.68),armR=(-.12,.0,.50),foreR=(-.21,-.05,.24),handR=(-.25,-.25,.41),weapon=(-.257,-.31,.43),armL=(.18,.0,.50),foreL=(.27,-.05,.24),handL=(.305,-.2,.07));PAR=dict(pelvis=None,spine='pelvis',chest='spine',neck='chest',head='neck',armR='chest',foreR='armR',handR='foreR',weapon='handR',armL='chest',foreL='armL',handL='foreL')
SK=[(a,.03+.17*math.sin(math.radians(a)),-.03-.17*math.cos(math.radians(a))) for a in(-110,-55,-18,18,55,110)]
for i,(a,px,py) in enumerate(SK):
    for j,(zz,o) in enumerate(((.0,1),(-.45,1.7))):b=f'skirt{i}_{j}';H[b]=(.03+(px-.03)*o,-.03+(py+.03)*o,zz);PAR[b]='pelvis' if j==0 else f'skirt{i}_0'
CX=(-.42,-.2,.03,.26,.48)
for i,cx in enumerate(CX):
    for j,(zz,yy,o) in enumerate(((.40,.12,.5),(.05,.22,.85),(-.35,.27,1.),(-.68,.32,1.05))):b=f'cape{i}_{j}';H[b]=(.03+(cx-.03)*o,yy-abs(cx-.03)*.25,zz);PAR[b]='chest' if j==0 else f'cape{i}_{j-1}'
HX=(-.1,.05,.24)
for i,cx in enumerate(HX):
    for j,(zz,yy) in enumerate(((.74,.10),(.56,.16),(.38,.2))):b=f'hair{i}_{j}';H[b]=(cx*(1+.2*j),yy-(.05 if i==2 else 0),zz);PAR[b]='head' if j==0 else f'hair{i}_{j-1}'
order=list(H);ix={b:i for i,b in enumerate(order)};W=np.zeros((nv,len(order)));sm=lambda v,a,b:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
def cols(val,cs): # share between neighbouring columns
    cs=np.array(cs);o=np.zeros((len(val),len(cs)));v=np.clip(val,cs[0],cs[-1]);j=np.clip(np.searchsorted(cs,v)-1,0,len(cs)-2);t=(v-cs[j])/(cs[j+1]-cs[j]);t=t*t*(3-2*t);r=np.arange(len(val));o[r,j]=1-t;o[r,j+1]=t;return o
def put(m,b,v):W[m,ix[b]]+=v[m] if np.ndim(v) else v
trunk=lambda m,s=1.:(put(m,'pelvis',(1-sm(z,.1,.2))*s),put(m,'spine',sm(z,.1,.2)*(1-sm(z,.24,.38))*s),put(m,'chest',sm(z,.24,.38)*s))
m=K==0;dn=sm(-z,-.06,.35);trunk(m,1-dn);an=np.degrees(np.arctan2(x-.03,-(y+.03)));c=cols(an,[a for a,_,_ in SK]);lo=sm(-z,.25,.65)
for i in range(len(SK)):put(m,f'skirt{i}_0',c[:,i]*dn*(1-lo));put(m,f'skirt{i}_1',c[:,i]*dn*lo)
m=(K==3)|(K==9);n1=sm(z,.575,.625);n2=sm(z,.635,.70);n2=np.where(K==9,1,n2);n1=np.where(K==9,1,n1);put(m,'chest',1-n1);put(m,'neck',n1*(1-n2));put(m,'head',n1*n2)
m=K==2;back=sm(y,-.03,.08)*sm(-z,-.76,-.62);side=sm(-z,-.70,-.55);d0=np.maximum(back,side)*sm(-z,-.80,-.62);d1=sm(-z,-.62,-.48);d2=sm(-z,-.45,-.30);c=cols(x,HX);put(m,'head',1-d0)
for i in range(3):put(m,f'hair{i}_0',c[:,i]*d0*(1-d1));put(m,f'hair{i}_1',c[:,i]*d0*d1*(1-d2));put(m,f'hair{i}_2',c[:,i]*d0*d1*d2)
m=K==1;g0=sm(-z,-.56,-.38);g=[sm(-z,-.25,-.0),sm(-z,.12,.42),sm(-z,.48,.78)];c=cols(x,[.03+(q-.03)*.9 for q in CX]);put(m,'chest',1-g0);T_=1.
lev=[1-g[0],g[0]*(1-g[1]),g[0]*g[1]*(1-g[2]),g[0]*g[1]*g[2]]
for i in range(5):
    for j in range(4):put(m,f'cape{i}_{j}',c[:,i]*g0*lev[j])
def limb(m,A,E,Hn,ba,bf,bh):
    A,E,Hn=map(np.array,(A,E,Hn));f=(Hn-E)/np.linalg.norm(Hn-E);s=(X-E)@f; up=(X-E)@((A-E)/np.linalg.norm(A-E)); t=sm(s-up*.9,-.10,.10);h=sm(s,np.linalg.norm(Hn-E)-.05,np.linalg.norm(Hn-E)+.02)*(K==(6 if bh=='handR' else 7));put(m,ba,1-t);put(m,bf,t*(1-h));put(m,bh,t*h)
limb((K==4)|(K==6),H['armR'],H['foreR'],H['handR'],'armR','foreR','handR');limb((K==5)|(K==7),H['armL'],H['foreL'],H['handL'],'armL','foreL','handL');m=K==6;W[m]=0;put(m,'handR',1.)
m=K==8;put(m,'weapon',1.)
s=W.sum(1);print('no weight',(s<1e-6).sum());W[s<1e-6,ix['chest']]=1;W/=W.sum(1,keepdims=True)
fix=(K==8)|(K==6)|(K==9)|((K==3)&(z>.70));i0=np.concatenate([[a]*len(n) for a,n in enumerate(nb)]).astype(int);i1=np.concatenate(nb).astype(int);cnt=np.maximum(np.bincount(i0,minlength=nv),1)[:,None]
ln=np.linalg.norm(X[i0]-X[i1],axis=1);
for it in range(26):
    A=np.zeros_like(W);np.add.at(A,i0,W[i1]);A/=cnt;A[np.bincount(i0,minlength=nv)==0]=W[np.bincount(i0,minlength=nv)==0];W=np.where(fix[:,None],W,.45*W+.55*A)
top=np.argsort(-W,1)[:,:4];W4=np.zeros_like(W);np.put_along_axis(W4,top,np.take_along_axis(W,top,1),1);W4[W4<.01]=0;W4/=W4.sum(1,keepdims=True)
co=to(X);me.vertices.foreach_set('co',co.astype('f4').ravel());me.update();h={b:Vector(to(H[b])) for b in order}
for b in order:
    g_=ob.vertex_groups.new(name=b)
    for v in np.where(W4[:,ix[b]]>0)[0]:g_.add([int(v)],float(W4[v,ix[b]]),'REPLACE')
mt=bpy.data.materials.new('storm_mage');mt.use_nodes=True;me.materials.append(mt);t=mt.node_tree;bs=t.nodes['Principled BSDF'];Ln=t.links.new;q={}
for n in('color','orm','normal'):
    q[n]=t.nodes.new('ShaderNodeTexImage');q[n].image=bpy.data.images.load(w+f'storm_mage_{n}.png');q[n].image.name=f'storm_mage_{n}'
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
def base(ph):return dict(pelvis=(0,.8*sin(ph),0),spine=(-.8*sin(2*ph+.1),0,0),chest=(-1.0*sin(2*ph+.05),-.6*sin(ph),.8*sin(ph+.2)),neck=(.5*sin(2*ph),0,1.5*sin(ph+.1)),head=(1.2*sin(ph+.3),.8*sin(ph),3.*sin(ph+.12)),armL=(-3+2.2*sin(ph+.3),-3-1.5*sin(2*ph+.2),0),foreL=(-5+3.5*sin(ph+.4),0,2*sin(ph)),handL=(5*sin(ph+.55),3*sin(2*ph),0),armR=(.5*sin(2*ph),0,0),move=(0,0,-.0015+.0015*sin(2*ph)),staff=(0,.4*sin(ph),0),wind=.8,push=(0,0))
def idle(t):return base(t/4)
def walk(t):
    p=t/1.25;s=sin(p);return dict(pelvis=(2.5,1.6*s,3.5*s),spine=(1.5,-1*s,-2*s),chest=(1,-1*s,-4*s),neck=(-2,0,1.2*s),head=(-2,.8*s,1.6*s),armL=(-6-15*s,-3,0),foreL=(-10-7*s,0,0),handL=(-6*sin(p-.12),0,0),armR=(3+7*s,0,0),foreR=(-3-3*s,0,0),move=(0,0,-.004+.007*cos(2*p)),staff=(2-4.5*cos(p),0,0),wind=1.1,push=(s,-s),walk=1,back=7)
def atk1(t): # the staff drawn back, then driven forward; the free hand sweeps with it
    a=lambda *ks:tuple(keyed(t,ks));e=min(1,t/.2)*min(1,(1.3-t)/.25)
    return dict(pelvis=a((0,(0,0,0)),(.34,(-3,0,-9)),(.58,(7,0,9)),(.8,(6,0,7)),(1.3,(0,0,0))),spine=a((0,(0,0,0)),(.34,(-4,0,-8)),(.58,(6,0,8)),(.8,(5,0,6)),(1.3,(0,0,0))),chest=a((0,(0,0,0)),(.34,(-5,0,-10)),(.58,(5,0,12)),(.8,(4,0,9)),(1.3,(0,0,0))),neck=a((0,(0,0,0)),(.34,(3,0,10)),(.58,(-5,0,-10)),(.8,(-4,0,-8)),(1.3,(0,0,0))),head=a((0,(0,0,0)),(.34,(5,0,12)),(.58,(-8,0,-12)),(.8,(-7,0,-10)),(1.3,(0,0,0))),
     armR=a((0,(0,0,0)),(.34,(-14,12,-6)),(.56,(-46,6,8)),(.8,(-42,6,6)),(1.3,(0,0,0))),foreR=a((0,(0,0,0)),(.34,(-22,0,0)),(.56,(22,0,0)),(.8,(18,0,0)),(1.3,(0,0,0))),staff=a((0,(0,0,0)),(.34,(-16,8,0)),(.56,(38,-4,0)),(.8,(32,-3,0)),(1.3,(0,0,0))),armL=a((0,(-3,-3,0)),(.34,(-28,-10,0)),(.58,(9,-19,4)),(.85,(7,-15,3)),(1.3,(-3,-3,0))),foreL=a((0,(-5,0,0)),(.34,(-34,0,0)),(.58,(-8,0,0)),(1.3,(-5,0,0))),handL=a((0,(0,0,0)),(.34,(-18,0,0)),(.6,(20,0,0)),(1.3,(0,0,0))),move=a((0,(0,0,0)),(.34,(0,.022,-.006)),(.56,(0,-.05,-.012)),(.8,(0,-.045,-.01)),(1.3,(0,0,0))),wind=.8,push=(0,0),back=float(keyed(t,((0,0),(.3,-4),(.62,20),(.85,14),(1.3,0)))[0]))
def atk2(t): # staff and open hand go up, the lightning is called down
    a=lambda *ks:tuple(keyed(t,ks));L=1.4
    return dict(pelvis=a((0,(0,0,0)),(.48,(-3,0,0)),(.7,(5,0,0)),(L,(0,0,0))),spine=a((0,(0,0,0)),(.48,(-6,0,0)),(.7,(6,0,0)),(L,(0,0,0))),chest=a((0,(0,0,0)),(.48,(-7,0,0)),(.7,(6,0,0)),(L,(0,0,0))),neck=a((0,(0,0,0)),(.48,(-5,0,0)),(.7,(-4,0,0)),(L,(0,0,0))),head=a((0,(0,0,0)),(.48,(-9,0,-3)),(.7,(-5,0,0)),(L,(0,0,0))),
     armR=a((0,(0,0,0)),(.46,(-58,10,0)),(.7,(-30,6,0)),(.9,(-26,5,0)),(L,(0,0,0))),foreR=a((0,(0,0,0)),(.46,(-12,0,0)),(.7,(8,0,0)),(L,(0,0,0))),staff=a((0,(0,0,0)),(.46,(-6,5,0)),(.7,(20,0,0)),(.9,(17,0,0)),(L,(0,0,0))),armL=a((0,(-3,-3,0)),(.48,(-64,-14,48)),(.7,(-46,-10,26)),(.92,(-38,-10,20)),(L,(-3,-3,0))),foreL=a((0,(-5,0,0)),(.48,(-42,0,0)),(.7,(-6,0,0)),(L,(-5,0,0))),handL=a((0,(0,0,0)),(.48,(-22,0,0)),(.7,(12,0,0)),(L,(0,0,0))),move=a((0,(0,0,0)),(.48,(0,.008,.012)),(.7,(0,-.025,-.014)),(L,(0,0,0))),wind=1.,push=(0,0),back=float(keyed(t,((0,0),(.45,10),(.78,18),(L,0)))[0]))
def ready(t):
    a=lambda *ks:tuple(keyed(t,ks));L=1.6
    return dict(pelvis=(0,0,0),chest=a((0,(0,0,0)),(.4,(-4,0,-4)),(1.1,(-3,0,-3)),(L,(0,0,0))),neck=a((0,(0,0,0)),(.4,(3,0,3)),(L,(0,0,0))),head=a((0,(0,0,0)),(.4,(6,0,4)),(1.1,(5,0,3)),(L,(0,0,0))),armR=a((0,(0,0,0)),(.4,(-20,4,0)),(1.1,(-18,4,0)),(L,(0,0,0))),foreR=a((0,(0,0,0)),(.4,(-6,0,0)),(L,(0,0,0))),staff=a((0,(0,0,0)),(.4,(8,3,0)),(1.1,(7,3,0)),(L,(0,0,0))),armL=a((0,(-3,-3,0)),(.45,(-20,-16,0)),(1.1,(-18,-14,0)),(L,(-3,-3,0))),foreL=a((0,(-5,0,0)),(.45,(-26,0,0)),(1.1,(-22,0,0)),(L,(-5,0,0))),handL=a((0,(0,0,0)),(.45,(-14,0,0)),(L,(0,0,0))),move=(0,0,0),wind=1.,push=(0,0),back=float(keyed(t,((0,0),(.5,12),(1.1,9),(L,0)))[0]))
def hit(t):
    a=lambda *ks:tuple(keyed(t,ks));L=.62
    return dict(pelvis=a((0,(0,0,0)),(.12,(-5,0,6)),(L,(0,0,0))),spine=a((0,(0,0,0)),(.12,(-6,0,5)),(L,(0,0,0))),chest=a((0,(0,0,0)),(.13,(-8,3,7)),(L,(0,0,0))),head=a((0,(0,0,0)),(.09,(9,0,0)),(.2,(-7,3,-8)),(L,(0,0,0))),armL=a((0,(-3,-3,0)),(.14,(-16,-14,0)),(L,(-3,-3,0))),foreL=a((0,(-5,0,0)),(.14,(-26,0,0)),(L,(-5,0,0))),armR=a((0,(0,0,0)),(.14,(-8,4,0)),(L,(0,0,0))),staff=a((0,(0,0,0)),(.14,(-5,5,0)),(L,(0,0,0))),move=a((0,(0,0,0)),(.12,(0,.03,-.004)),(L,(0,0,0))),wind=.8,push=(0,0),back=float(keyed(t,((0,0),(.16,-9),(.35,5),(L,0)))[0]))
def fall(t): # she sinks, then lies back
    a=lambda *ks:tuple(keyed(t,ks))
    return dict(pelvis=a((0,(0,0,0)),(.35,(2,0,3)),(.95,(-84,0,6)),(1.05,(-81,0,6)),(1.15,(-84,0,6)),(1.8,(-84,0,6))),spine=a((0,(0,0,0)),(.35,(3,0,0)),(.95,(0,0,0)),(1.8,(0,0,0))),chest=a((0,(0,0,0)),(.35,(4,0,4)),(.95,(-3,0,0)),(1.8,(-3,0,0))),neck=a((0,(0,0,0)),(.35,(5,0,0)),(.95,(-4,0,0)),(1.8,(-4,0,0))),head=a((0,(0,0,0)),(.35,(9,0,6)),(.95,(4,0,14)),(1.8,(-2,0,20))),armR=a((0,(0,0,0)),(.35,(-10,6,0)),(1.0,(26,34,0)),(1.8,(30,36,0))),foreR=a((0,(0,0,0)),(1.0,(30,0,0)),(1.8,(34,0,0))),staff=a((0,(0,0,0)),(.35,(4,10,0)),(.95,(-80,26,0)),(1.1,(-84,30,0)),(1.8,(-84,30,0))),armL=a((0,(-3,-3,0)),(.35,(-24,-10,0)),(1.0,(4,-42,0)),(1.8,(8,-46,0))),foreL=a((0,(-5,0,0)),(.35,(-20,0,0)),(1.8,(6,0,0))),handL=(0,0,0),move=a((0,(0,0,0)),(.35,(0,.0,-.035)),(.95,(0,.10,-.37)),(1.8,(0,.10,-.37))),wind=.6*max(0,1-t),push=(0,0),back=float(keyed(t,((0,0),(.35,-4),(.95,0),(1.8,0)))[0]),flat=float(keyed(t,((.3,0),(.95,1)))[0]))
def loose(st,fn,t,L,loop): # cloth and hair lag behind the body and ride on the wind
    o={};wd=st['wind'];bk=st.get('back',0);fl=st.get('flat',0);ph=(t/L if loop else t/4);n=1 if L<2 else 1;at=lambda q:fn((t-q)%L if loop else max(0,t-q)) 
    late=[at(.07),at(.13),at(.2)];turn=lambda s:sum(np.array(s.get(b,(0,0,0)),float) for b in('pelvis','spine','chest'));now=turn(st)
    for i in range(5):
        for j in range(4):
            lag=(turn(late[min(j,2)])-now)*(.22 if j else .1)*(1-fl);a=[.25,1.1,1.9,2.6][j]*wd;o[f'cape{i}_{j}']=(-bk*[.12,.35,.4,.35][j]*-1*1+a*sin(ph*n-.13*j-.09*i)+lag[0]-now[0]*[.25,.3,.1,.0][j]*(1-fl)-fl*[4,12,16,10][j],a*.5*sin(ph*n-.11*j+.2*i),lag[2]*.5)
    hn=now+np.array(st.get('neck',(0,0,0)),float)+np.array(st.get('head',(0,0,0)),float);full_=lambda s:turn(s)+np.array(s.get('neck',(0,0,0)),float)+np.array(s.get('head',(0,0,0)),float)
    for i in range(3):
        for j in range(3):
            lag=(full_(late[j])-hn)*.3*(1-fl);a=[.8,2.2,3.4][j]*wd;o[f'hair{i}_{j}']=(bk*[.15,.4,.5][j]+a*sin(ph*n-.16*j-.12*i)+lag[0]-hn[0]*[.3,.2,.1][j]*(1-fl),a*.7*sin(ph*n-.14*j+.15*i)+lag[1],lag[2]-hn[2]*.2*(1-fl) if j==0 else lag[2]*.6)
    pu=st['push']
    for i,(an_,_,_) in enumerate(SK):
        s_=math.sin(D2(an_));c_=math.cos(D2(an_));lp=max(0,s_*1.0+.5);rp=max(0,-s_*1.0+.5);f=max(0,c_);p=(max(0,pu[0])*lp+max(0,pu[1])*rp)*f;l0=(turn(late[0])-now)
        for j in range(2):a=[.5,1.2][j]*wd;o[f'skirt{i}_{j}']=(-p*[17,-6][j]-(st['pelvis'][0]*[.8,.1][j])*(1-fl)+a*sin(ph*n+.17*i-.1*j)+bk*[.10,.15][j]+l0[0]*.15*(1-fl),a*.6*sin(ph*n+.2*i)*1-st['pelvis'][1]*(.8 if j==0 else 0)*(1-fl),l0[2]*.2)
    return o
def wear(fn,t,L,loop):
    st=fn(t);st2=dict(st);st2.update(loose(st,fn,t,L,loop));D={};pos={}
    for b in order:
        u=PAR[b];Q=D[u] if u else Quaternion();loc=Vector(st['move']) if u is None else Vector()
        q=R(*st2.get(b,(0,0,0)))
        if b=='handR':q=Q.inverted()@R(*st.get('staff',(0,0,0)))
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
arm.animation_data.action=None;bpy.ops.object.mode_set(mode='OBJECT');json.dump(notes,open(f'{OUT}/storm_mage.json','w'));bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/storm_mage_rig.blend')
bpy.ops.export_scene.gltf(filepath=f'{OUT}/storm_mage.glb',export_animation_mode='NLA_TRACKS',export_force_sampling=False,export_optimize_animation_size=True,export_image_format='JPEG',export_jpeg_quality=92);print('done',os.path.getsize(f'{OUT}/storm_mage.glb')//1024,'KB',len(me.polygons),'faces')
