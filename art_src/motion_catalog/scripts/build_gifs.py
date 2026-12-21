"""stick-figure gifs (NE view, real speed 30 fps, x3 nearest, blade trail over 4 frames).  python3 -I build_gifs.py OUTDIR"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
import figs, candidates as CD

W, H, S = 170, 160, 38.0
OX, OY = 85, 136
BG = (18, 20, 28)
NAMES = {'x_assembled': 'combo_x_assembled.gif', 'sword_attack': 'gif_2_sword_attack.gif',
         'heavy_d': 'gif_3_heavy_d.gif', 'heavy_b_d': 'gif_4_heavy_b_plus_d.gif'}

def frame(seq, f, title, c):
    im = Image.new('RGB', (W, H), BG); dr = ImageDraw.Draw(im); dr.fontmode = '1'
    dr.ellipse([OX - 22, OY - 5, OX + 22, OY + 5], outline=(55, 60, 75))
    for k in range(4, 0, -1):            # fading blade trail
        q = f - k
        if q < 0: continue
        a = 1 - k / 5.0
        g = figs.scr(seq['pts']['grip'][q], S, OX, OY); t = figs.scr(seq['pts']['tip'][q], S, OX, OY)
        col = tuple(int(BG[i] + (figs.MAG[i] - BG[i]) * a * 0.6) for i in range(3))
        dr.polygon([(float(g[0]), float(g[1])), (float(t[0]), float(t[1])),
                    tuple(float(v) for v in figs.scr(seq['pts']['tip'][q + 1], S, OX, OY)[:2]),
                    tuple(float(v) for v in figs.scr(seq['pts']['grip'][q + 1], S, OX, OY)[:2])], fill=col)
    figs.draw_pose(dr, seq, f, S, OX, OY, lw=2)
    figs.text(dr, (3, 2), title, (230, 230, 230))
    figs.text(dr, (3, H - 14), f'{seq["times"][f]:.2f}초', (140, 145, 160))
    for k, s in enumerate(seq['strokes']):
        if s['fh'] - 1 <= f <= s['fh'] + 3 and not s['label'].startswith(('복귀', '(준비)')):
            figs.text(dr, (W - 62, H - 14), s['label'][:2] + ' 타격!' if s['label'][0].isdigit() else '타격!', figs.STROKE_COL[k % 5])
    return im

def main(outdir):
    for c in CD.CANDS:
        if c['key'] not in NAMES: continue
        seq = CD.build(c); F = len(seq['times'])
        title = {'x_assembled': 'X베기 조합 (1.6초)', 'sword_attack': 'Sword_Attack', 'heavy_d': 'Sword_Heavy_D',
                 'heavy_b_d': 'Heavy_B + Heavy_D'}[c['key']]
        frames = [frame(seq, f, title, c).resize((W * 3, H * 3), Image.NEAREST) for f in range(F)]
        dur = [[30, 30, 40][i % 3] for i in range(F)]        # 33.3 ms average = 30 fps real time
        dur[-1] = 500
        out = os.path.join(outdir, NAMES[c['key']])
        frames[0].save(out, save_all=True, append_images=frames[1:], duration=dur, loop=0, disposal=1)
        # contact sheet of every 3rd frame for checking
        chk = Image.new('RGB', (W * 6, H * ((F + 17) // 18)), BG)
        for i, f in enumerate(range(0, F, 3)):
            chk.paste(frame(seq, f, title, c), ((i % 6) * W, (i // 6) * H))
        chk.save(os.path.join(outdir, 'work', 'chk_' + NAMES[c['key']].replace('.gif', '.png')))
        print(out, F, 'frames', round(sum(dur[:-1]) / 1000, 2), 's')

if __name__ == '__main__':
    main(sys.argv[1])
