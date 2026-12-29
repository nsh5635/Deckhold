"""makes woman.npz from MakeHuman's CC0 base mesh, targets and weights"""
import json,glob,os,re,numpy as np
D='/tmp/mh/x/makehuman/data/';V=[];T=[];F=[];FT=[];G=[];names=[];g=None
for l in open(D+'3dobjs/base.obj'):
    p=l.split()
    if not p:continue
    if p[0]=='v':V.append([float(q) for q in p[1:4]])
    elif p[0]=='vt':T.append([float(q) for q in p[1:3]])
    elif p[0]=='g':
        if p[1] not in names:names.append(p[1])
        g=names.index(p[1])
    elif p[0]=='f':
        q=[a.split('/') for a in p[1:]];q=q+[q[-1]]*(4-len(q));F.append([int(a[0])-1 for a in q]);FT.append([int(a[1])-1 for a in q]);G.append(g)
V=np.array(V);F=np.array(F);FT=np.array(FT);G=np.array(G);print(V.shape,F.shape,len(names))
def target(f):
    r=[l.split() for l in open(f) if l.strip() and l[0]!='#'];return np.array([int(a[0]) for a in r],dtype=int),np.array([[float(q) for q in a[1:4]] for a in r]).reshape(-1,3)
M=D+'targets/macrodetails/'
def add(f,w):
    i,d=target(f);V[i]+=d*w
add(M+'asian-female-young.target',1);add(M+'universal-female-young-averagemuscle-averageweight.target',.5);add(M+'universal-female-young-averagemuscle-minweight.target',.5)
for w in('averageweight','minweight'):add(M+f'proportions/female-young-averagemuscle-{w}-idealproportions.target',.4)
keep=[i for i,n in enumerate(names) if n in('body','helper-l-eye','helper-r-eye','helper-l-eyelashes-1','helper-l-eyelashes-2','helper-r-eyelashes-1','helper-r-eyelashes-2','helper-hair','helper-skirt','helper-tights')]
S=json.load(open(D+'rigs/default.mhskel'));J=S['joints'];W0=json.load(open(D+'rigs/default_weights.mhw'))['weights'];B=S['bones']
def ours(b):
    s={'.L':'L','.R':'R'}.get(b[-2:],'');n=b[:-2] if s else b
    m=re.match(r'finger(\d)-(\d)',n)
    if m:return f'fing{m[1]}{m[2]}{s}'
    for k,v in(('metacarpal','hand'),('wrist','hand'),('lowerarm','fore'),('upperarm','arm'),('shoulder','clav'),('clavicle','clav'),('upperleg','leg'),('lowerleg','shin'),('foot','foot'),('toe','toe')):
        if n.startswith(k):return v+s
    if n.startswith('pelvis') or n in('root','spine05'):return 'pelvis'
    if n in('spine04','spine03'):return 'spine'
    if n in('spine02','spine01','breast'):return 'chest'
    if n.startswith('neck'):return 'neck'
    return 'head'
bones=['pelvis','spine','chest','neck','head']+[b+s for s in 'LR' for b in(['clav','arm','fore','hand','leg','shin','foot','toe']+[f'fing{i}{j}' for i in range(1,6) for j in(1,2,3)])]
W=np.zeros((len(V),len(bones)),np.float32)
for b,l in W0.items():
    j=bones.index(ours(b))
    for i,w in l:
        if i<len(V):W[i,j]+=w
W/=np.maximum(W.sum(1,keepdims=True),1e-9)
# heads of the bones as means of vertices
H={'pelvis':'spine05','spine':'spine04','chest':'spine02','neck':'neck01','head':'head'}
for s in 'LR':
    H|={'clav'+s:'clavicle.'+s,'arm'+s:'upperarm01.'+s,'fore'+s:'lowerarm01.'+s,'hand'+s:'wrist.'+s,'leg'+s:'upperleg01.'+s,'shin'+s:'lowerleg01.'+s,'foot'+s:'foot.'+s,'toe'+s:'toe2-1.'+s}
    for i in range(1,6):
        for j in(1,2,3):H[f'fing{i}{j}{s}']=f'finger{i}-{j}.{s}'
jv={b:J[B[n]['head']] for b,n in H.items()};jv|={'tipL':J[B['finger3-3.L']['tail']],'tipR':J[B['finger3-3.R']['tail']],'top':J[B['head']['tail']]}
ms={}
for d in('head','forehead','eyebrows','eyes','nose','mouth','cheek','chin','ears','neck','armslegs'):
    for f in sorted(glob.glob(D+f'targets/{d}/*.target')):
        n=os.path.basename(f)[:-7]
        if d=='armslegs' and not re.search('hand|foot-scale-(in|de)cr|legs-height|arm-fat',n):continue
        ms[n]=target(f)
for f in glob.glob(D+'targets/expression/units/asian/*.target'):ms['x-'+os.path.basename(f)[:-7]]=target(f)
for n in('female-young-averagemuscle-averageweight-maxheight',):ms['taller']=target(M+f'height/{n}.target')
# keep only wanted faces, but all vertices (joints need theirs); z up, looking to -y, soles 0, one high
R=lambda a:np.c_[a[:,0],-a[:,2],a[:,1]]
k=np.isin(G,keep);used=np.unique(F[G==names.index('body')]);lo=V[used,1].min();h=V[used,1].max()-lo;V[:,1]-=lo;V/=h
out=dict(v=R(V).astype('f4'),f=F[k],ft=FT[k],g=np.array([keep.index(x) for x in G[k]]),gn=np.array([names[i] for i in keep]),t=np.array(T,'f4'),w=W,bones=np.array(bones),jn=np.array(list(jv)),jv=np.array([x+[-1]*(8-len(x)) for x in jv.values()]))
out['mn']=np.array(list(ms));out['mi']=np.concatenate([a for a,_ in ms.values()]).astype('i4');out['md']=(R(np.concatenate([d for _,d in ms.values()]))/h).astype('f4');out['mk']=np.cumsum([0]+[len(a) for a,_ in ms.values()])
np.savez_compressed('woman.npz',**out);print(len(ms),os.path.getsize('woman.npz')/1e6,(G==names.index('body')).sum())
