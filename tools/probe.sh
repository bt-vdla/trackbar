#!/bin/bash
# builds the probe as a tiny app and shows its output here. ctrl+c stops it
set -e
cd "$(dirname "$0")/.."
out="$PWD/.build/probe"
app="$out/Trackbar Probe.app"
bin="$app/Contents/MacOS/probe"
log="${TMPDIR:-/tmp/}trackbar-probe.log"   # macOS won't launch an app that logs into Downloads

# only rebuild when it changed. a new build makes macOS forget the Accessibility switch
if [ ! -x "$bin" ] || [ tools/touches.swift -nt "$bin" ]; then
  mkdir -p "$app/Contents/MacOS"
  swiftc -O tools/touches.swift -o "$bin"
  cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.nithinaru.trackbar.probe</string>
<key>CFBundleName</key><string>Trackbar Probe</string>
<key>CFBundleExecutable</key><string>probe</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
  codesign --force --options runtime --sign - "$app" 2>/dev/null
fi

: > "$log"
tail -f "$log" & t=$!
trap 'kill $t 2>/dev/null; wait $t 2>/dev/null || true; pkill -f "$bin" || true' EXIT
open -W -n --stdout "$log" --stderr "$log" "$app" --args "$@"
sleep 0.3
