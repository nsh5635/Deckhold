"""The motion library read as turns of its bones: cut, blend and layer clips before they are put on anybody (Universal Animation Library, CC0, art_src/units/goblin_warrior/input)."""
import math, bpy
from mathutils import Vector, Quaternion
rad = math.radians
FPS = 60
BONES = ['root', 'pelvis', 'spine_01', 'spine_02', 'spine_03', 'neck_01', 'Head'] + [b + c for c in ('_l', '_r') for b in ('clavicle', 'upperarm', 'lowerarm', 'hand', 'thigh', 'calf', 'foot', 'ball')]
SOFT = .003; X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)); smooth = lambda t: (lambda t: t * t * t * (t * (6 * t - 15) + 10))(max(0., min(1., t)))
class Library:
    """turns against the T-pose, in the space of the parent bone"""
    def __init__(s, files, want):
        s.clips = {}; s.rest = None
        for f, names in zip(files, want):
            bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f); sc = bpy.context.scene; ro = [o for o in sc.objects if o.type == 'ARMATURE'][0]; fps = sc.render.fps; M = ro.matrix_world
            if s.rest is None:
                s.rest = {b: M @ ro.data.bones[b].head_local for b in BONES}; s.up = {b: ro.data.bones[b].parent.name if b != 'root' else None for b in BONES}
            R0 = {b: (M @ ro.data.bones[b].matrix_local).to_quaternion() for b in BONES}
            for n in names:
                a = next(q for q in bpy.data.actions if q.name == n or q.name.startswith(n + '_Arm') or q.name.startswith(n + '.')); ro.animation_data.action = a
                if a.slots: ro.animation_data.action_slot = a.slots[0]
                f0, f1 = a.frame_range; N = round((f1 - f0) / fps * FPS); out = []
                for i in range(N + 1):
                    t = f0 + (f1 - f0) * i / N; sc.frame_set(int(t), subframe=t % 1); W = {b: (M @ ro.pose.bones[b].matrix).to_quaternion() @ R0[b].inverted() for b in BONES}
                    out.append(({b: (W[s.up[b]].inverted() @ W[b] if s.up[b] else W[b]) for b in BONES}, M @ ro.pose.bones['pelvis'].head - s.rest['pelvis']))
                s.clips[n] = soften(out)
    def at(s, n, t, loop=False): # t in seconds
        c = s.clips[n]; N = len(c) - 1; q = t * FPS; q = q % N if loop else max(0, min(N, q)); i = min(int(q), N - 1); return mix(c[i], c[i + 1], q - i)
    def stand(s, st): # places and turns of all bones in the world
        L, d = st; W, P = {}, {}
        for b in BONES:
            u = s.up[b]; W[b] = W[u] @ L[b] if u else L[b].copy(); P[b] = P[u] + W[u] @ (s.rest[b] - s.rest[u]) if u else s.rest[b].copy()
            if b == 'pelvis': P[b] = s.rest[b] + d
        return W, P
def soften(c, w=(.06, .24, .4, .24, .06)): # the library holds straight lines between its keys: round off the corners
    N = len(c); out = []
    for i in range(N):
        q = {b: Quaternion((0, 0, 0, 0)) for b in BONES}; d = Vector()
        for j, a in enumerate(w):
            L, e = c[max(0, min(N - 1, i + j - 2))]; d += e * a
            for b in BONES: q[b] = q[b] + L[b] * (a if L[b].dot(c[i][0][b]) >= 0 else -a)
        out.append(({b: v.normalized() for b, v in q.items()}, d))
    return out
def mix(a, b, k): return ({n: a[0][n].slerp(b[0][n] if a[0][n].dot(b[0][n]) >= 0 else -b[0][n], k) for n in a[0]}, a[1].lerp(b[1], k))
def layer(base, now, first, amount=1., only=None): # what a clip does since its first frame, on top of another
    I = Quaternion(); L = {n: base[0][n] @ I.slerp(first[0][n].inverted() @ now[0][n], amount) if (only is None or n in only) else base[0][n] for n in base[0]}; return L, base[1] + (now[1] - first[1]) * amount
def bend(st, **more): # a lasting change of one joint, degrees about (x, y, z) of the world at rest
    L = dict(st[0])
    for n, (x, y, z) in more.items(): L[n] = L[n] @ (Quaternion(Z, rad(z)) @ Quaternion(X, rad(x)) @ Quaternion(Y, rad(y)))
    return L, st[1]
