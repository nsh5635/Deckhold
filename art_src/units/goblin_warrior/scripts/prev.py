"""prev.py <rawdir> <out.png> [k]: frames on grass, numbered, scaled k (default 3)"""
import sys, os
from PIL import Image, ImageDraw
d, out = sys.argv[1], sys.argv[2]; k = int(sys.argv[3]) if len(sys.argv) > 3 else 3
fs = sorted([f for f in os.listdir(d) if f.endswith('.png')], key=lambda s: int(s[1:-4]))
cols = min(len(fs), 7); rows = (len(fs) + cols - 1) // cols
S = Image.new('RGB', (cols * 92 * k, rows * 70 * k), (0, 0, 0))
for i, f in enumerate(fs):
    im = Image.open(os.path.join(d, f)).convert('RGBA'); g = Image.new('RGBA', im.size, (90, 143, 58, 255)); g.alpha_composite(im)
    c = g.crop((4, 22, 96, 92)).resize((92 * k, 70 * k), Image.NEAREST); ImageDraw.Draw(c).text((4, 2), str(i), fill=(255, 255, 0))
    S.paste(c, ((i % cols) * 92 * k, (i // cols) * 70 * k))
S.save(out)
