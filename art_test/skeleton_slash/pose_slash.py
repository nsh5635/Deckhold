"""8-frame one-handed slash, authored as joint angles so the same script
fits every variant (uses each variant's own estimated bone lengths).
Angles: 0 = straight down, +90 = forward (east, +x), 180 = up, -90 = backward.
Translations are in units of the variant's torso length T (neck-hipmid)."""
import json, math, sys
LABELS=["NOSE","NECK","RIGHT SHOULDER","RIGHT ELBOW","RIGHT ARM","LEFT SHOULDER","LEFT ELBOW","LEFT ARM",
"RIGHT HIP","RIGHT KNEE","RIGHT LEG","LEFT HIP","LEFT KNEE","LEFT LEG","RIGHT EYE","LEFT EYE","RIGHT EAR","LEFT EAR"]
# per frame: hip(dx,dy) in T, lean deg (+ forward), shoulder twist s (in T; + = near shoulder forward),
# R upper/fore angles, L upper/fore angles, R ankle dx (front foot, in T), L ankle dx (back foot, in T)
SCRIPT=[
 # 1 ready: knees bent, weight back
 dict(hip=(-0.15,0.22),lean=-6, tw=-0.05, R=(35,85),  L=(25,70),  rf=0.35, lf=-0.55),
 # 2 wind-up: arm back over rear shoulder, torso twisted away
 dict(hip=(-0.25,0.25),lean=-14,tw=-0.35, R=(-165,-115),L=(70,95), rf=0.35, lf=-0.55),
 # 3 wind-up peak
 dict(hip=(-0.30,0.28),lean=-18,tw=-0.45, R=(-178,-135),L=(85,100),rf=0.35, lf=-0.55),
 # 4 swing: hips lead, arm trails overhead; front foot steps
 dict(hip=(0.15,0.22),lean=4,  tw=-0.10, R=(175,-130), L=(40,20),  rf=0.65, lf=-0.55),
 # 5 CONTACT: arm fully extended forward, weight on front foot, forward lean
 dict(hip=(0.35,0.30),lean=16, tw=0.40,  R=(88,92),   L=(-45,-30),rf=0.75, lf=-0.55),
 # 6 follow-through: sword passes down across body
 dict(hip=(0.32,0.30),lean=14, tw=0.30,  R=(35,10),   L=(-40,-20),rf=0.75, lf=-0.55),
 # 7 follow-through end: arm swept back low
 dict(hip=(0.22,0.26),lean=9,  tw=0.15,  R=(-15,-45), L=(-20,0),  rf=0.75, lf=-0.55),
 # 8 recover
 dict(hip=(0.0,0.15), lean=0,  tw=0.0,   R=(25,70),   L=(15,40),  rf=0.40, lf=-0.45),
]
def d(a,b): return math.hypot(a[0]-b[0],a[1]-b[1])
def vec(ang,l): r=math.radians(ang); return (math.sin(r)*l, math.cos(r)*l)
def rot(p,c,deg):
    r=math.radians(deg); x,y=p[0]-c[0],p[1]-c[1]
    # positive lean tips the upper body forward (+x) : rotate clockwise in screen coords
    return (c[0]+x*math.cos(r)-y*math.sin(r)*-1*-1 if False else c[0]+x*math.cos(r)+(-y)*math.sin(r)*-1*-1, 0)
def lean(p,c,deg):
    # rotate p about c so that 'up' (−y) tilts toward +x by deg
    r=math.radians(deg); x,y=p[0]-c[0],p[1]-c[1]
    return (c[0]+x*math.cos(r)-y*math.sin(r), c[1]+x*math.sin(r)+y*math.cos(r))
def ik(hip,ank,a,b,fwd=1):
    D=max(min(d(hip,ank),a+b-1e-3),abs(a-b)+1e-3)
    ang=math.atan2(ank[1]-hip[1],ank[0]-hip[0])
    cosA=(a*a+D*D-b*b)/(2*a*D); A=math.acos(max(-1,min(1,cosA)))
    k=ang - fwd*A   # knee bends forward (+x) for an east-facing body
    return (hip[0]+a*math.cos(k), hip[1]+a*math.sin(k))
