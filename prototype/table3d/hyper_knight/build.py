"""python build.py OUT [clips]: body, mace and shield from cut.py, one skeleton, nine moves -> OUT/hyper.glb, hyper.json"""
import sys, json, math, time, numpy as np, bpy
from mathutils import Vector
from knight import *
import cut
from rig import Rig, frames
from acts import ACTS
OUT = sys.argv[1]; t0 = time.time(); v, f, uv, lab, lab2 = cut.v, cut.f, cut.uv, cut.lab, cut.lab2; C = cut.C
ss = lambda a, b, q: (lambda t: t * t * (3 - 2 * t))(np.clip((q - a) / (b - a), 0, 1))
V, F, UV, W = [], [], [], [] # the assembled knight
def add(P, faces, uvs, w): b = sum(map(len, V)); V.append(P); F.append(np.asarray(faces) + b); UV.append(uvs); W.extend(w)
def take(mask): u, i = np.unique(f[mask], return_inverse=True); return v[u].copy(), i.reshape(-1, 3), uv[mask].copy()
def smooth(w, faces, n, k, soft=None): # soft: points that get a longer rubbing (the armpits)
    keys = sorted({b for q in w for b in q}); M = np.array([[q.get(b, 0) for b in keys] for q in w]); E = np.r_[faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]; E = np.r_[E, E[:, ::-1]]; d = np.bincount(E[:, 0], minlength=len(M))[:, None] + 1e-9
    for _ in range(n): A = np.zeros_like(M); np.add.at(A, E[:, 0], M[E[:, 1]]); M = M * (1 - k) + A / d * k
    for _ in range(14 if soft is not None else 0): A = np.zeros_like(M); np.add.at(A, E[:, 0], M[E[:, 1]]); g = (soft * .6)[:, None]; M = M * (1 - g) + A / d * g
    return [{b: float(x) for b, x in zip(keys, r) if x > .004} for r in M]
coat = ((cut.sat < .28) & (cut.col.min(1) > .60) | cut.teal) & (C[:, 2] > .3) & (C[:, 2] < .6); near_ = (abs(C[:, 0]) < .25) & (C[:, 2] < .47) & (C[:, 2] > .33) # the coat below the arm holes stays with the chest
from scipy.spatial import cKDTree
coat_tree, plate_tree = cKDTree(C[coat]), cKDTree(C[near_ & ~coat & (cut.col.max(1) < .62)])
def pit(P): a = abs(P[:, 0]); return ss(.27, .31, P[:, 2]) * ss(.46, .42, P[:, 2]) * ss(.15, .18, a) * ss(.29, .25, a)
def torso_w(P):
    out = []; dc, dp = coat_tree.query(P)[0], plate_tree.query(P)[0]
    for (x, y, z), c_, p_ in zip(P, dc, dp):
        s = 'R' if x < 0 else 'L'; a = abs(x); w = {}; inside = a < np.interp(z, [-.15, .1, .3, .352], [.30, .28, .212, .2])
        pad = float(ss(.165, .222, a)) if z > .352 else 0. if inside else 1.
        if .33 < z < .47 and a < .27: pad *= 1 - float(ss(.020, .004, c_)) * float(ss(.47, .44, z)); 
        if z > .352: q = float(ss(.46, .37, z)); w['pad' + s] = pad * (1 - q); w['arm' + s] = pad * q
        elif not inside: e = float(ss(.325, .300, z)); g = float(ss(.238, .212, z)); h = float(ss(.046, .022, z)); w['arm' + s] = 1 - e; w['elbow' + s] = e - g; w['fore' + s] = g - h; w['hand' + s] = h
        r = 1 - pad; hd = float(ss(.59, .675, z)); hi = 1 - float(ss(.12, .26, z)); ch = float(ss(.24, .40, z)); w['hips'] = r * hi; w['spine'] = r * max(0, 1 - hi - ch); w['chest'] = w.get('chest', 0) + r * ch * (1 - hd); w['head'] = r * hd; out.append({k: q for k, q in w.items() if q > 0})
    return out
