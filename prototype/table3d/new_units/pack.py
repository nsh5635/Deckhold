"""Bring a finished character (glb with its three pictures inside) to the table page.

    python3 pack.py bone_ogre.glb ogre ../web/units

Writes <name>.glb without pictures and <name>.webp, <name>_orm.webp, <name>_normal.webp, 1024 pixels wide.
The moves are kept as they are; their lengths and moments of contact go into web/units/moves.js by hand.
"""
import io, json, struct, sys
from PIL import Image

src, name, out = sys.argv[1:4]
raw = open(src, 'rb').read()
size = struct.unpack('<I', raw[12:16])[0]
doc, body = json.loads(raw[20:20 + size]), raw[28 + size:]
view = lambda i: body[doc['bufferViews'][i].get('byteOffset', 0):][:doc['bufferViews'][i]['byteLength']]

pictures = set()
for image in doc.pop('images'):
    pictures.add(image['bufferView'])
    kind = image['name'].rsplit('_', 1)[1]
    picture = Image.open(io.BytesIO(view(image['bufferView']))).convert('RGB').resize((1024, 1024), Image.LANCZOS)
    picture.save(f"{out}/{name}{'' if kind == 'color' else '_' + kind}.webp", quality=88, method=6)
for key in ('textures', 'samplers', 'materials'):
    doc.pop(key, None)
for mesh in doc['meshes']:
    for part in mesh['primitives']:
        part.pop('material', None)

new, places, data = [], {}, b''
for i, v in enumerate(doc['bufferViews']):
    if i in pictures:
        continue
    places[i] = len(new)
    data += b'\0' * (-len(data) % 4)
    new.append({**v, 'byteOffset': len(data)})
    data += view(i)
data += b'\0' * (-len(data) % 4)
for accessor in doc['accessors']:
    if 'bufferView' in accessor:
        accessor['bufferView'] = places[accessor['bufferView']]
doc['bufferViews'], doc['buffers'] = new, [{'byteLength': len(data)}]
text = json.dumps(doc, separators=(',', ':')).encode()
text += b' ' * (-len(text) % 4)
with open(f'{out}/{name}.glb', 'wb') as f:
    f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(text) + len(data)) + struct.pack('<I4s', len(text), b'JSON') + text + struct.pack('<I4s', len(data), b'BIN\0') + data)
