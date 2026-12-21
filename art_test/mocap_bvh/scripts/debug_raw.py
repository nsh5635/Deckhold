"""raw projected mocap contact sheet: every N frames, stick figure, for checking up-axis / sides / facing."""
import sys, numpy as np
sys.path.insert(0, '/home/claude/deckhold/art_test/mocap_bvh/scripts')
from bvh_to_keypoints import *
from PIL import Image, ImageDraw
LINES=[('NECK','RIGHT SHOULDER'),('RIGHT SHOULDER','RIGHT ELBOW'),('RIGHT ELBOW','RIGHT ARM'),('NECK','LEFT SHOULDER'),('LEFT SHOULDER','LEFT ELBOW'),('LEFT ELBOW','LEFT ARM'),
       ('pelvis','NECK'),('pelvis','RIGHT HIP'),('RIGHT HIP','RIGHT KNEE'),('RIGHT KNEE','RIGHT LEG'),('pelvis','LEFT HIP'),('LEFT HIP','LEFT KNEE'),('LEFT KNEE','LEFT LEG'),('NECK','head_c')]
def col(a,c):
    if 'RIGHT' in c: return (255,90,70)
    if 'LEFT' in c: return (80,170,255)
    return (240,240,200)
def draw_fig(mo,t,cell=120,scale=0.55,cx=60,cy=30):
    im=Image.new('RGB',(cell,cell),(30,28,36)); d=ImageDraw.Draw(im)
    P=lambda k:(cx+mo[k][t,0]*scale, cy+mo[k][t,1]*scale+mo['pelvis'][0,1]*0+60*scale)
    # order lines far -> near by depth
    ls=sorted(LINES,key=lambda l:(mo[l[0]][t,2]+mo[l[1]][t,2]))
    for a,c in ls: d.line([P(a),P(c)],fill=col(a,c),width=2)
    hc=P('head_c'); d.ellipse([hc[0]-6,hc[1]-6,hc[0]+6,hc[1]+6],outline=(240,240,200))
    for k in ['NOSE','RIGHT EYE','LEFT EYE']: p=P(k); d.point(p,fill=(255,255,0) if k=='NOSE' else col('',k))
    d.text((2,2),str(t),fill=(150,150,160))
    return im
if __name__=='__main__':
    path,facing,step,out=sys.argv[1],sys.argv[2],int(sys.argv[3]),sys.argv[4]
    b=load_bvh(path); mo,meta=coco18(b,facing,32)
    fr=list(range(0,len(b.frames),step)); cols=10
    sh=Image.new('RGB',(120*cols,120*((len(fr)+cols-1)//cols)))
    for i,t in enumerate(fr): sh.paste(draw_fig(mo,t),((i%cols)*120,(i//cols)*120))
    sh.save(out); print(active_range(mo))
