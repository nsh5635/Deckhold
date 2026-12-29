import numpy as np,cv2
w='/tmp/sm/w/';z=np.load(w+'full.npz');P,T,UV,N,B=z['P'],z['T'],z['UV'],z['N'],z['band']
C=cv2.imread(w+'storm_mage_color.png')[:,:,::-1]/255.;S=2048
fc=UV.reshape(-1,3,2).mean(1)[:,None]*.35+UV.reshape(-1,3,2)*.65 # a little inside each triangle
px=np.clip((fc*[S,-S]+[0,S]).astype(int),0,S-1);col=C[px[...,1],px[...,0]]
vc=np.zeros((len(P),3));n=np.zeros(len(P));np.add.at(vc,T.ravel(),col.reshape(-1,3));np.add.at(n,T.ravel(),1);vc/=np.maximum(n,1)[:,None]
x,y,zz=P.T;L=vc.mean(1);bl=vc[:,2]-vc[:,0];rat=(vc[:,2]+.01)/(vc[:,0]+.01)
a=np.array([-.255,-.31,.82]);b=np.array([-.195,-.28,-.92])
a=np.array([-.2525,-.296,.42]);b=np.array([-.190,-.2775,-.92]) # measured on the fine model
def off(p):
    t=(p-a)@(b-a)/((b-a)@(b-a));return np.linalg.norm(p-(a+t[:,None]*(b-a)),axis=1)
d_=off(P);dl=(P[:,2]<.36)&((d_<.021)|((P[:,2]<-.8)&(d_<.05)&(L<.42)&(abs(bl)<.12)));fa=dl[T].any(1);print('old shaft faces',fa.sum());sil=np.load(w+'silver.npy')
V=[];F=[];nn=14;ring=[(.44,.0135),(.36,.0135),(.0,.0135),(-.4,.0135),(-.8,.0135),(-.815,.021),(-.84,.021),(-.855,.014),(-.90,.018),(-.945,.004)]
for zz,r in ring:
    c=a+(b-a)*(a[2]-zz)/(a[2]-b[2])
    for i in range(nn):q=2*np.pi*i/nn;V.append(c+[r*np.cos(q),r*np.sin(q),0])
for i in range(len(ring)-1):
    for j in range(nn):p,q=len(P)+i*nn+j,len(P)+i*nn+(j+1)%nn;F+=[(p,p+nn,q),(q,p+nn,q+nn)]
near_shaft=len(P);T=np.vstack([T[~fa],F]);UV=np.concatenate([UV.reshape(-1,3,2)[~fa],np.tile(sil,(len(F),3,1))+np.array([[0,0],[4e-4,0],[0,4e-4]])]);nP=len(P);P=np.vstack([P,V]);C_=C[int((1-sil[1])*S),int(sil[0]*S)];vc=np.vstack([vc,np.tile(C_,(len(V),1))]);x,y,zz=P.T;L=vc.mean(1);bl=vc[:,2]-vc[:,0];rat=(vc[:,2]+.01)/(vc[:,0]+.01)
a=np.array([-.255,-.31,.82]);b=np.array([-.195,-.28,-.92]);t=np.clip((P-a)@(b-a)/((b-a)@(b-a)),-.2,1.05);d=np.linalg.norm(P-(a+t[:,None]*(b-a)),axis=1)
k=np.full(len(P),0) # 0 body/dress
cape=((rat>1.7)&(y>-.02)&(zz<.6))|((rat>1.7)&(abs(x)>.13)&(zz>.02)&(zz<.6))|((rat>1.7)&(abs(x-.02)>.24)&(zz<.05));k[cape]=1
hair=(zz>.2)&(L<.17)&(rat<1.6)&((y>.0)|(zz>.6)|(abs(x)>.15));k[hair]=2
skin=(vc[:,0]-vc[:,2]>.12)&(L>.25)
face=(zz>.56)&(abs(x)<.16)&(y<.02)&~hair&~cape;k[face]=3
aR=(x<-.118)&(y<.05)&(zz>-.06)&(zz<.5)&~cape;aL=(x>.185)&(y<.08)&(zz>-.14)&(zz<.5)&~cape;k[aR]=4;k[aL]=5
hR=(np.linalg.norm(P-[-.26,-.31,.43],axis=1)<.1)&skin;k[hR]=6;hL=skin&(x>.22)&(zz<.12)&(zz>-.16);k[hL]=7
st=(d<np.where(zz>.6,.13,.05))&~hR&(y<-.17)&(zz>.38);k[st]=8;k[nP:]=8
k[B]=9
if __name__=='__main__':
    for c in range(10):
        q=P[k==c];print(c,len(q),q.min(0).round(2),q.max(0).round(2)) if len(q) else 0
    pal=np.array([[.9,.9,.85],[.1,.2,.9],[.1,.1,.1],[1,.7,.6],[.2,.8,.2],[.9,.8,.1],[1,.2,.2],[1,.3,.9],[0,.9,.9],[.5,0,.5]])
    def view(ang,W=460,H=720,s=350):
        r=np.radians(ang);R=np.array([[np.cos(r),np.sin(r),0],[0,0,1],[np.sin(r),-np.cos(r),0]]);q=P@R.T;im=np.ones((H,W,3))*.7;tri=q[T];o=np.argsort(tri[:,:,2].mean(1));nn=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-12
        for i in o:
            if nn[i,2]<0:continue
            c=pal[np.bincount(k[T[i]]).argmax()]*(.45+.55*nn[i,2]);cv2.fillConvexPoly(im,np.stack([tri[i,:,0]*s+W/2,H/2-tri[i,:,1]*s],1).round().astype(np.int32),c[::-1].tolist())
        return im
    cv2.imwrite('v.jpg',np.hstack([view(a) for a in(0,-60,60,90,180)])*255)
