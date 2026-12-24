"""views -> black 1024 squares, same scale. rig.py outprefix front side back"""
import sys,numpy as np
from PIL import Image
from scipy import ndimage as N
def cut(p):
    a=np.asarray(Image.open(p).convert('RGB')).astype(float); b=np.median(np.r_[a[0],a[-1],a[:,0],a[:,-1]],0)
    d=np.abs(a-b).max(2); bg=d<14; L,n=N.label(bg); edge=np.unique(np.r_[L[0],L[-1],L[:,0],L[:,-1]]); edge=edge[edge>0]
    sz=np.bincount(L.ravel()); hole=[i for i in range(1,n+1) if sz[i]>400]  # gaps between arm and body too
    m=~(np.isin(L,edge)|(np.isin(L,hole)&(d<8)))
    L,n=N.label(m); sz=np.bincount(L.ravel()); sz[0]=0; m=L==sz.argmax() if (sz>400).sum()<2 else np.isin(L,np.where(sz>400)[0])
    m=N.binary_erosion(m,iterations=1); al=N.gaussian_filter(m.astype(float),.7)
    ys,xs=np.where(m); y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1
    return Image.fromarray(np.dstack([a,al*255]).round().astype('uint8')[y0:y1,x0:x1],'RGBA')
def make(out,ps,names=('front','right','back')):
    ims=[cut(p) for p in ps]; T=1024/1.1; s0=[T/i.height for i in ims]; k=min(1,min(T/(i.width*s) for i,s in zip(ims,s0)))
    for i,s,n in zip(ims,s0,names):
        s*=k; j=i.convert('RGBa').resize((round(i.width*s),round(i.height*s)),Image.LANCZOS).convert('RGBA'); c=Image.new('RGBA',(1024,1024),(0,0,0,255)); c.alpha_composite(j,((1024-j.width)//2,(1024-j.height)//2)); c.convert('RGB').save(f'{out}_{n}.png')
if __name__=='__main__': make(sys.argv[1],sys.argv[2:5])
