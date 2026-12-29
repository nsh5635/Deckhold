import numpy as np,cv2,math
from scipy import ndimage as Nd
S=2048;w='/tmp/sm/w/';z=np.load(w+'low.npz');P,T,UV,N=z['P'],z['T'],z['UV'],z['N']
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
L=C.mean(2);sat=C.max(2)-C.min(2);sm=lambda v,a,b:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
# ---- 1 the cape's grey blots become blue
cape=ok&(y_>.0)&(z_<.27);blue=C[...,2]-C[...,0];g=cape*sm(-blue,-.10,-.03);g=np.maximum(g,(ok&(abs(x_)>.43)&(z_<.3))*sm(-blue,-.10,-.03));g=cv2.GaussianBlur(g.astype('f4'),(0,0),1.2)[...,None]
t=np.clip(L,.05,.3)[...,None];C=C*(1-g)+g*(np.array([.045,.16,.40])*(.55+1.5*t))
# ---- 2 even out light that was painted in: by kind, over space
L=C.mean(2);sat=C.max(2)-C.min(2);blue=C[...,2]-C[...,0]
hair=ok&(z_>.28)&(L<.2)&(blue<.12);skin=ok&(C[...,0]-C[...,2]>.10)&(C[...,0]>.3)&(sat/np.maximum(C.max(2),.01)<.62)&(((x_<-.17)&(z_>.2)&(z_<.52)&(y_<-.1))|((x_>.22)&(z_<.1)&(z_>-.2)&(y_<-.1))|((abs(x_)<.17)&(z_>.57)))
white=ok&(L>.22)&(sat<.30)&(M<.4)&(z_<.58)&~skin&(blue<.10)&(y_<.1);rb=(C[...,2]+.01)/(C[...,0]+.01);cap=ok&(((y_>.02)&(z_<.27)&(blue>-.02)&(L<.45))|((z_>=.27)&(z_<.64)&(rb>1.55)&((y_>-.02)|(abs(x_)>.13)))|((blue>.12)&(y_>-.02))|((blue>.17)&(L<.33)&(abs(x_)>.13)&((z_>.1)|(abs(x_)>.3))))&(z_<.66)&~((y_<-.2)&(x_<-.1));hair=hair&~cap
def even(k,goal,gain,power):
    global C
    q=(np.stack([x_,y_,z_],2)[k]/.045).round().astype(int);q-=q.min(0);D=q.max(0)+3;a=np.zeros(D);b=np.zeros(D);i=tuple((q+1).T);np.add.at(a,i,C[k].mean(1));np.add.at(b,i,1)
    f=Nd.gaussian_filter(a,1.3)/np.maximum(Nd.gaussian_filter(b,1.3),1e-6);G=np.clip((goal/np.maximum(f[i],.02))**power,*gain);F=np.ones((S,S));F[k]=G;m=k.astype('f4');F=cv2.GaussianBlur(F*m,(0,0),1.5)/np.maximum(cv2.GaussianBlur(m,(0,0),1.5),1e-3);m=cv2.GaussianBlur(m,(0,0),1.)[...,None];C=np.clip(C*(1+(F[...,None]-1)*m),0,1)
