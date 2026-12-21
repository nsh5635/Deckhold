"""Per-motion driver: BVH -> key frames -> retargeted keypoints for the sprite (+ custom rig with a rigid weapon)
and debug renders (raw mocap stick figure, retargeted skeleton over the sprite). No generations here.

python -I make_poses.py bunny|proud [--exag 1.3] [--keys 12] [--pitch 32]
"""
import sys, json, math, argparse
sys.path.insert(0, '/home/claude/deckhold/art_test/mocap_bvh/scripts')
import numpy as np
from PIL import Image, ImageDraw
from bvh_to_keypoints import *

D = '/home/claude/deckhold/art_test/mocap_bvh/'
SZ = 96
MOTIONS = {
    'bunny': dict(bvh='input/bunny_ears.bvh', sprite='sk', facing='south-west', base='base/sk_sw.png'),
    'proud': dict(bvh='input/proud.bvh', sprite='hum', facing='south-east', base='base/hum_se.png'),
}

# ------------------------------------------------------------------ sprite rest skeletons (pixels)
def sprite_rest(kind):
    if kind == 'hum':
        est = json.load(open(D + 'skel/est_hum_se.json'))
        S = {k['label']: (k['x'] * SZ, k['y'] * SZ) for k in est}
        S['pelvis'] = tuple((np.array(S['RIGHT HIP']) + np.array(S['LEFT HIP'])) / 2)
        hc = np.mean([S[k] for k in ['RIGHT EYE', 'LEFT EYE', 'RIGHT EAR', 'LEFT EAR']], 0) + np.array([0, -2.5])
        S['head_c'] = tuple(hc)
        return S, None, est
    # skeleton warrior: custom rig from two_heads_duel. Screen-left limbs = character's RIGHT (estimate labels).
    # The duel rig called the screen-left limbs 'near'. Facing south-west the character's LEFT side (screen-right,
    # lower foot, cleaver hand) is the one toward the camera, so joints are renamed to the character's own sides
    # and 'side' fixed: right_* = far, left_* + cleaver = near.
    ren = lambda n: n.replace('near_', 'right_').replace('far_', 'left_')
    rig0 = json.load(open(D + 'skel/rig_sk.json')); est0 = json.load(open(D + 'skel/est_sk.json'))
    rig = []
    for r in rig0:
        n = ren(r['name']); side = 'far' if n.startswith('right_') else 'near' if (n.startswith('left_') or 'cleaver' in n) else 'mid'
        rig.append(dict(name=n, parent=ren(r['parent']) if r['parent'] else None, side=side, estimate=r['estimate']))
    est = [dict(k, label=ren(k['label'])) for k in est0]
    json.dump(rig, open(D + 'skel/rig_sk_sw.json', 'w'), indent=0)
    R = {k['label']: (k['x'] * SZ, k['y'] * SZ) for k in est}
    M = {'NECK': 'neck', 'RIGHT SHOULDER': 'right_shoulder', 'RIGHT ELBOW': 'right_elbow', 'RIGHT ARM': 'right_wrist',
         'LEFT SHOULDER': 'left_shoulder', 'LEFT ELBOW': 'left_elbow', 'LEFT ARM': 'left_wrist',
         'RIGHT HIP': 'right_hip', 'RIGHT KNEE': 'right_knee', 'RIGHT LEG': 'right_ankle',
         'LEFT HIP': 'left_hip', 'LEFT KNEE': 'left_knee', 'LEFT LEG': 'left_ankle', 'pelvis': 'pelvis', 'head_c': 'head'}
    S = {k: R[v] for k, v in M.items()}
    h = np.array(R['head'])     # synthetic face points on the big skull (facing south-west: face toward screen-left)
    S.update({'NOSE': tuple(h + [-4, 3]), 'RIGHT EYE': tuple(h + [-8, 0]), 'LEFT EYE': tuple(h + [1, 0]),
              'RIGHT EAR': tuple(h + [-10, -1]), 'LEFT EAR': tuple(h + [8, -2])})
    return S, (rig, R, M), est

def rig_pose(Q, rigpack, height, weapon_follow=0.25):
    """COCO-ish retargeted pose -> custom rig joints. Weapon joints ride the far wrist rigidly, rotating by
    weapon_follow x the forearm's rotation (0 = keeps its screen angle, 1 = locked to the forearm)."""
    rig, R, M = rigpack
    out = {}
    for k, v in M.items(): out[v] = Q[k]
    # chest: same fraction between pelvis and neck as at rest
    pr, nr, cr = np.array(R['pelvis']), np.array(R['neck']), np.array(R['chest'])
    f = np.linalg.norm(cr - pr) / np.linalg.norm(nr - pr)
    p, n = np.array(Q['pelvis'][:2]), np.array(Q['NECK'][:2])
    out['chest'] = (*(p + (n - p) * f), (Q['pelvis'][2] + Q['NECK'][2]) / 2)
    fa0 = np.array(R['left_wrist']) - np.array(R['left_elbow'])
    fa1 = np.array(Q['LEFT ARM'][:2]) - np.array(Q['LEFT ELBOW'][:2])
    da = (math.atan2(fa1[0], fa1[1]) - math.atan2(fa0[0], fa0[1]))
    da = (da + math.pi) % (2 * math.pi) - math.pi; da *= weapon_follow
    w = np.array(Q['LEFT ARM'][:2]); c, s = math.cos(-da), math.sin(-da)
    for j in ['cleaver_hilt', 'cleaver_mid', 'cleaver_tip']:
        o = np.array(R[j]) - np.array(R['left_wrist'])
        o = np.array([o[0] * c - o[1] * s, o[0] * s + o[1] * c])
        q = np.clip(w + o, 1, SZ - 2)
        out[j] = (q[0], q[1], Q['LEFT ARM'][2])
    res = []
    for r in rig:
        x, y, dep = out[r['name']]
        res.append({'label': r['name'], 'x': round(x / SZ, 4), 'y': round(y / SZ, 4), 'z_index': z_index(dep, height)})
    return res

