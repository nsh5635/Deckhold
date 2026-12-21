"""Test 6 gifs (x4 nearest, tiled 24-px grass, 20 ticks/s = 50 ms per tick) + post-made blade trail layer.
python3 -I build6.py  -> walk.gif, zwalk.gif, slash.gif, slash_trail.gif, xcombo.gif, xcombo_trail.gif, loop_scene.gif,
quant/<m>_trail.png (trail-only layer strip), work/gif_report.json"""
import sys, os, json, math
sys.path.insert(0, '/home/claude/deckhold/art_test/two_heads_duel'); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import grass, shadow, hx, BG
from PIL import Image, ImageDraw
import numpy as np
import paid as P, footslip as FS
D = P.D; TICK = 50
TR = [hx('c8f6ff'), hx('fff1b0'), hx('f5f5eb')]           # fx16 colours: oldest -> newest
def strip(n): return FS.strip(D + f'quant/{n}_strip_qo.png')
def base(): return Image.open(D + 'quant/hum_base_qo.png').convert('RGBA')
def info(n): return json.load(open(D + f'skel/{n}_keys.json'))
def feet_y(img): return img.getbbox()[3]

def save(ims, durs, path, k=4):
    mi, md = [], []
    for im, du in zip(ims, durs):
        if mi and im.tobytes() == mi[-1].tobytes(): md[-1] += du
        else: mi.append(im); md.append(du)
    pal = [m.resize((m.width * k, m.height * k), Image.NEAREST).convert('RGB').convert('P', palette=Image.ADAPTIVE, colors=255, dither=Image.Dither.NONE) for m in mi]
    pal[0].save(D + path, save_all=True, append_images=pal[1:], duration=md, loop=0, disposal=1, optimize=False)
    print(path, len(pal), 'frames', sum(md), 'ms'); return mi, md

# ------------------------------------------------------------------ hard-pixel helpers
def line_px(a, b):
    a = np.array(a, float); b = np.array(b, float); n = int(max(abs(b - a)) + 1)
    return [tuple(int(v) for v in np.round(a + (b - a) * t)) for t in np.linspace(0, 1, n + 1)]
def trail_layer(tips, upto, start, size=96):
    """blade-tip trail from the stroke start to frame `upto`: newest segment white 2px, previous yellow, older ice 1px."""
    L = Image.new('RGBA', (size, size), (0, 0, 0, 0)); px = L.load()
    segs = list(range(start, upto))
    for age, j in enumerate(reversed(segs)):
        col = TR[2] if age == 0 else TR[1] if age == 1 else TR[0]
        offs = [(0, 0), (1, 0), (0, 1)] if age == 0 else [(0, 0), (1, 0)] if age == 1 else [(0, 0)]
        for (x, y) in line_px(tips[j], tips[j + 1]):
            for dx, dy in offs:
                if 0 <= x + dx < size and 0 <= y + dy < size: px[x + dx, y + dy] = col
    return L
def trail_frames(n):
    """trail only on the downward hit strokes (frames s0+1..s1 of each stroke); none on the lift / recovery.
    Occlusion: where the blade is on the far side of the body (z_blade 0 in the sent design) the trail is clipped by the
    body silhouette of that frame (the sprite's opaque pixels), so it passes behind the character."""
    I = info(n); tips = I['tip']; fr = strip(n); out = []
    far = [r.get('z_blade', 4) == 0 for r in I.get('frames3d', [{}] * len(tips))]
    for i in range(len(tips)):
        lay = None
        for s0, s1 in I['strokes']:
            if s0 < i <= s1:
                lay = trail_layer(tips, i, s0)
                if far[i] or far[i - 1]:
                    a = np.array(lay); m = np.array(fr[i])[..., 3] > 0; a[m] = 0; lay = Image.fromarray(a)
        out.append(lay)
    return out
def flash_star(d, c, r=5):
    pts = {(c[0], c[1])}
    for k in range(1, r + 1):
        for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)): pts.add((c[0] + dx, c[1] + dy))
    for dx in (-1, 1):
        for dy in (-1, 1): pts.add((c[0] + dx, c[1] + dy))
    rim = {(x + a, y + b) for x, y in pts for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))} - pts
    for p in rim: d.point(p, fill=BG)
    for p in pts: d.point(p, fill=TR[2])
def contact(n, i):
    I = info(n); h = np.array(I['hilt'][i]); t = np.array(I['tip'][i]); p = h + (t - h) * 0.9
    return (int(round(p[0])), int(round(p[1])))

# ------------------------------------------------------------------ walk
def walk_marks(n):
    """footprint marks: measured contact point (generated sprite) on each stance's first planted frame, in frame-0 coords."""
    I = info(n); fr = strip(n); V = np.array(I['body_screen_px_per_frame'])
    plan = {sd: [r[sd.upper()]['planted'] for r in I['design']] for sd in ('left', 'right')}
    F = [FS.feet(f, k) for f, k in zip(fr, I['keypoints'])]; N = len(fr); marks = []
    for sd in ('left', 'right'):
        for i in range(N):
            if plan[sd][i] and not plan[sd][(i - 1) % N]: marks.append((sd, F[i][sd] + V * i, i))
    return marks, F, plan
def mark(d, q, sd):
    x, y = int(round(q[0])), int(round(q[1])); col = (255, 230, 60, 255) if sd == 'left' else (255, 140, 60, 255)
    d.line([(x - 2, y + 1), (x + 2, y + 1)], fill=col)
