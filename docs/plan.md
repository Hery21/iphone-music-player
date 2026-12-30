# Plan

**Goal:** a good-looking music player for the user's iPhone 5s (iOS 12), and also their 7 Plus and 13 Pro Max, that plays music stored on the phone and YouTube Music.

**Status (2026-12-24): milestones M1 to M6 are built, before M0 could be tried on the phone, because the user has no laptop at
hand.** The core is tested on Linux, the screens were seen in Apple's simulator. Nothing was seen on the phone. Next: the
checklist in [using.md](using.md), beginning with M0. Background: [research.md](research.md).

`[ ]` to do, `[x]` done. **(phone)** needs the iPhone. "Built and tested" and "seen working on the phone" are never mixed up.

## Decisions (2026-12-24)

| Question | Answer | What follows |
|---|---|---|
| The phone | iOS 12.5.8, not jailbroken | Installed with a free Apple ID, renewed within every 7 days. **An expired app does not open, not even offline**; renewing it in place should keep its songs (checked in M0) |
| Offline | Own files **and** songs saved from YouTube | M1 and M5 are both in |
| Present player | Apple's own Music app | Read its library where it is, so nothing has to be copied |
| Google account | None | Public and unlisted playlists open from a link; private ones and Liked songs do not |

Using YouTube this way is against its terms, and saving songs more clearly so. It may also be against copyright law, depending
on the country. It is for personal use, and no songs go into this public repository.

The songs in the Music app are the user's own, so they should have no copy protection.

### Staying installed

1. **Free Apple ID, renewed weekly over USB** from the Ubuntu PC with xtool, which Vidya's iPhone build already uses.
   Whether it works on iOS 12 is not known; M0 finds out. Sideloadly on Windows is the second try.
2. **Paid Apple developer account:** renewed once a year, for 99 US dollars.
3. **Jailbreak with AppSync:** no expiry, but more risk. Only if the user wants it.

Start with 1. Decide about 2 and 3 only when renewing becomes a nuisance.

## Design

- **Objective-C, UIKit, Theos on Ubuntu**, no dependencies: `TARGET := iphone:clang:12.4:12.0`, `ARCHS := arm64`. OldTube's
  code moves over, and Vidya already has an arm64 iPhone build with Theos. FilmCam's route (Swift on GitHub's
  Macs) had not been compiled yet according to its README, and each try takes minutes.
- **`Sources/Core`**: Foundation only, tested on Linux. **`Sources/App`**: thin, checked on the phone.
- **One queue, two kinds of song.** Screens and the queue do not know where a song comes from:

```
Song (id, title, artist, album, length, artwork)
  -> SongSource   1. a file on the phone   2. HLS from YouTube
  -> Player       one AVPlayer: queue, shuffle, repeat, lock screen, calls, headphones
```

- **Own files** are first of all those in the Music app: `MPMediaQuery` lists them after the user allows it, and `AVPlayer`
  plays them from where they are. Songs without a file address (protected, or only in the cloud) are shown greyed out.
  More files come in over USB, from the Files app or by "Open in".
- **YouTube sound** is audio-only HLS (AAC, about 130 kbps, 1 MB a minute) given to `AVPlayer`. Not the direct files,
  which stopped after about 1 MB in OldTube's test at home.
- **Songs saved from YouTube**: fetch the HLS segments, remove their ID3 headers, and write one plain `.m4a`. The writer is
  a small piece of core code, tested on Linux.
- **Library**: one JSON file with an atomic write, as in OldTube. No database unless a real library proves too slow.

## Screens

Portrait, 320 x 568 points, main controls within reach of a thumb.

1. **Songs**, the first screen, and 2. **Playlists**: the user picks music by song or by playlist. Albums and artists are
   filters of Songs
3. **Search**: YouTube Music and the phone together; empty, it shows charts and moods
4. **Now playing**: seek bar, queue, lyrics. A small player stays at the bottom of the other screens

Navigation has icons with words. Dark and light, chosen in the app, as iOS 12 has no dark mode. The user misses exactly
these in Apple's Music app: dark mode, icons and lyrics.

### The looks

The user chose a retro device, and of three concepts **both Tape and Wheel** (2026-12-24; Disc is dropped). Settings changes
between them, and between dark and light, at once and without interrupting the song.

| | Tape | Wheel |
|---|---|---|
| Like | A cassette deck | A click-wheel player |
| Playlists | Tape spines with handwritten labels | A list with covers |
| Now playing | The album's cover, or a cassette whose reels follow the song if there is none; the next songs below (asked for by the user after trying it on the phone, 2026-12-29) | Cover, title and seek bar above the wheel |
| Lyrics | Lined paper | The player's screen |
| Input | Touch | The wheel moves the selection, the centre picks, Menu goes back; touching the list works too |
| Fonts | Barlow Condensed, Patrick Hand | Archivo |

