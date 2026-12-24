# Cuts the chosen picture into the parts of a 2D puppet and fills what was hidden behind other parts.
import cv2, numpy as np
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter as G
src=cv2.imread('art/in.png'); H,W=src.shape[:2]; I=src.astype(np.float32)
yy,xx=np.mgrid[0:H,0:W].astype(np.float32)
def poly(p,soft=0):
    m=np.zeros((H,W),np.uint8); cv2.fillPoly(m,[np.array(p,np.int32)],255,cv2.LINE_AA); return (cv2.GaussianBlur(m,(0,0),soft) if soft else m)/255.
def tube(pts,r):  # strip round a line, radius r at each point
    m=np.zeros((H,W),np.uint8); P=np.array(pts,float); n=400
    t=np.linspace(0,len(P)-1,n); xs=np.interp(t,range(len(P)),P[:,0]); ys=np.interp(t,range(len(P)),P[:,1]); rs=np.interp(t,range(len(P)),r)
    for x,y,q in zip(xs,ys,rs): cv2.circle(m,(int(x*8),int(y*8)),int(q*8),255,-1,cv2.LINE_AA,3)
    return m/255.
# what is figure and what is paper
bg=np.array([238,238,238.]); d=np.abs(I-np.median(I[:20],axis=(0,1))).max(2)
fig=(d>14).astype(np.uint8); fig=cv2.morphologyEx(fig,cv2.MORPH_OPEN,np.ones((3,3)));
inside=edt(cv2.morphologyEx(fig,cv2.MORPH_CLOSE,np.ones((5,5))))
fa=np.clip((G(cv2.morphologyEx(fig,cv2.MORPH_CLOSE,np.ones((5,5))).astype(float),1.6)-.62)/.3,0,1)  # about 2 px inside the rough edge
def spread(img,good):  # colour of the nearest good pixel
    i=edt(~good,return_distances=False,return_indices=True); return img[i[0],i[1]]
def across(img,mask): # fill a strip by folding both its sides inwards, keeping the grain
    out=img.copy()
    for y in range(H):
        x=np.where(mask[y]>.02)[0]
        if not len(x): continue
        l,r=x[0]-2,x[-1]+2; q=np.arange(l,r+1); k=np.clip(((q-l)/(r-l)-.5)*3+.5,0,1)[:,None]; out[y,q]=img[y,np.clip(2*l-q,0,W-1)]*(1-k)+img[y,np.clip(2*r-q,0,W-1)]*k
    return out
parts={}
def part(name,rgb,a,x0,y0,x1,y1):
    a=np.clip(a,0,1); rgb=spread(rgb,a>.6)*(a<=.6)[...,None]+rgb*(a>.6)[...,None]
    c=np.dstack([np.clip(rgb,0,255),a*255])[y0:y1,x0:x1].astype(np.uint8); parts[name]=(c,x0,y0); cv2.imwrite(f'art/p_{name}.png',c)

BL=[(316,206),(313,250),(297,300),(287,350),(264,400),(247,450),(240,500),(242,550),(245,650),(246,750),(250,800),(256,828)]; BLr=[11,12,13.5,13.5,16,16,12,11,9,8.5,9.5,7]
BR=[(457,198),(449,250),(441,300),(431,350),(420,390),(414,450),(410,500),(406,600),(407,700),(410,770),(406,822)]; BRr=[10,13.5,13.5,14,14,13.5,11,9,8,10,6]
bl=tube(BL,BLr); br=tube(BR,BRr)
part('braidL',I,bl*fa,205,185,345,850); part('braidR',I,br*fa,380,180,485,845)