def walk_gif(n, path, start, panel, cycles=3):
    I = info(n); fr = strip(n); V = np.array(I['body_screen_px_per_frame']); N = len(fr); tpf = I['ticks_per_frame']
    marks, F, plan = walk_marks(n); stride = V * N; ims, durs = [], []
    for c in range(cycles):
        for i in range(N):
            j = c * N + i; pos = np.array(start, float) + V * j
            g = grass(*panel, grid=True); d = ImageDraw.Draw(g)
            for cc in range(-1, cycles + 1):
                for sd, m, i0 in marks: mark(d, np.array(start) + m + stride * cc, sd)
            g.alpha_composite(fr[i], (int(round(pos[0])), int(round(pos[1]))))
            ims.append(g); durs.append(TICK * tpf)
    save(ims, durs, path)

# ------------------------------------------------------------------ attacks
def attack_gif(n, path, trail=False, hold=1, tail=6):
    I = info(n); fr = strip(n); B = base(); tk = I['ticks']; tl = trail_frames(n); ims, durs = [], []
    for i, f in enumerate(fr):
        g = grass(96, 96, grid=False); d = ImageDraw.Draw(g); shadow(d, 46, feet_y(B) - 1); g.alpha_composite(f)
        if trail and tl[i] is not None: g.alpha_composite(tl[i])
        ims.append(g); durs.append(TICK * (tk[i] + (hold if i in I['hit_key_index'] else 0)))
    g = grass(96, 96, grid=False); d = ImageDraw.Draw(g); shadow(d, 46, feet_y(B) - 1); g.alpha_composite(B); ims.append(g); durs.append(TICK * tail)
    save(ims, durs, path)
def trail_strip(n):
    tl = trail_frames(n); st = Image.new('RGBA', (96 * len(tl), 96), (0, 0, 0, 0))
    for i, l in enumerate(tl):
        if l is not None: st.alpha_composite(l, (96 * i, 0))
    st.save(D + f'quant/{n}_trail.png')

# ------------------------------------------------------------------ loop scene: walk in, slash, slash, X combo
def loop_scene(path):
    W, H = 168, 144
    Iw = info('walk'); fw = strip('walk'); V = np.array(Iw['body_screen_px_per_frame']); N = len(fw)
    B = base(); SK = Image.open('/home/claude/deckhold/art_test/mocap_glb/quant/sk_base_qo.png').convert('RGBA')
    end = np.array([30.0, 52.0]); nwalk = 2 * N; start = end - V * nwalk
    hs = info('slash'); hp = np.array(hs['tip'][hs['hit_key_index'][0]])          # where the slash's hit blade reaches
    SKO = (int(end[0] + hp[0] - 44), int(end[1] + hp[1] - 64))                     # skeleton body centre (44,64 in its canvas) there
    marks, _, _ = walk_marks('walk'); stride = V * N
    seq = []
    for j in range(nwalk):
        for _ in range(Iw['ticks_per_frame']): seq.append((fw[j % N], start + V * j, None, None))
    seq += [(B, end, None, None)] * 2
    hits = []
    for n in ('slash', 'slash', 'xcombo'):
        I = info(n); fr = strip(n); tl = trail_frames(n)
        for i, f in enumerate(fr):
            hit = i in I['hit_key_index']
            if hit: hits.append(len(seq))
            seq += [(f, end, contact(n, i) if hit else None, tl[i])]
            if hit: seq += [(f, end, None, tl[i])]                 # +1 tick hit-stop
            seq += [(f, end, None, tl[i])] * (I['ticks'][i] - 1)
        seq += [(B, end, None, None)] * (3 if n == 'slash' else 10)
    ims, durs = [], []
    for f, pos, fl, tl in seq:
        g = grass(W, H, grid=True); d = ImageDraw.Draw(g)
        g.alpha_composite(SK, SKO)
        x, y = int(round(pos[0])), int(round(pos[1]))
        g.alpha_composite(f, (x, y))
        if tl is not None: g.alpha_composite(tl, (x, y))
        if fl is not None: flash_star(ImageDraw.Draw(g), (fl[0] + x, fl[1] + y))   # at the blade's contact point (90% along the blade)
        ims.append(g); durs.append(TICK)
    chk = Image.new('RGBA', (W * 2 * len(hits), H * 2))
    for k, h in enumerate(hits): chk.paste(ims[h].resize((W * 2, H * 2), Image.NEAREST), (k * W * 2, 0))
    chk.save(D + 'work/chk_scene_hits.png')
    save(ims, durs, path)
    return dict(total_ticks=len(seq), walk_ticks=nwalk * Iw['ticks_per_frame'], hit_ticks=hits)

if __name__ == '__main__':
    R = {}
    walk_gif('walk', 'walk.gif', start=(-6, 52), panel=(192, 144))
    walk_gif('zwalk', 'zwalk.gif', start=(104, -16), panel=(192, 144))
    for n in ('slash', 'xcombo'):
        attack_gif(n, f'{n}.gif'); attack_gif(n, f'{n}_trail.gif', trail=True); trail_strip(n)
    R['scene'] = loop_scene('loop_scene.gif')
    for n in ('walk', 'zwalk'):
        I = info(n); plan = {sd: [r[sd.upper()]['planted'] for r in I['design']] for sd in ('left', 'right')}
        R[n + '_generated'] = FS.measure(strip(n), I['keypoints'], plan, np.array(I['body_screen_px_per_frame']))
        R[n + '_sent'] = I['sent_slip']
    json.dump(R, open(D + 'work/gif_report.json', 'w'), indent=1)
    print(json.dumps(R['scene']))
