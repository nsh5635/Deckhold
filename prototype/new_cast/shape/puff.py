"""python3 puff.py name... : a weapon from one flat drawing. The outline is puffed up to both sides and the drawing lies on both faces."""
import bpy,sys,numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as N
SRC='/mnt/project-files/새캐릭터/그림/무기/'
# cap: how thick (part of the shaft's half width) at a height: [(from the top 0..1, cap)], big = as round as it is wide
B=99
R={'sword':dict(turn=180,cap=[(0,.55),(.60,.55),(.62,B),(1,B)]),'sabre':dict(cap=[(0,.4),(.42,.4),(.52,B),(1,B)]),'dagger':dict(cap=[(0,.4),(.45,.4),(.5,B),(1,B)]),'axe':dict(cap=[(0,.35),(.38,.4),(.42,B),(1,B)],mid=.055),
 'pike':dict(cap=[(0,1),(.16,1),(.17,B),(1,B)],flag=.4),'lance':dict(cap=[(0,.6),(.2,.6),(.22,B),(1,B)]),'sunstaff':dict(cap=[(0,1.6),(.3,1.6),(.31,B),(1,B)]),'emberstaff':dict(cap=[(0,1.6),(.4,1.6),(.41,B),(1,B)]),'vinestaff':dict(cap=[(0,1.3),(.33,1.3),(.36,B),(1,B)]),
 'bomb':dict(cap=[(0,B),(1,B)]),'bonebow':dict(cap=[(0,B),(1,B)]),'bow':dict(cap=[(0,B),(1,B)]),'hook':dict(cap=[(0,B),(1,B)]),'rustshield':dict(cap=[(0,1),(1,1)],plate=.05)}
def cut(n):
    a=np.array(Image.open(SRC+n+'.png').convert('RGB')).astype(int); H,W,_=a.shape
    ring=np.r_[a[:12].reshape(-1,3),a[-12:].reshape(-1,3),a[:,:12].reshape(-1,3),a[:,-12:].reshape(-1,3)]; bg=np.median(ring,0); near=(abs(a-bg).max(2)<26)
    l,k=N.label(near); keep=np.zeros((H,W),bool); g=a.mean(2); edge=set(np.unique(np.r_[l[0],l[-1],l[:,0],l[:,-1]]))-{0}
    for j,s in enumerate(N.find_objects(l),1):
        m=l[s]==j
        if j in edge or (m.sum()>150 and g[s][m].std()<3.2 and n in('bow','bonebow','sunstaff','vinestaff','hook')): keep[s]|=m
    m=~keep; m=N.binary_opening(m,iterations=1)|(m&N.binary_dilation(N.binary_opening(m),iterations=3)); l,k=N.label(m); sz=N.sum(m,l,range(1,k+1)); m=np.isin(l,[j+1 for j in range(k) if sz[j]>(400 if n!='hook' else 900)]); return a.astype(np.uint8),m
def special(n,a,m):
    if n=='hook': # the drawing came in two pieces: the shaft goes into the bow of the hook
        l,k=N.label(m); o=sorted(N.find_objects(l),key=lambda s:s[0].start); up,dn=o[0],o[-1]; sh=dn[0].stop-up[0].stop-4; b=np.full_like(a,200); q=np.zeros_like(m); pc=a[dn],m[dn]; y0,y1=dn[0].start-sh,dn[0].stop-sh; b[y0:y1,dn[1]][pc[1]]=pc[0][pc[1]]; q[y0:y1,dn[1]]|=pc[1]; pu=m[up]; b[up][pu]=a[up][pu]; q[up]|=pu; return b,q
    if n=='rustshield': y=np.where(m.any(1))[0]; H=y[-1]-y[0]; r=m.sum(1); m=m.copy(); m[:y[0]+int(.215*H)]=0; m[y[0]+int(.475*H):]=0; return a,m
    return a,m
