# Deck

A music player for iPhones from the 5s (iOS 12) on, in three looks: a cassette deck, a click-wheel player, and a classic
small player with a menu. A version for Android has begun.

## Download

| | File | Needs |
|---|---|---|
| **iPhone** | [Deck-iPhone.ipa](https://github.com/Hery21/iphone-music-player/releases/latest/download/Deck-iPhone.ipa) | iOS 12 or newer, iPhone 5s or newer |
| **Android** (early test version) | [Deck-Android.apk](https://github.com/Hery21/iphone-music-player/releases/latest/download/Deck-Android.apk) | Android 12 or newer |

All versions, with what changed: [Releases](https://github.com/Hery21/iphone-music-player/releases).

- **iPhone:** the file is not signed, so tapping it on the phone does not install it. Install it from a computer with your own Apple ID, for example
  with [xtool](https://github.com/xtool-org/xtool) (`xtool install Deck-iPhone.ipa`) or Sideloadly. With a free Apple ID it opens for 7 days; then install it
  again without deleting it. [More about this](docs/using.md).
- **Android:** open the file on the phone and allow installing from this source. It is signed with a temporary key, so a later version may ask you to
  uninstall this one first. So far it has only a plain list of songs, search and playback. [Its plan](docs/android.md).

## What it does

- Your own songs from the Music app and from files, and YouTube Music without signing in
- Songs from YouTube Music can be saved to play offline
- Playlists that mix both, favourites, lyrics that follow the song, an equalizer, a sleep timer
- Dark and light

**Status:** a hobby project. The iPhone app runs on an iPhone 5s and is still being tested there; the newest version was only seen in Apple's simulator. The Android
app was only tried in an emulator. This list is the iPhone's.

It uses YouTube's private API without permission, which is against YouTube's terms of service, and it can stop working at any
time. For personal use.

- [Install, use and test](docs/using.md)
- [Plan](docs/plan.md)
- [Research: how OldTube and ytm-rs do it](docs/research.md)

Fonts: [Archivo](https://github.com/Omnibus-Type/Archivo), [Barlow](https://github.com/jpt/barlow) and
[Patrick Hand](https://fonts.google.com/specimen/Patrick+Hand), under the SIL Open Font License 1.1. Lyrics from
[LRCLIB](https://lrclib.net).
