"""A glTF binary, opened just far enough to take its pictures out."""
import json, struct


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
