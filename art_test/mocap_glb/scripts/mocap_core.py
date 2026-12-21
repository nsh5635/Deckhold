"""Shared mocap -> sprite keypoint code (format independent). Used by bvh_to_keypoints.py and glb_to_keypoints.py.

Input for everything here: world joint positions P [F, J, 3], world rotations RELATIVE TO THE REST POSE
Rrel [F, J, 3, 3] (identity = joint as in rest; BVH rest = identity so its world rotations are already relative),
joint names, and the frame time.

  name_map(names, aliases)   -> COCO-ish label -> joint index
  body_frame(P, m)           -> up axis U, forward Fv, left Lv, height (head joint above feet)
  project(...)               -> orthographic low top-down camera, any of 8 facings
  coco18(...)                -> 18 COCO joints (+pelvis, head_c) as (screen x, screen y down, ground depth)
  retarget(...)              -> sprite pixels, bones posed by the mocap's projected directions
  select_keys(...)           -> RDP key frames, optional forced frames
"""
import math
import numpy as np

COCO18 = ['NOSE', 'NECK', 'RIGHT SHOULDER', 'RIGHT ELBOW', 'RIGHT ARM', 'LEFT SHOULDER', 'LEFT ELBOW', 'LEFT ARM',
          'RIGHT HIP', 'RIGHT KNEE', 'RIGHT LEG', 'LEFT HIP', 'LEFT KNEE', 'LEFT LEG', 'RIGHT EYE', 'LEFT EYE', 'RIGHT EAR', 'LEFT EAR']

def name_map(names, aliases):
    m = {}
    for k, cands in aliases.items():
        for c in cands:
            if c in names: m[k] = names.index(c); break
        else: raise KeyError(f'no joint for {k} (candidates {cands})')
    return m

# ------------------------------------------------------------------ body frame / camera
FACINGS = {  # game ground vector the character faces: x = screen right, y = toward camera (screen down)
    'south': (0, 1), 'south-east': (1, 1), 'east': (1, 0), 'north-east': (1, -1),
    'north': (0, -1), 'north-west': (-1, -1), 'west': (-1, 0), 'south-west': (-1, 1)}

def body_frame(P, m, frame=0):
    head = P[frame, m['head']]; feet = (P[frame, m['LEFT LEG']] + P[frame, m['RIGHT LEG']]) / 2
    d = head - feet; ax = int(np.argmax(np.abs(d))); U = np.zeros(3); U[ax] = np.sign(d[ax])
    Lv = P[frame, m['LEFT HIP']] - P[frame, m['RIGHT HIP']]
    Lv = Lv - U * (Lv @ U); Lv /= np.linalg.norm(Lv)
    Fv = np.cross(Lv, U)            # right-handed: left x up = forward
    return U, Fv, Lv, float(d @ U)

def facing_vectors(facing):
    fx, fy = FACINGS[facing]; n = math.hypot(fx, fy); fx, fy = fx / n, fy / n
    return fx, fy, fy, -fx           # forward (fx, fy), character's left (lx, ly) in game ground coords

def project(P, U, Fv, Lv, root, facing='south', pitch=32.0, keep_travel=0.0, ref_frame=0):
    """orthographic low top-down camera. X screen right, Y screen down, D ground depth toward camera (draw order).
    Root horizontal travel removed except keep_travel fraction; vertical bob kept."""
    fx, fy, lx, ly = facing_vectors(facing)
    rel = P - P[ref_frame:ref_frame + 1, root:root + 1]
    trav = P[:, root:root + 1] - P[ref_frame:ref_frame + 1, root:root + 1]
    trav_h = trav - (trav @ U)[..., None] * U
    rel = rel - (1 - keep_travel) * trav_h
    f = rel @ Fv; l = rel @ Lv; h = rel @ U
    gx = f * fx + l * lx; gy = f * fy + l * ly
    p = math.radians(pitch)
    return gx, gy * math.sin(p) - h * math.cos(p), gy

def project_dir(v, U, Fv, Lv, facing, pitch=32.0):
    """a 3D direction [..., 3] -> screen (x, y) components (same camera, no translation)."""
    fx, fy, lx, ly = facing_vectors(facing)
    f = v @ Fv; l = v @ Lv; h = v @ U
    gx = f * fx + l * lx; gy = f * fy + l * ly; p = math.radians(pitch)
    return np.stack([gx, gy * math.sin(p) - h * math.cos(p), gy], -1)

