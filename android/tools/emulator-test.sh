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
# Android takes the folder's name for the album of a file that names none.
for pair in "Gamma Coastline" "Delta Moss" "Epsilon Late_Trains" "Zeta Dial_Tone" "Eta Glass"; do
    set -- $pair
    adb shell mkdir -p "/sdcard/Music/$2" && adb push "build/$1.wav" "/sdcard/Music/$2/" >/dev/null
done
adb shell content call --uri content://media --method scan_volume --arg external_primary >/dev/null
adb logcat -c
adb shell am start -W -n $app/deck.app.MainActivity >/dev/null
sleep 5; shoot 1-permission
adb shell pm grant $app android.permission.READ_MEDIA_AUDIO
adb shell am force-stop $app
adb shell am start -W -n $app/deck.app.MainActivity >/dev/null
sleep 5; shoot 2-songs
check "it opens and lists the songs on the phone" "shows Alpha"
check "a tapped song plays" "tap Alpha && plays Alpha"
sleep 2; shoot 3-playing
adb shell input keyevent KEYCODE_SLEEP
sleep 22
check "the next song follows with the screen off" "plays Beta"
adb shell input keyevent KEYCODE_WAKEUP; adb shell wm dismiss-keyguard; sleep 2
adb shell input keyevent KEYCODE_MEDIA_PAUSE; sleep 2
check "the headphone button pauses it" "session | grep -qE 'state=(PAUSED|2)'"
check "Up next opens" "tap 'Up next'"
shoot 4-up-next
tap 'Up next'
check "the lyrics open" "tap Lyrics"
sleep 4; shoot 5-lyrics
tap 'Close lyrics'
check "the player closes" "tap Close"
shoot 6-songs-with-player
check "a playlist can be made" "tap Playlists && tap 'New playlist' && adb shell input text Rain && sleep 1 && tap OK && shows Rain"
check "a song that was heard is listed" "shows 'Recently played'"
shoot 7-playlists
check "holding a song offers what it can do" "tap Songs && hold Alpha && shows 'Add to a playlist'"
shoot 8-options
check "it can be added to the playlist" "tap 'Add to a playlist' && tap Rain && tap Playlists && tap Rain && shows Alpha"
shoot 9-playlist
tap Back
check "Search opens" "tap Search"
shoot 10-search
check "the colours can be changed" "tap Settings && tap Light"
shoot 11-settings-light
tap Songs; shoot 12-songs-light
check "Cover Flow opens" "tap 'Cover Flow' && adb shell input swipe 800 1000 300 1000 200 && sleep 1"
shoot 13-tape-covers
check "Classic can be chosen, and has its menu" "tap Settings && tap Dark && tap Classic && tap Menu && shows 'Shuffle Songs'"
shoot 14-classic-menu
turn() { adb shell input swipe $(place_of Next) $(place_of 'Play or pause') 600; sleep 1; }
turn; shoot 15-classic-turned
check "the wheel moved the choice, and the middle opens it" "tap Choose && ! shows 'Shuffle Songs'"
shoot 16-classic-opened
tap Menu
check "Cover Flow opens in Classic" "tap 'Cover Flow'"
turn; shoot 17-classic-covers
check "the middle opens the album" "tap Choose && ! shows 'Cover Flow'"
shoot 18-classic-album
tap Menu; tap Menu
check "a song plays in Classic" "tap Songs && tap Alpha && plays Alpha"
sleep 1; shoot 19-classic-playing
turn; shoot 20-classic-volume
sleep 3; tap Choose; sleep 3; shoot 21-classic-lyrics
tap Menu; tap Menu; hold Alpha; shoot 22-classic-options
tap Menu; tap Menu
check "Wheel can be chosen" "tap Settings && tap Player && tap Wheel && shows Menu"
shoot 23-wheel-settings
tap Songs; PICK=tail tap Songs; shoot 24-wheel-songs
tap 'Cover Flow'; shoot 25-wheel-covers
PICK=tail tap Songs; tap Alpha; sleep 1; shoot 26-wheel-playing
adb shell cmd uimode night no >/dev/null
adb logcat -d -b crash > $out/crash.txt
adb logcat -d -s Deck:V > $out/log.txt
check "nothing crashed" "! grep -q $app $out/crash.txt"
head -30 $out/crash.txt
exit $problems
