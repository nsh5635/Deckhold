#!/bin/sh
# Builds the Android app: one APK for phones (arm64) and for emulators on a computer (x86_64).
# Usage: table/tools/android/build.sh <new folder outside the repository>
# Needs Godot 4.7.2 + Android templates, a Java and Android SDK set in its editor settings, and the signing key:
#   DECKHOLD_KEY=<file> DECKHOLD_KEY_USER=<alias> DECKHOLD_KEY_PASS=<password>
# The key stays outside the repository. With another key the app no longer installs over the old one.
set -eu
[ $# -eq 1 ] || { echo "usage: $0 <new folder>" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$1"
out=$(cd "$1" && pwd)
case "$out/" in "$(dirname "$root")"/*) echo "the folder must be outside the repository" >&2; exit 2;; esac
[ -e "$root/export_presets.cfg" ] && { echo "export_presets.cfg already exists; move it away first" >&2; exit 2; }
trap 'rm -f "$root/export_presets.cfg"' EXIT
cp "$root/tools/android/export_presets.cfg" "$root/export_presets.cfg"
GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$DECKHOLD_KEY GODOT_ANDROID_KEYSTORE_RELEASE_USER=$DECKHOLD_KEY_USER \
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$DECKHOLD_KEY_PASS \
	"${GODOT:-godot}" --headless --path "$root" --export-release Android "$out/DECKHOLD.apk"
