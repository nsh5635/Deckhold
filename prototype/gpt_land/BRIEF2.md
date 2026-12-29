# Three more lands

The client saw your `worldtree` and `fort` in the game (`approved.png`, real game screenshots) and wants the other three made the same way: `wind`, `thorn`, `dragon`. Same quality or better, same hand, same gold rim, so that all five are one family.

Read `BRIEF.md` and `bake_land.py` again: the interface, the measures and all hard limits stay (14 000 triangles, height 1.25, flat fighting ground, tall things behind y .52, no transparency, no metallic, one opaque mesh, nothing installed, no downloaded material). What worked: the painted ground pictures, the twisted trunk, real leaf geometry, painted masonry and slates.

## Pictures
- `card_wind.png`, `card_thorn.png`, `card_dragon.png`: the goal.
- `old_wind.png`, `old_thorn.png`, `old_dragon.png`: what the client rejected.

## What to deliver
- In the folder `2차`: `land_gpt2.py` with `build(kind, folder)` for `wind`, `thorn`, `dragon`, able to run alone (copy the helpers you need from `land_gpt.py`), and the new painted pictures beside it, at most 2048 px each. You may use your first pictures again; copy them too if you do.

## Learned from the first two in the game
- The game adds its own warm light and a little contrast. Dark parts come out darker than in the bake: keep shadows readable, especially in `thorn` and `dragon`. The game dims these two lands by about 15 % on top.
- Fighters and coloured effects must stand out on the ground: medium brightness, calm in the middle, detail toward the rims.
- A white flag 0.7 high stands at the front left or right corner, stone bridges join at the middle of the sides, and the name of the land lies on the front rim. Put nothing important there.
- The mossy or rocky rim at the left and right should stay low so that the bridges look joined.

## What I would aim for
- wind: a pass between two tall crags of layered grey-green rock with grassy tops at the left and right rear, open sky between them, three tall poles with long torn teal pennants streaming to the right, frozen in a strong S-shaped wave, real thickness in the folds; grass combed flat by the wind, a pale path running to the gap; a few leaves in the air; thin pale curls of wind only if they look good as solid geometry.
- thorn: two or three great arches of braided thorny vines, one behind the other, thick twisted stems like your tree trunk, long pale thorns, dark crimson roses with real petals, leaves; an old sword and a cracked shield caught at the sides; a dusky mossy ground with a trodden path and fallen petals; a little cool moonlight on the upper edges.
- dragon: a great nest of charred branches along the rear and sides, three large scaly eggs with glowing cracks on a heap of gold coins at the rear middle, a black crag or broken volcano rim behind them with thin veins of lava, a few big bones and ribs at the rims, embers; the ground of dark ash with fine glowing cracks near the rims, calm in the middle. If the budget allows, the silhouette of a dragon's curled tail or wing of stone behind the nest; leave it out if it would look clumsy.

Work one land after the other and save after each, so that nothing is lost if the run is cut short.
