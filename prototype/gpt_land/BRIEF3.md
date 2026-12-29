# The ten older lands

The client loves all five lands you made and wants the ten older ones in the same hand. `approved.png` and `approved3.png` show yours in the game. Work through two runs:
- part a: `forest`, `canyon`, `ice`, `swamp`, `wheat` -> folder `3차`, script `land_gpt3.py`
- part b: `desert`, `graveyard`, `lava`, `crystal`, `storm` -> folder `4차`, script `land_gpt4.py`

`look_a.png` and `look_b.png`: top row the card paintings, bottom row the present lands in the game, which are to be replaced. The paintings of desert, lava, crystal and storm are only recoloured old ones: take the colours and the mood from them, and design the place yourself from its name.

`BRIEF.md` and `BRIEF2.md` still hold: the interface `build(kind, folder)`, the measures, the gold rim, the flat fighting ground, tall things behind y .52, 14 000 triangles, height 1.25, no transparency, no metallic, one opaque mesh, nothing installed, no downloaded material. New painted grounds and an atlas of materials for each part, at most 2048 px, lie beside the script. Copy the helpers you need.

## Also learned
- What worked best: one big, clear silhouette per land, a painted ground with a path or a pattern, real thick shapes with painted texture.
- Leaves came out a little like buds: make them flatter, pointed and more varied. Flames and coins looked slightly faceted from near: give round things a few more sides, save triangles where nobody looks.
- Every land must be told apart at a glance when it is 5 cm wide: different silhouette, different main colour.

## The ten
- forest: a wall of tall layered pines like the card (drooping, ragged tiers, dark blue-green with light tips) at the rear, two or three lower at the rims; a mossy fallen log, ferns, toadstools; a wooden archer's platform between two trees would be a fine discovery; a moss and needle ground with sun patches. The game sways everything above z .1 a little, except near (x .72, y .62) within .30: put solid, built things there.
- canyon: high red-orange mesas with banded strata left and right, a dark narrow gap between them with a rock arch or a rope bridge over it; dry ground, thin cracks, a few cacti and dry grass at the rims.
- ice: jagged ice cliffs with snow caps, blue light inside them, icicles, a frozen waterfall as the middle piece; the ground a frozen lake with broken plates and white cracks, drifts of snow at the rims, one snowy pine or two.
- swamp: a gnarled dead tree with hanging moss, thick reeds and cattails, a sunken crooked hut or a half-drowned boat with a lantern; violet mud and dark green water, lily pads, glowing mushrooms. The game dims this land by about 15 % and adds fog and lights. It sways everything above z .1 slightly.
- wheat: golden fields in waves behind a windmill, sheaves, a wooden fence, a cart; a dirt path through stubble. The mill has NO sails in your model: the game turns its own. Its hub sits at x -.55, y .50, z .80, the axle toward the viewer, and the sails sweep a circle of radius .34 in the plane y .49; keep that circle free in front of the mill, and the body and roof behind it. The game sways everything above z .1, except within .34 of (x -.55, y .62).
- desert: wind-shaped golden dunes with sharp crests, a half-buried stone colossus head or temple gate, a small oasis with palms and a turquoise pool at one side; sand ripples on the ground.
- graveyard: the ruined gothic chapel of the card, broken pointed windows with tracery, as the main silhouette; crooked gravestones, a stone angel, an iron fence, a bare tree, faint green candle light; dark grass with a worn path. The game dims it by about 15 % and adds fog and two ghosts.
- lava: a broken volcano with a glowing crater, its crater at x -.48, y .62, z about .85 (the game lets smoke rise there), lava streams that run down into cracks, black basalt columns at the right; a ground of dark basalt plates, thin glowing seams that stay calm in the middle.
- crystal: a cave rim of dark violet rock with great clusters of clear-cut crystals in violet, pink and ice blue, each with a light edge, a dark edge and an inner glow, the largest in the middle or a little to the right; small glowing mushrooms; a violet stone ground with crystal veins at the rims. Dimmed by about 10 %.
- storm: a wind-swept dark green hill with a ring of ancient standing stones carved with glowing blue runes, a tall broken stone spire or a lightning-struck tower with a copper rod and a blue glow in the middle rear, a split burnt tree; a ground of wet blue-green grass with a pale rune circle pressed into it. Dimmed by about 10 %.

Keep shadows readable, since the game darkens and adds contrast. Work one land after the other and save after each, so that nothing is lost if the run is cut short.
