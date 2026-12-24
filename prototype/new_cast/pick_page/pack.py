"""Cuts the ogre's and the vampire's moves worth looking at out of the motion pack: pack1.glb with the wooden figure, pack2.glb with moves alone.
python3 pack.py"""
import json, os, struct
HERE = os.path.dirname(os.path.abspath(__file__))
PACK = os.environ.get('UAL', os.path.join(HERE, '../../../art_src/units/goblin_warrior/input'))
WANT = {
    'UAL1_Standard': ('pack1.glb', True, ['Idle_Loop', 'Sword_Idle', 'Walk_Loop', 'Walk_Formal_Loop', 'Sword_Attack', 'Spell_Simple_Shoot', 'Hit_Chest', 'Hit_Head', 'Death01']),
    'UAL2': ('pack2.glb', False, ['Idle_No_Loop', 'Idle_FoldArms_Loop', 'Walk_Fwd_Loop', 'Zombie_Walk_Fwd_Loop', 'Sword_Heavy_A', 'Sword_Heavy_C', 'Sword_Heavy_D', 'Sword_GroundPound', 'TreeChopping_Loop', 'MonsterTransformation', 'Surprise', 'Sword_Light_Combo', 'Sword_Regular_Combo', 'Sword_Dash', 'Zombie_Bite', 'Zombie_Scratch', 'Hit_Knockback', 'LiftAir']),
}


def cut(src, out, mesh, names):
    raw = open(os.path.join(PACK, src + '.glb'), 'rb').read()
    n = struct.unpack('<I', raw[12:16])[0]
    doc = json.loads(raw[20:20 + n])
    data = raw[28 + n:]
    doc['animations'] = [a for a in doc['animations'] if a['name'] in names]
    assert len(doc['animations']) == len(names), src
    if not mesh:
        for node in doc['nodes']:
            node.pop('mesh', None)
            node.pop('skin', None)
        for key in ('meshes', 'skins', 'materials'):
            doc.pop(key, None)
    slots = []  # every place that names an accessor
    for a in doc['animations']:
        for s in a['samplers']:
            slots += [(s, 'input'), (s, 'output')]
    for m in doc.get('meshes', []):
        for p in m['primitives']:
            slots += [(p['attributes'], k) for k in p['attributes']] + [(p, 'indices')]
    slots += [(s, 'inverseBindMatrices') for s in doc.get('skins', [])]
    seen, accessors, views, blob = {}, [], [], b''
    size = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
    wide = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
    for where, key in slots:
        old = where[key]
        if old not in seen:
            acc = dict(doc['accessors'][old])
            view = doc['bufferViews'][acc['bufferView']]
            one = size[acc['componentType']] * wide[acc['type']]
            step = view.get('byteStride', one)
            at = view.get('byteOffset', 0) + acc.pop('byteOffset', 0)
            part = b''.join(data[at + i * step:at + i * step + one].ljust((one + 3) // 4 * 4, b'\0') for i in range(acc['count'])) if key != 'indices' else data[at:at + acc['count'] * one]
            new = {'buffer': 0, 'byteOffset': len(blob), 'byteLength': len(part)}
            if key != 'indices' and one % 4:
                new['byteStride'] = (one + 3) // 4 * 4
            blob += part.ljust((len(part) + 3) // 4 * 4, b'\0')
            acc['bufferView'] = len(views)
            views.append(new)
            seen[old] = len(accessors)
            accessors.append(acc)
        where[key] = seen[old]
    doc.update(accessors=accessors, bufferViews=views, buffers=[{'byteLength': len(blob)}])
    head = json.dumps(doc, separators=(',', ':')).encode()
    head = head.ljust((len(head) + 3) // 4 * 4)
    with open(os.path.join(HERE, out), 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(head) + len(blob)))
        f.write(struct.pack('<II', len(head), 0x4E4F534A) + head + struct.pack('<II', len(blob), 0x004E4942) + blob)
    print(out, os.path.getsize(os.path.join(HERE, out)), {a['name']: round(max(accessors[s['input']]['max'][0] for s in a['samplers']), 2) for a in doc['animations']})


for src, (out, mesh, names) in WANT.items():
    cut(src, out, mesh, names)
