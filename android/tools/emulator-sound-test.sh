#!/usr/bin/env bash
# The second test in the emulator: updating from the old key to the new one, streaming, saving, offline, crossfade, equalizer, sleep timer
# and going on after a restart. YouTube refuses GitHub's machines, so a server made here stands for it: the app must be built with
# -PdeckStandIn=http://10.0.2.2:8765.
. "$(dirname "$0")/emulator-lib.sh"
python3 tools/make-stand-in.py build/stand-in
python3 -m http.server 8765 --bind 127.0.0.1 --directory build/stand-in >/dev/null 2>&1 & server=$!
log() { adb logcat -d -s Deck:V | tr -d '\r'; }
waits() { for _ in $(seq "$2"); do log | grep -q "$1" && return 0; sleep 1; done; return 1; }
appears() { for _ in $(seq "$2"); do shows "$1" 2>/dev/null && return 0; done; return 1; }

adb shell pm grant $app android.permission.READ_MEDIA_AUDIO
adb shell pm grant $app android.permission.POST_NOTIFICATIONS
adb shell am start -W -n $app/deck.app.MainActivity >/dev/null; sleep 3

# The change of the key, rehearsed with keys made for this run: the real one is not here.
tap Playlists; tap 'New playlist'; adb shell input text Kept; sleep 1; tap OK
keys=build/keys; rm -rf $keys; mkdir -p $keys
printf 'DECK_KEY_STORE_PASSWORD=rehearsal\n' > $keys/deck-signing.properties
keytool -genkeypair -keystore $keys/deck-signing.keystore -storetype PKCS12 -alias deck -keyalg RSA -keysize 2048 -validity 100 -dname CN=Test -storepass rehearsal >/dev/null 2>&1
signer=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)/apksigner
# Gradle puts it into one of these.
old=$(ls ~/.android/debug.keystore ~/.config/.android/debug.keystore 2>/dev/null | head -1)
$signer rotate --out $keys/lineage --old-signer --ks "$old" --ks-pass pass:android --new-signer --ks $keys/deck-signing.keystore --ks-pass pass:rehearsal
DECK_KEY_DIR=$keys DECK_LINEAGE=$keys/lineage tools/sign.sh app/build/outputs/apk/release/app-release.apk build/signed.apk
check "a version with the new key installs as an update" "adb install -r build/signed.apk"
adb shell am start -W -n $app/deck.app.MainActivity >/dev/null; sleep 3
check "and what the user keeps is still there" "tap Playlists && shows Kept"

tap Search; tap 'Song, artist or YouTube link'; adb shell input text test; adb shell input keyevent KEYCODE_ENTER
check "YouTube's songs are found" "appears 'Stream Two' 5"
shoot s1-found
check "a song is saved" "tap 'Save to this phone' && waits 'Saved .Stream One.' 20 && appears 'On this phone' 5"
shoot s2-saved
check "a stream plays" "tap 'Stream Two' && plays 'Stream Two'"
sleep 2; shoot s3-stream
check "the keyboard is gone" "! adb shell dumpsys input_method | grep -q 'mInputShown=true'"
tap Close
check "one song fades into the next, which plays on" "tap 'Stream One' && plays 'Stream One' && waits 'Fading for' 25 && plays 'Stream Two'"
shoot s4-after-fade
check "more songs follow the last one again" "shows 'Stream One'"
tap Close; tap Settings; shoot s5-settings
check "the equalizer can be set while a song plays" "tap Equalizer && tap 'More bass' && shows On && session | grep -qE 'state=(PLAYING|3)'"
shoot s6-equalizer
tap Back; tap 'Songs from YouTube'; shoot s7-saved-page; tap Back
kill $server
check "the saved song plays without the internet" "tap Playlists && tap 'Saved from YouTube' && tap 'Stream One' && plays 'Stream One'"
shoot s8-offline
tap Close; tap Settings
check "the sleep timer stops after the song" "tap 'Sleep timer' && tap 'After this song' && sleep 21 && ! session | grep -qE 'state=(PLAYING|3)'"
adb shell am force-stop $app; adb shell am start -W -n $app/deck.app.MainActivity >/dev/null; sleep 3
check "the songs are still there after a restart, silent" "shows Play && ! session | grep -qE 'state=(PLAYING|3)'"
shoot s9-restarted
finish
