"""Goblin warrior post: raw frames -> aligned 96x96 frames -> master68 quantise -> unit palette (15 colours) ->
despeckle -> inner 1px outline (1e1c24) -> strips per clip/facing/team + idle + fx overlays + unit.json data.
python3 -I scripts/post_gob.py"""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.dirname(HERE) + '/'
sys.path.insert(0, '/home/claude/deckhold/tools'); sys.path.insert(1, HERE)
import numpy as np
from PIL import Image
from palette_lib import load_palette, allowed_colors, palette_rgb, oklab
from quantize_to_master import quantize
from postlib import despeckle, outline        # copy of mocap_glb/scripts/post.py functions (that file runs on import)
import fx_gob
OUT = '/home/claude/deckhold/game/art/units/goblin_warrior/'
PAL68 = palette_rgb(allowed_colors(load_palette(), 'unit'))
UNIT15 = ['1e1c24', '3c3c46', '504c51', '787882', 'c8c8be', 'e6e678', 'c8d76e', 'a0b94b', '789637', '5a732d',
          '965c38', '7c4933', '4c2728', 'ff4433', 'b4144a']
U_RGB = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in UNIT15], float); U_LAB = oklab(U_RGB)
BLUE = {'ff4433': '2f6bff', 'b4144a': '2a2fc0'}

# ---------------------------------------------------------------- selection: (raw dir, frame) lists + ticks
def rf(d, i): return ('raw/' + d, i)
BASE = {'sw': ('base/sw.png', None), 'ne': ('base/ne.png', None)}
CLIPS = {
 'sw': {
  'attack':    dict(fr=[rf('attack_sw', i) for i in range(10)], ticks=[2, 2, 1, 2, 1, 1, 3, 2, 2, 3], hits=[6], loop=False,
                    src='UAL2 Sword_Heavy_B 0.00-0.50 s (9 keys) + base pose; club angle and right wrist set by hand'),
  'spin':      dict(fr=[rf('spin_rot', i) for i in range(8)], ticks=[1] * 8, hits=[0, 2, 4, 6], loop=True, align=True,
                    src='hand pose (arms wide, club out) -> rotate_image 8 facings (SW,S,SE,E,NE,N,NW,W) = one turn'),
  'fall':      dict(fr=[rf('fallget_sw', i) for i in (0, 1, 2, 3, 4, 5, 6, 5)], ticks=[3, 3, 3, 2, 1, 2, 4, 4], hits=[], loop=False,
                    src='hand wobble x3 + UAL2 IdleToLay 0.75/1.15/1.45/1.75 s (sit); last frame = sit again (dazed sway)', fx='stars', fx_from=5),
  'getup':     dict(fr=[rf('getup_sw', 0), rf('getup_sw', 1), rf('getup_sw', 2), BASE['sw']], ticks=[3, 3, 2, 3], hits=[], loop=False,
                    src='hand poses after KipUp key poses (squat spring -> airborne ta-da -> land) + base pose'),
  'hit':       dict(fr=[rf('hitknock_sw', i) for i in range(5)], ticks=[1, 1, 2, 2, 2], hits=[], loop=False,
                    src='UAL1 Hit_Chest 0.04-0.33 s x2.0'),
  'knockback': dict(fr=[rf('hitknock_sw', i) for i in (5, 6, 7, 8, 9, 10, 11, 11)], ticks=[1, 1, 1, 1, 2, 2, 3, 6], hits=[], loop=False,
                    src='UAL2 Hit_Knockback 0.06-0.55 s (7 keys), last key held; the 0.75 s key (head lifted) dropped'),
  'death':     dict(fr=[rf('death_sw', i) for i in (0, 1, 2, 3, 4, 5, 7, 7)], ticks=[2, 3, 2, 2, 2, 3, 4, 8], hits=[], loop=False,
                    src='UAL1 Death01 0.0-1.35 s; key 6 (head cut by the canvas) and key 8 (drawn sitting up) dropped, key 7 held'),
 },
 'ne': {
  'attack':    dict(fr=[rf('attack_ne', i) for i in range(10)], ticks=[2, 2, 1, 2, 1, 1, 3, 2, 2, 3], hits=[6], loop=False,
                    src='UAL2 Sword_Heavy_B 0.00-0.50 s (9 keys) + base pose; club angle and right wrist set by hand'),
  'spin':      dict(fr=[rf('spin_rot', i) for i in (4, 5, 6, 7, 0, 1, 2, 3)], ticks=[1] * 8, hits=[0, 2, 4, 6], loop=True, align=True,
                    src='same rotate_image turn as SW, started at the NE facing'),
  'fall':      dict(fr=[rf('fallget_ne', i) for i in (0, 1, 2, 3, 4, 5, 6, 5)], ticks=[3, 3, 3, 2, 1, 2, 4, 4], hits=[], loop=False,
                    src='hand wobble x3 + UAL2 IdleToLay 0.75/1.15/1.45/1.75 s', fx='stars', fx_from=5),
  'getup':     dict(fr=[rf('fallget_ne', 9), rf('fallget_ne', 8), rf('fallget_ne', 9), BASE['ne']], ticks=[3, 3, 2, 3], hits=[], loop=False,
                    src='hand poses (squat -> airborne -> land) + base pose; generated squat-spring key (fallget_ne f7) had a doubled club, replaced by the landing squat f9'),
  'hit':       dict(fr=[rf('hitknock_ne', i) for i in range(5)], ticks=[1, 1, 2, 2, 2], hits=[], loop=False, src='UAL1 Hit_Chest 0.04-0.33 s x2.0'),
  'knockback': dict(fr=[rf('hitknock_ne', i) for i in range(5, 13)], ticks=[1, 1, 1, 1, 2, 2, 3, 6], hits=[], loop=False,
                    src='UAL2 Hit_Knockback 0.06-0.75 s (8 keys), ends lying'),
  'death':     dict(fr=[rf('death_ne', i) for i in range(8)], ticks=[2, 3, 2, 2, 2, 3, 4, 8], hits=[], loop=False, src='UAL1 Death01 0.0-1.35 s'),
 }}
