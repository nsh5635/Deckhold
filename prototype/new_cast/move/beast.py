"""python3 beast.py bat|rider out_dir : the two figures that no walking clip fits. Their moves are written here; the rider's upper body still wears library clips."""
from anyrig import *; from PIL import Image
who, OUT = sys.argv[1:3]; TAU = 2 * math.pi; sin, cos = math.sin, math.cos
ramp = lambda t, a, b: smooth((t - a) / (b - a)); bump = lambda t, a, b, c, d: ramp(t, a, b) * (1 - ramp(t, c, d))
R = lambda ax, d: Quaternion(ax, rad(d)); st = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def load(path):
    bpy.ops.wm.open_mainfile(filepath=path); me = [o for o in bpy.data.objects if o.type == 'MESH'][0]
    for o in list(bpy.data.objects):
        if o != me: bpy.data.objects.remove(o)
    me.data.transform(me.matrix_world); me.matrix_world = Matrix(); return me
def loose(me, least): # crumbs that hang in the air
    import bmesh; bm = bmesh.new(); bm.from_mesh(me.data); seen = set(); gone = []
    for v in bm.verts:
        if v in seen: continue
        part, todo = [], [v]; seen.add(v)
        while todo:
            u = todo.pop(); part.append(u)
            for e in u.link_edges:
                o = e.other_vert(u)
                if o not in seen: seen.add(o); todo.append(o)
        if len(part) < least: gone += part
    print('crumbs', len(gone)); bmesh.ops.delete(bm, geom=gone, context='VERTS'); bm.to_mesh(me.data); bm.free()
arr = lambda me: np.array([v.co for v in me.data.vertices])
def geo(co, F, seg, q=.016): # weights by the way through the body from each bone's line
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import dijkstra; from scipy import ndimage as N; from scipy.spatial import cKDTree
    lo = co.min(0) - 3 * q; n = np.ceil((co.max(0) - lo) / q).astype(int) + 3; full = np.zeros(n, bool); T = co[F]; r = np.random.default_rng(1); e = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; m = np.maximum(3, (e / (q * q) * 9).astype(int)); i = np.repeat(np.arange(len(T)), m); a, b = r.random((2, len(i))); f = a + b > 1; a[f], b[f] = 1 - a[f], 1 - b[f]
    full[tuple(((T[i, 0] + (T[i, 1] - T[i, 0]) * a[:, None] + (T[i, 2] - T[i, 0]) * b[:, None] - lo) / q).astype(int).T)] = True; full = N.binary_fill_holes(full); id_ = np.full(n, -1); cells = np.argwhere(full); id_[full] = np.arange(len(cells)); I, K, Wt = [], [], []
    for d in np.ndindex(3, 3, 3):
        d = np.array(d) - 1
        if tuple(d) <= (0, 0, 0): continue
        t = id_[tuple((cells + d).T)]; ok = t >= 0; I.append(np.where(ok)[0]); K.append(t[ok]); Wt.append(np.full(ok.sum(), np.linalg.norm(d) * q))
    g = coo_matrix((np.concatenate(Wt), (np.concatenate(I), np.concatenate(K))), (len(cells),) * 2).tocsr(); tree = cKDTree(lo + (cells + .5) * q); _, near = tree.query(co); D = []
    for a, z, fat in seg: t = np.linspace(.1, .9, 14)[:, None]; a, z = np.array(a), np.array(z); D.append(dijkstra(g, False, np.unique(tree.query(a + (z - a) * t)[1]), min_only=True)[near] / fat)
    D = np.stack(D, 1); D[~np.isfinite(D)] = 9; return 1 / (D + .012) ** 5
