"""Puts the game into the empty iPhone app: fill.py <shell.zip> <game.pck> <version> <out.ipa>"""
import plistlib
import shutil
import sys
import zipfile

APP = "Payload/DECKHOLD.app/"


def main(shell: str, pck: str, version: str, out: str) -> None:
    with zipfile.ZipFile(shell) as src, zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as ipa:
        names = src.namelist()
        for needed in ("DECKHOLD", "DECKHOLD.pck", "Info.plist"):
            if APP + needed not in names:
                sys.exit(f"{shell} has no {APP}{needed}")
        for item in src.infolist(): # the ZipInfo keeps each file's rights; the program must stay runnable
            if item.filename == APP + "DECKHOLD.pck":
                with open(pck, "rb") as game, ipa.open(item, "w", force_zip64=True) as to:
                    shutil.copyfileobj(game, to, 1 << 20)
                continue
            data = src.read(item)
            if item.filename == APP + "Info.plist":
                info = plistlib.loads(data)
                info["CFBundleShortVersionString"] = info["CFBundleVersion"] = version
                data = plistlib.dumps(info, fmt=plistlib.FMT_BINARY)
            ipa.writestr(item, data)


if __name__ == "__main__":
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    main(*sys.argv[1:])
