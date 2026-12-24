# 3D card table

- `blender/build.py` makes the lands, the roads and bridges between them, the decks and the castles.
  `pip install bpy shapely`, then `python build.py OUT --samples 8` (about three minutes).
- `blender/pack.py OUT/table.glb web` makes `web/model.js` (shapes, and how high the ground is) and the pictures in `web/tex/`. Needs numpy.
- `table.glb` is the same set for Godot, one picture for each piece.
- `characters/` makes the four fighters, `duel/` is the page that shows them alone (see `characters/README.md`).
- `web/` is the table page: a person plays against the computer by the rules of `../card_table/sim.js`, or watches two computer players. `scene.js` draws the table and the fight, `play.js` holds the hand, the mana and the buttons, `fx.js` the effects.
  Units without a 3D body (all that are not in `KIND` of `scene.js`) stand as small cards (`Token`). `rules()` in `scene.js` lists what this page changes in the rules: longer reach for every melee unit, and the timing of the knight's and the elf's blows.
  It expects `../card_table/sim.js` beside it as `sim.js`, and the models, pictures and `moves.js` of `duel/` in a folder `units/`. Copy them there before serving the folder; the copies are not kept in the repository.
- `hyper_knight/` turns the generated knight into the one the table uses; its model is not in this repository (see its README).
- `knight_moves/` is the page where the knight's moves were chosen, `real_knight/` puts them on him, `real_motion/` does the same for the elf.
- While playing, dragging the table up or down tilts the camera (never sideways; the owner sets the highest and lowest view under "위아래 범위 정하기", document `settings/range`), a wheel or two fingers move it nearer or farther, within limits (`place()` in `scene.js`). Where it stops is kept in localStorage and, on the published page, in the document `settings/camera` of its database, which only the owner writes and everybody starts from.
