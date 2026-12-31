# Deck for Android

**Goal:** Deck on the user's Samsung Galaxy A55 (asked for on 2026-12-30): the same three looks, own songs and YouTube Music, offline too.

`[ ]` to do, `[x]` done. **(phone)** needs the A55. The words "built and tested" and "seen working on the phone" are kept apart, as for the iPhone.

## Decisions

| Question | Answer | Why |
|---|---|---|
| Where | `android/` in this repository | Plans, rules and looks are shared. The iPhone app is not touched |
| Language | Kotlin. The Objective-C cannot run on Android, so its logic is written anew with the same tests | The normal way on Android, with the best tools |
| Screens | Jetpack Compose, drawn by code like the iPhone's | All three looks are drawings, which Compose does well |
| Sound | Media3 (ExoPlayer and its media session) | Plays HLS and files, goes on in the background, and gives the lock screen, headphones and calls |
| Own songs | MediaStore, the phone's own list of music files | Nothing has to be copied |
| YouTube | The same requests as on the iPhone, signed out. Asked once; no PoToken, cookies or other clients | The project's rule |
| Phones | Android 12 and newer (API 31) | The A55 came with 14. Older ones would only cost work |

Better than on the iPhone: no renewing every 7 days, and the equalizer can work for streams too, because the app gets at their sound.

Harder: Samsung may stop apps in the background to save power; every update must be signed with the same key, which must never
get into this public repository; and songs that Apple's Music app holds are not on this phone.

## Parts

- `android/core`: what the app decides. Plain Kotlin without Android, tested in seconds: `cd android && gradle :core:test`.
  YouTube's requests and replies are a second copy of `Sources/Core/YT*.m`: **a change to one belongs in both**.
- `android/app`: thin: screens, player, storage.

## Building and installing

`cd android && gradle :app:assembleRelease` makes `app/build/outputs/apk/release/app-release.apk`. It needs JDK 17 or newer and the Android SDK (`ANDROID_HOME`, API 36).
It runs on any processor. GitHub opens and plays every pushed version in an emulator (`tools/emulator-test.sh`).

- Over USB: `adb install -r app-release.apk`. Without a cable: copy the file to the phone and tap it.
- **The key:** without one of your own the build uses the computer's debug key, which is only for trying it out. Android refuses an update signed with another key, and
  uninstalling loses the app's data. So before saved songs matter (A3), make one key outside the repository, keep it in two places, and put `DECK_KEY_FILE`,
  `DECK_KEY_STORE_PASSWORD`, `DECK_KEY_ALIAS` and `DECK_KEY_PASSWORD` into `~/.gradle/gradle.properties`. Raise `versionCode` with every version.
- If it closes by itself: `adb logcat -d -b crash`. The app's own lines: `adb logcat -d -s Deck`.

## Milestones

- [x] **A0 core:** queue, sorting, lyrics, YouTube's requests and replies, fades, wheel and cover motion (with tests)
- [ ] **A1 it plays** (built, 0.1.0)**:** own songs in a list, a player with lock screen controls, and one YouTube song from Search.
  **(phone)** Installed on the A55; five YouTube songs on the home Wi-Fi with the screen locked
- [x] **A2 Tape** (built, 0.2.0): songs, albums, artists, playlists, favourites, search, settings, now playing with the next songs, lyrics. More songs
  follow the last one. Not ported: the letters at the side, a sleep timer (A4), keeping the list when Android closes the app. **(phone)** not yet seen on the A55
- [ ] **A3 offline:** songs saved from YouTube
- [ ] **A4 comfort:** crossfade, equalizer, sleep timer, similar songs
- [x] **A5 Wheel, Classic and Cover Flow** (built, 0.3.0; done before A3 because the user missed the iPod look). **(phone)** the feel of the wheel, and Cover Flow's smoothness
