"""skel/<m>_keys.json -> skel/send_<m>.json {rig, first, kp}. First frame = the base image's own estimate positions,
draw order (z) from the retarget of the clip's frame 0 (same scale as the motion's z)."""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_poses as mp
D = mp.D
for m in sys.argv[1:]:
    info, pa, rx, M, mo, sp = mp.run(m)
    z0 = {}
    kp0 = None
    import numpy as np
    wdep = float(mo['w_mid'][0, 2] - mo['pelvis'][0, 2])
    # frame-0 z by the same rule
    for t in [0]:
        pass
    k0 = info['keypoints'][0] if info['frames'][0] == 0 else None
    z0 = {j['label']: j['z_index'] for j in (json.load(open(D + f'skel/{m}_keys.json'))['keypoints'][0])}
    # recompute z for frame 0 exactly
    kpz, _ = mp.rig_pose(pa[0], sp, (np.array([0, 1.0]), 1.0), wdep, M['axes'][3], None)
    z0 = {j['label']: j['z_index'] for j in kpz}
    first = [{'label': j['label'], 'x': j['x'], 'y': j['y'], 'z_index': z0[j['label']]} for j in sp['est']]
    order = sp['order']; first = sorted(first, key=lambda j: order.index(j['label']))
    rig = sp['rig']
    names = {r['name'] for r in rig}
    assert all({j['label'] for j in kp} == names for kp in info['keypoints']) and {j['label'] for j in first} == names
    wr, wj = sp['weapon']
    hr = sp['head_r']
    def fix(kp):   # weapon rides the hand in draw order; a blade still over the head (raised behind it) goes behind the head
        P = {j['label']: np.array([j['x'] * 96, j['y'] * 96]) for j in kp}; Z = {j['label']: j['z_index'] for j in kp}
        zw = Z[wr]
        a, b = P[wj[0]], P[wj[2]]
        if min(np.linalg.norm(a + (b - a) * t - P['head']) for t in np.linspace(0, 1, 20)) < hr: zw = max(Z['head'] - 1, 0)
        return [{'label': j['label'], 'x': round(j['x'], 3), 'y': round(j['y'], 3), 'z_index': zw if j['label'] in wj else j['z_index']} for j in kp]
    first = fix(first); kps = [fix(k) for k in info['keypoints']]
    json.dump(dict(rig=rig, first=first, kp=kps), open(D + f'skel/send_{m}.json', 'w'))
    print(m, len(info['keypoints']), 'frames; first z', {j['label']: j['z_index'] for j in first})
