#!/bin/sh
# Builds the browser version and cuts it into files that a claude.ai artifact can serve.
# Usage: table/tools/web/build.sh <new folder outside the repository>   Needs Godot 4.7.2 + web templates.
set -eu
[ $# -eq 1 ] || { echo "usage: $0 <new folder>" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$1"
out=$(cd "$1" && pwd)
case "$out/" in "$(dirname "$root")"/*) echo "the folder must be outside the repository" >&2; exit 2;; esac
[ -e "$root/export_presets.cfg" ] && { echo "export_presets.cfg already exists; move it away first" >&2; exit 2; }
trap 'rm -f "$root/export_presets.cfg"' EXIT
cp "$root/tools/web/export_presets.cfg" "$root/export_presets.cfg"
mkdir "$out/godot"
"${GODOT:-godot}" --headless --path "$root" --export-release Web "$out/godot/index.html"
python3 "$root/tools/web/pack_artifact.py" "$out/godot" "$out/site" $([ -e "$root/art/scene/opening.mp4" ] && echo "$root/art/scene/opening.mp4")
