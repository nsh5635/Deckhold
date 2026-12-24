# pictures for the new pieces: loose hair with thin ends, cape, plain leather and legging cloth
import numpy as np, cv2
S=1024; rng=np.random.default_rng(4); H,W=S,S//2; ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); G=lambda i,k,*a,**kw:cv2.GaussianBlur(i,k,*a,**kw)
def norm(a): return (a-a.mean())/a.std()
img=np.zeros((S,S,4),np.float32); hgt=np.zeros((S,S),np.float32); R=np.zeros((S,S),np.float32)
v,u=np.mgrid[0:H,0:W].astype(np.float32); t=v/H; x=u/W
fine=norm(G(rng.normal(0,1,(H,W)).astype(np.float32),(1,0),sigmaX=.7,sigmaY=70)); lock=norm(G(rng.normal(0,1,(H,W)).astype(np.float32),(0,0),sigmaX=7,sigmaY=150)); wob=norm(G(rng.normal(0,1,(H,W)).astype(np.float32),(0,0),sigmaX=30,sigmaY=60))
mx=(u+wob*5*ss(.1,1,t)).astype(np.float32); fine=cv2.remap(fine,mx,v,1,borderMode=2); lock=cv2.remap(lock,mx,v,1,borderMode=2)
tone=np.array([188,186,180.]); l=1+.075*fine+.06*lock; img[:,:W,:3]=tone*l[...,None]*(1-.10*ss(.0,1,t))[...,None]
end=.80+.10*np.interp(x[0],np.linspace(0,1,24),rng.random(24))+.055*norm(G(rng.normal(0,1,(1,W)).astype(np.float32),(0,0),sigmaX=2.2))[0]*.6-.10*np.abs(x[0]*2-1)**3
edge=ss(0,.05,np.minimum(x,1-x)+.012*fine); a=np.clip((end[None]-t)*30+.5+fine*.35,0,1)*edge; img[:,:W,3]=a*255; hgt[:,:W]=fine*.55+lock*1.3; R[:,:W]=.5
h2=int(S*.75); q=(slice(0,h2),slice(W,S)); n1=norm(G(rng.normal(0,1,(h2,W)).astype(np.float32),(0,0),40)); n2=norm(G(rng.normal(0,1,(h2,W)).astype(np.float32),(0,0),1.0)); yy,xx=np.mgrid[0:h2,0:W]; weave=np.sin(xx*1.57)*np.sin(yy*1.57)
hem=np.clip(np.maximum((yy/h2-.972)*60,0),0,1); img[q+(slice(0,3),)]=np.array([112,128,103.])*(1+.055*n1+.03*n2+.03*weave)[...,None]*(1-.25*hem)[...,None]*(1-.10*(yy/h2))[...,None]; img[q+(3,)]=255; hgt[q]=weave*.25+n2*.12; R[q]=.88
def patch(sl,tone,k,r,cells):
    hh=sl[0].stop-sl[0].start; ww=sl[1].stop-sl[1].start; a=norm(G(rng.normal(0,1,(hh,ww)).astype(np.float32),(0,0),cells)); b=norm(G(rng.normal(0,1,(hh,ww)).astype(np.float32),(0,0),1)); img[sl+(slice(0,3),)]=np.array(tone)*(1+k*a+k*.5*b)[...,None]; img[sl+(3,)]=255; hgt[sl]=a*.5+b*.2; R[sl]=r
import json,os; leg=json.load(open('legtone.json')) if os.path.exists('legtone.json') else [50,51,41]
patch((slice(h2,S),slice(W,W+W//2)),(74,92,42),.10,.55,3); patch((slice(h2,S),slice(W+W//2,S)),leg,.03,.88,1.2); q=(slice(h2,S),slice(W+W//2,S)); hgt[q]*=.15
if os.path.exists('rim.npy'):
    r=np.load('rim.npy'); k=(np.arange(W//2)/(W//2)+.76*0-.04)/.92; tone=np.stack([np.interp(k,r[:,0],r[:,i],period=1) for i in (1,2,3)],1); tone=G(np.tile(tone,(1,3)).reshape(-1,3,3).transpose(1,0,2).astype(np.float32),(9,1),2)[0]; a=1-ss(.05,.55,(S-1-np.mgrid[h2:S,0:1][0])/(S*.25))
    img[q+(slice(0,3),)]=img[q+(slice(0,3),)]*(1-a[...,None])+a[...,None]*tone[None]*(img[q+(slice(0,3),)]/np.array(leg))
gy,gx=np.gradient(G(hgt,(0,0),.7)); n=np.stack([-gx*.9,gy*.9,np.ones_like(hgt)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True)
sv=lambda f,i,**k:__import__('PIL.Image',fromlist=['x']).fromarray(np.clip(i,0,255).astype(np.uint8)).save(f,**k)
sv('cloth_color.webp',img,quality=90,alpha_quality=90,exact=True); sv('cloth_normal.webp',(n+1)*127.5,quality=88); sv('cloth_orm.webp',np.stack([np.full((S,S),255.),R*255,np.zeros((S,S))],-1)[::4,::4],quality=90)