def leg_w(P):
    out = []
    for x, y, z in P: s = 'R' if x < 0 else 'L'; k = float(ss(-.345, -.375, z)); n = float(ss(-.455, -.49, z)); a = float(ss(-.785, -.83, z)); t = float(ss(-.095, -.14, y)) * a; out.append({b + s: q for b, q in (('leg', 1 - k), ('knee', k - n), ('shin', n - a), ('foot', a - t), ('toe', t)) if q > 0})
    return out
def cloth_w(P):
    out = []
    for x, y, z in P @ np.eye(3) * S + [0, 0, Z0 * S]:
        a = math.atan2(-x, -(y - .003)) / (2 * math.pi) * COLS % COLS; i = int(a); g = a - i; g = g * g * (3 - 2 * g); r = (TOP_ - z) / (TOP_ - LOW_) * ROWS - .5; w = {}
        for c, k in ((i % COLS, 1 - g), ((i + 1) % COLS, g)):
            if r <= -.5: w['hips'] = w.get('hips', 0) + k; continue
            j = math.floor(r)
            for q, h in ((j, 1 - (r - j)), (j + 1, r - j)): n = 'hips' if q < 0 else f'c{c}_{min(q, ROWS - 1)}'; w[n] = w.get(n, 0) + k * h
        out.append(w)
    return out
K_ = cut.comps((lab2 == 0) | (lab2 == 5) | (lab2 == 6)); cnt = np.bincount(K_[K_ >= 0]); crumbs = (K_ >= 0) & (cnt[np.maximum(K_, 0)] < 400); lab2[crumbs] = 3; print('crumbs', crumbs.sum())
z, x = C[:, 2], C[:, 0]; legs = (lab2 == 6) | ((lab2 == 0) & (z < -.3) & (abs(x) < .30)); cloth = lab2 == 5; top = (lab2 == 0) & ~legs
# above the cloth and the cloth itself stay one surface
P, G, U = take(top | cloth); is_c = np.zeros(len(P), bool); is_c[G[cloth[top | cloth]].ravel()] = True; w = torso_w(P); cw = cloth_w(P); w = [b if c else a for a, b, c in zip(w, cw, is_c)]; add(P, G, U, smooth(w, G, 3, .5, pit(P)))
# the legs go on up under the cloth
P, G, U = take(legs); e = np.r_[G[:, [0, 1]], G[:, [1, 2]], G[:, [2, 0]]]; eu = np.r_[U[:, [0, 1]], U[:, [1, 2]], U[:, [2, 0]]]; have = {tuple(q) for q in e.tolist()}; rim = [i for i, q in enumerate(e.tolist()) if (q[1], q[0]) not in have and P[q, 2].min() > -.42]; n = len(P); lift = {}; more = []; mu = []; newP = []; RINGS = 5
# a thigh in mail: rings from the rim up to the hip. The mail comes from the collar's patch of the picture.
nk = (lab2 == 0) & (z > .60) & (z < .70) & (C[:, 1] > .02) & cut.gray & (cut.col.max(1) < .62); q = uv[nk].reshape(-1, 2); H2, ex, ey = np.histogram2d(q[:, 0], q[:, 1], 40, [[0, 1], [0, 1]]); i, j = np.unravel_index(H2.argmax(), H2.shape); m0 = np.array([ex[i], ey[j]]) + .002; print('mail patch', m0)
def ring(q, k):
    if (q, k) not in lift:
        if k == 0: lift[q, k] = q
        else: c = np.array([np.sign(P[q, 0]) * (.145 - .025 * k / RINGS), -.012 * (1 - k / RINGS)]); g = .90 - .05 * k / RINGS; o = (P[q, :2] - [np.sign(P[q, 0]) * .145, -.012]) * g; lift[q, k] = n + len(newP); newP.append([c[0] + o[0], c[1] + o[1], P[q, 2] + (-.02 - P[q, 2]) * k / RINGS])
    return lift[q, k]