def head_points(P, Rrel, m, U, Fv, Lv, height):
    """nose, eyes, ears from the head joint and its rotation relative to rest (rest = facing forward)."""
    hj = m['head']; s = height / 140.0
    Rh = Rrel[:, hj]
    up = Rh @ U; fw = Rh @ Fv; lf = Rh @ Lv
    c = P[:, hj] + up * (9 * s) + fw * (1.5 * s)
    return {'NOSE': c + fw * (10 * s) - up * (1.5 * s),
            'RIGHT EYE': c + fw * (8.5 * s) + up * (2.5 * s) - lf * (3.5 * s),
            'LEFT EYE': c + fw * (8.5 * s) + up * (2.5 * s) + lf * (3.5 * s),
            'RIGHT EAR': c - lf * (7.5 * s) + up * (0.5 * s),
            'LEFT EAR': c + lf * (7.5 * s) + up * (0.5 * s),
            'head_c': c}

def coco18(P, Rrel, m, facing='south', pitch=32.0, keep_travel=0.0, extra=None, frame0=0, axes=None):
    """dict label -> [F, 3] (x right, y down, ground depth) in mocap units + meta.
    extra: dict label -> [F, 3] world points to project too (e.g. weapon tip)."""
    U, Fv, Lv, height = axes if axes is not None else body_frame(P, m, frame0)
    hp = head_points(P, Rrel, m, U, Fv, Lv, height)
    W = {k: P[:, v] for k, v in m.items()}; W.update(hp)
    if extra: W.update(extra)
    stack = np.stack([W[k] for k in W], 1)
    allP = np.concatenate([stack, P[:, m['pelvis']:m['pelvis'] + 1]], 1)
    X, Y, D = project(allP, U, Fv, Lv, allP.shape[1] - 1, facing, pitch, keep_travel)
    out = {k: np.stack([X[:, i], Y[:, i], D[:, i]], -1) for i, k in enumerate(W)}
    len3 = {(a, c): float(np.linalg.norm(W[c][frame0] - W[a][frame0])) for a, c in BONES}
    return out, dict(up=U, forward=Fv, left=Lv, height=height, P=P, m=m, len3=len3, W=W)

# ------------------------------------------------------------------ retarget onto a sprite
BONES = [
    ('pelvis', 'NECK'),
    ('NECK', 'RIGHT SHOULDER'), ('RIGHT SHOULDER', 'RIGHT ELBOW'), ('RIGHT ELBOW', 'RIGHT ARM'),
    ('NECK', 'LEFT SHOULDER'), ('LEFT SHOULDER', 'LEFT ELBOW'), ('LEFT ELBOW', 'LEFT ARM'),
    ('pelvis', 'RIGHT HIP'), ('RIGHT HIP', 'RIGHT KNEE'), ('RIGHT KNEE', 'RIGHT LEG'),
    ('pelvis', 'LEFT HIP'), ('LEFT HIP', 'LEFT KNEE'), ('LEFT KNEE', 'LEFT LEG'),
    ('NECK', 'head_c'),
]
HEADPTS = ['NOSE', 'RIGHT EYE', 'LEFT EYE', 'RIGHT EAR', 'LEFT EAR']
LINE_BONES = {('NECK', 'RIGHT SHOULDER'), ('NECK', 'LEFT SHOULDER'), ('pelvis', 'RIGHT HIP'), ('pelvis', 'LEFT HIP')}
ABS_BONES = {('pelvis', 'NECK'), ('RIGHT SHOULDER', 'RIGHT ELBOW'), ('RIGHT ELBOW', 'RIGHT ARM'),
             ('LEFT SHOULDER', 'LEFT ELBOW'), ('LEFT ELBOW', 'LEFT ARM'), ('RIGHT HIP', 'RIGHT KNEE'),
             ('RIGHT KNEE', 'RIGHT LEG'), ('LEFT HIP', 'LEFT KNEE'), ('LEFT KNEE', 'LEFT LEG')}

def _ang(v): return math.atan2(v[0], v[1])          # 0 = down, +90deg = right (screen)
def _wrap(a): return (a + math.pi) % (2 * math.pi) - math.pi
def _vec(a, l): return np.array([math.sin(a) * l, math.cos(a) * l])

def _ik2(a, c, l1, l2, bend_ref):
    d = c - a; D = float(np.linalg.norm(d))
    D = min(max(D, 1e-3), l1 + l2 - 1e-3)
    x = (l1 * l1 - l2 * l2 + D * D) / (2 * D); h = math.sqrt(max(l1 * l1 - x * x, 0))
    u = d / max(np.linalg.norm(d), 1e-6); n = np.array([-u[1], u[0]])
    k1 = a + u * x + n * h; k2 = a + u * x - n * h
    return k1 if np.linalg.norm(k1 - bend_ref) < np.linalg.norm(k2 - bend_ref) else k2

