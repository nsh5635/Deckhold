# Two lands for a card game, remade in 3D

You are the 3D artist. The game is Deckhold, a mobile card battler in Godot, on a table with land cards. When a land card is played, the land grows out of it as a small diorama, and units fight on it. The client likes the card paintings, but finds the 3D lands made so far poor. **Make the 3D look like the card paintings.** Start with two: `worldtree` and `fort`.

## Pictures to look at first
- `card_worldtree.png`, `card_fort.png`: the paintings. This is the goal: silhouette, richness, colours, drawn ink lines, painted light.
- `old_worldtree.png`, `old_fort.png`: what the client rejected, as seen in the game. Weak points: the crown is a pile of faceted boulders, the trunk is plain, the ground is flat blurry stripes, few things to discover, no ink lines, no painted light, everything looks like primitive shapes.

## What to deliver, in this folder
- `land_gpt.py` with `build(kind, folder)` for Blender 5.3 (bpy, numpy, only the standard library besides). It is called on an empty scene and puts mesh objects with node materials into it. Everything is made in code. `kind` is `worldtree` or `fort`.
- Pictures it uses, if any: you may and should draw painted textures yourself with your image generation (leaf clusters, bark, old masonry, slate roof, meadow ground with flowers, rubble), in the style of the cards, as PNG next to the script, at most 2048 px each. Load them by `os.path.join(folder, name)`. No downloaded material.

I run it with `bake_land.py` (in this folder, read it), which joins all, bakes everything into one picture and photographs it, and I send you the photographs for the next round. Blender may not be installed on this computer: do NOT install anything, just write careful code. Check at least the syntax with `python -m py_compile` if Python is there.

## Hard limits
- Units: x to the right, y away from the player, z up. The card is x -1.02..1.02, y -0.74..0.74. Nothing outside it except the crown or roofs high up (up to 0.08 over the edge), and nothing under z 0.
- A slab first: a thin card base from z 0 to about .028 with a gold rim, then the ground at z = .034.
- **Units walk in x -.82..+.82, y -.55..+.50.** There the ground must stay nearly flat (z .030 to .046) and hold only flat things: grass colour, paving, roots or stones pressed into the ground. All tall things stand behind it (y > .52), a few low ones (under .25 high) at the left and right rims (|x| > .85), and very low ones (under .07) at the front rim (y < -.60).
- Height at most 1.25. The tree must not hang its crown further to the front than y = .30, or it hides the fighters.
- At most 14 000 triangles for the whole land. It is for phones. Spend them on silhouettes seen from the front and above; leave out faces nobody can see.
- One opaque mesh in the end: **no transparency and no alpha cut-outs.** Leaves must be real geometry (small folded leaf-shaped faces, layered in tufts, two-sided faces need a separate back face a hair apart).
- Only the diffuse colour and the emission of the materials are baked, with soft ambient shade added. So metallic must be 0, and painted light (sunlit edges, dark undersides, hue shift from warm light to cool shade), ink lines and texture must be in the colour itself: from your pictures, or from nodes with position, normal, pointiness, noise and vertex colours.
- The game camera looks down from the front at about 40 degrees, and the land is about 5 to 8 cm wide on a phone. Big clear shapes first, then medium, then small details.

## What I would aim for
- worldtree: a huge old trunk with twisted strands and great roots that sweep out along the rear rim, visible big branches, a wide layered crown of many leaf tufts in emerald, olive and gold with dark gaps between them, small glowing motes, small clear pools between the roots, a meadow with painted grass strokes, flowers, soft patches of light.
- fort: a broken round tower at the left with a ragged top, ivy, corbels; a slender standing tower at the right with a slate blue cone roof and a gold tip; a collapsed wall between them with a clear gap and an iron portcullis; tumbled blocks, a worn path of flagstones through the grass to the gate, warm sunset light on the stone, purple shade.
- Ink lines: dark lines painted at edges, stone joints and leaf rims, or thin dark inner shells, as long as they fit the budget.

Work like an artist: choose the design, write it, then read your own code again and imagine the picture from the game camera before you hand it over.
