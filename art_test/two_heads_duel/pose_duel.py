"""Pose scripts for the 2-heads duel test (custom rigs with weapon joints).
Screen-space angles: 0 = down, 90 = right(+x), 180/-180 = up, -90 = left. Pixels on a 96 canvas."""
import json, math
S=96
def load(n):
    rig=json.load(open(f'skel/rig_{n}.json')); est=json.load(open(f'skel/est_{n}.json'))
    P={k['label']:(k['x']*S,k['y']*S) for k in est}; Z={k['label']:k['z_index'] for k in est}
    return rig,P,Z
def d(a,b): return math.hypot(a[0]-b[0],a[1]-b[1])
def vec(ang,l): r=math.radians(ang); return (math.sin(r)*l, math.cos(r)*l)
def add(a,b): return (a[0]+b[0],a[1]+b[1])
def rot(p,c,deg):  # +deg tips 'up' toward +x
    r=math.radians(deg); x,y=p[0]-c[0],p[1]-c[1]
    return (c[0]+x*math.cos(r)-y*math.sin(r), c[1]+x*math.sin(r)+y*math.cos(r))
def arm(sh,wr,ua,fa,out):
    """elbow placed between shoulder and wrist, pushed sideways by `out` (px, + = to screen-right of the sh->wr direction)"""
    D=d(sh,wr); m=((sh[0]+wr[0])/2,(sh[1]+wr[1])/2)
    if D<1e-3: return m
    nx,ny=-(wr[1]-sh[1])/D,(wr[0]-sh[0])/D
    bend=max(0,math.sqrt(max(0,((ua+fa)/2)**2-(D/2)**2)))
    o=out if out else bend
    return (m[0]+nx*o, m[1]+ny*o)
def emit(Q,Z,order,zover=None):
    zover=zover or {}
    return [{"label":l,"x":round(Q[l][0]/S,4),"y":round(Q[l][1]/S,4),"z_index":zover.get(l,Z[l])} for l in order]

