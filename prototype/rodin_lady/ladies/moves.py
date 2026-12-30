def base(ph):return dict(pelvis=(0,.8*sin(ph),0),spine=(-.8*sin(2*ph+.1),0,0),chest=(-1.0*sin(2*ph+.05),-.6*sin(ph),.8*sin(ph+.2)),neck=(.5*sin(2*ph),0,1.4*sin(ph+.1)*HK),head=(1.1*sin(ph+.3),.8*sin(ph),2.8*sin(ph+.12)*HK),armL=(-2+2*sin(ph+.3),-2-1.3*sin(2*ph+.2),0),foreL=(-4+3*sin(ph+.4),0,2*sin(ph)),handL=(5*sin(ph+.55),3*sin(2*ph),0),armR=(-1+1.2*sin(2*ph),.8*sin(ph),0),foreR=(2.2*sin(ph+.2),1.4*sin(2*ph),0),handR=(4*sin(ph+.35),3*sin(ph+.1),5*sin(2*ph+.2)*(1-ROSE*.6)),move=(0,0,-.0015+.0015*sin(2*ph)),wind=.8,push=(0,0))
def idle(t):return base(t/4)
def walk(t):
    p=t/1.25;s=sin(p);return dict(pelvis=(2.5,1.6*s,3.5*s),spine=(1.5,-1*s,-2*s),chest=(1,-1*s,-4*s),neck=(-2,0,1.2*s),head=(-2,.8*s,1.6*s*HK),armL=(-5-14*s,-2,0),foreL=(-9-7*s,0,0),handL=(-6*sin(p-.12),0,0),armR=(1+7*s,0,0),foreR=(2+4*s,0,0),handR=(4*sin(p-.1),0,0),move=(0,0,-.004+.007*cos(2*p)),wind=1.1,push=(s,-s),walk=1,back=5)
KF=lambda t,L,**k:{b:tuple(keyed(t,((0,v0),*ks,(L,v0)))) for b,(v0,*ks) in k.items()}
Z=(0,0,0);AL=(-2,-2,0);FL=(-4,0,0)
def atk1(t): # the raised hand is drawn back beside the ear, then sent forward, palm open
    d=KF(t,1.3,pelvis=(Z,(.34,(-3,0,-8)),(.58,(5,0,8)),(.8,(4,0,6))),spine=(Z,(.34,(-4,0,-7)),(.58,(5,0,7)),(.8,(4,0,5))),chest=(Z,(.34,(-5,0,-10)),(.58,(5,0,12)),(.8,(4,0,9))),neck=(Z,(.34,(3,0,9)),(.58,(-4,0,-10)),(.8,(-3,0,-8))),head=(Z,(.34,(5,0,10*HK)),(.58,(-7,0,-11*HK)),(.8,(-6,0,-9*HK))),
     armR=(Z,(.34,(6,14,-4)),(.56,(-52,4,10)),(.8,(-46,4,8))),foreR=(Z,(.34,(-24,4,0)),(.56,(38,-6,6)),(.8,(33,-5,5))),handR=(Z,(.34,(-20,0,0)),(.5,(-26,0,0)),(.6,(24,0,0)),(.8,(18,0,0))),armL=(AL,(.34,(-14,-8,0)),(.58,(5,-15,3)),(.85,(4,-12,2))),foreL=(FL,(.34,(-20,0,0)),(.58,(-6,0,0))),handL=(Z,(.34,(-16,0,0)),(.6,(18,0,0))),move=(Z,(.34,(0,.018,-.005)),(.56,(0,-.04,-.010)),(.8,(0,-.036,-.008))));d.update(wind=.8,push=(0,0),back=float(keyed(t,((0,0),(.3,-3),(.62,14),(.85,10),(1.3,0)))[0]));return d
def atk2(t): # both arms rise and open: the blessing falls on everybody
    d=KF(t,1.4,pelvis=(Z,(.48,(-3,0,0)),(.7,(4,0,0))),spine=(Z,(.48,(-5,0,0)),(.7,(5,0,0))),chest=(Z,(.48,(-7,0,0)),(.7,(5,0,0))),neck=(Z,(.48,(-5,0,0)),(.7,(-3,0,0))),head=(Z,(.48,(-9,0,-3*HK)),(.7,(-4,0,0))),armR=(Z,(.48,(-40,30,0)),(.7,(-34,20,-6)),(.92,(-30,18,-5))),foreR=(Z,(.48,(-8,6,0)),(.7,(26,10,0)),(.92,(22,9,0))),handR=(Z,(.48,(-24,0,0)),(.7,(22,0,0)),(.92,(16,0,0))),
     armL=(AL,(.48,(-26,-24,8)),(.7,(-20,-24,5)),(.92,(-17,-20,4))),foreL=(FL,(.48,(-34,0,0)),(.7,(-10,0,0))),handL=(Z,(.48,(-24,0,0)),(.7,(14,0,0))),move=(Z,(.48,(0,.008,.012)),(.7,(0,-.02,-.012))));d.update(wind=1.,push=(0,0),back=float(keyed(t,((0,0),(.45,8),(.78,14),(1.4,0)))[0]));return d
