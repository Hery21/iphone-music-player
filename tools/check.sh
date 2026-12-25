#!/usr/bin/env bash
# Before every commit: runs the core's tests, builds the app, and checks the code that only the simulator uses, all at the
# same time. Fails if any of them does, and leaves only the new .ipa.
set -euo pipefail
cd "$(dirname "$0")/.."
export THEOS="${THEOS:-$HOME/theos}"
out=$(mktemp -d)
trap 'rm -r "$out"' EXIT
version=$(sed -n 's/^Version: //p' control)
grep -q "<string>$version</string>" Resources/Info.plist || { echo "control and Info.plist have different versions"; exit 1; }
rm -f packages/io.github.hery21.musicplayer_*.ipa

make -C Tests > "$out/tests" 2>&1 & tests=$!
make clean package > "$out/build" 2>&1 & build=$!
printf '%s\n' Sources/App/*.m | xargs -P 4 -I{} "$THEOS/toolchain/linux/iphone/bin/clang" -target arm64-apple-ios12.0 \
    -isysroot "$THEOS/sdks/iPhoneOS12.4.sdk" -fobjc-arc -DPL_DEMO=1 -ISources/Core -Wall -Wextra -Werror -Wno-unused-parameter \
    -fsyntax-only {} > "$out/demo" 2>&1 & demo=$!

failed=0
wait $tests || { failed=1; tail -30 "$out/tests"; }
wait $build || { failed=1; grep -E 'error' "$out/build" || tail -30 "$out/build"; }
wait $demo || { failed=1; cat "$out/demo"; }
[ $failed = 0 ] || exit 1
grep 'passed' "$out/tests"
ls -la "packages/io.github.hery21.musicplayer_$version.ipa"
