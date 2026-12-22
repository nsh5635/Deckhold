"""spec_check / quantize_to_master 자체 시험 (master68 규칙). 임시 폴더에 가짜 그림을 만들어 검사함.
사용: python3 tools/selftest_spec.py   (기대와 결과가 다르면 종료 코드 1)"""
import os
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

from palette_lib import PALETTE_JSON, hex_to_rgb, load_palette, palette_rgb

HERE = os.path.dirname(os.path.abspath(__file__))
OLD_MAP = os.environ.get('DECKHOLD_TEST_MAP', '/home/claude/realmblitz/art/maps_px/full_map_v5.png')


def unit_sheet(pal, n_colors=6, frames=2, height=48):
    """1px 외곽선(가장 어두운 색) + 몸통 색 여러 개, 기본 높이 48px 캐릭터."""
    rgb = palette_rgb(pal)
    outline = rgb[39]                     # 000004 (가장 어두운 색)
    body = [rgb[i] for i in (46, 47, 40, 41, 43, 52, 48, 49, 12, 14, 3, 4, 5, 7, 8, 11, 13, 15, 0, 1)][:n_colors - 1]
    img = np.zeros((96, 96 * frames, 4), np.uint8)
    for f in range(frames):
        x0, y0, w, h = 96 * f + 17, 3, 14, height
        img[y0:y0 + h, x0:x0 + w, :3] = outline
        img[y0:y0 + h, x0:x0 + w, 3] = 255
        inner = img[y0 + 1:y0 + h - 1, x0 + 1:x0 + w - 1]
        for k in range(inner.shape[0] * inner.shape[1]):
            inner[k // inner.shape[1], k % inner.shape[1], :3] = body[k % len(body)]
    return img


def solid(w, h, hexes):
    """w x h 불투명 그림을 hexes 색으로 줄무늬처럼 채움."""
    img = np.zeros((h, w, 4), np.uint8)
    img[..., 3] = 255
    for k in range(w * h):
        img[k // w, k % w, :3] = hex_to_rgb(hexes[k % len(hexes)])
    return img


def used_hex(path):
    a = np.array(Image.open(path).convert('RGBA'))
    v = a[a[..., 3] > 0][:, :3]
    return {'%02x%02x%02x' % tuple(c) for c in np.unique(v, axis=0)}


def run(args):
    p = subprocess.run([sys.executable, os.path.join(HERE, args[0])] + args[1:], capture_output=True, text=True, encoding="utf8", env=dict(os.environ, PYTHONUTF8="1"))
    print('$ python3 tools/' + ' '.join(args))
    print(p.stdout.rstrip())
    if p.stderr.strip():
        print(p.stderr.rstrip())
    print('-> exit', p.returncode)
    return p.returncode


def main():
    pal = load_palette()
    d = tempfile.mkdtemp(prefix='deckhold_spec_')
    ud = os.path.join(d, 'units')            # 유닛 그림만 (폴더 검사 시험용)
    os.makedirs(ud)
    ok = unit_sheet(pal)
    Image.fromarray(ok).save(os.path.join(ud, 'unit_valid.png'))
    off = ok.copy()
    off[20, 24, :3] = (1, 2, 3)              # 팔레트 밖 색 1픽셀
    Image.fromarray(off).save(os.path.join(ud, 'unit_offpalette.png'))
    Image.fromarray(unit_sheet(pal, n_colors=17)).save(os.path.join(ud, 'unit_17colours.png'))
    semi = ok.copy()
    semi[10:12, 20:22, 3] = 128              # 반투명 4픽셀
    Image.fromarray(semi).save(os.path.join(ud, 'unit_semitransparent.png'))

    fx_orange = pal[64]['hex']               # ff8a1e (fx 새 색, 유닛·타일·건물 금지)
    team_red = pal[61]['hex']                # ff4433 (팀 색)
    grass = [pal[i]['hex'] for i in (3, 4, 5, 7)]
    fxu = ok.copy()
    fxu[20, 24, :3] = hex_to_rgb(fx_orange)  # 유닛 몸통 1픽셀을 불 주황으로
    Image.fromarray(fxu).save(os.path.join(ud, 'unit_fxcolour.png'))
    fire = ['4c2728', 'c83c3c', 'ff4433', 'ff8a1e', 'e6b43c', 'fff1b0']
    Image.fromarray(solid(96, 48, fire)).save(os.path.join(d, 'fx_fire_valid.png'))
    Image.fromarray(solid(48, 48, fire + [grass[0]])).save(os.path.join(d, 'fx_grassgreen.png'))
    Image.fromarray(solid(48, 48, grass)).save(os.path.join(d, 'tile_valid.png'))
    Image.fromarray(solid(48, 48, grass + [team_red])).save(os.path.join(d, 'tile_teamcolour.png'))
    Image.fromarray(solid(72, 96, grass + [team_red])).save(os.path.join(d, 'building_teamcolour.png'))
    Image.fromarray(solid(72, 96, grass + [fx_orange])).save(os.path.join(d, 'building_fxcolour.png'))

    cases = [  # (파일, kind, 기대 종료 코드)
        ('unit_valid.png', 'unit', 0),
        ('unit_offpalette.png', 'unit', 1),
        ('unit_17colours.png', 'unit', 1),
        ('unit_semitransparent.png', 'unit', 1),
        ('unit_fxcolour.png', 'unit', 1),         # 유닛에 ff8a1e → FAIL
        ('fx_fire_valid.png', 'fx', 0),           # fx 에 ff8a1e → PASS
        ('fx_grassgreen.png', 'fx', 1),           # fx 에 fx16 밖 풀색 → FAIL
        ('tile_valid.png', 'tile', 0),
        ('tile_teamcolour.png', 'tile', 1),       # 타일에 팀 색 → FAIL
        ('building_teamcolour.png', 'building', 0),  # 건물에 팀 색 → PASS
        ('building_fxcolour.png', 'building', 1),    # 건물에 ff8a1e → FAIL
    ]
    results = []
    for name, kind, want in cases:
        rc = run(['spec_check.py', os.path.join(ud if name.startswith('unit_') else d, name), '--kind', kind])
        results.append(rc == want)
    rc = run(['spec_check.py', ud, '--kind', 'unit'])
    results.append(rc == 1)

    mixed = os.path.join(d, 'goblin_warrior')
    os.makedirs(mixed)
    idle = os.path.join(mixed, 'idle_ne_blue.png')
    effect = os.path.join(mixed, 'spin_ne_fx.png')
    Image.fromarray(ok).save(idle)
    Image.fromarray(unit_sheet(pal, height=24)).save(os.path.join(mixed, 'fall_ne_blue.png'))
    Image.fromarray(solid(96, 96, fire)).save(effect)
    Image.fromarray(solid(10, 10, grass)).save(os.path.join(mixed, 'preview.png'))
    results.append(run(['spec_check.py', mixed, '--kind', 'unit']) == 0)
    Image.fromarray(solid(96, 96, grass)).save(effect)
    results.append(run(['spec_check.py', effect, '--kind', 'unit']) == 1)
    Image.fromarray(solid(48, 48, fire)).save(effect)
    results.append(run(['spec_check.py', effect, '--kind', 'unit']) == 1)
    args = ['spec_check.py', idle, '--kind', 'unit']
    for size, height in [('small', 36), ('medium', 48), ('large', 57), ('huge', 66), ('giant', 90)]:
        Image.fromarray(unit_sheet(pal, height=height)).save(idle)
        results.append(run(args + ['--size-class', size]) == 0)
    for height in (47, 49):
        Image.fromarray(unit_sheet(pal, height=height)).save(idle)
        results.append(run(args) == 1)
    Image.fromarray(ok[:48, :48]).save(idle)
    results.append(run(args) == 1)
    light = ok.copy()
    light[:, 17, :3] = palette_rgb(pal)[46]
    Image.fromarray(light).save(idle)
    results.append(run(args) == 0)
    results.append(run(args + ['--strict-outline']) == 1)

    # --arena: 저장소에는 전장 파일을 만들지 않고, 임시 폴더에 palette.json 복사본 + arena_test.hex 를 둠
    ad = os.path.join(d, 'arena_pal')
    os.makedirs(ad)
    shutil.copy(PALETTE_JSON, os.path.join(ad, 'palette.json'))
    snow8 = ['6c223c', '427e69', '67aad6', '96a6a7', '80aed0', '9dbfdc', 'c3dfed', 'b7e5fb']
    with open(os.path.join(ad, 'arena_test.hex'), 'w') as f:
        f.write('# test arena\n' + '\n'.join(snow8) + '\n')
    tile_arena = os.path.join(d, 'arena', 'tile_arena.png')
    os.makedirs(os.path.dirname(tile_arena))
    Image.fromarray(solid(48, 48, grass + snow8[:3])).save(tile_arena)
    apal = os.path.join(ad, 'palette.json')
    results.append(run(['spec_check.py', tile_arena, '--kind', 'tile', '--palette', apal]) == 1)
    results.append(run(['spec_check.py', tile_arena, '--kind', 'tile', '--palette', apal, '--arena', 'test']) == 0)
    results.append(run(['spec_check.py', tile_arena, '--kind', 'unit', '--palette', apal, '--arena', 'test']) == 1)

    # quantize: 68색 전부 들어간 그림 → 기본은 0~63, --no-team 은 0~58, --kind fx 는 fx16 안에서만 나와야 함
    all68 = os.path.join(d, 'q_all68.png')
    Image.fromarray(solid(68, 4, [c['hex'] for c in pal])).save(all68)
    hex_by_idx = [c['hex'] for c in pal]
    fx16 = {c['hex'] for c in pal if c['fx16']}
    for flags, allowed, label in (([], set(hex_by_idx[:64]), 'default -> 0..63'),
                                  (['--no-team'], set(hex_by_idx[:59]), '--no-team -> 0..58'),
                                  (['--kind', 'tile'], set(hex_by_idx[:59]), '--kind tile -> 0..58'),
                                  (['--kind', 'fx'], fx16, '--kind fx -> fx16')):
        q = os.path.join(d, 'q_out_%s.png' % (flags[-1].strip('-') if flags else 'default'))
        run(['quantize_to_master.py', all68, q] + flags)
        u = used_hex(q)
        good = u <= allowed
        print('quantize %s: %d colours used, outside rule: %s -> %s' % (label, len(u), sorted(u - allowed) or 'none', 'OK' if good else 'BAD'))
        results.append(good)

    if os.path.exists(OLD_MAP):
        crop = Image.open(OLD_MAP).convert('RGBA').crop((0, 0, 240, 240))  # 24px 격자 10x10 칸
        src = os.path.join(d, 'map_crop_raw.png')
        crop.save(src)
        rc = run(['spec_check.py', src, '--kind', 'tile'])
        results.append(rc == 1)               # 원본은 팔레트 밖 색이 있어 FAIL 이어야 함
        q = os.path.join(d, 'map_crop_master68.png')
        run(['quantize_to_master.py', src, q, '--no-team'])   # 지형 = 팀 색 없이
        rc = run(['spec_check.py', q, '--kind', 'tile'])
        results.append(rc == 0)
        qd = os.path.join(d, 'map_crop_master68_dither.png')
        run(['quantize_to_master.py', src, qd, '--dither', '--no-team'])
        rc = run(['spec_check.py', qd, '--kind', 'tile'])
        results.append(rc == 0)
    else:
        print('SKIP map round trip: %s not found' % OLD_MAP)
    print('temp dir:', d)
    print('SELFTEST', 'OK' if all(results) else 'MISMATCH', results)
    return 0 if all(results) else 1


if __name__ == '__main__':
    sys.exit(main())
