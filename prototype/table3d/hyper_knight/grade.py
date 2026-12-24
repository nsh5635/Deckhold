import os, cv2, numpy as np; os.chdir(os.environ['KNIGHT_DIR'])
S=2048; r=lambda f,s=S:cv2.resize(cv2.imread(f)[:,:,:3],(s,s))
bgr=r('texture_diffuse.png'); mr=r('texture_metallic-texture_roughness.png'); ao=r('AO.png')[:,:,0].astype(np.float32)/255; cav=r('CAV.png')[:,:,0].astype(np.float32)/255
pos=np.load('pos.npy')
def noise(freq,seed,oct=3): # value noise on the body surface, so texture seams do not show
  g=np.random.default_rng(seed).random((32,32,32)).astype(np.float32); out=0; amp=1; tot=0
  for o in range(oct):
    p=pos*freq*2**o+50; i=np.floor(p).astype(int); f=(p-i).astype(np.float32); f=f*f*(3-2*f); v=0
    for dx in(0,1):
      for dy in(0,1):
        for dz in(0,1): v=v+g[(i[...,0]+dx)%32,(i[...,1]+dy)%32,(i[...,2]+dz)%32]*(f[...,0] if dx else 1-f[...,0])*(f[...,1] if dy else 1-f[...,1])*(f[...,2] if dz else 1-f[...,2])
    out=out+amp*v; tot+=amp; amp*=.55
  return cv2.resize(np.clip((out/tot-.5)*2.2+.5,0,1),(S,S))
hsv=cv2.cvtColor(bgr,cv2.COLOR_BGR2HSV); H,Sa,V=[hsv[:,:,i].astype(np.float32) for i in range(3)]
soft=lambda x,a,b:np.clip((x-a)/(b-a),0,1)
metal=soft(mr[:,:,0].astype(np.float32),70,150); rough=mr[:,:,1].astype(np.float32)/255
teal=soft(H,68,80)*soft(-H,-108,-98)*soft(Sa,70,130); cream=soft(V,165,200)*soft(-Sa,-75,-50)*(1-metal)*(1-teal)
brown=(1-metal)*(1-teal)*(1-cream)*soft(Sa,70,110)*soft(-H,-25,-18); gold=metal*soft(Sa,50,90)*soft(-H,-38,-30); steel=metal*(1-gold)
lin=(bgr.astype(np.float32)/255)**2.2
big=noise(4,1); mid=noise(18,2); fine=noise(70,3,2); height=cv2.resize(pos[...,2],(S,S)); mud=soft(-height,.25,.95)*(.35+.65*mid)
def mix(a,col,w): return a*(1-w[...,None])+np.array(col[::-1],np.float32)*w[...,None]
c=lin.copy()
c=c*(1-teal[...,None])+c*np.array([.80,.72,.55],np.float32)*teal[...,None]            # deeper teal, as in the drawing
c=c*(1-cream[...,None])+c*np.array([.66,.80,.86],np.float32)*cream[...,None]          # raw linen, not white plastic
c=c*(1-steel[...,None])+c*np.array([.93,.96,1.],np.float32)*(1.15+.55*mid[...,None])*steel[...,None]
c=c*(1-gold[...,None])+c*np.array([.50,.86,1.12],np.float32)*gold[...,None]
c=c*(1-.28*brown[...,None])
cloth=np.clip(teal+cream,0,1); c*=(1-cloth*(.20*(1-big)+.14*(1-fine)))[...,None]
c=mix(c,(.16,.12,.075),cloth*mud*.42); c=mix(c,(.10,.075,.05),steel*np.clip(mid*1.5-.95,0,1)*.7)
dirt=np.clip(1-cav,0,1)**.8; c*=(1-.58*dirt)[...,None]; c*=(.55+.45*ao)[...,None]
out=np.clip(c,0,1)**(1/2.2)*255
R=np.where(metal>.5,np.clip(rough*.62+.10*(mid-.5)*2+.05*(fine-.5)+.30*dirt,.2,.8),np.clip(rough*.95+.1,0,1)); R=cv2.GaussianBlur(R.astype(np.float32),(3,3),0)
M=np.clip(steel*1.0+gold*1.0,0,1); M=np.maximum(M*(1-.5*dirt),0)
n=cv2.imread('NORMAL.png')[:,:,:3]
w=lambda f,i,q:cv2.imwrite(f,np.clip(i,0,255).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,q])
w('hyper_color.webp',out,88); w('hyper_raw.webp',bgr,88); w('hyper_normal.webp',n,90)
w('hyper_orm.webp',cv2.merge([M*255,R*255,ao*255]).astype(np.float32),85)
w('hyper_rawmr.webp',cv2.merge([mr[:,:,0],mr[:,:,1],np.full((S,S),255,np.uint8)]),85)
cv2.imwrite('g.jpg',cv2.resize(out.astype(np.uint8),(1000,1000)))
