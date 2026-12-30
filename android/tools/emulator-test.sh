#!/usr/bin/env bash
# Runs on GitHub's machine with an emulator (see .github/workflows/android.yml): installs the release build, opens it, plays two
# short sounds made here, one after the other and with the screen off, and takes pictures. YouTube is not asked: it refuses GitHub's machines.
set -uo pipefail
cd "$(dirname "$0")/.."
app=io.github.hery21.deck out=build/screens
mkdir -p $out
problems=0
check() { if eval "$2"; then echo "PASSED: $1"; else echo "FAILED: $1"; problems=1; fi; }
shoot() { adb exec-out screencap -p > "$out/$1.png"; }
tap() { # by the text on the screen
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    local place
    place=$(adb shell cat /sdcard/ui.xml | grep -oE "text=\"$1\"[^>]*bounds=\"[^\"]*\"" | head -1 | grep -oE '\[[0-9]+,[0-9]+\]' | tr -d '[]' | tr ',\n' '  ')
    [ -n "$place" ] || { echo "Not on the screen: $1"; return 1; }
    set -- $place
    adb shell input tap $((($1 + $3) / 2)) $((($2 + $4) / 2))
}
session() { adb shell dumpsys media_session | grep -A40 "$app"; }
plays() { for _ in $(seq 20); do session | grep -qE 'state=(PLAYING|3)' && session | grep -q "description=$1" && return 0; sleep 1; done; return 1; }

python3 - <<'P'
import math, struct, wave
for name, tone in (("Alpha", 440), ("Beta", 660)):
    with wave.open(f"build/{name}.wav", "wb") as file:
        file.setparams((1, 2, 22050, 0, "NONE", ""))
        file.writeframes(b"".join(struct.pack("<h", int(6000 * math.sin(2 * math.pi * tone * i / 22050))) for i in range(22050 * 25)))
P
adb install -r app/build/outputs/apk/release/app-release.apk || exit 1
adb push build/Alpha.wav build/Beta.wav /sdcard/Music/ >/dev/null
adb shell content call --uri content://media --method scan_volume --arg external_primary >/dev/null
adb logcat -c
adb shell am start -W -n $app/deck.app.MainActivity >/dev/null
sleep 5; shoot 1-permission
adb shell pm grant $app android.permission.READ_MEDIA_AUDIO
adb shell am force-stop $app
adb shell am start -W -n $app/deck.app.MainActivity >/dev/null
sleep 5; shoot 2-songs
check "it opens and lists the songs on the phone" "tap Alpha"
check "a song plays" "plays Alpha"
shoot 3-playing
adb shell input keyevent KEYCODE_SLEEP
sleep 22
check "the next song follows with the screen off" "plays Beta"
adb shell input keyevent KEYCODE_WAKEUP; adb shell wm dismiss-keyguard; sleep 2
adb shell input keyevent KEYCODE_MEDIA_PAUSE; sleep 2
check "the headphone button pauses it" "session | grep -qE 'state=(PAUSED|2)'"
check "Search opens" "tap Search"
sleep 1; shoot 4-search
adb logcat -d -b crash > $out/crash.txt
adb logcat -d -s Deck:V > $out/log.txt
check "nothing crashed" "! grep -q $app $out/crash.txt"
head -30 $out/crash.txt
exit $problems
