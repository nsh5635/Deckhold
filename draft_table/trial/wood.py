import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d, zoom
from PIL import Image
N=2048; r=np.random.default_rng(7)
def noise(sx,sy,seed):
    a=np.random.default_rng(seed).standard_normal((N,N)); a=gaussian_filter(a,(sy,sx),mode='wrap'); return a/a.std()
yy,xx=np.mgrid[0:N,0:N].astype(float)
ROW=7; h=N/ROW
warp=noise(260,60,1)*26+noise(70,22,2)*6
row=np.clip((yy/h).astype(int),0,ROW-1); fy=yy/h-row
off=r.uniform(0,900,ROW); tone=r.uniform(-1,1,(ROW,2)); cut=r.integers(300,1700,ROW)
side=(xx>cut[row]).astype(int)
t=tone[row,side]
# growth rings seen lengthwise; each board its own piece of the log
knot=np.zeros((N,N)); kd=np.full((N,N),9e9)
for i in range(9):
    kx,ky=r.uniform(0,N),(r.integers(0,ROW)+r.uniform(.3,.7))*h
    dx=(xx-kx+N/2)%N-N/2; d=np.hypot(dx/2.1,(yy-ky))
    same=row==int(ky/h); kd=np.where(same,np.minimum(kd,d),kd)
k=np.exp(-(kd/34)**2); bend=42*np.exp(-(kd/85)**1.5)
ring=np.sin((yy+warp+off[row]+side*333+bend*2.2)/h*2*np.pi*(5+2*np.sin(row*2.1)))
ring=np.sign(ring)*np.abs(ring)**.6
fine=noise(60,1.0,3); fine2=noise(24,.7,4); blot=noise(160,90,5)
pore=np.clip(noise(11,.75,6)-1.35,0,2)
scr=np.zeros((N,N))
for i in range(150):
    x,y=r.uniform(0,N,2); a=r.normal(0,.5); L=int(r.uniform(40,420)); s=np.arange(L)
    scr[((y+s*np.sin(a)+4*np.sin(s/90)).astype(int))%N,((x+s*np.cos(a)).astype(int))%N]=r.uniform(.3,1)
scr=gaussian_filter(scr,.8)*1.8
gap=np.minimum(fy,1-fy)*h; gap=np.minimum(gap,np.abs(xx-cut[row])); gap=np.minimum(gap,np.minimum(xx,N-xx)+99)
g=np.clip(1-gap/(3.2+1.2*noise(40,3,8)),0,1); edge=np.exp(-gap/15)
v=.42+.055*ring+.04*fine+.03*fine2+.06*blot+.10*t-.15*pore-.28*k-.13*edge
lo=np.array([.10,.045,.022]); hi=np.array([.62,.36,.19])
c=lo+(hi-lo)*np.clip(v,0,1)[...,None]
c*=1+np.stack([.02*blot,0*blot,-.05*blot],-1)
c+=scr[...,None]*np.array([.10,.08,.06]); c*=(1-.93*g)[...,None]
H=.55+.05*fine+.03*fine2+.04*ring-.22*pore-.3*scr-.5*g-.12*edge**2+.04*blot
Image.fromarray((np.clip(c,0,1)*255).astype('u1')).save('tex/wood.png')
rough=np.clip(.46-.07*blot+.12*pore+.2*scr+.05*fine+.4*g,0,1)
Image.fromarray((np.clip(np.stack([H,rough,H],-1),0,1)*255).astype('u1')).save('tex/wood_h.png')
