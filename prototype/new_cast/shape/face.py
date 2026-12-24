"""python3 face.py name... : lays the drawn face over the blurred one of the light model (its colour picture only). Keeps <name>_color0.png."""
from scipy import ndimage as N
import bpy,sys,os,shutil,numpy as np,cv2
D='/mnt/project-files/새캐릭터/작업/검은바탕/'; HH={'shaman':.36,'pikeman':.40}
P=dict(healer=.40,wall_archer=.40,elf_blade=.41,druid=.385,scout=.40,hook=.40,swordsman=.40,rider=.40,shaman=.31,pikeman=.40,zombie=.41,bomber=.36,goblin_knifer=.36,goblin_warrior=.36) # height of the middle of the face
KEEP=False; HEAD=dict(druid=.075,hook=.06,swordsman=.056); R.update(druid=.044,hook=.045,swordsman=.047) if 0 else None; NOBACK=('rider',); R=dict(druid=.043,hook=.044,swordsman=.046,shaman=.05,bomber=.075,goblin_knifer=.075,goblin_warrior=.075)
def go(n,side=None):
    bpy.ops.wm.open_mainfile(filepath=f'/tmp/low/{n}_low.blend'); me=[o for o in bpy.data.objects if o.type=='MESH'][0]; me.data.transform(me.matrix_world); d=me.data; d.calc_loop_triangles()
    co=np.array([v.co for v in d.vertices]); T=np.array([t.vertices for t in d.loop_triangles]); L=np.array([t.loops for t in d.loop_triangles]); uv=np.array([u.uv for u in d.uv_layers.active.data]); f=f'/tmp/low/{n}_color'
    if side=='back': co=co*(-1,-1,1)
    if side=='back' and n in NOBACK: return
    if side=='right': co=np.stack([-co[:,1],co[:,0],co[:,2]],1)
    if side=='left': co=np.stack([-co[:,1],-co[:,0],co[:,2]],1); T=T[:,::-1]; L=L[:,::-1]
    if not os.path.exists(f+'0.png'): shutil.copy(f+'.png',f+'0.png')
    C=cv2.imread(f+('0.png' if side in('front','right') and not KEEP or side is None else '.png')).astype(np.float32); S=C.shape[0]
    # what the model shows from the front: colour, position, depth
    W,K,cz=(.26,1040,P[n]) if side is None else (1.04,2080,0.); X=lambda p:np.stack([(p[...,0]/W+.5)*K,(.5-(p[...,2]-cz)/W)*K],-1); face=X(co[T]); vis=(face.max(1)>0).all(1)&(face.min(1)<K).all(1); Z=np.full((K,K),9.,np.float32); I=np.zeros((K,K,3),np.float32); no=np.cross(co[T][:,1]-co[T][:,0],co[T][:,2]-co[T][:,0]); no/=np.linalg.norm(no,axis=1,keepdims=True)+1e-12
    vn=np.zeros_like(co); [np.add.at(vn,T[:,j],no) for j in range(3)]; vn/=np.linalg.norm(vn,axis=1,keepdims=True)+1e-9
    def tri(q,w,h):
        a=np.floor(q.min(0)).astype(int); b=np.ceil(q.max(0)).astype(int)+1; a=np.maximum(a,0); b=np.minimum(b,(w,h))
        if (b<=a).any(): return None
        gx,gy=np.meshgrid(np.arange(a[0],b[0])+.5,np.arange(a[1],b[1])+.5); (x0,y0),(x1,y1),(x2,y2)=q; de=(y1-y2)*(x0-x2)+(x2-x1)*(y0-y2)
        if abs(de)<1e-9: return None
        u=((y1-y2)*(gx-x2)+(x2-x1)*(gy-y2))/de; v=((y2-y0)*(gx-x2)+(x0-x2)*(gy-y2))/de; return gx.astype(int),gy.astype(int),np.stack([u,v,1-u-v],-1)
    for i in np.where(vis&(no[:,1]<0))[0]:
        r=tri(face[i],K,K)
        if r is None: continue
        x,y,b=r; ok=(b>-.001).all(-1); x,y,b=x[ok],y[ok],b[ok]; z=b@co[T[i],1]; ok=z<Z[y,x]; x,y,b,z=x[ok],y[ok],b[ok],z[ok]; Z[y,x]=z; t=b@uv[L[i]]; I[y,x]=C[np.clip(((1-t[:,1])*S).astype(int),0,S-1),np.clip((t[:,0]*S).astype(int),0,S-1)]
    dr=cv2.imread(D+n+{'back':'_back.png','right':'_right.png','left':'_right.png'}.get(side,'_front.png')).astype(np.float32); m=dr.max(2)>14; ys,xs=np.where(m); s=(co[:,2].max()-co[:,2].min())/(ys.max()-ys.min()); mx=(xs.min()+xs.max())/2; cxm=(co[:,0].min()+co[:,0].max())/2 # first guess: the same outline
    A=np.array([[W/K/s,0,mx+(-W/2-cxm)/s],[0,W/K/s,ys.min()+(co[:,2].max()-(cz+W/2))/s]],np.float32); G=lambda a:cv2.GaussianBlur(cv2.cvtColor(np.clip(a,0,255).astype(np.uint8),cv2.COLOR_BGR2GRAY),(0,0),1).astype(np.float32); r=R.get(n,.052); msk=np.zeros((K,K),np.uint8); cv2.ellipse(msk,(K//2,K//2),(int(r*1.7/W*K),int(r*1.9/W*K)),0,0,360,255,-1)
    big=cv2.resize(dr,None,fx=4 if side is None else 2,fy=4 if side is None else 2,interpolation=cv2.INTER_CUBIC); A4=A*(4 if side is None else 2); I8=I.copy(); q=.5; sc=np.diag([1/q,1/q,1]).astype(np.float32); M=(np.vstack([A4,[0,0,1]])@sc)[:2].astype(np.float32); a0=G(cv2.resize(I8,None,fx=q,fy=q,interpolation=cv2.INTER_AREA)); m0=cv2.resize(msk,None,fx=q,fy=q); cc=0
    M=(np.vstack([M,[0,0,1]])@np.linalg.inv(sc))[:2]; w=cv2.warpAffine(big,M,(K,K),flags=cv2.INTER_AREA|cv2.WARP_INVERSE_MAP); move=(M-A4)
    el=np.hypot((np.arange(K)[None]-K/2)/(r/W*K),(np.arange(K)[:,None]-K/2)/(r*1.32/W*K)); al=np.clip((1.12-el)/.22,0,1); ok=(w.max(2)>20).astype(np.float32); ok=cv2.erode(ok,np.ones((9,9))); al=cv2.GaussianBlur((al*ok*(Z<8)).astype(np.float32),(0,0),5)
    hole=(I.max(2)<4)&(Z<8)&(w.max(2)>20); hole=cv2.dilate(hole.astype(np.uint8),np.ones((9,9)))*(w.max(2)>20)
    if side:
        e=lambda m,k:cv2.erode(m.astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(k,k))); al=np.minimum(e(w.max(2)>20,17),e(Z<8,13)).astype(np.float32); sm=lambda a:cv2.GaussianBlur(a,(0,0),9); ms=sm((al>0).astype(np.float32))[...,None]+1e-3; df=np.abs(sm(I*(al>0)[...,None])/ms-sm(w*(al>0)[...,None])/ms); lum=np.abs((sm(I*(al>0)[...,None])/ms).mean(2)-(sm(w*(al>0)[...,None])/ms).mean(2)); hue=df.max(2)-lum; al=al*np.clip(1.9-(lum*.6+hue*1.4)/(30 if side!='front' else 45),0,1); al=cv2.GaussianBlur(al.astype(np.float32),(0,0),4)*.92; al=np.maximum(al,cv2.GaussianBlur(hole.astype(np.float32),(0,0),1.5))
        if side=='front' and n in HEAD: e2=np.hypot((np.arange(K)[None]-K/2)/(HEAD[n]/W*K),(np.arange(K)[:,None]-(.5-P[n]/W)*K)/(HEAD[n]*1.45/W*K)); al=al*np.clip((e2-1)/.15,0,1).astype(np.float32)
    # keep the model's own light level: tone of the drawing over the same area
    k=al>.6; g=np.clip((I[k].mean(0)+12)/(w[k].mean(0)+12),.85,1.25); g=1+(g-1)*.35; w*=g
    hit=0
    for i in np.where(vis&(no[:,1]<-.12))[0]:
        t=uv[L[i]]*S; t[:,1]=S-t[:,1]; c0=t.mean(0); t2=c0+(t-c0)*(1+2.5/(np.linalg.norm(t-c0,axis=1).mean()+1)); r_=tri(t2,S,S)
        if r_ is None: continue
        x,y,_=r_; q3=np.c_[t,np.ones(3)]; 
        if abs(np.linalg.det(q3))<1e-6: continue
        b=np.stack([x+.5,y+.5,np.ones_like(x)],-1)@np.linalg.inv(q3); in_=(((np.stack([x+.5,y+.5,np.ones_like(x)],-1)@np.linalg.inv(np.c_[t2,np.ones(3)])))>-.001).all(-1); x,y,b=x[in_],y[in_],b[in_]
        if not len(x): continue
        p=b@co[T[i]]; nn=b@vn[T[i]]; fr=np.clip((-nn[:,1]/(np.linalg.norm(nn,axis=1)+1e-9)-.2)/.3,0,1); q2=X(p); xi=np.clip(q2[:,0].astype(int),0,K-1); yi=np.clip(q2[:,1].astype(int),0,K-1); see=(p[:,1]<Z[yi,xi]+.006); a=(al[yi,xi]*fr*see)[:,None]; mp=q2.astype(np.float32)[None]; v=cv2.remap(w,mp,None,cv2.INTER_LINEAR)[0]; C[y,x]=C[y,x]*(1-a)+v*a; hit+=(a>.5).sum()
    if side in('back','left') or side is None: # what the bake left empty takes the colour beside it
        bl=cv2.morphologyEx((C.max(2)<4).astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3))); bl=cv2.dilate(bl,np.ones((5,5)))>0; i=N.distance_transform_edt(bl,return_indices=True)[1]; C=C[i[0],i[1]]
    if n=='hook' and side!='front': # a bald spot on the crown
        for i in np.where(co[T][:,:,2].min(1)>.425)[0]:
            t=uv[L[i]]*S; t[:,1]=S-t[:,1]; r_=tri(t+(t-t.mean(0))*.15,S,S)
            if r_ is None: continue
            x,y,b=r_; q_=(b>-.05).all(-1); x,y,b=x[q_],y[q_],b[q_]; zz=b@co[T[i],2]; c=C[y,x]; sk=(c[:,2]>c[:,0]+22)&((zz>.445)|(co[T[i],1].mean()>-.02)); c[sk]=np.array([38,36,36])*(.75+.5*c[sk].mean(1,keepdims=True)/150); C[y,x]=c
    cv2.imwrite(f+'.png',np.clip(C,0,255).astype(np.uint8)); cv2.imwrite(f'/tmp/px/{n}_{side or "fa"}.jpg',np.hstack([I,w,I*(1-al[...,None])+w*al[...,None]])[::2,::2]); print(n,side,'texels',int(hit),flush=True)

if sys.argv[1]=='all':
    for n in sys.argv[2:]:
        go(n,'right' if n=='deer' else 'front'); go(n,'left' if n=='deer' else 'back')
        if n in P: shutil.copy(f'/tmp/low/{n}_color0.png',f'/tmp/low/{n}_keep.png'); shutil.copy(f'/tmp/low/{n}_color.png',f'/tmp/low/{n}_color0.png'); go(n); shutil.move(f'/tmp/low/{n}_keep.png',f'/tmp/low/{n}_color0.png')
else:
    for n in sys.argv[1:]: go(n)
