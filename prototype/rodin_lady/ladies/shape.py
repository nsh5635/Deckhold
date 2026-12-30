# the same sums as shape() of the face page (facepage/index.html); v = the values the user saved there
import numpy as np
KEYS='cheek bone jaw point chin len bridge tip nosew eye mouth lip side mid lowc phlen phdep phout upt lot upo loo corner mw fold nup nlen under fore'.split()
sm=lambda v,a,b:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
def shape(P,**v):
    v={**dict.fromkeys(KEYS,0),**v};K=.3/1024;cx=.015+28*K;g=lambda x,r:np.exp(-(x/r)**2);x,y,z=P.T
    a=(x-.015)/K-28;b=512-(z-.72)/K;dp=-(y+.12);A=abs(a);s=np.sign(a);fr=sm(dp,-.085,-.045);G=lambda X,Y,rx,ry:g(A-X,rx)*g(b-Y,ry)*fr
    ck,bk,kc=.34+v['cheek']*.06,.34+v['bone']*.07,1+v['jaw']*.13;kb,kl,kn,kt=.0012-v['chin']*.0006,.0028+v['len']*.0009,.0024-v['bridge']*.0006,-v['tip']*.0006
    bone,ap,low=G(222,556,76,62),G(168,594,78,66),G(205,665,62,58);jw=sm(dp,-.115,-.08)*(1-sm(A,262,300))*(b<=930);f=sm(dp,-.02,.004)
    X=x+s*(bk*.005*bone+ck*.003*ap);Y=y-(bk*.0065*bone+ck*(.0095*ap+.003*low))
    X=X-(x-cx)*(kc*np.interp(b,[590,650,700,760,830,900],[0,.016,.042,.066,.084,.092])+v['point']*.022*np.interp(b,[740,800,860,900],[0,.25,.8,1]))*jw
    Y=Y+kb*g(a,90)*g(b-868,52)*jw;Z=z-kl*sm(b,790,890)*g(a,110)*jw
    Y=Y+kn*g(a,62)*np.interp(b,[385,440,500,560,600,625],[0,.6,1,.85,.6,0])*f+kt*g(a,58)*g(b-585,34)*f;X=X+(x-cx)*v['nosew']*.022*g(a,72)*g(b-590,42)*f
    e=v['eye']*.014*g(A-155,92)*g(b-425,58)*fr;X=X+e*(A-155)*s*K;Z=Z-e*(b-425)*K
    m=v['mouth']*.02*g(a,150)*g(b-728,58)*fr;X=X+m*a*K;Z=Z-m*(b-728)*K;Y=Y-v['lip']*.00035*g(a,85)*(g(b-708,14)+1.15*g(b-748,17))*fr
    I=lambda X_,Y_:np.interp(b,X_,Y_);X=X+s*v['side']*.00055*g(A-232,52)*g(b-545,62)*fr;d=v['mid']*g(A-196,52)*g(b-622,44)*fr;Y=Y-d*.0007;X=X+s*d*.0003;d=v['lowc']*g(A-178,66)*g(b-705,52)*sm(dp,-.1,-.05);Y=Y-d*.0006;X=X+s*d*.00045
    Y=Y-v['fold']*.0006*g(A-104,34)*g(b-598,56)*fr
    Y=Y-v['fore']*.00045*g(a,150)*g(b-265,85)*fr;Z=Z+v['nup']*.00055*g(a,60)*g(b-592,42)*sm(dp,.008,.03)-v['nlen']*.0006*g(a,75)*I([470,585,615,690],[0,1,1,0])*sm(dp,-.012,.008)
    be=np.interp(A,[0,60,120,180,240],[912,895,840,780,735]);Z=Z+v['under']*.0011*g(a,200)*sm(-dp,.03,.07)*(1-sm(-dp,.13,.17))*sm(b,be-45,be+5)*(1-sm(b,be+45,be+110))
    Z=Z-v['phlen']*.0005*I([628,690,775,850],[0,1,1,0])*g(a,190)*fr
    Y=Y+v['phdep']*(.00028*g(a,15)-.00012*(g(a-26,12)+g(a+26,12)))*I([622,642,680,696],[0,1,1,0])*fr-v['phout']*.00045*g(a,95)*I([612,645,690,715],[0,1,1,0])*fr
    l=g(a,92);Z=Z+v['upt']*.00045*l*I([640,692,727],[0,1,0])*fr-v['lot']*.0005*l*I([727,768,815],[0,1,0])*fr;Y=Y-(v['upo']*.00045*I([672,700,722,732],[0,1,1,0])+v['loo']*.00045*I([722,734,765,790],[0,1,1,0]))*g(a,88)*fr
    Z=Z+v['corner']*.00045*g(A-104,36)*g(b-727,34)*fr;X=X+v['mw']*.022*a*K*g(a,150)*g(b-728,46)*fr
    k=(b<150)|(b>1030)|(dp<-.2);return np.where(k[:,None],P,np.stack([X,Y,Z],1))
