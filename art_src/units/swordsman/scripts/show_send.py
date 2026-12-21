"""print compact JSON (3 decimals) of a send_*.json: rig, first, kp; saves the exact sent copy as sent_*.json."""
import json, sys
d = json.load(open(sys.argv[1]))
r = lambda kp: [{'label': j['label'], 'x': round(j['x'], 3), 'y': round(j['y'], 3), 'z_index': j['z_index']} for j in kp]
d['kp'] = [r(k) for k in d['kp']]; d['first'] = r(d['first'])
json.dump(d, open(sys.argv[1].replace('send_', 'sent_'), 'w'))
part = sys.argv[2] if len(sys.argv) > 2 else 'kp'
print(json.dumps(d[part], separators=(',', ':')))
