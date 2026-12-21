"""Copy the goblin walk strips into game/art/units/goblin_warrior/ and update its unit.json (walk clip, walk speed fields,
'walk' removed from todo). Atomic writes (tmp + rename). python3 -I gpublish.py"""
import os, json, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); D = os.path.dirname(HERE) + '/'
OUT = '/home/claude/deckhold/game/art/units/goblin_warrior/'
def put(src, dst):
    shutil.copyfile(src, dst + '.tmp'); os.replace(dst + '.tmp', dst)
meta = json.load(open(OUT + 'unit.json'))
walk = {}
for f in ('sw', 'ne'):
    k = json.load(open(D + f'skel/walk_{f}_keys.json')); s = json.load(open(D + f'work/slip_{f}.json'))
    for t in ('red', 'blue'): put(D + f'quant/walk_{f}_{t}.png', OUT + f'walk_{f}_{t}.png')
    walk[f] = {'file': {t: f'walk_{f}_{t}.png' for t in ('red', 'blue')}, 'frames': 8, 'durations_ticks': [2] * 8, 'total_ticks': 16,
               'loop': True, 'hit_frames': [], 'hit_ticks': [], 'feet_anchor': meta['clips']['idle'][f]['feet_anchor'],
               'source': f"UAL1 Jog_Fwd_Loop timing/upper body (keys {k['mocap_times']} s), ankles from the no-slide stance formula "
                         f"(30 px/s, 3 of 8 frames planted + flight), knees by 3D IK; club held up and out; measured sole slip "
                         f"{s['mean_step_slip']} px/step mean, {s['max_step_slip']} max", 'fx': None}
walk['note'] = ('jog: 8 frames x 2 ticks = 0.8 s, 2 steps; move the unit only when the frame changes: 3 ground px every 2 ticks '
                '(30 px/s = screen (-2.12, +1.12) px per frame for sw, (+2.12, -1.12) for ne). Frames 3 and 7 are flight frames.')
clips = {'walk': walk}; clips.update({k: v for k, v in meta['clips'].items() if k != 'walk'})
meta['clips'] = clips
meta['walk_speed_px_per_s'] = 30
meta['walk_step_every_ticks'] = 2
meta['todo'] = [t for t in meta.get('todo', []) if t != 'walk']
meta.get('todo_notes', {}).pop('walk', None)
if not meta.get('todo_notes'): meta.pop('todo_notes', None)
with open(OUT + 'unit.json.tmp', 'w') as fh: json.dump(meta, fh, ensure_ascii=False, indent=1)
os.replace(OUT + 'unit.json.tmp', OUT + 'unit.json')
print('ok', list(meta['clips']), meta['todo'])
