# Four heroines for a card game, in 3D

You are the character artist. The game is Deckhold, a mobile card battler in Godot. Cards become small 3D figures that fight on the table. These four women are the faces of the game: every new player is given one of them, and they lead its videos. The client has asked for **more care than any other figure got**, and above all for **beautiful faces that are clearly the women on the cards**. Quality counts, not speed. All four are grown women, elegantly dressed, never revealing, and no likeness of a real person.

Start with ONE: `butterfly_mage`. The others follow once she is right.

## Look first
- `card_butterfly_mage.png` (also `card_petal_queen.png`, `card_rose_countess.png`, `card_storm_mage.png`): the goal, the painting on the card. Look long at the face: its shape, the distance and tilt of the eyes, lids, brows, nose, lips, the hair line.
- `units_now.jpg`: figures already in the game, for the style and the size. Hers must be clearly finer.
- `BODY.jpg`: the base body from `woman.npz`.

## What you get
- `woman.npz` with `woman.py`: a woman's body with a well built face, eyes, lashes, ears and five-fingered hands, 350 morphs (face shape, eyes, nose, lips, chin, ears that can be made pointed, expressions as `x-...`), joints and skin weights. It is free for any use (CC0). **Do not model a face or a hand from nothing: shape this one.** Read `woman.py` and `example.py`.
- `shoot.py`: photographs of what `build()` makes. If this folder has a working Python with `bpy` (try `RUN.txt`), run it yourself after every step and LOOK at `sheet.jpg` beside the card. If not, write careful code; I run it and send you the pictures. Do not install anything yourself.

## What to deliver, in the folder `out1`
`lady_gpt.py` with `build(name, folder)` for Blender 5.3 (bpy, numpy, Pillow, standard library only), called on an empty scene, plus the pictures it uses (PNG, at most 2048 px). It leaves mesh objects with node materials and vertex groups, and returns a dict:
- `joints`: name -> [x, y, z] for every bone, those of `woman.py` with the final shape, and those you add
- `parents`: name -> parent, for the bones you add
- `head`, `handR`: points for the photographs

## How I would work
1. **Face shape.** Morphs first, compared with the card from the front, then your own small smooth sculpting on top (numpy on the vertices): the soft V of the jaw, full lips, a fine nose tip and bridge, almond eyes with a clear upper lid fold. Look at it as bare clay from the front, three quarters and the side until the clay alone is pretty. Relaxed closed lips.
2. **Face paint.** `shoot.py ... clay` gives `face.png`, `face34.png`, `face_side.png` with `frames.json`. Let your image generation paint over exactly these pictures, in register (same outlines, same size), in the painted style of the card: skin with soft blush, brows, lash line, eye shadow, lips, hair line. Project them back through the frames, blended by the angle of the surface, and mirror where it helps. Check that lids, nostrils and lips lie exactly on their shapes; a shifted eye ruins everything. Paint no hard light or shadow into the skin, only soft form.
3. **Eyes** are own round meshes with a painted iris, a dark rim, a pupil and a bright dot high on the side; the iris is partly covered by the upper lid, both eyes look at the viewer. Real lashes as a thin dark strip of geometry.
4. **Hair** as real geometry: 40 to 80 broad curved, tapering locks in layers over a closed cap, each a flat tube with thickness, with painted strands and a soft band of shine; a parting, loose locks beside the face, never a helmet, no scalp showing. No transparency anywhere.
5. **Clothes**: real layers with thickness, folds that fall from waist, elbow and shoulder, collars that stand off the neck, wide sleeves one can look into, embroidery painted into the picture and the main ornaments slightly raised. Remove the skin that nobody can see. Leave no gap between neck, collar, wrist and cloth.
6. **Hands**: natural, a little relaxed, visible nails, not mittens. Pose them only through the finger joints.

## Hard limits
- She is 1.0 high with soles at z 0 and looks to -y, her left is +x. Keep the base stance (arms down and away from the body): the game moves her. Sleeves and skirt must not touch or merge.
- 20 000 to 24 000 triangles in all. About 6 000 for head and face without the hair, 6 000 for the hair, 3 000 for both hands, the rest clothes. She is seen 4 cm high on a phone, and also as large as the whole screen.
- Opaque only: no alpha, no transparency, no hair cards with cut-outs. Back faces are not drawn: thin cloth needs an inside.
- I bake base colour, roughness, metal and emission of your materials into one 2048 picture (the head gets a third of it), and normals. So everything must be in Principled BSDF inputs: image textures or procedural nodes. No lights, no post effects.
- **Weights.** Skin keeps its weights. Cloth and hair take them from the nearest skin, but a skirt must not split between the legs. Give loose things their own bones, in chains named `hair_a1, hair_a2, ...`, `skirt_a1, ...`, `sleeveL_1, ...`: 4 to 6 chains of 3 in the hair, 8 chains of 3 round the skirt (first parent `pelvis`), 1 or 2 to each sleeve and to a cape. Smooth blends, at most 4 bones to a vertex, every vertex weighted.
- No downloaded material. Everything apart from the base body is made by you.

## The four
- `butterfly_mage` (elf): a calm moonlit beauty. Oval face, porcelain skin, large emerald almond eyes, straight soft brows, red lips, long pointed ears. Very long straight black hair to the hips, parted in the middle, two locks before the shoulders, small braids round the back of the head, a thin silver chain over the parting with a green drop on the brow. A long fitted black-green velvet coat dress: high standing collar, silver leaf embroidery down the front and on the shoulders, silver buttons, a narrow belt with a round clasp, a full skirt to the ground, narrow long sleeves with embroidered cuffs. Three or four glowing green butterflies as separate small meshes (`fly_1`, ... each its own bone, two wings that can beat: `fly_1L`, `fly_1R`) near her raised hand and shoulder. The velvet must not become a black hole in the game: keep it a readable deep green with lighter folds.
- `petal_queen` (elf): warm, smiling a little. Chestnut wavy hair, a crown of golden leaves with a small white flower, long ears, brown eyes, coral lips. A cream dress with a high collar and golden leaf embroidery, an open green coat over it with wide sleeves, light green under-sleeves. Golden petals (`fly_...`).
- `rose_countess` (vampire): silver wavy hair, dark red eyes, dark red lips, pale. A black gown with silver scrolls, a wine-red lined coat with a tall standing collar, lace up to the neck, a red rose in her right hand (`weapon`).
- `storm_mage` (human): black wind-blown hair, blue eyes, a silver band, a cream dress with blue and silver scrolls, a wide blue cloak with round silver clasps, a silver staff with a blue crystal in her right hand (`weapon`).

## When is she done
Beside the card one must say at once: that is her. I check the face from the front, three quarters and the side; hair from behind; both hands; the neck and cuffs; the bent elbow, knee and raised arm; and how she reads at 4 cm. I will be strict and send notes. Before you hand over, photograph her or read your code as if you were me, and mend the three weakest things.

Save after each step, so that nothing is lost if the run is cut short. First step alone, if time is short: face shape, face paint, eyes and hair.