# ---- body and skirt
body=I.copy()
# the plain green cloth gets the grain of the bodice
g=poly([(316,350),(412,350),(420,400),(398,425),(360,440),(340,478),(318,497),(300,470),(268,416),(285,380)])
sh=np.full((H,W),0.,np.float32); tex=cv2.resize(I[560:720,262:390],(180,190),interpolation=cv2.INTER_CUBIC)[::-1]; lay=body.copy(); lay[335:525,255:435]=tex
low=cv2.GaussianBlur(lay,(0,0),14); lay=(lay/np.maximum(low,8))*np.array([42,92,82.])*(1.18-.35*np.abs((xx-352)/90)[...,None])
hem=poly([(302,338),(330,346),(368,350),(412,344),(412,354),(368,360),(330,357),(300,350)],1); gm=cv2.GaussianBlur(g.astype(np.float32),(0,0),1.5)[...,None]
body=body*(1-gm)+np.clip(lay,0,255)*gm; body=body*(1-hem[...,None])+(np.array([70,140,190.])*(1+.25*np.sin(xx/2.2+yy/3))[...,None])*hem[...,None]
body=across(body,tube(BR,[q+9 for q in BRr])*(yy>300))
wl=tube(BL,[q+10 for q in BLr])*(yy>330); # its left side is far arm or paper; take the right side only there
r=np.roll(I,-46,1); m=np.clip(G((wl>.02).astype(float),2)*1.6,0,1)[...,None]; body=body*(1-m)+np.roll(body,-46,1)*m
B=poly([(345,236),(345,300),(318,322),(300,345),(272,366),(256,400),(246,440),(243,500),(247,560),(252,620),(243,690),(216,745),(207,790),(196,850),(188,915),(188,965),(199,1006),(230,1000),(262,985),(308,1000),(352,985),(368,1050),(384,1026),(414,1018),(440,975),(470,995),(500,965),(546,985),(540,900),(528,830),(512,765),(505,735),(478,680),(470,630),(486,560),(503,525),(514,500),(514,430),(532,380),(545,330),(520,306),(490,304),(465,290),(440,300),(430,236)])
# neck goes up under the chin
neck=poly([(345,236),(430,236),(432,275),(400,281),(372,279),(350,262)],2)[...,None]; body=body*(1-neck)+np.array([104,128,150.])*neck*.86
sk=(np.abs(I-np.array([238,238,238.])).max(2)<16)
A=B*np.where((xx<262)&(yy<700)|(yy<300),1,fa)
# under the skirt nothing but leaves: drop leggings and cape seen between them
hsv=cv2.cvtColor(np.clip(body,0,255).astype(np.uint8),40); 
leaf=((hsv[...,1]>95)|(hsv[...,2]<34)|(hsv[...,2]>105)&(hsv[...,1]>70)).astype(np.uint8); leaf=cv2.morphologyEx(cv2.morphologyEx(leaf,cv2.MORPH_CLOSE,np.ones((7,7))),cv2.MORPH_OPEN,np.ones((5,5)))
lf=np.clip((G(leaf.astype(float),1.2)-.4)*3,0,1); A=A*np.where(yy>945,lf,1)
n,lab,st,_=cv2.connectedComponentsWithStats((A>.3).astype(np.uint8)); A=A*(lab==1+np.argmax(st[1:,4]))
part('body',body,A,180,230,560,1060)

# ---- the near arm; the far one is its mirror picture
arm=I.copy()
Ap=poly([(520,306),(550,304),(580,318),(600,350),(612,400),(616,480),(615,560),(640,640),(665,760),(690,820),(740,900),(745,985),(660,985),(650,900),(615,840),(578,740),(549,640),(539,560),(530,510),(518,460),(512,440),(505,400),(500,350),(506,318)],1.2)
fist=poly([(664,862),(700,862),(740,900),(740,980),(664,980)],2) # soften the hard lines drawn on the fist
sm=cv2.bilateralFilter(src,0,70,7).astype(np.float32); sm=cv2.medianBlur(sm.astype(np.uint8),17).astype(np.float32)*.55+sm*.45; f=(fist*np.clip(edt(fig)/9,0,1)*(xx<712))[...,None]*.85; arm=arm*(1-f)+sm*f
skinmask=~((xx<527)&(yy>455)&(yy<560)); part('arm',arm,Ap*fa*skinmask,495,295,750,990)

