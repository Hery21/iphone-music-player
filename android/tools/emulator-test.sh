#!/usr/bin/env bash
# Runs on GitHub's machine with an emulator (see .github/workflows/android.yml): installs the release build, goes through its screens
# in all looks, and takes pictures.
. "$(dirname "$0")/emulator-lib.sh"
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
check "Classic says the battery and signal itself" "adb shell cat /sdcard/ui.xml | grep -q 'content-desc=\"Battery ' && adb shell cat /sdcard/ui.xml | grep -q 'content-desc=\"Signal '"
bar() { adb shell dumpsys window | grep -iE 'statusBars.*(mVisible|visible)=true' | head -1 | grep -q .; }
bar && echo "Android says its bar is there" || echo "Android says its bar is hidden"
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
bar && echo "Android says its bar is there" || echo "Android says its bar is hidden"
tap Songs; PICK=tail tap Songs; shoot 24-wheel-songs
tap 'Cover Flow'; shoot 25-wheel-covers
PICK=tail tap Songs; tap Alpha; sleep 1; shoot 26-wheel-playing
adb shell cmd uimode night no >/dev/null
finish
