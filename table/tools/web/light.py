#!/usr/bin/env python3
"""Makes a COPY of the table folder lighter for a browser on a phone. Never run it on the repository itself.

Usage: light.py <copy of the table folder>     then import the copy, then tools/web/build.sh
Pictures of the models become small WebP files: they are the same for every graphics chip (a phone cannot read those of
a PC and the other way round), and normals and roughness are halved. Only Korean and English cards go along
(export_presets.cfg).
"""
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
if (root.parent / ".git").exists():
    sys.exit("this is the repository, not a copy")
for file in root.rglob("*.import"):
    text = file.read_text()
    if "compress/mode=2" not in text or ".godot" in file.parts:
        continue
    fine = re.search(r"normal|orm|rough", file.name)
    unit = "units" in file.parts
    most = (256 if fine else 512) if unit else 512 if fine else 1024
    if unit and not fine and (file.parent / "look.gdshader").exists():  # one with a skin of its own has a finer face
        most = 1024
    if file.name.startswith("mat."):  # the table lies under everything
        most = 1600
    old = int(re.search(r"process/size_limit=(\d+)", text)[1])
    text = text.replace("compress/mode=2", "compress/mode=1")
    text = re.sub(r"compress/lossy_quality=[\d.]+", "compress/lossy_quality=0.82", text)
    text = re.sub(r"process/size_limit=\d+", f"process/size_limit={min(most, old) if old else most}", text)
    file.write_text(re.sub(r"detect_3d/compress_to=\d", "detect_3d/compress_to=0", text))
