"""gifs (x4 nearest, 24-px grass, 50 ms = 1 tick) for the new clips.
swordsman: hit_ne, knockback_ne, death_ne, idle_sw (art_src/units/swordsman/*.gif)
goblin walk: walk_sw, walk_ne moving at the real speed (position changes only when the frame changes), 3 cycles
(art_src/units/goblin_warrior/walk/walk_<f>.gif). python3 -I gifs.py"""
import json, math
import numpy as np
from PIL import Image, ImageDraw
SW = '/home/claude/deckhold/game/art/units/swordsman/'; GB = '/home/claude/deckhold/game/art/units/goblin_warrior/'
D = '/home/claude/deckhold/art_src/units/swordsman/'; GW = '/home/claude/deckhold/art_src/units/goblin_warrior/walk/'
G1, G2 = (86, 142, 47, 255), (102, 150, 51, 255)
def grass(w, h, ox=0, oy=0):
    g = Image.new('RGBA', (w, h), G1); d = ImageDraw.Draw(g)
    for ty in range(-2, h // 24 + 3):
        for tx in range(-2, w // 24 + 3):
            if (tx + ty) % 2: d.rectangle([tx * 24 - ox, ty * 24 - oy, tx * 24 + 23 - ox, ty * 24 + 23 - oy], fill=G2)
    return g
def frames(path):
    st = Image.open(path).convert('RGBA'); return [st.crop((96 * i, 0, 96 * i + 96, 96)) for i in range(st.width // 96)]
def save(ims, durs, out, k=4):
    ims = [i.convert('RGB').resize((i.width * k, i.height * k), Image.NEAREST) for i in ims]
    ims[0].save(out, save_all=True, append_images=ims[1:], duration=durs, loop=0, disposal=1)

def clip_gif(unit_dir, meta, clip, f, out, team='blue', crop=(4, 20, 92, 96), hold_end=10):
    c = meta['clips'][clip][f]; fr = frames(unit_dir + c['file'][team])
    fx = frames(unit_dir + c['fx']) if c.get('fx') else None
    ims, durs = [], []
    if not c['loop']:
        base = frames(unit_dir + meta['clips']['idle'][f]['file'][team])[0]; g = grass(96, 96); g.alpha_composite(base); ims.append(g.crop(crop)); durs.append(300)
    for i, (im, t) in enumerate(zip(fr, c['durations_ticks'])):
        g = grass(96, 96); g.alpha_composite(im)
        if fx: g.alpha_composite(fx[i])
        ims.append(g.crop(crop)); durs.append(50 * t)
    if not c['loop']: durs[-1] += 50 * hold_end
    save(ims, durs, out)

def walk_gif(f, out, cycles=3):
    meta = json.load(open(GB + 'unit.json')); c = meta['clips']['walk'][f]; fr = frames(GB + c['file']['red'])
    k = json.load(open(GW + f'skel/walk_{f}_keys.json')); v = np.array(k['body_screen_px_per_frame'])
    n = len(fr) * cycles; W, H = 200, 120
    start = np.array([W - 70.0, 10.0]) if f == 'sw' else np.array([10.0, 39.0])
    ims, durs = [], []
    for j in range(n):
        p = start + v * j; ox, oy = int(round(p[0])), int(round(p[1]))
        g = grass(W, H); g.alpha_composite(fr[j % len(fr)], (ox, oy - 10)); ims.append(g); durs.append(50 * c['durations_ticks'][j % len(fr)])
    save(ims, durs, out, k=3)

if __name__ == '__main__':
    M = json.load(open(SW + 'unit.json'))
    for clip in ('hit', 'knockback', 'death'): clip_gif(SW, M, clip, 'ne', D + f'{clip}_ne.gif')
    clip_gif(SW, M, 'idle', 'sw', D + 'idle_sw.gif', crop=(4, 16, 92, 92))
    for f in ('sw', 'ne'): walk_gif(f, GW + f'walk_{f}.gif')
    print('ok')
