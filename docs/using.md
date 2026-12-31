# Install, use and test

**State: built. Not yet seen on the phone.**

| Proven where | What |
|---|---|
| Tests on Linux | The core: queue, library, sorting, lyrics, pages of YouTube Music, writing saved songs |
| Real replies, from the cloud | Search, albums, artists, charts and radio are read correctly |
| Apple's simulator (a newer iOS, not 12) | All screens in every look; playing files and an HLS stream made like YouTube's, moving within them, saving, skipping what is missing |
| **Nowhere yet** | Installing on iOS 12; the Music app's songs; **any sound from YouTube**; lyrics from LRCLib; lock screen, calls, headphones; touching the wheel; speed on the A7 |

## Install, from the Ubuntu PC

xtool must be logged in with your Apple ID, as for Vidya. Connect only the iPhone 5s, unlock it, and trust the PC.

```bash
xtool install --udid "$(idevice_id -l)" io.github.hery21.musicplayer_0.9.2.ipa
```

This is only for one connected device: with an iPad or a second iPhone plugged in, name the one you mean. `idevice_id -l` lists the IDs, and
`ideviceinfo -u <ID> -k ProductType` says which is which: iPhone6,1 or 6,2 is the 5s, iPhone14,3 the 13 Pro Max.

**xtool must be 1.27.0 or later** ([releases](https://github.com/xtool-org/xtool/releases)). 1.26.0 needs a helper server, ani.sidestore.io, which
was down on 2026-12-29: "Connection reset by peer" or "HTTP 502" at Provisioning. After updating, sign in again with `xtool auth login`.

Then on the phone: Settings, General, Device Management (or Profiles), your Apple ID, Trust.

### Other iPhones

The same file runs on 64-bit iPhones with iOS 12 or later, and fits larger screens. For another iPhone, connect only that one and run the
same command. From iOS 16 on, first turn on Developer Mode: Settings, Privacy & Security, Developer Mode. It appears there after the first
try to install. Each phone has its own 7 days, songs and playlists.

A free Apple ID lets the app open for 7 days. Install the same file again before then, **without deleting the app**: lists and saved
songs should stay. The date is in the app under Settings.

If the phone says "This accessory may not be supported", or `idevice_id -l` does not list it although `lsusb` does: turn the plug over, clean
the port, restart the phone, and plug it in again, unlocked. After one failed try the PC does not ask again until then.

To build it yourself: `install-sdk iPhoneOS12.4` once (in `~/theos/bin`), then `THEOS=~/theos make clean package`.

## Use

- Your songs come from the Music app. Sound files can also be opened with this app, or copied over USB.
- Hold a song for more: play it next, add it to a playlist, save it.
- Search finds songs on the phone and on YouTube Music. A tick means it is on the phone.
- Paste a YouTube link into Search to open it.
- Settings changes between Tape, Wheel and Classic, and between dark and light.
- Wheel: turn to move, the middle chooses, holding it shows more, Menu goes back and on a tab's first page to the next tab.
  Holding play shows the song. While a song plays, turning changes the volume, and the middle shows the lyrics.

## Test on the phone

☐ not yet seen, ✓ seen working (with date), ✗ seen failing.

**First, the questions that can sink the project**

- ☐ It installs and opens. 5s (iOS 12.5.8): ✓ 2026-12-29, reads 227 songs of the Music app.
  13 Pro Max (iOS 27.2.1): installed the same day with xtool 1.27.0, not yet seen opening
- ✓ Installed again over an earlier version: its files stay (5s, 2026-12-29)
- ☐ Songs shows your music, and a song plays
- ☐ On the home Wi-Fi: search, tap a song, lock the phone, and leave it for five songs. 5s, 2026-12-29 (from its report): three songs played to
  the end, others were refused by the robot check or lost the network

Then Settings, App opens until, Send the report. It says how each song played. Read it before passing it on.

| In the report | Means |
|---|---|
| played to the end … (sound only, …, in the background) | What we want |
| played to the end … (with picture, …) | Sound alone did not open. It works, but uses more data |
| LOGIN_REQUIRED … | YouTube's bot check. Try once more another day |
| stood still / getting a new address | The stream broke off |

**The player**

- ☐ Lock screen: title, cover, pause, next, previous, and moving within the song
- ☐ Headphone button; pulling the headphones out pauses; a call pauses and then goes on
- ☐ Shuffle, repeat all, repeat one; Up next, and moving songs in it
- ☐ Closing and opening the app brings the song back, paused
- ☐ After the last song more follow: similar ones after a song from YouTube, otherwise any from the phone
- ☐ Sleep timer
- ☐ Crossfade (Settings): the next song begins softly while the last one ends, also with the phone locked, without a gap or crackling
- ☐ Playing a single song from Search with the player open does not close the app (it crashed from 0.6.0 to 0.8.1)

**Offline**

- ☐ Save a song and an album; both play in flight mode, and moving within a song lands in the right place
- ☐ Songs stay after installing the app again

**Looks**

- ☐ Tape: a song with a cover shows it, one without shows the cassette; the next songs are below, and tapping one plays it;
  "Up next" glides the list open and shut
- ☐ Tape: the reels turn without stutter and fill as the song goes on; keys go down
- ☐ Wheel: turning is precise when slow and quick when fast; pressing a key does not turn; usable with one thumb
- ☐ Classic: the menu, going back with MENU, and the cover moving beside the menu
- ☐ Cover Flow (Classic: in the menu; Tape and Wheel: Songs) moves smoothly with a finger and with the wheel
- ☐ Changing the look while a song plays does not interrupt it
- ☐ Now playing says the quality of a song: lossless, or its format and bitrate
- ☐ Lyrics follow the song; tapping a line goes there
- ☐ Equalizer: a preset and the faders are heard at once in a song on the phone, without crackling
- ☐ iPhone 7 Plus and 13 Pro Max: the app fills the screen, with nothing under the notch or the line at the bottom
- ☐ Long lists scroll smoothly; the letters at the side work

**At the end**

- ☐ An hour of use without a crash or getting slower

The log over USB: `idevicesyslog -m 'MT '`
