#!/usr/bin/env bash
# Before every commit: runs the core's tests and builds the app. Fails if either does, and leaves only the new .ipa.
set -euo pipefail
cd "$(dirname "$0")/.."
export THEOS="${THEOS:-$HOME/theos}"
make -C Tests 2>&1 | grep -vE '^(cd build|make)' 
rm -f packages/io.github.hery21.musicplayer_*.ipa
make clean package 2>&1 | { grep -E 'error|warning: [^b]' | grep -v 'building for iOS, but' || true; }
version=$(sed -n 's/^Version: //p' control)
grep -q "<string>$version</string>" Resources/Info.plist || { echo "control and Info.plist have different versions"; exit 1; }
ls -la "packages/io.github.hery21.musicplayer_$version.ipa"
