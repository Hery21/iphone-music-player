# Install, use and test

**State: built. Not yet seen on the phone.**

| Proven where | What |
|---|---|
| Tests on Linux | The core: queue, library, sorting, lyrics, pages of YouTube Music, writing saved songs |
| Real replies, from the cloud | Search, albums, artists, charts and radio are read correctly |
| Apple's simulator (a newer iOS, not 12) | All screens in every look; playing files and an HLS stream made like YouTube's, moving within them, saving, skipping what is missing |
| **Nowhere yet** | Installing on iOS 12; the Music app's songs; **any sound from YouTube**; lyrics from LRCLib; lock screen, calls, headphones; touching the wheel; speed on the A7 |

## Install, from the Ubuntu PC

xtool must be logged in with your Apple ID, as for Vidya. Connect only the iPhone that gets the app, unlock it, and trust the PC.

```bash
xtool install --udid "$(idevice_id -l)" io.github.hery21.musicplayer_0.4.0.ipa
```

Then on the phone: Settings, General, Device Management (or Profiles), your Apple ID, Trust.

A free Apple ID lets the app open for 7 days. Install the same file again before then, **without deleting the app**: lists and saved
songs should stay. The date is in the app under Settings.

To build it yourself: `install-sdk iPhoneOS12.4` once (in `~/theos/bin`), then `THEOS=~/theos make clean package`.

## Use

- Your songs come from the Music app. Sound files can also be opened with this app, or copied over USB.
- Hold a song for more: play it next, add it to a playlist, save it.
- Search finds songs on the phone and on YouTube Music. A tick means it is on the phone.
- Paste a YouTube link into Search to open it.
- Settings changes between Tape, Wheel and Classic, and between dark and light.
- Wheel: turn to move, the middle chooses, holding it shows more, Menu goes back and on a tab's first page to the next tab.
  Holding play shows the song. While a song plays, turning changes the volume, and the middle shows the lyrics.

### Mi Band

Off at first. Connect the band to the iPhone that runs Deck, then in Settings:

- **Mi Band shows: Lyrics.** The band's music screen shows the line being sung in place of the title. Only for lyrics with times.
- **Mi Band while paused: Chooses.** Pause, press next or previous on the band to walk through the lists, play to open one,
  next and previous again to find a song, and play to hear it. Previous before the first song leads back to the lists.
  Without a press for 25 seconds, the band shows the song again and play goes on with it.

The lock screen, headphones and cars show and do the same, because iOS gives all of them one title and the same buttons.

## Test on the phone

☐ not yet seen, ✓ seen working (with date), ✗ seen failing.

**First, the questions that can sink the project**

- ☐ It installs and opens
- ☐ Installed again a day later: Settings, "App opens until", says that its files are from the first day
- ☐ Songs shows your music, and a song plays
- ☐ On the home Wi-Fi: search, tap a song, lock the phone, and leave it for five songs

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
- ☐ After the last song from YouTube, similar ones follow
- ☐ Sleep timer

**Mi Band** (iPhone 13 Pro Max)

- ☐ The whole screen is used, with nothing under the notch
- ☐ The band's music screen shows the song's title, and its buttons work
- ☐ Lyrics: note whether lines come late or are cut off (`Lead` in PLBandControl.m, `PieceWidth` in PLBand.m)
- ☐ Choosing: pause, find a playlist and a song, play. Then again with the phone locked, and after a pause of ten minutes

**Offline**

- ☐ Save a song and an album; both play in flight mode, and moving within a song lands in the right place
- ☐ Songs stay after installing the app again

**Looks**

- ☐ Tape: the reels turn without stutter and fill as the song goes on; keys go down
- ☐ Wheel: turning is precise when slow and quick when fast; pressing a key does not turn; usable with one thumb
- ☐ Classic: the menu, going back with MENU, and the cover moving beside the menu
- ☐ Changing the look while a song plays does not interrupt it
- ☐ Lyrics follow the song; tapping a line goes there
- ☐ Long lists scroll smoothly; the letters at the side work

**At the end**

- ☐ An hour of use without a crash or getting slower

The log over USB: `idevicesyslog -m 'MT '`