# ------------------------------------------------------------------ drawing
LINES = [('NECK', 'RIGHT SHOULDER'), ('RIGHT SHOULDER', 'RIGHT ELBOW'), ('RIGHT ELBOW', 'RIGHT ARM'),
         ('NECK', 'LEFT SHOULDER'), ('LEFT SHOULDER', 'LEFT ELBOW'), ('LEFT ELBOW', 'LEFT ARM'),
         ('pelvis', 'NECK'), ('pelvis', 'RIGHT HIP'), ('RIGHT HIP', 'RIGHT KNEE'), ('RIGHT KNEE', 'RIGHT LEG'),
         ('pelvis', 'LEFT HIP'), ('LEFT HIP', 'LEFT KNEE'), ('LEFT KNEE', 'LEFT LEG'), ('NECK', 'head_c')]
RCOL, LCOL, MCOL = (255, 96, 72, 255), (90, 180, 255, 255), (245, 245, 235, 255)
def lc(a, c): return RCOL if 'RIGHT' in c else LCOL if 'LEFT' in c else MCOL

def stick(pose, size=96, k=1, bg=None, head_r=None, width=1, extra=None):
    """pose: label -> (x, y, depth) in size-px. Lines drawn far -> near."""
    im = bg.copy() if bg is not None else Image.new('RGBA', (size, size), (0, 0, 0, 0))
    if k != 1: im = im.resize((im.width * k, im.height * k), Image.NEAREST)
    d = ImageDraw.Draw(im)
    P = lambda q: (pose[q][0] * k, pose[q][1] * k)
    segs = sorted(LINES, key=lambda l: pose[l[0]][2] + pose[l[1]][2])
    if head_r:
        hc = P('head_c'); d.ellipse([hc[0] - head_r * k, hc[1] - head_r * k, hc[0] + head_r * k, hc[1] + head_r * k], outline=MCOL)
    for a, c in segs: d.line([P(a), P(c)], fill=lc(a, c), width=width)
    if extra:
        for a, c, col in extra: d.line([(a[0] * k, a[1] * k), (c[0] * k, c[1] * k)], fill=col, width=width)
    for q in ['NOSE']:
        if q in pose: p = P(q); d.rectangle([p[0] - k // 2, p[1] - k // 2, p[0] + k // 2, p[1] + k // 2], fill=(255, 230, 60, 255))
    return im

def raw_pose(mo, t, scale, ox, oy):
    """raw mocap projection at sprite-ish scale, pelvis of frame 0 at (ox, oy)."""
    return {k: (ox + mo[k][t, 0] * scale, oy + mo[k][t, 1] * scale, mo[k][t, 2]) for k in mo}

# ------------------------------------------------------------------ main
def run(name, exag=1.3, nkeys=12, pitch=32.0, weapon_follow=0.25, mode='abs'):
    cfg = MOTIONS[name]
    b = load_bvh(D + cfg['bvh'])
    mo, meta = coco18(b, cfg['facing'], pitch)
    height = meta['height']
    lo, hi = active_range(mo)
    lo = max(0, lo - 12); hi = min(len(b.frames) - 1, hi + 12)
    keys = select_keys(mo, nkeys, lo, hi)
    S, rigpack, est = sprite_rest(cfg['sprite'])
    bb_ = base.getbbox() if False else Image.open(D + cfg['base']).getbbox()
    head_r = (S['NECK'][1] - bb_[1]) / 2.0          # sprite head radius from the drawn head (neck to top)
    m_head_r = 0.085 * height                       # performer head radius in BVH units (ankle-to-head ~ height)
    m_head_r *= math.cos(math.radians(pitch)) * 0 + 1
    poses, kscale = retarget(mo, [0] + keys, S, exag=exag, head_r=head_r, m_head_r=m_head_r, len3=meta['len3'], mode=mode)
    ref_pose = poses[0]; poses = poses[1:]
    base = Image.open(D + cfg['base']).convert('RGBA')
    # ---- json for the generator
    # first frame: the sprite's own estimate positions, draw order taken from the mocap at the reference frame
    if rigpack:
        kp = [rig_pose(p, rigpack, height, weapon_follow) for p in poses]
        z0 = {j['label']: j['z_index'] for j in rig_pose(ref_pose, rigpack, height, weapon_follow)}
    else:
        kp = [to_coco_json(p, SZ, height) for p in poses]
        z0 = {j['label']: j['z_index'] for j in to_coco_json(ref_pose, SZ, height)}
    first = [{'label': k['label'], 'x': k['x'], 'y': k['y'], 'z_index': z0[k['label']]} for k in est]
    times = [k * b.frame_time for k in keys]
    durs = [times[i + 1] - times[i] for i in range(len(times) - 1)] + [0.25]
    info = dict(motion=name, bvh=cfg['bvh'], facing=cfg['facing'], pitch=pitch, exag=exag, fps=b.fps,
                frames_total=len(b.frames), active=[lo, hi], frames=keys, times=[round(t, 3) for t in times],
                ticks20=[round(t * 20) for t in times], gaps_ms=[round(x * 1000) for x in durs], k_scale=kscale,
                weapon='custom rig, cleaver rigid on left (near, screen-right) wrist, follow=%.2f' % weapon_follow if rigpack else 'plain COCO-18, sword drawn by the hand',
                first_frame_keypoints=first, keypoints=kp,
                coco18=[to_coco_json(p, SZ, height) for p in poses])
    json.dump(info, open(D + f'skel/{name}_keys.json', 'w'), ensure_ascii=False)
    # ---- debug renders
    scale = 52.0 / height                 # raw mocap drawn ~62 px tall, feet near the sprite's feet
    pel0 = (S['pelvis'][0], S['RIGHT LEG'][1] - (mo['RIGHT LEG'][0, 1] - mo['pelvis'][0, 1]) * scale)
    raws = [raw_pose(mo, t, scale, pel0[0], pel0[1]) for t in keys]
    dim = Image.new('RGBA', (SZ, SZ), (30, 28, 36, 255)); g = Image.new('RGBA', (SZ, SZ), (86, 142, 47, 255)); g.alpha_composite(base)
    dimbase = Image.blend(g, Image.new('RGBA', (SZ, SZ), (30, 28, 36, 255)), 0.55)
    K = 3; cells = []
    def zoom(im, k=K):   # crop the 96 cell to the character area and enlarge (k*96 -> same size cell)
        c = im.crop((18 * k, 14 * k, 78 * k, 92 * k)); return c.resize((SZ * K, int(SZ * K * 78 / 60)), Image.NEAREST)
    for i, (r, p) in enumerate(zip(raws, poses)):
        a = stick(r, k=K, bg=dim, head_r=0.085 * height * scale, width=2)
        ex = None
        if rigpack:
            rp = {j['label']: (j['x'] * SZ, j['y'] * SZ) for j in kp[i]}
            ex = [(rp['cleaver_hilt'], rp['cleaver_tip'], (255, 60, 200, 255))]
        bb = stick(p, k=K, bg=dimbase, width=2, extra=ex)
        for im, lab in ((a, f'#{keys[i]} {times[i]:.2f}s'), (bb, 'retarget')):
            ImageDraw.Draw(im).text((3, 3), lab, fill=(230, 230, 230, 255))
        a = zoom(a); bb = zoom(bb)
        c = Image.new('RGBA', (SZ * K * 2 + 4, a.height), (0, 0, 0, 255)); c.paste(a, (0, 0)); c.paste(bb, (SZ * K + 4, 0)); cells.append(c)
    cols = 2; W = cells[0].width
    Hc = cells[0].height
    sheet = Image.new('RGBA', (W * cols + 8, (Hc + 4) * ((len(cells) + 1) // 2)), (60, 60, 60, 255))
    for i, c in enumerate(cells): sheet.paste(c, ((i % cols) * (W + 8), (i // cols) * (Hc + 4)))
    sheet.save(D + f'work/debug_{name}.png')
    # gif of the retarget over the sprite at the real timing
    gifs = []
    for i, (r, p) in enumerate(zip(raws, poses)):
        a = stick(r, k=3, bg=dim, width=2); bb = stick(p, k=3, bg=dimbase, width=2)
        c = Image.new('RGBA', (SZ * 6 + 4, SZ * 3), (0, 0, 0, 255)); c.paste(a, (0, 0)); c.paste(bb, (SZ * 3 + 4, 0))
        gifs.append(c.convert('RGB'))
    gifs[0].save(D + f'work/debug_{name}.gif', save_all=True, append_images=gifs[1:],
                 duration=[int(min(max(x * 1000, 60), 400)) for x in durs], loop=0)
    print(name, 'keys', keys, 'times', info['times'], 'kscale %.3f' % kscale)
    return info

if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('motion'); ap.add_argument('--exag', type=float, default=1.3)
    ap.add_argument('--keys', type=int, default=12); ap.add_argument('--pitch', type=float, default=32.0)
    ap.add_argument('--follow', type=float, default=0.25)
    ap.add_argument('--mode', default='abs')
    a = ap.parse_args(); run(a.motion, a.exag, a.keys, a.pitch, a.follow, a.mode)
