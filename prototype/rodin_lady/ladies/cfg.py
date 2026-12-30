# per woman: O = middle of the flat face picture (.30 wide, 1024 px, seen from straight ahead); eyes / mouth: x,y,rx,ry in it to rub smooth
C=dict(
 petal=dict(O=(.015,-.12,.720),smooth=[(384,425,95,62,.6,60),(695,425,95,62,.6,60),(540,700,175,72,.75,260)],face=(-.15,.145,.115),id='petal_queen'),
 rose=dict(O=(.0,-.12,.770),smooth=[(363,455,125,66,.6,90),(673,455,125,66,.6,90)],face=(-.135,.13,.105),id='rose_countess'),
)
import numpy as _n
C['petal'].update(win=(540,480,330,480),tint=.75,hair=lambda c:(c.mean(-1)<.42)&(c[...,0]-c[...,2]<.32)&(c[...,0]<.52)&False,
 skin=lambda c,x,y,z:(c[...,0]-c[...,2]>.12)&(c[...,0]>.45)&(c[...,1]>.25)&(c[...,1]/_n.maximum(c[...,0],.01)<.86)&(c[...,0]>c[...,1]*1.12)&(((abs(x-.015)>.2)&(z<.62)&(z>-.2)&(y<.1))&(c[...,2]>.28)|((z>.56)&(z<.80)&(abs(x-.015)<.16)&(y<.03)&(c[...,2]>.22))))
C['rose'].update(win=(510,500,300,480),tint=.6,hair=lambda c:(c.mean(-1)<0),
 skin=lambda c,x,y,z:(c[...,0]-c[...,2]>.05)&(c[...,0]>.45)&(c[...,1]>.28)&(c[...,2]>.25)&(((abs(x)>.2)&(z<.62)&(z>-.2))|((z>.60)&(z<.86)&(abs(x)<.13)&(y<.0))))
def _pf(K,xx,yy,cv2,np): # loose strands painted on her cheek go
    m=np.zeros((1024,1024),np.float32);cv2.fillPoly(m,[np.array([(222,452),(300,452),(300,640),(262,660),(236,600)],np.int32)],1.);m=cv2.GaussianBlur(m,(0,0),9)[...,None]
    good=((K.min(2)>.5)&(xx>262)&(xx<420)).astype('f4');n=cv2.GaussianBlur(K*good[...,None],(0,0),22);d=cv2.GaussianBlur(good,(0,0),22)[...,None];S_=n/np.maximum(d,1e-4)
    K=K*(1-m)+m*S_;b=np.exp(-(((xx-320)/75)**2+((yy-590)/75)**2))+np.exp(-(((xx-745)/80)**2+((yy-590)/75)**2));b=(b*.35)[...,None];return K*(1-b)+b*(K.mean(2,keepdims=True)*np.array([1.13,.97,.88]))
def _rf(K,xx,yy,cv2,np): # crimson, not neon
    r=(K[...,0]>.45)&(K[...,1]<.45)&(yy<540)&(yy>400);m=cv2.GaussianBlur(r.astype('f4'),(0,0),1.2)[...,None];K=K*(1-m)+m*np.clip(K*np.array([.82,.62,.72]),0,1)
    b=np.exp(-(((xx-320)/80)**2+((yy-600)/80)**2))+np.exp(-(((xx-730)/80)**2+((yy-600)/80)**2));b=(b*.45)[...,None];return K*(1-b)+b*(K.mean(2,keepdims=True)*np.array([1.09,.97,.94]))
C['petal']['fix']=_pf;C['rose']['fix']=_rf;C['petal']['smooth'][2]=(540,690,185,95,.75,420)
C['petal'].update(chin=.60,hands=((-.33,-.22,.50),(.31,-.10,-.10)),hr=.17,
 kinds=lambda x,y,z,r,g,b,L:((z>.12)&(L<.42)&(r>g*1.08)&(r-b<.27)&(g<.42)&((y>.0)|(z>.45)),(r-b>.1)&(r>.5)&(b>.33)&(g/r<.88)&(abs(x)>.2),x>9))
