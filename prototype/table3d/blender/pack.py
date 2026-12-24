"""Turns table.glb into files a web page can load without a loader:
  python pack.py table.glb WEB_DIR  ->  WEB_DIR/model.js (shapes) and WEB_DIR/tex/*.jpg"""
import base64, json, os, struct, sys
import numpy as np
data = open(sys.argv[1], 'rb').read(); out = sys.argv[2]; os.makedirs(out + '/tex', exist_ok=True)
n = struct.unpack('<I', data[12:16])[0]; g = json.loads(data[20:20 + n]); body = data[28 + n:]
view = lambda i: body[g['bufferViews'][i].get('byteOffset', 0):][:g['bufferViews'][i]['byteLength']]
COUNT = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}
def acc(i):
    a = g['accessors'][i]; size = {5126: 4, 5123: 2, 5125: 4}[a['componentType']]; o = a.get('byteOffset', 0)
    return a['componentType'], view(a['bufferView'])[o:o + a['count'] * COUNT[a['type']] * size]
pieces, shapes = {}, []
for node in g['nodes']:
    if 'mesh' not in node: continue
    p = g['meshes'][node['mesh']]['primitives'][0]; name = node['name']; kind, idx = acc(p['indices'])
    get = lambda key, k: np.frombuffer(acc(p['attributes'][key])[1], np.float32).reshape(-1, k)
    pos, nor, uv = get('POSITION', 3), get('NORMAL', 3), get('TEXCOORD_0', 2); size = float(np.abs(pos).max())
    b64 = lambda a: base64.b64encode(a.tobytes()).decode()
    small = lambda a, k: b64(np.pad(np.round(np.clip(a, -1, 1) * k), ((0, 0), (0, 1))).astype(np.int16 if k > 127 else np.int8)) # a fourth number keeps the rows on 4 bytes
    im = g['images'][g['textures'][g['materials'][p['material']]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]
    open(f'{out}/tex/{name}.jpg', 'wb').write(view(im['bufferView']))
    pieces[name] = {'at': node.get('translation', [0, 0, 0]), 'turn': node.get('rotation', [0, 0, 0, 1]), 'wide': kind == 5125,
                    'index': base64.b64encode(idx).decode(), 'size': size, 'position': small(pos / size, 32767), 'normal': small(nor, 127), 'uv': b64(np.round(np.clip(uv, 0, 1) * 65535).astype(np.uint16))}
    if name[:4] in ('land', 'link'):
        x, y, z, w = pieces[name]['turn']; q = np.array([x, y, z]); at = pos + 2 * np.cross(q, np.cross(q, pos) + w * pos) + pieces[name]['at']
        shapes.append((name, at[np.frombuffer(idx, np.uint32 if kind == 5125 else np.uint16).reshape(-1, 3)]))
# How high the ground is, every 5 points of the field, 88 x 130: where feet go. Trees and stones do not count.
W, H = 89, 131; ground = np.full((H, W), np.nan)
for name, t in shapes:
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); up = n[:, 1] > .75 * np.linalg.norm(n, axis=1); layer = np.full((H, W), np.nan)
    for a, b, c in t[up]:
        u = [(v[0] * 100 + 220) / 5 for v in (a, b, c)]; v = [(k[2] * 100 + 325) / 5 for k in (a, b, c)]
        d = (v[1] - v[2]) * (u[0] - u[2]) + (u[2] - u[1]) * (v[0] - v[2])
        if abs(d) < 1e-9: continue
        for i in range(max(0, int(np.ceil(min(v)))), min(H - 1, int(max(v))) + 1):
            for j in range(max(0, int(np.ceil(min(u)))), min(W - 1, int(max(u))) + 1):
                k = ((v[1] - v[2]) * (j - u[2]) + (u[2] - u[1]) * (i - v[2])) / d; l = ((v[2] - v[0]) * (j - u[2]) + (u[0] - u[2]) * (i - v[2])) / d
                if min(k, l, 1 - k - l) < -1e-6: continue
                h = k * a[1] + l * b[1] + (1 - k - l) * c[1]; bridge = name == 'links' and 34 <= j <= 54 and 92 <= i <= 102
                if h > (.035 if name != 'links' else .002) and h < .2: layer[i, j] = h if np.isnan(layer[i, j]) else (max if bridge else min)(h, layer[i, j])
    ground = np.fmax(ground, layer)
ground = np.nan_to_num(ground, nan=0); pad = np.pad(ground, 1, mode='edge'); ground = (ground * 2 + pad[:-2, 1:-1] + pad[2:, 1:-1] + pad[1:-1, :-2] + pad[1:-1, 2:]) / 6
open(out + '/model.js', 'w').write('// Made by blender/pack.py from table.glb; do not edit.\nexport default {\n' + ',\n'.join(f'{json.dumps(k)}: {json.dumps(v)}' for k, v in pieces.items()) + '\n};\nexport const GROUND = ' + json.dumps([int(round(v * 1000)) for v in ground.ravel()], separators=(',', ':')) + ';\n')
print(len(pieces), 'pieces', os.path.getsize(out + '/model.js') // 1024, 'KB')