def even(w, F, n):
    from scipy.sparse import coo_matrix; w = w / w.sum(1, keepdims=True); E = np.r_[F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]; A = coo_matrix((np.ones(len(E) * 2), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (len(w),) * 2).tocsr(); A.data[:] = 1; deg = np.asarray(A.sum(1)).ravel() + 1e-9
    for _ in range(n): w = .5 * w + .5 * (A @ w) / deg[:, None]
    np.put_along_axis(w, np.argsort(-w, 1)[:, 4:], 0, 1); return w / w.sum(1, keepdims=True)
tris = lambda me: (me.data.calc_loop_triangles(), np.array([t.vertices for t in me.data.loop_triangles]))[1]
def limb(a0, b0, c0, hip, goal, pole, f0): # two bones to a goal, the joint towards the pole
    l1, l2 = (b0 - a0).length, (c0 - b0).length; v = goal - hip; L = min(v.length, (l1 + l2) * .998); v.normalize(); goal = hip + v * L; p = (pole - v * pole.dot(v)).normalized(); x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); k = hip + v * x + p * math.sqrt(max(0, l1 * l1 - x * x)); return turn(b0 - a0, f0, k - hip, p), turn(c0 - b0, f0, goal - k, p)
def bake(me, w, names, up, head, plays, notes, free, size):
    S = bpy.context.scene; arm = bpy.data.objects.new('rig', bpy.data.armatures.new('rig')); S.collection.objects.link(arm); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
    for b in names: e = arm.data.edit_bones.new(b); e.head = head[b]; e.tail = e.head + Vector((0, .05, 0)); e.roll = 0; e.parent = arm.data.edit_bones[up[b]] if up[b] else None
    bpy.ops.object.mode_set(mode='POSE'); rest = {b: arm.data.bones[b].matrix_local.copy() for b in names}
    for b in names: me.vertex_groups.new(name=b)
    for i, r in enumerate(w):
        for j in np.where(r > .004)[0]: me.vertex_groups[names[j]].add([i], float(r[j]), 'REPLACE')
    me.parent = arm; me.modifiers.new('rig', 'ARMATURE').object = arm; arm.animation_data_create(); S.render.fps = FPS
    for b in arm.pose.bones: b.rotation_mode = 'QUATERNION'
    for name, (fn, long, loop, hits) in plays.items():
        n = round(long * FPS); act = bpy.data.actions.new(name); act.use_fake_user = True; arm.animation_data.action = act; last = {}
        for f in range(n + 1):
            D, pos = fn(0 if loop and f == n else f / FPS)
            for b in names: pos.setdefault(b, None); D.setdefault(b, D[up[b]] if up[b] else Quaternion()); pos[b] = pos[b] if pos[b] is not None else (pos[up[b]] + D[up[b]] @ (head[b] - head[up[b]]) if up[b] else head[b].copy())
            T = {b: Matrix.Translation(pos[b]) @ D[b].to_matrix().to_4x4() @ rest[b].to_3x3().to_4x4() for b in names}
            for b in names:
                u = up[b]; q = ((T[u] @ rest[u].inverted() @ rest[b]) if u else rest[b]).inverted() @ T[b]; pb = arm.pose.bones[b]; r = q.to_quaternion()
                if b in last and last[b].dot(r) < 0: r.negate()
                last[b] = r; pb.rotation_quaternion = r; pb.keyframe_insert('rotation_quaternion', frame=f)
                if b in free: pb.location = q.translation; pb.keyframe_insert('location', frame=f)
        notes[name] = dict(len=round(n / FPS, 3), loop=loop, hit=hits); tk = arm.animation_data.nla_tracks.new(); tk.name = name; tk.strips.new(name, 0, act); tk.mute = True; print(name, n, flush=True)
    arm.animation_data.action = None; bpy.ops.object.mode_set(mode='OBJECT'); os.makedirs(OUT, exist_ok=True); al = [k for k in notes if k[:3] == 'atk']; notes['blows'] = dict(one=al, many=al); json.dump(notes, open(f'{OUT}/{who}.json', 'w')); bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{who}.blend')
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{who}.glb', export_animation_mode='NLA_TRACKS', export_force_sampling=False, export_optimize_animation_size=True, export_image_format='JPEG', export_jpeg_quality=88); print('done', os.path.getsize(f'{OUT}/{who}.glb'))