ang = lambda q: math.atan2(P[q, 1] + .012, abs(P[q, 0]) - .145) / (2 * math.pi)
tri = lambda t: 1 - abs(t % 2 - 1) # there and back, so that no edge of the patch shows
for i in rim:
    a, b = e[i]; aa, ab_ = ang(a), ang(b); ab_ -= round(ab_ - aa)
    for k in range(RINGS):
        c4 = [ring(a, k), ring(b, k), ring(a, k + 1), ring(b, k + 1)]; u4 = [m0 + .021 * np.array([tri(t * 8), tri(h)]) for t, h in ((aa, k), (ab_, k), (aa, k + 1), (ab_, k + 1))]
        more += [[c4[1], c4[0], c4[2]], [c4[1], c4[2], c4[3]]]; mu += [[u4[1], u4[0], u4[2]], [u4[1], u4[2], u4[3]]]
P = np.r_[P, np.array(newP)]; G = np.r_[G, np.array(more)]; U = np.r_[U, np.array(mu)]; add(P, G, U, smooth(leg_w(P), G, 2, .5))
# the left arm is the right one in a mirror
arm = (lab2 == 0) & (z < .368) & (z > -.2) & (x < np.interp(z, [-.15, .1, .3, .368], [-.30, -.28, -.212, -.2])); P, G, U = take(arm); P[:, 0] *= -1
def middle(side): q = v[np.unique(f[(lab2 == 0) & (abs(z - .37) < .02) & (x * side > .235)])]; return (q.min(0) + q.max(0)) / 2
move = middle(1) - middle(-1) * [-1, 1, 1]; move[2] = 0; print('left arm moved by', move.round(3)); add(P + move * ss(-.05, .33, P[:, 2])[:, None], G[:, ::-1], U[:, ::-1], smooth(torso_w(P), G, 3, .5, pit(P)))
# the mace, turned to lie across the fist; haft and collar are repeated to reach through it
P, G, U = take(lab == 1); a0, a1 = np.array([-.383, -.053, -.088]), np.array([-.402, -.062, -.36]); ax = unit(a1 - a0); c = P[G].mean(1); s = (c - a0) @ ax; r = np.linalg.norm(c - a0 - s[:, None] * ax, axis=1)
haft, ring = (s > .10) & (s < .25) & (r < .04), (s < .046) & (r < .05); parts = [(P, G, U), (P - ax * .25, G[haft], U[haft]), (P - ax * .192, G[ring], U[ring])]
b = unit(np.cross(ax, [1, 0, 0])); b2 = np.cross(ax, b); t = np.array(GRIP['t']); h = np.array(GRIP['h']); Q = np.stack([t, h, np.cross(t, h)], 1) @ np.stack([ax, b, np.cross(ax, b)], 1).T
end = a0 - ax * .190; ring_ = np.linspace(0, 2 * np.pi, 13)[:-1]; su = U[ring][0].mean(0); cap = np.array([end - ax * .010] + [end + (b * math.cos(q) + b2 * math.sin(q)) * .030 for q in ring_]); parts.append((cap, np.array([[0, 1 + i, 1 + (i + 1) % 12] for i in range(12)]), np.tile(su, (12, 3, 1))))
for p, g, u in parts: use, i = np.unique(g, return_inverse=True); add((p[use] - a0) @ Q.T + HAND + t * .058, i.reshape(-1, 3), u, [{'weapon': 1.}] * len(use))
g_ = G[(s > .11) & (s < .23) & (r < .04)]; use, i = np.unique(g_, return_inverse=True); q = (P[use] - a0) @ Q.T; q -= (q.min(0) + q.max(0)) / 2; add(q * [.92, 1, .92] + HAND * [-1, 1, 1], i.reshape(-1, 3), U[(s > .11) & (s < .23) & (r < .04)], [{'handL': 1.}] * len(use)) # the grip behind the shield
# the shield, square to the front
P, G, U = take(lab == 2); board = np.unique(f[(lab == 2) & cut.plate]); B = v[board]; m = B.mean(0); nrm = np.linalg.svd(B - m, full_matrices=False)[2][2]; nrm *= -np.sign(nrm[1]) if nrm[1] > 0 else 1
tip = B[B[:, 2] < B[:, 2].min() + .03].mean(0); mid = B[B[:, 2] > B[:, 2].max() - .06].mean(0); up = mid - tip; up = unit(up - nrm * (up @ nrm)); sd = np.cross(up, -nrm) * -1; sd = np.cross(-nrm, up) * 1.0
Q = np.stack([[0, 1., 0], [0, 0, 1.], np.cross([0, 1., 0], [0, 0, 1.])], 1) @ np.stack([-nrm, up, np.cross(-nrm, up)], 1).T; P = (P - m) @ Q.T; PB = (B - m) @ Q.T; mz = (PB[:, 2].min() + PB[:, 2].max()) / 2; mx = (PB[:, 0].min() + PB[:, 0].max()) / 2; print('shield faces', nrm.round(2), 'size', (np.ptp(PB, 0) * S).round(3)); PARK = np.array([.75, 0, .1]); add(P - [mx, 0, mz + .02] + PARK, G, U, [{'shield': 1.}] * len(P))
V, F, UV = (np.concatenate(q) for q in (V, F, UV))
# the armpits stretch when an arm goes up: give them plain mail, a fresh bit for every face, so that no smear shows
wc = np.array([w.get('chest', 0) + w.get('spine', 0) for w in W]); wa = np.array([sum(w.get(b + c, 0) for b in ('pad', 'arm') for c in 'RL') for w in W]); mixed = (np.minimum(wc, wa) > .03)[F]; c = V[F].mean(1); pit_ = (mixed.sum(1) >= 1) & (c[:, 2] > np.where(abs(c[:, 0]) < .245, .335, .27)) & (c[:, 2] < .465) & (abs(c[:, 0]) < .30) & (coat_tree.query(c)[0] > .010)
e1 = V[F[:, 1]] - V[F[:, 0]]; e2 = V[F[:, 2]] - V[F[:, 0]]; l1 = np.linalg.norm(e1, axis=1); d1 = e1 / l1[:, None]; px = (e2 * d1).sum(1); py = np.linalg.norm(e2 - px[:, None] * d1, axis=1); flat = np.stack([np.zeros((len(F), 2)), np.stack([l1, 0 * l1], 1), np.stack([px, py], 1)], 1); flat -= flat.min(1, keepdims=True)
UV[pit_] = m0 + .001 + np.clip(flat[pit_] * .95, 0, .021); print('armpit faces', pit_.sum())
V = V * S + [0, 0, Z0 * S]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.fps = 30
me = bpy.data.meshes.new('knight'); me.from_pydata(V.tolist(), [], F.tolist()); me.uv_layers.new(name='UVMap').data.foreach_set('uv', UV.astype(np.float32).ravel()); me.polygons.foreach_set('use_smooth', [True] * len(F)); ob = bpy.data.objects.new('knight', me); sc.collection.objects.link(ob); print(len(V), 'points', len(F), 'triangles')
rig = Rig(to(PARK)); rig.strap = True; arm = bpy.data.armatures.new('bones'); ro = bpy.data.objects.new('knight_rig', arm); sc.collection.objects.link(ro); bpy.context.view_layer.objects.active = ro; bpy.ops.object.mode_set(mode='EDIT')
for b in rig.order: e = arm.edit_bones.new(b); e.head = rig.head[b]; e.tail = rig.head[b] + Vector((0, 0, .04)); e.roll = 0; e.parent = arm.edit_bones[rig.up[b]] if rig.up[b] else None
bpy.ops.object.mode_set(mode='OBJECT'); ob.parent = ro; ob.modifiers.new('bones', 'ARMATURE').object = ro; vg = {b: ob.vertex_groups.new(name=b) for b in rig.order}
for i, w in enumerate(W):
    w = dict(sorted(w.items(), key=lambda q: -q[1])[:4]); k = sum(w.values())
    for b, q in w.items(): vg[b].add([i], q / k, 'REPLACE')
