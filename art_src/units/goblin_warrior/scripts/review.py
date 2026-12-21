"""review.py <facing> [team] [k]: every clip strip on grass with fx, full 96 frames, frame borders -> work/review_<f>.png"""
import sys, os
from PIL import Image, ImageDraw
O = '/home/claude/deckhold/game/art/units/goblin_warrior/'
f = sys.argv[1]; team = sys.argv[2] if len(sys.argv) > 2 else 'red'; k = int(sys.argv[3]) if len(sys.argv) > 3 else 2
rows = []
for c in ['idle', 'attack', 'spin', 'fall', 'getup', 'hit', 'knockback', 'death']:
    st = Image.open(O + f'{c}_{f}_{team}.png').convert('RGBA')
    if os.path.exists(O + f'{c}_{f}_fx.png'): st.alpha_composite(Image.open(O + f'{c}_{f}_fx.png').convert('RGBA'))
    g = Image.new('RGBA', st.size, (90, 143, 58, 255)); g.alpha_composite(st)
    d = ImageDraw.Draw(g)
    for i in range(st.width // 96): d.rectangle([i * 96, 0, i * 96 + 95, 95], outline=(60, 100, 40, 255))
    d.text((2, 2), c, fill=(255, 255, 0, 255)); rows.append(g)
W = max(r.width for r in rows); im = Image.new('RGB', (W, 96 * len(rows)), (0, 0, 0))
for i, r in enumerate(rows): im.paste(r, (0, 96 * i))
im = im.resize((im.width * k, im.height * k), Image.NEAREST); im.save(f'work/review_{f}_{team}.png'); print(im.size)
