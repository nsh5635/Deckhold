"""human warrior south-east init: old walk_se frame 0, 48 px tall, torso red -> team blue (same recipe as two_heads_duel/mk_init.py)."""
from PIL import Image
D='/home/claude/deckhold/art_test/mocap_bvh/'
def frame(path,fw,i):
    im=Image.open(path).convert('RGBA'); f=im.crop((i*fw,0,i*fw+fw,im.height)); return f.crop(f.getbbox())
def place(f,H=48,cx=48,foot=82,sz=96):
    s=H/f.height; f=f.resize((max(1,round(f.width*s)),H),Image.BOX)
    px=f.load()
    for y in range(f.height):
        for x in range(f.width):
            r,g,b,a=px[x,y]; px[x,y]=(r,g,b,255) if a>=128 else (0,0,0,0)
    c=Image.new('RGBA',(sz,sz),(0,0,0,0)); c.alpha_composite(f,(cx-f.width//2,foot-H)); return c
src=Image.open('/home/claude/realmblitz/art/units_px/fa_warrior_4/walk_se.png').convert('RGBA'); src.save(D+'work/src_hum_walk_se.png')
h=place(frame(D+'work/src_hum_walk_se.png',176,0),cx=48)
h.save(D+'work/init_hum_se_raw.png')
px=h.load(); bb=h.getbbox(); top=bb[1]
for y in range(top+int(48*0.42),top+int(48*0.80)):
    for x in range(bb[0],bb[2]):
        r,g,b,a=px[x,y]
        if a and r>110 and r>g*1.6 and r>b*1.6:
            v=max(r,g,b)/255
            px[x,y]=(0x2f,0x6b,0xff,255) if v>0.7 else (0x2a,0x2f,0xc0,255)
h.save(D+'work/init_hum_se.png')
for n in ['init_hum_se_raw','init_hum_se']:
    im=Image.open(D+f'work/{n}.png'); bg=Image.new('RGBA',im.size,(90,143,58,255)); bg.alpha_composite(im); bg.resize((384,384),Image.NEAREST).save(D+f'work/prev_{n}.png')
