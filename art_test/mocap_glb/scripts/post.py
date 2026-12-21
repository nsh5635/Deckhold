"""(copied from mocap_bvh/scripts/post.py, paths and jobs changed for test 5)
Post: raw frames -> strip -> master68 quantise (repo tool) -> team colour (skeleton) + inner 1px outline (same as
two_heads_duel/post_fix.py). Also does the bases.  python3 post.py   (run after raw/<motion>/f*.png exist)"""
import subprocess, sys, os
import numpy as np
from PIL import Image
D = '/home/claude/deckhold/art_test/mocap_glb/'
Q = '/home/claude/deckhold/tools/quantize_to_master.py'
def recolor(a, m):
    rgb = a[..., :3]; out = a.copy()
    for s, d in m.items():
        s = tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)); d = tuple(int(d[i:i + 2], 16) for i in (0, 2, 4))
        msk = (rgb == s).all(-1) & (a[..., 3] > 0); out[msk, :3] = d
    return out
def outline(a):
    op = a[..., 3] > 0; p = np.pad(op, 1)
    b = op & ~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:])
    out = a.copy(); out[b, :3] = (0x1e, 0x1c, 0x24); return out
def despeckle(a, F=96, min_px=8):
    """drop small opaque islands (stray pixels/lines the generator left away from the body), per 96 frame."""
    from collections import deque
    out = a.copy(); H, W = a.shape[:2]; op = a[..., 3] > 0; seen = np.zeros_like(op); removed = 0
    for y in range(H):
        for x in range(W):
            if op[y, x] and not seen[y, x]:
                comp = []; dq = deque([(y, x)]); seen[y, x] = True
                while dq:
                    cy, cx = dq.popleft(); comp.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < H and 0 <= nx < W and op[ny, nx] and not seen[ny, nx] and nx // F == x // F:
                                seen[ny, nx] = True; dq.append((ny, nx))
                if len(comp) < min_px:
                    for cy, cx in comp: out[cy, cx] = 0
                    removed += len(comp)
    return out, removed
JOBS = [('walk', False, 'base/hum_ne.png', 'hum'), ('combo', False, 'base/hum_ne.png', 'hum'), ('zwalk', True, 'base/sk_sw.png', 'sk'), ('knock', True, 'base/sk_sw.png', 'sk')]
for name, team, base, bn in JOBS:
    fr = sorted(os.listdir(D + f'raw/{name}'), key=lambda s: int(s[1:-4]))
    ims = [Image.open(D + f'raw/{name}/{f}').convert('RGBA') for f in fr]
    st = Image.new('RGBA', (96 * len(ims), 96), (0, 0, 0, 0))
    for i, im in enumerate(ims): st.alpha_composite(im, (96 * i, 0))
    st.save(D + f'raw/{name}_strip.png')
    for src, tag in ((D + f'raw/{name}_strip.png', f'{name}_strip'), (D + base, f'{bn}_base')):
        q = D + f'quant/{tag}_q.png'
        subprocess.run([sys.executable, Q, src, q], check=True, capture_output=True)
        a = np.array(Image.open(q).convert('RGBA'))
        if team: a = recolor(a, {'c83c3c': 'ff4433', '8c2828': 'c83c3c'})
        a, rm = despeckle(a); print(tag, 'despeckled px', rm)
        a = outline(a); Image.fromarray(a).save(D + f'quant/{tag}_qo.png')
        n = len({tuple(x) for x in a[a[..., 3] > 0][:, :3]}); print(tag, n, 'colours')
