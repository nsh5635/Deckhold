# 3D card table

- `blender/build.py` makes the lands, the roads and bridges between them, the decks and the castles.
  `pip install bpy shapely`, then `python build.py OUT --samples 8` (about three minutes).
- `blender/pack.py OUT/table.glb web` makes `web/model.js` (shapes, and how high the ground is) and the pictures in `web/tex/`. Needs numpy.
- `table.glb` is the same set for Godot, one picture for each piece.
- `characters/` makes the four fighters, `duel/` is the page that shows them alone (see `characters/README.md`).
- `web/` is the table page: `scene.js` shows a match that two computer players play by the rules of `../card_table/sim.js`; `fx.js` holds the effects.
  It expects `../card_table/sim.js` beside it as `sim.js`, and the models, pictures and `moves.js` of `duel/` in a folder `units/`. Copy them there before serving the folder; the copies are not kept in the repository.
- `hyper_knight/` turns the generated knight into the one the table uses; its model is not in this repository (see its README).
