"""python3 dress.py who out_dir : skeleton, skin and moves for one character -> who.glb, who.json"""
from anyrig import *; from who import W; from acts import CL, plays, pick
import time; t0 = time.time(); who, OUT = sys.argv[1:3]; J = W[who]; CL = pick(who); lib = Library([f'/tmp/ual/{f}' for f in CL], list(CL.values()))
bpy.ops.wm.open_mainfile(filepath=J['src']); me = [o for o in bpy.data.objects if o.type == 'MESH'][0]
for o in list(bpy.data.objects):
    if o != me: bpy.data.objects.remove(o)
me.data.transform(me.matrix_world); me.matrix_world = Matrix(); me.name = who; co = np.array([v.co for v in me.data.vertices]); me.data.calc_loop_triangles(); F = np.array([t.vertices for t in me.data.loop_triangles])
body = Body(J, lib, J.get('hand')); tag0 = me.data.attributes.get('held'); solid = np.array([d.value for d in tag0.data]) if tag0 else np.zeros(len(co), int)
if solid.any(): keep = solid == 0; ren = np.cumsum(keep) - 1; bones, w_ = skin(co[keep], ren[F[keep[F].all(1)]], body, J); w = np.zeros((len(co), len(bones))); w[keep] = w_; w[solid == 2, bones.index(J.get('on2', 'handL'))] = 1; w[solid == 1, bones.index('hand' + (J.get('hand') or 'R'))] = 1
else: bones, w = skin(co, F, body, J); print('skin', round(time.time() - t0), 'k', round(body.k, 3), flush=True)
big = 1 / (J['top'][2] - J['floor']); low = J['floor']; up1 = lambda p: (p[0] * big, p[1] * big, (p[2] - low) * big) # from here on: one high, soles at 0, as the other models of the table
tag = me.data.attributes.get('held'); tag = np.array([d.value for d in tag.data]) if tag else None
if tag is not None: J['weapon'] = lambda *a: tag == 1
points = [k for k in J if k in ('top', 'head', 'neck', 'chest', 'spine', 'pelvis', 'grip') or k[:-1] in ('sh', 'el', 'wr', 'tip', 'hip', 'kn', 'an', 'toe')]; held0 = J['weapon'](*co.T) if J.get('hand') else np.zeros(len(co), bool)
J = J | {k: up1(J[k]) for k in points} | dict(floor=0.); body = Body(J, lib, J.get('hand')); me.data.transform(Matrix.Scale(big, 4) @ Matrix.Translation((0, 0, -low))); co = (co - (0, 0, low)) * big
arm = bpy.data.objects.new('rig', bpy.data.armatures.new('rig')); S = bpy.context.scene; S.collection.objects.link(arm); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
for b in body.order: e = arm.data.edit_bones.new(b); e.head = body.head[b]; e.tail = e.head + Vector((0, .05, 0)); e.roll = 0
for b in body.order:
    if body.up[b]: arm.data.edit_bones[b].parent = arm.data.edit_bones[body.up[b]]
bpy.ops.object.mode_set(mode='POSE'); rest = {b: arm.data.bones[b].matrix_local.copy() for b in body.order}
held = held0
if held.any() and tag is None: # only what hangs together with the weapon: no stray toe that comes near it
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    E = np.r_[F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]; E = E[held[E].all(1)]; _, part = connected_components(coo_matrix((np.ones(len(E)), E.T), (len(co),) * 2), False); size = np.bincount(part[held]); held &= (part == size.argmax()) | (co[:, 2] > co[held][:, 2].min() + .06)
if held.any() and tag is None: # and nothing that would stretch between the weapon and what it only touches
    import bmesh; hand = [bones.index(b + J['hand']) for b in ('hand', 'fore')]; own = held | (w[:, hand].sum(1) > .5); bm = bmesh.new(); bm.from_mesh(me.data); bm.verts.ensure_lookup_table(); gone = [f for f in bm.faces if any(held[v.index] for v in f.verts) and any(not own[v.index] for v in f.verts)]; print('cut faces', len(gone)); bmesh.ops.delete(bm, geom=gone, context='FACES_ONLY'); bm.to_mesh(me.data); bm.free()
for b in bones: me.vertex_groups.new(name=b)
if held.any(): me.vertex_groups.new(name='weapon').add([int(i) for i in np.where(held)[0]], 1, 'REPLACE'); print('weapon', held.sum())
for i in np.where(~held)[0]:
    for j in np.where(w[i] > .004)[0]: me.vertex_groups[bones[j]].add([int(i)], float(w[i, j]), 'REPLACE')