C['rose'].update(chin=.655,hands=((-.38,-.32,.48),(.31,-.17,-.10)),hr=.17,
 kinds=lambda x,y,z,r,g,b,L:((z>.0)&(L>.27)&(abs(r-b)<.13)&(r<g*1.12)&((y>.03)|(z>.5)),(r-b>.03)&(r>.45)&(b>.25)&(abs(x)>.2)&(g>.3),(x<-.27)&(z>.36)&(y<-.12)&((z>.60)|(g>r*1.0)&(L<.4)|(r>.3)&(g<.18))))
_rf0=_rf
def _rf(K,xx,yy,cv2,np):
    m=np.zeros((1024,1024),np.float32)
    for q in((376,464),(667,461)):cv2.circle(m,q,38,1.,-1)
    r=((K[...,0]-K[...,1])>.25)*m;r=cv2.GaussianBlur(r.astype('f4'),(0,0),1.2)[...,None];K=K*(1-r)+r*np.clip(K*np.array([.85,.7,.8]),0,1)
    b=np.exp(-(((xx-320)/80)**2+((yy-600)/80)**2))+np.exp(-(((xx-730)/80)**2+((yy-600)/80)**2));b=(b*.45)[...,None];return K*(1-b)+b*(K.mean(2,keepdims=True)*np.array([1.09,.97,.94]))
C['rose']['fix']=_rf
def _pa(C_,u,v,x,y,z,ok,tone,cv2,np):
    m=ok&(y<-.02)&(u>185)&(u<275)&(v>425)&(v<660);g=m|(ok&(y<-.02)&(u>270)&(u<330)&(v>425)&(v<660));lum=C_.mean(2)
    f=cv2.GaussianBlur(m.astype('f4'),(0,0),2.)[...,None]*np.clip((.72-lum)/.12,0,1)[...,None];return C_*(1-f)+f*tone*np.array([.97,.93,.92])
C['petal']['after']=_pa
C['petal']['cut']=(196,275,425,645)
def _pa(C_,u,v,x,y,z,ok,tone,cv2,np):
    s=lambda q,a,b:(lambda t:t*t*(3-2*t))(np.clip((q-a)/(b-a),0,1))
    W=(ok&(y<-.022)&(v>395)&(v<668)).astype('f4')*s(u,183,197)*(1-s(u,262,300))*np.where(u>235,s(v,452,480),s(v,400,420))*(1-s(v,630,665))
    ref=ok&(u>285)&(u<325)&(v>480)&(v<660)&(y<-.05);vb=np.clip(v,480,659);t=np.stack([np.interp(vb,np.arange(490,660,20),[np.median(C_[ref&(abs(v-q)<14)][:,c]) for q in range(490,660,20)]) for c in range(3)],2)
    lum=C_.mean(2);t=np.where(ok[...,None],t,C_)*(1-.10*s(-u,-262,-195))[...,None];W=cv2.GaussianBlur(W,(0,0),1.2)[...,None];return C_*(1-W)+W*t
C['petal']['after']=_pa
# joints from her pictures (x from the middle), waist, sleeves, skirt radius
C['petal'].update(waist=.13,J=dict(neck=(0,.0,.565),head=(0,-.03,.64),armR=(-.165,.0,.49),foreR=(-.27,-.03,.18),handR=(-.325,-.17,.41),weapon=(-.36,-.23,.52),armL=(.165,.0,.49),foreL=(.25,-.02,.21),handL=(.30,-.09,-.03)),
 bodyx=[.17,.13,.16,.15],sleeve=(.0,-.12),far=1.25,cutz=.40,skirt=(.16,1.6),hx=(-.12,.0,.12),hz=((.66,.08),(.48,.12),(.32,.15)))
C['rose'].update(waist=.20,J=dict(neck=(0,.0,.60),head=(0,-.05,.70),armR=(-.20,.0,.50),foreR=(-.29,-.06,.20),handR=(-.35,-.29,.38),weapon=(-.42,-.38,.60),armL=(.20,.0,.50),foreL=(.28,-.04,.22),handL=(.32,-.14,-.02)),
 bodyx=[.24,.14,.18,.17],sleeve=(.02,-.10),far=1.25,cutz=.42,skirt=(.20,1.9),hx=(-.2,.0,.2),hz=((.72,.08),(.50,.15),(.30,.18)))
