#!/bin/sh
# Builds the game as one file for Windows, to try it on a computer without a virtual phone. The app for phones is tools/android.
# Usage: table/tools/windows/build.sh <new folder outside the repository>   Needs Godot 4.7.2 + Windows templates.
set -eu
[ $# -eq 1 ] || { echo "usage: $0 <new folder>" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$1"
out=$(cd "$1" && pwd)
case "$out/" in "$(dirname "$root")"/*) echo "the folder must be outside the repository" >&2; exit 2;; esac
[ -e "$root/export_presets.cfg" ] && { echo "export_presets.cfg already exists; move it away first" >&2; exit 2; }
trap 'rm -rf "$root/export_presets.cfg" "$root/art/baked"' EXIT
godot=${GODOT:-godot}
screen=; [ -n "${DISPLAY:-}" ] || screen="xvfb-run -a"
$screen "$godot" --path "$root" --rendering-driver opengl3 -s tools/bake_cards.gd
ls "$root/art/baked/"face_*.png > /dev/null
"$godot" --headless --path "$root" --import
cp "$root/tools/windows/export_presets.cfg" "$root/export_presets.cfg"
"$godot" --headless --path "$root" --export-release Windows "$out/DECKHOLD.exe"
