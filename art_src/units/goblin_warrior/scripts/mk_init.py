"""Old en_e7 sprite frame -> 48 px tall on 96 canvas (feet at y=82), alpha hard. Writes work/scaled_<name>.png (no team paint yet)."""
import sys
from PIL import Image
SRC='/home/claude/realmblitz/art/units_px/en_e7/'
def frame(path,fw,i):
    im=Image.open(path).convert('RGBA'); f=im.crop((i*fw,0,i*fw+fw,im.height)); return f.crop(f.getbbox())
def place(f,H=48,cx=48,foot=82,sz=96):
    s=H/f.height; f=f.resize((max(1,round(f.width*s)),H),Image.BOX)
    px=f.load()
    for y in range(f.height):
        for x in range(f.width):
            r,g,b,a=px[x,y]; px[x,y]=(r,g,b,255) if a>=128 else (0,0,0,0)
    c=Image.new('RGBA',(sz,sz),(0,0,0,0)); c.alpha_composite(f,(cx-f.width//2,foot-H)); return c
if __name__=='__main__':
    for name,strip,i,cx in [('sw','walk_s',0,50),('ne','walk_ne',0,46)]:
        place(frame(SRC+strip+'.png',176,i),cx=cx).save(f'work/scaled_{name}.png')
        im=Image.open(SRC+strip+'.png'); im.crop((0,0,176,176)).save(f'src/{strip}_f0.png')
