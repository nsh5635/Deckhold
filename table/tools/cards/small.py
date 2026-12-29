#!/usr/bin/env python3
"""Halves the large cards ("full") into "mid", for the collection where many lie on one page: a quarter of the memory.

Usage: small.py        after the pictures of the units were put into units/ and before Godot imports the project.
Only what is missing or older than its large card is made. git leaves these files out; without them the large cards are used.
"""
import pathlib
import re

from PIL import Image

root = pathlib.Path(__file__).resolve().parents[2]
made = 0
for full in [*root.glob("units/*/full.webp"), *root.glob("art/cards/*_full.webp"), *root.glob("art/cards/*/*_full.webp")]:
    mid = full.with_name(full.name.replace("full.webp", "mid.webp"))
    if mid.exists() and mid.stat().st_mtime >= full.stat().st_mtime:
        continue
    with Image.open(full) as picture:
        picture.resize((picture.width // 2, picture.height // 2), Image.LANCZOS).save(mid, quality=82, method=6)
    params = pathlib.Path(f"{full}.import")
    if params.exists():
        text = re.sub(r"compress/lossy_quality=[\d.]+", "compress/lossy_quality=0.8", params.read_text())
        pathlib.Path(f"{mid}.import").write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\n' + text[text.index("[params]"):])
    made += 1
print(f"{made} cards halved")
