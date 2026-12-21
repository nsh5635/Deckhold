"""foot slip of a walk loop: planted-foot drift in world px when the sprite translates at the stride speed.
python3 -I slip.py walk|zwalk  -> uses skel/<m>_keys.json (sent keypoints). Generated frames: slip_gen() in build_gifs."""
import sys, json, math, numpy as np
D = '/home/claude/deckhold/art_test/mocap_glb/'
def analyse(ank, speed, dirv, dt):
    """ank: {'L': [n,2], 'R': [n,2]} screen px per key (loop); speed ground px/s; returns per-foot stance drift list."""
    n = len(ank['L']); res = {}
    off = np.array([dirv[0], dirv[1]]) * speed * dt                    # body moves this much per key
    for k, A in ank.items():
        W = np.array([A[i] + off * i for i in range(n)] + [A[0] + off * n])   # world, incl. wrap frame
        # planted = the keys where the foot moves least in world: consecutive steps with world step < 40% of body step
        step = np.linalg.norm(np.diff(W, axis=0), axis=1)
        res[k] = dict(world_step=[round(float(s), 2) for s in step], body_step=round(float(np.linalg.norm(off)), 2))
    return res
if __name__ == '__main__':
    m = sys.argv[1]; d = json.load(open(D + f'skel/{m}_keys.json'))
    lab = ('left_ankle', 'right_ankle')
    ank = {k[0].upper(): np.array([[next(j for j in kp if j['label'] == k)['x'] * 96, next(j for j in kp if j['label'] == k)['y'] * 96] for kp in d['keypoints']]) for k in lab}
    dt = d['cycle_s'] / len(d['keypoints'])
    print(m, 'speed ground px/s %.1f' % d['walk_speed_ground_px_s'], 'per key %.2f' % (d['walk_speed_ground_px_s'] * dt), json.dumps(analyse(ank, d['walk_speed_ground_px_s'], d['screen_dir'], dt)))

def best_speed(ank, dirv, dt, lo=0, hi=40):
    """speed (ground px/s) that minimises the planted-foot drift: per foot the 4 smallest world steps of 8 (stance
    covers ~60% of the cycle). Returns (speed, mean drift px per key in stance, total drift per stance px)."""
    best = None
    for s in np.arange(lo, hi, 0.1):
        r = analyse(ank, s, dirv, dt); cost = []
        for k in r: cost += sorted(r[k]['world_step'])[:4]
        c = float(np.mean(cost))
        if best is None or c < best[1]: best = (float(s), c, float(np.mean([sum(sorted(r[k]['world_step'])[:4]) for k in r])))
    return best
if __name__ == '__main__':
    print('best speed %.1f ground px/s, stance drift %.2f px/key, %.2f px per stance' % best_speed(ank, d['screen_dir'], dt))
