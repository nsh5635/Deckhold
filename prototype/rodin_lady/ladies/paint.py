import numpy as np,cv2,math
from scipy import ndimage as Nd
import sys;sys.path.insert(0,'/tmp/ladies');from cfg import C as CF;who=sys.argv[-1];cf=CF[who];S=2048;w=f'/tmp/{who}/w/';z=np.load(w+'low.npz');P,T,UV,N=z['P'],z['T'],z['UV'],z['N']
C=cv2.imread(w+'bake_color.png')[:,:,::-1]/255.;R=cv2.imread(w+'bake_rough.png')[...,0]/255.;M=cv2.imread(w+'bake_metal.png')[...,0]/255.
# position, normal of every texel
pos=np.full((S,S,3),np.nan);nor=np.zeros((S,S,3));own=np.zeros((S,S),bool)
for t in range(len(T)):
    q=UV[t]*[S,-S]+[0,S]-.5;lo=np.maximum(np.floor(q.min(0)).astype(int)-1,0);hi=np.minimum(np.ceil(q.max(0)).astype(int)+2,S)
    X,Y=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1]));a,b,c=q;d=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
    if abs(d)<1e-9:continue
    w1=((X-a[0])*(c[1]-a[1])-(Y-a[1])*(c[0]-a[0]))/d;w2=((b[0]-a[0])*(Y-a[1])-(b[1]-a[1])*(X-a[0]))/d;w0=1-w1-w2
    e=-.0 if False else -1.2/max(1e-6,math.sqrt(abs(d)));k=(w0>=e)&(w1>=e)&(w2>=e);ins=(w0>=0)&(w1>=0)&(w2>=0);k&=ins|~own[Y,X]
    y,x=Y[k],X[k];W=np.stack([w0[k],w1[k],w2[k]],1);pos[y,x]=W@P[T[t]];nor[y,x]=W@N[T[t]];own[Y[ins],X[ins]]=True
ok=~np.isnan(pos[...,0]);nor/=np.maximum(np.linalg.norm(nor,axis=2,keepdims=True),1e-9);np.savez_compressed(w+'pos.npz',pos=pos.astype('f4'),nor=nor.astype('f4'),ok=ok);x_,y_,z_=[np.where(ok,pos[...,i],0) for i in range(3)]

sm=lambda v,a,b:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
f=np.array([0,-1.,0]);sx=np.array([1.,0,0]);O=np.array(cf['O']);K=cv2.imread(w+'k.png')[:,:,::-1].astype('f4')/255;old=cv2.imread(w+'face_f0.png')[:,:,::-1].astype('f4')/255
yy,xx=np.mgrid[:1024,:1024].astype('f4');K=np.array(K)
if 'fix' in cf:K=cf['fix'](K,xx,yy,cv2,np)
K=np.clip(K+(K-cv2.GaussianBlur(K,(0,0),1.6))*.3,0,1)
q=np.stack([x_,y_,z_],2)-O;u=512+q@sx/.30*1024;v=512-q[...,2]/.30*1024;dep=q@f
Zb=np.full((512,512),-9.);un=(P-O)@sx;vn=P[:,2]-O[2];dn=(P-O)@f
pu=(512+un/.3*1024)/2;pv=(512-vn/.3*1024)/2
for t in T[(pu[T].max(1)>0)&(pu[T].min(1)<511)&(pv[T].max(1)>0)&(pv[T].min(1)<511)]:
    a,b,c=[np.array([pu[i],pv[i]]) for i in t];lo=np.maximum(np.floor(np.minimum(np.minimum(a,b),c)),0).astype(int);hi=np.minimum(np.ceil(np.maximum(np.maximum(a,b),c))+1,512).astype(int);d=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
    if abs(d)<1e-9 or (hi<=lo).any():continue
    X,Y=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1]));w1=((X-a[0])*(c[1]-a[1])-(Y-a[1])*(c[0]-a[0]))/d;w2=((b[0]-a[0])*(Y-a[1])-(b[1]-a[1])*(X-a[0]))/d;k=(w1>=-.02)&(w2>=-.02)&(w1+w2<=1.02);h=dn[t[0]]*(1-w1-w2)+dn[t[1]]*w1+dn[t[2]]*w2;Zb[Y[k],X[k]]=np.maximum(Zb[Y[k],X[k]],h[k])
inn=ok&(u>4)&(u<1019)&(v>4)&(v<1019);zz=cv2.remap(Zb.astype('f4'),(u/2).astype('f4'),(v/2).astype('f4'),cv2.INTER_NEAREST);vis=inn&(dep>zz-.004)

F=cv2.remap(K,u.astype('f4'),v.astype('f4'),cv2.INTER_CUBIC);cx_,cy_,rx_,ry_=cf['win'];e=((u-cx_)/rx_)**2+((v-cy_)/ry_)**2
A=vis*sm(nor@f,.08,.40)*(1-sm(e,.86,1.1));hair=cf['hair'](F)|cf['hair'](C)&(e>.35);A=np.where(ok&hair,A*cf.get('hairk',.0),A)
A=cv2.GaussianBlur((A*ok).astype('f4'),(0,0),1.3)/np.maximum(cv2.GaussianBlur(ok.astype('f4'),(0,0),1.3),1e-3)*ok
if cf.get('plain'):A=A*0
C0=C.copy();lum0=C.mean(2)
# the rest of her skin gets the tone of the new face
warm=C0[...,0]-C0[...,2];nk=ok&cf['skin'](C0,x_,y_,z_)
tone=np.median(C0[nk],0) if cf.get('plain') else np.median(F[(A>.9)&(abs(u-512)<170)&(v>560)&(v<900)&(F.min(2)>.45)],0);t0=np.median(C0[nk],0);print('tone',tone,'skin',t0,nk.sum())
m=cv2.GaussianBlur(nk.astype('f4'),(0,0),1.6)[...,None]*cf['tint'];l=lum0/np.median(lum0[nk]);C=C*(1-m)+m*np.clip(tone*np.clip(l,.35,1.12)[...,None]**.9,0,1)
if 'more' in cf:C=cf['more'](C,x_,y_,z_,ok,sm,cv2,np)
C=C*(1-A[...,None])+np.clip(F,0,1)*A[...,None]
if 'after' in cf:C=cf['after'](C,u,v,x_,y_,z_,ok,tone,cv2,np)
g=ok&(M>.5);R2=np.clip(R,.40,1);R2=np.where(nk|(A>.3),.56,R2);M2=np.where(nk|(A>.3),0,M*.8)
R2=cv2.GaussianBlur(R2.astype('f4'),(0,0),.8);M2=cv2.GaussianBlur(M2.astype('f4'),(0,0),.8)
nm=cv2.imread(w+'bake_normal.png').astype('f4');e=(A*.85)[...,None].astype('f4');nm=nm*(1-e)+np.array([255,128,128],'f4')*e
_,n_=Nd.distance_transform_edt(~ok,return_indices=True)
for k_ in('C','M2','R2','nm'):globals()[k_]=globals()[k_][n_[0],n_[1]]
to=lambda a:(np.clip(a,0,1)*255+.5).astype('u1');I=cf['id'];cv2.imwrite(w+I+'_color.png',to(C)[:,:,::-1]);cv2.imwrite(w+I+'_orm.png',np.dstack([to(M2),to(R2),np.full((S,S),255,'u1')]));cv2.imwrite(w+I+'_normal.png',nm.astype('u1'))
np.savez(w+'full.npz',P=P,T=T,UV=UV,N=N)
