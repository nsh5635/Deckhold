# head of the queen before shape() -> head.json, color.webp, normal.webp, orm.webp for the page
import numpy as np,json,base64,cv2
b='/tmp/petal/w_calm1/';o='/tmp/face/';z=np.load(b+'full.npz');P,T,UV,N=z['P'],z['T'],z['UV'],z['N'];x,y,zz=P.T
k=(zz>.40)&(abs(x-.015)<.30)&~((x<-.17)&(y<-.06)&(zz<.66));t=k[T].all(1);T=T[t];UV=UV[t]
key=np.c_[T.ravel(),np.round(UV.reshape(-1,2)*65535).astype(int)];u,inv=np.unique(key,axis=0,return_inverse=True);inv=inv.ravel()
vid=u[:,0];pl=np.unique(np.round(P[vid]*1e6).astype(int),axis=0,return_inverse=True)[1].ravel()
e=lambda a,t:base64.b64encode(np.ascontiguousarray(a).astype(t).tobytes()).decode()
json.dump(dict(p=e(P[vid],'<f4'),n=e(N[vid],'<f4'),uv=e(u[:,1:]/65535,'<f4'),i=e(inv,'<u2' if len(u)<65536 else '<u4'),w=e(pl,'<u2')),open(o+'head.json','w'));print(len(u),len(T),pl.max())
for a,s,q in(('color',2048,90),('normal',2048,88),('orm',1024,85)):
    im=cv2.imread(b+f'petal_queen_{a}.png');im=cv2.resize(im,(s,s),interpolation=cv2.INTER_AREA);cv2.imwrite(o+a+'.webp',im,[cv2.IMWRITE_WEBP_QUALITY,q])
