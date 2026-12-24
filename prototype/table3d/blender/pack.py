"""Turns table.glb into files a web page can load without a loader:
  python pack.py table.glb WEB_DIR  ->  WEB_DIR/model.js (shapes) and WEB_DIR/tex/*.jpg"""
import base64, json, os, struct, sys
data = open(sys.argv[1], 'rb').read(); out = sys.argv[2]; os.makedirs(out + '/tex', exist_ok=True)
n = struct.unpack('<I', data[12:16])[0]; g = json.loads(data[20:20 + n]); body = data[28 + n:]
view = lambda i: body[g['bufferViews'][i].get('byteOffset', 0):][:g['bufferViews'][i]['byteLength']]
COUNT = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}
def acc(i):
    a = g['accessors'][i]; size = {5126: 4, 5123: 2, 5125: 4}[a['componentType']]; o = a.get('byteOffset', 0)
    return a['componentType'], view(a['bufferView'])[o:o + a['count'] * COUNT[a['type']] * size]
pieces = {}
for node in g['nodes']:
    if 'mesh' not in node: continue
    p = g['meshes'][node['mesh']]['primitives'][0]; name = node['name']; kind, idx = acc(p['indices'])
    b = lambda key: base64.b64encode(acc(p['attributes'][key])[1]).decode()
    im = g['images'][g['textures'][g['materials'][p['material']]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]
    open(f'{out}/tex/{name}.jpg', 'wb').write(view(im['bufferView']))
    pieces[name] = {'at': node.get('translation', [0, 0, 0]), 'turn': node.get('rotation', [0, 0, 0, 1]), 'wide': kind == 5125,
                    'index': base64.b64encode(idx).decode(), 'position': b('POSITION'), 'normal': b('NORMAL'), 'uv': b('TEXCOORD_0')}
open(out + '/model.js', 'w').write('// Made by blender/pack.py from table.glb; do not edit.\nexport default {\n' + ',\n'.join(f'{json.dumps(k)}: {json.dumps(v)}' for k, v in pieces.items()) + '\n};\n')
print(len(pieces), 'pieces', os.path.getsize(out + '/model.js') // 1024, 'KB')
