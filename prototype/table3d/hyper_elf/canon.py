# turn the trunk square to the front while the face, which already looks ahead, stays; then print cuts to measure from
import numpy as np, cv2
D='/tmp/work/elf/'; M=np.load(D+'mesh.npz'); v0,f,uv=M['v'].astype(float),M['f'],M['uv']; fc=np.load(D+'fclass.npy')
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((np.asarray(x,float)-a)/(b-a),0,1))
PHI=np.radians(25); C0=np.array([-.02,.03])
def canon(v,a=None):
    a=PHI*(1-ss(.60,.72,v[:,2])) if a is None else np.full(len(v),a); d=v[:,:2]-C0; c,s=np.cos(a),np.sin(a)
    return np.stack([C0[0]+d[:,0]*c-d[:,1]*s,C0[1]+d[:,0]*s+d[:,1]*c,v[:,2]],1)
v=canon(v0)
if __name__=='__main__':
    np.save('canon.npy',v)
    col=[(60,170,60),(60,60,60),(0,200,230),(20,60,140),(170,170,170),(150,170,240),(170,200,120),(0,120,200)]; out=[]
    for z in [.72,.66,.62,.58,.54,.5,.46,.4,.3,.2,.12,.06,.02,-.02,-.06]:
        im=np.full((400,400,3),255,np.uint8); px=lambda w:(int((w[0]+.3)*666),int((w[1]+.3)*666))
        for k in range(-3,4):
            cv2.line(im,px((k/10,-1)),px((k/10,1)),(225,225,225) if k else (200,200,255),1); cv2.line(im,px((-1,k/10)),px((1,k/10)),(225,225,225) if k else (200,200,255),1)
        T=v[f]; s=T[...,2]-z
        for i in np.flatnonzero((s.min(1)<0)&(s.max(1)>=0)):
            p=[T[i,a]+(T[i,b]-T[i,a])*(s[i,a]/(s[i,a]-s[i,b])) for a,b in((0,1),(1,2),(2,0)) if (s[i,a]<0)!=(s[i,b]<0)]
            cv2.line(im,px(p[0]),px(p[1]),col[fc[i]],2,cv2.LINE_AA)
        cv2.putText(im,f'{z}',(5,20),0,.6,(0,0,0),1); out.append(im)
    cv2.imwrite('z.jpg',np.vstack([np.hstack(out[i:i+5]) for i in range(0,15,5)]))
