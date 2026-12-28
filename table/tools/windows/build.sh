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
trap 'rm -f "$root/export_presets.cfg"' EXIT
godot=${GODOT:-godot}
ls "$root"/units/elf_archer/full.webp > /dev/null # the pictures of the units are not in git: units/README.md
"$godot" --headless --path "$root" --import
cp "$root/tools/windows/export_presets.cfg" "$root/export_presets.cfg"
"$godot" --headless --path "$root" --export-release Windows "$out/DECKHOLD.exe"
