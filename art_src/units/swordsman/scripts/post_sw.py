"""Swordsman package: approved NE clips (art_test/mocap_paid/quant, blue team, already master68 + outline) -> game format,
new generated clips (raw/<clip>/f*.png) -> master68 quantise -> unit 15 colours -> despeckle -> inner 1px outline,
red team by swapping the two team blues, idle = 2-frame breathing bob from the base, fx overlays from the trail layers,
unit.json (same schema as goblin_warrior + walk/attack_cycle fields). Every final file written atomically (tmp + rename).
python3 -I post_sw.py"""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.dirname(HERE) + '/'
sys.path.insert(0, '/home/claude/deckhold/tools'); sys.path.insert(1, '/home/claude/deckhold/art_src/units/goblin_warrior/scripts')
import numpy as np
from PIL import Image
from palette_lib import load_palette, allowed_colors, palette_rgb, oklab
from quantize_to_master import quantize
from postlib import despeckle, outline          # safe copy (art_test/mocap_glb/scripts/post.py runs work on import)
OUT = '/home/claude/deckhold/game/art/units/swordsman/'
MP = '/home/claude/deckhold/art_test/mocap_paid/'
PAL68 = palette_rgb(allowed_colors(load_palette(), 'unit'))
# swordsman colours as approved (blue team); the tunic uses exactly the two team blues 2f6bff / 2a2fc0
UNIT_BLUE = ['1e1c24', '2a2fc0', '2f6bff', '3c3c46', '5e626b', '787882', '7c4933', '8c2828', '965c38', 'aa7828',
             'c83c3c', 'c8c8be', 'e6b43c', 'f5f5eb', 'f7d6a0']
U_RGB = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in UNIT_BLUE], float); U_LAB = oklab(U_RGB)
TO_RED = {'2f6bff': 'ff4433', '2a2fc0': 'b4144a'}
TO_BLUE = {v: k for k, v in TO_RED.items()}

def save(img, path):
    """atomic: write <path>.tmp (not matching *.png / *.json globs) then rename."""
    tmp = path + '.tmp'
    if isinstance(img, (dict, list)):
        with open(tmp, 'w') as f: json.dump(img, f, ensure_ascii=False, indent=1)
    else:
        Image.fromarray(img).save(tmp, format='PNG')
    os.replace(tmp, path)

def recolor(a, m):
    out = a.copy()
    for s, d in m.items():
        s = np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)]); d = [int(d[i:i + 2], 16) for i in (0, 2, 4)]
        msk = (a[..., :3] == s).all(-1) & (a[..., 3] > 0); out[msk, :3] = d
    return out

def to_unit(a):
    q = quantize(a, PAL68)
    op = q[..., 3] > 0; px = q[op][:, :3].astype(float)
    idx = ((oklab(px)[:, None, :] - U_LAB[None]) ** 2).sum(-1).argmin(1)
    q[op, :3] = U_RGB[idx].astype(np.uint8)
    q, _ = despeckle(q, F=q.shape[1], min_px=6)
    return outline(q)

def feet_anchor(a):
    op = a[..., 3] > 0; ys = np.where(op.any(1))[0]; yb = ys[-1]
    xs = np.where(op[yb - 5:yb + 1].any(0))[0]
    return int(round((xs.min() + xs.max()) / 2)), int(yb)

