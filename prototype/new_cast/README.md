# New cast

Scripts that take a character from a written description to a moving model. No models are kept here: the repository is public.

1. `draw/` : `cast.py` holds the descriptions. `sheet.py START END` prints a ComfyUI job that draws front views with FLUX.2 klein 4B; `mk.py` has the job for turned views and the Pixal3D multi-view job (`shape`).
2. `shape/` : `cut.py` sets front, side and back on black squares at one scale. `low.py in.glb out_dir name faces` reduces a model and bakes its light and colours.
3. `move/` : `who.py` holds the measured joints of each model, `acts.py` the clips of each character, `dress.py who out_dir` builds skeleton, skin and moves (`anyrig.py`) and writes a glb one unit high plus a json with lengths, pace and weapon reach. `look.py` prints a strip of moments of every move.
   `joints.py` finds the joints by itself (`auto.json`, corrected by `fix.json`), `arm.py` puts the weapon in the hand, `cast2.py` says who holds and plays what, `run.sh NAME` does it all.
   `beast.py bat|rider out_dir` makes the two that no clip fits; `fourlegs.py` first takes the spare legs off the deer.
4. `pick_page/` : the page where the moves of ogre and vampire were chosen. `show_page/` : the page that shows all 22 with their moves (`pack.py` makes the lighter glb files for it).

`shape/face.py` lays the original drawings back on the model, `mend.py` clears black patches, `puff.py` turns one drawing of a weapon into a model.

`move/library.py` is a copy of `prototype/table3d/real_motion/library.py` (branch `claude/project-thread-w27xqy`). Clips come from the UAL1 and UAL2 packs in `/tmp/ual`; needs `bpy` 5.3.1 and `scipy`.
