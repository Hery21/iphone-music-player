# Research: how OldTube and ytm-rs play music

Read on 2026-12-24 as source code: [yt-old-idevice](https://github.com/Hery21/yt-old-idevice) ("OldTube", `a988d16`) and
[ytm-rs](https://github.com/grapedjuice/ytm-rs) (now called Aeri, `ba82fbd`). Neither was built or run.

## In one picture

```
search, home, radio     youtubei/v1/{search,browse,next}   as client WEB_REMIX (YouTube Music's site)
        |  video ID
player                  youtubei/v1/player                 as client VISIONOS
        |  file addresses (AAC, Opus) + an HLS playlist, valid for about 6 hours
sound                   HLS -> AVPlayer on iOS             (ytm-rs: own buffer and decoder)
```

A song on YouTube Music is a YouTube video ID. So OldTube's player code already plays songs; what it lacks is the music
catalogue, a queue, and anything offline.

## Tested live, from the cloud, signed out

One small script against `youtubei.googleapis.com`, five songs. A home network can behave differently.

| Asked | Answer |
|---|---|
| Search, with and without the "songs" filter | Titles, artists, albums, lengths |
| Search for albums and playlists, then open one | 40 and 68 rows |
| Home, charts, search suggestions | Answered |
| Radio of a song (`next` with `RDAMVM<id>`) | A queue of 50 songs |
| Player as `VISIONOS`, 5 songs | 4 gave AAC and an HLS playlist; 1 was refused with `LOGIN_REQUIRED` |

**Not tested:** downloading any sound. The cloud cannot reach YouTube's media servers.

## ytm-rs

| Part | How it does it | For us |
|---|---|---|
| Catalogue (`ytmapi.rs`, `ytm.rs`) | `WEB_REMIX` requests; a separate parser for each kind of page | Same requests, our own parser |
| Sound (`innertube.rs`) | `VISIONOS`. Opus 251 first, else AAC 140, about 130 kbps | AAC only: AVPlayer cannot play Opus in WebM |
| Files cut off after 1 MiB (`hls.rs`) | On some networks YouTube refuses the rest of a file. HLS group 234, the same AAC in segments, still plays | **Go straight to HLS.** OldTube's notes report the same cut-off at the user's home |
| Order of places (`find_stream`) | Downloaded file, own sources, disk cache, YouTube | Same idea: phone first, then YouTube |
| Next song | Prefetched after the present one has loaded | Resolve the next song early |
| Failure | A new address at most twice, then the next source | New address at most twice, then skip and say why |
| Even loudness | `loudnessDb` from the player's reply | Turn loud songs down with `AVPlayer.volume`; it cannot raise quiet ones |
| Offline (`downloads.rs`, `m4a.rs`) | AAC saved without re-encoding, rebuilt as a plain `.m4a`, tagged; a JSON index from video ID to file | Same shape, simpler |
| Automatic cache (`audio_cache.rs`) | Songs that arrived whole are kept up to a size limit; the oldest played go first | Later, if wanted |
| Lyrics | LRCLib and others, stored for offline use | LRCLib only |
| Sign-in (`login.rs`, `jsc.rs`, `ytdlp.rs`) | Browser cookies, a JavaScript solver, yt-dlp | **Left out**, as in OldTube |

It is GPL-3.0: we learn from it and copy no code.

## OldTube

**Can move over** (our own code, plain Foundation, with tests): `YTInnerTube`, `YTJSON`, `YTPlayerInfo`, `YTVideoID`,
`YTTimeText`, the replaceable `clients.json`, and the test setup.

**A model to rewrite for sound only:** `YTStreamPlayback` (background sound, lock screen, calls, recovery),
`YTStreamLoader`, `YTLibrary`.

**Not needed:** the embedded player (YouTube does not allow it in the background, so it is no use for music), video
qualities, subtitles, SponsorBlock and the pixel-art look.

**Lessons that carry over**

- YouTube's refusals come and go. Ask once, then say so. No PoToken, cookies or switching of clients.
- Stream addresses contain the viewer's IP address: never log or commit them.
- OldTube 0.8.0, whose player we build on, had **not yet been seen working on the iPad**. Its notes say that 0.5.1, most
  likely with the same player, played videos.

## iPhone 5s against the iPad 3

| | iPad 3 | iPhone 5s | Means |
|---|---|---|---|
| CPU | armv7 | arm64 | Another build target |
| iOS | 9.3.6 | up to 12.5.8 | Newer AVPlayer; FLAC plays natively |
| Memory | 1 GB | 1 GB | Same care with images |
| Screen | 1024 x 768 pt | 320 x 568 pt | A new, one-handed layout |
| Not in iOS 12 | | | Dark mode, SF Symbols, SwiftUI: we bring our own colours and icons |
| Install | Jailbreak and AppSync | To be decided | See the plan, M0 |

Apple says iOS 12.5.8 is needed for iMessage, FaceTime and activation to
[keep working after January 2027](https://9to5mac.com/2026/01/26/apple-updates-ios-12-to-extend-imessage-and-facetime-support-on-older-devices/).
