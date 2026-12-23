#!/bin/sh
# Builds the iPhone (Safari) version into a folder outside the repository.
# Usage: tools/web/build.sh <output folder> [wifi]   Needs Godot 4.7.2 + web templates.
# "wifi": for opening over plain http on the home network. Browsers offer no
# audio worklet there, so sound is off, and Godot's https-only check is skipped.
set -eu
mode=${2:-}
{ [ $# -eq 1 ] || { [ $# -eq 2 ] && [ "$mode" = wifi ]; }; } || { echo "usage: $0 <output folder> [wifi]" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$1"
out=$(cd "$1" && pwd)
case "$out/" in "$root"/*) echo "output must be outside the repository" >&2; exit 2;; esac
[ -e "$root/export_presets.cfg" ] && { echo "export_presets.cfg already exists; move it away first" >&2; exit 2; }
trap 'rm -f "$root/export_presets.cfg"' EXIT
cp "$root/tools/web/export_presets.cfg" "$root/export_presets.cfg"
"${GODOT:-godot}" --headless --path "$root" --export-release Web "$out/index.html"

if [ "$mode" = wifi ]; then
	page="$out/index.html"
	sed -i -e 's/if (missing.length !== 0)/if (missing.filter(m => !m.startsWith("Secure Context")).length !== 0)/' \
		-e 's/"args":\[\]/"args":["--audio-driver","Dummy"]/' "$page"
	grep -q 'startsWith("Secure Context")' "$page" && grep -q '"--audio-driver","Dummy"' "$page" ||
		{ echo "the Godot page changed; wifi edits did not apply" >&2; exit 1; }
fi
