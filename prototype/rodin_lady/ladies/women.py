# the queen's face sums (shape.py) on the other women: each face is laid on the queen's landmarks, all values 0 = her own face
# python3 women.py who in.npz out.npz '{"jaw":3}'
import numpy as np,json,sys
from shape import shape,sm
K=.3/1024;QO=np.array([.015+28*K,-.12,.72]);QB=[150,425,612,692,727,768,912,1030];QD=[0,10,13,10,5,7,-11,-11]
W=dict( # origin, turn of the face (degrees), eye half distance, heights b and depth (thousandths) at: forehead, eyes, nose base, lip top, mouth line, lip bottom, chin, neck
 rose_countess=dict(O=(6*K,-.12,.77),r=0,e=155,B=[180,455,650,697,727,765,878,1000],D=[149,145,140,142,133,136,125,125],hair=([560,700,800,880],[300,290,232,200]),collar=(-.1,-.075)),
 butterfly_mage=dict(O=(-.007+5*K,-.09,.79),r=0,e=122,B=[265,508,684,715,752,795,892,1010],D=[-6,-9,-3,-13,-14,-16,-29,-29]))
def axes(w):
    r=np.radians(w['r']);return np.array([[np.cos(r),np.sin(r),0],[-np.sin(r),np.cos(r),0],[0,0,1]])
def fit(who,P,**v):
    w=W[who];M=axes(w);k=155/w['e'];q=(P-np.array(w['O']))@M.T;b=512-q[:,2]/K;B=np.interp(b,w['B'],QB)
    B=np.where(b<w['B'][0],b-w['B'][0]+QB[0],np.where(b>w['B'][-1],b-w['B'][-1]+QB[-1],B));sl=(np.interp(b+4,w['B'],QB)-np.interp(b-4,w['B'],QB))/8
    off=(np.interp(b,w['B'],QD)-np.interp(b,w['B'],w['D']))/1e3;Q=np.stack([q[:,0]*k,q[:,1]-off,(512-B)*K],1)+QO
    d=shape(Q,**v)-shape(Q);
    if 'hair' in w: # hair beside the jaw and the collar under it stay where they are
        A=np.abs(q[:,0])/K;e=np.interp(b,*w['hair']);d*=(1-sm(A,e-24,e))[:,None]
        d*=np.where(b>w['B'][-2]-25,sm(q[:,1]*-1+off,*w['collar']),1)[:,None]
    d[:,0]/=k;d[:,2]/=np.maximum(sl,.5);return P+d@M
if __name__=='__main__':
    z=dict(np.load(sys.argv[2]));z['P']=fit(sys.argv[1],z['P'],**json.loads(sys.argv[4]));np.savez(sys.argv[3],**z)
