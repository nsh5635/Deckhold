"""python3 rig_lady.py <folder of bake_lady> <name> : skeleton and moves -> <name>_rig.blend, <name>.glb, <name>.json
The trunk and the limbs wear the clips of the library (anyrig.py); collar bones, fingers, hair, skirt, sleeves and butterflies are moved here."""
import os, sys; os.environ['LIBDIR'] = os.path.dirname(os.path.abspath(__file__))
from anyrig import *; import types
OUT, WHO = sys.argv[1:3]; told = json.load(open(f'{OUT}/joints.json')); H = {k: V(v) for k, v in told['joints'].items()}; UPX = told.get('parents', {}); W_ = {}; sys.modules['who'] = types.SimpleNamespace(W=W_)
import cast2; from cast2 import *; I_ = 'Idle_Loop'; WF = 'Walk_Formal_Loop'
cast2.ACT.update(butterfly_mage=(I_, WF, ('Yes', 0, 1.6, 0), ['cast', 'lift']), petal_queen=(I_, WF, ('Yes', 0, 1.6, 0), ['cast', 'lift']), rose_countess=(I_, WF, ('Yes', 0, 1.6, 0), ['cast', 'lift']), storm_mage=(I_, WF, ('Yes', 0, 1.6, 0), ['cast', 'lift']))
from acts import plays, pick
J = dict(floor=0., top=H['top'], out=8, aim=(0, -.3, 5))
for c in 'LR': J |= {k + c: H[b + c] for k, b in (('sh', 'arm'), ('el', 'fore'), ('wr', 'hand'), ('hip', 'leg'), ('kn', 'shin'), ('an', 'foot'), ('toe', 'toe'), ('tip', 'tip'))}; t_ = H['fing12' + c] - H['hand' + c]; d_ = (H['tip' + c] - H['hand' + c]).normalized(); J['thumb' + c] = (t_ - d_ * t_.dot(d_)).normalized()
J |= {b: H[b] for b in ('pelvis', 'spine', 'chest', 'neck', 'head')}; J |= told.get('stance', {}); held = 'weapon' in H
if held: J |= dict(hand='R', grip=H['weapon'], way=told.get('way', (0, 0, 1)))
W_[WHO] = J; CL = pick(WHO); lib = Library([f'/tmp/ual/{f}' for f in CL], list(CL.values())); body = Body(J, lib, J.get('hand'))
bpy.ops.wm.open_mainfile(filepath=f'{OUT}/{WHO}.blend'); me = [o for o in bpy.data.objects if o.type == 'MESH'][0]; S = bpy.context.scene
par = dict(body.up); order = list(body.order)
for c in 'LR':
    par['clav' + c] = 'chest'; par['arm' + c] = 'clav' + c; order.insert(order.index('arm' + c), 'clav' + c)
    for i in range(1, 6):
        for j in (1, 2, 3): b = f'fing{i}{j}{c}'; par[b] = f'fing{i}{j - 1}{c}' if j > 1 else 'hand' + c; order.append(b)
used = {g.name for g in me.vertex_groups}; extra = [b for b in UPX if b in H and b not in par]; todo = list(extra)
while todo:
    n0 = len(todo)
    for b in list(todo):
        if UPX[b] in order: order.append(b); par[b] = UPX[b]; todo.remove(b)
    if len(todo) == n0: print('NO PARENT', todo); break
print('without bone:', sorted(used - set(order)), 'bones', len(order)); h = {b: body.head[b] if b in body.head else H[b] for b in order}
# chains of loose things: name_1, name_2, ... ; the last one ends as far as the one before it
kids = {}; [kids.setdefault(par[b], []).append(b) for b in extra]; fly = [b for b in extra if b.startswith('fly_') and b[-1] not in 'LR']; wing = [b for b in extra if b.startswith('fly_') and b[-1] in 'LR']; chains = []
for b in extra:
    if b in fly or b in wing or par[b] in extra: continue
    q = [b]
    while kids.get(q[-1]): q.append(kids[q[-1]][0])
    end = told['joints'].get(q[-1] + '_end'); e = V(end) if end else h[q[-1]] + ((h[q[-1]] - h[q[-2]]) if len(q) > 1 else Vector((0, 0, -.08))); chains.append((q, [h[a] for a in q] + [e]))
