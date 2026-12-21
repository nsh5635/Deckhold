"""Pre-paint team red on the chibi init: belt rows -> red sash (ff4433, bottom row b4144a); SW shield centre -> red emblem."""
import numpy as np, colorsys
from PIL import Image
R=(0xff,0x44,0x33); RD=(0xb4,0x14,0x4a)
CFG={'sw':dict(rows=(65,66,67),xr=(43,59),emb=(66,64)), 'ne':dict(rows=(65,66,67),xr=(31,47),emb=None)}
for n,c in CFG.items():
    a=np.array(Image.open(f'work/chibi_{n}.png'))
    for y in c['rows']:
        for x in range(*c['xr']):
            r,g,b,al=a[y,x]
            if al and colorsys.rgb_to_hls(r/255,g/255,b/255)[1]>=0.2:
                a[y,x,:3]=RD if y==c['rows'][-1] else R
    if c['emb']:
        ex,ey=c['emb']
        for dx,dy in [(0,-1),(-1,0),(0,0),(1,0),(0,1),(-1,-1),(1,-1)]:
            a[ey+dy,ex+dx,:3]=R
        for dx in (-1,0,1): a[ey+2,ex+dx,:3]=RD if dx==0 else a[ey+2,ex+dx,:3]
        a[ey+1,ex-1,:3]=RD; a[ey+1,ex+1,:3]=RD
    Image.fromarray(a).save(f'work/init_{n}.png')
