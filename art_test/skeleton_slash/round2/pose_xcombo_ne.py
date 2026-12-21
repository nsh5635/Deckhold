"""X-shaped two-cut combo, north-east (3/4 back) view, 12 frames, custom rig with sword joints.
Blade is driven explicitly: per frame the near (right) wrist W and the sword tip T, both relative to the
right shoulder in screen px (y down). Blade length in 2D varies on purpose = foreshortening when the blade
points forward (up-screen / into the picture) at the contact frames.
Stroke 1: tip from high on the sword-arm side (upper right) down to low on the opposite side (lower left).
Stroke 2: tip from high on the opposite side (upper left) down to low on the sword-arm side (lower right).
The two tip paths cross in front of the character = X."""
import json, math
S=96
E=json.load(open('skel/est_rig_ne.json')); RIG=E['rig']
P={k['label']:(k['x']*S,k['y']*S) for k in E['frame']}; Z={k['label']:k['z_index'] for k in E['frame']}
def d(a,b): return math.hypot(a[0]-b[0],a[1]-b[1])
def add(a,b): return (a[0]+b[0],a[1]+b[1])
def sub(a,b): return (a[0]-b[0],a[1]-b[1])
def ik(a,t,l1,l2,pick):
    D=max(min(d(a,t),l1+l2-1e-3),abs(l1-l2)+1e-3)
    ang=math.atan2(t[1]-a[1],t[0]-a[0]); A=math.acos(max(-1,min(1,(l1*l1+D*D-l2*l2)/(2*l1*D))))
    c=[(a[0]+l1*math.cos(ang+s*A), a[1]+l1*math.sin(ang+s*A)) for s in (1,-1)]
    key={'right':lambda p:p[0],'left':lambda p:-p[0],'low':lambda p:p[1],'high':lambda p:-p[1]}[pick]
    return max(c,key=key)
L=lambda a,b:d(P[a],P[b])
UA,FA=L('right_shoulder','right_elbow'),L('right_elbow','right_wrist')
UAl,FAl=L('left_shoulder','left_elbow'),L('left_elbow','left_wrist')
TH,SH=L('right_hip','right_knee'),L('right_knee','right_ankle'); THl,SHl=L('left_hip','left_knee'),L('left_knee','left_ankle')
# name, hip(dx,dy), upper-body shift (dx,dy), right-shoulder twist, left-shoulder twist, W, T, elbow pick,
#       left wrist rel left shoulder, left elbow pick, right ankle shift, left ankle shift
F=[
 ('0 준비',    (0,0.5),  (0,0.5),   (0,0),    (0,0),    (1,11.5), (19,11.5),'right',(-3.4,11.5),'left',(0,0),(0,0)),
 ('1 감기1',   (-0.5,1), (-0.5,1),  (1.5,1),  (1,-0.5), (6,-10),  (18,-30),'right', (-5,-4),   'left',(0,0),(0,0)),
 ('2 휘두름1', (0.5,1),  (0.5,0),   (0.5,0),  (0,0),    (5,-6),   (12,-17),'low',   (-4,3),    'left',(1,-0.5),(0,0)),
 ('3 타격1',   (1.5,0.5),(1.5,-1.5),(-0.5,-1),(-0.5,1), (4,-3),   (9,-10), 'low',   (-5,9),    'left',(2,-1.5),(0,0)),
 ('4 지나감1', (1.5,0.5),(1,-1),    (-1.5,-1),(0,1),    (-3,4),   (-15,18),'high',  (-6,8),    'left',(2,-1.5),(0,0)),
 ('5 되감기',  (1,0.5),  (0.5,-0.5),(-2,-1),  (1,0.5),  (-6,-10), (-14,-29),'high', (-4,10),   'left',(2,-1.5),(0,0)),
 ('6 휘두름2', (1.5,0.5),(1,-1),    (-1,-0.5),(0.5,0.5),(-2,-6),  (-7,-16),'high',  (-5,8),    'left',(2,-1.5),(0,0)),
 ('7 타격2',   (2.5,0),  (2.5,-2),  (0.5,-1), (-0.5,1), (4,-3),   (6,-11), 'low',   (-5,9),    'left',(3.5,-2.5),(0.5,-0.5)),
 ('8 지나감2', (2.5,0.5),(2,-1),    (1.5,0),  (-0.5,0.5),(6,4),   (19,18), 'right', (-4,6),    'left',(3.5,-2.5),(0.5,-0.5)),
 ('9 정리',    (2,0.5),  (1.5,0),   (0.5,0),  (0,0),    (4,8),    (17,14), 'right', (-3.5,9),  'left',(3.5,-2.5),(1,-0.5)),
 ('10 정리',   (1.5,0.5),(1,0.5),   (0,0),    (0,0),    (2,10),   (19,12), 'right', (-3.4,11), 'left',(3.5,-2.5),(1.5,-1)),
 ('11 준비',   (1.5,0.5),(1.5,0.5), (0,0),    (0,0),    (1,11.5), (19,11.5),'right',(-3.4,11.5),'left',(3.5,-2.5),(1.5,-1)),
]
CONTACTS=[3,7]
def build():
    out=[]; tips=[]
    for name,hp,ub,rtw,ltw,W,T,epick,lw,lpick,ra,la in F:
        Q={}
        for k in ['pelvis','left_hip','right_hip']: Q[k]=add(P[k],hp)
        Q['chest']=add(P['chest'],(hp[0]+ub[0]*0.5,hp[1]+ub[1]*0.5))
        for k in ['neck','head','head_top','shield_top','shield_bottom']: Q[k]=add(P[k],add(hp,ub))   # head level, translates
        Q['right_shoulder']=add(P['right_shoulder'],add(add(hp,ub),rtw))
        Q['left_shoulder']=add(P['left_shoulder'],add(add(hp,ub),ltw))
        s=Q['right_shoulder']; w=add(s,W); t=add(s,T)
        Q['right_wrist']=w; Q['right_elbow']=ik(s,w,UA,FA,epick)
        v=sub(t,w); n=math.hypot(*v); u=(v[0]/n,v[1]/n)
        Q['sword_hilt']=add(w,(u[0]*min(3,n*0.2),u[1]*min(3,n*0.2)))
        Q['sword_tip']=t; Q['sword_mid']=((Q['sword_hilt'][0]+t[0])/2,(Q['sword_hilt'][1]+t[1])/2)
        ls=Q['left_shoulder']; lwp=add(ls,lw); Q['left_wrist']=lwp; Q['left_elbow']=ik(ls,lwp,UAl,FAl,lpick)
        for side,sh,th,shn in [('right',ra,TH,SH),('left',la,THl,SHl)]:
            a=add(P[side+'_ankle'],sh); Q[side+'_ankle']=a
            Q[side+'_knee']=ik(Q[side+'_hip'],a,th,shn,'right')
            Q[side+'_foot']=add(a,sub(P[side+'_foot'],P[side+'_ankle']))
        if d(s,w)>UA+FA+0.3: print('  ! reach',name,round(d(s,w),1),'>',round(UA+FA,1))
        out.append([{"label":j['name'],"x":round(Q[j['name']][0]/S,4),"y":round(Q[j['name']][1]/S,4),"z_index":Z[j['name']]} for j in RIG])
        tips.append(t)
    return out,tips
if __name__=='__main__':
    fr,tips=build(); json.dump(fr,open('skel/pose_xcombo_ne.json','w'))
    for (n,*_),t in zip(F,tips): print(n,[round(v,1) for v in t])
