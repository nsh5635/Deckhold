"""GIFs (x4 nearest, on 24-px grass, 20 ticks/s = 50 ms per tick): one per clip and facing + act.gif (comic sequence SW)."""
import json, math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fx_gob
import numpy as np
from PIL import Image, ImageDraw
O = '/home/claude/deckhold/game/art/units/goblin_warrior/'; D = '/home/claude/deckhold/art_src/units/goblin_warrior/'
M = json.load(open(O + 'unit.json'))
G1, G2, SH = (86, 142, 47, 255), (102, 150, 51, 255), (47, 117, 39, 255)
def grass(w, h):
    g = Image.new('RGBA', (w, h), G1); d = ImageDraw.Draw(g)
    for ty in range(h // 24 + 1):
        for tx in range(w // 24 + 1):
            if (tx + ty) % 2: d.rectangle([tx * 24, ty * 24, tx * 24 + 23, ty * 24 + 23], fill=G2)
    return g
def frames(clip, f, team='red'):
    st = Image.open(O + f'{clip}_{f}_{team}.png').convert('RGBA'); n = st.width // 96
    fx = Image.open(O + f'{clip}_{f}_fx.png').convert('RGBA') if M['clips'][clip][f]['fx'] else None
    out = []
    for i in range(n):
        im = st.crop((96 * i, 0, 96 * i + 96, 96))
        if fx: im.alpha_composite(fx.crop((96 * i, 0, 96 * i + 96, 96)))
        out.append(im)
    return out, M['clips'][clip][f]['durations_ticks'], M['clips'][clip][f]['feet_anchor']
def save(seq, path, size, k=4):
    """seq: list of (frame RGBA 96, (x, y) top-left on canvas, ticks, anchor)"""
    ims, durs = [], []
    for im, (x, y), t, (ax, ay) in seq:
        c = grass(*size); d = ImageDraw.Draw(c)
        d.ellipse([x + ax - 9, y + ay - 2, x + ax + 9, y + ay + 2], fill=SH)
        c.alpha_composite(im, (int(round(x)), int(round(y))))
        ims.append(c.convert('RGB').resize((size[0] * k, size[1] * k), Image.NEAREST)); durs.append(50 * t)
    ims[0].save(path, save_all=True, append_images=ims[1:], duration=durs, loop=0, disposal=1)
    return len(ims)
if __name__ == '__main__':
    for f in ('sw', 'ne'):
        for clip in M['clips']:
            fr, ticks, anc = frames(clip, f)
            seq = [(im, (0, 0), t, anc) for im, t in zip(fr, ticks)]
            if clip in ('fall', 'knockback', 'death'): seq[-1] = (seq[-1][0], (0, 0), 16, anc)    # hold the end
            reps = 3 if clip == 'spin' else 2 if clip == 'idle' else 1
            save(seq * reps, D + f'{clip}_{f}.gif', (96, 96))
    # act.gif: attack, attack, spin 2 turns drifting forward (SW = down-left), wobble+fall+stars, get up
    W, H = 216, 168; x, y = 112.0, 2.0
    seq = []
    base, _, anc = frames('idle', 'sw'); 
    for im in base * 2: seq.append((im, (x, y), 6, anc))
    for _ in range(2):
        fr, t, anc = frames('attack', 'sw'); seq += [(im, (x, y), tt + (2 if i == 6 else 0), anc) for i, (im, tt) in enumerate(zip(fr, t))]
    fr, t, anc = frames('spin', 'sw'); vx, vy = -0.88 * 2.4, 0.47 * 2.4
    for turn in range(2):
        for im, tt in zip(fr, t):
            seq.append((im, (x, y), tt, anc)); x += vx; y += vy
    fr, t, anc = frames('fall', 'sw')
    seq += [(im, (x, y), tt, anc) for im, tt in zip(fr, t)]
    raw, _, _ = frames('fall', 'sw') if False else (None, None, None)
    st = Image.open(O + 'fall_sw_red.png').convert('RGBA'); sit = [st.crop((96 * j, 0, 96 * j + 96, 96)) for j in (5, 6)]
    for i in range(10):                                  # dazed sit held: body sways 5/6, stars keep circling (fx made live, same code)
        body = sit[(i // 3) % 2].copy(); a = np.array(body)
        body.alpha_composite(Image.fromarray(fx_gob.stars(a, 3 + i)))
        seq.append((body, (x, y), 2, anc))
    fr, t, anc = frames('getup', 'sw'); seq += [(im, (x, y), tt, anc) for im, tt in zip(fr, t)]
    for im in base * 3: seq.append((im, (x, y), 8, anc))
    n = save(seq, D + 'act.gif', (W, H)); print('act frames', n, 'end pos', round(x), round(y))
