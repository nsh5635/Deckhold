from PIL import Image
import colorsys
def frame(path,fw,i):
    im=Image.open(path).convert('RGBA'); f=im.crop((i*fw,0,i*fw+fw,im.height)); return f.crop(f.getbbox())
def place(f,H=48,cx=48,foot=82,sz=96):
    s=H/f.height; f=f.resize((max(1,round(f.width*s)),H),Image.BOX)
    px=f.load()
    for y in range(f.height):
        for x in range(f.width):
            r,g,b,a=px[x,y]; px[x,y]=(r,g,b,255 if a>=128 else 0) if a>=128 else (0,0,0,0)
    c=Image.new('RGBA',(sz,sz),(0,0,0,0)); c.alpha_composite(f,(cx-f.width//2,foot-H)); return c
h=place(frame('src/hum_walk_ne.png',192,0),cx=44)
# blue tunic: torso red-ish pixels below the helmet (rows below 45% of char height) -> team blue shades
px=h.load(); bb=h.getbbox(); top=bb[1]
for y in range(top+int(48*0.42),top+int(48*0.80)):
    for x in range(bb[0]+7,96):
        r,g,b,a=px[x,y]
        if a and r>110 and r>g*1.6 and r>b*1.6:
            v=max(r,g,b)/255
            px[x,y]=(0x2f,0x6b,0xff,255) if v>0.7 else (0x2a,0x2f,0xc0,255)
h.save('work/init_hum_ne.png')
s=place(frame('src/sk_walk_se_mirror.png',176,5),cx=50)
s.save('work/init_sk_sw.png')
for n in ['hum_ne','sk_sw']:
    im=Image.open(f'work/init_{n}.png'); bg=Image.new('RGBA',im.size,(90,143,58,255)); bg.alpha_composite(im); bg.resize((384,384),Image.NEAREST).save(f'work/prev_init_{n}.png')
