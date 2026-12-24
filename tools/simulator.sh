#!/usr/bin/env bash
# Runs on a Mac with Xcode (GitHub's, see .github/workflows/simulator.yml): builds the app for the iOS simulator, lets it
# draw its screens with made-up songs, and collects the pictures in build/screens. No Xcode project is needed.
set -euo pipefail
cd "$(dirname "$0")/.."
app=build/simulator/Deck.app
rm -rf build && mkdir -p "$app" build/screens
xcrun -sdk iphonesimulator clang -arch arm64 -mios-simulator-version-min=12.0 -fobjc-arc -DPL_DEMO=1 -ISources/Core -ISources/App \
    -Wall -Wextra -Wno-unused-parameter -Wno-deprecated-declarations \
    -framework AVFoundation -framework CFNetwork -framework CoreGraphics -framework CoreMedia -framework CoreText \
    -framework MediaPlayer -framework QuartzCore -framework UIKit -framework Foundation \
    Sources/Core/*.m Sources/App/*.m -o "$app/Deck"
cp -R Resources/ "$app/"
codesign --force --sign - "$app"
device=$(xcrun simctl list devices available | grep -E 'iPhone' | head -1 | grep -oE '[0-9A-F-]{36}')
xcrun simctl boot "$device" || true
xcrun simctl bootstatus "$device" -b >/dev/null
xcrun simctl install "$device" "$app"
bundle=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' Resources/Info.plist)
SIMCTL_CHILD_PL_DEMO=1 xcrun simctl launch --console-pty "$device" "$bundle" > build/screens/log.txt 2>&1 &
running=$!
for _ in $(seq 60); do
    grep -q 'DONE' build/screens/log.txt && break
    kill -0 $running 2>/dev/null || break
    sleep 3
done
data=$(xcrun simctl get_app_container "$device" "$bundle" data)
cp "$data"/Documents/*.png "$data"/Documents/report.txt build/screens/ 2>/dev/null || true
ls -la build/screens
grep -q 'DONE' build/screens/log.txt || { echo "The app stopped before all screens were drawn:"; head -c 4000 build/screens/log.txt; exit 1; }