hs=cv2.cvtColor(src,40)
# ---- legs: the one with the shoe in profile serves for both
leg=I.copy(); T=np.array([46,62,70.])
Lp=poly([(242,900),(372,900),(374,1060),(386,1110),(396,1180),(397,1240),(414,1290),(430,1390),(433,1560),(436,1600),(470,1660),(452,1720),(449,1790),(395,1796),(372,1812),(255,1816),(256,1796),(300,1770),(335,1715),(343,1600),(332,1500),(312,1400),(296,1300),(285,1240),(272,1190),(240,1090)],1.2)
thigh=np.clip((1015-yy)/30,0,1)*1.0; lm=np.median(I[1040:1080],axis=0)[None]*(1-.10*np.clip((1000-yy)/100,0,1))[...,None]
k=np.clip((1062-yy)/40,0,1)[...,None]; leg=leg*(1-k)+lm*k
gr=((hs[...,0]>30)&(hs[...,0]<88)&(hs[...,2]>62)&(yy>1000)&(yy<1610)).astype(np.uint8); edge=edt(Lp>.5)<26; gr=cv2.dilate(cv2.morphologyEx(gr*edge.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3))),np.ones((5,5))); Lp=Lp*(1-gr); Lp=np.where(yy>1235,cv2.morphologyEx(Lp.astype(np.float32),cv2.MORPH_CLOSE,np.ones((31,31))),Lp); n,lab,st,_=cv2.connectedComponentsWithStats((Lp>.3).astype(np.uint8)); Lp=G(Lp*(lab==1+np.argmax(st[1:,4])),1.2); Lp=np.clip((Lp-.4)*3,0,1)
part('leg',leg,Lp*np.where(yy<1050,1,fa)*(~((xx<250)&(yy<1100)&(xx<238+(yy-1000)*.25))),220,905,480,1825)

# ---- head
head=I.copy()
Hp=poly([(262,130),(290,85),(320,48),(400,36),(450,52),(485,75),(480,105),(476,125),(520,112),(520,130),(478,178),(474,200),(446,206),(441,232),(430,255),(412,269),(395,274),(378,271),(360,260),(343,240),(332,218),(326,205),(304,206),(298,180),(285,160),(250,142)],1)
part('head',head,Hp*fa,245,34,525,280)

