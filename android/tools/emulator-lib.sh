# What the tests in the emulator share: see emulator-test.sh and emulator-sound-test.sh.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
app=io.github.hery21.deck out=build/screens
mkdir -p $out
problems=0
check() { if eval "$2"; then echo "PASSED: $1"; else echo "FAILED: $1"; problems=1; fi; }
shoot() { adb exec-out screencap -p > "$out/$1.png"; }
place_of() { # the middle of what shows this text, or is called so
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    local bounds
    bounds=$(adb shell cat /sdcard/ui.xml | tr '>' '\n' | grep -E "(text|content-desc)=\"$1\"" | ${PICK:-head} -1 | grep -oE 'bounds="[^"]*"' | grep -oE '[0-9]+' | tr '\n' ' ')
    [ -n "$bounds" ] || { echo "Not on the screen: $1" >&2; return 1; }
    set -- $bounds
    echo "$((($1 + $3) / 2)) $((($2 + $4) / 2))"
}
# PICK=tail before it takes the last one of that name.
tap() { local place; place=$(place_of "$1") || return 1; adb shell input tap $place; sleep 1; }
hold() { local place; place=$(place_of "$1") || return 1; adb shell input swipe $place $place 900; sleep 1; }
shows() { place_of "$1" >/dev/null; }
session() { adb shell dumpsys media_session | grep -A40 "$app"; }
plays() { for _ in $(seq 20); do session | grep -qE 'state=(PLAYING|3)' && session | grep -q "description=$1" && return 0; sleep 1; done; return 1; }

python3 - <<'P'
import math, struct, wave
for name, tone in (("Alpha", 440), ("Beta", 660), ("Gamma", 500), ("Delta", 550), ("Epsilon", 600), ("Zeta", 700), ("Eta", 750)):
    with wave.open(f"build/{name}.wav", "wb") as file:
        file.setparams((1, 2, 22050, 0, "NONE", ""))
        file.writeframes(b"".join(struct.pack("<h", int(6000 * math.sin(2 * math.pi * tone * i / 22050))) for i in range(22050 * 25)))
P
# A slow emulator's own home screen may stop answering. Its dialog would lie over the app.
adb shell settings put global hide_error_dialogs 1
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null
adb install -r app/build/outputs/apk/release/app-release.apk || exit 1
adb push build/Alpha.wav build/Beta.wav /sdcard/Music/ >/dev/null
finish() {
    adb logcat -d -b crash > $out/crash.txt
    adb logcat -d -s Deck:V > $out/log.txt
    check "nothing crashed" "! grep -q $app $out/crash.txt"
    head -30 $out/crash.txt
    exit $problems
}