print('white',white.sum(),L[white].mean(),'cape',cap.sum(),L[cap].mean(),'skin',skin.sum(),L[skin].mean())
even(white,.66,(.8,2.2),.8);even(cap,.25,(.8,4.),.8);even(cap,.25,(.85,2.),.6);m=(cv2.GaussianBlur(cap.astype('f4'),(0,0),1.5)*.6)[...,None];l=C.mean(2,keepdims=True);C=C*(1-m)+m*np.clip(l*np.array([.30,.86,1.84])+np.clip(l-.3,0,1)*np.array([.5,.2,-.3]),0,1)
# cream cloth keeps one tint
m=cv2.GaussianBlur(white.astype('f4'),(0,0),1.5)[...,None]*.55;l=C.mean(2,keepdims=True);C=C*(1-m)+m*l*np.array([1.05,1.0,.93])
m=(cv2.GaussianBlur(hair.astype('f4'),(0,0),1.5))[...,None];even(hair,.055,(.35,1.3),.8);l=C.mean(2,keepdims=True);C=C*(1-m)+m*np.clip(l,0,.16)*np.array([.93,.97,1.12])
lum0=C.mean(2);C0=C.copy()
# ---- 3 the face from the new picture, seen from 12 degrees
r=math.radians(12);f=np.array([math.sin(r),-math.cos(r),0]);sx=np.array([math.cos(r),math.sin(r),0]);O=np.array([.01,-.12,.775])
K=cv2.imread(w+'k1.png')[:,:,::-1].astype('f4')/255;old=cv2.imread(w+'face_f12.png')[:,:,::-1].astype('f4')/255
hsv=cv2.cvtColor(K,cv2.COLOR_RGB2HSV);yy,xx=np.mgrid[:1024,:1024]
bl=np.exp(-(((xx-355)/75.)**2+((yy-490)/85.)**2)**1.0)+np.exp(-(((xx-765)/110.)**2+((yy-460)/90.)**2)**1.0);bl=np.clip(bl*1.15,0,1)
base=np.array([.905,.755,.675]);l=K.mean(2,keepdims=True);calm=base*(l/base.mean());K=K*(1-.62*bl[...,None])+calm*.62*bl[...,None]
for a_,b_,c_,d_ in((505,400,70,60),):pass
wm=np.array([1.0,.975,.955]);K=np.clip(K*wm,0,1);K=np.clip(K+ (K-cv2.GaussianBlur(K,(0,0),1.6))*.35,0,1)
q=np.stack([x_,y_,z_],2)-O;u=512+q@sx/.30*1024;v=512-q[...,2]/.30*1024;dep=q@f
Zb=np.full((512,512),-9.);un=(P-O)@sx;vn=P[:,2]-O[2];dn=(P-O)@f
pu=(512+un/.3*1024)/2;pv=(512-vn/.3*1024)/2
for t in T[(pu[T].max(1)>0)&(pu[T].min(1)<511)&(pv[T].max(1)>0)&(pv[T].min(1)<511)]:
    a,b,c=[np.array([pu[i],pv[i]]) for i in t];lo=np.maximum(np.floor(np.minimum(np.minimum(a,b),c)),0).astype(int);hi=np.minimum(np.ceil(np.maximum(np.maximum(a,b),c))+1,512).astype(int);d=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
    if abs(d)<1e-9 or (hi<=lo).any():continue
    X,Y=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1]));w1=((X-a[0])*(c[1]-a[1])-(Y-a[1])*(c[0]-a[0]))/d;w2=((b[0]-a[0])*(Y-a[1])-(b[1]-a[1])*(X-a[0]))/d;k=(w1>=-.02)&(w2>=-.02)&(w1+w2<=1.02);h=dn[t[0]]*(1-w1-w2)+dn[t[1]]*w1+dn[t[2]]*w2;Zb[Y[k],X[k]]=np.maximum(Zb[Y[k],X[k]],h[k])
inn=ok&(u>4)&(u<1019)&(v>4)&(v<1019);zz=cv2.remap(Zb.astype('f4'),(u/2).astype('f4'),(v/2).astype('f4'),cv2.INTER_NEAREST);vis=inn&(dep>zz-.004)
F=cv2.remap(K,u.astype('f4'),v.astype('f4'),cv2.INTER_CUBIC);A=vis*sm(nor@f,.10,.42)*(1-sm(v,840,960))*sm(u,10,60)*(1-sm(u,950,1010))
lum=F.mean(2);dark=C.mean(2)<.17;isb=(F[...,2]-F[...,0]>.1)&(v>860)
capeold=(C[...,2]-C[...,0]>.15)&(v>780);A=A*(1-isb)*(1-capeold)
Dh=sm(-lum,-.40,-.25);hh=(dark&(lum<.35)) # hair on hair: the old picture's strands with a little of the new
A=np.where(dark&(lum>.42),A*.0,A);A=cv2.GaussianBlur((A*ok).astype('f4'),(0,0),1.0)/np.maximum(cv2.GaussianBlur(ok.astype('f4'),(0,0),1.0),1e-3)*ok
C=C*(1-A[...,None])+np.clip(F,0,1)*A[...,None]

