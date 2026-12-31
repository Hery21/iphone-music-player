# Edge cases and lessons

What went wrong or nearly did. **Seen** in the simulator, **tested** on Linux, **read**, or **expected**, which means not
proven. OldTube's [list](https://github.com/Hery21/yt-old-idevice/blob/main/docs/edge-cases.md) holds here too.

- `viewWithTag:` also finds the view itself. A tab button with tag 2 was taken for its own label, and the app crashed at the
  start (seen).
- An `.ipa` of an earlier build hides that the present one failed, and a chain of commands goes on after an error. Use
  `tools/check.sh` (a commit that did not build was pushed once).
- YouTube refuses GitHub's machines with its bot check (seen), and the cloud with HTTP 403 after about 40 questions in a few
  minutes (seen). Do not test against it in a loop.
- An album's songs have no artist in their rows: it is in the page's header (tested on a real reply). Some album songs are
  their music video's version, which can have another length (read).
- Below each playlist and album is a "continuation" for other playlists. Only those of real lists are followed (tested).
- Right after the start the Music app's songs are not known yet. Do not take that for "no cover" or "song is gone".
- No sound plays while a song loads, and iOS halts a silent app when the phone is locked: hence the background task (expected).
- The app has a launch picture, because without one iOS letterboxes it. A launch screen would need Xcode.
- iOS 12's only way to change the volume is the slider inside `MPVolumeView` (expected to work on the phone).
- A saved song's `.m4a` has the same samples as the stream: `ffmpeg` decodes both to identical sound (tested).
- The Music app's covers: asked for 40 points, iOS 12 seems to give nothing, while 272 points worked (seen on the 5s, cause expected). Ask for
  at least 100 and make it smaller.
- Never set the `frame` of a view that has a transform, as one that slides in or out: its size becomes wrong and the movement jumps (seen on the 5s).
  Set `bounds` and `center`. And let nothing else move at the same time.
- `valueForKey:` on an array gives NSNull where a value is missing, and asking NSNull for another key crashes. The list of next songs did so when
  only its note "Nothing comes after this song" was there. Compare rows one by one.
- YouTube's robot check (LOGIN_REQUIRED, "not a bot") is about the phone's connection, not the song. Going on to the next song only asks again.
- A bar that scrolls sideways can also be dragged up and down as soon as its content is higher than the bar, even by 2 points (reported by the user
  in Classic's Search). Give such a scroll view a content height of 0.
- A block that takes itself out of the property that holds it is freed while it runs, with everything it holds. Copy what it needs into local variables first.
  This crashed "load more" (5s, 0.8.1).
- Reading a crash report without symbols: build the same commit with `ADDITIONAL_LDFLAGS=-Wl,-map,map.txt` and nothing else changed (`STRIP=0` also turns optimising off).
  Another computer may link the files in another order, so compare the distance between two addresses within one file.
