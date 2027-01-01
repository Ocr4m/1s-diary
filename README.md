<p align="center">
  <img src="docs/store/feature-graphic-en.png" alt="Little Seconds: one second a day, one film a month. No ads, no account, no internet access." width="820">
</p>

<h1 align="center">Little Seconds</h1>

<p align="center">
  One second a day for each child, made into a video every month.
</p>

<p align="center">
  <a href="https://github.com/Ocr4m/1s-diary/actions/workflows/ci.yml"><img src="https://github.com/Ocr4m/1s-diary/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="License: GPL-3.0"></a>
  <img src="https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white" alt="Flutter 3.50">
  <img src="https://img.shields.io/badge/Android-11%2B-3DDC84?logo=android&logoColor=white" alt="Android 11+">
  <img src="https://img.shields.io/badge/Android%20permissions-none-success" alt="No Android permissions">
</p>

<p align="center">
  <img src="docs/readme/demo.gif" alt="Little Seconds demo: a month's calendar, picking the second of a clip in the day editor, the green tick on the checked day, and the finished video of a month" width="300">
</p>

<p align="center">
  <img src="docs/store/screenshots/en/1_video.png" alt="The finished vertical video of a month" width="160">
  <img src="docs/store/screenshots/en/2_share.png" alt="Sharing clips from a gallery to Little Seconds" width="160">
  <img src="docs/store/screenshots/en/3_calendar.png" alt="The calendar of a month with its days filled" width="160">
  <img src="docs/store/screenshots/en/4_private.png" alt="No ads, no account, no internet access, no in-app purchases, no permissions" width="160">
  <img src="docs/store/screenshots/en/5_editor.png" alt="Choosing the second of a clip" width="160">
  <br>
  <sub>Demo clips from <a href="https://www.pexels.com/">Pexels</a> (<a href="https://www.pexels.com/license/">Pexels License</a>).</sub>
</p>

---

Little Seconds is an Android app that turns the small moments of your children's lives into one short
video every month. Share the month's photos and videos into the app, and it puts each one on the
day it was recorded, picks a lively second from every clip and joins the seconds into a
1080×1920 video with a date label. Everything happens on the phone.

## Features

- **One diary per child.** Each child has their own days, months and videos.
- **Bring clips in from any app.** Google Photos, the gallery, WhatsApp: tap *Share* and choose
  Little Seconds. Motion photos count as clips.
- **Dates found automatically.** Items land on the day they were captured. When a date can only be
  guessed (for example from a WhatsApp file name), the item is marked as uncertain.
- **A calendar of the month.** See at a glance which days are filled, open or still to come. A
  green tick marks the days you have already checked.
- **Day editor.** Scrub to the second you want, frame portrait shots, change a clip's date, or
  borrow a spare clip from a nearby day by hand.
- **Rendered on the device.** The month's video is built with Media3 Transformer (HEVC), with
  short audio fades between seconds, and dated so galleries file it under the right month.
- **Undo instead of confirmation dialogs**, dark mode, large-font support and TalkBack labels.
- **English and German.**

## Privacy

Little Seconds needs **no Android permissions at all**, not even internet access. There is no account,
no analytics, no ads and no tracking. Clips, months and children's names stay in the app's private
storage on the phone; only what you share yourself leaves the app. See the
[privacy policy](https://ocr4m.github.io/1s-diary/privacy/).

## How it works

```mermaid
flowchart LR
    share["📤 Share from any app<br/>Android share intent"]
    time["🕒 Capture time<br/>metadata or file name"]
    day["📅 Day in the month<br/>one clip per recorded day"]
    second["🎯 Best second<br/>motion analysis"]
    video["🎬 Month video<br/>Media3 Transformer, HEVC"]
    edit["✋ Day editor<br/>pick, frame, borrow"]

    share --> time --> day --> second --> video
    edit -. adjusts .-> day
    edit -. adjusts .-> second
```

| Layer | Where | What it does |
| --- | --- | --- |
| UI | `lib/ui/` | Home, month calendar, day editor, render screen, settings |
| Domain | `lib/domain/` | Month plan: which clip fills which day, borrowing, crops, progress |
| Data | `lib/data/` | [drift](https://drift.simonbinder.eu/) (SQLite) database with tested schema migrations |
| Import | `lib/share/`, `lib/import/` | Receiving shares, capture-time detection, motion photos |
| Native | `android/app/src/main/kotlin/` | Clip analysis and month rendering on Media3, share handling |

State management uses [Riverpod](https://riverpod.dev/); texts use Flutter's `gen-l10n`
(`lib/l10n/*.arb`).

## Getting started

Requirements: Flutter 3.50 (stable), the Android SDK, and an Android 11+ device or emulator.

```bash
git clone https://github.com/Ocr4m/1s-diary.git
cd 1s-diary
flutter pub get
flutter run
```

No API keys or accounts are needed. More on tooling, release builds and signing in
[docs/setup.md](docs/setup.md).

> [!WARNING]
> Update an installed app with `adb install -r`, not `flutter install`. `flutter install`
> uninstalls the app first, and because Android backup is off, that erases all months and clips.

## Tests

| What | Command |
| --- | --- |
| Dart unit and widget tests | `flutter test` |
| Static analysis | `flutter analyze` |
| Kotlin unit tests (renderer, analyzer) | `flutter build apk --config-only` once, then `cd android && ./gradlew :app:testDebugUnitTest` |
| On-device integration tests | `flutter test integration_test -d <device-id>` |

The integration tests use synthetic clips generated by `tool/make_test_assets.sh`. They uninstall
the app when they finish, so don't run them on a phone whose diary you want to keep.

## Releases

Versions are tagged on `main` and built, signed and uploaded to Google Play by GitHub Actions.
What changed is in [CHANGELOG.md](CHANGELOG.md); how a release is made is in
[docs/releasing.md](docs/releasing.md).

## Contributing

Issues and pull requests are welcome. Please run `flutter analyze` and `flutter test` before
opening a pull request, and add tests for changed behaviour.

## License

Little Seconds is free software, licensed under the [GNU General Public License v3.0](LICENSE).

Copyright © 2026 Ocr4m
