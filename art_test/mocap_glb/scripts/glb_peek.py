"""print the glTF JSON summary of a GLB (data only)."""
import json, struct, sys
p = sys.argv[1]
with open(p, 'rb') as f: data = f.read()
magic, ver, ln = struct.unpack_from('<III', data, 0); assert magic == 0x46546C67, 'not glb'
off = 12; chunks = []
while off < ln:
    cl, ct = struct.unpack_from('<II', data, off); chunks.append((ct, data[off + 8:off + 8 + cl])); off += 8 + cl
J = json.loads(chunks[0][1].decode('utf-8'))
print('keys', list(J.keys()))
print('nodes', len(J['nodes']), 'skins', len(J.get('skins', [])), 'anims', len(J.get('animations', [])), 'meshes', len(J.get('meshes', [])))
sk = J['skins'][0]; print('skin joints', len(sk['joints']), 'skeleton', sk.get('skeleton'))
print([J['nodes'][j].get('name') for j in sk['joints']])
for n in J['nodes'][:3]: print(n)
print([a.get('name') for a in J['animations']])
a = J['animations'][0]; print(a['channels'][:3], a['samplers'][:2])
print({s.get('interpolation', 'LINEAR') for an in J['animations'] for s in an['samplers']})
print({c['target']['path'] for an in J['animations'] for c in an['channels']})
