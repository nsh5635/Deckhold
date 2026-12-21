import json,sys
from PIL import Image,ImageDraw
E=json.load(open('skel/est_rig_ne.json')); RIG=E['rig']
def draw(img,kps,sc,dim=True):
    im=img.copy()
    if dim: im=Image.blend(im,Image.new('RGBA',im.size,(30,28,36,255)),0.5)
    im=im.resize((im.width*sc,im.height*sc),Image.NEAREST); dr=ImageDraw.Draw(im)
    P={k['label']:(k['x']*img.width*sc,k['y']*img.height*sc) for k in kps}
    for j in RIG:
        if j['parent']:
            c=(255,68,51,255) if j['side']=='near' else (94,224,255,255) if j['side']=='far' else (255,241,176,255)
            if j['name'].startswith('sword'): c=(255,255,255,255)
            dr.line([P[j['parent']],P[j['name']]],fill=c,width=max(1,sc//2))
    for p in P.values(): dr.rectangle([p[0]-1,p[1]-1,p[0]+1,p[1]+1],fill=(255,255,255,255))
    return im,P
if __name__=='__main__':
    base=Image.open(sys.argv[1]).convert('RGBA'); poses=json.load(open(sys.argv[2])); sc=int(sys.argv[4])
    bg=Image.new('RGBA',base.size,(90,143,58,255)); bg.alpha_composite(base)
    ims=[draw(bg,E['frame'],sc,False)[0]]+[draw(bg,p,sc)[0] for p in poses]
    W=ims[0].width; out=Image.new('RGBA',(W*7,W*2),(0,0,0,255))
    for i,m in enumerate(ims): out.paste(m,((i%7)*W,(i//7)*W))
    out.save(sys.argv[3])