hd=np.sqrt(((x_-.0)/.17)**2+((y_+.10)/.17)**2+((z_-.76)/.25)**2)
front=ok&(z_>.56)&(y_<.0)&(abs(x_)<.16)&~hair&~cap
hdark=lum0<.20
col0=C0;warm=col0[...,0]-col0[...,2]
jaw=ok&(z_>.645)&(z_<.80)&(y_<-.065)&(abs(x_)<.1)
low_=(z_>.56)&(z_<=.655)&(warm>.085)&(abs(x_)<.115)&(y_<-.02)&(M<.35)
low_|=ok&(z_>.582)&(z_<=.655)&(abs(x_-.005)<.10)&(y_<-.0)&(M<.35)&((C0[...,2]-C0[...,0])<.05)
sk2=((skin&((warm>.13)|(z_<.885))&((z_<.56)|(z_>.655)|low_))|(front&(z_>.655)&(lum0>.2)&(((z_<.84)&(abs(x_)<.115)&(y_<-.03))|((z_<.885)&(abs(x_)<.14)&(y_<-.035)&(lum0>.27))|(warm>.09)))|jaw|low_)&~((z_<.60)&(M>.25))
# where the picture does not reach: tone taken from the nearest painted skin, eased to one tone
good=ok&(A>.95)&(F.min(2)>.40)&(v<880);Q=np.stack([x_,y_,z_],2);q0=np.array([-.25,-.35,.5]);G=.012;D=(48,40,48);ii=((Q-q0)/G).round().astype(int);inb=((ii>=0)&(ii<D)).all(2)
num=np.zeros(D+(3,));den=np.zeros(D);k=good&inb;t=tuple(ii[k].T);np.add.at(num,t,C[k]);np.add.at(den,t,1)
num=np.stack([Nd.gaussian_filter(num[...,c],2.2) for c in range(3)],3);den=Nd.gaussian_filter(den,2.2);tone=base*wm*.97
fill=(num+tone*.6)/(den[...,None]+.6);T2=np.broadcast_to(tone,C.shape).copy();T2[inb]=fill[tuple(ii[inb].T)]
det=cv2.GaussianBlur(lum0.astype('f4'),(0,0),1.)/np.maximum(cv2.GaussianBlur(lum0.astype('f4'),(0,0),14),.05);det=np.clip(det,.93,1.04)
near=(abs(x_)<.17)&(z_>.57);st=np.where(near,np.where(z_>.655,1.,.85),.7);l0=np.clip(lum0/.62,.6,1.12)
m=(cv2.GaussianBlur(sk2.astype('f4'),(0,0),1.2)/np.maximum(cv2.GaussianBlur(ok.astype('f4'),(0,0),1.2),1e-3)*(1-A)*st)[...,None];mskin=m
C=C*(1-m)+m*np.clip(T2*np.where(near,det,det*.4+l0*.6)[...,None],0,1);skin=sk2
# ---- 4 surfaces
R2=np.clip(R,.42,1);blue=C[...,2]-C[...,0];R2=np.where(cap,np.maximum(R2,.78),R2);R2=np.where(hair,.46,R2);R2=np.where(skin|(A>.3)&~dark,.56,R2);M2=np.where(cap|hair|skin|white|((A>.3)),0,M*.75)
R2=np.where(white,np.maximum(R2,.55),R2);R2=cv2.GaussianBlur(R2.astype('f4'),(0,0),.8);M2=cv2.GaussianBlur(M2.astype('f4'),(0,0),.8)
nm=cv2.imread(w+'bake_normal.png').astype('f4');e=np.maximum(A*(nor@f>0)*~dark,mskin[...,0]*near*(z_>.655)*.8)[...,None].astype('f4');nm=nm*(1-.85*e)+np.array([255,128,128],'f4')*.85*e
_,near_=Nd.distance_transform_edt(~ok,return_indices=True)
for nme in('C','M2','R2','nm'):globals()[nme]=globals()[nme][near_[0],near_[1]]
fd=Nd.distance_transform_edt(~ok);fd[:14]=0;fd[-14:]=0;fd[:,:14]=0;fd[:,-14:]=0;py,px=np.unravel_index(fd.argmax(),fd.shape);print('free',py,px,fd.max());rr=int(min(fd.max()-3,10));b_=np.s_[py-rr:py+rr,px-rr:px+rr];L0w=C.mean(2);hp=ok&(x_>.08)&(x_<.24)&(z_>-.22)&(z_<.12)&(y_<.0)&white;cl=np.median(C[hp],0);print('cloth',cl,hp.sum());C[b_]=(.60,.63,.68);M2[b_]=.6;R2[b_]=.3;nm[b_]=(255,128,128);h_=np.s_[py-rr:py+rr,px+1:px+rr];C[h_]=cl;M2[h_]=0;R2[h_]=.6;fd[max(0,py-34):py+34,max(0,px-34):px+34]=0;fd=np.minimum(fd,Nd.distance_transform_edt(np.pad(np.ones((S,S)),1))[1:-1,1:-1]);qy,qx=np.unravel_index(fd.argmax(),fd.shape);hr=int(min(fd.max()/1.42-1,24));print('patch',qy,qx,hr)
# the cloth under a cut sleeve: the colours round about, run together
yb,zb=(-.30,.10),(-.20,.36);sel=white&(x_>.10)&(x_<.27)&(y_>-.36)&(y_<.16)&(z_>-.26)&(z_<.42)&(L0w>.3);gy,gz=(96,130);nu=np.zeros((gy,gz,3));de=np.zeros((gy,gz));iy=np.clip(((y_[sel]+.36)/.52*(gy-1)).astype(int),0,gy-1);iz=np.clip(((z_[sel]+.26)/.68*(gz-1)).astype(int),0,gz-1);np.add.at(nu,(iy,iz),C[sel]);np.add.at(de,(iy,iz),1);nu/=np.maximum(de,1)[...,None];de=(de>0)*1.
bs=lambda a,q:Nd.gaussian_filter(a,q);col=sum(k_*np.stack([bs(nu[...,c],q) for c in range(3)],2) for q,k_ in((2,1.),(5,.05),(14,.002)));wt=sum(k_*bs(de,q) for q,k_ in((2,1.),(5,.05),(14,.002)));col/=np.maximum(wt,1e-6)[...,None]
for a_ in range(-hr,hr):
    for b_2 in range(-hr,hr):
        yy_=yb[0]+(a_+hr+.5)/(2*hr)*(yb[1]-yb[0]);zz_=zb[1]-(b_2+hr+.5)/(2*hr)*(zb[1]-zb[0]);C[qy+b_2,qx+a_]=col[int((yy_+.36)/.52*(gy-1)),int((zz_+.26)/.68*(gz-1))]
sl=np.s_[qy-hr:qy+hr,qx-hr:qx+hr];M2[sl]=0;R2[sl]=.6;nm[sl]=(255,128,128);np.save(w+'patch.npy',[qx/S,1-qy/S,(hr-1.)/S,*yb,*zb])
np.save(w+'silver.npy',[(px-5)/S,1-(py)/S]);np.save(w+'cloth.npy',[(px+6)/S,1-(py)/S])
to=lambda a:(np.clip(a,0,1)*255+.5).astype('u1');cv2.imwrite(w+'storm_mage_color.png',to(C)[:,:,::-1]);cv2.imwrite(w+'storm_mage_orm.png',np.dstack([to(M2),to(R2),np.full((S,S),255,'u1')]));cv2.imwrite(w+'storm_mage_normal.png',nm.astype('u1'))
