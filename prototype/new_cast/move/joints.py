"""python3 joints.py out.jpg name... : finds the joints of a figure that stands with its arms a little off, and draws them for checking.
Writes auto.json: for each name the entry dress.py needs (joints, the line between arm and body)."""
import bpy,sys,json,os,numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as N
HAND=json.load(open('/tmp/rig/fix.json')) if os.path.exists('/tmp/rig/fix.json') else {}
def load(n):
    bpy.ops.wm.open_mainfile(filepath=f'/tmp/low/{n}_low.blend'); me=[o for o in bpy.data.objects if o.type=='MESH'][0]; me.data.transform(me.matrix_world); d=me.data; d.calc_loop_triangles()
    return np.array([v.co for v in d.vertices]),np.array([t.vertices for t in d.loop_triangles])
Q=.004
def solve(n):
    co,F=load(n); fx=HAND.get(n,{}); lo,hi=co.min(0),co.max(0); r=np.random.default_rng(0); T=co[F]; m=np.maximum(2,(np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)/2/Q**2*4).astype(int)); i=np.repeat(np.arange(len(T)),m); a,b=r.random((2,len(i))); f=a+b>1; a[f],b[f]=1-a[f],1-b[f]
    p=T[i,0]+(T[i,1]-T[i,0])*a[:,None]+(T[i,2]-T[i,0])*b[:,None]; W=int(1.6/Q); g=np.zeros((W,W),bool); X=lambda x:((np.asarray(x)+.8)/Q).astype(int); g[X(p[:,2]),X(p[:,0])]=1; g=N.binary_closing(g,iterations=1); un=lambda c:c*Q-.8+Q/2
    H=hi[2]-lo[2]; out=dict(floor=float(lo[2])); mid=float(np.median(un(np.where(g[X(lo[2]+.60*H):X(lo[2]+.7*H)])[1])))
    def depth(x,z,w=.02): s=p[(abs(p[:,0]-x)<w)&(abs(p[:,2]-z)<.012)]; return float((s[:,1].min()+s[:,1].max())/2) if len(s) else 0.
    info={}
    for c,s in(('L',1),('R',-1)):
        rows={}
        for k in range(X(lo[2]),X(hi[2])):
            l,q=N.label(g[k]); 
            if not q: continue
            runs=[(un(np.where(l==j)[0][0]),un(np.where(l==j)[0][-1])) for j in range(1,q+1)]; runs=[tuple(sorted((s*(u-mid),s*(v-mid)))) for u,v in runs]; runs.sort(); rows[round(un(k),4)]=runs
        # the arm: outermost run, apart from the one that holds the middle, between .28 and .85 of the height
        zs=[z for z in rows if lo[2]+.25*H<z<lo[2]+.86*H]; arm={}
        for z in zs:
            u=[q for q in rows[z] if q[0]>.07*H and q[0]>fx.get('body',lambda z:0)(z)]
            while len(u)>1 and u[-1][0]-u[0][1]>.035*H: u=u[1:]
            if u and rows[z][0][0]<u[0][0]: arm[z]=(u[0][0],u[-1][1],max(q[1] for q in rows[z] if q[1]<u[0][0]))
        zz=sorted(arm); best=[]; cur=[]
        for z in zz:
            if cur and z-cur[-1]>Q*3: best=max(best,cur,key=len); cur=[]
            cur.append(z)
        if 'pts' in fx: arm={float(z):(x,x+.05,x-.02) for z,x in fx['gaps'] if x<2}; cur=[]; best=sorted(arm)
        best=max(best,cur,key=len); tip,pit=best[0],best[-1]; tip=fx.get('tip'+c,tip); pit=fx.get('pit',fx.get('pit'+c,pit)); ce=lambda z:(lambda v:(v[0]+v[1])/2)(arm[min(best,key=lambda q:abs(q-z))])
        sz=fx.get('sh',pit+fx.get('up',.10)*H); ax=arm[min(best,key=lambda q:abs(q-pit))]; sx=fx.get('shx',max(.1*H,min(.17*H,ax[0]-.004*H))); A=np.array([sx,sz]); line=[A]+[np.array([ce(z),z]) for z in np.arange(pit-.02*H,tip,-.01)]+[np.array([ce(tip+.004),tip])]
        d=np.r_[0,np.cumsum([np.linalg.norm(line[j+1]-line[j]) for j in range(len(line)-1)])]; at=lambda t:np.array([np.interp(t*d[-1],d,[q[j] for q in line]) for j in(0,1)])
        for k,t in(('sh',0),('el',fx.get('el',.44)),('wr',fx.get('wr',.76)),('tip',.985)): x,z=at(t); x=mid+s*x; out[k+c]=[float(x),depth(x,z),float(z)]
        g_=[(z,(arm[z][0]+arm[z][2])/2) for z in best]; out['gap'+c]=[(round(float(z),3),round(float(s*mid+x if s>0 else x-mid),3)) for z,x in g_[::-1][::6]]+[(round(float(tip)-.012,3),round(float(g_[0][1]+s*mid),3)),(round(float(tip)-.013,3),9)]; info[c]=(tip,pit,d[-1])
        fz=lo[2]+.07*H; u=[q for q in rows[min(rows,key=lambda q:abs(q-fz))] if q[1]>.02]; fo=u[0]; ax_=fx.get('an',max(.035*H,(max(fo[0],.0)+fo[1])/2)); az=lo[2]+.06*H; hz=fx.get('hipz',lo[2]+.5*H); hx=fx.get('hipx',min(ax_,.062*H)); kz=lo[2]+fx.get('kn',.275)*H
        for k,x,z in(('an',ax_,az),('kn',hx+(ax_-hx)*.55,kz),('hip',hx,hz)): x=mid+s*x; out[k+c]=[float(x),depth(x,z,.03),float(z)]
        q=p[(abs(p[:,0]-(mid+s*ax_))<.06*H)&(p[:,2]<lo[2]+.03*H)]; y0,y1=q[:,1].min(),q[:,1].max(); out['toe'+c]=[float(mid+s*ax_*1.05),float(y0+(y1-y0)*.3),float(lo[2]+.02*H)]; out['an'+c][1]=float(y0+(y1-y0)*.74)
        out['hip'+c][1]=out['hip'+c][1]*.5; out['kn'+c][1]=min(out['kn'+c][1],(out['hip'+c][1]+out['an'+c][1])/2-.004)
    for c,s in(('L',1),('R',-1)):
        if 'pts' in fx:
            for k,(x,y,z) in fx['pts'].items(): out[k+c]=[mid+s*x,y,z]
            out['gap'+c]=[tuple(q) for q in fx['gaps']]
    if 'same' in fx:
        for k in('sh','el','wr','tip'): out[k+'R']=[2*mid-out[k+'L'][0],*out[k+'L'][1:]]
        out['gapR']=[(z,x-2*mid if x<2 else x) for z,x in out['gapL']]
    if 'back' in fx: out['back']=fx['back']
    sz=(out['shL'][2]+out['shR'][2])/2; hz=out['hipL'][2]; yb=(out['hipL'][1]+out['hipR'][1])/2; yc=(out['shL'][1]+out['shR'][1])/2; nz=fx.get('neck',sz+.035*H)
    out|=dict(pelvis=[mid,yb,hz+.025*H],spine=[mid,(yb+yc)/2,hz+(sz-hz)*.36],chest=[mid,yc,hz+(sz-hz)*.66],neck=[mid,yc,nz],head=[mid,yc-.01,nz+.045*H],top=[mid,yc-.01,float(hi[2])]); 
    return out,g,info
