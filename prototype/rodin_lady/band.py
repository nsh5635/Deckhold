import bpy
import numpy as np,math
from mathutils import Vector;from mathutils.bvhtree import BVHTree
w='/tmp/sm/w/';z=np.load(w+'low.npz');P,T,UV,N=z['P'],z['T'],z['UV'],z['N'];s=np.load(w+'silver.npy')
b=BVHTree.FromPolygons(P.tolist(),T.tolist());n=44
c=Vector((.0,-.075,.78));up=Vector((0,.10,1)).normalized();side=Vector((1,0,0));ax=side.cross(up).normalized()   # ax = along her head, front to back
R=[]
for i in range(n+1):
    a=math.radians(-62+124*i/n);d=(up*math.cos(a)+side*math.sin(a)).normalized();r=[]
    for o in(-.006,0,.006):
        h=b.ray_cast(c+d*.6+ax*o,-d);r.append(.6-h[3] if h[0] else np.nan)
    R.append(r)
R=np.array(R);print(np.round(R[::4],3));m=np.nanmax(R,1);k=np.arange(n+1);m=np.interp(k,k[~np.isnan(m)],m[~np.isnan(m)])
pd=np.pad(m,4,'edge');m2=np.array([np.median(pd[i:i+9]) for i in range(n+1)]);pd=np.pad(m2,3,'edge');m2=np.convolve(pd,np.ones(7)/7,'valid')
V=[];nv=len(P)
for i in range(n+1):
    a=math.radians(-62+124*i/n);d=(up*math.cos(a)+side*math.sin(a)).normalized();t=min(1,min(i,n-i)/7+.2);g=.0055*t
    for o,h in((-1,-.006),(-1,.002),(-.45,.0045),(.45,.0045),(1,.002),(1,-.006)):
        p=c+ax*o*g+d*(m2[i]+h);V.append(p)
Tn=[]
for i in range(n):
    for j in range(5):
        a=nv+i*6+j;Tn+=[(a,a+6,a+1),(a+1,a+6,a+7)]
V=np.array(V);P2=np.vstack([P,V]);Tn=np.array(Tn)
# outward
cc=np.array(c);f=np.cross(P2[Tn[:,1]]-P2[Tn[:,0]],P2[Tn[:,2]]-P2[Tn[:,0]]);m_=P2[Tn].mean(1);mid=(cc+np.array(up)*0);o=(f*(m_-mid)).sum(1)
if np.median(o)<0:Tn=Tn[:,::-1]
u=np.tile(s,(len(Tn),3,1));u=u+np.array([[0,0],[.0005,0],[0,.0005]])
nn=np.zeros_like(P2);T2=np.vstack([T,Tn]);f=np.cross(P2[T2[:,1]]-P2[T2[:,0]],P2[T2[:,2]]-P2[T2[:,0]]);[np.add.at(nn,T2[:,i],f) for i in range(3)];nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-12)
np.savez(w+'full.npz',P=P2,T=T2,UV=np.concatenate([UV,u]),N=nn,band=np.arange(nv,len(P2)))
