#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-release}"
case "$mode" in
  release) name=MyCleanMacTool; id=pl.szymonpaczos.MyCleanMacTool ;;
  debug) name=MyCleanPreview; id=pl.szymonpaczos.MyCleanPreview ;;
  *) exit 2 ;;
esac
swift build -c "$mode"
bin="$(swift build -c "$mode" --show-bin-path)/MyCleanMacTool"
app="$PWD/.build/$name.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" .build/AppIcon.iconset
swift scripts/icon.swift .build/AppIcon.iconset
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp Resources/{Inter.ttf,OFL.txt} "$app/Contents/Resources/"
cp "$bin" "$app/Contents/MacOS/MyCleanMacTool"
sed -e "s/@ID@/$id/g" -e "s/@NAME@/$name/g" Resources/Info.plist > "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$app"
