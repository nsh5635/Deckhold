import cv2,numpy as np,sys;sys.path.insert(0,'/tmp/wide');from wide import S,rd,W,H,D
U='/mnt/user-data/uploads/AI게임개발팀/덱홀드_GPT여자캐릭터_12-29/rodin/'
f,r=S['butterfly'];c=rd(f)[r[0]:r[1]];w=round(704*H/(r[1]-r[0]));c=cv2.resize(c,(w,H),interpolation=cv2.INTER_CUBIC);x0=(W-w)//2;o=np.zeros((H,W,3),'f4');o[:,x0:x0+w]=c;o[:,:x0]=c[:,:1];o[:,x0+w:]=c[:,-1:]
k=cv2.imdecode(np.fromfile(U+'wide_butterfly_00002_.png',np.uint8),1);sh=66;L=x0+8;R=x0+w-8
xs=np.arange(W,dtype='f4');mx=xs.copy();a=xs<L+sh;mx[a]=xs[a]*(L-4)/(L+sh);b=xs>R-sh;mx[b]=W-1-(W-1-xs[b])*(W-1-R-4)/(W-1-R+sh)
k=cv2.remap(k,np.tile(mx,(H,1)),np.tile(np.arange(H,dtype='f4')[:,None],(1,W)),cv2.INTER_CUBIC).astype('f4')
t=np.clip(np.minimum(xs-(L+2),(R-2)-xs)/58,0,1);A=(t*t*(3-2*t))[None,:,None]
out=(o*A+k*(1-A)).clip(0,255).astype('u1');cv2.imwrite('/tmp/wide/butterfly_final.png',out);cv2.imencode('.png',out)[1].tofile(D+'Rodin_두여자/wide/butterfly_final.png')
