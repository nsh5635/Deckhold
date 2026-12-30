# From a Rodin model to a unit of the game

How the storm mage was made (12-30). Paths are those of the container it ran in (`/tmp/sm`); models and pictures are not in this public repository but in the project folder `여자캐릭터시안_12-29/Rodin_폭풍마법사/`.

1. `ex.py`: takes the mesh and the pictures out of the GLB.
2. `low.py`: 500,000 triangles to 30,000, more of them for face and hands; bakes the pictures anew.
3. `paint.py`: a new face, painted by an image model over a flat view of the head from 12 degrees and laid back on it; colours of cape, hair, dress and skin.
4. `band.py`: the headband. `cls.py`: what is hair, cape, sleeve, staff.
5. `rig_storm.py`: skeleton and seven moves. Her standing pose is the rest pose and the moves are laid on top, so nothing tears.
6. `table/tools/add_unit.py`, then `table/tools/slim.mjs … 0.4 0.004` (18,000 triangles).

`see.py`, `near.py`, `look2.py`, `film2.py` make pictures to look at.

## The three who came after her

`ladies/` does the same for the petal queen, the rose countess and the butterfly mage; what differs between them stands in `cfg.py`.
Order: `ex.py` and `bf.py` (flat view of the face), `low.py`, `paint.py`, `dbgk.py` (what is arm and what is dress), `rig.py` with `moves.py`, `near.py`, `film.py`, each with the name of the woman as last argument.

- The user wants the faces of the queen and the countess as Rodin made them: `plain` in `cfg.py`. Only the butterfly mage has retouched skin and green eyes.
- Sleeves that touch the skirt are parted by tables measured in slices of the mesh (`edge`), the cut is closed in the colour beside it.