def ready(t): # a small bow to who looks at her
    d=KF(t,1.6,pelvis=(Z,(.5,(2,0,0)),(1.0,(2,0,0))),spine=(Z,(.5,(3,0,0)),(1.0,(3,0,0))),chest=(Z,(.5,(5,0,3)),(1.0,(4,0,3))),neck=(Z,(.5,(3,0,0)),(1.,(1,0,0))),head=(Z,(.5,(7,0,4*HK)),(1.05,(-2,0,3*HK))),armR=(Z,(.45,(-16,-6,8)),(1.05,(-12,-4,6))),foreR=(Z,(.45,(10,-8,0)),(1.05,(6,-6,0))),handR=(Z,(.45,(12,0,0)),(1.05,(-8,0,0))),armL=(AL,(.5,(-10,-18,0)),(1.05,(-9,-15,0))),foreL=(FL,(.5,(-14,-6,0)),(1.05,(-12,-5,0))),handL=(Z,(.5,(-10,-6,0))));d.update(move=Z,wind=1.,push=(0,0),back=float(keyed(t,((0,0),(.5,8),(1.1,6),(1.6,0)))[0]));return d
def hit(t):
    d=KF(t,.62,pelvis=(Z,(.12,(-5,0,6))),spine=(Z,(.12,(-6,0,5))),chest=(Z,(.13,(-8,3,7))),head=(Z,(.09,(9,0,0)),(.2,(-7,3,-8*HK))),armL=(AL,(.14,(-14,-13,0))),foreL=(FL,(.14,(-22,0,0))),armR=(Z,(.14,(-8,8,0))),foreR=(Z,(.14,(-8,6,0))),handR=(Z,(.14,(-14,0,0))),move=(Z,(.12,(0,.03,-.004))));d.update(wind=.8,push=(0,0),back=float(keyed(t,((0,0),(.16,-7),(.35,4),(.62,0)))[0]));return d
def fall(t): # she sinks, then lies back
    a=lambda *ks:tuple(keyed(t,ks));dn=-(cf['waist']-.04+.93)*SC+.115+.03*ROSE
    return dict(pelvis=a((0,Z),(.35,(2,0,3)),(.95,(-84,0,6)),(1.05,(-81,0,6)),(1.15,(-84,0,6)),(1.8,(-84,0,6))),spine=a((0,Z),(.35,(3,0,0)),(.95,Z)),chest=a((0,Z),(.35,(4,0,4)),(.95,(-3,0,0))),neck=a((0,Z),(.35,(5,0,0)),(.95,(-4,0,0))),head=a((0,Z),(.35,(9,0,6*HK)),(.95,(4,0,12*HK)),(1.8,(-2,0,18*HK))),armR=a((0,Z),(.35,(-10,6,0)),(1.0,(22,40,0)),(1.8,(26,44,0))),foreR=a((0,Z),(1.0,(-14,14,0)),(1.8,(-20,16,0))),handR=a((0,Z),(1.0,(-16,0,0)),(1.8,(-20,0,0))),armL=a((0,AL),(.35,(-22,-9,0)),(1.0,(4,-32,0)),(1.8,(8,-36,0))),foreL=a((0,FL),(.35,(-20,0,0)),(1.8,(6,0,0))),handL=Z,move=a((0,Z),(.35,(0,.0,-.035)),(.95,(0,.10,dn)),(1.8,(0,.10,dn))),wind=.6*max(0,1-t),push=(0,0),back=float(keyed(t,((0,0),(.35,-3),(.95,0)))[0]),flat=float(keyed(t,((.3,0),(.95,1)))[0]))
def loose(st,fn,t,L,loop): # skirt and hair lag behind the body and ride on the wind
    o={};wd=st['wind'];bk=st.get('back',0);fl=st.get('flat',0);ph=(t/L if loop else t/4);n=1;at=lambda q:fn((t-q)%L if loop else max(0,t-q))
    late=[at(.07),at(.13),at(.2)];turn=lambda s:sum(np.array(s.get(b,Z),float) for b in('pelvis','spine','chest'));full_=lambda s:turn(s)+np.array(s.get('neck',Z),float)+np.array(s.get('head',Z),float);now=turn(st);hn=full_(st)
    for i in range(3):
        for j in range(3):
            lag=(full_(late[j])-hn)*.3*(1-fl);a=[.6,1.8,2.8][j]*wd;o[f'hair{i}_{j}']=(max(-2,bk*[.12,.3,.4][j]*-1*-1)+a*(.6+sin(ph*n-.16*j-.12*i))*.8+max(-6,lag[0])-hn[0]*[.3,.2,.1][j]*(1-fl),a*.7*sin(ph*n-.14*j+.15*i)+lag[1],lag[2]-hn[2]*.2*(1-fl) if j==0 else lag[2]*.6)
    pu=st['push'];l0=turn(late[0])-now
    for i,(an_,_,_) in enumerate(SK):
        s_=math.sin(D2(an_));c_=math.cos(D2(an_));lp=max(0,s_*1.0+.5);rp=max(0,-s_*1.0+.5);f=max(0,c_);p=(max(0,pu[0])*lp+max(0,pu[1])*rp)*f*(1-.35*ROSE);bh=max(0,-c_)
        for j in range(2):a=[.5,1.2][j]*wd;o[f'skirt{i}_{j}']=(-p*[14,-5][j]-(st['pelvis'][0]*[.85,.1][j])*(1-fl)+a*sin(ph*n+.17*i-.1*j)+bk*[.10,.2][j]*(.6+bh)+l0[0]*.15*(1-fl)-fl*([15,8][j]+ROSE*[9,8][j])*bh+fl*f*[6,8][j],a*.6*sin(ph*n+.2*i)-st['pelvis'][1]*(.8 if j==0 else 0)*(1-fl),l0[2]*.2)
    return o
