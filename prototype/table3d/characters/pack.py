"""python pack.py <build folder> <page folder>: the picture leaves the .glb and stands beside it, so a page may load it as a plain image; also writes moves.js"""
import sys, json, struct, os
src, out = sys.argv[1:3]; moves = {}
for n in ('human', 'elf', 'ogre', 'vampire'):
    b = open(f'{src}/{n}.glb', 'rb').read(); size = struct.unpack('<I', b[12:16])[0]; d = json.loads(b[20:20 + size]); data = b[28 + size:]
    v = d['bufferViews'][d['images'][0]['bufferView']]; at = v.get('byteOffset', 0);
    open(f'{out}/{n}.webp', 'wb').write(data[at:at + v['byteLength']])
    # rebuild the data without the picture
    new, gone = b'', d['images'][0]['bufferView']; views = []; index = {}
    for i, q in enumerate(d['bufferViews']):
        if i == gone: continue
        p = data[q.get('byteOffset', 0):q.get('byteOffset', 0) + q['byteLength']]; index[i] = len(views); views.append({**q, 'byteOffset': len(new)}); new += p + b'\0' * (-len(p) % 4)
    for a in d['accessors']: a['bufferView'] = index[a['bufferView']]
    for k in ('images', 'textures', 'samplers', 'materials', 'extensionsUsed', 'extensionsRequired'): d.pop(k, None)
    for m in d['meshes']:
        for p in m['primitives']: p.pop('material', None)
    d['bufferViews'] = views; d['buffers'] = [{'byteLength': len(new)}]; j = json.dumps(d, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    open(f'{out}/{n}.glb', 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(new)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(new), 0x004E4942) + new)
    moves[n] = json.load(open(f'{src}/{n}.json')); moves[n].pop('tip', None)
open(out + '/moves.js', 'w').write('// lengths and moments of contact in seconds, written by ../characters/pack.py\nexport const MOVES = ' + json.dumps(moves, separators=(',', ':')) + ';\n')
