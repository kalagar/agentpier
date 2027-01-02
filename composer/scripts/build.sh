#!/bin/zsh
# Build, bundle, sign (ad hoc) and install Gorge.
set -euo pipefail
root=${0:A:h:h}
cd "$root"
app_name="Gorge"
dest="$HOME/Applications/$app_name.app"
build="$root/.build/bundle/$app_name.app"

swift build -c release
bin=$(swift build -c release --show-bin-path)/Gorge

rm -rf "$build"
mkdir -p "$build/Contents/MacOS" "$build/Contents/Resources"
cp "$bin" "$build/Contents/MacOS/Gorge"
cp Support/Info.plist "$build/Contents/Info.plist"
cp ../docs/gorge-banner.png "$build/Contents/Resources/Banner.png"
cp Support/Foobar/*.png "$build/Contents/Resources/"
cp -R Support/Fonts "$build/Contents/Resources/Fonts"
cp -R Support/DiffViewer "$build/Contents/Resources/DiffViewer"
cp Support/TinyASR/tinyasr-transcribe "$build/Contents/MacOS/"
mkdir -p "$build/Contents/Resources/TinyASR"
cp Support/TinyASR/*.txt Support/TinyASR/README.md "$build/Contents/Resources/TinyASR/"
iconset="$root/.build/AppIcon.iconset"
rm -rf "$iconset"; swift scripts/make-icon.swift "$iconset"
iconutil -c icns "$iconset" -o "$build/Contents/Resources/AppIcon.icns"
codesign --force --sign - --timestamp=none "$build"

if [[ ${1:-} != "--no-install" ]]; then
  mkdir -p "$HOME/Applications" "$HOME/.local/bin" "$HOME/.cache/gorge"
  rm -rf "$dest"
  cp -R "$build" "$dest"
  install -m 755 Support/gorge "$HOME/.local/bin/gorge"
  echo "Installed $dest and ~/.local/bin/gorge"
fi
