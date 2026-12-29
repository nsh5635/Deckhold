"""python shoot.py <script.py> <name> <out folder> [clay]   (Blender 5.3 as a module: bpy, numpy, Pillow)
Calls build(name, folder of the script) on an empty scene and photographs what it made: sheet.jpg = front, three quarters, side, back; the face from the front, three quarters, the side; hands; and how the game sees her.
'clay' shows the bare shape, without colours. Also front.png, side.png, back.png, face.png: 1536 px straight-on pictures of the bare shape with their frames in frames.json, to paint over and project back."""
import bpy, json, math, os, sys
from mathutils import Vector
SRC, NAME, OUT = sys.argv[1:4]; OUT = os.path.abspath(OUT); CLAY = 'clay' in sys.argv; os.makedirs(OUT, exist_ok=True); sys.path.insert(0, os.path.dirname(os.path.abspath(SRC)))
bpy.ops.wm.read_factory_settings(use_empty=True); mod = __import__(os.path.splitext(os.path.basename(SRC))[0]); told = mod.build(NAME, os.path.dirname(os.path.abspath(SRC))) or {}
S = bpy.context.scene; S.render.engine = 'CYCLES'; S.cycles.samples = 24; S.cycles.use_denoising = False; S.view_settings.view_transform = 'Standard'
S.world = bpy.data.worlds.new('w'); S.world.use_nodes = True; S.world.node_tree.nodes['Background'].inputs[0].default_value = (.62, .64, .7, 1); S.world.node_tree.nodes['Background'].inputs[1].default_value = .75
for e, r in ((2.4, (.75, .1, -.55)), (.8, (1.1, 0, 1.2))): l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = e; l.data.angle = .2; l.rotation_euler = r; S.collection.objects.link(l)
meshes = [o for o in S.objects if o.type == 'MESH']; dg = bpy.context.evaluated_depsgraph_get(); n = 0
for o in meshes: m = o.evaluated_get(dg).to_mesh(); m.calc_loop_triangles(); n += len(m.loop_triangles)
print('triangles', n, 'loose bones', sorted({g.name for o in meshes for g in o.vertex_groups}))
grey = bpy.data.materials.new('clay'); grey.use_nodes = True; grey.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.62, .57, .53, 1); grey.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .7
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); S.collection.objects.link(cam); S.camera = cam; cam.data.clip_start = .01
def shot(f, at, wide, yaw=0, pitch=0, px=(600, 600), lens=None, clay=CLAY):
    S.view_layers[0].material_override = grey if clay else None; at = Vector(at); y, p = math.radians(yaw), math.radians(pitch); d = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p)))
    cam.data.type = 'PERSP' if lens else 'ORTHO'; far = wide * lens if lens else 4; cam.data.ortho_scale = wide
    if lens: cam.data.angle = 2 * math.atan(.5 / lens)
    cam.location = at + d * far; cam.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); S.render.resolution_x, S.render.resolution_y = px; S.render.filepath = os.path.join(OUT, f); bpy.ops.render.render(write_still=True); return os.path.join(OUT, f)
hd = Vector(told.get('head', (0, -.03, .915))); hr = Vector(told.get('handR', (-.27, -.1, .58)))
A = [shot(f'_{i}.png', (0, 0, .52), 1.16, y, px=(560, 760) if 0 else (700, 700)) for i, y in enumerate((0, 38, 90, 180))]
B = [shot('_4.png', hd, .24, 0, 0, (700, 700), 5), shot('_5.png', hd, .24, 38, 5, (700, 700), 5), shot('_6.png', hd, .24, 90, 0, (700, 700), 5), shot('_7.png', hr, .2, -30, 10, (700, 700))]
C = [shot('_8.png', (0, 0, .5), 1.5, 12, 32, (350, 350), 4), shot('_9.png', (0, 0, .5), 1.5, -35, 32, (350, 350), 4), shot('_a.png', (0, 0, .5), 1.5, 180, 32, (350, 350), 4)]
from PIL import Image
W = Image.new('RGB', (2800, 1750), (90, 90, 100))
for i, f in enumerate(A + B): W.paste(Image.open(f).convert('RGB'), (i % 4 * 700, i // 4 * 700))
for i, f in enumerate(C): W.paste(Image.open(f).convert('RGB'), (i * 350, 1400))
W.save(os.path.join(OUT, 'sheet.jpg'), quality=92)
if CLAY:
    fr = {}
    for f, at, w, y in (('front', (0, 0, .52), 1.1, 0), ('side', (0, 0, .52), 1.1, 90), ('back', (0, 0, .52), 1.1, 180), ('face', tuple(hd), .22, 0), ('face34', tuple(hd), .22, 45), ('face_side', tuple(hd), .22, 90)): shot(f + '.png', at, w, y, 0, (1536, 1536)); fr[f] = dict(centre=[round(q, 4) for q in at], width=w, yaw=y)
    json.dump(fr, open(os.path.join(OUT, 'frames.json'), 'w'), indent=1)
