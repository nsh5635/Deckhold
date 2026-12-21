"""Chibi init: old frame -> head (top 15/48 of the figure) scaled to 22 px, body to 27 px, overlap 1 px -> 48 px tall,
on a 96 canvas with feet at y=82; then team paint (belt -> red sash, shield centre -> red emblem). work/init_<f>.png"""
import numpy as np
from PIL import Image
from mk_init import frame, SRC
RED, RED_D = (0xff,0x44,0x33,255), (0xb4,0x14,0x4a,255)
def hard(im):
    a=np.array(im); a[...,3]=np.where(a[...,3]>=128,255,0); a[a[...,3]==0]=0; return Image.fromarray(a)
def chibi(f, head_frac=15/48, HH=22, BH=27):
    H=f.height; cut=round(H*head_frac)
    head=f.crop((0,0,f.width,cut)); body=f.crop((0,cut,f.width,H))
    hb=head.getbbox(); head=head.crop(hb)
    sh=HH/head.height; head=hard(head.resize((round(head.width*sh),HH),Image.BOX))
    sb=BH/body.height; body=hard(body.resize((round(body.width*sb),BH),Image.BOX))
    hcx=(hb[0]+hb[2])/2*sb   # head centre in body coords
    return head, body, hcx
def build(f, cx, foot=82):
    head, body, hcx = chibi(f)
    c=Image.new('RGBA',(96,96),(0,0,0,0))
    bx=cx-body.width//2; by=foot-body.height
    c.alpha_composite(body,(bx,by))
    c.alpha_composite(head,(round(bx+hcx-head.width/2), by-head.height+1))
    return c
if __name__=='__main__':
    for name,strip,cx in [('sw','walk_s',50),('ne','walk_ne',46)]:
        build(frame(SRC+strip+'.png',176,0),cx).save(f'work/chibi_{name}.png')
