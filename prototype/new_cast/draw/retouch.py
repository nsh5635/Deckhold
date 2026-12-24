"""Hand fixes for five card pictures whose first drawing missed the card's meaning. retouch.py IN_DIR OUT_DIR"""
import sys,glob,os
import cv2,numpy as np
src,out=sys.argv[1:3]; os.makedirs(out,exist_ok=True)
Y,X=np.mgrid[0:512,0:512].astype(np.float32)
soft=lambda m,s:cv2.GaussianBlur(m.astype(np.float32),(0,0),s)[...,None]
def fill(seed,im,lim):
    """dark area joined to the seed point"""
    d=(im.max(2)<lim).astype(np.uint8); _,l=cv2.connectedComponents(d); return l==l[seed[1],seed[0]]
def plague(im):  # take the figure out of the flask
    m=np.zeros((512,512),np.uint8); m[292:436,184:318]=(im[292:436,184:318].max(2)<45)*255
    m=cv2.dilate(m,np.ones((9,9)))
    im=cv2.inpaint(im,m,7,cv2.INPAINT_TELEA); k=soft(m/255,3); im=im*(1-k)+cv2.GaussianBlur(im,(0,0),6)*k
    for x,y,r in((225,350,13),(268,325,9),(250,385,17),(292,372,8),(212,392,7)):  # bubbles
        d=np.hypot(X-x,Y-y); ring=np.exp(-((d-r)/1.8)**2)[...,None]; dot=np.exp(-((X-x+r*.4)**2+(Y-y+r*.4)**2)/(r*.6))[...,None]
        im=im+ring*np.array((60,190,110))+dot*np.array((150,230,190))+(d<r)[...,None]*np.array((8,28,12))
    return im
def ward(im):  # a whole steel boss over the hole
    cx,cy,r=253,262,86; d=np.hypot(X-cx,Y-cy)/r; z=np.sqrt(np.clip(1-d*d,0,1)); nx,ny=(X-cx)/r,(Y-cy)/r
    l=np.clip(-.35*nx-.65*ny+.68*z,0,1); v=45+140*l+150*l**14; dome=v[...,None]*np.array((.90,.97,1.0))
    ring=np.abs(d-.9)<.1; dome=np.where(ring[...,None],dome*.55+np.array((20,60,85)),dome)
    k=soft(d<1,1); sh=soft(d<1.06,6)*.6; return im*(1-sh)*(1-k)+dome*k
def flame(im):  # glowing hot steel inside the burning edge
    m=fill((276,250),im,60)&(Y>95)&(Y<300)&(X>200)&(X<305); e=cv2.distanceTransform(m.astype(np.uint8),cv2.DIST_L2,5)
    g=np.exp(-e/16)[...,None]; steel=(60+70*np.exp(-((X-262)/9)**2))[...,None]*np.array((.55,.7,1.0)); k=soft(m,1.2)
    return im*(1-k)+np.clip(steel+g*np.array((20,110,235)),0,255)*k
def cloak(im):  # lit folds of cloth, the hood stays black
    m=fill((256,300),im,40); hood=(((X-256)/47)**2+((Y-122)/50)**2<1); body=m&~hood&(Y>55)&(Y<440)
    body&=np.abs(X-256)<np.interp(Y,[55,155,165,360,440],[5,56,70,162,150])
    a=(X-256)/np.maximum(Y-90,30); f=.5+.5*np.cos(a*26+.6*np.sin(Y/38)); v=(.25+.75*f**2)*np.interp(Y,[60,170,440],[.75,.8,.5])
    k=soft(body,2); return im*1.15+k*v[...,None]*np.array((165,55,105))
def leech(im):  # lift the black blade out of the background
    f=im/255.; near=cv2.GaussianBlur((im.max(2)>70).astype(np.float32),(0,0),14); near=np.clip(near*2.2,0,1)[...,None]
    return 255*np.clip(f**.72*1.15,0,1)*near+im*(1-near)+near*np.array((22,8,62))*.9
for p in sorted(glob.glob(src+'/*_00001_.png')):
    k=os.path.basename(p)[:-11]; im=cv2.imread(p).astype(np.uint8)
    if k in globals(): im=globals()[k](im)
    cv2.imwrite(f'{out}/{k}.png',np.clip(im,0,255).astype(np.uint8))
# thin subjects fill the small card better when they lean and come closer
for k,(turn,zoom) in dict(flame=(-38,1.18),leech=(-22,1.18),cloak=(0,1.14),renew=(0,1.35),longshot=(0,1.15)).items():
    im=cv2.imread(f'{out}/{k}.png'); c={'renew':(256,250)}.get(k,(256,250))
    cv2.imwrite(f'{out}/{k}.png',cv2.warpAffine(im,cv2.getRotationMatrix2D(c,turn,zoom),(512,512),flags=cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE))