C['petal'].update(sleeve=(-.05,-.17),free=-.06)
C['rose'].update(sleeve=(.03,-.16),free=.02,lock=.085,bodyx=[.24,.15,.185,.19])
C['petal'].update(thick=(.25,.105))
C['rose'].update(lock=.07,bodyx=[.24,.13,.155,.18],thick=(.27,.13))
C['petal'].update(thick=(.25,.17),edge=(((-.1,0,.08,.16,.24,.32,.4,.5),(.24,.22,.185,.14,.138,.14,.155,.16)),((-.18,-.12,-.06,0,.08,.16,.24,.32,.4,.5),(.27,.255,.222,.209,.178,.165,.155,.152,.15,.155))))
C['petal']['J'].update(armL=(.165,.02,.49),foreL=(.25,.03,.21),handL=(.305,-.04,-.03))
C['rose'].update(thick=(.27,.17),cy=-.10,lock=.09,edge=(((0,.08,.16,.24,.32,.4,.5),(.28,.25,.19,.16,.149,.158,.17)),((-.2,-.12,-.06,0,.08,.16,.24,.32,.4,.5),(.31,.30,.27,.252,.205,.186,.168,.163,.162,.17))))
C['rose']['J'].update(neck=(0,-.06,.60),head=(0,-.08,.70),armR=(-.20,-.05,.50),foreR=(-.28,-.12,.20),armL=(.20,-.05,.50),foreL=(.26,-.12,.22),handL=(.32,-.20,-.02))
C['rose'].update(curl=.09,fing=.11)
C['butterfly']=dict(O=(-.007,-.09,.790),smooth=[(395,508,95,55,.6,50),(640,508,95,55,.6,50)],face=(-.135,.13,.09),id='butterfly_mage',win=(508,500,470,520),tint=.6,hair=lambda c:(c.mean(-1)<0),
 skin=lambda c,x,y,z:(c[...,0]-c[...,2]>.08)&(c[...,0]>.42)&(c[...,1]>.22)&(c[...,0]>c[...,1]*1.08)&(z>-.2))
def _ba(C_,u,v,x,y,z,ok,tone,cv2,np): # the smudge of the bake on her shoulders goes
    L=C_.mean(2);q=ok&(z>.47)&(z<.665)&(y<.09)&(C_[...,0]-C_[...,2]>.05)&(C_[...,0]>.28);med=np.median(L[q&(L>.5)]);m=cv2.GaussianBlur((q*np.clip((med*.97-L)/.12,0,1)).astype('f4'),(0,0),1.5)[...,None]*.7;return C_*(1-m)+m*tone*.97
C['butterfly'].update(after=_ba,chin=.675,hands=((-.35,-.21,.54),(.225,-.04,-.11)),hr=.17,
 kinds=lambda x,y,z,r,g,b,L:((L<.36)&(((z>.33)&(z<.50)&(y>.132)&(abs(x)<.12))|((z>=.50)&(r-b<.1)&((z>.66)|(y>.0)))),(r-b>.07)&(r>.38)&(g/r<.92)&(abs(x)>.185)&((z<0)|(x<-.24)),x>9),
 waist=.22,J=dict(neck=(0,.05,.62),head=(0,.03,.71),armR=(-.175,.04,.50),foreR=(-.21,.0,.245),handR=(-.30,-.135,.47),weapon=(-.35,-.21,.56),armL=(.185,.04,.50),foreL=(.205,.05,.21),handL=(.215,-.03,-.03)),
 bodyx=[.17,.13,.15,.15],sleeve=(.17,-.06),far=1.25,cutz=.40,skirt=(.15,1.7),hx=(-.08,.0,.08),hz=((.66,.12),(.50,.15),(.38,.16)),cy=.0,thick=(.17,.13),fing=.05,
 edge=(((.1,.2,.24,.30,.36,.42,.48),(.26,.17,.16,.15,.145,.15,.165)),((-.18,-.06,0,.06,.12,.18,.24,.30,.36,.42,.48),(.21,.19,.183,.172,.163,.148,.13,.125,.137,.145,.16))))

