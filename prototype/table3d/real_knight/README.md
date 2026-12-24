# The knight with the library's moves

The eight moves chosen on `../knight_moves`, put on the knight of the table page.

`python3 build.py ../web/units/human.glb OUT` (needs bpy 5.3.1, about 15 seconds) keeps his mesh and skin and replaces his moves: `OUT/human.glb`, and `OUT/human.json`, which goes into `web/units/moves.js` as `human`.
`wear.py` carries a clip over to his bones, `plays.py` cuts the clips together, `../real_motion/library.py` reads them.

| move | clip |
|---|---|
| idle, guard | Idle_Shield_Loop |
| walk | Walk_Formal_Loop |
| ready (first meeting) | Shield_OneShot |
| atk1 | Sword_Attack |
| atk2 | Sword_Heavy_Combo, 1.35 times as fast |
| block, hit, fall | Sword_Block, Hit_Chest, Death01 |