SOFTNESS = dict(hair=(38, 5.5, .35), skirt=(70, 7.5, .25), sleeve=(80, 8, .5), cape=(40, 6, .35)) # stiffness, damping, share of gravity
def follow(poses, limp=lambda f: 0.): # limp: how far the cloth has given up its shape (the fall); per frame (D, pos) of the trunk -> where every chain hangs; poses begin with a run-up
    dt = 1 / FPS; state = {}; out = []
    for f_, (D, pos) in enumerate(poses):
        now = {}; give = limp(f_)
        for ci, (q, P) in enumerate(chains):
            kind = q[0].split('_')[0].rstrip('LR').lower(); k, damp, g = SOFTNESS.get(kind, SOFTNESS['hair']); k *= 1 - .93 * give; g += 3.2 * give; u = par[q[0]]; Q = D[u]; root = pos[u] + Q @ (P[0] - h[u]); want = [root + Q @ (p - P[0]) for p in P]
            if kind == 'skirt': # the thighs push the cloth before them
                a = Vector((P[0].x - h['pelvis'].x, P[0].y - h['pelvis'].y, 0)).normalized(); top, knee = h['legL'].z, h['shinL'].z
                for c, m in (('L', 1), ('R', -1)):
                    v = h['shin' + c] - h['leg' + c]; mv = D['leg' + c] @ v - Q @ v; share = max(0, min(1, .5 + a.x * m * 1.2)); push = max(0, mv.dot(Q @ a) + .012) * share * 1.05
                    want = [w + (Q @ a) * push * max(0, min(1.35, (top - p.z) / (top - knee))) for w, p in zip(want, P)]
            X, Ve = state.setdefault(ci, ([w.copy() for w in want], [Vector() for _ in want])); X[0] = root
            for i in range(1, len(X)):
                soft = k / (1 + .55 * (i - 1)); acc = (want[i] - X[i]) * soft - Ve[i] * damp + Vector((0, 0, -g)) * (0 if i == 0 else 1); Ve[i] += acc * dt * 1.0; new = X[i] + Ve[i] * dt * 3; L = (P[i] - P[i - 1]).length; d = new - X[i - 1]; new = X[i - 1] + d.normalized() * L
                if kind == 'skirt' and give < .25: # and never lets them through
                    a_ = Q @ a; lack = (want[i] - new).dot(a_) - .012
                    if lack > 0: new += a_ * lack
                if give > .1 and kind == 'skirt': # it lies down on the legs
                    for c in 'LR':
                        for a_, b_, wide in (('leg', 'shin', .06), ('shin', 'foot', .042)):
                            A, B = pos[a_ + c], pos[b_ + c]; v = B - A; near_ = A + v * max(0, min(1, (new - A).dot(v) / v.length_squared)); d_ = new - near_
                            if d_.length < wide: new = near_ + (d_.normalized() + Vector((0, 0, .6))).normalized() * wide
                if give > 0 and kind == 'hair': new.z = min(new.z, X[0].z + .012) # no locks standing up in the fall
                if new.z < .006: new.z = .006
                Ve[i] = (new - X[i]) / dt / 3; X[i] = new
            now[ci] = [x.copy() for x in X]
        out.append(now)
    return out
def curl(c, amount, D):
    s_ = (h['fing51' + c] - h['fing21' + c]).normalized(); 
    for i in range(1, 6):
        for j in (1, 2, 3):
            b = f'fing{i}{j}{c}'; a = amount * (.35 if i == 1 else 1) * (1 + .12 * (i - 2)); d1 = h[f'fing{i}2{c}'] - h[f'fing{i}1{c}']; d2 = h[f'fing{i}3{c}'] - h[f'fing{i}2{c}']; ax = d1.cross(d2); ax = ax.normalized() if ax.length > 1e-6 and i > 1 and abs(ax.normalized().dot(s_)) > .5 else s_ * (1 if c == 'L' else -1); D[b] = D[par[b]] @ Quaternion(ax, rad(a))
GRIP = {'idle': (10, 14), 'walk': (12, 14), 'atk1': (2, 12), 'atk2': (0, 6), 'ready': (8, 10), 'hit': (18, 18), 'fall': (12, 12)}
def full(name, t, long, D, pos):
    for c in 'LR':
        b = 'clav' + c; pos[b] = pos['chest'] + D['chest'] @ (h[b] - h['chest']); a = D['chest'] @ (h['arm' + c] - h[b]); D[b] = a.rotation_difference(pos['arm' + c] - pos[b]) @ D['chest']; r, l = GRIP[name]; curl(c, 34 if c == J.get('hand') else (r if c == 'R' else l) + 3 * math.sin(t * 2 * math.pi / long + (c == 'L')), D)
        for i in range(1, 6):
            for j in (1, 2, 3): b = f'fing{i}{j}{c}'; pos[b] = pos[par[b]] + D[par[b]] @ (h[b] - h[par[b]])
def loose(name, t, long, loop, D, pos, X, near):
    for ci, (q, P) in enumerate(chains):
        for i, b in enumerate(q): a = D[par[b]] @ (P[i + 1] - P[i]); D[b] = a.rotation_difference(X[ci][i + 1] - X[ci][i]) @ D[par[b]]; pos[b] = X[ci][i]
    for n, b in enumerate(fly):
        w = 2 * math.pi / long if loop else 2.2; k = [1, 2, 1, 2][n % 4]; f = n * 1.7; Q = D['chest']; p0 = pos['chest'] + Q @ (h[b] - h['chest']); p = p0.lerp(near[n % 2], .0) + Vector((.035 * math.sin(k * w * t + f), .03 * math.cos(k * w * t + 2 * f), .03 * math.sin((k + 1) * w * t + f)))
        if name == 'fall': e = min(1, t / 1.2); p = h[b] + (p - p0) + Vector((0, 0, .25 * e))
        pos[b] = p; D[b] = Quaternion(Z, .5 * math.sin(k * w * t + f)); beat = max(1, round(long * 5)); s_ = math.sin(t / long * beat * 2 * math.pi + n) if loop else math.sin(t * 31 + n)
        for c in 'LR':
            q = b + c
            if q in h: pos[q] = pos[b] + D[b] @ (h[q] - h[b]); D[q] = D[b] @ Quaternion(Y, (1 if c == 'R' else -1) * rad(20 + 42 * s_))
