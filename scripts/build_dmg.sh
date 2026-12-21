#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

flutter build macos --release
app=build/macos/Build/Products/Release/DevSweep.app
codesign --verify --deep --strict "$app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
output="build/DevSweep-$version.dmg"
work=$(mktemp -d build/dmg.XXXXXXXX)
trap 'rm -rf "$work"' EXIT

mkdir "$work/volume"
ditto "$app" "$work/volume/DevSweep.app"
ln -s /Applications "$work/volume/Applications"
hdiutil create -volname DevSweep -srcfolder "$work/volume" -fs HFS+ -format UDZO "$work/DevSweep.dmg"
hdiutil verify "$work/DevSweep.dmg"
mv "$work/DevSweep.dmg" "$output"
shasum -a 256 "$output"
