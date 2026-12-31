#!/bin/bash
# builds release, wraps it in an app (macOS only hands Accessibility to real apps) and launches it
set -e
cd "$(dirname "$0")"
swift build -c release
app=.build/Trackbar.app
new=$(shasum .build/release/Trackbar Icon/Trackbar.icon/icon.json Icon/Trackbar.icon/Assets/* Trackbar.entitlements run.sh tools/bundle.sh | shasum)
pkill -x Trackbar || true
for _ in $(seq 30); do pgrep -x Trackbar > /dev/null || break; sleep 0.1; done   # it quits if it sees another copy

if [ "$new" != "$(cat .build/built 2>/dev/null)" ] || [ ! -d "$app" ]; then
  tools/bundle.sh .build/release/Trackbar "$app"
  # a new build makes the old Accessibility switch stop counting, even though it still looks on. clear it so you get a fresh one
  if [ ! -f .sign ]; then
  tccutil reset Accessibility com.nithinaru.trackbar > /dev/null 2>&1 || true
  tccutil reset AppleEvents com.nithinaru.trackbar > /dev/null 2>&1 || true
  fi
  echo "$new" > .build/built
fi
open "$app"
echo "trackbar's running"
