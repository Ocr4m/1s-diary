# Changelog

All notable changes to Little Seconds, called 1s Diary up to 1.0.3. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/). The release workflow publishes the section of the
tagged version as the GitHub release notes; the short Play Store notes are in
`docs/store/whatsnew/`.

## [1.0.5] - 2027-01-02

### Fixed

- On Android 11 the app no longer crashes when it makes a video.
- Photos and videos shared from file managers whose internal name has capital letters can be
  added; before, each one failed.
- A second share no longer disappears when the question about low storage is still open.
- One broken clip without a length no longer blocks the whole month's video; its picture is shown.
- When the device is full, a failed item says so instead of blaming the sharing app.
- With very large text, the month's name on the home screen no longer breaks inside a word.

## [1.0.4] - 2027-01-01

### Changed

- The app is now called Little Seconds and has a new icon, a smiling stopwatch. Your children,
  months and clips stay as they are.
- Videos you save to your device go into a new album, "Little Seconds". Videos saved earlier stay
  in the album "1s Diary".

## [1.0.3] - 2027-01-01

### Added

- A green tick marks the days you have checked: looked at in the day editor for a second, or
  changed. The calendar also counts them, e.g. "12 of 20 checked". Days changed earlier have their
  tick already.

### Changed

- A cleared day counts as open again in the calendar and on the start screen, since it has no clip.

## [1.0.2] - 2027-01-01

### Added

- Three pictured steps show how clips get in: select, tap Share, pick 1s Diary.
- The tour says that the finished video is vertical and what happens to landscape clips.

### Fixed

- Day pictures in the calendar and on the start screen are sharp.
- The start screen shows the part of a landscape clip that the video keeps.

### Removed

- The last two Android permissions, which came with the video library. 1s Diary now needs none.

## [1.0.1] - 2027-01-01

### Changed

- Keep the app open while it makes a video or adds shared clips; the screen stays on meanwhile.

### Removed

- Making videos and adding clips in the background, with its notifications. The app no longer
  asks to show notifications and needs no background permissions.

## [1.0.0] - 2027-01-01

The first public release.

### Added

- A diary for each child: one second a day, joined into one video every month.
- Bring in photos and videos from any app with Share (gallery, Google Photos, WhatsApp, ...).
- Capture dates are read automatically; guessed dates, for example from WhatsApp file names, are
  marked as uncertain.
- A month calendar and a day editor to choose the second of each clip, borrow clips for empty
  days and undo changes.
- The month video is made on the device, ready to watch, share or save to the gallery.
- Making a video and adding shared clips keep going while you use other apps, with a
  notification showing the progress.
- Marking a month as done frees the space its downloaded clips use.
- English and German, a short first-run tour and tips.
- "Send feedback" in Settings opens the email app with the app version and device filled in.
- Works fully offline: no account, no internet permission, no ads, no tracking.
- Needs Android 11 or newer.