# ---------------- HUMAN (north-east, sword in RIGHT = near hand) ----------------
# body=(dx,dy) translation, lean deg (+ = toward facing/right), sq = vertical scale of upper body (squash<1, stretch>1)
# rw = right wrist offset from right shoulder, ang = blade angle, lw = left wrist offset from left shoulder,
# rf/lf = right/left ankle offset (front foot = right), ro/lo = elbow sideways push
HUM=[
 dict(name='squash',   body=(0,2),  lean=-4, sq=0.88, rw=(5,5),   ang=125, lw=(-2,6), rf=(0,0),  lf=(0,0)),
 dict(name='windup1',  body=(-1,1), lean=-12,sq=0.95, rw=(7,-10), ang=150, lw=(-4,4), rf=(0,0),  lf=(-1,0), ro=-3),
 dict(name='swing1',   body=(3,-3), lean=8,  sq=1.10, rw=(10,-5), ang=100, lw=(-5,2), rf=(4,-3),lf=(-1,0)),
 dict(name='HIT1',     body=(5,0),  lean=16, sq=1.06, rw=(8,5),   ang=55,  lw=(-6,-1),rf=(5,-3),lf=(-2,1)),
 dict(name='follow1',  body=(5,1),  lean=12, sq=0.95, rw=(-2,9),  ang=-35, lw=(-5,2), rf=(5,-3),lf=(-2,1)),
 dict(name='carryup',  body=(4,0),  lean=-6, sq=0.92, rw=(-9,-7), ang=-140,lw=(-3,5), rf=(5,-3),lf=(-2,1), ro=3),
 dict(name='windup2',  body=(4,-1), lean=-10,sq=1.0,  rw=(-7,-11),ang=-170,lw=(-2,4), rf=(5,-3),lf=(-2,1), ro=3),
 dict(name='swing2',   body=(6,-3), lean=6,  sq=1.10, rw=(4,-9),  ang=150, lw=(-6,0), rf=(8,-5),lf=(0,0)),
 dict(name='HIT2',     body=(8,-1), lean=16, sq=1.06, rw=(10,-1), ang=100,  lw=(-7,-2),rf=(9,-5),lf=(1,0)),
 dict(name='follow2',  body=(8,0),  lean=12, sq=0.95, rw=(7,8),   ang=25,  lw=(-5,3), rf=(9,-5),lf=(1,0)),
 dict(name='recover',  body=(5,1),  lean=2,  sq=0.95, rw=(5,5),   ang=110, lw=(-3,5), rf=(5,-3),lf=(2,-1)),
 dict(name='settle',   body=(2,0),  lean=0,  sq=1.0,  rw=(5,5),   ang=122, lw=(-2,6), rf=(2,-1),lf=(1,0)),
]
def pose_h():
    rig,P,Z=load('hum'); order=[k['name'] for k in rig]
    UA=max(d(P['right_shoulder'],P['right_elbow']),5); FA=max(d(P['right_elbow'],P['right_wrist']),5)
    hilt=d(P['right_wrist'],P['sword_hilt']); L1=d(P['sword_hilt'],P['sword_mid']); L2=d(P['sword_mid'],P['sword_tip'])
    pel=P['pelvis']; frames=[]
    for f in HUM:
        Q={}; dx,dy=f['body']
        up=['chest','neck','head','crest_tip','left_shoulder','right_shoulder']
        for k in up:
            p=P[k]; p=(p[0],pel[1]+(p[1]-pel[1])*f['sq']); p=rot(p,pel,f['lean']); Q[k]=add(p,(dx,dy))
        # head does not tip with lean: translate head/crest with neck only
        nd=(Q['neck'][0]-P['neck'][0],Q['neck'][1]-P['neck'][1])
        for k in ['head','crest_tip']: Q[k]=add(P[k],nd)
        Q['pelvis']=add(pel,(dx,dy))
        for k in ['left_hip','right_hip']: Q[k]=add(P[k],(dx,dy))
        for side,key,out in [('right','rw',f.get('ro',0)),('left','lw',f.get('lo',0))]:
            sh=Q[side+'_shoulder']; wr=add(sh,f[key]); Q[side+'_wrist']=wr
            Q[side+'_elbow']=arm(sh,wr,UA,FA,out)
        h=add(Q['right_wrist'],vec(f['ang'],hilt)); Q['sword_hilt']=h
        Q['sword_mid']=add(h,vec(f['ang'],L1)); Q['sword_tip']=add(Q['sword_mid'],vec(f['ang'],L2))
        for side,key in [('right','rf'),('left','lf')]:
            a=add(P[side+'_ankle'],f[key]); Q[side+'_ankle']=a
            Q[side+'_foot_tip']=add(a,(P[side+'_foot_tip'][0]-P[side+'_ankle'][0],P[side+'_foot_tip'][1]-P[side+'_ankle'][1]))
            hp=Q[side+'_hip']; k0=P[side+'_knee']; kr=(k0[0]-P[side+'_hip'][0],k0[1]-P[side+'_hip'][1])
            # knee: between hip and ankle, keep original forward offset, flex outward when squashed
            Q[side+'_knee']=((hp[0]+a[0])/2+ (1 if side=='right' else -1)*max(0,(1-f['sq'])*8), (hp[1]+a[1])/2)
        zo={'sword_hilt':3,'sword_mid':3,'sword_tip':3,'right_wrist':3,'right_elbow':3}
        if f['ang']<-90 or f['ang']>160: zo.update({'sword_mid':1,'sword_tip':0})  # blade behind the helmet when carried overhead
        frames.append(emit(Q,Z,order,zo))
    return frames

