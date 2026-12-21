import json, math
from PIL import Image, ImageDraw, ImageFont
FONT = ImageFont.truetype('/home/claude/deckhold/game/ui/fonts/Galmuri11-Bold.ttf', 12)
G1, GL = (0x56,0x8e,0x2f,255), (0x49,0x96,0x26,255)
BG, INK, HI = (0x1e,0x1c,0x24,255), (0xf5,0xf5,0xeb,255), (0xe6,0xb4,0x3c,255)
C1, C2 = (0xff,0x44,0x33,255), (0x5e,0xe0,0xff,255)          # stroke colours for the tip-path row
TR_OLD, TR_NEW = (0xc8,0xf6,0xff,255), (0xf5,0xf5,0xeb,255)  # fx16 trail colours
CONTACTS=[3,7]; N=12
STROKE1=[1,2,3,4]; STROKE2=[5,6,7,8]
TRAIL={2:[1,2],3:[1,2,3],4:[2,3,4],6:[5,6],7:[5,6,7],8:[6,7,8]}
poses=json.load(open('skel/pose_xcombo_ne.json'))
tip=[None]*N
for i in range(N):
    K={k['label']:(k['x']*96,k['y']*96) for k in poses[i]}; tip[i]=K['sword_tip']
tip[0]=tip[11]          # frame 0 image = frame 11 (see notes)
st=Image.open('quant/ne_combo_strip_q.png').convert('RGBA')
F=[st.crop((96*i,0,96*i+96,96)) for i in range(N)]
for i,f in enumerate(F): f.save(f'final/f{i:02d}.png')
# trail layers (separate files, fx16 colours only, 1px hard line along the posed tip path)
def seg(d,a,b,col):
    n=int(max(abs(b[0]-a[0]),abs(b[1]-a[1])))+1
    for s in range(n+1):
        t=s/max(n,1); d.point((round(a[0]+(b[0]-a[0])*t),round(a[1]+(b[1]-a[1])*t)),fill=col)
TL={}
for k,idx in TRAIL.items():
    L=Image.new('RGBA',(96,96),(0,0,0,0)); d=ImageDraw.Draw(L)
    pts=[tip[j] for j in idx]
    for m in range(len(pts)-1):
        seg(d,pts[m],pts[m+1],TR_NEW if m==len(pts)-2 else TR_OLD)
    L.save(f'trail/trail_f{k:02d}.png'); TL[k]=L
def with_trail(i):
    f=F[i]
    if i not in TL: return f
    o=f.copy(); o.alpha_composite(TL[i]); return o   # trail drawn on top of the sprite
FT=[with_trail(i) for i in range(N)]
for i,f in enumerate(FT): f.save(f'final/f{i:02d}_trail.png')
def grass(w,h):
    g=Image.new('RGBA',(w,h),G1); d=ImageDraw.Draw(g)
    for x in range(0,w,24): d.line([(x,0),(x,h-1)],fill=GL)
    for y in range(0,h,24): d.line([(0,y),(w-1,y)],fill=GL)
    return g
def text(dr,xy,t,fill=INK): dr.fontmode='1'; dr.text(xy,t,font=FONT,fill=fill)
# ---------- sheet ----------
W,H=440,956; sh=Image.new('RGBA',(W,H),BG); dr=ImageDraw.Draw(sh); y=3
text(dr,(4,y),'3등신 48도트 · X자 2연속 베기'); text(dr,(268,y),'12장 · 3/4 뒷모습',HI); y+=15
text(dr,(4,y),'방향 북동(위로 진격) · 옆/정면 아직 미시험'); y+=17
# 1x
text(dr,(4,y),'게임 크기 1배 · 잔디 24칸',HI); y+=14
WIN=(30,22,78,84)    # common window for every frame (keeps the real motion)
for row in range(2):
    g=grass(W-8,72); gd=ImageDraw.Draw(g)
    for c in range(6):
        i=row*6+c; f=F[i].crop(WIN); x=4+c*72
        g.alpha_composite(f,(x,72-f.height-2))
        if i in CONTACTS:
            gd.rectangle([x,15,x+f.width-1,71],outline=HI)
    sh.alpha_composite(g,(4,y))
    for c in range(6):
        i=row*6+c
        if i in CONTACTS: text(dr,(4+4+c*72+2,y+1),'타격 '+('1' if i==3 else '2'),HI)
        else: text(dr,(4+4+c*72+2,y+1),str(i))
    y+=74
y+=4
# 2x, 4 per row
text(dr,(4,y),'확대 2배 (번호 0부터)',HI); y+=14
cw,chh=(WIN[2]-WIN[0])*2,(WIN[3]-WIN[1])*2
for r in range(3):
    for c in range(4):
        i=r*4+c; f=F[i].crop(WIN); bg=grass(f.width,f.height); bg.alpha_composite(f)
        im=bg.resize((cw,chh),Image.NEAREST); xx=6+c*(cw+10); sh.alpha_composite(im,(xx,y))
        if i in CONTACTS:
            dr.rectangle([xx-2,y-2,xx+cw+1,y+chh+1],outline=HI); text(dr,(xx+cw-40,y+2),'타격 '+('1' if i==3 else '2'),HI)
        text(dr,(xx+2,y+2),str(i))
    y+=chh+6