me.parent = arm; m = me.modifiers.new('rig', 'ARMATURE'); m.object = arm; arm.animation_data_create(); S.render.fps = FPS; notes = {}; reach = float(((co[held] - np.array(J['grip'])) @ np.array(V(J['way']).normalized())).max()) if held.any() else 0; print('reach', round(reach, 3)); J['reach'] = reach if J['floor'] == 0 else 0; feet = {}; free = [b for b in body.order if b in ('root', 'pelvis', 'armL', 'armR')]
for b in arm.pose.bones: b.rotation_mode = 'QUATERNION'
def contact(fn, tr, sp): # when the weapon, or the hand, is fast and in front
    h = getattr(fn, 'hits', []); fwd = np.clip(-tr[1:, 1] + .02, 0, None); score = sp * fwd
    return [round(h, 2)] if isinstance(h, float) else [round(q, 2) if not isinstance(q, tuple) else round((int(q[0] * FPS) + int(score[int(q[0] * FPS):max(int(q[0] * FPS) + 1, int(q[1] * FPS))].argmax()) + 1) / FPS, 2) for q in h]
for name, (fn, long, loop) in plays(who, lib).items():
    n = round(long * FPS); act = bpy.data.actions.new(name); act.use_fake_user = True; arm.animation_data.action = act; last = {}; track = []
    for f in range(n + 1):
        st, p = fn(0 if loop and f == n else f / FPS)
        if J.get('hand') == 'L' and not J.get('noflip'): st = flip(st)
        D, pos = body.wear(st, p); feet.setdefault(name, []).append([pos['footL'][:], pos['footR'][:]]); T = {b: Matrix.Translation(pos[b]) @ D[b].to_matrix().to_4x4() @ rest[b].to_3x3().to_4x4() for b in body.order}
        for b in body.order:
            u = body.up[b]; q = ((T[u] @ rest[u].inverted() @ rest[b]) if u else rest[b]).inverted() @ T[b]; pb = arm.pose.bones[b]; r = q.to_quaternion()
            if b in last and last[b].dot(r) < 0: r.negate()
            last[b] = r; pb.rotation_quaternion = r; pb.keyframe_insert('rotation_quaternion', frame=f)
            if b in free: pb.location = q.translation; pb.keyframe_insert('location', frame=f)
        if J.get('hand'): track.append((pos['weapon'] + D['weapon'] @ (V(J['way']).normalized() * reach))[:])
        else: track.append(pos['handR'][:])
    tr = np.array(track); sp = np.linalg.norm(np.diff(tr, axis=0), axis=1) * FPS; sp = np.convolve(sp, [.25, .5, .25], 'same'); peaks = [round(i / FPS, 2) for i in range(2, len(sp) - 2) if sp[i] == sp[i - 2:i + 3].max() and sp[i] > sp.max() * .45]; notes[name] = dict(len=round(n / FPS, 3), loop=loop, fast=peaks if name[:3] == 'atk' else [], low=round(float(tr[:, 2].argmin()) / FPS, 2), hit=contact(fn, tr, sp)); tk = arm.animation_data.nla_tracks.new(); tk.name = name; tk.strips.new(name, 0, act); tk.mute = True; print(name, n, notes[name], flush=True)
f = np.array(feet['walk']); v = np.diff(f, axis=0) * FPS; ground = f[:-1, :, 2] < f[:, :, 2].min(0) + .012; notes['walk']['pace'] = round(float(v[:, :, 1][ground].mean()), 3); notes['hand'] = dict(tip=round(reach, 3), way=[round(q, 3) for q in V(J.get('way', (0, -1, 0))).normalized()]); from cast2 import BLOWS, ACT
if who in ACT: b = BLOWS.get(who, {}); al = [k for k in notes if k[:3] == 'atk']; notes['blows'] = dict(one=al, many=al) | b
arm.animation_data.action = None; bpy.ops.object.mode_set(mode='OBJECT'); os.makedirs(OUT, exist_ok=True); json.dump(notes, open(f'{OUT}/{who}.json', 'w')); bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{who}.blend')
bpy.ops.export_scene.gltf(filepath=f'{OUT}/{who}.glb', export_animation_mode='NLA_TRACKS', export_force_sampling=False, export_optimize_animation_size=True, export_image_format='JPEG', export_jpeg_quality=88); print('done', round(time.time() - t0), os.path.getsize(f'{OUT}/{who}.glb'))
