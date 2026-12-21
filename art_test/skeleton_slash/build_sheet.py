import json
from PIL import Image, ImageDraw, ImageFont
FONT = ImageFont.truetype('/home/claude/deckhold/game/ui/fonts/Galmuri11-Bold.ttf', 12)
G1, GL = (0x56,0x8e,0x2f,255), (0x49,0x96,0x26,255)   # master68 grass + grid
BG, INK, HI = (0x1e,0x1c,0x24,255), (0xf5,0xf5,0xeb,255), (0xe6,0xb4,0x3c,255)
VAR = [('2h32','2등신 32도트',64), ('3h32','3등신 32도트',64), ('2h48','2등신 48도트',96), ('3h48','3등신 48도트',96)]
CONTACT = 4
def frames(n,S):
    st = Image.open(f'quant/{n}_strip_q.png').convert('RGBA')
    return [st.crop((S*i,0,S*i+S,S)) for i in range(8)]
def text(dr,xy,t,fill=INK):
    dr.fontmode='1'; dr.text(xy,t,font=FONT,fill=fill)
def grass(w,h):
    g = Image.new('RGBA',(w,h),G1); d=ImageDraw.Draw(g)
    for x in range(0,w,24): d.line([(x,0),(x,h-1)],fill=GL)
    for y in range(0,h,24): d.line([(0,y),(w-1,y)],fill=GL)
    return g
def tight(fs):
    bbs=[f.getbbox() for f in fs]; top=min(b[1] for b in bbs); bot=max(b[3] for b in bbs)
    return [f.crop((b[0],top,b[2],bot)) for f,b in zip(fs,bbs)]
def strip(cr,scale,gap,bg=None,outline_idx=CONTACT):
    w=sum(c.width*scale for c in cr)+gap*(len(cr)-1); h=cr[0].height*scale
    im=Image.new('RGBA',(w,h+2),(0,0,0,0) if bg is None else bg); d=ImageDraw.Draw(im); x=0
    for i,c in enumerate(cr):
        cc=c.resize((c.width*scale,c.height*scale),Image.NEAREST); im.alpha_composite(cc,(x,1))
        if i==outline_idx: d.rectangle([x-2,0,x+cc.width+1,h+1],outline=HI)
        x+=cc.width+gap
    return im
W,H=440,956
sheet=Image.new('RGBA',(W,H),BG); dr=ImageDraw.Draw(sheet)
y=3
text(dr,(4,y),'베기 · 관절 포즈 시험 (8장)')
dr.rectangle([300,y+1,311,y+12],outline=HI); text(dr,(316,y),'= 타격 장')
y+=18
text(dr,(4,y),'게임 크기 1배 · 잔디 24칸',HI); y+=15
for n,lab,S in VAR:
    fs=frames(n,S); cr=tight(fs)
    rh=44 if S==64 else 56
    g=grass(W-88,rh); st=strip(cr,1,6)
    g.alpha_composite(st,(6,rh-st.height-3))
    if n=='2h32':
        ref=Image.open('work/nearest_32.png').convert('RGBA'); ref=ref.crop(ref.getbbox())
        gx=W-88-ref.width-8; g.alpha_composite(ref,(gx,rh-ref.height-4))
    sheet.alpha_composite(g,(84,y))
    text(dr,(4,y+rh//2-7),lab)
    if n=='2h32':
        text(dr,(84+W-88-90,y+1),'단순 축소(참고)',INK)
    y+=rh+3
y+=2
text(dr,(4,y),'확대 2배 (관절 확인용)',HI); y+=15
for n,lab,S in VAR:
    fs=frames(n,S); cr=tight(fs)
    text(dr,(4,y),lab); y+=14
    rows=[cr] if S==64 else [cr[:4],cr[4:]]
    for ri,r in enumerate(rows):
        oi=CONTACT if S==64 else (0 if ri==1 else -1)
        st=strip(r,2,8,outline_idx=oi); sheet.alpha_composite(st,(10,y)); y+=st.height+3
# skeleton overlay: 3h32 frames 1,3,5,7
text(dr,(4,y),'관절 포즈 3등신32 (1·3·5·7장)',HI); text(dr,(232,y),'빨강=앞',C['R'] if False else (0xff,0x44,0x33,255)); text(dr,(290,y),'파랑=뒤',(0x5e,0xe0,0xff,255)); y+=15
poses=json.load(open('skel/pose_3h32.json')); fs=frames('3h32',64)
BON=[('NECK','RIGHT SHOULDER'),('RIGHT SHOULDER','RIGHT ELBOW'),('RIGHT ELBOW','RIGHT ARM'),('NECK','LEFT SHOULDER'),('LEFT SHOULDER','LEFT ELBOW'),('LEFT ELBOW','LEFT ARM'),('NECK','RIGHT HIP'),('NECK','LEFT HIP'),('RIGHT HIP','RIGHT KNEE'),('RIGHT KNEE','RIGHT LEG'),('LEFT HIP','LEFT KNEE'),('LEFT KNEE','LEFT LEG'),('NECK','NOSE')]
C={'R':(0xff,0x44,0x33,255),'L':(0x5e,0xe0,0xff,255),'C':(0xfff1b0>>16,0xf1,0xb0,255)}
x=10; win=(4,20,52,58); sc=2
for i in [0,2,4,6]:
    f=fs[i].crop(win); im=Image.new('RGBA',f.size,G1); im.alpha_composite(f)
    # dim sprite so lines read
    im=Image.blend(im,Image.new('RGBA',im.size,(30,28,36,255)),0.45)
    im=im.resize((f.width*sc,f.height*sc),Image.NEAREST); d=ImageDraw.Draw(im)
    P={k['label']:((k['x']*64-win[0])*sc,(k['y']*64-win[1])*sc) for k in poses[i]}
    for a,b in BON:
        c=C['R'] if ('RIGHT' in a+b and 'LEFT' not in a+b) else C['L'] if ('LEFT' in a+b and 'RIGHT' not in a+b) else (0xff,0xf1,0xb0,255)
        d.line([P[a],P[b]],fill=c,width=1)
    for k,p in P.items():
        if k in ('RIGHT EYE','LEFT EYE','RIGHT EAR','LEFT EAR'): continue
        d.rectangle([round(p[0])-1,round(p[1])-1,round(p[0]),round(p[1])],fill=INK)
    if i==CONTACT: d.rectangle([0,0,im.width-1,im.height-1],outline=HI)
    sheet.alpha_composite(im,(x,y)); x+=im.width+8
y+=f.height*sc+2
print('used height',y,'of',H)
sheet.save('compare_sheet_1x.png')
sheet.resize((W*3,H*3),Image.NEAREST).save('compare_sheet.png')
