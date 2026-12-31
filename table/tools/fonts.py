#!/usr/bin/env python3
"""Cuts the fonts of the other languages down to the letters that data/tongues/words.json uses.

  python3 table/tools/fonts.py <folder with the fonts>

Run it again when a word is added; tests/run_tests.gd tells when a letter is missing. English needs none of them;
French, Spanish and German need only the letters with accents, which are the same for all three (lat_*).
Fonts, all OFL, from github.com/google/fonts: notosans{jp,sc,tc}.ttf and notoserif{jp,sc,tc}.ttf. Needs fonttools.
Pretendard-{ExtraBold,SemiBold}.otf, OFL, from github.com/orioncactus/pretendard: our own BOLD and TEXT are cut from them.
"""
import json, os, sys
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.ttLib.scaleUpem import scale_upem
from fontTools.varLib import instancer

TABLE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FACES = {"bold": ("notosans", 700), "text": ("notosans", 450), "serif": ("notoserif", 600)}


def cut(source, weight, letters, name):
    options = subset.Options()
    options.layout_features = []
    options.name_IDs = [0, 13, 14] # who made it, and the licence
    font = TTFont(source)
    tool = subset.Subsetter(options)
    tool.populate(text=letters)
    tool.subset(font)
    font = instancer.instantiateVariableFont(font, {"wght": weight})
    font.save(f"{TABLE}/fonts/{name}.otf")
    print(name, len(set(letters)), "letters", os.path.getsize(f"{TABLE}/fonts/{name}.otf") // 1024, "KB")


ACCENTS = "\u00a0¡¿«»„ºª" + "".join(map(chr, range(0xC0, 0x180)))


def accents(fonts):
    for name, source in (("lat_bold", "Pretendard-ExtraBold.otf"), ("lat_text", "Pretendard-SemiBold.otf"), ("lat_serif", "notoserifkr.ttf")):
        font = TTFont(f"{fonts}/{source}")
        options = subset.Options()
        options.layout_features = []
        options.name_IDs = [0, 13, 14]
        tool = subset.Subsetter(options)
        tool.populate(text=ACCENTS)
        tool.subset(font)
        if name == "lat_serif": # as heavy and as high as the letters of Song Myung, which stand beside them
            font = instancer.instantiateVariableFont(font, {"wght": 650})
            scale_upem(font, 866)
            font["head"].unitsPerEm = 1000
        font.save(f"{TABLE}/fonts/{name}.otf")
        print(name, os.path.getsize(f"{TABLE}/fonts/{name}.otf") // 1024, "KB")


def main():
    fonts = sys.argv[1]
    words = json.load(open(f"{TABLE}/data/tongues/words.json"))
    for i, (tongue, script) in enumerate((("ja", "jp"), ("cn", "sc"), ("tw", "tc")), 1):
        letters = "".join(sorted(set("".join(w[i] for w in words.values()))))
        for face, (family, weight) in FACES.items():
            cut(f"{fonts}/{family}{script}.ttf", weight, "".join(c for c in letters if ord(c) > 127), f"{tongue}_{face}")
    if os.path.exists(f"{fonts}/Pretendard-ExtraBold.otf"): # they hold every accent already
        accents(fonts)
    names = json.load(open(f"{TABLE}/data/tongues/names.json"))  # of the opponents
    for tongue, key, script in (("ja", "ja", "jp"), ("zh", "zh_CN", "sc"), ("tw", "zh_TW", "tc")):
        cut(f"{fonts}/notosans{script}.ttf", 700, "".join(sorted(set("".join(names[key])))), f"names_{tongue}")
    cut(f"{fonts}/notosanssc.ttf", 700, "日本語简体中文繁體·", "tongues")


main()
