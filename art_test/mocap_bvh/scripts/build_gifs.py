"""bunny_ears.gif, proud.gif (96x96 on grass x4, real mocap timing in 20-tps ticks, capped) and the side-by-side
'mocap stick figure | generated sprite' gifs."""
import sys, json, math
sys.path.insert(0, '/home/claude/deckhold/art_test/two_heads_duel'); sys.path.insert(0, '/home/claude/deckhold/art_test/mocap_bvh/scripts')
from common import grass, shadow, idle, text, FONT, BG, INK, HI
from PIL import Image, ImageDraw
import numpy as np
from bvh_to_keypoints import load_bvh, coco18
from make_poses import MOTIONS, LINES, lc

D = '/home/claude/deckhold/art_test/mocap_bvh/'
TICK = 50                 # ms, 20 ticks per second
TMIN, TMAX = 2, 10        # cap: 100..500 ms per frame
TARGET = 3000             # the 12-14 s performances are played ~4x faster: whole clip ~3 s, relative timing kept
def frames(name):
    st = Image.open(D + f'quant/{name}_strip_qo.png').convert('RGBA'); return [st.crop((96 * i, 0, 96 * i + 96, 96)) for i in range(st.width // 96)]
def timing(name):
    info = json.load(open(D + f'skel/{name}_keys.json'))
    real = [g for g in info['gaps_ms'][:-1]]
    speed = TARGET / sum(real)
    ticks = [int(min(max(round(g * speed / TICK), TMIN), TMAX)) for g in real] + [5]
    info['speed'] = speed
    return info, real, ticks
def save(ims, durs, path):
    pal = [im.convert('RGB').convert('P', palette=Image.ADAPTIVE, colors=255, dither=Image.Dither.NONE) for im in ims]
    pal[0].save(path, save_all=True, append_images=pal[1:], duration=durs, loop=0, disposal=1, optimize=False)

def stick_img(mo, t, height, size, k, ref_pel, foot_y):
    """raw projected mocap skeleton, ~0.6 of the cell tall, drawn at k x with 1-px-at-1x lines."""
    sc = size * 0.62 / height
    ox = size / 2 - mo['pelvis'][0, 0] * sc
    oy = foot_y - (mo['RIGHT LEG'][0, 1]) * sc
    im = Image.new('RGBA', (size * k, size * k), (30, 28, 36, 255)); d = ImageDraw.Draw(im)
    P = lambda q: ((ox + mo[q][t, 0] * sc) * k, (oy + mo[q][t, 1] * sc) * k)
    segs = sorted(LINES, key=lambda l: mo[l[0]][t, 2] + mo[l[1]][t, 2])
    hc = P('head_c'); r = 0.085 * height * sc * k
    d.ellipse([hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r], outline=(245, 245, 235, 255), width=max(1, k // 2))
    for a, c in segs: d.line([P(a), P(c)], fill=lc(a, c), width=max(1, k // 2 + 1))
    n = P('NOSE'); d.rectangle([n[0] - k / 2, n[1] - k / 2, n[0] + k / 2, n[1] + k / 2], fill=(255, 230, 60, 255))
    return im

if __name__ == '__main__':
    for name, out in (('bunny', 'bunny_ears.gif'), ('proud', 'proud.gif')):
        fr = frames(name); info, real, ticks = timing(name)
        base = Image.open(D + f'quant/{"sk" if name == "bunny" else "hum"}_base_qo.png').convert('RGBA')
        fy = base.getbbox()[3]; cx = (base.getbbox()[0] + base.getbbox()[2]) // 2
        ims, durs = [], []
        for f, tk in zip(fr, ticks):
            g = grass(96, 96, grid=False); shadow(ImageDraw.Draw(g), cx, fy); g.alpha_composite(f)
            ims.append(g.resize((384, 384), Image.NEAREST)); durs.append(tk * TICK)
        for j in range(4):
            g = grass(96, 96, grid=False); shadow(ImageDraw.Draw(g), cx, fy); g.alpha_composite(idle(base)[j % 2])
            ims.append(g.resize((384, 384), Image.NEAREST)); durs.append(250)
        save(ims, durs, D + out); print(out, len(ims), 'speed x%.2f' % (1 / info['speed']), 'ticks', ticks)
        # side by side: mocap stick | generated sprite (x4)
        b = load_bvh(D + MOTIONS[name]['bvh']); mo, meta = coco18(b, MOTIONS[name]['facing'], info['pitch'])
        ims2 = []
        for i, (f, t) in enumerate(zip(fr, info['frames'])):
            s = stick_img(mo, t, meta['height'], 96, 4, None, fy)
            g = grass(96, 96, grid=False); shadow(ImageDraw.Draw(g), cx, fy); g.alpha_composite(f); g = g.resize((384, 384), Image.NEAREST)
            c = Image.new('RGBA', (384 * 2 + 8, 384 + 28), BG); c.paste(s, (0, 28)); c.paste(g, (392, 28))
            d = ImageDraw.Draw(c)
            text(d, (4, 6), f'모션캡처 #{t}  {info["times"][i]:.2f}초  ({info["ticks20"][i]}틱)', INK)
            text(d, (396, 6), f'생성 {i + 1}/{len(fr)}  {ticks[i] * TICK}ms', HI)
            ims2.append(c)
        sbs = D + ('bunny_ears_side.gif' if name == 'bunny' else 'proud_side.gif')
        save(ims2, [tk * TICK for tk in ticks], sbs); print(sbs)