def build(est,W,H):
    P={k['label']:(k['x']*W,k['y']*H) for k in est}; Z={k['label']:k['z_index'] for k in est}
    hm=((P['RIGHT HIP'][0]+P['LEFT HIP'][0])/2,(P['RIGHT HIP'][1]+P['LEFT HIP'][1])/2)
    T=d(P['NECK'],hm)
    ua_r=max(d(P['RIGHT SHOULDER'],P['RIGHT ELBOW']),0.35*T); fa_r=max(d(P['RIGHT ELBOW'],P['RIGHT ARM']),0.35*T)
    ua_l=max(d(P['LEFT SHOULDER'],P['LEFT ELBOW']),0.35*T); fa_l=max(d(P['LEFT ELBOW'],P['LEFT ARM']),0.35*T)
    th_r=d(P['RIGHT HIP'],P['RIGHT KNEE']); sh_r=d(P['RIGHT KNEE'],P['RIGHT LEG'])
    th_l=d(P['LEFT HIP'],P['LEFT KNEE']); sh_l=d(P['LEFT KNEE'],P['LEFT LEG'])
    gy=max(P['RIGHT LEG'][1],P['LEFT LEG'][1]); ax=(P['RIGHT LEG'][0]+P['LEFT LEG'][0])/2
    frames=[]
    for f in SCRIPT:
        dx,dy=f['hip'][0]*T,f['hip'][1]*T
        Q={}
        nhm=(hm[0]+dx,hm[1]+dy)
        for h in ['RIGHT HIP','LEFT HIP']: Q[h]=(P[h][0]+dx,P[h][1]+dy)
        upper=['NECK','NOSE','RIGHT EYE','LEFT EYE','RIGHT EAR','LEFT EAR','RIGHT SHOULDER','LEFT SHOULDER']
        neck=lean((P['NECK'][0]+dx,P['NECK'][1]+dy),nhm,f['lean'])
        ndx,ndy=neck[0]-P['NECK'][0],neck[1]-P['NECK'][1]
        for k in ['NOSE','RIGHT EYE','LEFT EYE','RIGHT EAR','LEFT EAR']:  # head translates, does not tip
            Q[k]=(P[k][0]+ndx,P[k][1]+ndy)
        Q['NECK']=neck
        for k,sgn in [('RIGHT SHOULDER',1),('LEFT SHOULDER',-0.5)]:
            s=lean((P[k][0]+dx,P[k][1]+dy),nhm,f['lean']); Q[k]=(s[0]+sgn*f['tw']*T,s[1])
        for side,ua,fa,key in [('RIGHT',ua_r,fa_r,'R'),('LEFT',ua_l,fa_l,'L')]:
            a1,a2=f[key]; sh=Q[side+' SHOULDER']
            v=vec(a1,ua); el=(sh[0]+v[0],sh[1]+v[1]); v=vec(a2,fa); wr=(el[0]+v[0],el[1]+v[1])
            Q[side+' ELBOW']=el; Q[side+' ARM']=wr
        for side,th,sh,key in [('RIGHT',th_r,sh_r,'rf'),('LEFT',th_l,sh_l,'lf')]:
            ank=(ax+f[key]*T, gy if side=='RIGHT' else gy-0.0)
            Q[side+' LEG']=ank; Q[side+' KNEE']=ik(Q[side+' HIP'],ank,th,sh)
        frames.append([{"label":l,"x":round(Q[l][0]/W,4),"y":round(Q[l][1]/H,4),"z_index":Z[l]} for l in LABELS])
    return frames,T
if __name__=='__main__':
    est=json.load(open(sys.argv[1])); W=H=int(sys.argv[2])
    fr,T=build(est,W,H); json.dump(fr,open(sys.argv[3],'w')); print('T px',round(T,2))
