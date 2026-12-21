"""gifs for test 5 (x4 nearest, on grass) + measured foot slip of the generated walks.
Timeline is built per 20 Hz game tick (50 ms) and identical consecutive frames are merged."""
import sys, os, json, math
sys.path.insert(0, '/home/claude/deckhold/art_test/two_heads_duel'); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import grass, shadow, flash, hx, INK
from PIL import Image, ImageDraw
import numpy as np
import slip as SL
D = '/home/claude/deckhold/art_test/mocap_glb/'
TICK = 50
def strip(n):
    st = Image.open(D + f'quant/{n}_strip_qo.png').convert('RGBA'); return [st.crop((96 * i, 0, 96 * i + 96, 96)) for i in range(st.width // 96)]
def base(n): return Image.open(D + f'quant/{n}_base_qo.png').convert('RGBA')
def info(n): return json.load(open(D + f'skel/{n}_keys.json'))
def send(n): return json.load(open(D + f'skel/send_{n}.json'))
def save(ims, durs, path, k=4):
    # merge identical consecutive frames
    mi, md = [], []
    for im, du in zip(ims, durs):
        if mi and list(mi[-1].getdata()) == list(im.getdata()): md[-1] += du
        else: mi.append(im); md.append(du)
    pal = [m.resize((m.width * k, m.height * k), Image.NEAREST).convert('RGB').convert('P', palette=Image.ADAPTIVE, colors=255, dither=Image.Dither.NONE) for m in mi]
    pal[0].save(D + path, save_all=True, append_images=pal[1:], duration=md, loop=0, disposal=1, optimize=False)
    print(path, len(pal), 'frames', sum(md), 'ms')
    return mi, md
def feet_y(img): return img.getbbox()[3]

# ------------------------------------------------------------------ walk: measured feet + speed
def foot_points(frames, kps, ank=('left_ankle', 'right_ankle')):
    """per frame, per foot: contact point = bottom-most opaque pixels near the sent ankle (window +-4 x, -3..+7 y)."""
    out = {'L': [], 'R': []}
    for f, kp in zip(frames, kps):
        a = np.array(f)[..., 3] > 0; P = {j['label']: (j['x'] * 96, j['y'] * 96) for j in kp}
        for key, lab in zip('LR', ank):
            ax, ay = P[lab]; xs, ys = [], []
            for y in range(int(ay) - 3, min(96, int(ay) + 8)):
                for x in range(int(ax) - 4, int(ax) + 5):
                    if 0 <= x < 96 and a[y, x]: xs.append(x); ys.append(y)
            if not ys: out[key].append(np.array([ax, ay])); continue
            yb = max(ys); sel = [x for x, y in zip(xs, ys) if y >= yb - 1]
            out[key].append(np.array([float(np.mean(sel)), float(yb)]))
    return {k: np.array(v) for k, v in out.items()}

def walk_report(n):
    I = info(n); S = send(n); fr = strip(n + '')
    dt = I['cycle_s'] / len(fr); dirv = I['screen_dir']
    designed = SL.best_speed({k[0].upper(): np.array([[next(j for j in kp if j['label'] == k)['x'] * 96, next(j for j in kp if j['label'] == k)['y'] * 96] for kp in S['kp']]) for k in ('left_ankle', 'right_ankle')}, dirv, dt)
    fp = foot_points(fr, S['kp'])
    gen_best = SL.best_speed(fp, dirv, dt)
    at_design = SL.analyse(fp, designed[0], dirv, dt)
    cost = np.mean([np.mean(sorted(at_design[k]['world_step'])[:4]) for k in at_design])
    per_stance = np.mean([sum(sorted(at_design[k]['world_step'])[:4]) for k in at_design])
    rep = dict(speed_ground_px_s=round(designed[0], 1), body_px_per_key=round(designed[0] * dt * math.hypot(*dirv), 2),
               designed_slip_px_per_key=round(designed[1], 2), designed_slip_px_per_stance=round(designed[2], 2),
               generated_slip_px_per_key=round(float(cost), 2), generated_slip_px_per_stance=round(float(per_stance), 2),
               generated_best_speed=round(gen_best[0], 1), generated_best_slip_px_per_key=round(gen_best[1], 2),
               feet=dict(L=fp['L'].round(1).tolist(), R=fp['R'].round(1).tolist()))
    return rep, designed[0]

def walk_gif(n, path, start, panel=(192, 120), cycles=3):
    I = info(n); fr = strip(n); rep, v = walk_report(n)
    dirv = np.array(I['screen_dir']); T = I['cycle_s']; nk = len(fr)
    ticks = int(round(cycles * T * 1000 / TICK)); ims, durs = [], []
    fy = feet_y(fr[0])
    for t in range(ticks):
        s = t * TICK / 1000.0; k = int(s / (T / nk)) % nk
        pos = np.array(start, float) + dirv * v * s
        g = grass(*panel, grid=True, ox=0, oy=0); d = ImageDraw.Draw(g)
        x, y = int(round(pos[0])), int(round(pos[1]))
        shadow(d, x + 46, y + fy - 1); g.alpha_composite(fr[k], (x, y))
        ims.append(g); durs.append(TICK)
    save(ims, durs, path); return rep

# ------------------------------------------------------------------ timings
def key_ticks(n):
    """ticks (20 Hz) each key is shown, from the mocap key times; last key held 4 ticks."""
    t = info(n)['times']; tk = [round((b - a) * 20) for a, b in zip(t[:-1], t[1:])] + [4]
    return [max(1, x) for x in tk]

def single(n, path, base_n, hits=(), hold=2, tail_idle=6):
    fr = strip(n); B = base(base_n); tk = key_ticks(n); ims, durs = [], []
    fy = feet_y(B)
    for i, (f, k) in enumerate(zip(fr, tk)):
        g = grass(96, 96, grid=False); d = ImageDraw.Draw(g); shadow(d, 46, fy - 1); g.alpha_composite(f)
        ims.append(g); durs.append(TICK * (k + (hold if i in hits else 0)))
    g = grass(96, 96, grid=False); d = ImageDraw.Draw(g); shadow(d, 46, fy - 1); g.alpha_composite(B); ims.append(g); durs.append(TICK * tail_idle)
    save(ims, durs, path); return tk

# ------------------------------------------------------------------ scene: duel layout (skeleton above-right, human below-left)
W, Hh = 144, 216
HUM_O = (8, 108); SK_O = (26, 34)
def scene_gif(path):
    HW, HC, SK, SKB, HB = strip('walk'), strip('combo'), strip('knock'), base('sk'), base('hum')
    Iw = info('walk'); v = walk_report('walk')[1]; dirv = np.array(Iw['screen_dir']); T = Iw['cycle_s']
    walk_s = 2 * T                                      # two full cycles
    start = np.array(HUM_O, float) - dirv * v * walk_s
    hits = info('combo')['hit_key_index']
    ctk = key_ticks('combo'); kt = [round(x * 20) for x in info('knock')['times']]
    frames = []      # (human_img, human_pos, sk_img, sflash)
    sk_state = dict(img=SKB)
    # walk in (skeleton idle)
    for t in range(int(round(walk_s * 20))):
        s = t / 20; k = int(s / (T / 8)) % 8; pos = start + dirv * v * s
        frames.append((HW[k], (int(round(pos[0])), int(round(pos[1]))), SKB, False))
    frames += [(HB, HUM_O, SKB, False)] * 3
    knock_seq = []
    for i, (f, k) in enumerate(zip(HC, ctk)):
        if i in hits:
            first = (i == hits[0])
            ks = kt[:2] if first else kt[:8]     # hit 1: recoil only; hit 2: knock-down, ends lying (key 8 = sits up, left out here)
            sk_track = []
            for j in range(len(ks)):
                dur = (ks[j + 1] - ks[j]) if j + 1 < len(ks) else (3 if first else 30)
                sk_track += [SK[j]] * max(1, dur)
            if first: sk_track += [SKB]
            frames.append((f, HUM_O, frames[-1][2], True))          # flash
            frames += [(f, HUM_O, frames[-1][2], False)] * 2        # 2-frame hold
            knock_seq = sk_track
        for _ in range(k):
            sk = knock_seq.pop(0) if knock_seq else (frames[-1][2] if frames[-1][2] is not SKB or True else SKB)
            frames.append((f, HUM_O, sk, False))
    while knock_seq: frames.append((HB, HUM_O, knock_seq.pop(0), False))
    frames += [(HB, HUM_O, frames[-1][2], False)] * 20
    ims, durs = [], []
    for hf, hp, sf, fl in frames:
        g = grass(W, Hh, grid=False); d = ImageDraw.Draw(g)
        shadow(d, SK_O[0] + 50, SK_O[1] + feet_y(SKB) - 1); shadow(d, hp[0] + 44, hp[1] + feet_y(HB) - 1)
        g.alpha_composite(sf, SK_O)
        if fl: g.alpha_composite(flash(sf), SK_O)
        g.alpha_composite(hf, hp); ims.append(g); durs.append(TICK)
    mi, md = save(ims, durs, path)
    return dict(walk_ticks=int(round(walk_s * 20)), total_ticks=len(frames))

if __name__ == '__main__':
    R = {}
    R['walk'] = walk_gif('walk', 'human_walk.gif', start=(-14, 36), panel=(192, 120))
    R['zwalk'] = walk_gif('zwalk', 'skeleton_walk.gif', start=(112, -22), panel=(192, 120))
    R['combo_ticks'] = single('combo', 'human_combo.gif', 'hum', hits=info('combo')['hit_key_index'])
    R['knock_ticks'] = single('knock', 'skeleton_knockback.gif', 'sk')
    R['scene'] = scene_gif('scene.gif')
    json.dump(R, open(D + 'work/gif_report.json', 'w'), indent=1)
    for k in ('walk', 'zwalk'): print(k, {a: b for a, b in R[k].items() if a != 'feet'})
    print('combo ticks', R['combo_ticks'], 'knock ticks', R['knock_ticks'], R['scene'])
