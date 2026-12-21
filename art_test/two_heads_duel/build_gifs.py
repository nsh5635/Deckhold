import sys; sys.path.insert(0,'.')
from common import *
FR=71  # ~14 fps
def save(ims,durs,path):
    pal=[im.convert('RGB').convert('P',palette=Image.ADAPTIVE,colors=255,dither=Image.Dither.NONE) for im in ims]
    pal[0].save(path,save_all=True,append_images=pal[1:],duration=durs,loop=0,disposal=1,optimize=False)
H=strip('hum'); S=strip('sk'); HB=base('hum'); SB=base('sk')
# ---- single gifs (96x96 on grass, x4) ----
def single(fr,hits,fx,idle_img,path):
    ims,durs=[],[]
    seq=[(f,i) for i,f in enumerate(fr)]
    for k,(f,i) in enumerate(seq):
        g=grass(96,96,grid=False); d=ImageDraw.Draw(g); shadow(d,46,feet(idle_img)); g.alpha_composite(f)
        if fx: fx(d,i)
        ims.append(g.resize((384,384),Image.NEAREST)); durs.append(FR*3 if i in hits else FR)
    for j in range(4):
        g=grass(96,96,grid=False); d=ImageDraw.Draw(g); shadow(d,46,feet(idle_img)); g.alpha_composite(idle(idle_img)[j%2])
        ims.append(g.resize((384,384),Image.NEAREST)); durs.append(250)
    save(ims,durs,path); print(path,len(ims))
FRONT=(70,38)   # target zone up-right of the north-east-facing human
def hfx(d,i):
    if i in (3,4): slash(d,FRONT,'/',dim=(i==4))
    if i in (8,9): slash(d,FRONT,'/',dim=True); slash(d,FRONT,'\\',dim=(i==9))
if __name__=='__main__': single(H,HUM_HITS,hfx,HB,'human_combo.gif')
def sfx(d,i):
    if i==SK_HIT:   # dust puffs where the cleaver hits the ground
        for x,y in [(18,86),(24,88),(30,87)]: d.rectangle([x,y,x+1,y+1],fill=INK)
if __name__=='__main__': single(S,(SK_HIT,),sfx,SB,'skeleton_chop.gif')
# ---- duel scene: skeleton above-right, human below-left, 3 tiles up / 1 tile across ----
W,Hh=144,216
HUM_O=(8,108); SK_O=(26,34)     # frame origins: human feet ~y190 cx~52, skeleton feet ~y118 cx~76
def scene(hf,sf,hflash=False,sflash=False,fx=None):
    g=grass(W,Hh,grid=False); d=ImageDraw.Draw(g)
    shadow(d,SK_O[0]+50,SK_O[1]+feet(SB)); shadow(d,HUM_O[0]+44,HUM_O[1]+feet(HB))
    g.alpha_composite(sf,SK_O)
    if sflash: g.alpha_composite(flash(sf),SK_O)
    g.alpha_composite(hf,HUM_O)
    if hflash: g.alpha_composite(flash(hf),HUM_O)
    if fx: fx(d)
    return g
if __name__=='__main__':
    ims,durs=[],[]
    HI2=idle(HB); SI2=idle(SB)
    def add(im,dur): ims.append(im.resize((W*4,Hh*4),Image.NEAREST)); durs.append(dur)
    SKC=(SK_O[0]+48,SK_O[1]+62)  # skeleton torso centre
    HUC=(HUM_O[0]+40,HUM_O[1]+58)
    for j in range(4): add(scene(HI2[j%2],SI2[j%2]),250)
    for i,f in enumerate(H):
        s=SI2[(i//3)%2]
        if i in HUM_HITS:
            n=1 if i==3 else 2
            fx=(lambda d:slash(d,SKC,'/')) if i==3 else (lambda d:(slash(d,SKC,'/',dim=True),slash(d,SKC,'\\')))
            add(scene(f,s,sflash=True,fx=fx),FR)            # white flash frame on the target
            add(scene(f,s,fx=fx),FR*2)                       # contact held 2 more frames
        elif i in (4,9):
            fx=(lambda d:slash(d,SKC,'/',dim=True)) if i==4 else (lambda d:(slash(d,SKC,'/',dim=True),slash(d,SKC,'\\',dim=True)))
            add(scene(f,s,fx=fx),FR)
        else: add(scene(f,s),FR)
    for j in range(3): add(scene(HI2[j%2],SI2[j%2]),180)
    for i,f in enumerate(S):
        h=HI2[(i//3)%2]
        if i==SK_HIT:
            fx=lambda d:[d.rectangle([x,y,x+1,y+1],fill=INK) for x,y in [(HUC[0]-6,HUC[1]+6),(HUC[0]+4,HUC[1]+8)]]
            add(scene(h,f,hflash=True),FR); add(scene(h,f,fx=fx),FR*2)
        else: add(scene(h,f),FR)
    for j in range(3): add(scene(HI2[j%2],SI2[j%2]),250)
    save(ims,durs,'duel.gif'); print('duel.gif',len(ims),ims[0].size)
    # contact stills for checking
    scene(H[3],SI2[0],sflash=True,fx=lambda d:slash(d,SKC,'/')).resize((W*3,Hh*3),Image.NEAREST).save('work/duel_hit1.png')
    scene(H[8],SI2[0],fx=lambda d:(slash(d,SKC,'/',dim=True),slash(d,SKC,'\\'))).resize((W*3,Hh*3),Image.NEAREST).save('work/duel_hit2.png')
    scene(HI2[0],S[4],hflash=True).resize((W*3,Hh*3),Image.NEAREST).save('work/duel_skhit.png')
