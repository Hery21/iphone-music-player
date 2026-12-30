# iPhone music player

A personal music player for the user's own **iPhone 5s** (arm64, 1 GB, iOS 12.5.8, not jailbroken), and also for
their iPhone 7 Plus and 13 Pro Max: songs on the phone and
YouTube Music. Objective-C and UIKit, built on Linux with Theos, installed over USB with a free Apple ID. No store.

Read [docs/plan.md](docs/plan.md) first: decisions, design and milestones; its checkboxes are the record of progress. [docs/using.md](docs/using.md) says what was seen
working on the phone. Then
[docs/edge-cases.md](docs/edge-cases.md) for pitfalls, and [docs/research.md](docs/research.md) for how OldTube and ytm-rs do it.

- `tools/check.sh`: core tests on Linux, and the build. Run before every commit, and commit only if it succeeds.
- `THEOS=~/theos make -C Tests`: only the core tests.
- Pushing starts `tools/simulator.sh` on a Mac of GitHub's, which draws every screen in Apple's simulator. The pictures are the
  run's artifact "screens". Look at them after changing a look; add new screens to `Sources/App/PLDemo.m`.
- `THEOS=~/theos make clean package`: builds `packages/*.ipa`. Check that the file is there. Needs the iOS 12.4 SDK.

Deck for Android (Samsung A55) is in `android/`, with its plan in [docs/android.md](docs/android.md). `cd android && gradle :core:test` runs its
tests. A change to `Sources/Core/YT*.m` belongs in `android/core` too.

Rules, the same as in OldTube (`yt-old-idevice`):

- Three looks, Tape, Wheel and Classic, draw the same `PLPage`s. What a page has and does goes into `PLPages`, never into a look. A
  feature is done when it works in all three. Classic is a
  subclass of Wheel: `PLWheelLookSubclass.h` has what they share.
- Logic goes in `Sources/Core`: Foundation only, tested first, and without ARC, blocks, `array[i]`, `dict[key]`, `@YES` or
  `@(n)`, because the tests run on GNUstep. `Sources/App` stays thin.
- Say "built and tested" or "seen working on the phone", never one for the other.
- YouTube says no: ask once, then say so. No PoToken, cookies or other clients.
- ytm-rs is GPL-3.0: learn from it, copy nothing.
- This repository is public: no device IDs, IP addresses, stream URLs, reports or songs.
- People download the apps from `download/` (the user's wish, 2026-12-30): `Deck-iPhone.ipa` and `Deck-Android.apk`, always with these names, because the README
  links to them. Replace them only for a version worth sharing, not for each change, as every copy stays in git's history. Only an IPA straight from
  `make package`: a signed one holds device IDs.
