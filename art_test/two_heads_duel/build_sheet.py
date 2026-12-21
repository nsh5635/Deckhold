import sys; sys.path.insert(0,'.')
from common import *
from build_gifs import scene, HUM_O, SK_O, W as SW, Hh as SH
W,H=440,956
sheet=Image.new('RGBA',(W,H),BG); dr=ImageDraw.Draw(sheet)
Hf=strip('hum'); Sf=strip('sk'); HB=base('hum'); SB=base('sk')
def union(fs):
    bbs=[f.getbbox() for f in fs]; return (min(b[0] for b in bbs),min(b[1] for b in bbs),max(b[2] for b in bbs),max(b[3] for b in bbs))
def box(x0,y0,x1,y1,label=None):
    dr.rectangle([x0,y0,x1,y1],outline=HI)
    if label:
        tw=int(dr.textlength(label,font=FONT)); dr.rectangle([x0,y0,x0+tw+3,y0+13],fill=BG); text(dr,(x0+2,y0),label,HI)
def row1x(fs,hits,labels,x,y,per,gap):
    u=union(fs); cw,ch=u[2]-u[0],u[3]-u[1]
    for i,f in enumerate(fs):
        cx=x+(i%per)*(cw+gap); cy=y+(i//per)*(ch+gap+2)
        sheet.alpha_composite(f.crop(u),(cx,cy))
        text(dr,(cx,cy+ch-12),str(i),(0x78,0x78,0x82,255))
        if i in hits: box(cx-1,cy-1,cx+cw,cy+ch,labels[hits.index(i)])
    return y+((len(fs)+per-1)//per)*(ch+gap+2)
def rows2x(fs,hits,labels,x0,y,maxw,gap=6,k=2,skip_w=None):
    """tight horizontal crop per frame, shared baseline per row; packs greedily into rows of maxw"""
    u=union(fs); items=[]
    for i,f in enumerate(fs):
        b=f.getbbox(); items.append((i,f.crop((b[0],u[1],b[2],u[3]))))
    rows=[];cur=[];w=0
    for it in items:
        iw=it[1].width*k
        if cur and w+gap+iw>maxw: rows.append(cur);cur=[];w=0
        w+= (gap if cur else 0)+iw; cur.append(it)
    rows.append(cur)
    for r in rows:
        # trim common empty space on top of this row
        top=min(c.getbbox()[1] for _,c in r); bot=max(c.getbbox()[3] for _,c in r)
        x=x0
        for i,c in r:
            c=c.crop((0,top,c.width,bot)); cc=c.resize((c.width*k,c.height*k),Image.NEAREST)
            sheet.alpha_composite(cc,(x,y)); text(dr,(x,y+cc.height-12),str(i),(0x78,0x78,0x82,255))
            if i in hits: box(x-2,y-2,x+cc.width+1,y+cc.height+1,labels[hits.index(i)])
            x+=cc.width+gap
        y+=(bot-top)*k+gap+2
    return y,rows
# ---- title ----
text(dr,(4,3),'2등신 48도트 · 인간 전사 vs 해골 전사'); text(dr,(286,3),'노란 테두리 = 타격',HI)
y0=18
# ---- scene (left) ----
HI2=idle(HB); SI2=idle(SB)
sc=scene(HI2[0],SI2[0]); g=grass(SW,SH,grid=True); g.alpha_composite(sc.crop((0,0,SW,SH)) if False else sc)
# grid outline over the scene for scale
gd=ImageDraw.Draw(sc)
for x in range(0,SW,24): gd.line([(x,0),(x,SH-1)],fill=GL)
for yy in range(0,SH,24): gd.line([(0,yy),(SW-1,yy)],fill=GL)
gd.rectangle([0,0,SW-1,SH-1],outline=GL)
# redraw characters over grid lines
sc2=scene(HI2[0],SI2[0]); m=Image.new('RGBA',sc.size,(0,0,0,0)); m.alpha_composite(SI2[0],SK_O); m.alpha_composite(HI2[0],HUM_O)
sc.alpha_composite(m)
sheet.alpha_composite(sc,(4,y0))
text(dr,(4,y0+SH+2),'1칸 = 24도트',HI); text(dr,(84,y0+SH+2),'(1배)',INK)
# ---- right column: 1x human combo + 1x skeleton chop, tight crops packed into rows ----
rx=SW+12; RW=W-rx-4
text(dr,(rx,y0),'인간 전사 X자 2연속 베기 · 1배'); 
yy,_=rows2x(Hf,list(HUM_HITS),['타격 1','타격 2'],rx,y0+16,RW,gap=5,k=1)
text(dr,(rx,yy),'해골 전사 내려찍기 · 1배'); 
yy,_=rows2x(Sf,[SK_HIT],['타격'],rx,yy+16,RW,gap=5,k=1)
y=max(y0+SH+16,yy)+2
# ---- human 2x ----
text(dr,(4,y),'인간 전사 · 2배 · 북동(뒤 3/4) · 12장',HI); y+=15
y,rows=rows2x(Hf,list(HUM_HITS),['타격 1','타격 2'],6,y,W-10,gap=4)
hrow_h=(y-0)  # end of human 2x
# ---- skeleton 2x ----
text(dr,(4,y),'해골 전사 · 2배 · 남서(앞 3/4) · 9장',HI); y+=15
y,rows=rows2x(Sf,[SK_HIT],['타격'],6,y,W-10,gap=4)
lastw=sum(c.width*2 for _,c in rows[-1])+4*(len(rows[-1])-1)+6
def orig(path,fw,i,lab,x,yb,sz=64,mirror=False):
    im=Image.open(path).convert('RGBA'); f=im.crop((i*fw,0,i*fw+fw,im.height))
    if mirror:
        from PIL import ImageOps; f=ImageOps.mirror(f)
    f=f.crop(f.getbbox()); s=min(sz/f.width,sz/f.height); f=f.resize((max(1,int(f.width*s)),max(1,int(f.height*s))),Image.NEAREST)
    pan=grass(sz+4,sz+4,grid=False); pan.alpha_composite(f,((sz+4-f.width)//2,sz+2-f.height)); sheet.alpha_composite(pan,(x,yb))
    text(dr,(x,yb-14),lab)
rowh=(rows[-1][0][1].height)  # unused
ox=lastw+10; o_y=y-96
orig('/home/claude/realmblitz/art/units_px/fa_warrior_4/walk_ne.png',192,0,'원본 인간',ox,o_y)
orig('/home/claude/realmblitz/art/units_px/en_e11/walk_se.png',176,0,'원본 해골',ox+72,o_y,mirror=True)
text(dr,(ox,o_y+70),'옛 그림·해골 se반전',(0x78,0x78,0x82,255))
print('used height',y,'of',H,'| orig inset x',ox,'..',ox+144,'y',o_y-14,'..',o_y+84, 'lastrow w',lastw)
sheet.save('duel_sheet_1x.png'); sheet.resize((W*3,H*3),Image.NEAREST).save('duel_sheet.png')
