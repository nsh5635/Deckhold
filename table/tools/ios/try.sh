#!/bin/sh
# Opens the game on a virtual iPhone and takes pictures of its pages, to see that Apple's graphics draw it. Runs on a Mac with Xcode, normally GitHub's.
# Usage: table/tools/ios/try.sh <new folder>   GODOT=<program>, PHONE=<name of the virtual phone>
# Only with what is public: without the unit models the characters stand as small cards with a name.
set -eu
[ $# -eq 1 ] || { echo "usage: $0 <new folder>" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
phone=${PHONE:-iPhone 17 Pro Max}
godot=${GODOT:-godot}
mkdir -p "$1/game" "$1/xcode" "$1/pictures"
out=$(cd "$1" && pwd)
cp -R "$root/" "$out/game/"
# Painted stand-ins for the cards of the units, so that the game opens the way the real app does, without painting them itself.
for unit in "$out"/game/units/*/; do
	[ -e "$unit/full.webp" ] && continue
	cp "$out/game/art/cards/banner_full.webp" "$unit/full.webp"
	cp "$out/game/art/cards/banner_face.webp" "$unit/face.webp"
done
cp "$root/tests/phone.gd" "$out/game/phone.gd"
cp "$root/tools/ios/export_presets.cfg" "$out/game/"
printf '\n[autoload]\n\nPhone="*res://phone.gd"\n' >> "$out/game/project.godot"
"$godot" --headless --path "$out/game" --import > "$out/import.log" 2>&1 || { tail -40 "$out/import.log"; exit 1; }
"$godot" --headless --path "$out/game" --export-release iOS "$out/xcode/DECKHOLD.xcodeproj" > "$out/export.log" 2>&1 || { tail -40 "$out/export.log"; exit 1; }
xcodebuild -project "$out/xcode/DECKHOLD.xcodeproj" -scheme DECKHOLD -configuration Release -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
	-derivedDataPath "$out/derived" ARCHS=x86_64 CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO -quiet build
xcrun simctl boot "$phone"
xcrun simctl bootstatus "$phone" -b > /dev/null
xcrun simctl install "$phone" "$out/derived/Build/Products/Release-iphonesimulator/DECKHOLD.app"
xcrun simctl launch --console-pty "$phone" com.deckhold.table --verbose > "$out/pictures/log.txt" 2>&1 &
home=$(xcrun simctl get_app_container "$phone" com.deckhold.table data)
for page in title lobby deck match near; do
	n=0
	until find "$home" -name "at_$page" | grep -q .; do
		n=$((n + 1))
		[ $n -lt 900 ] || { echo "never came to $page" >&2; xcrun simctl io "$phone" screenshot "$out/pictures/stuck.png"; tail -40 "$out/pictures/log.txt"; exit 1; }
		sleep 1
	done
	xcrun simctl io "$phone" screenshot --mask black "$out/pictures/$page.png"
done
grep deckhold "$out/pictures/log.txt"
