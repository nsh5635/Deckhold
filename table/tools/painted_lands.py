"""Cuts the painted pictures of the screen out of the concept the owner chose ("magic card table"):
the head of the start screen, its three steps, and the ten small land pictures.
usage: painted_lands.py <concept.png>. Lands the concept does not show are other lands in another light."""
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ART = pathlib.Path(__file__).parent.parent / "art"
SOURCE = Image.open(sys.argv[1]).convert("RGB")
SIDE = 256
LANDS = {"forest": (120, 520, 470, 870), "canyon": (550, 490, 895, 835), "ice": (950, 590, 1280, 920), "wheat": (320, 985, 660, 1325),
         "swamp": (740, 1010, 1090, 1360), "graveyard": (510, 1500, 850, 1840), "desert": (326, 990, 474, 1138)}


def cut(box, side=SIDE):
    return SOURCE.crop(box).resize((side, side), Image.LANCZOS)


def light(picture, dark, bright, mix=1.0, wide=0.75):
    """The same picture in two other colours, from its dark to its bright places"""
    a = np.asarray(picture, np.float32) / 255
    k = (a @ (0.3, 0.55, 0.15))[..., None]
    k = np.clip((k - 0.12) / wide, 0, 1)
    out = np.array(dark) * (1 - k) + np.array(bright) * k
    return Image.fromarray(((a * (1 - mix) + out * mix) * 255).clip(0, 255).astype(np.uint8))


def bolt(picture):
    glow = Image.new("RGB", picture.size)
    way = [(150, 0), (118, 70), (146, 78), (96, 176)]
    ImageDraw.Draw(glow).line(way, fill=(150, 170, 255), width=16, joint="curve")
    glow = np.asarray(glow.filter(ImageFilter.GaussianBlur(9)), np.int32)
    out = Image.fromarray((np.asarray(picture, np.int32) + glow).clip(0, 255).astype(np.uint8))
    ImageDraw.Draw(out).line(way, fill=(250, 250, 255), width=6, joint="curve")
    return out


def main():
    small = {name: cut(box) for name, box in LANDS.items()}
    small["desert"] = light(small["desert"], (0.55, 0.30, 0.14), (1.0, 0.86, 0.60), 0.55)
    small["lava"] = light(small["canyon"], (1.0, 0.42, 0.06), (0.17, 0.09, 0.11), 0.94, 0.30)
    small["crystal"] = light(small["ice"], (0.24, 0.10, 0.42), (0.95, 0.78, 1.0), 0.75)
    small["storm"] = bolt(light(small["ice"], (0.05, 0.07, 0.16), (0.42, 0.50, 0.68), 0.9))
    for name, picture in small.items():
        picture.save(ART / "cards" / f"land_{name}.jpg", quality=90)
    (ART / "ui").mkdir(exist_ok=True)
    for name, box, size in (("head", (0, 0, 1376, 900), (1032, 675)), ("step_land", (505, 430, 930, 960), (340, 424)),
                            ("step_card", (272, 955, 692, 1479), (340, 424)), ("step_castle", (850, 0, 1260, 511), (340, 424))):
        SOURCE.crop(box).resize(size, Image.LANCZOS).save(ART / "ui" / (name + ".jpg"), quality=90)


main()
