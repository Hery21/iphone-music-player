# Plan

**Goal:** a good-looking music player for one iPhone 5s (iOS 12), that plays music stored on the phone and YouTube Music.

**Status (2026-12-24): a proposal. Nothing is built.** Background: [research.md](research.md).

`[ ]` to do, `[x]` done. **(phone)** needs the iPhone. "Built and tested" and "seen working on the phone" are never mixed up.

## Decisions for the user

| # | Question | Suggested |
|---|---|---|
| 1 | Is the 5s jailbroken, or may it be? | Decides how we install. A free Apple ID works for 7 days at a time, and **an expired app does not open, not even offline**. With a jailbreak and AppSync it stays |
| 2 | What does "offline" cover: your own files, songs saved from YouTube, or both? | Own files first (M1). Saving from YouTube is its own milestone (M5), so it can be left out |
| 3 | Which player do you use now, and where are its songs? | Decides how songs get in |
| 4 | Is it fine without a Google account? | Yes. Public and unlisted playlists open from a link; private ones and Liked songs do not |

On question 2: using YouTube this way is against its terms, and saving songs more clearly so. It may also be against
copyright law, depending on the country. If built, it is for personal use, and no songs go into this public repository.

## Design

- **Objective-C, UIKit, Theos on Ubuntu**, no dependencies: `TARGET := iphone:clang:12.4:12.0`, `ARCHS := arm64`. OldTube's
  code moves over unchanged, and Vidya already has an arm64 iPhone build with Theos. FilmCam's route (Swift on GitHub's
  Macs) had not been compiled yet according to its README, and each try takes minutes.
- **`Sources/Core`**: Foundation only, tested on Linux. **`Sources/App`**: thin, checked on the phone.
- **One queue, two kinds of song.** Screens and the queue do not know where a song comes from:

```
Song (id, title, artist, album, length, artwork)
  -> SongSource   1. a file on the phone   2. HLS from YouTube
  -> Player       one AVPlayer: queue, shuffle, repeat, lock screen, calls, headphones
```

- **Own files** come in over USB, from the Files app or by "Open in". Songs synced with iTunes are read from the phone's
  music library where they have no copy protection.
- **YouTube sound** is audio-only HLS (AAC, about 130 kbps, 1 MB a minute) given to `AVPlayer`. Not the direct files,
  which stopped after about 1 MB in OldTube's test at home.
- **Songs saved from YouTube**: fetch the HLS segments, remove their ID3 headers, and write one plain `.m4a`. The writer is
  a small piece of core code, tested on Linux.
- **Library**: one JSON file with an atomic write, as in OldTube. No database unless a real library proves too slow.

## Screens

Portrait, 320 x 568 points, main controls within reach of a thumb.

1. **Library**: songs, albums, artists, playlists; "On this phone" filter
2. **Search**: YouTube Music and the phone together; empty, it shows charts and moods
3. **Now playing**: large artwork, seek bar, queue, lyrics. A small player stays at the bottom of the other screens

The look is a step of its own: three concepts, you choose, then it is built. No pixel art or rabbit; those are OldTube's.

## Milestones

### M0: Two questions that can sink the project

- [ ] **(phone)** Install an empty arm64 app and open it again after a week or a restart, by the route chosen in question 1
- [ ] **(phone)** Play five YouTube songs in full, through HLS, on the home Wi-Fi, with the screen locked
- [ ] Move over OldTube's core and its tests

**Done when** both work. If only the second fails, the app goes on as an offline player.

### M1: Offline player

- [ ] Core: queue with shuffle and repeat; library file; sorting; reading tags
- [ ] App: import files; read the iTunes library; plain lists; now playing
- [ ] App: background, lock screen, headphone buttons, calls, unplugging
- [ ] **(phone)** An hour in flight mode

**Done when** it replaces the old player for your own files. Its look is still plain.

### M2: The look

- [ ] Three concepts as pictures at the phone's real size; you choose
- [ ] Library, now playing, small player and icon in that look

### M3: YouTube Music

- [ ] Core: parse search, albums, artists, playlists and radio (hand-written test data only)
- [ ] App: search, album, artist and playlist screens; playlist from a link
- [ ] App: get the next song ready early; new address at most twice; then skip, with the reason
- [ ] App: radio when the queue ends; even loudness

**Done when** you search a song, tap it, lock the phone, and music goes on for an hour.

### M4: Playlists of your own

- [ ] Make, reorder and delete playlists that mix both kinds; favourites; recently played

### M5: Songs saved from YouTube (only if question 2 says so)

- [ ] Core: segments to `.m4a`, checked on Linux with `ffprobe`
- [ ] App: save a song, album or playlist; progress; space used; delete. One download at a time
- [ ] **(phone)** A saved album plays in flight mode, and seeking lands in the right place

### M6: Comfort

- [ ] Lyrics from LRCLib, kept for offline use; sleep timer; choice of accent colour

**Not planned:** Google sign-in, video, Opus, crossfade, equaliser, casting, podcasts, App Store.

## Risks

| Risk | Handling |
|---|---|
| YouTube refuses songs, as it did at times on the iPad | Your own and saved songs always play. Client names sit in a replaceable file |
| The app expires every 7 days without a jailbreak | Settle it in M0. The other way is a paid Apple developer account |
| Jailbreak support for 12.5.8: the sources found disagree | Check the jailbreak's own page first; try nothing on the phone before a backup |
| HLS sound alone behaves differently on iOS 12 | M0 tests it before any screen is built |
| YouTube Music changes its pages | Parsers look for items anywhere in a reply, as in OldTube |
| 1 GB of memory, a slow A7 | Artwork scaled down off the main thread, small caches |
