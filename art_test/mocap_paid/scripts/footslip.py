"""Foot slip of a walk loop, measured on the sent skeletons and on generated (post-processed) sprites.
Foot detector: every opaque pixel below the hip line is assigned to the nearest sent leg polyline
(hip-knee-ankle-foot_tip, per side); pixels within 2.5 px of the sent blade (hilt..tip) or the sword hand are excluded.
Contact point of a foot = mean x of its opaque pixels in its bottom 2 rows, y = its bottom row.
World position = contact + frame * body travel per frame. Slip per step = |world(last planted) - world(first planted)|.
python3 -I footslip.py <strip.png> <keys.json> [label]"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
import paid as P

def seg_d(p, a, b):
    ab = b - a; t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1)

def feet(frame, kp):
    A = np.array(frame)[..., 3] > 0; X = P.kp_xy(kp)
    ys, xs = np.nonzero(A); pts = np.stack([xs + 0.5, ys + 0.5], 1)
    hipy = min(X['left_hip'][1], X['right_hip'][1]) + 2
    m = pts[:, 1] > hipy
    w = 'sword' if 'sword_hilt' in X else 'cleaver'; wr = 'right_wrist' if w == 'sword' else 'left_wrist'
    blade = seg_d(pts, X[w + '_hilt'], X[w + '_tip']) < 2.5
    hand = np.linalg.norm(pts - X[wr], axis=1) < 3.0
    pts = pts[m & ~blade & ~hand]
    D = {}
    for sd in ('left', 'right'):
        chain = [X[sd + '_hip'], X[sd + '_knee'], X[sd + '_ankle']] + ([X[sd + '_foot_tip']] if sd + '_foot_tip' in X else [])
        D[sd] = np.min([seg_d(pts, a, b) for a, b in zip(chain[:-1], chain[1:])], 0)
    out = {}
    for sd, other in (('left', 'right'), ('right', 'left')):
        q = pts[(D[sd] <= D[other]) & (D[sd] < 5)]
        if not len(q): out[sd] = X[sd + '_ankle']; continue
        yb = q[:, 1].max(); sel = q[q[:, 1] >= yb - 1.0]
        out[sd] = np.array([sel[:, 0].mean(), yb])
    return out

def measure(frames, kps, plan, vframe):
    """plan: {'left': [planted bool]*N, 'right': ...}"""
    N = len(frames); F = [feet(f, k) for f, k in zip(frames, kps)]
    res = {}
    for sd in ('left', 'right'):
        W = [F[i][sd] + vframe * i for i in range(N)]
        pl = plan[sd]
        # stance blocks (cyclic): start where planted and previous not planted
        starts = [i for i in range(N) if pl[i] and not pl[(i - 1) % N]]
        steps, per = [], []
        for s in starts:
            idx = [s]
            while pl[(idx[-1] + 1) % N] and len(idx) < N: idx.append(idx[-1] + 1)
            w = [F[j % N][sd] + vframe * j for j in idx]
            steps.append(float(np.linalg.norm(w[-1] - w[0])))
            per += [float(np.linalg.norm(b - a)) for a, b in zip(w[:-1], w[1:])]
        res[sd] = dict(step_slip=[round(x, 2) for x in steps], per_frame=[round(x, 2) for x in per], max_per_frame=round(max(per), 2),
                       contact=[F[i][sd].round(1).tolist() for i in range(N)])
    res['mean_step_slip'] = round(float(np.mean(res['left']['step_slip'] + res['right']['step_slip'])), 2)
    res['max_step_slip'] = round(float(max(res['left']['step_slip'] + res['right']['step_slip'])), 2)
    res['mean_per_frame'] = round(float(np.mean(res['left']['per_frame'] + res['right']['per_frame'])), 2)
    return res

def strip(path):
    st = Image.open(path).convert('RGBA'); return [st.crop((96 * i, 0, 96 * i + 96, 96)) for i in range(st.width // 96)]

if __name__ == '__main__':
    path, kj = sys.argv[1:3]; info = json.load(open(kj))
    plan = {sd: [r[sd.upper()]['planted'] for r in info['design']] for sd in ('left', 'right')}
    r = measure(strip(path), info['keypoints'], plan, np.array(info['body_screen_px_per_frame']))
    print(json.dumps({k: v for k, v in r.items() if k not in ('left', 'right')}), json.dumps({sd: {k: v for k, v in r[sd].items() if k != 'contact'} for sd in ('left', 'right')}))
