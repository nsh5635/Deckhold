"""Brings the lands, decks and castles made by prototype/table3d/blender here.

    python3 -I pack_table.py <table.glb> <web folder with model.js and tex/>

Writes art/table.glb (shapes only), art/table/*.jpg and data/ground.json (how high the ground is, every 5 points).
"""
import json, pathlib, shutil, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from glb import Glb

here = pathlib.Path(__file__).parent.parent
src, web = map(pathlib.Path, sys.argv[1:])
g = Glb(src.read_bytes())
g.drop_pictures()
(here / 'art/table.glb').write_bytes(g.pack())
(here / 'art/table').mkdir(exist_ok=True)
for f in (web / 'tex').glob('*.jpg'):
    if not f.name.startswith('card_'):
        shutil.copy(f, here / 'art/table' / f.name)
text = (web / 'model.js').read_text()
(here / 'data/ground.json').write_text(json.dumps(json.loads(text[text.index('GROUND = ') + 9:].strip().rstrip(';')), separators=(',', ':')))
