"""The free tool gave the deer six legs, but its left half (+x) holds one good fore and one good hind leg: take the spare hind leg there away, close the skin, and mirror that half."""
import bpy, bmesh
bpy.ops.wm.open_mainfile(filepath='/tmp/low/deer_low.blend'); me = [o for o in bpy.data.objects if o.type == 'MESH'][0]; me.data.transform(me.matrix_world); me.matrix_world.identity()
bm = bmesh.new(); bm.from_mesh(me.data); uv = bm.loops.layers.uv.active
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(1, 0, 0), clear_inner=True)
for v in bm.verts:
    if abs(v.co.x) < 1e-4: v.co.x = 0
def spare(v):
    x, y, z = v
    return (.1 < y < min(.33, .185 + 1.28 * (-.1 - z)) and z < -.135 and (z < -.2 or x < .106)) or (z < -.36 and .1 < y < .28)
gone = [v for v in bm.verts if spare(v.co)]; print('P gone', len(gone)); bmesh.ops.delete(bm, geom=gone, context='VERTS')
seen = set() # what is left hanging in the air
parts = []
for v in bm.verts:
    if v in seen: continue
    p, todo = [], [v]; seen.add(v)
    while todo:
        u = todo.pop(); p.append(u)
        for e in u.link_edges:
            o = e.other_vert(u)
            if o not in seen: seen.add(o); todo.append(o)
    parts.append(p)
print('P parts', [len(p) for p in parts]); bmesh.ops.delete(bm, geom=[v for p in parts if len(p) < 400 for v in p], context='VERTS')
open_ = [e for e in bm.edges if e.is_boundary and not all(v.co.x == 0 for v in e.verts)]; print('P open', len(open_)); todo = set(open_); n = 0
while todo: # a fan over every hole
    ring, grow = [], [todo.pop()]
    while grow:
        e = grow.pop(); ring.append(e)
        for v in e.verts:
            for o in v.link_edges:
                if o in todo: todo.remove(o); grow.append(o)
    vs = {v for e in ring for v in e.verts}; c = sum((v.co for v in vs), me.location * 0) / len(vs); c.x = 0 if any(v.co.x == 0 for v in vs) else c.x; mid = bm.verts.new(c); fan = []
    for e in ring:
        l0 = e.link_loops[0]; f = bm.faces.new((l0.link_loop_next.vert, l0.vert, mid)); f.smooth = True; f.material_index = 0; a = l0[uv].uv.copy(); b = l0.link_loop_next[uv].uv.copy(); f.loops[0][uv].uv = b; f.loops[1][uv].uv = a; f.loops[2][uv].uv = (a + b) / 2; n += 1
print('P new', n)
two = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])['geom']
for v in two:
    if isinstance(v, bmesh.types.BMVert): v.co.x *= -1
bmesh.ops.reverse_faces(bm, faces=[f for f in two if isinstance(f, bmesh.types.BMFace)]); bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts if v.co.x == 0], dist=1e-5)
bm.to_mesh(me.data); bm.free(); bpy.ops.wm.save_as_mainfile(filepath='/tmp/low/deer4_low.blend')