# ---------------- SKELETON (south-west, cleaver in FAR hand = screen right) ----------------
SK=[
 dict(name='antic',   body=(1,1),  lean=6,  sq=0.92, fw=(2,-7),  ang=170, nw=(-5,3),  knock=2),
 dict(name='windup',  body=(2,-1), lean=12, sq=1.04, fw=(-1,-14),ang=-155,nw=(-7,-1), knock=2, no=-3),
 dict(name='peak',    body=(3,-2), lean=16, sq=1.08, fw=(-3,-15),ang=-140,nw=(-8,-3), knock=3, no=-3),
 dict(name='slam',    body=(-2,1), lean=-10,sq=0.98, fw=(-10,-2),ang=-100,nw=(-6,4),  knock=2),
 dict(name='HIT',     body=(-4,4), lean=-24,sq=0.84, fw=(-12,10),ang=-40, nw=(-4,8),  knock=4, no=-3),
 dict(name='bounce',  body=(-3,2), lean=-16,sq=0.94, fw=(-11,7), ang=-60, nw=(-5,6),  knock=3),
 dict(name='settle',  body=(-2,2), lean=-12,sq=0.92, fw=(-10,9), ang=-50, nw=(-5,6),  knock=3),
 dict(name='lift',    body=(-1,1), lean=-4, sq=0.97, fw=(-3,5),  ang=-170,nw=(-4,4),  knock=2),
 dict(name='recover', body=(0,0),  lean=0,  sq=1.0,  fw=(1,7),   ang=175, nw=(-3,7),  knock=1),
]
def pose_s():
    rig,P,Z=load('sk'); order=[k['name'] for k in rig]
    UA=max(d(P['far_shoulder'],P['far_elbow']),5); FA=max(d(P['far_elbow'],P['far_wrist']),5)
    hilt=d(P['far_wrist'],P['cleaver_hilt']); L1=d(P['cleaver_hilt'],P['cleaver_mid']); L2=d(P['cleaver_mid'],P['cleaver_tip'])
    pel=P['pelvis']; frames=[]
    for f in SK:
        Q={}; dx,dy=f['body']
        for k in ['chest','neck','head','near_shoulder','far_shoulder']:
            p=P[k]; p=(p[0],pel[1]+(p[1]-pel[1])*f['sq']); p=rot(p,pel,f['lean']); Q[k]=add(p,(dx,dy))
        nd=(Q['neck'][0]-P['neck'][0],Q['neck'][1]-P['neck'][1]); Q['head']=add(P['head'],(nd[0],nd[1]))
        Q['pelvis']=add(pel,(dx,dy))
        for k in ['near_hip','far_hip']: Q[k]=add(P[k],(dx,dy))
        for side,key,out in [('far','fw',4),('near','nw',f.get('no',-2))]:   # elbows pushed out (bony)
            sh=Q[side+'_shoulder']; wr=add(sh,f[key]); Q[side+'_wrist']=wr; Q[side+'_elbow']=arm(sh,wr,UA,FA,out)
        h=add(Q['far_wrist'],vec(f['ang'],hilt)); Q['cleaver_hilt']=h
        Q['cleaver_mid']=add(h,vec(f['ang'],L1)); Q['cleaver_tip']=add(Q['cleaver_mid'],vec(f['ang'],L2))
        for side,sg in [('near',1),('far',-1)]:
            a=P[side+'_ankle']; a=(a[0]+sg*-1*0+ (dx*0.3), a[1]); Q[side+'_ankle']=a
            hp=Q[side+'_hip']
            Q[side+'_knee']=((hp[0]+a[0])/2+sg*f['knock'], (hp[1]+a[1])/2)  # knock-kneed: knees pulled toward centre
        zo={}
        if f['ang']<-120 or f['ang']>150: zo={'cleaver_mid':0,'cleaver_tip':0,'cleaver_hilt':0}
        else: zo={'cleaver_hilt':3,'cleaver_mid':3,'cleaver_tip':3,'far_wrist':3,'far_elbow':3}
        frames.append(emit(Q,Z,order,zo))
    return frames
if __name__=='__main__':
    json.dump(pose_h(),open('skel/pose_hum.json','w')); json.dump(pose_s(),open('skel/pose_sk.json','w')); print('ok')
