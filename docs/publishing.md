# Publishing 1s Diary on Google Play

A step-by-step checklist. The repo holds the material; the account work, hosting and uploads are
yours.

## 1. Before you start

- [ ] **Name check.** "1s Diary" sits close to "One Second Diary" and to 1SE's "1 Second Everyday
  Diary" in store search. You decided to keep it for now. If it causes trouble (confusion,
  a complaint), the alternatives you considered are Kidlapse (recommended), Blinklings and Little
  Seconds. The display name is cheap to change; the package ID `dev.kidsdiary.app` can never
  change after publishing.
- [ ] **Play Console account.** Register at https://play.google.com/console (one-time fee of
  $25). Choose "personal" or "organization" honestly; the closed-test rule below applies to new
  personal accounts.
- [ ] **Identity verification.** Play asks for ID and an address (and a phone number). Do it
  early; it can take days. The closed test's 14 days (step 6) are the long pole, so start it as
  early as possible after verification.

## 2. Privacy policy

- [x] Contact address in `docs/privacy/index.html`: 1sdiary.app@gmail.com.
- [ ] Host it with GitHub Pages from the public repo `Ocr4m/1s-diary` (repo Settings, Pages,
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
- [ ] Put the upload key into the GitHub "release" environment (secrets in `docs/releasing.md`)
  and check it with a dry run.
- [ ] Tag `v1.0.0` and take the bundle from the run's artifacts for the first, manual upload.
- [ ] After that, add `PLAY_SERVICE_ACCOUNT_JSON` so later releases upload by themselves.

## 4. Store listing (Play Console, Grow, Store presence)

- [ ] Default language English; add German as a translation.
- [ ] Title, short and full description from `docs/store/en.md` and `docs/store/de.md`. Limits:
  title 30, short 80, full 4000 characters.
- [ ] App icon: `docs/store/icon-512.png` (512 x 512, 32-bit PNG).
- [x] Feature graphic (1024 x 500): `docs/store/feature-graphic-en.png` and `-de.png`, made from
  the brief in `docs/store/en.md` (German line: "Eine Sekunde am Tag.").
- [x] Phone screenshots: `docs/store/screenshots/en/` and `docs/store/screenshots/de/`, five each
  in the order of the list in `docs/store/en.md`, 1080 x 2160 (Play allows at most 2:1). Made on
  an emulator with free-licence Mixkit clips, no status or navigation bar.
- [ ] Privacy policy URL: the one from step 2.

## 5. App content (Play Console, Policy)

- [ ] **Content rating questionnaire.** The app has no violence, no user-to-user contact and no
  purchases; answer truthfully.
- [ ] **Data safety.** Use `docs/store/data-safety.md`.
- [ ] Ads: none. Target audience: parents (adults), not children. Declare "not designed for
  children", because the app is a tool for parents. Answer the other declarations (news app,
  government, health and so on) with "No".
- [ ] **Foreground service declaration** (App content, Foreground service permissions). The app
  runs a foreground service only while it makes a month video or imports shared clips, so the job
  goes on while the parent uses other apps. Declare `mediaProcessing` for the video (Android 15
  and later) and `dataSync` for imports and for the video on older versions (Play lists it for
  import and local file processing). Describe it as: "The user taps Create video, or shares
  photos and videos to the app and picks a child. The app joins the clips into the month's video,
  or copies and analyses the shared files, on the device and shows the progress in a
  notification. The service stops when the job is done." Play asks for a short video of this:
  record the screen while creating a video and while sharing clips, leaving the app and watching
  the notification, upload it unlisted to YouTube and paste the link.
- [ ] Pick "Free" for the price. A free app can't be changed to paid later.

## 6. Testing track before production

New **personal** developer accounts must run a **closed test with at least 12 testers opted in
for 14 continuous days** before they can apply for production access. This was the rule when this
list was written. **Re-check the current rule in the Play Console help** before you plan.

- [ ] Create a closed testing track, add testers (email list or Google Group) and upload the AAB.
  `docs/testers.md` has the invitation, joining steps and feedback paths in German and English;
  fill in its two links first.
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

The feature graphics come from `docs/store/feature-graphic-en.svg` and `-de.svg`; after editing
one, run `tool/make_feature_graphic.sh`. It renders the text in Roboto Medium from Flutter's
bundled fonts, so it needs `flutter` on the PATH and `rsvg-convert`. The text positions in the
SVGs were measured for these exact lines, so re-centre them if the wording changes.
