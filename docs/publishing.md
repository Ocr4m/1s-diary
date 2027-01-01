# Publishing Little Seconds on Google Play

A step-by-step checklist. The repo holds the material; the account work, hosting and uploads are
yours.

## 1. Before you start

- [x] **Name check.** The app was called "1s Diary" up to 1.0.3. That sat too close to other
  rights: "1S" is an EU trademark that also covers phone apps, and the company behind 1 Second
  Everyday has a "1S" logo registered in the US for video diaries. Since 1.0.4 it is "Little
  Seconds". The package ID `dev.kidsdiary.app` can never change after publishing, and the
  repository, website and email addresses keep the old name so that links go on working.
- [ ] Look for similar trademarks: TMview, "Fuzzy" search for "Little Seconds", class 9, offices
  EU, DE, AT, CH and US. The exact name had no entries on 2027-01-01.
- [x] **Play Console account.** Register at https://play.google.com/console (one-time fee of
  $25). Choose "personal" or "organization" honestly; the closed-test rule below applies to new
  personal accounts.
- [x] **Identity verification.** Play asks for ID and an address (and a phone number). Do it
  early; it can take days. The closed test's 14 days (step 6) are the long pole, so start it as
  early as possible after verification.

## 2. Privacy policy

- [x] Contact address in `docs/privacy/index.html`: 1sdiary.app@gmail.com.
- [x] Host it with GitHub Pages from the public repo `Ocr4m/1s-diary` (repo Settings, Pages,
  deploy from a branch, `main`, folder `/docs`). The page is then at
  https://ocr4m.github.io/1s-diary/privacy/. Open it and check both languages show.
- [x] `PRIVACY_POLICY_URL` in `lib/app/privacy.dart` points at that address, so the About page
  links to it. Raise the version (step 3) and rebuild.

## 3. Release build

Releases are built and signed by GitHub Actions; see `docs/releasing.md`.

- [x] Create the upload key and `android/key.properties` as described in `docs/setup.md`
  ("Release signing"), and back up the keystore and passwords.
- [x] Release workflow, version scheme (`1.0.0+10000`), `CHANGELOG.md` and Play notes in
  `docs/store/whatsnew/`.
- [x] Put the upload key into the GitHub "release" environment (secrets in `docs/releasing.md`)
  and check it with a dry run.
- [x] Tag `v1.0.0` and take the bundle from the run's artifacts for the first, manual upload.
- [x] After that, add `PLAY_SERVICE_ACCOUNT_JSON` so later releases upload by themselves.

## 4. Store listing (Play Console, Grow, Store presence)

- [x] Default language English; add German as a translation.
- [x] Title, short and full description from `docs/store/en.md` and `docs/store/de.md`. Limits:
  title 30, short 80, full 4000 characters.
- [x] App icon: `docs/store/icon-512.png` (512 x 512, 32-bit PNG).
- [x] Feature graphic (1024 x 500): `docs/store/feature-graphic-en.png` and `-de.png`.
- [x] Phone screenshots: `docs/store/screenshots/en/` and `docs/store/screenshots/de/`, five each
  in the order of the list in `docs/store/en.md`, 1440 x 2560. The app screens were captured on an
  emulator with free-licence Pexels clips. The listing promises "no permissions", which is true
  from 1.0.2 on, so that version goes out first.
- [x] Privacy policy URL: the one from step 2.

## 5. App content (Play Console, Policy)

- [x] **Content rating questionnaire.** The app has no violence, no user-to-user contact and no
  purchases; answer truthfully.
- [x] **Data safety.** Use `docs/store/data-safety.md`.
- [x] Ads: none. Target audience: parents (adults), not children. Declare "not designed for
  children", because the app is a tool for parents. Answer the other declarations (news app,
  government, health and so on) with "No".
- [x] **Foreground service declaration**: not needed. The app has no foreground service since
  1.0.1; adding one again means a declaration and a video for Google (a test guards this).
- [ ] Pick "Free" for the price. A free app can't be changed to paid later.

## 6. Testing track before production

New **personal** developer accounts must run a **closed test with at least 12 testers opted in
for 14 continuous days** before they can apply for production access. This was the rule when this
list was written. **Re-check the current rule in the Play Console help** before you plan.

- [x] Create a closed testing track with a tester email list and upload the AAB (live since
  2027-01-01). `docs/testers.md` has the invitation, joining steps and feedback paths in German
  and English.
- [ ] Testers must accept the invitation (opt in) and stay opted in. Get 12 or a few more.
- [ ] After 14 continuous days, apply for production access in the Console, answer the questions,
  and wait for Google's review.

## 7. Production release

- [ ] Create a production release, upload the same or a newer AAB, add release notes, and send it
  for review.
- [ ] Keep the keystore backup and `key.properties` safe; they are needed for every later update.

## Regenerating the store icon

`docs/store/icon.svg` is a hand translation of the adaptive launcher icon (foreground vector and
background colour). If the launcher icon changes, edit the SVG and run `tool/make_store_icon.sh`.
It needs `rsvg-convert` and `python3`, and writes `docs/store/icon-512.png` as a 512 x 512
32-bit (RGBA) PNG, as Play wants. `rsvg-convert` alone writes RGB for an opaque image, so
`tool/png_add_alpha.py` adds the alpha channel.

## Regenerating the store pictures

`tool/make_store_screenshots.sh` builds the screenshots and the feature graphics from
`tool/store_screenshots/page.html` (layout and headlines) and `docs/store/source/` (app captures
and clip frames). It needs Google Chrome, `ffmpeg` and `flutter` on the PATH, for the Roboto fonts
bundled with Flutter. To retake the captures: emulator at 1440 x 2640 and 560 dpi with gesture
navigation, then cut 84 px off the top and the bottom. The demo clips are from
[Pexels](https://www.pexels.com/license/); the licence asks for no credit, and nobody may be shown
in a bad light or as endorsing the app.
