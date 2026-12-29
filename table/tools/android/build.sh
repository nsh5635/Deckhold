#!/bin/sh
# Builds the Android app: DECKHOLD.apk for phones (arm64).
# Usage: table/tools/android/build.sh <new folder outside the repository> [emulator]
# With "emulator" it makes DECKHOLD_emulator.apk for a virtual phone on a computer (x86_64) instead: the same game,
# another engine file, and it tells the log (adb logcat -s godot) what it does. Both in one APK would make every phone carry 25 MB it never uses.
# Needs Godot 4.7.2 + Android templates, a Java and Android SDK set in its editor settings, and the signing key:
#   DECKHOLD_KEY=<file> DECKHOLD_KEY_USER=<alias> DECKHOLD_KEY_PASS=<password>
# DECKHOLD_TEMPLATE=<deckhold_template.apk of google/template.sh> puts the Google login and Analytics in; without it they are missing.
# The key stays outside the repository. With another key the app no longer installs over the old one.
set -eu
case "$#${2:-}" in
1) name=DECKHOLD;;
2emulator) name=DECKHOLD_emulator;;
*) echo "usage: $0 <new folder> [emulator]" >&2; exit 2;;
esac
root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$1"
out=$(cd "$1" && pwd)
case "$out/" in "$(dirname "$root")"/*) echo "the folder must be outside the repository" >&2; exit 2;; esac
[ -e "$root/export_presets.cfg" ] && { echo "export_presets.cfg already exists; move it away first" >&2; exit 2; }
trap 'rm -f "$root/export_presets.cfg"' EXIT
godot=${GODOT:-godot}
if grep -q '"on": *true' "$root/data/trial.json" && [ "${DECKHOLD_TRIAL:-}" != yes ]; then
	echo "data/trial.json is on: endless gold and every card. Switch it off for a shop, or say DECKHOLD_TRIAL=yes" >&2; exit 2
fi
ls "$root"/units/elf_archer/full.webp > /dev/null # the pictures of the units are not in git: units/README.md
"$godot" --headless --path "$root" --import
cp "$root/tools/android/export_presets.cfg" "$root/export_presets.cfg"
[ $name = DECKHOLD ] || sed -i 's/arm64-v8a=true/arm64-v8a=false/; s/x86_64=false/x86_64=true/; s/extra_args=""/extra_args="--verbose"/' "$root/export_presets.cfg"
if [ -n "${DECKHOLD_TEMPLATE:-}" ]; then
	ls "$DECKHOLD_TEMPLATE" "$root/data/cloud.json" > /dev/null
	sed -i "s|^custom_template/release=.*|custom_template/release=\"$DECKHOLD_TEMPLATE\"|" "$root/export_presets.cfg"
else
	echo "no DECKHOLD_TEMPLATE: this app has no Google login and no Analytics" >&2
fi
GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$DECKHOLD_KEY GODOT_ANDROID_KEYSTORE_RELEASE_USER=$DECKHOLD_KEY_USER \
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$DECKHOLD_KEY_PASS \
	"$godot" --headless --path "$root" --export-release Android "$out/$name.apk"