if __name__=='__main__':
    P='/tmp/rig/auto.json'; al=json.load(open(P)) if os.path.exists(P) else {}; names=sys.argv[2:]; S=Image.new('RGB',(480*min(5,len(names)),500*((len(names)+4)//5)),'white')
    for k,n in enumerate(names):
        try: o,g,info=solve(n)
        except Exception as e: print('NO',n,repr(e)); continue
        al[n]=o; im=Image.fromarray(np.where(g[::-1],170,255).astype(np.uint8)).convert('RGB'); s=1000/400; im=im.resize((1000,1000)); d=ImageDraw.Draw(im); xy=lambda q:((q[0]+.8)/Q*s,1000-(q[2]+.8)/Q*s)
        for ch in(['pelvis','spine','chest','neck','head','top'],*[[a+c for a in l] for c in 'LR' for l in(['sh','el','wr','tip'],['hip','kn','an','toe'])]):
            pts=[xy(o[a]) for a in ch]; d.line(pts,fill='red',width=3); [d.ellipse((x-6,y-6,x+6,y+6),fill='blue') for x,y in pts]
        for c,s_ in(('L',1),('R',-1)): d.line([xy((s_*x,0,z)) for z,x in o['gap'+c] if x<2],fill='green',width=3)
        d.text((260,170),n,fill='black'); S.paste(im.crop((260,160,740,820)).resize((480,660)).crop((0,0,480,500)) if 0 else im.crop((250,170,750,830)).resize((379,500)),(480*(k%5)+50,500*(k//5))); print(n,{a:[round(float(x),3) for x in v] for a,v in info.items()})
    json.dump(al,default=float,fp=open(P,'w')); S.save(sys.argv[1])
