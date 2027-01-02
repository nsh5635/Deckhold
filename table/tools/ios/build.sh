#!/bin/sh
# Builds DECKHOLD.ipa for an iPhone, NOT signed: the owner signs it with their own Apple account while installing (Sideloadly).
# Usage: table/tools/ios/build.sh <shell.zip> <new folder outside the repository>   Needs Godot 4.7.2; no Mac.
# shell.zip is the empty app from shell.sh. The same one serves every version of the game.
set -eu
[ $# -eq 2 ] || { echo "usage: $0 <shell.zip> <new folder>" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$2"
out=$(cd "$2" && pwd)
case "$out/" in "$(dirname "$root")"/*) echo "the folder must be outside the repository" >&2; exit 2;; esac
[ -e "$root/export_presets.cfg" ] && { echo "export_presets.cfg already exists; move it away first" >&2; exit 2; }
trap 'rm -f "$root/export_presets.cfg"' EXIT
godot=${GODOT:-godot}
ls "$root"/units/elf_archer/full.webp > /dev/null # the pictures of the units are not in git: units/README.md
"$godot" --headless --path "$root" --import
cp "$root/tools/ios/export_presets.cfg" "$root/export_presets.cfg"
"$godot" --headless --path "$root" --export-pack iOS "$out/DECKHOLD.pck"
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$root/project.godot")
python3 "$root/tools/ios/fill.py" "$1" "$out/DECKHOLD.pck" "$version" "$out/DECKHOLD.ipa"
