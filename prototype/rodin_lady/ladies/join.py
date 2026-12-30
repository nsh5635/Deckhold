import cv2,numpy as np,sys;sys.path.insert(0,'/tmp/wide');from wide import S,rd,W,H,D
U='/mnt/user-data/uploads/AI게임개발팀/덱홀드_GPT여자캐릭터_12-29/rodin/'
P=dict(petal=2,rose=1,butterfly=2);rows=[]
def al(o,k,x0,w): # line the new picture up with the old, translation+scale
    g=lambda a:cv2.cvtColor(a,6).astype('f4')/255;m=np.eye(2,3,dtype='f4');mk=np.zeros((H,W),np.uint8);mk[:,x0+60:x0+w-60]=1
    try:_,m=cv2.findTransformECC(g(o),g(k),m,cv2.MOTION_AFFINE,(3,150,1e-5),mk,5)
    except cv2.error as e:print('no ecc')
    return cv2.warpAffine(k,m,(W,H),flags=cv2.INTER_CUBIC+cv2.WARP_INVERSE_MAP,borderMode=cv2.BORDER_REFLECT),m
for n,i in P.items():
    f,r=S[n];c=rd(f)[r[0]:r[1]];w=round(704*H/(r[1]-r[0]));c=cv2.resize(c,(w,H),interpolation=cv2.INTER_CUBIC);x0=(W-w)//2;o=np.zeros((H,W,3),np.uint8);o[:,x0:x0+w]=c
    k,m=al(o,cv2.imdecode(np.fromfile(U+f'wide_{n}_0000{i}_.png',np.uint8),1),x0,w);print(n,m.round(3).tolist())
    # colour of the sides follows the original near the seam
    a=np.zeros((H,W),'f4');a[:,x0+18:x0+w-18]=1;d=cv2.distanceTransform((a>0).astype('u1'),cv2.DIST_L2,5);A=np.clip(d/95,0,1);A=(A*A*(3-2*A))[...,None]
    A[:, x0+w//2-250:x0+w//2+250]=1
    lo=lambda q,wt:cv2.GaussianBlur(q*wt,(0,0),45)/np.maximum(cv2.GaussianBlur(wt,(0,0),45),1e-3)
    wt=np.repeat(a[...,None],3,2);k=k.astype('f4');g=np.clip(lo(o.astype('f4'),wt)-lo(k,wt),-40,40);near=np.clip(cv2.GaussianBlur(a,(0,0),60)*1.6,0,1)[...,None];k=np.clip(k+g*near,0,255)
    out=(o*A+k*(1-A)).clip(0,255).astype('u1');cv2.imwrite(f'/tmp/wide/{n}_final.png',out);cv2.imencode('.png',out)[1].tofile(D+f'Rodin_두여자/wide/{n}_final.png');rows.append(cv2.resize(out,(912,612)))
s=cv2.imread('/tmp/wide/storm.png');cv2.imwrite('/tmp/wide/storm_final.png',s);cv2.imwrite('/tmp/wide/fin.jpg',np.vstack([np.hstack([cv2.resize(s,(912,612)),rows[0]]),np.hstack(rows[1:])]))