def retarget(mo, frames, sprite, exag=1.3, size=96, margin=2, feet='pin', head_tilt_max=15.0,
             len_clamp=(0.45, 1.25), head_contact=False, head_r=None, m_head_r=None, max_stretch=2.0, contact_scale=0.85,
             len3=None, mode='abs', rest_ratio=0.85, abs_legs=False, ref=0, leg_ref=None, leg_exag=1.0,
             bob_max=2.0, travel_exag=1.0, travel_clamp=None, face_avoid=False, pin_px=2.5, body_exag=None,
             pelvis_ref=None, step_exag=None, spine_max=None, step_clamp=None, line_gain=1.0, line_max=None, head_follow_spine=False):
    """mo: coco18() output; frames: frame indices; sprite: label -> (x_px, y_px) rest pose incl. 'pelvis', 'head_c'.
    Returns (list of dict label -> (x, y, depth) in sprite px, k_scale).

    Arms/spine ('abs'): mocap projected direction exaggerated around the sprite's rest direction, foreshortened length.
    feet:
      'pin'  (planted, BVH test default): ankle stays at its ref position unless the mocap ankle moved > pin_px
             (then follows the displacement x exag) -> attacks with steps (use with keep_travel=1 in coco18).
      'walk' : ankle = sprite rest ankle + hip shift + (mocap ankle-hip offset - its mean over leg_ref frames) x
             (sprite leg / mocap leg) x leg_exag; knee by 2-bone IK. In-place, mocap stride kept.
      'free' : legs by delta angles (BVH 'delta' rule).
    Pelvis: shift = (mocap pelvis - pelvis at ref) x k_scale x travel_exag; vertical bob limited to +-bob_max px
            for walks (pelvis_ref = frames whose mean is the bob centre); travel_clamp (px) caps total shift.
    face_avoid: a wrist inside the head circle is pushed radially just outside it (arm re-solved by IK)."""
    S = {k: np.array(v, float) for k, v in sprite.items()}
    def mv(k, t): return mo[k][t, :2]
    def L2(a, b, t): return float(np.linalg.norm(mv(b, t) - mv(a, t)))
    m_h = L2('pelvis', 'NECK', ref) + 0.5 * (L2('RIGHT HIP', 'RIGHT LEG', ref) + L2('LEFT HIP', 'LEFT LEG', ref))
    s_h = np.linalg.norm(S['NECK'] - S['pelvis']) + 0.5 * (np.linalg.norm(S['RIGHT LEG'] - S['RIGHT HIP']) + np.linalg.norm(S['LEFT LEG'] - S['LEFT HIP']))
    k_scale = s_h / m_h
    be = exag if body_exag is None else body_exag
    if pelvis_ref is not None: pel0 = np.mean([mv('pelvis', t) for t in pelvis_ref], 0)
    else: pel0 = mv('pelvis', ref)
    def chain(t):
        Q = {}
        sh = (mv('pelvis', t) - pel0) * k_scale * travel_exag
        if feet == 'walk': sh = np.array([0.0, float(np.clip(sh[1] * 1.5, -bob_max, bob_max))])
        if travel_clamp is not None:
            n = np.linalg.norm(sh)
            if n > travel_clamp: sh = sh * travel_clamp / n
        Q['pelvis'] = S['pelvis'] + sh
        for a, c in BONES:
            v_s = S[c] - S[a]; ls = float(np.linalg.norm(v_s)); a_s = _ang(v_s)
            v0 = mv(c, ref) - mv(a, ref); v1 = mv(c, t) - mv(a, t)
            n0, n1 = np.linalg.norm(v0), np.linalg.norm(v1)
            is_leg = 'HIP' in a or 'KNEE' in a
            e = be if a == 'pelvis' and c == 'NECK' else exag
            if (a, c) in ABS_BONES and mode == 'abs' and (abs_legs or not is_leg):
                dev = e * _wrap(_ang(v1) - a_s)
                if spine_max is not None and a == 'pelvis': dev = float(np.clip(dev, -math.radians(spine_max), math.radians(spine_max)))
                ang = a_s + dev
                r = (n1 / len3[(a, c)]) / rest_ratio if len3 else n1 / max(n0, 1e-6)
                r = float(np.clip(1 + (r - 1) * e, *len_clamp))
            elif (a, c) in LINE_BONES:
                dl = line_gain * _wrap(_ang(v1) - _ang(v0))     # torso twist, damped: the sprite keeps its 3/4 facing
                if line_max is not None: dl = float(np.clip(dl, -math.radians(line_max), math.radians(line_max)))
                ang = a_s + dl
                r = float(np.clip(n1 / max(n0, 1e-6), *len_clamp)); r = 1 + (r - 1) * 0.7
            elif c == 'head_c' and head_follow_spine:
                # head rides the spine (falls/knock-downs): sprite spine turn + the mocap neck bend relative to its spine, capped
                sp_s = _ang(S['NECK'] - S['pelvis']); sp_q = _ang(Q['NECK'] - Q['pelvis'])
                bend = _wrap(_ang(v1) - _ang(mv('NECK', t) - mv('pelvis', t))) - _wrap(_ang(v0) - _ang(mv('NECK', ref) - mv('pelvis', ref)))
                lim = math.radians(25); ang = a_s + _wrap(sp_q - sp_s) + float(np.clip(_wrap(bend), -lim, lim)); r = 1.0
            elif c == 'head_c':
                lim = math.radians(head_tilt_max); ang = a_s + float(np.clip(_wrap(_ang(v1) - _ang(v0)), -lim, lim)); r = 1.0
            else:
                ang = a_s + exag * _wrap(_ang(v1) - _ang(v0))
                r = float(np.clip(1 + (n1 / max(n0, 1e-6) - 1) * exag, *len_clamp))
            Q[c] = Q[a] + _vec(ang, ls * r)
        return Q
    Qref = chain(ref)
    hr = np.linalg.norm(S['head_c'] - S['NECK'])
    if feet == 'walk':
        lr = leg_ref if leg_ref is not None else list(range(len(mo['NECK'])))
        mean_off = {sd: np.mean([mv(sd + ' LEG', t) - mv(sd + ' HIP', t) for t in lr], 0) for sd in ('RIGHT', 'LEFT')}
        m_leg = {sd: max(len3[(sd + ' HIP', sd + ' KNEE')] + len3[(sd + ' KNEE', sd + ' LEG')], 1e-6) for sd in ('RIGHT', 'LEFT')}
    out = []
    for t in frames:
        Q = chain(t)
        tilt = _ang(Q['head_c'] - Q['NECK']) - _ang(S['head_c'] - S['NECK'])
        m_hr = max(L2('NECK', 'head_c', ref), 1e-6)
        for k in HEADPTS:
            off = S[k] - S['head_c']
            c, s_ = math.cos(-tilt), math.sin(-tilt)
            off = np.array([off[0] * c - off[1] * s_, off[0] * s_ + off[1] * c])
            turn = (mo[k][t, :2] - mo['head_c'][t, :2]) - (mo[k][ref, :2] - mo['head_c'][ref, :2])
            sh_ = turn * (hr / m_hr) * 0.8; n_ = np.linalg.norm(sh_); lim_ = 0.18 * hr
            if n_ > lim_: sh_ = sh_ * (lim_ / n_)
            Q[k] = Q['head_c'] + off + sh_
        if head_contact and head_r:
            for side in ('RIGHT', 'LEFT'):
                sh, el, wr = side + ' SHOULDER', side + ' ELBOW', side + ' ARM'
                rel = mv(wr, t) - mo['head_c'][t, :2]; dist = float(np.linalg.norm(rel))
                w = float(np.clip(1 - (dist - 1.6 * m_head_r) / (1.4 * m_head_r), 0, 1))
                if w <= 0: continue
                tgt = Q['head_c'] + rel * (head_r / m_head_r) * contact_scale
                tgt = Q[wr] * (1 - w) + tgt * w
                l1 = np.linalg.norm(S[el] - S[sh]); l2 = np.linalg.norm(S[wr] - S[el])
                need = np.linalg.norm(tgt - Q[sh]) / (l1 + l2)
                st = float(np.clip(need * 1.03, 1.0, max_stretch)); l1 *= st; l2 *= st
                Q[wr] = tgt; Q[el] = _ik2(Q[sh], tgt, l1, l2, Q[el])
        if face_avoid and head_r:
            for side in ('RIGHT', 'LEFT'):
                sh, el, wr = side + ' SHOULDER', side + ' ELBOW', side + ' ARM'
                v = Q[wr] - Q['head_c']; dist = float(np.linalg.norm(v)); R0 = head_r + 1.5
                if dist < R0:
                    u = v / dist if dist > 1e-3 else np.array([1.0 if side == 'LEFT' else -1.0, 0.3])
                    if u[1] < -0.2 and dist > 0.5 * head_r: pass   # above the head (raised overhead) is fine as is
                    else:
                        tgt = Q['head_c'] + u * R0
                        l1 = np.linalg.norm(S[el] - S[sh]); l2 = np.linalg.norm(S[wr] - S[el])
                        st = float(np.clip(np.linalg.norm(tgt - Q[sh]) / (l1 + l2) * 1.03, 1.0, 1.4))
                        Q[el] = _ik2(Q[sh], tgt, l1 * st, l2 * st, Q[el]); Q[wr] = tgt
                        Q['_pushed_' + side] = np.array([1.0, 0.0])
        for side in ('RIGHT', 'LEFT'):
            ank, hip, kn = side + ' LEG', side + ' HIP', side + ' KNEE'
            l1 = np.linalg.norm(S[kn] - S[hip]); l2 = np.linalg.norm(S[ank] - S[kn])
            if feet == 'pin':
                mdisp = np.linalg.norm(mv(ank, t) - mv(ank, ref)) * k_scale
                st_ = (mv(ank, t) - mv(ank, ref)) * k_scale * (exag if step_exag is None else step_exag)
                if step_clamp is not None and np.linalg.norm(st_) > step_clamp: st_ = st_ * step_clamp / np.linalg.norm(st_)
                tgt = Qref[ank] + (0 if mdisp < pin_px else st_)
            elif feet == 'walk':
                k_leg = (l1 + l2) / m_leg[side]
                off = (mv(ank, t) - mv(hip, t) - mean_off[side]) * k_leg * leg_exag
                tgt = S[ank] + (Q[hip] - S[hip]) + off
            else:
                continue
            Q[ank] = tgt; Q[kn] = _ik2(Q[hip], tgt, l1, l2, Q[kn])
            # IK cannot reach: pull the ankle to the reachable point along hip->target
            d = tgt - Q[hip]; D = np.linalg.norm(d)
            if D > (l1 + l2) * 0.99: Q[ank] = Q[hip] + d / D * (l1 + l2) * 0.99
        for k in list(Q):
            if not k.startswith('_'): Q[k] = np.clip(Q[k], margin, size - 1 - margin)
        dep = {k: float(mo[k][t, 2] - mo['pelvis'][t, 2]) for k in Q if k in mo}
        out.append({k: (float(Q[k][0]), float(Q[k][1]), dep.get(k, 0.0)) for k in Q if not k.startswith('_')})
    return out, k_scale