keep = arm.bones['root'].matrix_local.to_quaternion(); ro.animation_data_create(); notes = {}
for pb in ro.pose.bones: pb.rotation_mode = 'QUATERNION'
for clip, mv in ACTS.items():
    if len(sys.argv) > 2 and clip not in sys.argv[2:]: continue
    ps = frames(rig, mv); act = bpy.data.actions.new(clip); act.use_fake_user = True; ro.animation_data.action = act; prev = {}
    for i, (D, pos) in enumerate(ps):
        for b in rig.order:
            pb = ro.pose.bones[b]; up = rig.up[b]; q = keep.inverted() @ ((D[up].inverted() @ D[b]) if up else D[b]) @ keep
            if b in prev and prev[b].dot(q) < 0: q.negate()
            prev[b] = q; pb.rotation_quaternion = q; pb.keyframe_insert('rotation_quaternion', frame=i)
            if b in rig.free: pb.location = keep.inverted() @ (D[up].inverted() @ (pos[b] - pos[up]) - (rig.head[b] - rig.head[up]) if up else pos[b] - rig.head[b]); pb.keyframe_insert('location', frame=i)
    notes[clip] = {'len': round((len(ps) - 1) / 30, 3), 'hit': [round(q / 30, 3) for q in mv['hit']], 'loop': mv['loop'], 'stop': [round(q / 30, 3) for q in mv['stop']]}
