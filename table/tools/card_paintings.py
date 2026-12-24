"""Puts the painted things of the spell and enchantment cards (black ground, 512 x 512, from the project folder) on a glowing
ground in the colour of their people, and saves them for art/cards.   python card_paintings.py <paintings> <art/cards>"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
CARDS = json.load(open(os.path.join(HERE, '../data/rules.json')))['cards']
GROUND = {'human': ((86, 132, 196), (14, 26, 56)), 'elf': ((92, 170, 120), (10, 40, 34)), 'goblin': ((196, 120, 56), (56, 18, 12)), 'dark': ((142, 92, 186), (28, 12, 46)), '': ((226, 120, 48), (60, 14, 14))}
NEAR = {'vines': .74, 'leech': .82, 'flame': .84, 'boots': .84}  # thin things are shown larger
DARK = {'steady': 13, 'leech': 13, 'bomb': 27, 'loot': 26}  # things that are nearly as black as their ground
SIZE = 384

folder, to = sys.argv[1:]
yy, xx = np.mgrid[0:SIZE, 0:SIZE]
far = np.clip(np.hypot(xx - SIZE / 2, yy - SIZE * .47) / (SIZE * .68), 0, 1)[..., None]
for name in sorted(os.listdir(folder)):
    card = name[:-4]
    if not name.endswith('.jpg') or card not in CARDS:
        continue
    im = Image.open(os.path.join(folder, name)).convert('RGB')
    cut = im.width * (1 - NEAR.get(card, .94)) / 2
    im = im.crop((round(cut), round(cut), round(im.width - cut), round(im.height - cut))).resize((SIZE, SIZE), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32)
    least = DARK.get(card, 38)
    dark = Image.new('L', (SIZE + 2, SIZE + 2), 255)  # the black ground: dark and joined to the edge
    dark.paste(Image.fromarray(((a.max(2) < least) * 255).astype(np.uint8)), (1, 1))
    ImageDraw.floodfill(dark, (0, 0), 128)
    ground = Image.fromarray(((np.asarray(dark)[1:-1, 1:-1] == 128) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6))
    k = np.asarray(ground).astype(np.float32)[..., None] / 255
    high, low = (np.array(c, np.float32) for c in GROUND[CARDS[card].get('tribe', '')])
    glow = high * (1 - far) ** 1.2 + low * (1 - (1 - far) ** 1.2)
    lit = 255 - (255 - a) * (255 - glow) / 255  # light over light
    halo = np.clip(1 - (a.max(2, keepdims=True) - least) / 50, 0, 1) * np.asarray(ground.filter(ImageFilter.GaussianBlur(9))).astype(np.float32)[..., None] / 255
    w = np.clip(np.maximum(k, halo), 0, 1)
    Image.fromarray(np.clip(a * (1 - w) + lit * w, 0, 255).astype(np.uint8)).save(os.path.join(to, name), quality=90)