def z_index(depth_rel, height):
    return int(np.clip(round(depth_rel / (0.06 * height)) + 2, 0, 4))

def to_coco_json(pose, size, height):
    return [{'label': k, 'x': round(pose[k][0] / size, 4), 'y': round(pose[k][1] / size, 4),
             'z_index': z_index(pose[k][2], height)} for k in COCO18]

# ------------------------------------------------------------------ key frames
def active_range(mo, thresh=0.04):
    X = np.concatenate([mo[k][:, :2] for k in COCO18], 1)
    v = np.linalg.norm(np.diff(X, axis=0), axis=1)
    v = np.convolve(v, np.ones(9) / 9, mode='same')
    on = np.where(v > thresh * v.max())[0]
    return int(on[0]), int(on[-1] + 1)

def select_keys(mo, n=12, lo=None, hi=None, force=(), extra_keys=()):
    """greedy Ramer-Douglas-Peucker on the (time, pose) curve inside [lo, hi]; `force` frames always included."""
    F = len(mo['NECK']); lo = 0 if lo is None else lo; hi = F - 1 if hi is None else hi
    keys = list(COCO18) + list(extra_keys)
    X = np.concatenate([mo[k][lo:hi + 1, :2] for k in keys], 1)
    X = X / (np.abs(X).max() + 1e-9)
    ch = sorted(set([0, len(X) - 1] + [f - lo for f in force if lo <= f <= hi]))
    while len(ch) < n:
        ch.sort(); best = (-1, None)
        for a, b in zip(ch[:-1], ch[1:]):
            if b - a < 2: continue
            tt = (np.arange(a + 1, b) - a) / (b - a)
            interp = X[a] + (X[b] - X[a]) * tt[:, None]
            err = np.linalg.norm(X[a + 1:b] - interp, axis=1)
            i = int(np.argmax(err))
            if err[i] > best[0]: best = (err[i], a + 1 + i)
        if best[1] is None: break
        ch.append(best[1])
    return sorted(c + lo for c in ch)
