#!/usr/bin/env bash
# Runs on a Mac with Xcode (GitHub's, see .github/workflows/simulator.yml): builds the app for the iOS simulator, lets it
# draw its screens with made-up songs, and collects the pictures in build/screens. Then the app
# plays and saves sound made here. No Xcode project is needed. YouTube is not asked: it refuses GitHub's machines
# ("confirm you're not a bot", tried once on 2026-12-24).
set -euo pipefail
cd "$(dirname "$0")/.."
app=build/simulator/Deck.app
rm -rf build && mkdir -p "$app" build/screens
# The simulator takes the longest to start, so everything else is made meanwhile.
device=$(xcrun simctl list devices available | grep -E 'iPhone.*Pro Max' | head -1 | grep -oE '[0-9A-F-]{36}')
xcrun simctl boot "$device" || true
python3 tools/make-sound.py build/sound & sound=$!
xcrun -sdk iphonesimulator clang -arch "$(uname -m)" -mios-simulator-version-min=12.0 -fobjc-arc -DPL_DEMO=1 -ISources/Core -ISources/App \
    -Wall -Wextra -Wno-unused-parameter -Wno-deprecated-declarations \
    -framework AVFoundation -framework CFNetwork -framework CoreGraphics -framework CoreMedia -framework CoreText \
    -framework MediaPlayer -framework MediaToolbox -framework QuartzCore -framework UIKit -framework Foundation \
    Sources/Core/*.m Sources/App/*.m -o "$app/Deck"
# The app for the phone is built with the SDK of iOS 12.4, and iOS treats such apps differently. Say the same here.
xcrun vtool -set-build-version iossim 14.0 12.4 -replace -output "$app/Deck.12" "$app/Deck" && mv "$app/Deck.12" "$app/Deck"
cp -R Resources/ "$app/"
/usr/libexec/PlistBuddy -c 'Add :NSAppTransportSecurity dict' -c 'Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true' "$app/Info.plist"
codesign --force --sign - "$app"
wait $sound
xcrun simctl bootstatus "$device" -b >/dev/null
xcrun simctl install "$device" "$app"
bundle=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' Resources/Info.plist)
data=$(xcrun simctl get_app_container "$device" "$bundle" data)
mkdir -p "$data/Documents" && cp build/sound/short* "$data/Documents/"
python3 -m http.server 8765 --bind 127.0.0.1 --directory build/sound >/dev/null 2>&1 &
# Freed memory is overwritten, so that using it stops the app.
SIMCTL_CHILD_MallocScribble=1 xcrun simctl launch --console-pty "$device" "$bundle" > build/screens/log.txt 2>&1 &
running=$!
for _ in $(seq 120); do
    grep -q 'DONE' build/screens/log.txt && break
    kill -0 $running 2>/dev/null || break
    sleep 3
done
cp "$data"/Documents/*.png "$data"/Documents/report.txt build/screens/ 2>/dev/null || true
ls -la build/screens
grep -q 'DONE' build/screens/log.txt || { echo "The app stopped before all screens were drawn:"; head -c 4000 build/screens/log.txt; exit 1; }
grep -E 'PASSED|FAILED|played|skipped|Saved|saved' build/screens/log.txt | cut -d']' -f2-
! grep -q 'FAILED' build/screens/log.txt
