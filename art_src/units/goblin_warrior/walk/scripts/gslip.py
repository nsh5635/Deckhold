"""Foot slip of the goblin walk, measured on the post-processed sprites (same detector as
art_test/mocap_paid/scripts/footslip.py, copied and adapted: legs hip-knee-ankle-foot, club blade and club hand excluded,
shield disc excluded). python3 -I gslip.py sw|ne  -> prints and writes work/slip_<f>.json, work/chk_feet_<f>.png"""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.dirname(HERE) + '/'
import numpy as np
from PIL import Image, ImageDraw
SZ = 96

def kxy(kp): return {j['label']: np.array([j['x'] * SZ, j['y'] * SZ]) for j in kp}
def seg_d(p, a, b):
    ab = b - a; t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1)

def feet(frame, kp):
    A = np.array(frame)[..., 3] > 0; X = kxy(kp)
    ys, xs = np.nonzero(A); pts = np.stack([xs + 0.5, ys + 0.5], 1)
    hipy = min(X['left_hip'][1], X['right_hip'][1]) + 2
    m = pts[:, 1] > hipy
    blade = seg_d(pts, X['club_hilt'], X['club_tip']) < 2.5
    hand = np.linalg.norm(pts - X['right_wrist'], axis=1) < 3.0
    shield = np.linalg.norm(pts - X['shield'], axis=1) < 5.0
    pts = pts[m & ~blade & ~hand & ~shield]
    Dd = {}
    for sd in ('left', 'right'):
        chain = [X[sd + '_hip'], X[sd + '_knee'], X[sd + '_ankle'], X[sd + '_foot']]
        Dd[sd] = np.min([seg_d(pts, a, b) for a, b in zip(chain[:-1], chain[1:])], 0)
    out = {}
    for sd, other in (('left', 'right'), ('right', 'left')):
        q = pts[(Dd[sd] <= Dd[other]) & (Dd[sd] < 5)]
        if not len(q): out[sd] = X[sd + '_foot']; continue
        yb = q[:, 1].max(); sel = q[q[:, 1] >= yb - 1.0]
        out[sd] = np.array([sel[:, 0].mean(), yb])
    return out

def measure(frames, kps, plan, vframe):
    N = len(frames); F = [feet(f, k) for f, k in zip(frames, kps)]; res = {}
    for sd in ('left', 'right'):
        pl = plan[sd]; starts = [i for i in range(N) if pl[i] and not pl[(i - 1) % N]]
        steps, per = [], []
        for s in starts:
            idx = [s]
            while pl[(idx[-1] + 1) % N] and len(idx) < N: idx.append(idx[-1] + 1)
            w = [F[j % N][sd] + vframe * j for j in idx]
            steps.append(float(np.linalg.norm(w[-1] - w[0])))
            per += [float(np.linalg.norm(b - a)) for a, b in zip(w[:-1], w[1:])]
        res[sd] = dict(step_slip=[round(x, 2) for x in steps], per_frame=[round(x, 2) for x in per], max_per_frame=round(max(per), 2),
                       contact=[F[i][sd].round(1).tolist() for i in range(N)])
    allst = res['left']['step_slip'] + res['right']['step_slip']; allpf = res['left']['per_frame'] + res['right']['per_frame']
    res['mean_step_slip'] = round(float(np.mean(allst)), 2); res['max_step_slip'] = round(float(max(allst)), 2)
    res['mean_per_frame'] = round(float(np.mean(allpf)), 2); res['max_per_frame'] = round(float(max(allpf)), 2)
    return res, F

if __name__ == '__main__':
    f = sys.argv[1]; path = sys.argv[2] if len(sys.argv) > 2 else D + f'quant/walk_{f}_red.png'
    info = json.load(open(D + f'skel/walk_{f}_keys.json'))
    st = Image.open(path).convert('RGBA'); frames = [st.crop((96 * i, 0, 96 * i + 96, 96)) for i in range(st.width // 96)]
    plan = {sd: [r[sd.upper()]['planted'] for r in info['design']] for sd in ('left', 'right')}
    r, F = measure(frames, info['keypoints'], plan, np.array(info['body_screen_px_per_frame']))
    json.dump(r, open(D + f'work/slip_{f}.json', 'w'))
    print(f, json.dumps({k: v for k, v in r.items() if k not in ('left', 'right')}), json.dumps({sd: {k: v for k, v in r[sd].items() if k != 'contact'} for sd in ('left', 'right')}))
    k = 4; S = Image.new('RGBA', (96 * len(frames) * k, 96 * k), (86, 142, 47, 255))
    for i, fr in enumerate(frames):
        S.alpha_composite(fr.resize((96 * k, 96 * k), Image.NEAREST), (96 * k * i, 0)); d = ImageDraw.Draw(S)
        for sd, c in (('left', (90, 180, 255)), ('right', (255, 140, 40))):
            x, y = F[i][sd] * k + [96 * k * i, 0]
            d.rectangle([x - 3, y - 3, x + 3, y + 3], outline=c, width=2)
            if plan[sd][i]: d.text((x - 3, y + 6), 'P', fill=c)
    S.crop((0, 40 * k, S.width, 96 * k)).save(D + f'work/chk_feet_{f}.png')
