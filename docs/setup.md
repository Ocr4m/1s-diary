# Setup

## Developer tooling

1. Install Flutter and Android Studio with Homebrew: `brew install --cask flutter android-studio`.
2. Open Android Studio once so it installs the Android SDK (and the command-line tools component).
3. Accept the SDK licenses: `flutter doctor --android-licenses`.
4. Check the toolchain with `flutter doctor`; the Flutter and Android toolchain lines should be ok.
5. On the Pixel, enable Developer options and USB debugging, plug it in, and check that
   `flutter devices` lists it.

## Running the app

Run it on the connected phone with `flutter run`. No accounts or keys are needed: the app never
talks to Google.

## Using the app

Select photos and videos in Google Photos, tap Share, choose **Little Seconds** and then the child they
are for. The app sorts the items into months by their capture date. The add button inside the app
only shows this hint and opens Google Photos.

## Release build

For everyday use, install a release build: it is faster and smaller than a debug build and is
minified with R8.

```
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Use `adb install -r` as shown. **Don't use `flutter install`**: it uninstalls the app first, which
erases all months, edits and downloaded clips (Android backup is off). Without
`android/key.properties`, the release build is signed with the **debug key**, so debug and
release builds share one key and either installs over the other with `adb install -r` without
losing the app's data. This is what the personal phone keeps using (see
"Why the personal phone stays on debug-signed builds" below).

## Release signing

The Play Store needs a build signed with an upload key. The key stays outside the repo.

1. Create the key once:

   ```
   keytool -genkeypair -v -keystore ~/keys/1s-diary-upload.jks -keyalg RSA -keysize 2048 \
     -validity 10000 -alias upload
   ```

2. Back up `1s-diary-upload.jks` and its passwords somewhere safe (password manager plus an
   offline copy). Losing it means a reset request to Play support.
3. Copy `android/key.properties.example` to `android/key.properties` and point `storeFile` at the
   keystore. `key.properties`, `*.jks` and `*.keystore` are git-ignored; never commit them.
4. Build the App Bundle for the Play Store:

   ```
   flutter build appbundle --release
   ```

   The result is `build/app/outputs/bundle/release/app-release.aab`. Without `key.properties` it is
   debug-signed and Play will reject it. On this Mac, Flutter ends with "failed to strip debug
   symbols from native libraries" and exit code 1 although Gradle finished and wrote the `.aab`;
   the NDK is installed; what is missing is the Android SDK Command-line Tools (Android Studio,
   SDK Manager, SDK Tools) and accepted licenses (`flutter doctor --android-licenses`). Install
   both for a clean exit and a bundle that includes native debug symbols.
5. Raise `version:` in `pubspec.yaml` (`x.y.z+code`, code = x * 10000 + y * 100 + z) for every
   upload. Play rejects a version code it has already seen. Store releases are built by the
   release workflow, not locally; see `docs/releasing.md`. A local bundle is only for checking.

### Why the personal phone stays on debug-signed builds

An APK signed with the upload key cannot be installed over the debug-signed app with
`adb install -r`: Android refuses a signature change, and uninstalling first erases all data
(Android backup is off). So there are two options:

- (a) Export the app's data, install the release-signed build fresh, and restore the data. This
  needs an in-app export/import or an adb copy of the app's files, which does not exist yet.
- (b) Keep debug-signed builds on the personal phone and use the upload key only for the Play
  Store. This is the current choice. Build the phone APK **without** `key.properties` (move the
  file away temporarily), or keep a second checkout without it.

Before installing an APK on the personal phone, check which key signed it:

```
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
```

(`apksigner` is in `$ANDROID_HOME/build-tools/<version>/`.) A debug-signed APK shows
`CN=Android Debug`. Any other certificate means the upload key got in, and the install would fail
against the debug-signed app: don't uninstall to work around it, that erases the diary.

### Obfuscation

`--obfuscate --split-debug-info=build/symbols` is optional. This app does not use it, to keep
crash traces readable. If you turn it on, upload the contents of `build/symbols` (zip it) as the
native debug symbols / Dart symbols in Play Console, and R8's `mapping.txt` from
`build/app/outputs/mapping/release/`, otherwise Play cannot deobfuscate crash reports.

### Target SDK

Checked on 2026-11-06 against developer.android.com/google/play/requirements/target-sdk: from
31 August 2026, new apps and updates must target API 36 or higher (extension possible to
1 November 2026). Flutter 3.50.4 sets `flutter.targetSdkVersion` to 36, so the app meets it.
Re-check when upgrading Flutter or when Google announces the next level.

`minSdk` is 30 (Android 11), chosen on 2026-12-31: about 88% of active devices in Google's
October 2026 figures, and Android 10 needed an extra storage permission to save videos.
