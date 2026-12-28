#!/bin/bash
# builds release, wraps it in an app (macOS only hands Accessibility to real apps) and launches it
set -e
cd "$(dirname "$0")"
swift build -c release
app=.build/Trackbar.app
new=$(shasum .build/release/Trackbar Icon/Trackbar.icon/icon.json Icon/Trackbar.icon/Assets/* Trackbar.entitlements run.sh | shasum)
pkill -x Trackbar || true
for _ in $(seq 30); do pgrep -x Trackbar > /dev/null || break; sleep 0.1; done   # it quits if it sees another copy

if [ "$new" != "$(cat .build/built 2>/dev/null)" ] || [ ! -d "$app" ]; then
  rm -rf "$app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  cp .build/release/Trackbar "$app/Contents/MacOS/"
  xcrun actool Icon/Trackbar.icon --compile "$app/Contents/Resources" --platform macosx --minimum-deployment-target 26.0 \
    --app-icon Trackbar --output-partial-info-plist .build/icon.plist > /dev/null 2>&1 || echo "no icon, that part needs full Xcode"
  cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.nithinaru.trackbar</string>
<key>CFBundleName</key><string>Trackbar</string>
<key>CFBundleExecutable</key><string>Trackbar</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleIconFile</key><string>Trackbar</string>
<key>CFBundleIconName</key><string>Trackbar</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSUIElement</key><true/>
<key>NSAppleEventsUsageDescription</key><string>So the bar can show your song and tabs, and switch them.</string>
</dict></plist>
PLIST
  # hardened, so nothing else can load itself into trackbar and borrow its Accessibility
  codesign --force --options runtime --entitlements Trackbar.entitlements --sign - "$app" 2>/dev/null
  # a new build makes the old Accessibility switch stop counting, even though it still looks on. clear it so you get a fresh one
  tccutil reset Accessibility com.nithinaru.trackbar > /dev/null 2>&1 || true
  echo "$new" > .build/built
fi
open "$app"
echo "trackbar's running, look in the menu bar"
