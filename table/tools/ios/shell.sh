#!/bin/sh
# Makes the empty iPhone app: engine, icon and settings, no game. It is not signed. Runs on a Mac with Xcode, normally GitHub's (.github/workflows/ios-shell.yml).
# Usage: table/tools/ios/shell.sh <new folder>   Needs Godot 4.7.2 + iOS templates.
# The repository is public, and so is everything GitHub's Mac makes: the game goes in later, at home, with build.sh.
# Needed again only for a new Godot version, another icon, or a change in export_presets.cfg.
set -eu
[ $# -eq 1 ] || { echo "usage: $0 <new folder>" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$1"
out=$(cd "$1" && pwd)
godot=${GODOT:-godot}
mkdir -p "$out/empty/art" "$out/xcode"
# The game's own settings (upright screen, colours), without what points at its files.
sed '/^run\/main_scene=/d; /^theme\/custom_font=/d; /^config\/icon=/d; s/^config\/name=.*/config\/name="DECKHOLD"/' "$root/project.godot" > "$out/empty/project.godot"
cp "$root/art/app_icon.png" "$out/empty/art/"
cp "$root/tools/ios/export_presets.cfg" "$out/empty/"
"$godot" --headless --path "$out/empty" --import
"$godot" --headless --path "$out/empty" --export-release iOS "$out/xcode/DECKHOLD.xcodeproj"
xcodebuild -project "$out/xcode/DECKHOLD.xcodeproj" -scheme DECKHOLD -configuration Release -sdk iphoneos -destination generic/platform=iOS \
	-derivedDataPath "$out/derived" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= COMPILER_INDEX_STORE_ENABLE=NO -quiet build
mkdir "$out/Payload"
cp -R "$out/derived/Build/Products/Release-iphoneos/DECKHOLD.app" "$out/Payload/"
(cd "$out" && zip -qry shell.zip Payload)
