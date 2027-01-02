#!/bin/zsh
# Run the current code beside the installed app, with its own home folder.
# Usage: scratch-app.sh [home]   Default: a new temporary folder.
# Put stub agents in <home>/bin and test data under <home>/.config.
set -euo pipefail
cd "${0:A:h:h}"
home=${1:-$(mktemp -d)}
mkdir -p "$home/bin"
home=${home:A}
app="$home/Gorge Scratch.app"

swift build
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build --show-bin-path)/Gorge" "$app/Contents/MacOS/Gorge"
cp Support/Info.plist "$app/Contents/Info.plist"
cp ../docs/gorge-banner.png "$app/Contents/Resources/Banner.png"
cp Support/Foobar/*.png "$app/Contents/Resources/"
cp -R Support/Fonts "$app/Contents/Resources/Fonts"
cp -R Support/DiffViewer "$app/Contents/Resources/DiffViewer"
cp Support/TinyASR/tinyasr-transcribe "$app/Contents/MacOS/"
# Its own id: with the installed app's id it would only bring that app to the front.
plutil -replace CFBundleIdentifier -string test.gorge.scratch "$app/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$app"

open -n "$app" --env HOME="$home" --env CFFIXED_USER_HOME="$home" --env PATH="$home/bin:/usr/bin:/bin"
sleep 1
echo "home $home"
echo "pid $(pgrep -f "$app/Contents/MacOS/Gorge")"