tip = np.array(GRIP['t']) * .434 * S; print('tip', [round(float(q), 4) for q in (tip[0], tip[2], -tip[1])])
json.dump(notes, open(f'{OUT}/hyper.json', 'w')); bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/hyper.blend', compress=True)
for o in sc.objects: o.select_set(o in (ro, ob))
save = lambda name: bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', use_selection=True, export_animations=True, export_animation_mode='ACTIONS', export_materials='NONE', export_optimize_animation_size=True, export_force_sampling=True, export_yup=True, export_skins=True, export_all_influences=False)
save('hyper')
# the small one for the table: fewer faces, but the light still falls as on the large one
fine = ob.copy(); fine.data = me.copy(); fine.modifiers.clear(); fine.parent = None; sc.collection.objects.link(fine); bpy.context.view_layer.objects.active = ob
tube = np.unique(F[(c[:, 2] > -.42) & (c[:, 2] < 0) & (np.abs(UV - m0 - .0105).max((1, 2)) < .013)]); vg['less'] = ob.vertex_groups.new(name='less'); vg['less'].add([i for i in np.setdiff1d(np.arange(len(V)), tube).tolist()], 1., 'REPLACE'); print('kept', len(tube)) # the mail of the thighs keeps all its faces
m = ob.modifiers.new('less', 'DECIMATE'); m.vertex_group = 'less'; m.ratio = 16000 / len(F); bpy.ops.object.modifier_move_to_index(modifier='less', index=0); bpy.ops.object.modifier_apply(modifier='less'); ob.vertex_groups.remove(ob.vertex_groups['less'])
m = ob.modifiers.new('light', 'DATA_TRANSFER'); m.object = fine; m.use_loop_data = True; m.data_types_loops = {'CUSTOM_NORMAL'}; m.loop_mapping = 'POLYINTERP_NEAREST'; bpy.ops.object.modifier_move_to_index(modifier='light', index=0); bpy.ops.object.modifier_apply(modifier='light'); print('table size', len(ob.data.polygons))
bpy.data.objects.remove(fine)
save('hyper_table')
print('done', round(time.time() - t0), 's')
