#!/bin/bash
# makes the dmg people download. never opens or installs anything here
set -e
cd "$(dirname "$0")/.."
out=.build/dmg
swift build -c release --arch arm64 --arch x86_64
bin=$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Trackbar
"$bin" --check > /dev/null || { echo "checks failed"; exit 1; }
rm -rf "$out"; mkdir -p "$out"
tools/bundle.sh "$bin" "$out/Trackbar.app"
codesign --verify --strict --deep "$out/Trackbar.app"
ln -s /Applications "$out/Applications"
hdiutil create -quiet -ov -volname "Trackbar" -srcfolder "$out" -format UDZO ".build/Trackbar.dmg"
shasum -a 256 ".build/Trackbar.dmg"
