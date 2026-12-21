"""1x/4x 'puppet' preview of the rig keypoints sent to the generator: filled head disc, thick torso, limbs, blade.
python3 -I puppet.py motion -> work/puppet_<motion>.png"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
D = '/home/claude/deckhold/art_test/mocap_glb/'
def draw(kp, head_r, kind, k=4):
    P = {j['label']: (j['x'] * 96 * k, j['y'] * 96 * k, j['z_index']) for j in kp}
    im = Image.new('RGBA', (96 * k, 96 * k), (86, 142, 47, 255)); d = ImageDraw.Draw(im)
    segs = []
    for sd, col in (('left', (90, 160, 255)), ('right', (255, 110, 80))):
        segs += [(sd + '_hip', sd + '_knee', col, 3), (sd + '_knee', sd + '_ankle', col, 3), (sd + '_shoulder', sd + '_elbow', col, 3), (sd + '_elbow', sd + '_wrist', col, 3)]
    segs += [('pelvis', 'neck', (40, 60, 200), 7), ('left_shoulder', 'right_shoulder', (40, 60, 200), 4), ('left_hip', 'right_hip', (90, 60, 40), 4)]
    wj = ['sword_hilt', 'sword_mid', 'sword_tip'] if kind == 'hum' else ['cleaver_hilt', 'cleaver_mid', 'cleaver_tip']
    segs += [(wj[0], wj[2], (240, 240, 240), 3)]
    items = [(min(P[a][2], P[b][2]) + (0.5 if c[0] == 240 else 0), a, b, c, w) for a, b, c, w in segs]
    items.append((P['head'][2] + 0.4, 'head', None, None, None))
    for z, a, b, c, w in sorted(items, key=lambda x: x[0]):
        if b is None:
            hx, hy = P['head'][:2]; r = head_r * k
            d.ellipse([hx - r, hy - r, hx + r, hy + r], fill=(60, 60, 70) if kind == 'hum' else (235, 225, 190), outline=(20, 20, 20))
        else: d.line([P[a][:2], P[b][:2]], fill=c, width=w * k // 2)
    return im
if __name__ == '__main__':
    name = sys.argv[1]; info = json.load(open(D + f'skel/{name}_keys.json'))
    kind = 'hum' if 'right_wrist' in [j['label'] for j in info['keypoints'][0]] and 'sword_tip' in [j['label'] for j in info['keypoints'][0]] else 'sk'
    hr = info['head_r'] * 0.95
    ims = [draw(info['first_frame_keypoints'], hr, kind)] + [draw(kp, hr, kind) for kp in info['keypoints']]
    n = len(ims); cols = 7; rows = (n + cols - 1) // cols
    S = Image.new('RGB', (cols * 200, rows * 340), (40, 40, 40))
    for i, im in enumerate(ims):
        c = im.crop((64, 64, 320, 384)).resize((200, 250), Image.NEAREST)
        x, y = (i % cols) * 200, (i // cols) * 340
        S.paste(c, (x, y)); one = im.resize((96, 96), Image.BOX).crop((20, 16, 76, 92)); S.paste(one, (x + 4, y + 254))
        hit = (i - 1) in info.get('hit_key_index', [])
        ImageDraw.Draw(S).text((x + 70, y + 270), ('base' if i == 0 else f'#{i-1} {info["times"][i-1]:.2f}s') + (' HIT' if hit else ''), fill=(255, 255, 0) if hit else (230, 230, 230))
    S.save(D + f'work/puppet_{name}.png')
