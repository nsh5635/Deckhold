"""outline + despeckle copied from art_test/mocap_glb/scripts/post.py (that script runs its jobs on import)."""
import numpy as np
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
