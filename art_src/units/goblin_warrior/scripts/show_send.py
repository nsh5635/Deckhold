"""print compact JSON of skel/send_<clip>_<f>.json keypoints (3 decimals) for the API call; also saves the exact sent copy."""
import json, sys
d = json.load(open(sys.argv[1]))
r = lambda kp: [{'label': j['label'], 'x': round(j['x'], 3), 'y': round(j['y'], 3), 'z_index': j['z_index']} for j in kp]
d['kp'] = [r(k) for k in d['kp']]; d['first'] = r(d['first'])
json.dump(d, open(sys.argv[1].replace('send_', 'sent_'), 'w'))
print(json.dumps(d['kp'], separators=(',', ':')))
