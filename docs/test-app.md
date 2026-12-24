# The test app (M0)

Three tests on one screen. **Built and tested on Linux; not yet seen on the phone.** The report goes to `report.txt` in
the app and to the USB log. It holds song titles and errors, no stream addresses.

## Install, from the Ubuntu PC

xtool must be logged in with your Apple ID, as for Vidya. Connect only the iPhone 5s, unlock it, and trust the PC.

```bash
xtool install --udid "$(idevice_id -l)" io.github.hery21.musicplayer_0.1.0.ipa
```

Then on the phone: Settings, General, Device Management (or Profiles), your Apple ID, Trust.

To build it yourself: `install-sdk iPhoneOS12.4` once (in `~/theos/bin`), then `THEOS=~/theos make clean package`.

## Test

1. **Staying installed.** Note both lines. Install the same file again a day or more later, without deleting the app: "Files kept since"
   must show the old date, and "Opens until" a later one.
2. **Your Music app.** Tap, allow access, and note the numbers. Then play a few.
3. **YouTube Music.** On the home Wi-Fi, search for something whose first five songs have a normal length. Tap "Test: play the
   first 5 in full", lock the phone, and leave it alone until they are over.

Then tap "Send report". Read the report before passing it on.

| Result | Means |
|---|---|
| Played to the end (sound only, …, in the background) | What we want |
| Played to the end (with picture, …) | Sound alone did not open. It works, but uses more data |
| Refused: LOGIN_REQUIRED … | YouTube's bot check. Try once more another day |
| Stopped at / Stood still at … | The stream broke off. The report says why |

The log over USB: `idevicesyslog -m 'MT '`
