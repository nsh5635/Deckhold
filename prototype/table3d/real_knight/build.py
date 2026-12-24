"""python3 build.py human.glb out_dir [moves...] : takes the knight of the table page, puts the plays on his bones in place of the moves he has, and writes human.glb and human.json (lengths and moments of contact). Mesh, skin and pictures stay as they are."""
import json, struct, sys, time
from plays import *
SRC, OUT_DIR, only = sys.argv[1], sys.argv[2], sys.argv[3:]; t0 = time.time(); RATE = 30
I = os.environ.get('UAL', os.path.join(HERE, '../../../art_src/units/goblin_warrior/input'))
lib = Library([f'{I}/{f}' for f in CLIPS], list(CLIPS.values())); rig = Wear(lib); print('library', round(time.time() - t0), 's', 'scale', round(rig.k, 3), flush=True)
raw = open(SRC, 'rb').read(); n = struct.unpack('<I', raw[12:16])[0]; doc = json.loads(raw[20:20 + n]); data = raw[28 + n:]; nodes = doc['nodes']; name = {q['name']: i for i, q in enumerate(nodes)}; up = {c: i for i, q in enumerate(nodes) for c in q.get('children', [])}
C = Quaternion((1, 0, 0), -math.pi / 2) # Blender's z up -> glTF's y up
quat = lambda q: Quaternion((q[3], q[0], q[1], q[2])); rest = {}
def world(i): # the turn of a node at rest
    if i not in rest: q = quat(nodes[i].get('rotation', (0, 0, 0, 1))); rest[i] = world(up[i]) @ q if i in up else q
    return rest[i]
def record(fn, long, loop):
    n = round(long * RATE); seq = [rig.wear(*fn(i / n * long)) for i in range(n + 1)]
    if loop: seq[-1] = seq[0]
    lead = seq[:-1] * 2 if loop else [seq[0]] * 24; X = rig.cloth(lead + seq, fps=RATE); k = n + 1; Y = X[-k:]
    if loop:
        b = 8
        for i in range(b + 1): f = i / b; Y[n - b + i] = Y[n - b + i] * (1 - f) + X[-k - b + i if i < b else -k] * f
    out = [(dict(D), dict(pos)) for D, pos in seq]
    for (D, pos), x in zip(out, Y): rig.hang(D, pos, x)
    return out
first = min(min(s['input'], s['output']) for a in doc['animations'] for s in a['samplers']); used = {v for m in doc['meshes'] for p in m['primitives'] for v in [*p['attributes'].values(), p['indices']]} | {s['inverseBindMatrices'] for s in doc['skins']}
assert max(used) < first or not used & set(range(first, len(doc['accessors']))), 'moves and shape are mixed'
views = max(doc['accessors'][i]['bufferView'] for i in used) + 1; end = max(v.get('byteOffset', 0) + v['byteLength'] for v in doc['bufferViews'][:views]); doc['accessors'] = doc['accessors'][:first]; doc['bufferViews'] = doc['bufferViews'][:views]; blob = bytearray(data[:end]); doc['animations'] = []
def store(v, kind):
    while len(blob) % 4: blob.append(0)
    v = np.asarray(v, np.float32); doc['bufferViews'].append(dict(buffer=0, byteOffset=len(blob), byteLength=v.nbytes)); blob.extend(v.tobytes()); a = dict(bufferView=len(doc['bufferViews']) - 1, componentType=5126, count=len(v), type=kind)
    if kind == 'SCALAR': a.update(min=[float(v.min())], max=[float(v.max())])
    doc['accessors'].append(a); return len(doc['accessors']) - 1
notes, report = {}, {}
for clip, (fn, long, loop, hits) in plays(rig).items():
    if only and clip not in only: continue
    ps = record(fn, long, loop); times = store(np.linspace(0, long, len(ps)), 'SCALAR'); one = store([0.], 'SCALAR'); an = dict(name=clip, channels=[], samplers=[]); prev, R, L = {}, {b: [] for b in rig.order}, {b: [] for b in rig.free}
    for D, pos in ps:
        T = {b: C @ D[b] @ C.inverted() @ world(name[b]) for b in rig.order}
        for b in rig.order:
            u = rig.up[b]; q = (T[u] if u else (world(up[name[b]]) if name[b] in up else Quaternion())).inverted() @ T[b]
            if b in prev and prev[b].dot(q) < 0: q.negate()
            prev[b] = q; R[b].append((q.x, q.y, q.z, q.w))
            if b in rig.free: L[b].append((T[u].inverted() @ (C @ (pos[b] - pos[u])) if u else C @ pos[b])[:])
    for path, table, kind, eps in (('rotation', R, 'VEC4', 2e-5), ('translation', L, 'VEC3', 1e-5)):
        for b, v in table.items():
            v = np.array(v); still = np.ptp(v, 0).max() < eps; an['samplers'].append(dict(input=one if still else times, output=store(v[:1] if still else v, kind), interpolation='LINEAR')); an['channels'].append(dict(sampler=len(an['samplers']) - 1, target=dict(node=name[b], path=path)))
    doc['animations'].append(an); notes[clip] = dict(len=round(long, 3), hit=[round(q, 3) for q in hits], loop=loop); print(clip, len(ps), 'frames', round(time.time() - t0), 's', flush=True)
    report[clip] = [{b: tuple(pos[b]) for b in ('hips', 'footL', 'footR', 'toeL', 'toeR', 'weapon', 'head')} | {'tip': tuple(pos['weapon'] + D['weapon'] @ (rig.G['R']['t'] * .242))} for D, pos in ps]
while len(blob) % 4: blob.append(0)
doc['buffers'] = [dict(byteLength=len(blob))]; head = json.dumps(doc, separators=(',', ':')).encode(); head = head.ljust((len(head) + 3) // 4 * 4)
with open(f'{OUT_DIR}/human.glb', 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(head) + len(blob)) + struct.pack('<II', len(head), 0x4E4F534A) + head + struct.pack('<II', len(blob), 0x004E4942) + blob)
json.dump(notes, open(f'{OUT_DIR}/human.json', 'w'), separators=(',', ':')); json.dump(report, open(f'{OUT_DIR}/report.json', 'w')); print('done', round(time.time() - t0), 's', os.path.getsize(f'{OUT_DIR}/human.glb'))
