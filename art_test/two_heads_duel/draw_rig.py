import json,sys
from PIL import Image,ImageDraw
def draw(img,kps,rig,k=4,col=(255,240,120,255)):
    im=img.resize((img.width*k,img.height*k),Image.NEAREST); dr=ImageDraw.Draw(im)
    P={j['label']:(j['x']*img.width*k,j['y']*img.height*k) for j in kps}
    for r in rig:
        if r['parent']:
            c=(255,80,60,255) if ('sword' in r['name'] or 'cleaver' in r['name']) else (90,200,255,255) if r['side']=='near' else (255,240,120,255)
            dr.line([P[r['parent']],P[r['name']]],fill=c,width=2)
    for p in P.values(): dr.rectangle([p[0]-2,p[1]-2,p[0]+1,p[1]+1],fill=(255,255,255,255))
    return im
n=sys.argv[1]; rig=json.load(open(f'skel/rig_{n}.json')); est=json.load(open(f'skel/est_{n}.json')); poses=json.load(open(f'skel/pose_{n}.json'))
base=Image.open(f'base/{"hum_ne" if n=="hum" else "sk_sw"}.png').convert('RGBA')
bg=Image.new('RGBA',base.size,(86,142,47,255)); bg.alpha_composite(base)
dim=Image.blend(bg,Image.new('RGBA',bg.size,(30,28,36,255)),0.6)
ims=[draw(bg,est,rig)]+[draw(dim,p,rig) for p in poses]
cols=7; W=ims[0].width; out=Image.new('RGBA',(W*cols,W*((len(ims)+cols-1)//cols)),(0,0,0,255))
for i,m in enumerate(ims): out.paste(m,((i%cols)*W,(i//cols)*W))
out.save(f'work/rig_{n}.png')
