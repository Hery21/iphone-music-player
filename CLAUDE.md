# iPhone music player

A personal music player for the user's own **iPhone 5s** (arm64, 1 GB, iOS 12.5.8, not jailbroken): songs on the phone and
YouTube Music. Objective-C and UIKit, built on Linux with Theos, installed over USB with a free Apple ID. No store.

Read [docs/plan.md](docs/plan.md) first: decisions, design and milestones; its checkboxes are the record of progress. Then
[docs/research.md](docs/research.md) for how OldTube and ytm-rs do it.

- `THEOS=~/theos make -C Tests`: core tests, on Linux. Run before every commit.
- `THEOS=~/theos make clean package`: builds `packages/*.ipa`. Check that the file is there. Needs the iOS 12.4 SDK.

Rules, the same as in OldTube (`yt-old-idevice`):

- Logic goes in `Sources/Core`: Foundation only, tested first, and without ARC, blocks, `array[i]`, `dict[key]`, `@YES` or
  `@(n)`, because the tests run on GNUstep. `Sources/App` stays thin.
- Say "built and tested" or "seen working on the phone", never one for the other.
- YouTube says no: ask once, then say so. No PoToken, cookies or other clients.
- ytm-rs is GPL-3.0: learn from it, copy nothing.
- This repository is public: no device IDs, IP addresses, stream URLs, reports, songs or IPAs.