if who == 'bat':
    me = load('/tmp/low/bat_low.blend'); me.name = 'bat'; loose(me, 60); co = arr(me); k = 1 / (co[:, 2].max() - co[:, 2].min()); low = co[:, 2].min(); up_ = lambda p: Vector((p[0] * k, (p[1] + .12) * k, (p[2] - low) * k)); F = tris(me)
    names = ['root', 'body', 'chest', 'head', 'tail', 'tail2']; up = dict(root=None, body='root', chest='body', head='chest', tail='body', tail2='tail'); h0 = dict(root=(0, -.12, low), body=(0, -.08, -.08), chest=(0, -.13, .06), head=(0, -.2, .15), tail=(0, .03, -.17), tail2=(0, .1, -.25))
    for c, m in (('L', 1), ('R', -1)):
        for b, u, p in (('wing', 'chest', (.115, -.13, .17)), ('tip', 'wing', (.225, -.15, .29)), ('leg', 'body', (.09, -.08, -.13)), ('foot', 'leg', (.1, -.03, -.3))): names.append(b + c); up[b + c] = u if u in names else u + c; h0[b + c] = (p[0] * m, p[1], p[2])
    x, y, z = np.abs(co[:, 0]), co[:, 1], co[:, 2]; edge = np.where(z > .22, .16, np.where(z < 0, .165, .11)); wing = st(x, edge - .02, edge + .025) * (z > -.13); tail = st(y, .01, .05) * (z < -.12) * (x < .06) * (1 - wing); leg = st(-z, .1, .2) * (1 - wing) * (1 - tail) * (z < -.08); d = (y + .15) * -.62 + (z - .11) * .78; head = st(d, 0, .09) * (1 - wing) * (x < .16); rest_ = 1 - wing - tail - leg - head * (1 - leg); chest = st(z, -.07, .09)
    w = np.zeros((len(co), len(names))); W = lambda b, v: w.__setitem__((slice(None), names.index(b)), v); W('body', np.clip(rest_, 0, 1) * (1 - chest)); W('chest', np.clip(rest_, 0, 1) * chest); W('head', head); t2 = st(y, .07, .13); W('tail', tail * (1 - t2)); W('tail2', tail * t2); foot = st(-z, .27, .33); tp = st(x, .19, .28)
    for c, m in (('L', 1), ('R', -1)): s_ = co[:, 0] * m > 0; W('wing' + c, wing * (1 - tp) * s_); W('tip' + c, wing * tp * s_); W('leg' + c, leg * (1 - foot) * s_); W('foot' + c, leg * foot * s_)
    w = even(w + 1e-9, F, 5); me.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation((0, .12, -low))); H = {b: up_(p) for b, p in h0.items()}
    def pose(ph, at=(0, 0, .34), lean=28, amp=38, lift=8, turn_=0, roll=0, nod=0, sweep=62, legs=35, fold=0, own=1.):
        """ph: the wings' beat; lean: degrees forward; fold: 0..1 wings drawn in"""
        a = sin(ph); lag = sin(ph - .9); bob = -cos(ph - .5) * .035 * own; B = R(Z, turn_) @ R(Y, roll) @ R(X, lean); D = dict(root=Quaternion(), body=B, chest=B @ R(X, -4 + 3 * a), head=B @ R(X, -lean * .75 + nod - 3 * a), tail=B @ R(X, -30 + 10 * lag), tail2=B @ R(X, -40 + 22 * sin(ph - 1.6)))
        for c, m in (('L', 1), ('R', -1)): D['wing' + c] = D['chest'] @ R(Z, m * (fold * 62)) @ R(Y, -m * (lift + amp * a) * (1 - fold * .6)) @ R(X, sweep + 10 * cos(ph)); D['tip' + c] = D['wing' + c] @ R(Y, -m * (lag * amp * .62 - 12) * (1 - fold)) @ R(Z, m * fold * 70); D['leg' + c] = B @ R(X, legs + 5 * lag); D['foot' + c] = D['leg' + c] @ R(X, 25)
        return D, dict(body=H['body'] + Vector(at) + Vector((0, 0, bob)))
    beat = TAU / (1 / 2.4) # beats a second
    def idle(t): return pose(t * TAU * 5 / 2.5, at=(.02 * sin(t * TAU / 2.5), 0, .34 + .02 * sin(t * TAU / 1.25)), lean=22, turn_=3 * sin(t * TAU / 2.5))
    def walk(t): return pose(t * TAU * 2 / .8, at=(0, 0, .34), lean=48, amp=44, legs=50)
    def hit(t): b = bump(t, 0, .08, .2, .6); return pose(t * TAU * 1 / .6, at=(0, .16 * b, .34 + .05 * b), lean=22 - 48 * b, roll=14 * b, nod=-15 * b, lift=8 + 30 * b)
    def bite(t): a = bump(t, 0, .2, .24, .36); b = bump(t, .22, .38, .5, .95); return pose(t * TAU * 2, at=(0, .12 * a - .3 * b, .34 + .13 * a - .16 * b), lean=22 - 26 * a + 40 * b, nod=-14 * a + 26 * bump(t, .3, .4, .44, .6), lift=8 + 34 * a, amp=38 * (1 - .75 * max(a, b)), legs=35 - 60 * b, fold=.3 * b)
    def claw(t): a = bump(t, 0, .2, .24, .36); b = bump(t, .22, .36, .46, .95); return pose(t * TAU * 2, at=(0, .08 * a - .24 * b, .34 + .16 * a - .02 * b), lean=22 - 10 * a - 52 * b, nod=10 * b, lift=8 + 30 * b, amp=38 * (1 - .7 * max(a, b)), legs=30 - 95 * b)
    def ready(t): b = bump(t, .1, .45, 1.1, 1.6); return pose(t * TAU * 3 / 1.6, at=(0, -.03 * b, .34 + .12 * b), lean=22 - 34 * b, nod=(-22 + 5 * sin(t * 40)) * b, lift=8 + 26 * b, amp=38 * (1 - .8 * b), sweep=62 - 50 * b, legs=35 - 25 * b)
    def fall(t): g = min(1, t / .62) ** 2; q = ramp(t, .1, .62); e = ramp(t, .55, .85); D, p = pose(5 + 9 * min(t, .6), at=(0, .1 * q, .34 * (1 - g) - .23 * e + .03 * bump(t, .62, .7, .72, .84)), lean=22 + 63 * q, roll=30 * bump(t, 0, .25, .35, .62), turn_=25 * q, amp=38 * (1 - e), lift=8 + 14 * (1 - e), nod=20 * e, legs=20, fold=.35 * e, own=1 - q, sweep=62 - 45 * e); return D, p
    bake(me, w, names, up, H, dict(idle=(idle, 2.5, True, []), walk=(walk, .8, True, []), hit=(hit, .6, False, []), fall=(fall, 1.6, False, []), ready=(ready, 1.6, False, [.45]), atk1=(bite, 1., False, [.38]), atk2=(claw, 1., False, [.36])), dict(walk_note=0) and {}, ['body'], 1)
    n = json.load(open(f'{OUT}/bat.json')); n['pace'] = 1.1; n['thud'] = .62; json.dump(n, open(f'{OUT}/bat.json', 'w'))
