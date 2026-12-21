"""catalog_sheet.png: 440x956 drawn at 1x, upscaled 3x NEAREST -> 1320x2868.  python3 -I build_sheet.py OUTDIR"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
import figs, candidates as CD

W, H = 440, 956
BG = (18, 20, 28); CELLBG = (28, 31, 42); GRID = (50, 54, 68); DIM = (150, 155, 170)
S = 38.0; CW = 55; CH = 104; TOP = 44; ROWH = 152

def fit(dr, t, maxw):
    f = figs.font()
    while f.getlength(t) > maxw and len(t) > 4: t = t[:-2] + '…'
    return t

def main(outdir):
    im = Image.new('RGB', (W, H), BG); dr = ImageDraw.Draw(im); dr.fontmode = '1'
    figs.text(dr, (4, 3), '칼 모션 목록 · 우리 편 시점(오른쪽 위를 봄)')
    figs.text(dr, (4, 17), '빨강', figs.RED); figs.text(dr, (30, 17), '오른쪽', DIM)
    figs.text(dr, (70, 17), '파랑', figs.BLUE); figs.text(dr, (96, 17), '왼쪽', DIM)
    figs.text(dr, (126, 17), '분홍', figs.MAG); figs.text(dr, (152, 17), '칼(오른손)', DIM)
    figs.text(dr, (218, 17), '노랑', figs.STROKE_COL[0]); figs.text(dr, (244, 17), '1번 칼끝길', DIM)
    figs.text(dr, (312, 17), '하늘', figs.STROKE_COL[1]); figs.text(dr, (338, 17), '2번', DIM)
    figs.text(dr, (366, 17), '주황', figs.STROKE_COL[2]); figs.text(dr, (392, 17), '3번', DIM)
    figs.text(dr, (4, 30), '◎ 잘 맞음 ○ 비슷함 △ 일부만 · 테두리=타격 장 · 시각=창 시작 기준', DIM)
    report = []
    for i, c in enumerate(CD.CANDS):
        seq = CD.build(c); y0 = TOP + i * ROWH
        dr.line([0, y0 - 2, W, y0 - 2], fill=GRID)
        figs.text(dr, (4, y0), fit(dr, f'{i + 1}. {c["mark"]} {c["title"]}', W - 8), (255, 255, 255))
        grip = '한손'
        figs.text(dr, (4, y0 + 13), fit(dr, f'{seq["dur"]:.2f}초 · {grip} · ' + c['desc'], W - 8), DIM)
        hit_txt = ' / '.join(f'{s["label"]} {seq["times"][s["fh"]]:.2f}초' for s in seq['strokes'])
        figs.text(dr, (4, y0 + 26), fit(dr, hit_txt, W - 8), (210, 210, 120))
        keys = CD.key_frames(seq, 8)
        hit_frames = {s['fh']: k for k, s in enumerate(seq['strokes'])}
        cy = y0 + 40
        row = Image.new('RGB', (W, CH), CELLBG)
        for j, f in enumerate(keys):
            cell = Image.new('RGB', (CW, CH), CELLBG); cd = ImageDraw.Draw(cell); cd.fontmode = '1'
            ox, oy = CW // 2, CH - 10
            cd.ellipse([ox - 14, oy - 3, ox + 14, oy + 3], outline=(55, 60, 75))
            figs.draw_pose(cd, seq, f, S, ox, oy)
            hk = [k for k, s in enumerate(seq['strokes']) if s['fh'] == f]
            cd.rectangle([0, 0, CW - 1, CH - 1], outline=figs.STROKE_COL[hk[0] % 5] if hk else GRID)
            figs.text(cd, (2, 1), f'{seq["times"][f]:.2f}', DIM)
            row.paste(cell, (j * CW, 0))
        rd = ImageDraw.Draw(row)
        for k, s in enumerate(seq['strokes']):          # whole blade-tip path of each stroke, on its hit cell (may run into the neighbours)
            if s['fh'] not in keys: continue
            j = keys.index(s['fh']); ox, oy = j * CW + CW // 2, CH - 10
            xy = [tuple(float(v) for v in figs.scr(seq['pts']['tip'][q], S, ox, oy)[:2]) for q in range(s['f0'], s['f1'] + 1)]
            figs.arrow(rd, xy, figs.STROKE_COL[k % 5], 1, 5)
            x0, y0p = xy[0]; rd.rectangle([x0 - 1, y0p - 1, x0 + 1, y0p + 1], outline=figs.STROKE_COL[k % 5])   # start mark
        im.paste(row, (0, cy))
        report.append((c['key'], [round(float(seq['times'][f]), 3) for f in keys]))
    im.save(os.path.join(outdir, 'work', 'catalog_sheet_1x.png'))
    im.resize((W * 3, H * 3), Image.NEAREST).save(os.path.join(outdir, 'catalog_sheet.png'))
    for r in report: print(r)

if __name__ == '__main__':
    main(sys.argv[1])
