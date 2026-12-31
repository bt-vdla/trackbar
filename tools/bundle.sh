#!/bin/bash
# wraps a built binary in a signed app. tools/bundle.sh <binary> <where.app>
set -e
bin=$1 app=$2
cd "$(dirname "$0")/.."
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/Trackbar"
xcrun actool Icon/Trackbar.icon --compile "$app/Contents/Resources" --platform macosx --minimum-deployment-target 26.0 \
  --app-icon Trackbar --output-partial-info-plist .build/icon.plist > /dev/null 2>&1 || echo "no icon, that part needs full Xcode"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.nithinaru.trackbar</string>
<key>CFBundleName</key><string>Trackbar</string>
<key>CFBundleExecutable</key><string>Trackbar</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$(cat VERSION)</string>
<key>CFBundleVersion</key><string>$(cat VERSION)</string>
<key>TrackbarBuild</key><string>$(git describe --always --dirty=+ 2>/dev/null || echo local)</string>
<key>TrackbarBuilt</key><string>$(date +%Y-%m-%d)</string>
<key>CFBundleIconFile</key><string>Trackbar</string>
<key>CFBundleIconName</key><string>Trackbar</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSUIElement</key><true/>
<key>NSCalendarsFullAccessUsageDescription</key><string>So the Next key can take you straight into a meeting that's starting.</string>
<key>NSAppleEventsUsageDescription</key><string>So the bar can show your song, tabs, slides and sheets, and switch them.</string>
</dict></plist>
PLIST
# hardened, so nothing else can load itself into trackbar and borrow its Accessibility
# put your certificate's hash in .sign and macOS remembers your permissions between builds. without one it's unsigned
codesign --force --options runtime --entitlements Trackbar.entitlements --sign "$(cat .sign 2>/dev/null || echo -)" "$app"
