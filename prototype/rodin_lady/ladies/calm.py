# the smile of the petal queen goes: the mouth of the low body is laid flat and gets closed lips, and a painted calm mouth goes on it. Eyes, brows, forehead stay.
import numpy as np,cv2,sys
from scipy.interpolate import RBFInterpolator as RB
s='/tmp/petal/w_smile/';o='/tmp/petal/w/';I='petal_queen'
z=dict(np.load(s+'full.npz'));P=z['P'].copy();T=z['T'];UV=z['UV'];N0=z['N'];O=np.array([.015,-.12,.72])
sm=lambda v,a,b:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
u=512+(P[:,0]-O[0])/.3*1024;v=512-(P[:,2]-O[2])/.3*1024;d=-(P[:,1]-O[1])
MX,LT,LM,LB,HW=540,692,727,768,106
def zone(u,v):# 1 inside, 0 outside: mouth and the smile lines beside it
    e=np.sqrt(((u-MX)/265)**2+((v-705)/np.where(v<705,165,125))**2);n=np.exp(-(((u-MX)/80)**2+((v-572)/52)**2)*1.2)
    return (1-sm(e,.72,1.0))*(1-sm(n,.25,.7))
front=(d>-.075)&(v>530)&(v<880)&(abs(u-MX)<330)
W=zone(u,v)*front
e=np.sqrt(((u-MX)/265)**2+((v-705)/np.where(v<705,165,125))**2)
ring=front&(W<.02)&(e<1.3)&(v>560)&((v>700)|(abs(u-MX)>150))
print('verts',(W>0).sum(),'ring',ring.sum())
f=RB(np.c_[u,v][ring]/100,d[ring],kernel='thin_plate_spline',smoothing=.02,neighbors=None)
def lips(u,v):
    x=(u-MX)/HW;a=np.clip(1-x*x,0,1);top=LM-(LM-LT)*a**.6*(1-.12*np.exp(-(x/.12)**2));bot=LM+(LB-LM)*a**.7;ln=LM-2*np.cos(x*np.pi)*a
    up=np.clip((ln-v)/np.maximum(ln-top,3),0,None);dn=np.clip((v-ln)/np.maximum(bot-ln,3),0,None)
    hu=np.where((v<=ln)&(up<1.35),np.sin(np.clip((up+.12)/1.35,0,1)*np.pi)**.8,0);hd=np.where((v>ln)&(dn<1.35),np.sin(np.clip((dn+.12)/1.35,0,1)*np.pi)**.8,0)
    g=np.where(a>0,a**.6,0);return (.0046*hu+.0052*hd-.0022*np.exp(-((v-ln)/5)**2))*g
mound=lambda u,v:-.0095*np.exp(-(((u-MX)/165)**2+((v-690)/80)**2))
k=W>0;t=f(np.c_[u,v][k]/100)+mound(u[k],v[k])+lips(u[k],v[k]);nd=d.copy();nd[k]=d[k]*(1-W[k])+t*W[k];print('moved mm/1000',np.abs(nd-d).max())
P[:,1]=O[1]-nd
def shape(P): # 12-30 09:56 the user: more cheek and cheekbone, a chin a little more pointed
    a=(P[:,0]-O[0])/.3*1024-28;b=512-(P[:,2]-O[2])/.3*1024;dp=-(P[:,1]-O[1]);sd=np.sign(a);A_=abs(a);Q=P.copy();fr=sm(dp,-.085,-.045)
    G=lambda x,y,rx,ry:np.exp(-((A_-x)/rx)**2-((b-y)/ry)**2)
    bone=G(222,556,76,62)*fr;apple=G(168,594,78,66)*fr;low=G(205,665,62,58)*fr;jw=sm(dp,-.115,-.08)*(b<930)*(1-sm(A_,262,300))
    Q[:,1]-=KF*(.0065*bone+.0095*apple+.0030*low);Q[:,0]+=sd*KF*(.0050*bone+.0030*apple)
    t=np.interp(b,[590,650,700,760,830,900],[0,.016,.042,.066,.084,.092])*jw;Q[:,0]-=(P[:,0]-(O[0]+28/1024*.3))*KC*t
    c_=np.exp(-(a/90)**2-((b-868)/52)**2)*jw;Q[:,1]+=KB*c_;Q[:,2]-=.0028*sm(b,790,890)*np.exp(-(a/110)**2)*jw
    n_=np.exp(-(a/62)**2)*np.interp(b,[385,440,500,560,600,625],[0,.6,1,.85,.6,0])*sm(dp,-.02,.004);Q[:,1]+=KN*n_
    return Q
