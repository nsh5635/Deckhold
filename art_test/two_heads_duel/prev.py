import sys
from PIL import Image
ims=[Image.open(p).convert('RGBA') for p in sys.argv[2:]]; k=4
W=sum(i.width*k for i in ims)+8*(len(ims)-1); H=max(i.height*k for i in ims)
out=Image.new('RGBA',(W,H),(30,28,36,255)); x=0
for i in ims:
    bg=Image.new('RGBA',i.size,(86,142,47,255)); bg.alpha_composite(i); out.paste(bg.resize((i.width*k,i.height*k),Image.NEAREST),(x,0)); x+=i.width*k+8
out.save(sys.argv[1])
