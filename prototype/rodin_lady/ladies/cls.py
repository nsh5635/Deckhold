import numpy as np,cv2,sys
sys.path.insert(0,'/tmp/ladies')
from cfg import C as CF
who=sys.argv[-1];cf=CF[who];w=f'/tmp/{who}/w/';z_=np.load(w+'full.npz');P,T,UV,N=z_['P'],z_['T'],z_['UV'],z_['N'];S=2048;I=cf['id']
C=cv2.imread(w+I+'_color.png')[:,:,::-1]/255.
fc=UV.mean(1)[:,None]*.35+UV*.65;px=np.clip((fc*[S,-S]+[0,S]).astype(int),0,S-1);col=C[px[...,1],px[...,0]]
vc=np.zeros((len(P),3));n=np.zeros(len(P));np.add.at(vc,T.ravel(),col.reshape(-1,3));np.add.at(n,T.ravel(),1);vc/=np.maximum(n,1)[:,None]
x,y,z=P.T;r,g,b=vc.T;L=vc.mean(1);k=np.zeros(len(P),int)
E_=np.unique(np.sort(np.r_[T[:,:2],T[:,1:],T[:,[0,2]]],1),axis=0)
def smooth(m,n=3):
    m=m.astype(float);d=np.bincount(E_.ravel(),minlength=len(P))+1
    for _ in range(n):m=(m+np.bincount(E_[:,0],m[E_[:,1]],len(P))+np.bincount(E_[:,1],m[E_[:,0]],len(P)))/d
    return m>.5
hair,skin,held=cf['kinds'](x,y,z,r,g,b,L);hair=smooth(hair);skin=smooth(skin,1)
zc=cf['chin'];k[hair]=2;k[(z>zc)&(abs(x-cf['O'][0])<.2)&(y<cf.get('facey',.05))&~hair]=3
hR,hL=[np.array(q) for q in cf['hands']];mR=skin&(np.linalg.norm(P-hR,axis=1)<cf['hr']);mL=skin&(np.linalg.norm(P-hL,axis=1)<cf['hr']);k[mR]=6;k[mL]=7
k[smooth(held,2)&~mR]=8
if __name__=='__main__':
    for c in range(9):
        q=P[k==c];print(c,len(q),q.min(0).round(2),q.max(0).round(2),q.mean(0).round(3)) if len(q) else 0
    pal=np.array([[.9,.9,.85],[.1,.2,.9],[.3,.2,.1],[1,.7,.6],[.2,.8,.2],[.9,.8,.1],[1,.2,.2],[1,.3,.9],[0,.9,.9]])
    def view(a,W=460,H=720,s=350):
        a=np.radians(a);R=np.array([[np.cos(a),np.sin(a),0],[0,0,1],[np.sin(a),-np.cos(a),0]]);q=P@R.T;im=np.ones((H,W,3))*.7;t=q[T];o=np.argsort(t[:,:,2].mean(1));nn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-12
        for i in o:
            if nn[i,2]>0:cv2.fillConvexPoly(im,np.stack([t[i,:,0]*s+W/2,H/2-t[i,:,1]*s],1).round().astype(np.int32),(pal[np.bincount(k[T[i]]).argmax()]*(.45+.55*nn[i,2]))[::-1].tolist())
        return im
    cv2.imwrite(f'/tmp/{who}/v.jpg',np.hstack([view(a) for a in(0,-70,70,180)])*255)
