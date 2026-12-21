from PIL import Image, ImageDraw, ImageFont
import importlib.util
FONT = ImageFont.truetype('/home/claude/deckhold/game/ui/fonts/Galmuri11-Bold.ttf', 12)
G1, GL = (0x56,0x8e,0x2f,255), (0x49,0x96,0x26,255)
BG, INK = (0x1e,0x1c,0x24,255), (0xf5,0xf5,0xeb,255)
def grass(w,h):
    g=Image.new('RGBA',(w,h),G1); d=ImageDraw.Draw(g)
    for x in range(0,w,24): d.line([(x,0),(x,h-1)],fill=GL)
    for y in range(0,h,24): d.line([(0,y),(w-1,y)],fill=GL)
    return g
def frames(n,S):
    st=Image.open(f'quant/{n}_strip_q.png').convert('RGBA'); return [st.crop((S*i,0,S*i+S,S)) for i in range(8)]
DUR=[83]*8; DUR[4]=83*3   # contact frame held 2 extra frames
def save(ims,path):
    pal=[im.convert('RGB').convert('P',palette=Image.ADAPTIVE,colors=255,dither=Image.Dither.NONE) for im in ims]
    pal[0].save(path,save_all=True,append_images=pal[1:],duration=DUR,loop=0,disposal=1,optimize=False)
for n,S,k,out in [('2h32',64,6,'slash_32.gif'),('2h48',96,4,'slash_48.gif'),('3h32',64,6,'slash_3h_32.gif'),('3h48',96,4,'slash_3h_48.gif')]:
    ims=[]
    for f in frames(n,S):
        g=grass(S,S); g.alpha_composite(f); ims.append(g.resize((S*k,S*k),Image.NEAREST))
    save(ims,out); print(out,ims[0].size)
# compare: all four at game scale on one grass strip, x3
V=[('2h32','2등신 32',64),('3h32','3등신 32',64),('2h48','2등신 48',96),('3h48','3등신 48',96)]
W=sum(S for _,_,S in V)+8*5; H=96+18
F=[frames(n,S) for n,_,S in V]
ims=[]
for i in range(8):
    im=Image.new('RGBA',(W,H),BG); d=ImageDraw.Draw(im); d.fontmode='1'
    g=grass(W,96); x=8
    for (n,lab,S),fs in zip(V,F):
        g.alpha_composite(fs[i],(x,96-S-6 if S==64 else 0))  # feet on the same ground line (y≈78..79)
        d.text((x+2,2),lab,font=FONT,fill=INK); x+=S+8
    im.alpha_composite(g,(0,18))
    if i==4: d.text((226,2),'타격!',font=FONT,fill=(0xe6,0xb4,0x3c,255))
    ims.append(im.resize((W*3,H*3),Image.NEAREST))
save(ims,'slash_compare.gif'); print('slash_compare.gif',ims[0].size)