**Classic** was added on 2026-12-25, after a picture the user sent of the app iRetro: a graphite body with a black wheel, or a
white one, a blue selection, and a menu instead of tabs, with a slowly moving cover beside it. It shares the wheel, rows and
screens with Wheel. Everything is drawn by us; nothing of iRetro's or Apple's is in it.

How it stays one app:

- **Shared:** player, queue, library, search, lyrics, and what each screen lists and does (`PLPage`: a title, rows, and an
  action for each). No look decides anything about music.
- **Per look:** one root view controller that draws a page, now playing and lyrics. Changing the look replaces only that,
  and opens the page that was open.
- A feature is done when it works in both. New pages need no code in the looks unless they need a new kind of row.
- Drawn by code with Core Graphics and layers, in a palette for dark and one for light; no pictures. The fonts are under
  the SIL Open Font License and come with their licence files.

## Milestones

### M0: Questions that can sink the project

- [ ] **(phone)** Install an empty arm64 app, with a free Apple ID; then renew it in place and check that its files are still there
- [ ] **(phone)** Play five YouTube songs in full, through HLS, on the home Wi-Fi, with the screen locked
- [ ] **(phone)** List the songs of the Music app, count the ones that can be played, and play one
- [x] Move over the parts of OldTube's core that music needs, with their tests
- [x] A test app for the three phone tasks above

**Done when** all of it works. If only YouTube fails, the app goes on as an offline player.

### M1: Offline player

- [x] Core: queue with shuffle and repeat
- [x] Core: read lyrics with times, and ask LRCLib for them (its replies are tested with made-up data only)
- [x] Core: library file; sorting
- [x] App: the Music app's songs, albums, artists and playlists; now playing
- [x] App: import other files, with their tags
- [x] Lyrics: those stored in the file, else from LRCLib, kept for offline use
- [x] App: background, lock screen, headphone buttons, calls, unplugging; the day the app expires
- [ ] **(phone)** An hour in flight mode

**Done when** it can replace the Music app for your own songs. Its look is still plain.

### M2: The look

- [x] Three concepts as pictures at the phone's real size
- [x] You choose: Tape and Wheel
- [x] Search, open playlist and settings drawn for both
- [x] `PLPage`, and the change between looks while a song plays
- [x] Tape: all screens, dark and light
- [x] Wheel: all screens, dark and light; the wheel with acceleration for long lists
- [x] Classic: all screens, dark and light
- [x] App icon
- [ ] **(phone)** Reels and wheel move smoothly on the A7; the wheel is comfortable with one thumb

### M3: YouTube Music

- [x] Core: parse search, albums, artists, playlists and radio (hand-written test data, and tried on real replies)
- [x] App: search, album, artist and playlist screens; playlist from a link
- [x] App: get the next song ready early; new address at most twice; then skip, with the reason
- [x] App: radio when the queue ends; even loudness

**Done when** you search a song, tap it, lock the phone, and music goes on for an hour.

### M4: Playlists of your own

- [x] Make, reorder and delete playlists that mix both kinds; favourites; recently played

### M5: Songs saved from YouTube

- [x] Core: segments to `.m4a`, checked with `ffmpeg`: the sound comes out identical
- [x] App: save a song, album or playlist; progress; space used; delete. One download at a time
- [ ] **(phone)** A saved album plays in flight mode, and seeking lands in the right place

### M6: Comfort

- [x] Sleep timer
- [x] Equalizer: five bands and presets, for songs on the phone. iOS gives no access to the sound of a stream; playing streams
      through it would mean fetching each song whole before it starts
- [x] Larger iPhones: 7 Plus and 13 Pro Max, with the notch
- [x] Crossfade of 4 or 8 seconds, on from the start; songs of one album in its order are left alone (asked for on 2026-12-30)
- [x] Cover Flow: the albums as a row of covers, in all looks. Wheel and Classic turn through it with the wheel
- [x] Covers beside the songs in Wheel and Classic too
- [x] After YouTube's robot check, no song is asked for in 10 minutes, and songs on the phone go on
- [x] The quality of the song on Now playing, such as "Lossless 16-bit/44.1 kHz" or "AAC 256 kbps"

**Not planned:** Google sign-in, video, Opus, casting, podcasts, App Store.

## Risks

| Risk | Handling |
|---|---|
| YouTube refuses songs, as it did at times on the iPad | Your own and saved songs always play. Client names sit in a replaceable file |
| The app expires every 7 days | See "Staying installed". The app shows the days left. Apple's Music app stays as the spare |
| HLS sound alone behaves differently on iOS 12 | M0 tests it before any screen is built |
| YouTube Music changes its pages | Parsers look for items anywhere in a reply, as in OldTube |
| Two looks are twice the screens to build and test | Pages are shared, looks only draw. Tape is finished first, then Wheel |
| 1 GB of memory, a slow A7 | Artwork scaled down off the main thread, small caches |
