"""Lighter copies of the finished characters for the page: smaller pictures, same body and moves.  python3 pack.py <folder with glb, json, jpg>"""
import io, json, struct, sys, glob, os
from PIL import Image
src = sys.argv[1]; notes = {}
for f in sorted(glob.glob(src + '/*.glb')):
    raw = open(f, 'rb').read(); n = struct.unpack('<I', raw[12:16])[0]; d = json.loads(raw[20:20 + n]); data = raw[28 + n:]; views = []; blob = b''; pic = {i['bufferView']: i for i in d['images']}
    color = {d['textures'][m['pbrMetallicRoughness']['baseColorTexture']['index']]['source'] for m in d['materials']}; color = {d['images'][i]['bufferView'] for i in color}
    for k, v in enumerate(d['bufferViews']):
        part = data[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]
        if k in pic:
            side = 1024 if k in color else 512; b = io.BytesIO(); Image.open(io.BytesIO(part)).convert('RGB').resize((side, side), Image.LANCZOS).save(b, 'JPEG', quality=86); part = b.getvalue(); pic[k]['mimeType'] = 'image/jpeg'
        views.append({**v, 'byteOffset': len(blob), 'byteLength': len(part)}); blob += part.ljust((len(part) + 3) // 4 * 4, b'\0')
    d['bufferViews'] = views; d['buffers'] = [{'byteLength': len(blob)}]; h = json.dumps(d, separators=(',', ':')).encode(); h = h.ljust((len(h) + 3) // 4 * 4); name = os.path.basename(f)
    open(name, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(h) + len(blob)) + struct.pack('<II', len(h), 0x4E4F534A) + h + struct.pack('<II', len(blob), 0x004E4942) + blob); print(name, os.path.getsize(name))
