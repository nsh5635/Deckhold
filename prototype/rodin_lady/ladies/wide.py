import cv2,numpy as np
D='/mnt/project-files/여자캐릭터시안_12-29/';W,H=1216,816
S={'storm':('인간_마법사',None),'petal':('엘프_꽃잎여왕',(95,850)),'rose':('어둠_여백작',(105,860)),'butterfly':('엘프_나비마법사_오프숄더',(120,885))}
def rd(n):return cv2.imdecode(np.fromfile(D+'확정/'+n+'_세로.png',np.uint8),1)
if __name__=='__main__':
    o=[]
    for k,(n,r) in S.items():
        i=rd(n)
        if r is None:r=(75,75+int(704*H/W))
        c=i[r[0]:r[1]];s=H/(r[1]-r[0]);w=round(704*s);c=cv2.resize(c,(w,H),interpolation=cv2.INTER_CUBIC);x0=(W-w)//2
        if x0>0:
            b=cv2.copyMakeBorder(c[:,12:-12],0,0,x0+12,W-w-x0+12,cv2.BORDER_REFLECT);
        else:b=c[:,:W]
        cv2.imencode('.png',b)[1].tofile(D+f'Rodin_두여자/wide/{k}.png');cv2.imwrite(f'/tmp/wide/{k}.png',b);print(k,w,x0,b.shape);o.append(cv2.resize(b,(608,408)))
    cv2.imwrite('/tmp/wide/all.jpg',np.vstack([np.hstack(o[:2]),np.hstack(o[2:])]))
    for k in('petal','rose','butterfly'):
        n,r=S[k];c=rd(n)[r[0]:r[1]];w=round(704*H/(r[1]-r[0]));c=cv2.resize(c,(w,H),interpolation=cv2.INTER_CUBIC);x0=(W-w)//2;b=np.zeros((H,W,3),np.uint8);b[:,x0:x0+w]=c
        for a,z,src in((0,x0+14,c[:,14:44]),(x0+w-14,W,c[:,-44:-14])):
            e=cv2.GaussianBlur(cv2.resize(cv2.GaussianBlur(src,(0,0),6),(z-a,H)),(0,0),14);b[:,a:z]=e
        cv2.imencode('.png',b)[1].tofile(D+f'Rodin_두여자/wide/{k}.png');cv2.imwrite(f'/tmp/wide/{k}_s.jpg',b)
