import sys,re
who=sys.argv[-1];s=open('/tmp/ladies/rig.py').read();i=s.index('bm.to_mesh(me);bm.free()')
s=s[:i]+"\nF_=np.array([[v.index for v in f.verts] for f in bm.faces]);X_=np.array([v.co[:] for v in bm.verts]);np.savez(f'/tmp/{who}/w/k.npz',X=X_,F=F_,K=K,dL=dL,dR=dR,dB=dB)\n"
exec(compile(s,'rig','exec'))
import cv2
K_=K[:len(X_)];pal=np.array([[.9,.9,.85],[.1,.2,.9],[.3,.2,.1],[1,.7,.6],[.2,.8,.2],[.9,.8,.1],[1,.2,.2],[1,.3,.9],[0,.9,.9]])
def view(a,side,W=560,H=800,s=900):
    a=np.radians(a);R=np.array([[np.cos(a),np.sin(a),0],[0,0,1],[np.sin(a),-np.cos(a),0]]);c=np.array([X0+side*.27,-.05,.15]);q=(X_-c)@R.T;im=np.ones((H,W,3))*.7;t=q[F_];o=np.argsort(t[:,:,2].mean(1));nn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-12
    for i in o:
        if nn[i,2]>0:cv2.fillConvexPoly(im,np.stack([t[i,:,0]*s+W/2,H/2-t[i,:,1]*s],1).round().astype(np.int32),(pal[np.bincount(K_[F_[i]]).argmax()]*(.45+.55*nn[i,2]))[::-1].tolist())
    return im
cv2.imwrite(f'/tmp/{who}/vk.jpg',np.vstack([np.hstack([view(a,sd) for a in A]) for sd,A in((1,(20,80,160)),(-1,(-20,-80,-160)))])*255)