def split(st): return [st[:, 96 * i:96 * i + 96] for i in range(st.shape[1] // 96)]
def load(p): return np.array(Image.open(p).convert('RGBA'))

def idle(a):
    """2-frame breathing bob from the base: everything above the 7 feet rows moves down 1 px in frame B."""
    op = a[..., 3] > 0; yb = np.where(op.any(1))[0][-1]; cut = yb - 6
    b = np.zeros_like(a); b[cut:] = a[cut:]
    up = a[:cut]; m = up[..., 3] > 0
    tmp = np.zeros_like(a); tmp[1:cut + 1][m] = up[m]
    keep = tmp[..., 3] > 0; b[keep] = tmp[keep]
    return [a, outline(b)]

def raw(clip, idxs):
    return [to_unit(load(D + f'raw/{clip}/f{i}.png')) for i in idxs]

SEL = json.load(open(D + 'scripts/select.json')) if os.path.exists(D + 'scripts/select.json') else {}

def main():
    os.makedirs(OUT, exist_ok=True); os.makedirs(D + 'quant', exist_ok=True)
    base = load(MP + 'quant/hum_base_qo.png')
    ax, ay = feet_anchor(load('/home/claude/deckhold/art_test/mocap_glb/base/hum_ne.png'))
    C = {}   # name -> (frames (blue), clip meta, fx frames or None)
    C['walk'] = (split(load(MP + 'quant/walk_strip_qo.png')), dict(ticks=[2] * 8, hits=[], loop=True,
        src='UAL2 Walk_Fwd_Loop timing/upper body, ankles from the no-slide stance formula (24 px/s, 8 frames x 2 ticks), art_test/mocap_paid walk (approved)'), None)
    C['attack'] = (split(load(MP + 'quant/slash_strip_qo.png')), dict(ticks=[2, 3, 2, 1, 2, 2, 3, 3, 4], hits=[4], loop=False,
        src='UAL1 Sword_Attack 0-1.3 s (9 keys), blade path authored in 3D and projected (attacks3d.py), art_test/mocap_paid slash v4 (approved)'),
        split(load(MP + 'quant/slash_trail.png')))
    C['special'] = (split(load(MP + 'quant/xcombo_strip_qo.png')), dict(ticks=[2, 3, 2, 2, 2, 1, 1, 1, 2, 2, 2, 2, 3], hits=[3, 8], loop=False,
        src='X combo: UAL1 Sword_Attack 0-0.53 s -> raise (Sword_Attack 0.70 + UAL2 Sword_Heavy_D 0.383 mix) -> Sword_Heavy_D 0.55-2.3 s; 3D blade path, art_test/mocap_paid xcombo v4 (approved)'),
        split(load(MP + 'quant/xcombo_trail.png')))
    C['idle'] = (idle(base), dict(ticks=[10, 10], hits=[], loop=True, src='post: 2-frame breathing bob from the approved base (no generation)'), None)
    # generated reaction clips (if present)
    for name, d in SEL.items():
        fr = []
        for s in d['fr']:
            if s == 'base': fr.append(base.copy())
            else: cl, i = s.split(':'); fr.append(raw(cl, [int(i)])[0])
        C[name] = (fr, d, None)
    meta = {'unit': 'swordsman', 'name_ko': '검사', 'frame_size': [96, 96], 'ticks_per_second': 20, 'facings': ['ne'],
            'mirrored_in_game': {'nw': 'ne (flip x)'}, 'teams': ['red', 'blue'],
            'team_colors': {'red': ['ff4433', 'b4144a'], 'blue': ['2f6bff', '2a2fc0']},
            'palette': [TO_RED.get(c, c) for c in UNIT_BLUE], 'clips': {},
            'walk_speed_px_per_s': 24, 'walk_step_every_ticks': 2, 'attack_cycle': ['attack', 'attack', 'special']}
    report = {}
    for name, (frames, c, fx) in C.items():
        st = np.concatenate(frames, 1)
        save(st, OUT + f'{name}_ne_blue.png'); save(recolor(st, TO_RED), OUT + f'{name}_ne_red.png')
        if fx is not None: save(np.concatenate(fx, 1), OUT + f'{name}_ne_fx.png')
        ticks = c['ticks']; start = np.cumsum([0] + ticks[:-1]).tolist()
        assert len(ticks) == len(frames), name
        meta['clips'][name] = {'ne': {'file': {'red': f'{name}_ne_red.png', 'blue': f'{name}_ne_blue.png'}, 'frames': len(frames),
            'durations_ticks': ticks, 'total_ticks': int(sum(ticks)), 'loop': c['loop'], 'hit_frames': c['hits'],
            'hit_ticks': [int(start[i]) for i in c['hits']], 'feet_anchor': [ax, ay], 'source': c['src'],
            'fx': f'{name}_ne_fx.png' if fx is not None else None}}
        cols = {tuple(p) for p in st[st[..., 3] > 0][:, :3]}
        report[name] = dict(n=len(frames), colours=len(cols), red_left_in_blue=int(sum(1 for p in cols if '%02x%02x%02x' % p in TO_BLUE)))
    # south-west (front) base: only idle so far (post, no generation)
    if os.path.exists(D + 'base/sw.png'):
        braw = load(D + 'base/sw.png'); sx, sy = feet_anchor(braw); bsw = to_unit(braw)
        save(bsw, D + 'quant/base_sw_blue.png')
        st = np.concatenate(idle(bsw), 1)
        save(st, OUT + 'idle_sw_blue.png'); save(recolor(st, TO_RED), OUT + 'idle_sw_red.png')
        meta['clips']['idle']['sw'] = {'file': {'red': 'idle_sw_red.png', 'blue': 'idle_sw_blue.png'}, 'frames': 2, 'durations_ticks': [10, 10],
            'total_ticks': 20, 'loop': True, 'hit_frames': [], 'hit_ticks': [], 'feet_anchor': [sx, sy],
            'source': 'post: 2-frame breathing bob from the south-west base (rotate_image of the NE base -> pixflux img2img, 15-colour palette)', 'fx': None}
        meta['facings_partial'] = {'sw': ['idle']}
        meta['mirrored_in_game']['se'] = 'sw (flip x) - idle only so far'
        cols = {tuple(p) for p in st[st[..., 3] > 0][:, :3]}
        report['idle_sw'] = dict(n=2, colours=len(cols), red_left_in_blue=int(sum(1 for p in cols if '%02x%02x%02x' % p in TO_BLUE)))
    meta['clips']['walk']['note'] = 'loop 8 frames x 2 ticks = 0.8 s; move the unit only when the frame changes: 2.4 ground px every 2 ticks (24 px/s)'
    meta['clips']['attack']['note'] = 'fx = blade trail overlay (draw above the unit), frames 2-4 only'
    meta['clips']['special']['note'] = 'X combo, two hits 7 ticks apart; fx = blade trail overlay, frames 2-4 and 6-9'
    if 'knockback' in meta['clips']: meta['clips']['knockback']['note'] = 'ends lying on the back; hold the last frame'
    if 'death' in meta['clips']: meta['clips']['death']['note'] = 'ends lying; hold the last frame'
    todo = [k for k in ('hit', 'knockback', 'death') if k not in meta['clips']] + ['sw facing (front base + all clips)']
    meta['todo'] = todo
    meta['todo_notes'] = {'sw facing (front base + all clips)': 'south-west: base + rig (art_src/units/swordsman/skel/rig_sw.json, est_sw.json) + idle only; walk, attack, special, hit, knockback, death for sw are not made yet - until then an enemy swordsman has no sw clips'}
    save(meta, OUT + 'unit.json')
    print(json.dumps(report), 'anchor', ax, ay)

if __name__ == '__main__':
    main()