else:
    from who import W; from acts import plays as P_; lib = Library(['/tmp/ual/UAL1_Standard.glb'], [['Idle_Loop', 'Punch_Cross', 'Hit_Chest', 'Death01']]); J = W['rider']; K = 1 / 1.5 # a rider to a deer one high
    # one set of pictures: the deer in the left half, the rider and lance in the right
    for n in ('color', 'normal', 'orm'):
        a = Image.new('RGB', (2048, 2048)); a.paste(Image.open(f'/tmp/low/deer_{n}.png').convert('RGB').resize((1024, 2048), Image.LANCZOS), (0, 0)); a.paste(Image.open(f'/tmp/arm/rider_{n}.png').convert('RGB').resize((1024, 2048), Image.LANCZOS), (1024, 0)); a.save(f'/tmp/arm/mounted_{n}.png')
    me = load('/tmp/low/deer4_low.blend'); me.name = 'rider'; co = arr(me); F = tris(me); low = co[:, 2].min(); k = 1 / (co[:, 2].max() - low); cy = .08
    names = ['root', 'body', 'chest', 'neck', 'head', 'tail']; up = dict(root=None, body='root', chest='body', neck='chest', head='neck', tail='body'); h0 = dict(root=(0, cy, low), body=(0, .3, .02), chest=(0, .0, .02), neck=(0, -.17, .07), head=(0, -.25, .2), tail=(0, .37, .04)); end = dict(body=(0, .05, .02), chest=(0, -.18, .0), neck=(0, -.25, .18), head=(0, -.42, .17), tail=(0, .39, -.06)); fat = dict(body=1.8, chest=1.7, neck=1.3, head=1.2)
    legs = dict(fL=((.09, -.12, -.06), (.085, -.08, -.28), (.08, -.085, -.41), (.08, -.14, -.45)), fR=((-.09, -.12, -.06), (-.085, -.08, -.28), (-.08, -.085, -.41), (-.08, -.14, -.45)), bL=((.1, .3, -.02), (.12, .42, -.23), (.12, .445, -.385), (.125, .43, -.42)), bR=((-.1, .3, -.02), (-.12, .42, -.23), (-.12, .445, -.385), (-.125, .43, -.42)))
    for c, (a, b, e, g) in legs.items():
        for n, u, p, q, f in (('up', 'chest' if c[0] == 'f' else 'body', a, b, 1.15), ('lo', 'up' + c, b, e, 1), ('hoof', 'lo' + c, e, g, 1)): names.append(n + c); up[n + c] = u; h0[n + c] = p; end[n + c] = q; fat[n + c] = f
    B1 = names[1:]; w = geo(co, F, [(h0[b], end[b], fat.get(b, 1)) for b in B1])
    trunk = st(co[:, 2], -.13, -.02); ant = st(co[:, 2], .24, .28)
    for j, b in enumerate(B1):
        if b[:2] in ('up', 'lo', 'ho'): w[:, j] *= (1 - trunk) + .02 * trunk; side = co[:, 0] * (1 if b[-1] == 'L' else -1); w[:, j] *= st(side, -.02, .02)
        elif b != 'tail': w[:, j] *= 1 - .97 * st(-co[:, 2], .17, .24)
        if b != 'head': w[:, j] *= 1 - ant
        if b == 'head': w[:, j] += ant * 1e6
    saddle = (co[:, 1] > -.03) & (co[:, 1] < .21) & (co[:, 2] > -.07); w[saddle] *= [0 if b[:2] in ('up', 'lo', 'ho') else 1 for b in B1]
    w = np.c_[np.zeros(len(co)), even(w, F, 7)]; me.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation((0, -cy, -low))); H = {b: Vector((p[0] * k, (p[1] - cy) * k, (p[2] - low) * k)) for b, p in h0.items()}
    for u in me.data.uv_layers.active.data: u.uv.x *= .5
    uvn = me.data.uv_layers.active.name; mat = me.data.materials[0]; nd = len(co)
    # the rider: his own skeleton, one high * K, his seat on the saddle
    with bpy.data.libraries.load(J['src']) as (a, b_): b_.objects = [n for n in a.objects if n == 'rider']
    ri = b_.objects[0]; bpy.context.scene.collection.objects.link(ri); ri.data.uv_layers.active.name = uvn
    for u in ri.data.uv_layers.active.data: u.uv.x = .5 + .5 * u.uv.x
    rc = arr(ri); held = np.zeros(len(rc), int); ri.data.attributes['held'].data.foreach_get('value', held); rf = tris(ri); body = Body(J, lib, 'R'); keep = held == 0; ren = np.cumsum(keep) - 1; rb, rw = skin(rc[keep], ren[rf[keep[rf].all(1)]], body, J)
    big = K / (J['top'][2] - J['floor']); up1 = lambda p: (p[0] * big, p[1] * big, (p[2] - J['floor']) * big); pts = [q for q in J if q in ('top', 'head', 'neck', 'chest', 'spine', 'pelvis', 'grip') or q[:-1] in ('sh', 'el', 'wr', 'tip', 'hip', 'kn', 'an', 'toe')]; J = J | {q: up1(J[q]) for q in pts} | dict(floor=0.); body = Body(J, lib, 'R')
    ri.data.transform(Matrix.Scale(big, 4) @ Matrix.Translation((0, 0, -J_floor)) if (J_floor := W['rider']['floor']) else Matrix()); SEAT = Vector((0, (.075 - cy) * k, (.15 - low) * k + .035)); ps = body.head['pelvis'].copy(); shift = SEAT - ps; ri.data.transform(Matrix.Translation(shift)); ro = [b for b in body.order if b != 'root']; rn = {b: 'weapon' if b == 'weapon' else 'r_' + b for b in ro}
    for b in ro: u = body.up[b]; names.append(rn[b]); up[rn[b]] = 'chest' if u == 'root' else rn[u]; H[rn[b]] = body.head[b] + shift
    full = np.zeros((nd + len(rc), len(names))); full[:nd, :w.shape[1]] = w; ii = nd + np.where(keep)[0]
    for j, b in enumerate(rb): full[ii, names.index('r_' + b)] = rw[:, j]
    full[nd + np.where(held > 0)[0], names.index('weapon')] = 1
    ri.data.materials.clear(); ri.data.materials.append(mat); bpy.ops.object.select_all(action='DESELECT'); ri.select_set(True); me.select_set(True); bpy.context.view_layer.objects.active = me; bpy.ops.object.join()
    for t in mat.node_tree.nodes:
        if t.type == 'TEX_IMAGE': n = next((n for n in ('color', 'normal', 'orm') if n in t.image.name.lower() or n in t.image.filepath.lower()), 'color'); i = bpy.data.images.load(f'/tmp/arm/mounted_{n}.png'); i.name = f'rider_{n}'; i.colorspace_settings.name = 'sRGB' if n == 'color' else 'Non-Color'; t.image = i
    reach = float(-(np.array([v.co for v in me.data.vertices])[nd + np.where(held > 0)[0]][:, 1].min() - H['weapon'].y)); G = lib.at('Idle_Loop', 0); AIM = Vector((0, -.6, 5)); f0 = Vector((0, -1, 0)); J['reach'] = 0
    def deer(feet, sink=0, pitch=0, roll=0, yaw=0, y=0, neck=0, head=0, flex=0, tail=0):
        """feet: {leg: (forward, up)} from where they stand"""
        b0 = Quaternion() ; B = R(Z, yaw) @ R(Y, roll) @ R(X, pitch); at = H['body'] + Vector((0, y, -sink)); D = dict(body=B, chest=B @ R(X, flex)); mid = Vector((0, .0, H['body'].z)); at = mid + Vector((0, y, -sink)) + B @ (H['body'] - mid); D['neck'] = D['chest'] @ R(X, neck); D['head'] = D['neck'] @ R(X, head); D['tail'] = B @ R(X, tail); pos = dict(body=at); pos['chest'] = at + B @ (H['chest'] - H['body'])
        for c in legs:
            u = 'chest' if c[0] == 'f' else 'body'; a, b, e = H['up' + c], H['lo' + c], H['hoof' + c]; hip = pos[u] + D[u] @ (a - H[u]); f, l, tw = (*feet.get(c, (0, 0)), 0)[:3]; goal = e + Vector((0, -f, l)); D['up' + c], D['lo' + c] = limb(a, b, e, hip, goal, Vector((0, -1 if c[0] == 'f' else 1, 0)), Vector((0, -1 if c[0] == 'f' else 1, 0))); D['hoof' + c] = R(X, tw)
        return D, pos
    def rider(D, pos, state, p, lean=0, bob=0, off=None, legs_=1.):
        d, q = body.wear(state, p); C, base = D['chest'], pos['chest'] + D['chest'] @ (H['r_pelvis'] - H['chest']) + Vector((0, 0, bob)); T = C @ R(X, lean)
        if off: T = off[0] @ T; base = base + off[1]
        un = d['pelvis'].inverted(); hold = Quaternion().slerp(d['pelvis'], .35)
        for b in ro: D[rn[b]] = T @ hold @ un @ d[b]; pos[rn[b]] = base + T @ hold @ un @ (q[b] - q['pelvis'])
        for c, m in (('L', 1), ('R', -1)):
            th = Vector((m * .62, -.62, -.42)).normalized(); sh = Vector((-m * .12, .22, -1)).normalized(); pole = Vector((m * .35, -1, .2)); th = (th * legs_ + Vector((m * .3, -.1, -.9)) * (1 - legs_)).normalized(); u = 'leg' + c; D[rn[u]] = T @ turn(body.dir['leg' + c], f0, th, pole); D[rn['shin' + c]] = T @ turn(body.dir['shin' + c], f0, sh, pole); D[rn['foot' + c]] = T @ R(Z, m * 18); D[rn['toe' + c]] = T @ R(Z, m * 18)
            for b in ('leg', 'shin', 'foot', 'toe'): u = body.up[b + c]; pos[rn[b + c]] = pos[rn[u]] + D[rn[u]] @ (H[rn[b + c]] - H[rn[u]])
        return D, pos
    low_aim = lambda s: tuple(AIM.lerp(Vector((0, -5, 1.3)), s))
    def idle(t): a = sin(t * TAU / 2.5); D, p = deer({}, sink=.004 + .004 * a, neck=3 * a, head=-2 * a + 4 * sin(t * TAU / 1.25), tail=8 * sin(t * TAU / .833)); return rider(D, p, lib.at('Idle_Loop', t, True), dict(swing=0, aim=low_aim(0)))
    LONG = .9; STR = .115; DUTY = .6 # a four-beat walk at the card's own speed
    def gait(t, amount=1.):
        ph = t / LONG % 1; feet = {}
        for c, o in dict(bL=0, fL=.75, bR=.5, fR=.25).items():
            q = (ph + o) % 1; mid = H['hoof' + c].y; want = -.1 * k + (0 - cy) * k if c[0] == 'f' else (.37 - cy) * k; base = mid - want
            if q < DUTY: f, l, tw = STR * (1 - 2 * q / DUTY), 0, 0
            else: s = (q - DUTY) / (1 - DUTY); e = s * s * (3 - 2 * s); f, l, tw = STR * (2 * e - 1), .075 * sin(math.pi * s) ** 1.3, 45 * sin(math.pi * min(1, s * 1.25)) * (1 if s < .8 else 1)
            feet[c] = ((base + f) * amount, l * amount, tw * amount)
        return feet, ph
    def walk(t): feet, ph = gait(t); b = cos(ph * 2 * TAU + .3); D, p = deer(feet, sink=.012 - .007 * b, pitch=.8 * sin(ph * 2 * TAU), roll=1.2 * sin(ph * TAU), neck=5 + 4 * b, head=-4 - 3 * b, tail=-12 + 6 * b); return rider(D, p, lib.at('Idle_Loop', t % .5, True) if 0 else G, dict(swing=0, aim=low_aim(.25)), lean=4, bob=.005 * cos(ph * 2 * TAU - .7))
    def hit(t): b = bump(t, 0, .07, .2, .6); D, p = deer(dict(fL=(-.05 * b, 0)), y=.05 * b, sink=.02 * b, pitch=-5 * b, neck=-14 * b, head=12 * b); return rider(D, p, mix(mix(G, lib.at('Hit_Chest', t), ramp(t, 0, .06)), G, ramp(t, .3, .6)), dict(swing=0, aim=low_aim(0)), lean=-10 * b)
    def rear(t): b = bump(t, .1, .55, .85, 1.35); w_ = sin(t * 13) * .05 * b; D, p = deer(dict(fL=(.08 * b, .34 * b + w_, 60 * b), fR=(.02 * b, .36 * b - w_, 60 * b)), pitch=0, neck=-6 * b, head=22 * b); return D, p, b
    def rise(D, p, a, about): # the whole deer about its hind hooves
        return
    def tilt(t, b, feet, **more): # up on the hind legs: turn the trunk about the hips
        D, p = deer(feet, **more); return D, p
    def ready(t): b = bump(t, .1, .5, .85, 1.4); w_ = sin(t * 14) * .05 * b; hipz = -26 * b; Bq = R(X, hipz); lift_ = (H['chest'].y - H['body'].y); up_z = -sin(rad(-hipz)) * lift_; D, p = deer(dict(fL=(.02 * b, .30 * b + w_, 70 * b), fR=(-.05 * b, .25 * b - w_, 70 * b)), pitch=hipz, sink=-.02 * b - .13 * b, y=.03 * b, neck=8 * b, head=16 * b); return rider(D, p, G, dict(swing=0, aim=low_aim(0)), lean=20 * b)
    def lance(t): a = bump(t, 0, .22, .26, .4); b = bump(t, .24, .4, .52, 1.05); D, p = deer(dict(fL=(.1 * b, .06 * bump(t, .2, .3, .31, .4)), fR=(.04 * b, .0)), y=.06 * a - .14 * b, sink=.02 * a + .03 * b, pitch=-3 * a + 4 * b, neck=-8 * a + 20 * b, head=6 * a - 6 * b); s = ramp(t, 0, .22) * (1 - ramp(t, .65, 1.08)); return rider(D, p, mix(mix(G, lib.at('Punch_Cross', max(0, t - .1)), ramp(t, .05, .25)), G, ramp(t, .65, 1.05)), dict(swing=0, aim=low_aim(s)), lean=-8 * a + 16 * b)
    def gore(t): a = bump(t, 0, .22, .26, .4); b = bump(t, .26, .4, .42, .62); D, p = deer(dict(fL=(.08 * b, 0)), y=.05 * a - .12 * bump(t, .24, .4, .5, 1.0), sink=.05 * a, pitch=5 * a - 6 * b, neck=42 * a - 22 * b, head=18 * a - 24 * b); return rider(D, p, G, dict(swing=0, aim=low_aim(.3 * a)), lean=-6 * a + 4 * b)
    def fall(t): # the forelegs give way, both roll onto the side
        a = ramp(t, 0, .4); b = ramp(t, .3, .85); e = .015 * bump(t, .85, .92, .93, 1.05); D, p = deer(dict(fL=(-.1 * a, 0, -60 * a), fR=(-.05 * a, 0, -60 * a)), sink=.16 * a, pitch=9 * a, neck=18 * a, head=-8 * a); X_ = R(Y, 84 * b); piv = Vector((-.13 * k, 0, 0)); sl = Vector((0, 0, .0 + e)); out = Vector((-.1 * b, 0, 0))
        D, p = rider(D, p, G, dict(swing=0, aim=low_aim(.8 * b)), lean=14 * a)
        for b_ in list(D): D[b_] = X_.inverted() @ D[b_] if 0 else R(Y, -84 * b) @ D[b_]
        for b_ in list(p): v = p[b_] - piv; p[b_] = piv + R(Y, -84 * b) @ v + out + sl + Vector((0, 0, .1 * b))
        return D, p
    pl = dict(idle=(idle, 2.5, True, []), walk=(walk, LONG, True, []), hit=(hit, .6, False, []), fall=(fall, 1.6, False, []), ready=(ready, 1.5, False, [.5]), atk1=(lance, 1.1, False, [.4]), atk2=(gore, 1.0, False, [.4]))
    bake(me, full, names, up, H, pl, dict(hand=dict(tip=round(reach, 3), way=[0, -1, 0]), pace=round(2 * STR / (DUTY * LONG), 3), thud=.85), ['body', 'r_pelvis', 'r_armL', 'r_armR'], 1)
