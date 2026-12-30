# the same sums as shape() of the face page (facepage/index.html); v = the values the user saved there
import numpy as np
KEYS='cheek bone jaw point chin len bridge tip nosew eye mouth lip'.split()
sm=lambda v,a,b:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
def shape(P,**v):
    v={**dict.fromkeys(KEYS,0),**v};K=.3/1024;cx=.015+28*K;g=lambda x,r:np.exp(-(x/r)**2);x,y,z=P.T
    a=(x-.015)/K-28;b=512-(z-.72)/K;dp=-(y+.12);A=abs(a);s=np.sign(a);fr=sm(dp,-.085,-.045);G=lambda X,Y,rx,ry:g(A-X,rx)*g(b-Y,ry)*fr
    ck,bk,kc=.34+v['cheek']*.06,.34+v['bone']*.07,1+v['jaw']*.13;kb,kl,kn,kt=.0012-v['chin']*.0006,.0028+v['len']*.0009,.0024-v['bridge']*.0006,-v['tip']*.0006
    bone,ap,low=G(222,556,76,62),G(168,594,78,66),G(205,665,62,58);jw=sm(dp,-.115,-.08)*(1-sm(A,262,300));f=sm(dp,-.02,.004)
    X=x+s*(bk*.005*bone+ck*.003*ap);Y=y-(bk*.0065*bone+ck*(.0095*ap+.003*low))
    X=X-(x-cx)*(kc*np.interp(b,[590,650,700,760,830,900],[0,.016,.042,.066,.084,.092])+v['point']*.022*np.interp(b,[740,800,860,900],[0,.25,.8,1]))*jw
    Y=Y+kb*g(a,90)*g(b-868,52)*jw;Z=z-kl*sm(b,790,890)*g(a,110)*jw
    Y=Y+kn*g(a,62)*np.interp(b,[385,440,500,560,600,625],[0,.6,1,.85,.6,0])*f+kt*g(a,58)*g(b-585,34)*f;X=X+(x-cx)*v['nosew']*.022*g(a,72)*g(b-590,42)*f
    e=v['eye']*.014*g(A-155,92)*g(b-425,58)*fr;X=X+e*(A-155)*s*K;Z=Z-e*(b-425)*K
    m=v['mouth']*.02*g(a,150)*g(b-728,58)*fr;X=X+m*a*K;Z=Z-m*(b-728)*K;Y=Y-v['lip']*.00035*g(a,85)*(g(b-708,14)+1.15*g(b-748,17))*fr
    k=(b<300)|(b>930)|(dp<-.12);return np.where(k[:,None],P,np.stack([X,Y,Z],1))