# tip path row
text(dr,(4,y),'칼끝 길 (자세 대본의 칼끝 = 생성 그림과 1~2px 안)',HI); y+=14
S3=3; win=(28,20,80,78); pw,ph=(win[2]-win[0])*S3,(win[3]-win[1])*S3
def panel(frames_idx,stroke_sets,label):
    base=grass(win[2]-win[0],win[3]-win[1])
    for j in frames_idx:
        f=F[j].crop(win); gh=f.copy(); a=gh.getchannel('A').point(lambda v: 90 if v else 0); gh.putalpha(a); base.alpha_composite(gh)
    im=base.resize((pw,ph),Image.NEAREST); d=ImageDraw.Draw(im)
    for idx,col in stroke_sets:
        P=[((tip[j][0]-win[0])*S3+1,(tip[j][1]-win[1])*S3+1) for j in idx]
        d.line(P,fill=col,width=2)
        for j,p in zip(idx,P):
            d.rectangle([p[0]-3,p[1]-3,p[0]+3,p[1]+3],fill=col if j not in CONTACTS else HI)
    return im
p1=panel([3,7],[(STROKE1,C1),(STROKE2,C2)],'')
sh.alpha_composite(p1,(6,y))
lx=6+pw+10
text(dr,(lx,y+4),'빨강 = 1번 베기',C1); text(dr,(lx,y+20),' 1→4장, 오른쪽 위',C1); text(dr,(lx,y+34),' → 왼쪽 아래',C1)
text(dr,(lx,y+56),'파랑 = 2번 베기',C2); text(dr,(lx,y+72),' 5→8장, 왼쪽 위',C2); text(dr,(lx,y+86),' → 오른쪽 아래',C2)
text(dr,(lx,y+110),'노랑 점 = 타격',HI); text(dr,(lx,y+126),'(3장, 7장)',HI)
text(dr,(lx,y+150),'흐린 그림 = 3·7장')
y+=ph+6
# trail row
text(dr,(4,y),'잔상(후처리, fx16 색) · 3·4장 / 7·8장 (2·6장도 있음)',HI); y+=14
sc=2; ww=(WIN[2]-WIN[0]-12)
x=4
for i in [3,4,7,8]:
    f=FT[i].crop(WIN); bg=grass(f.width,f.height); bg.alpha_composite(f)
    im=bg.resize((f.width*sc,f.height*sc),Image.NEAREST); sh.alpha_composite(im,(x,y))
    if i in CONTACTS: dr.rectangle([x-1,y-1,x+im.width,y+im.height],outline=HI)
    x+=im.width+8
y+=(WIN[3]-WIN[1])*sc+2
print('height used',y,'of',H)
sh.save('combo_sheet_1x.png'); sh.resize((W*3,H*3),Image.NEAREST).save('combo_sheet.png')
# ---------- gifs ----------
DUR=[70]*N
for c in CONTACTS: DUR[c]=140     # ~15 fps, contact held 1 extra frame
def save(ims,path,dur):
    pal=[im.convert('RGB').convert('P',palette=Image.ADAPTIVE,colors=255,dither=Image.Dither.NONE) for im in ims]
    pal[0].save(path,save_all=True,append_images=pal[1:],duration=dur,loop=0,disposal=1,optimize=False)
def on_grass(fr,k):
    g=grass(96,96); g.alpha_composite(fr); return g.resize((96*k,96*k),Image.NEAREST)
save([on_grass(f,4) for f in F],'combo.gif',DUR)
save([on_grass(f,4) for f in FT],'combo_trail.gif',DUR)
# vs single (round-1 3h48 east single slash, its quantised strip)
s1=Image.open('../quant/3h48_strip_q.png').convert('RGBA'); S1=[s1.crop((96*i,0,96*i+96,96)) for i in range(8)]
VW,VH=96*2+24,96+18; ims=[]
for i in range(N):
    im=Image.new('RGBA',(VW,VH),BG); d=ImageDraw.Draw(im); d.fontmode='1'
    g=grass(VW,96); g.alpha_composite(S1[min(i,7)],(4,0)); g.alpha_composite(FT[i],(96+20,0)); im.alpha_composite(g,(0,18))
    d.text((6,2),'1차: 한 번 베기(옆)',font=FONT,fill=INK); d.text((118,2),'2차: X자 2연속',font=FONT,fill=INK)
    if i in CONTACTS: d.text((VW-40,22),'타격'+('1' if i==3 else '2'),font=FONT,fill=HI)
    if i==4: d.text((8,22),'타격',font=FONT,fill=HI)
    ims.append(im.resize((VW*3,VH*3),Image.NEAREST))
save(ims,'combo_vs_single.gif',DUR)
json.dump({'frames':N,'hit_frames':CONTACTS,'fps':14.3,'direction':'north-east','tips_px':[[round(a,1),round(b,1)] for a,b in tip]},open('combo_meta.json','w'),indent=1)
print('ok')
