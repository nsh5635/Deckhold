import json,sys
from PIL import Image,ImageDraw
BONES=[('NECK','NOSE'),('NECK','RIGHT SHOULDER'),('RIGHT SHOULDER','RIGHT ELBOW'),('RIGHT ELBOW','RIGHT ARM'),
('NECK','LEFT SHOULDER'),('LEFT SHOULDER','LEFT ELBOW'),('LEFT ELBOW','LEFT ARM'),('NECK','RIGHT HIP'),('NECK','LEFT HIP'),
('RIGHT HIP','RIGHT KNEE'),('RIGHT KNEE','RIGHT LEG'),('LEFT HIP','LEFT KNEE'),('LEFT KNEE','LEFT LEG')]
def col(a,b):
    if 'RIGHT' in a+b and 'LEFT' not in a+b: return (255,80,60,255)
    if 'LEFT' in a+b and 'RIGHT' not in a+b: return (60,160,255,255)
    return (255,240,120,255)
def draw(img,kps,S):
    im=img.resize((img.width*S,img.height*S),Image.NEAREST); dr=ImageDraw.Draw(im)
    P={k['label']:(k['x']*img.width*S,k['y']*img.height*S) for k in kps}
    for a,b in BONES: dr.line([P[a],P[b]],fill=col(a,b),width=max(1,S//3))
    for k,p in P.items(): dr.rectangle([p[0]-S//3,p[1]-S//3,p[0]+S//3,p[1]+S//3],fill=(255,255,255,255))
    return im
if __name__=='__main__':
    base=Image.open(sys.argv[1]).convert('RGBA'); est=json.load(open(sys.argv[2])); poses=json.load(open(sys.argv[3])); S=int(sys.argv[5])
    bg=Image.new('RGBA',base.size,(90,143,58,255)); bg.alpha_composite(base)
    ims=[draw(bg,est,S)]+[draw(Image.new('RGBA',base.size,(40,60,40,255)),p,S) for p in poses]
    out=Image.new('RGBA',(ims[0].width*len(ims),ims[0].height)); [out.paste(m,(i*m.width,0)) for i,m in enumerate(ims)]
    out.save(sys.argv[4])
