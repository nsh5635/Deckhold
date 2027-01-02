#!/bin/sh
# Fetches Godot 4.7.2 and its iOS templates on GitHub's Mac. Prints where the program is.
# Usage: table/tools/ios/godot_on_mac.sh <folder>
set -eu
from=https://github.com/godotengine/godot/releases/download/4.7.2-stable
mkdir -p "$1"
cd "$1"
curl -fsSLO "$from/Godot_v4.7.2-stable_macos.universal.zip" & a=$!
curl -fsSLO "$from/Godot_v4.7.2-stable_export_templates.tpz" & b=$!
wait $a
wait $b
unzip -q Godot_v4.7.2-stable_macos.universal.zip
to="$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable"
mkdir -p "$to"
unzip -qj Godot_v4.7.2-stable_export_templates.tpz templates/ios.zip templates/version.txt -d "$to"
echo "$PWD/Godot.app/Contents/MacOS/Godot"
