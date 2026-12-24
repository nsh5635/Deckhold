"""A glTF binary, opened just far enough to take its pictures out."""
import json, struct
import numpy as np


class Glb:
    def __init__(self, raw):
        size = struct.unpack('<I', raw[12:16])[0]
        self.doc, self.body = json.loads(raw[20:20 + size]), raw[28 + size:]

    def view(self, i):
        v = self.doc['bufferViews'][i]
        return self.body[v.get('byteOffset', 0):][:v['byteLength']]

    def pictures(self):
        """name -> bytes of every picture inside"""
        return {im['name']: self.view(im['bufferView']) for im in self.doc.get('images', [])}

    def numbers(self, i):
        a = self.doc['accessors'][i]
        kind = {5121: '<u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']]
        wide = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
        size, v = np.dtype(kind).itemsize * wide, self.doc['bufferViews'][a['bufferView']]
        step, raw, start = v.get('byteStride', size), self.view(a['bufferView']), a.get('byteOffset', 0)
        rows = np.lib.stride_tricks.as_strided(np.frombuffer(raw, 'u1')[start:], (a['count'], size), (step, 1))
        out = np.frombuffer(rows.tobytes(), kind).reshape(a['count'], wide)
        return out / np.iinfo(kind).max if a.get('normalized') else out

    def far_end(self, bone):
        """Of what hangs on a bone alone, the point farthest from it, measured in the bone. None without such a thing"""
        names = [n.get('name') for n in self.doc['nodes']]
        skin = self.doc['skins'][0]
        if bone not in names or names.index(bone) not in skin['joints']:
            return None
        joint = skin['joints'].index(names.index(bone))
        into = self.numbers(skin['inverseBindMatrices'])[joint].reshape(4, 4).T
        best = np.zeros(3)
        for mesh in self.doc['meshes']:
            for part in mesh['primitives']:
                at = part['attributes']
                share = (self.numbers(at['WEIGHTS_0']) * (self.numbers(at['JOINTS_0']) == joint)).sum(1)
                p = self.numbers(at['POSITION'])[share > 0.95]
                if len(p):
                    p = p @ into[:3, :3].T + into[:3, 3]
                    q = p[np.linalg.norm(p, axis=1).argmax()]
                    best = max(best, q, key=np.linalg.norm)
        return best if np.linalg.norm(best) > 0 else None

    def drop_pictures(self):
        gone = {im['bufferView'] for im in self.doc.pop('images', [])}
        for key in ('textures', 'samplers', 'materials', 'extensionsUsed', 'extensionsRequired'):
            self.doc.pop(key, None)
        for mesh in self.doc['meshes']:
            for part in mesh['primitives']:
                part.pop('material', None)
        views, places, data = [], {}, b''
        for i, v in enumerate(self.doc['bufferViews']):
            if i in gone:
                continue
            places[i] = len(views)
            data += b'\0' * (-len(data) % 4)
            views.append({**v, 'byteOffset': len(data)})
            data += self.view(i)
        for a in self.doc['accessors']:
            if 'bufferView' in a:
                a['bufferView'] = places[a['bufferView']]
        self.doc['bufferViews'], self.body = views, data

    def pack(self):
        data = self.body + b'\0' * (-len(self.body) % 4)
        self.doc['buffers'] = [{'byteLength': len(data)}]
        text = json.dumps(self.doc, separators=(',', ':')).encode()
        text += b' ' * (-len(text) % 4)
        return (struct.pack('<4sII', b'glTF', 2, 28 + len(text) + len(data)) + struct.pack('<I4s', len(text), b'JSON') + text
                + struct.pack('<I4s', len(data), b'BIN\0') + data)