arm = bpy.data.objects.new('rig', bpy.data.armatures.new('rig')); S.collection.objects.link(arm); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
for b in order: e = arm.data.edit_bones.new(b); e.head = h[b]; e.tail = e.head + Vector((0, .05, 0)); e.roll = 0
for b in order:
    if par[b]: arm.data.edit_bones[b].parent = arm.data.edit_bones[par[b]]
bpy.ops.object.mode_set(mode='POSE'); rest = {b: arm.data.bones[b].matrix_local.copy() for b in order}
for b in arm.pose.bones: b.rotation_mode = 'QUATERNION'
me.parent = arm; m = me.modifiers.new('rig', 'ARMATURE'); m.object = arm; arm.animation_data_create(); S.render.fps = FPS; notes = {}; feet = {}; free = {'root', 'pelvis', 'armL', 'armR'} | set(fly)
for name, (fn, long, loop) in plays(WHO, lib).items():
    n = round(long * FPS); fr = []
    for f in range(n + 1): st, p = fn(0 if loop and f == n else f / FPS); D, pos = body.wear(st, p); full(name, f / FPS, long, D, pos); fr.append((D, pos))
    lead = 2 * n if loop else 60; run = [fr[(f - lead) % n] if loop else fr[0] for f in range(lead)] + fr; X = follow(run, (lambda f: smooth((f - lead - .2 * FPS) / (.6 * FPS))) if name == 'fall' else lambda f: 0.)
    if loop: # the end flows into the beginning
        A = X[lead - n:lead]; B = X[lead:]; X = [{c: [x.lerp(y, smooth(1 - f / 12)) for x, y in zip(B[f][c], X[lead + n][c])] for c in B[f]} if f < 12 else B[f] for f in range(n + 1)]
    else: X = X[lead:]
    act = bpy.data.actions.new(name); act.use_fake_user = True; arm.animation_data.action = act; last = {}; track = []; keys = {b: [] for b in order}
    for f in range(n + 1):
        D, pos = fr[f]; loose(name, f / FPS, long, loop, D, pos, X[f], [pos['handR'], pos['handL']]); feet.setdefault(name, []).append([pos['footL'][:], pos['footR'][:]]); T = {b: Matrix.Translation(pos[b]) @ D[b].to_matrix().to_4x4() @ rest[b].to_3x3().to_4x4() for b in order}
        for b in order:
            u = par[b]; q = ((T[u] @ rest[u].inverted() @ rest[b]) if u else rest[b]).inverted() @ T[b]; r = q.to_quaternion()
            if b in last and last[b].dot(r) < 0: r.negate()
            last[b] = r
            if b not in H or b not in extra or f % 2 == 0 or f == n or b in wing: pb = arm.pose.bones[b]; pb.rotation_quaternion = r; pb.keyframe_insert('rotation_quaternion', frame=f)
            if b in free: arm.pose.bones[b].location = q.translation; arm.pose.bones[b].keyframe_insert('location', frame=f)
        track.append(pos['handR'][:])
    hits = getattr(fn, 'hits', []); hits = [hits] if isinstance(hits, float) else [a if isinstance(a, float) else a[0] for a in hits]; notes[name] = dict(len=round(n / FPS, 3), loop=loop, hit=[round(a, 2) for a in hits], low=round(float(np.array(track)[:, 2].argmin()) / FPS, 2)); tk = arm.animation_data.nla_tracks.new(); tk.name = name; tk.strips.new(name, 0, act); tk.mute = True; print(name, notes[name], flush=True)
f = np.array(feet['walk']); v = np.diff(f, axis=0) * FPS; ground = f[:-1, :, 2] < f[:, :, 2].min(0) + .012; notes['walk']['pace'] = round(float(v[:, :, 1][ground].mean()), 3); notes['hand'] = dict(tip=0, way=[0, -1, 0]); notes['blows'] = dict(one=['atk1', 'atk1', 'atk2'], many=['atk2'])
arm.animation_data.action = None; bpy.ops.object.mode_set(mode='OBJECT'); json.dump(notes, open(f'{OUT}/{WHO}.json', 'w')); bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{WHO}_rig.blend')
bpy.ops.export_scene.gltf(filepath=f'{OUT}/{WHO}.glb', export_animation_mode='NLA_TRACKS', export_force_sampling=False, export_optimize_animation_size=True, export_image_format='JPEG', export_jpeg_quality=92); print('done', os.path.getsize(f'{OUT}/{WHO}.glb') // 1024, 'KB')