OVERRIDE = json.load(open(D + 'scripts/select_override.json')) if os.path.exists(D + 'scripts/select_override.json') else {}

def load(sel):
    p, i = sel
    return np.array(Image.open(D + (p if i is None else f'{p}/f{i}.png')).convert('RGBA'))

def feet_anchor(a):
    op = a[..., 3] > 0; ys = np.where(op.any(1))[0]; yb = ys[-1]
    xs = np.where(op[yb - 5:yb + 1].any(0))[0]
    return int(round((xs.min() + xs.max()) / 2)), int(yb)

def shift(a, dx, dy):
    out = np.zeros_like(a); H, W = a.shape[:2]
    ys, xs = slice(max(0, dy), min(H, H + dy)), slice(max(0, dx), min(W, W + dx))
    yo, xo = slice(max(0, -dy), min(H, H - dy)), slice(max(0, -dx), min(W, W - dx))
    out[ys, xs] = a[yo, xo]; return out

def to_unit(a):
    q = quantize(a, PAL68)
    op = q[..., 3] > 0; px = q[op][:, :3].astype(float)
    idx = ((oklab(px)[:, None, :] - U_LAB[None]) ** 2).sum(-1).argmin(1)
    q[op, :3] = U_RGB[idx].astype(np.uint8)
    q, _ = despeckle(q, F=q.shape[1], min_px=6)
    return outline(q)

def recolor(a, m):
    out = a.copy()
    for s, d in m.items():
        s = np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)]); d = [int(d[i:i + 2], 16) for i in (0, 2, 4)]
        msk = (a[..., :3] == s).all(-1) & (a[..., 3] > 0); out[msk, :3] = d
    return out

def strip(frames):
    return np.concatenate(frames, 1)

