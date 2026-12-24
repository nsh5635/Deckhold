"""python build.py <out folder> <name>: model, skeleton and moves of one fighter in Blender -> <name>.glb, <name>.json and <name>.blend
Needs `pip install bpy opencv-python-headless shapely` (Blender 5.3 as a Python module)."""
import sys, os, json, math, numpy as np, cv2, bpy
from mathutils import Vector, Quaternion, Matrix, Euler
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model import Person, monotone, U
from moves import MOVES
OUT = os.path.abspath(sys.argv[1]); os.makedirs(OUT, exist_ok=True); NAME = sys.argv[2]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.fps = 30; notes = {}
rad = math.radians
def deg(e): return Euler((rad(e[0]), rad(e[2]), rad(e[1])), 'YXZ').to_quaternion() # lean forward, turn left, tip left
def way(v): return Vector((v[0], -v[1], v[2])).normalized() # (left, forward, up) to Blender
def frame(d, e): # turns "down, looking forward" into "along d, looking to e"
    z = -way(d); y = -way(e); y = (y - z * y.dot(z)).normalized(); return Matrix((y.cross(z), y, z)).transposed().to_quaternion()

def make(name):
    who = Person(name); g = who.d['ground']; at = lambda p: Vector((p[0] * U, -p[1] * U, (g - p[2]) * U))
    arm = bpy.data.armatures.new(name + '_bones'); rig = bpy.data.objects.new(name, arm); sc.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
    head, tail, parent = {}, {}, {}
    for b, (up, h, t) in who.b.items(): head[b], tail[b], parent[b] = at(h), at(t), up
    order = []
    def visit(b):
        if b in order: return
        if parent[b]: visit(parent[b])
        order.append(b)
    for b in who.b: visit(b)
    for b in order: # all bones share one direction, so that a turn means the same for each of them
        e = arm.edit_bones.new(b); e.head = head[b]; e.tail = head[b] + Vector((0, 0, max(.03, (tail[b] - head[b]).length * .6))); e.roll = 0
        if parent[b]: e.parent = arm.edit_bones[parent[b]]
    bpy.ops.object.mode_set(mode='OBJECT')
    # the body
    V, T, UV, W = [], [], [], []
    for (n, P, uv, tris, tile, w, weld), q in zip(who.meshes, who.uvs):
        m = len(V); same = dict((b_, a_) for a_, b_ in weld); V += [at(p) for p in P]; W += w
        for t in tris: T.append([m + same.get(i, i) for i in t]); UV += [q[i] for i in t]
    used = sorted({i for t in T for i in t}); new = {o: i for i, o in enumerate(used)}
    me = bpy.data.meshes.new(name); me.from_pydata([V[i] for i in used], [], [[new[i] for i in t] for t in T]); me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.array(UV, np.float32).ravel()); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    ob = bpy.data.objects.new(name + '_body', me); sc.collection.objects.link(ob); ob.parent = rig; ob.modifiers.new('bones', 'ARMATURE').object = rig
    groups = {b: ob.vertex_groups.new(name=b) for b in order}
    for o in used:
        for b, v in W[o].items(): groups[b].add([new[o]], v, 'REPLACE')
    img_path = f'{OUT}/{name}.png'; cv2.imwrite(img_path, who.image); mat = bpy.data.materials.new(name); mat.use_nodes = True; nt = mat.node_tree; tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = bpy.data.images.load(img_path); bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); bsdf.inputs['Roughness'].default_value = .9
    nt.links.new(tex.outputs[0], bsdf.inputs['Base Color'])
    if name == 'ogre': c = nt.nodes.new('ShaderNodeMath'); c.operation = 'GREATER_THAN'; c.inputs[1].default_value = .5; nt.links.new(tex.outputs[1], c.inputs[0]); nt.links.new(c.outputs[0], bsdf.inputs['Alpha'])
    me.materials.append(mat)
    rest = {b: rig.data.bones[b].matrix_local.to_quaternion() for b in order}; keep = rig.data.bones['root'].matrix_local.to_quaternion(); rig.animation_data_create(); notes[name] = {}
    ground_ankle = {s: head['foot' + s] for s in 'RL'}; cloth = {}
    for n, r in who.d['rings'].items():
        for c, nm in r.get('cloth', []): cloth[f'{n}{nm}'] = (c, r['links'], r.get('hang', 'hips'), n)
    dirs = {b: (tail[b] - head[b]).normalized() for b in order}; ws = who.weapon_side
    for clip, mv in MOVES[name].items():
        ts = [k[0] for k in mv['keys']]; end = ts[-1]; flat = {}
        for ch in mv['keys'][0][1]: flat[ch] = np.array([np.ravel(np.concatenate([np.ravel(x) for x in k[1][ch]]) if isinstance(k[1][ch], tuple) else [k[1][ch]]) for k in mv['keys']], float)
        def pose(t): return {ch: np.array([monotone(ts, v[:, i], np.array([t]))[0] for i in range(v.shape[1])]) for ch, v in flat.items()}
        swing = {b: [[0.0, 0.0], [0.0, 0.0]] for b in cloth}; last = None; frames = []; loops = 3 if mv['loop'] else 1; warm = 8
        for f in list(range(-warm if not mv['loop'] else 0, end * loops + 1)):
            t = max(0, f) if not mv['loop'] else f % end; p = pose(t); D, pos = {}, {}; loc = {}
            D['root'] = Quaternion(); r = p['root']; D['root'] = deg((r[0], r[1], 0)); loc['root'] = Vector((0, 0, r[2] * U)); pos['root'] = head['root'] + loc['root']
            def joint(b, d, extra=Vector()): # where a bone's joint has gone, given how its parent moved
                up = parent[b]; pos[b] = pos[up] + D[up] @ (head[b] - head[up] + extra); D[b] = d
            h = p['hip']; loc['hips'] = Vector((h[0], -h[1], h[2])) * U; R0 = D['root']
            joint('hips', R0 @ deg(p['body']), loc['hips']); c = p['chest']; joint('spine', D['hips'] @ deg(c * .45)); joint('chest', D['spine'] @ deg(c * .55)); joint('head', D['chest'] @ deg(p['head']))
            for s in 'RL':
                a = p[s]; du, df = R0 @ way(a[:3]), R0 @ way(a[3:]); joint('arm' + s, dirs['arm' + s].rotation_difference(du)); joint('fore' + s, dirs['fore' + s].rotation_difference(df)); joint('hand' + s, D['fore' + s])
                # the leg: hip and foot are given, the knee follows
                q = p['f' + s]; k = -1 if s == 'R' else 1; goal = pos['root'] + R0 @ (ground_ankle[s] - head['root'] + Vector((q[0] * k, -q[1], q[2])) * U)
                joint('leg' + s, Quaternion()); H = pos['leg' + s]; l1, l2 = (head['shin' + s] - head['leg' + s]).length, (head['foot' + s] - head['shin' + s]).length; v = goal - H; dist = min(v.length, (l1 + l2) * .999); v.normalize(); goal = H + v * dist
                fwd = D['hips'] @ Vector((.22 * k, -1, 0)); pole = (fwd - v * fwd.dot(v)).normalized(); x = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist); knee = H + v * x + pole * math.sqrt(max(0, l1 * l1 - x * x))
                D['leg' + s] = turn(dirs['leg' + s], knee - H, pole); joint('shin' + s, turn(dirs['shin' + s], goal - knee, pole)); joint('foot' + s, R0 @ Euler((rad(q[3]), 0, rad(12 * k)), 'XYZ').to_quaternion())
            wq = R0 @ frame(p['w'][:3], p['w'][3:]); joint('weapon', wq)
            if 'shield' in parent: s_ = p['sh']; joint('shield', R0 @ frame(-s_[3:], s_[:3]))
            size = {}
            if 'arrow' in parent:
                hold = float(np.clip(p['draw'][0], 0, 1)); joint('arrow', Quaternion()); joint('string', wq); nock = pos['arrow'].copy(); a = R0 @ way(p['a']); a = Quaternion(R0 @ Vector((1, 0, 0)), -rad(p['pull'][0])) @ a
                aim = (pos['weapon'] - nock).normalized(); a = a.lerp(aim, hold).normalized(); D['arrow'] = Vector((0, 0, -1)).rotation_difference(a); size['arrow'] = max(.001, float(p['arrow'][0]))
                back = wq.inverted() @ (nock - a * .10 - pos['string']); loc['string'] = back * hold
            # cloth: pushed by the legs, dragged by the body
            now = (pos['hips'].copy(), D['chest'].copy()); vel = (now[0] - last[0]) if last else Vector(); turnv = (last[1].rotation_difference(now[1])).to_euler() if last else Euler(); last = now
            for b, (ang, links, hang, ring) in cloth.items():
                out = D[hang] @ Vector((-math.sin(rad(ang)), -math.cos(rad(ang)), 0)); push = 0
                for s in 'RL': push = max(push, math.asin(np.clip((D['leg' + s] @ dirs['leg' + s]).dot(out), -1, 1)) * (.95 if hang == 'hips' else .5))
                base = push + rad(3) + (rad(6) if ring in ('cape', 'coat') else 0); drag = -vel.dot(out) * (5 if ring in ('cape', 'coat') else 2.6) + abs(turnv.z) * (.9 if ring in ('cape', 'coat') else .6) + max(0, -vel.z) * 4; drag = max(-.35, min(.75, drag))
                for i, st in enumerate(swing[b]): target = (base if i == 0 else -push * .75 + rad(2)) + drag * (1 if i == 0 else .8); acc = (target - st[0]) * (.20 if i == 0 else .13) - st[1] * .26; st[1] += acc; st[0] = min(1.25, max(-.35 if i else -.12, st[0] + st[1]))
                axis = Vector((0, 0, -1)).cross(Vector((-math.sin(rad(ang)), -math.cos(rad(ang)), 0))).normalized()
                for i in range(links): # never through the floor
                    q = b + str(i + 1); base_ = D[hang] if i == 0 else D[b + '1']; a_ = swing[b][i][0]
                    for _ in range(26):
                        joint(q, base_ @ Quaternion(axis, a_)); low = (pos[q] + D[q] @ (tail[q] - head[q])).z
                        if low > .02: break
                        a_ -= .07
            if mv['loop'] and f < end * (loops - 1) or f < 0: continue
            frames.append((D, loc, size))
        act = bpy.data.actions.new(f'{name}_{clip}'); rig.animation_data.action = act; prev = {}
        for i, (D, loc, size) in enumerate(frames):
            for b in order:
                pb = rig.pose.bones[b]; up = parent[b]; local = D[up].inverted() @ D[b] if up else D[b]; q = keep.inverted() @ local @ keep
                if b in prev and prev[b].dot(q) < 0: q.negate()
                prev[b] = q; pb.rotation_quaternion = q; pb.keyframe_insert('rotation_quaternion', frame=i)
                if b in ('root', 'hips', 'string'): pb.location = keep.inverted() @ loc.get(b, Vector()); pb.keyframe_insert('location', frame=i)
                if b == 'arrow': pb.scale = (size['arrow'],) * 3; pb.keyframe_insert('scale', frame=i)
        act.use_fake_user = True; act.name = clip; notes[name][clip] = {'len': round((len(frames) - 1) / 30, 3), 'hit': [round(h / 30, 3) for h in mv['hit'] or []], 'loop': mv['loop']}
    tip = {'human': (0, 0, -.24), 'ogre': (0, 0, -.38), 'vampire': (0, 0, -.44), 'elf': (0, 0, 0)}[name]; notes[name]['tip'] = tip
    print(name, len(order), 'bones', len(me.polygons), 'triangles')
    for o in sc.objects: o.select_set(o in (rig, ob))
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', use_selection=True, export_animations=True, export_animation_mode='ACTIONS', export_image_format='WEBP', export_image_quality=88, export_optimize_animation_size=True, export_force_sampling=True, export_yup=True, export_skins=True, export_all_influences=False)
def turn(rest, d, pole): # points a limb along d without letting the knee twist
    d = d.normalized(); f0 = (Vector((0, -1, 0)) - rest * -rest.y).normalized(); f1 = (pole - d * pole.dot(d)).normalized(); m = lambda a, b: Matrix((a.cross(b), a, b)).transposed()
    return (m(d, f1) @ m(rest, f0).transposed()).to_quaternion()
make(NAME)
json.dump(notes[NAME], open(f'{OUT}/{NAME}.json', 'w')); bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{NAME}.blend', compress=True)