# ---- cape and long hair, painted anew from the colours of the picture
cm=((hsv[...,0]>30)&(hsv[...,0]<82)&(hsv[...,1]<95)&(hsv[...,2]>95)&(yy>1000)&(fa>.95)).astype(np.uint8); hs=cv2.cvtColor(src,40); cm=((hs[...,0]>35)&(hs[...,0]<85)&(hs[...,1]>18)&(hs[...,1]<120)&(hs[...,2]>90)&(yy>1000)&(inside>5)).astype(np.uint8); cm=cv2.erode(cm,np.ones((5,5)))
def pull(img,w): # fill holes from ever coarser copies
    if min(w.shape)<4: s=w.sum(); return np.tile((img*w[...,None]).sum((0,1))/max(s,1e-6),(*w.shape,1))
    a=cv2.resize(img*w[...,None],(w.shape[1]//2,w.shape[0]//2),interpolation=3); b=cv2.resize(w,(w.shape[1]//2,w.shape[0]//2),interpolation=3)
    c=pull(np.where(b[...,None]>1e-3,a/np.maximum(b,1e-3)[...,None],0),np.minimum(1,b*2)); u=cv2.resize(c.astype(np.float32),(w.shape[1],w.shape[0]),interpolation=1); return img*w[...,None]+u*(1-w[...,None])
cape=pull(I,cm.astype(np.float32)).astype(np.float32)
s=np.clip((yy-330)/1300,0,1); u=(xx-(395+10*s))/(105+250*s**1.15)
fold=.10*np.sin(u*9+1.2*s)+.06*np.sin(u*19+2-2*s)+.04*np.sin(u*37+3*s); top=np.clip((1150-yy)/250,0,1)[...,None]
cape=cape*(1-top)+np.array([128,152,132.])*top; hid=1-cv2.GaussianBlur(cm.astype(np.float32),(0,0),9); cape=cape*(1+fold*hid)[...,None]*(1-.28*np.exp(-((yy-700)/480)**2))[...,None]
hem=1575+45*np.sin(u*3.2+.4)+22*np.sin(u*11)+14*np.sin(u*23+1); cape_a=np.clip((1.0-np.abs(u))*90,0,1)*np.clip((hem-yy)/2,0,1)*np.clip((yy-318)/3,0,1)
rng=np.random.default_rng(3); cape*=(1+.05*G(rng.normal(size=(H,W)),(2.5,.8))*3)[...,None]
part('cape',cape,cape_a,20,310,790,1650)
s=np.clip((yy-60)/620,0,1); hw=78+45*np.sin(np.clip(s*2.2,0,1.9))-30*np.clip((s-.7)/.3,0,1); hu=(xx-(392+4*np.sin(s*4)))/hw
n1=.6*np.interp((hu*.5+.5)*400+6*np.sin(s*5+hu*2),range(-40,460),G(rng.normal(size=500),1.1)*2.0); n2=np.interp((hu*.5+.5)*100,range(-10,110),G(rng.normal(size=120),2)*3)
tone=(1+.13*n1+.13*n2)*(.98-.13*np.exp(-((yy-330)/130)**2)*(1-np.abs(hu))-.10*np.abs(hu)); hair=np.array([146,164,176.])*tone[...,None]
tip=660-26*np.abs(np.sin(hu*7+1))-60*hu**2+14*n2; hair_a=np.clip((1-np.abs(hu))*30,0,1)*np.clip((tip-yy)/9,0,1)*np.clip((yy-60)/4,0,1)
part('hair',hair,hair_a,255,55,530,690)
# the head from behind: same outline, strands instead of the face, the wreath kept
hb=I.copy(); hv=(xx-388)/92; vv=np.clip((yy-42)/235,0,1); n3=np.interp(np.arctan2(xx-388,yy-28+40)*150+300,range(600),G(rng.normal(size=600),1.1)*2.0)
bk=np.array([158,176,188.])*((1+.12*n3)*(1.08-.35*hv**2-.12*vv))[...,None]; mk=np.clip(G(poly([(296,118),(330,100),(388,96),(440,100),(474,118),(478,185),(462,215),(450,300),(320,300),(305,215),(298,180)]),2)*1.0,0,1)
wr=poly([(262,80),(500,60),(500,122),(400,122),(330,120),(262,118)],2)*(np.clip((150-hs[...,2].astype(float))/40,0,1)); up=(yy<100); mk=np.maximum(mk,0)*(1-wr)
hb=hb*(1-mk[...,None])+bk*mk[...,None]; Hb=np.maximum(Hp*fa,poly([(300,150),(474,150),(476,210),(462,278),(318,278),(302,210)],2)); Hb=Hb*np.where(np.abs(xx-388)<92,np.clip((282-yy)/70,0,1),np.clip((225-yy)/20,0,1)); part('headback',hb,Hb,245,34,525,290)

# ---- bow, from the picture as it was first drawn, made straight
o=cv2.imread('art/orig.png'); O=cv2.convertScaleAbs(o,alpha=1.5,beta=8)
P=np.array([(862,722),(860,748),(867,785),(884,828),(908,868),(936,908),(964,950),(990,998),(1010,1045),(1028,1092),(1046,1140),(1061,1188),(1073,1236),(1083,1284),(1092,1330),(1100,1380),(1108,1430),(1114,1480),(1115,1530),(1109,1580),(1099,1630),(1096,1665),(1103,1700),(1120,1735),(1136,1757)],float)
sg=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; L=int(sg[-1]); t=np.arange(L); from_x=np.interp(t,sg,P[:,0]); from_y=np.interp(t,sg,P[:,1]); from_x=G(from_x,8); from_y=G(from_y,8); dx,dy=np.gradient(from_x),np.gradient(from_y); q=np.hypot(dx,dy); nx,ny=dy/q,-dx/q; w=np.arange(-26,26)
mx=(from_x[:,None]+nx[:,None]*w).astype(np.float32); my=(from_y[:,None]+ny[:,None]*w).astype(np.float32); bow=cv2.remap(O,mx,my,cv2.INTER_CUBIC); cv2.imwrite('art/bow_strip.png',bow); print('bow length',L)
st=cv2.rotate(bow,0); q=np.arange(st.shape[1]); up=np.interp(q*1.6,[0,100,170,250,350,480,600,700,770,850,1000,1200,1350,1500,1650,1757],np.array([75,82,72,50,55,72,68,42,20,38,37,15,8,20,38,80])/3); dn=np.interp(q*1.6,[0,50,180,270,350,480,600,700,780,850,1000,1100,1200,1350,1500,1640,1700,1757],np.array([95,112,110,95,105,128,135,128,122,115,110,98,78,62,60,68,85,104])/3)
v=np.arange(st.shape[0])[:,None]; ba=np.clip(np.minimum(v-up-1.2,dn-v-1.2)+.5,0,1); mid=(up+dn)/2; mapy=(v-26+mid).astype(np.float32); mapx=np.tile(q,(52,1)).astype(np.float32) # its middle on a straight line
rgb=spread(st.astype(np.float32),ba>.9)*1.12; b4=np.dstack([np.clip(rgb,0,255),ba*255]).astype(np.uint8); parts['bow']=(cv2.remap(b4,mapx,mapy,1),0,0)
import json
order=[('cape',.5),('body',.8),('leg',.8),('arm',.8),('hair',.6),('braidL',.8),('braidR',.8),('head',1.2),('headback',1.2),('bow',.8)]
AW=AH=1024; atlas=np.zeros((AH,AW,4),np.uint8); X=Y=4; info={}; row=0
place={'cape':(4,4),'body':(396,4),'leg':(708,4),'hair':(4,680),'arm':(4,1068)}
def rs(c,k): a=c[...,3:].astype(np.float32)/255; p=cv2.resize(np.dstack([c[...,:3]*a,a*255]).astype(np.float32),None,fx=k,fy=k,interpolation=3 if k<1 else 2); al=np.clip(p[...,3:]/255,0,1); f=spread(np.clip(p[...,:3]/np.maximum(al,.02),0,255),al[...,0]>.3); al2=al; return np.dstack([np.where(al>.3,p[...,:3]/np.maximum(al,.02),f),al2*255]).clip(0,255).astype(np.uint8)
im={k:rs(parts[k][0],z) for k,z in order}; items=sorted(order,key=lambda q:-im[q[0]].shape[0]); AW=1536; atlas=np.zeros((2048,AW,4),np.uint8); x=y=4; row=0
for k,z in items:
    h,w=im[k].shape[:2]
    if x+w+6>AW: x=4; y+=row+8; row=0
    atlas[y:y+h,x:x+w]=im[k]; info[k]=[x,y,w,h,parts[k][1],parts[k][2],z]; x+=w+8; row=max(row,h)
aw=np.zeros((40,620,4),np.uint8); ss=4; big=np.zeros((160,2480,4),np.uint8)
def P4(p,c): cv2.fillPoly(big,[(np.array(p)*ss).astype(np.int32)],(*c,255))
P4([(10,18),(585,18),(585,22),(10,22)],(52,92,140)); P4([(10,18),(585,18),(585,19.4),(10,19.4)],(96,150,200)); P4([(575,12),(616,20),(575,28),(584,20)],(120,205,235)); P4([(575,20),(616,20),(575,28),(584,20)],(70,140,170))
for sg in (-1,1):
    P4([(16,20+sg*2),(30,20+sg*15),(98,20+sg*13),(112,20+sg*2)],(70,122,70) if sg>0 else (92,160,96))
    for q in range(26,100,9): P4([(q,20+sg*3),(q-7,20+sg*13),(q-5.4,20+sg*13),(q+1.6,20+sg*3)],(50,90,50))
aw=cv2.resize(big,(620,40),interpolation=3); atlas[1112:1152,4:624]=aw; atlas[1112:1132,640:660]=(196,222,232,255); y=max(y,1116-row); info['arrow']=[4,1112,620,40,0,0,1]; info['string']=[646,1118,8,8,0,0,1]
AH=int(np.ceil((y+row+4)/64)*64); atlas=atlas[:AH]
i=edt(atlas[...,3]==0,return_distances=False,return_indices=True); atlas[...,:3]=atlas[...,:3][i[0],i[1]]  # no dark rims when it is drawn small
import sys; from PIL import Image; Image.fromarray(cv2.cvtColor(atlas,cv2.COLOR_BGRA2RGBA)).save('art/elf2d.webp',quality=90,alpha_quality=95,exact=True); print(AW,AH); open('art/atlas.js','w').write('// where each part lies in elf2d.webp: x, y, width, height there; left, top in the picture; scale. Written by cut.py\nexport const SIZE = %s, ATLAS = %s;\n'%([AW,AH],json.dumps(info)))
sheet=[]
for k,(c,x,y) in parts.items():
    a=c[...,3:]/255.; v=(c[...,:3]*a+np.array([200,120,220])*(1-a)).astype(np.uint8); v=cv2.resize(v,None,fx=700/v.shape[0],fy=700/v.shape[0],interpolation=3); cv2.putText(v,k,(4,16),0,.5,(0,0,0),2); sheet.append(v)
cv2.imwrite('sheet.png',np.hstack(sheet)); print({k:(v[0].shape,v[1:]) for k,v in parts.items()})
