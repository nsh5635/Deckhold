from PIL import Image, ImageDraw, ImageFont
FONT = ImageFont.truetype('/home/claude/deckhold/game/ui/fonts/Galmuri11-Bold.ttf', 12)
def hx(s,a=255): return (int(s[0:2],16),int(s[2:4],16),int(s[4:6],16),a)
G1,G2,GL,SH = hx('568e2f'),hx('669633'),hx('499626'),hx('2f7527')
BG,INK,HI,WH = hx('1e1c24'),hx('f5f5eb'),hx('e6b43c'),hx('f5f5eb')
ICE=hx('c8f6ff')
HUM_HITS=(3,8); SK_HIT=4
def strip(n):
    st=Image.open(f'quant/{n}_strip_qo.png').convert('RGBA'); return [st.crop((96*i,0,96*i+96,96)) for i in range(st.width//96)]
def base(n): return Image.open(f'quant/{n}_base_qo.png').convert('RGBA')
def text(dr,xy,t,fill=INK):
    dr.fontmode='1'; dr.text(xy,t,font=FONT,fill=fill)
def grass(w,h,grid=True,ox=0,oy=0):
    g=Image.new('RGBA',(w,h),G1); d=ImageDraw.Draw(g)
    for ty in range(-1,h//24+2):
        for tx in range(-1,w//24+2):
            if (tx+ty)%2: d.rectangle([tx*24+ox,ty*24+oy,tx*24+ox+23,ty*24+oy+23],fill=G2)
    if grid:
        for x in range(ox%24,w,24): d.line([(x,0),(x,h-1)],fill=GL)
        for y in range(oy%24,h,24): d.line([(0,y),(w-1,y)],fill=GL)
    return g
def feet(img):
    bb=img.getbbox(); return bb[3]
def idle(img):
    """2-frame breathing bob: frame B moves everything above the feet band down 1 px (feet fixed)."""
    bb=img.getbbox(); cut=bb[3]-7
    up=img.crop((0,0,96,cut)); lo=img.crop((0,cut,96,96))
    b=Image.new('RGBA',(96,96),(0,0,0,0)); b.alpha_composite(lo,(0,cut)); b.alpha_composite(up,(0,1))
    return [img,b]
def shadow(d,cx,fy,w=16):
    d.ellipse([cx-w//2+1,fy-2+1,cx+w//2+1,fy+2+1],fill=SH)
def flash(img):
    a=img.split()[3]; w=Image.new('RGBA',img.size,WH); out=Image.new('RGBA',img.size,(0,0,0,0)); out.paste(w,(0,0),a); return out
def slash(d,c,kind,length=28,dim=False):
    """hard-pixel slash mark centred at c with a 1px dark (1e1c24) rim so it reads on white flash and on grass.
    kind '/' = upper-right to lower-left, '\\' = upper-left to lower-right"""
    sx=1 if kind=='/' else -1
    col=ICE if dim else WH
    L=length if not dim else int(length*0.8)
    pts=set()
    for t in range(-L//2,L//2+1):
        x=c[0]+sx*(-t)*0.8; y=c[1]+t
        w=0 if abs(t)>L*0.3 else 1
        for k in range(-w,w+1): pts.add((round(x)+k,round(y)))
    rim=set()
    for (x,y) in pts:
        for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
            if (x+dx,y+dy) not in pts: rim.add((x+dx,y+dy))
    for p in rim: d.point(p,fill=BG)
    for p in pts: d.point(p,fill=col)