for _k in list(C['butterfly']['J']):_p=C['butterfly']['J'][_k];C['butterfly']['J'][_k]=(_p[0]-(C['butterfly']['O'][0] if _k not in('neck','head') else 0),_p[1],_p[2])
C['butterfly'].update(facey=.16,fing=-9,sleeve=(.17,-.03),edge=(((.1,.2,.24,.30,.36,.42,.48),(.26,.17,.155,.143,.14,.15,.16)),((-.06,0,.06,.12,.18,.24,.30,.36,.42,.48),(.2,.195,.183,.172,.156,.137,.14,.147,.155,.165))))
C['butterfly']['clean']=1
# 12-30: the user wants the faces as Hyper3D made them: no rubbing, no new painting on these two
for _w in('petal','rose'):
    for _k in('cut','after','fix'):C[_w].pop(_k,None)
    C[_w].update(smooth=[],plain=1,tint=0)
C['petal'].update(cut=(196,275,425,645),after=_pa) # only the torn strand stuck to her cheek
def _pc(C_,u,v,x,y,z,ok,tone,cv2,np): # the closed place on her cheek takes the colours of the skin round it, by distance on the face
    from scipy.spatial import cKDTree as KT
    s=lambda q,a,b:(lambda t:t*t*(3-2*t))(np.clip((q-a)/(b-a),0,1));P=np.stack([x,y,z],2);L=C_.mean(2)
    reg=ok&(y<.03)&(u>120)&(u<380)&(v>395)&(v<760);bad=reg&(u>180)&(u<290)&(v>422)&(v<668)
    skin=reg&~bad&(C_[...,0]-C_[...,2]>.12)&(C_[...,0]>.60)&(L>.5)&(v>440);near=skin
    i=np.where(near);sel=np.random.default_rng(1).choice(len(i[0]),min(30000,len(i[0])),False);i=(i[0][sel],i[1][sel]);T=KT(P[i]);j=np.where(bad)
    d,n=T.query(P[j],k=300);w=1/(d*d+1.5e-5)**1.5;c=(C_[i][n]*w[...,None]).sum(1)/w.sum(1)[:,None]
    t=C_.copy();t[j]=c;W=(bad*s(v,424,436)*(1-s(v,645,666))*s(u,181,192)*(1-s(u,268,290))).astype('f4');W=cv2.GaussianBlur(W,(0,0),1.)*bad
    return C_*(1-W[...,None])+W[...,None]*t
C['petal']['after']=_pc
C['petal'].pop('cut')
def _pd(C_,u,v,x,y,z,ok,tone,cv2,np): # dark crumbs of the strand on her cheek take the skin beside them; nothing else is touched
    from scipy.spatial import cKDTree as KT
    P=np.stack([x,y,z],2);L=C_.mean(2);reg=ok&(y<.0)&(u>150)&(u<380)&(v>440)&(v<740);skin=reg&(C_[...,0]-C_[...,2]>.12)&(C_[...,0]>.66)&(L>.56)
    zone=reg&(u>188)&(u<300)&(v>452)&(v<672);i=np.where(skin);q=np.random.default_rng(1).choice(len(i[0]),min(40000,len(i[0])),False);i=(i[0][q],i[1][q]);j=np.where(zone);d,n=KT(P[i]).query(P[j],k=200);w=1/(d*d+4e-6);c=(C_[i][n]*w[...,None]).sum(1)/w.sum(1)[:,None]
    t=C_.copy();t[j]=c;b=(zone&(L<t.mean(2)-.05)).astype(np.uint8);b=cv2.dilate(b,np.ones((7,7),np.uint8))*zone;W=(cv2.GaussianBlur(b.astype('f4'),(0,0),1.)*zone)[...,None];return C_*(1-W)+W*t
C['petal']['after']=_pd
C['petal'].pop('after');C['petal']['side']=1