def make(n):
    r=R[n]; a,m=special(n,*cut('bonebow' if n=='bow' else n))
    if n=='bow': g=a.mean(2,keepdims=True); a=np.clip(g*1.25*np.array([1.05,.68,.40])+8,0,255).astype(np.uint8) # the drawn bow came out wrong: the bone bow in wood
    if r.get('turn'): a,m=a[::-1,::-1],m[::-1,::-1]
    ys,xs=np.where(m); y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1; a,m=a[y0:y1,x0:x1],m[y0:y1,x0:x1]; H,W=m.shape
    i=N.distance_transform_edt(~N.binary_erosion(m,iterations=2),return_indices=True)[1]; col=a[i[0],i[1]] # colours run over the rim
    q=3; P=2*q; m_=np.pad(m,P); d=N.distance_transform_edt(m_); loc=N.maximum_filter(d,size=5); 
    rad=d.copy() # half width of the piece a point belongs to: the ridge's value carried to the rim
    for _ in range(int(min(d.max(),260))): rad=np.where(m_,np.maximum(rad,N.maximum_filter(rad,3)*(d<N.maximum_filter(d,3))),0)
    rad=np.maximum(rad,1); yy=(np.arange(m_.shape[0])-P)/H; w=np.array([d[k].max() for k in range(len(d))]); shaft=np.median(w[int(P+.55*H):int(P+.8*H)]); cap=np.interp(yy,*zip(*r['cap']))[:,None]*shaft
    if 'mid' in r: cx=m_.shape[1]/2; cap=np.where(abs(np.arange(m_.shape[1])-cx)[None]<r['mid']*H,np.maximum(cap,shaft*1.),cap)
    if 'flag' in r: cap=np.where((np.arange(m_.shape[1])[None]>P+shaft*3.4)&(yy[:,None]<.3),shaft*r['flag'],cap)
    if 'plate' in r: cap=np.full(d.shape,r['plate']*H)
    t=np.clip(d/rad,0,1); h=np.minimum(rad*np.sqrt(1-(1-t)**2),cap*np.clip(d/(cap*1.6+1),0,1)**.8 if 'plate' not in r else cap*(1-(1-t)**2)*.8+cap*.2*np.clip(d/4,0,1)); h=N.gaussian_filter(h,1.2)*m_
    sub=slice(q//2,None,q); G=m_[sub,sub]; h=h[sub,sub]; V=[];ix=-np.ones((2,)+G.shape,int)
    cell=G[:-1,:-1]&G[1:,:-1]&G[:-1,1:]&G[1:,1:]; use=np.zeros_like(G); use[:-1,:-1]|=cell; use[1:,:-1]|=cell; use[:-1,1:]|=cell; use[1:,1:]|=cell; inner=N.binary_erosion(use)&(N.minimum_filter(use.astype(int),3)>0)
    for s in(0,1):
        for y,x in np.argwhere(use):
            if s and not inner[y,x]: ix[1,y,x]=ix[0,y,x]; continue
            ix[s,y,x]=len(V); hh=h[y,x] if inner[y,x] else 0; px,py=x*q+q//2-P,y*q+q//2-P; V.append(((px-W/2)/H,(1 if s else -1)*hh/H,1-py/H))
    F=[]
    for y,x in np.argwhere(cell): f=[ix[0,y,x],ix[0,y+1,x],ix[0,y+1,x+1],ix[0,y,x+1]]; F.append(f); b=[ix[1,y,x],ix[1,y,x+1],ix[1,y+1,x+1],ix[1,y+1,x]]; (set(b)!=set(f)) and F.append(b)
    bpy.ops.wm.read_factory_settings(use_empty=True); me=bpy.data.meshes.new(n); me.from_pydata(V,[],F); ob=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active=ob; ob.select_set(True)
    md=ob.modifiers.new('d','DECIMATE'); md.ratio=min(1,1800/(2*len(F))); bpy.ops.object.modifier_apply(modifier='d'); s=512; im=Image.fromarray(col); k=512/max(H,W); tw,th=max(8,round(W*k)),max(8,round(H*k)); im=im.resize((tw,th),Image.LANCZOS); im.save(f'/tmp/wp/{n}_color.png')
    uv=me.uv_layers.new(name='uv')
    for l in me.loops: v=me.vertices[l.vertex_index].co; uv.data[l.index].uv=(min(.999,max(.001,(v.x*H+W/2)/W)),min(.999,max(.001,v.z)))
    for p in me.polygons: p.use_smooth=True
    mat=bpy.data.materials.new(n); mat.use_nodes=True; nt=mat.node_tree; b=nt.nodes['Principled BSDF']; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'/tmp/wp/{n}_color.png'); nt.links.new(t.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.5; me.materials.append(mat); print(n,len(me.polygons),'shaft',round(shaft/H,3),'depth',round(float(h.max()/H),3)); bpy.ops.wm.save_as_mainfile(filepath=f'/tmp/wp/{n}.blend')
if __name__=='__main__':
    for n in sys.argv[1:] or R: make(n)
