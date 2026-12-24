# The Hyper3D knight
Makes one generated, one-piece model into a knight that fights. The model itself is not kept in this public repository; it is in the project's own files.

1. `KNIGHT_GLB=model.glb KNIGHT_DIR=work python low.py 60000` fewer faces, and the light of the full model baked into a picture
2. `extra.py`, then `grade.py`: shade, then colours closer to the drawing
3. `arrays.py`: the mesh as plain arrays for the next step
4. `python build.py OUT`: `cut.py` parts body, mace, shield and skirt; `knight.py` holds the measures; `rig.py` and `acts.py` are the skeleton and the nine moves of `../characters/fine`. Writes `hyper.glb` (64,000 faces), `hyper_table.glb` (16,000, for the table) and `hyper.json` (lengths and moments of contact).

Needs bpy 5.3.1, numpy, scipy, opencv. The places in `cut.py` and `knight.py` were measured on this one model.
For the table page put these in `web/units/`: `human.glb` (hyper_table.glb), `human.webp`, `human_orm.webp`, `human_normal.webp` (1024 px), and `hyper.json` as `human` in `moves.js`.