def idle(a):
    """2-frame breathing bob from the base: everything above the 7 feet rows moves down 1 px in frame B."""
    op = a[..., 3] > 0; yb = np.where(op.any(1))[0][-1]; cut = yb - 6
    b = np.zeros_like(a); b[cut:] = a[cut:]
    up = a[:cut]; m = up[..., 3] > 0
    tmp = np.zeros_like(a); tmp[1:cut + 1][m] = up[m]
    keep = tmp[..., 3] > 0; b[keep] = tmp[keep]
    return [a, outline(b)]

def main():
    os.makedirs(OUT, exist_ok=True); os.makedirs(D + 'quant', exist_ok=True)
    meta = {'unit': 'goblin_warrior', 'name_ko': '고블린 전사', 'frame_size': [96, 96], 'ticks_per_second': 20,
            'facings': ['sw', 'ne'], 'mirrored_in_game': {'se': 'sw (flip x)', 'nw': 'ne (flip x)'}, 'teams': ['red', 'blue'],
            'team_colors': {'red': ['ff4433', 'b4144a'], 'blue': ['2f6bff', '2a2fc0']}, 'palette': UNIT15, 'clips': {}, 'todo': ['walk'],
            'todo_notes': {'walk': 'TODO: not generated yet - waiting for the foot-sliding fix of the walk method (other agent). Planned source: UAL1 Jog_Fwd_Loop (motion_plan.md). Until then use idle.'}}
    report = {}
    for f in ('sw', 'ne'):
        base_raw = load(BASE[f]); ax, ay = feet_anchor(base_raw)
        base = to_unit(base_raw)
        fr_all = {'base': [base]}
        for name, c in CLIPS[f].items():
            sel = OVERRIDE.get(f'{name}_{f}', c['fr'])
            frames = []
            for s in sel:
                a = load(tuple(s))
                if c.get('align'):
                    x, y = feet_anchor(a); a = shift(a, ax - x, ay - y)
                frames.append(to_unit(a))
            fr_all[name] = frames
        fr_all['idle'] = idle(base)
        for name, frames in fr_all.items():
            if name == 'base':
                for team in ('red', 'blue'):
                    a = frames[0] if team == 'red' else recolor(frames[0], BLUE)
                    Image.fromarray(a).save(D + f'quant/base_{f}_{team}.png')
                continue
            st = strip(frames)
            for team in ('red', 'blue'):
                Image.fromarray(st if team == 'red' else recolor(st, BLUE)).save(OUT + f'{name}_{f}_{team}.png')
            c = CLIPS[f].get(name, dict(ticks=[10, 10], hits=[], loop=True, src='post: 2-frame breathing bob from the base (no generation)'))
            fxs = fx_gob.make(name, frames, c)
            if fxs is not None: Image.fromarray(strip(fxs)).save(OUT + f'{name}_{f}_fx.png')
            ticks = c['ticks']; start = np.cumsum([0] + ticks[:-1]).tolist()
            m = meta['clips'].setdefault(name, {})
            m[f] = {'file': {t: f'{name}_{f}_{t}.png' for t in ('red', 'blue')}, 'frames': len(frames), 'durations_ticks': ticks,
                    'total_ticks': int(sum(ticks)), 'loop': c['loop'], 'hit_frames': c['hits'], 'hit_ticks': [int(start[i]) for i in c['hits']],
                    'feet_anchor': [ax, ay], 'source': c['src'], 'fx': f'{name}_{f}_fx.png' if fxs is not None else None}
            ncol = len({tuple(p) for p in st[st[..., 3] > 0][:, :3]})
            report[f'{name}_{f}'] = ncol
    meta['clips']['spin']['note'] = 'loop: one turn = 8 frames = 8 ticks; move the unit forward while it plays (suggested 1 px/tick along the facing)'
    meta['clips']['fall']['note'] = 'wobble (0-2) -> plop (3-5) -> dazed sit (5-7); hold the last frame as long as the stun lasts, stars fx loop over frames 5-7'
    meta['sequence_special'] = ['spin (loop 2-3 turns, hit every quarter turn)', 'fall', 'getup']
    json.dump(meta, open(OUT + 'unit.json', 'w'), ensure_ascii=False, indent=1)
    print(json.dumps(report))

if __name__ == '__main__':
    main()
