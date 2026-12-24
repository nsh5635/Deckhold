# 3D card table (look only)

- `blender/build.py` makes the lands, decks and castles, and cuts the units out of `blender/figures/*.png`.
  `pip install bpy shapely opencv-python-headless`, then `python build.py OUT --samples 16`.
- `blender/pack.py OUT/table.glb web` makes `web/model.js` and `web/tex/` for the page.
- `table.glb` is the same set for Godot: 11 meshes, about 24,000 triangles, one picture each.
- `web/` is the page: serve the folder and open `index.html`. The figures are stand-ins until the style is chosen.
