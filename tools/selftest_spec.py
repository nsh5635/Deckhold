"""spec_check / quantize_to_master 자체 시험. 임시 폴더에 가짜 그림을 만들어 검사함.
사용: python3 tools/selftest_spec.py   (기대와 결과가 다르면 종료 코드 1)"""
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

from palette_lib import load_palette, palette_rgb

HERE = os.path.dirname(os.path.abspath(__file__))
OLD_MAP = '/home/claude/realmblitz/art/maps_px/full_map_v5.png'


def unit_sheet(pal, n_colors=6, frames=2):
    """1px 외곽선(가장 어두운 색) + 몸통 색 여러 개, 높이 32px 캐릭터."""
    rgb = palette_rgb(pal)
    outline = rgb[39]                     # 000004 (가장 어두운 색)
    body = [rgb[i] for i in (46, 47, 40, 41, 43, 52, 48, 49, 12, 14, 3, 4, 5, 7, 8, 11, 13, 15, 0, 1)][:n_colors - 1]
    img = np.zeros((48, 48 * frames, 4), np.uint8)
    for f in range(frames):
        x0, y0, w, h = 48 * f + 17, 8, 14, 32
        img[y0:y0 + h, x0:x0 + w, :3] = outline
        img[y0:y0 + h, x0:x0 + w, 3] = 255
        inner = img[y0 + 1:y0 + h - 1, x0 + 1:x0 + w - 1]
        for k in range(inner.shape[0] * inner.shape[1]):
            inner[k // inner.shape[1], k % inner.shape[1], :3] = body[k % len(body)]
    return img


def run(args):
    p = subprocess.run([sys.executable, os.path.join(HERE, args[0])] + args[1:], capture_output=True, text=True)
    print('$ python3 tools/' + ' '.join(args))
    print(p.stdout.rstrip())
    if p.stderr.strip():
        print(p.stderr.rstrip())
    print('-> exit', p.returncode)
    return p.returncode


def main():
    pal = load_palette()
    d = tempfile.mkdtemp(prefix='deckhold_spec_')
    ok = unit_sheet(pal)
    Image.fromarray(ok).save(os.path.join(d, 'unit_valid.png'))
    off = ok.copy()
    off[20, 24, :3] = (1, 2, 3)              # 팔레트 밖 색 1픽셀
    Image.fromarray(off).save(os.path.join(d, 'unit_offpalette.png'))
    Image.fromarray(unit_sheet(pal, n_colors=17)).save(os.path.join(d, 'unit_17colours.png'))
    semi = ok.copy()
    semi[10:12, 20:22, 3] = 128              # 반투명 4픽셀
    Image.fromarray(semi).save(os.path.join(d, 'unit_semitransparent.png'))

    expect = {'unit_valid.png': 0}
    results = []
    for name in ['unit_valid.png', 'unit_offpalette.png', 'unit_17colours.png', 'unit_semitransparent.png']:
        rc = run(['spec_check.py', os.path.join(d, name), '--kind', 'unit'])
        results.append(rc == expect.get(name, 1))
    rc = run(['spec_check.py', d, '--kind', 'unit'])
    results.append(rc == 1)

    if os.path.exists(OLD_MAP):
        crop = Image.open(OLD_MAP).convert('RGBA').crop((0, 0, 240, 240))  # 24px 격자 10x10 칸
        src = os.path.join(d, 'map_crop_raw.png')
        crop.save(src)
        rc = run(['spec_check.py', src, '--kind', 'tile'])
        results.append(rc == 1)               # 원본은 팔레트 밖 색이 있어 FAIL 이어야 함
        q = os.path.join(d, 'map_crop_master64.png')
        run(['quantize_to_master.py', src, q])
        rc = run(['spec_check.py', q, '--kind', 'tile'])
        results.append(rc == 0)
        qd = os.path.join(d, 'map_crop_master64_dither.png')
        run(['quantize_to_master.py', src, qd, '--dither'])
        rc = run(['spec_check.py', qd, '--kind', 'tile'])
        results.append(rc == 0)
    else:
        print('SKIP map round trip: %s not found' % OLD_MAP)
    print('temp dir:', d)
    print('SELFTEST', 'OK' if all(results) else 'MISMATCH', results)
    return 0 if all(results) else 1


if __name__ == '__main__':
    sys.exit(main())
