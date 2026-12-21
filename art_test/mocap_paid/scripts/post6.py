"""Post (same rule as mocap_glb/scripts/post.py: master68 quantise with the repo tool -> drop tiny islands -> inner
1px outline 1e1c24; no hand painting). python3 -I post6.py walk slash xcombo [...]
Also writes quant/hum_base_qo.png (the base, same treatment)."""
import subprocess, sys, os
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paid as P
Q = '/home/claude/deckhold/tools/quantize_to_master.py'
def outline(a):
    op = a[..., 3] > 0; p = np.pad(op, 1)
    b = op & ~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:])
    out = a.copy(); out[b, :3] = (0x1e, 0x1c, 0x24); return out
def despeckle(a, F=96, min_px=8):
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
def run(name, src_dir=None):
    d = P.D + 'raw/' + (src_dir or name)
    fr = sorted(os.listdir(d), key=lambda s: int(s[1:-4]))
    ims = [Image.open(f'{d}/{f}').convert('RGBA') for f in fr]
    st = Image.new('RGBA', (96 * len(ims), 96), (0, 0, 0, 0))
    for i, im in enumerate(ims): st.alpha_composite(im, (96 * i, 0))
    st.save(P.D + f'raw/{name}_strip.png')
    jobs = [(P.D + f'raw/{name}_strip.png', f'{name}_strip')]
    if not os.path.exists(P.D + 'quant/hum_base_qo.png'): jobs.append(('/home/claude/deckhold/art_test/mocap_glb/base/hum_ne.png', 'hum_base'))
    for src, tag in jobs:
        q = P.D + f'quant/{tag}_q.png'
        subprocess.run([sys.executable, Q, src, q], check=True, capture_output=True)
        a = np.array(Image.open(q).convert('RGBA'))
        if name.startswith('zwalk') and tag != 'hum_base':   # skeleton team red, as mocap_glb/post.py
            rgb = a[..., :3]
            for s_, d_ in (('c83c3c', 'ff4433'), ('8c2828', 'c83c3c')):
                s_ = tuple(int(s_[i:i + 2], 16) for i in (0, 2, 4)); d_ = tuple(int(d_[i:i + 2], 16) for i in (0, 2, 4))
                msk = (rgb == s_).all(-1) & (a[..., 3] > 0); a[msk, :3] = d_
        a, rm = despeckle(a); a = outline(a); Image.fromarray(a).save(P.D + f'quant/{tag}_qo.png')
        print(tag, 'despeckled', rm, 'colours', len({tuple(x) for x in a[a[..., 3] > 0][:, :3]}))
if __name__ == '__main__':
    for n in sys.argv[1:]:
        if ':' in n: a, b = n.split(':'); run(a, b)
        else: run(n)
