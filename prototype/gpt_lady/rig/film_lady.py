"""python3 film_lady.py <folder> <name> <out folder> [part/parts] [samples] : shots of her in motion, 20 pictures a second, and stills beside the card (part 'still')"""
import bpy, json, math, os, sys
from mathutils import Vector
D, who, out = sys.argv[1:4]; part = sys.argv[4] if len(sys.argv) > 4 else '0/1'; os.makedirs(out, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=f'{D}/{who}_rig.blend'); s = bpy.context.scene; arm = bpy.data.objects['rig']; N = json.load(open(f'{D}/{who}.json'))
s.render.engine = 'CYCLES'; s.cycles.samples = int(sys.argv[5]) if len(sys.argv) > 5 else 8; s.cycles.use_denoising = True; s.render.resolution_x, s.render.resolution_y = 720, 900; s.view_settings.view_transform = 'Standard'; s.render.use_persistent_data = True
w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; b = w.node_tree.nodes['Background']; b.inputs[0].default_value = (.055, .085, .12, 1); b.inputs[1].default_value = 1.
def area(at, to, size, power, colour):
    l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'AREA')); l.data.size = size; l.data.energy = power; l.data.color = colour; l.location = at; l.rotation_euler = (Vector(at) - Vector(to)).to_track_quat('Z', 'Y').to_euler(); s.collection.objects.link(l)
area((-1.6, -2.4, 2.0), (0, 0, .7), 1.3, 62, (1, .95, .88)); area((2.2, -1.6, 1.1), (0, 0, .6), 1.6, 20, (.6, .8, 1)); area((1.3, 2.2, 1.9), (0, 0, .7), 1, 30, (.6, .85, 1)); area((-1.8, 1.7, 1.5), (0, 0, .8), .8, 14, (.7, 1, .8))
bpy.ops.mesh.primitive_circle_add(vertices=64, radius=6, fill_type='NGON'); g = bpy.context.object; m = bpy.data.materials.new('g'); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (.03, .05, .06, 1); m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .8; g.data.materials.append(m)
c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(c); s.camera = c; c.data.sensor_fit = 'VERTICAL'; c.data.sensor_height = 24
def look(ang, high, far, at, lens): r = math.radians(ang); at = Vector(at); c.data.lens = lens; c.location = at + Vector((math.sin(r) * far, -math.cos(r) * far, high)); c.rotation_euler = (c.location - at).to_track_quat('Z', 'Y').to_euler()
def pose(n, t):
    arm.animation_data.action = a = bpy.data.actions[n]
    if a.slots: arm.animation_data.action_slot = a.slots[0]
    q = N[n]; t = t % q['len'] if q['loop'] else min(t, q['len']); s.frame_set(int(t * 60), subframe=t * 60 % 1)
def shot(p): s.render.filepath = p; bpy.ops.render.render(write_still=True)
if part != 'still': s.render.resolution_x, s.render.resolution_y = 540, 676; s.cycles.max_bounces = 2
if part == 'still':
    s.cycles.samples = 48; head = lambda: arm.matrix_world @ arm.pose.bones['head'].head
    pose('idle', .5); h = head() + Vector((0, -.02, .03))
    for n, a, e in (('front', 0, 0), ('card', -12, .0), ('half', 40, .02), ('side', 88, 0), ('back', 180, .1)): look(a, e, 2.2, h, 190); shot(f'{out}/s_{n}.png')
    look(-18, .25, 4.2, (0, 0, .53), 80); shot(f'{out}/s_full.png'); pose('atk1', N['atk1']['hit'][0]); look(-35, .35, 4.2, (0, -.05, .55), 80); shot(f'{out}/s_cast.png'); sys.exit()
L = [('idle', 3.6), ('walk', 2 * N['walk']['len']), ('atk1', N['atk1']['len']), ('atk2', N['atk2']['len']), ('idle', 1.0)]; F = []
for k, (n, long) in enumerate(L):
    for i in range(round(long * 20)): F.append((k, n, i / 20, i / 20 / long))
i0, step = map(int, part.split('/'))
for f in range(i0, len(F), step):
    k, n, t, u = F[f]; pose(n, t); v = u * u * (3 - 2 * u)
    if k == 0: look(-38 + 76 * v, .03, 2.3, (0, -.03, .855), 128)
    elif k == 1: look(30, .5, 4.4, (0, 0, .52), 78)
    elif k == 4: look(-25, .35, 4.4, (0, 0, .54), 76)
    else: look(-42 + 14 * u, .35, 4.4, (0, -.05, .54), 76)
    shot(f'{out}/f{f:04d}.png')
print('frames', len(F))
