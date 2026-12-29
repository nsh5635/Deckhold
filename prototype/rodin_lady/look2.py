"""python3 look_lady.py <folder> <name> <out.jpg> [angle] [moments] [size] : a strip of moments of every move"""
import bpy, json, math, sys
from mathutils import Vector
from PIL import Image, ImageDraw
D, who, out = sys.argv[1:4]; ang = float(sys.argv[4]) if len(sys.argv) > 4 else 30; K = int(sys.argv[5]) if len(sys.argv) > 5 else 6; Z = int(sys.argv[6]) if len(sys.argv) > 6 else 300
bpy.ops.wm.open_mainfile(filepath=f'{D}/{who}_rig.blend'); s = bpy.context.scene; arm = bpy.data.objects['rig']; N = {k: v for k, v in json.load(open(f'{D}/{who}.json')).items() if isinstance(v, dict) and 'len' in v}
s.render.engine = 'CYCLES'; s.cycles.samples = 8; s.cycles.use_denoising = False; s.render.resolution_x = s.render.resolution_y = Z; s.view_settings.view_transform = 'Standard'; s.world = w = bpy.data.worlds.new('w'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.7, .7, .75, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .8
r = math.radians(ang); l = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN')); l.data.energy = 2.3; l.rotation_euler = (.8, 0, r - .5); s.collection.objects.link(l); c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); c.data.type = 'ORTHO'; c.data.ortho_scale = 1.35; s.collection.objects.link(c); s.camera = c; d = Vector((math.sin(r), -math.cos(r), .3)); c.location = Vector((0, -.05, .53)) + d * 6; c.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
im = Image.new('RGB', (K * Z, len(N) * Z)); dr = ImageDraw.Draw(im)
for j, (n, q) in enumerate(N.items()):
    arm.animation_data.action = a = bpy.data.actions[n]
    if a.slots: arm.animation_data.action_slot = a.slots[0]
    for i in range(K): f = f'/tmp/_{who}{ang:.0f}.png'; s.frame_set(round(i / (K if q['loop'] else K - 1) * q['len'] * 60)); s.render.filepath = f; bpy.ops.render.render(write_still=True); im.paste(Image.open(f).convert('RGB'), (i * Z, j * Z))
    dr.text((5, j * Z + 5), f"{n} {q['hit'] or ''}", fill='red')
im.save(out, quality=90)