arg=lambda i,d:float(sys.argv[i]) if len(sys.argv)>i else d;KF,KC,KB,KN=arg(2,.34),arg(3,1.),arg(4,.0012),arg(5,.0024);P1=P.copy();P=shape(P);print('shape',np.abs(P-P1).max(0))
def nrm(P):
    # by place, so that seams stay smooth
    q=np.round(z['P']*1e6).astype(np.int64);_,inv=np.unique(q,axis=0,return_inverse=True);inv=inv.ravel();f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]);n=np.zeros((inv.max()+1,3))
    for i in range(3):np.add.at(n,inv[T[:,i]],f)
    n=n[inv];return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
n1=nrm(P);ch=(W>.0)|(np.abs(P-P1).max(1)>5e-5);N=N0.copy();N[ch]=n1[ch];z['P']=P;z['N']=N;np.savez(o+'full.npz',**z)
l=dict(np.load(s+'low.npz'));assert l['P'].shape==P.shape;l['P']=P;l['N']=N;np.savez(o+'low.npz',**l)
# paint
A=np.load(s+'pos.npz');pos,ok=A['pos'],A['ok'];uu=512+(pos[...,0]-O[0])/.3*1024;vv=512-(pos[...,2]-O[2])/.3*1024;dd=-(pos[...,1]-O[1]);uu,vv,dd=[np.where(ok,a,-1e3).astype('f4') for a in(uu,vv,dd)]
K=cv2.imread(sys.argv[1]).astype('f4')/255;C=cv2.imread(s+I+'_color.png').astype('f4')/255;old=cv2.imread(s+'face_f0.png').astype('f4')/255
e=np.sqrt(((uu-MX)/275)**2+((vv-710)/np.where(vv<710,165,140))**2);nose=np.exp(-(((uu-MX)/85)**2+((vv-553)/38)**2)*1.2)
M=(1-sm(e,.74,1.))*(1-sm(nose,.2,.62))*(dd>-.075)*ok
# tone: the picture takes the light of her own skin at the edge
yy,xx=np.mgrid[:1024,:1024].astype('f4');B=np.full((1024,1024,3),0,'f4');w_=np.zeros((1024,1024),'f4');q=ok&(dd>-.075)&(e>.72)&(e<1.12)&(nose<.3)&(vv>540)
ix=(np.clip(vv[q],0,1023).astype(int),np.clip(uu[q],0,1023).astype(int));r=(C[q]+.02)/(K[ix]+.02);good=(K[ix].min(1)>.35)&(C[q].min(1)>.3)&(r.max(1)<1.6)&(r.min(1)>.6);ix=(ix[0][good],ix[1][good]);np.add.at(B,ix,r[good]);np.add.at(w_,ix,1)
g=lambda a:cv2.GaussianBlur(a,(0,0),45);R=g(B)/np.maximum(g(w_),1e-6)[...,None];print('tone',R[720,540],R[640,330],R[640,750]);K2=np.clip(K*R,0,1);cv2.imwrite('/tmp/petal/k2.jpg',K2*255)
F=cv2.remap(K2,uu,vv,cv2.INTER_CUBIC);M=M[...,None].astype('f4');C=C*(1-M)+np.clip(F,0,1)*M
n=cv2.imread(s+I+'_normal.png').astype('f4');n=n*(1-M)+np.array([255,128,128],'f4')*M;orm=cv2.imread(s+I+'_orm.png').astype('f4')
lip=np.exp(-(((uu-MX)/95)**4+((vv-730)/36)**4))[...,None]*M;orm=orm*(1-M)+np.array([0,.56*255,255],'f4')*M;orm[...,1]-=lip[...,0]*.12*255
cov=(~ok);from scipy import ndimage as Nd;_,ni=Nd.distance_transform_edt(cov,return_indices=True)
for nme,a in((I+'_color.png',C*255),(I+'_normal.png',n),(I+'_orm.png',orm)):a=a[ni[0],ni[1]];cv2.imwrite(o+nme,np.clip(a+.5,0,255).astype('u1'))
kk=(abs(u-545)<12)&(v>600)&(v<900)&(nd>-.03);i=np.argsort(v[kk]);print([(int(a),round(b*1e3,1)) for a,b in zip(v[kk][i],nd[kk][i])][::2])
