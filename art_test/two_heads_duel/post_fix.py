"""Post fixes on quantised strips: (1) skeleton team colour c83c3c->ff4433, 8c2828->c83c3c (tunic/sash becomes team red);
(2) inner 1px outline: opaque pixels 4-touching transparency become 1e1c24 (outline pixels already 1e1c24 untouched)."""
import numpy as np, sys
from PIL import Image
def recolor(a,m):
    rgb=a[...,:3]; out=a.copy()
    for s,d in m.items():
        s=tuple(int(s[i:i+2],16) for i in (0,2,4)); d=tuple(int(d[i:i+2],16) for i in (0,2,4))
        msk=(rgb==s).all(-1)&(a[...,3]>0); out[msk,:3]=d
    return out
def outline(a,F=96):
    op=a[...,3]>0; p=np.pad(op,1)
    b=op&~(p[:-2,1:-1]&p[2:,1:-1]&p[1:-1,:-2]&p[1:-1,2:])
    out=a.copy(); out[b,:3]=(0x1e,0x1c,0x24); return out
for src,dst,team in [('quant/hum_strip_q.png','quant/hum_strip_qo.png',False),('quant/sk_strip_q.png','quant/sk_strip_qo.png',True),
                     ('quant/hum_base_q.png','quant/hum_base_qo.png',False),('quant/sk_base_q.png','quant/sk_base_qo.png',True)]:
    a=np.array(Image.open(src).convert('RGBA'))
    if team: a=recolor(a,{'c83c3c':'ff4433','8c2828':'c83c3c'})
    a=outline(a); Image.fromarray(a).save(dst)
    n=len({tuple(x) for x in a[a[...,3]>0][:,:3]}); print(dst,n,'colours')
