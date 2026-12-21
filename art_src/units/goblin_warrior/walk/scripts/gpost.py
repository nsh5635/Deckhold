"""Goblin walk post (same rules as goblin_warrior/scripts/post_gob.py, functions copied): raw frames -> master68
quantise -> goblin unit 15 colours -> despeckle -> inner 1px outline -> red strip (+ blue by swapping ff4433/b4144a).
python3 -I gpost.py sw ne   -> quant/walk_<f>_red.png, quant/walk_<f>_blue.png (game copies by gpublish.py)"""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.dirname(HERE) + '/'
sys.path.insert(0, '/home/claude/deckhold/tools'); sys.path.insert(1, '/home/claude/deckhold/art_src/units/goblin_warrior/scripts')
import numpy as np
from PIL import Image
from palette_lib import load_palette, allowed_colors, palette_rgb, oklab
from quantize_to_master import quantize
from postlib import despeckle, outline
PAL68 = palette_rgb(allowed_colors(load_palette(), 'unit'))
UNIT15 = ['1e1c24', '3c3c46', '504c51', '787882', 'c8c8be', 'e6e678', 'c8d76e', 'a0b94b', '789637', '5a732d',
          '965c38', '7c4933', '4c2728', 'ff4433', 'b4144a']
U_RGB = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in UNIT15], float); U_LAB = oklab(U_RGB)
BLUE = {'ff4433': '2f6bff', 'b4144a': '2a2fc0'}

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

def run(f, sel=None):
    d = D + f'raw/walk_{f}'; n = len(os.listdir(d)); sel = sel or list(range(n))
    fr = [to_unit(np.array(Image.open(f'{d}/f{i}.png').convert('RGBA'))) for i in sel]
    st = np.concatenate(fr, 1)
    Image.fromarray(st).save(D + f'quant/walk_{f}_red.png'); Image.fromarray(recolor(st, BLUE)).save(D + f'quant/walk_{f}_blue.png')
    cols = {tuple(p) for p in st[st[..., 3] > 0][:, :3]}
    print(f, 'frames', len(fr), 'colours', len(cols))

if __name__ == '__main__':
    for f in sys.argv[1:]: run(f)
