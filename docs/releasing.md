# Releasing

Releases are built by GitHub Actions (`.github/workflows/release.yml`), never on a laptop. A
version tag on `main` runs the checks, builds the App Bundle signed with the upload key, uploads
it to Google Play and creates the GitHub release. Moving a version to production stays a manual
step in Play Console.

## Versions

- `pubspec.yaml` is the single source: `version: MAJOR.MINOR.PATCH+CODE`.
- The build number is derived from the version: `CODE = MAJOR * 10000 + MINOR * 100 + PATCH`, so
  1.0.0 is `1.0.0+10000` and 1.2.3 is `1.2.3+10203`. Minor and patch stay below 100. Play needs a
  higher code for every upload, and this keeps the code rising with the version.
  `test/docs/release_test.dart` fails if the two disagree.
- Semantic versioning: patch for fixes, minor for new features, major for big changes.

## Doing a release

1. On `main`, raise `version:` in `pubspec.yaml` (name and code).
2. In `CHANGELOG.md`, add a section `## [x.y.z] - YYYY-MM-DD` with the changes; this becomes the
   GitHub release notes.
3. Write the short Play notes in `docs/store/whatsnew/whatsnew-en-US` and `whatsnew-de-DE`
   (at most 500 characters each; the tests check it).
4. Commit, push, and wait for CI to be green.
5. Tag and push the tag:

   ```
   git tag -a v1.2.3 -m "Little Seconds 1.2.3"
   git push origin v1.2.3
   ```

6. The tag starts Actions, "Release", without any further approval. When the run is done, the
   version is on the Play closed test track, and the GitHub release exists. Promote it to production in Play Console when it has been tested.

The tag must match the pubspec version (`v` + `x.y.z`) and point to a commit on `main`, or the
run stops before it builds anything.

## Dry run

Actions, "Release", "Run workflow" on `main` builds and checks the signed bundle without
uploading it or creating a release. The bundle and R8 mapping are kept as the run's artifact for
90 days. Use it after changing the workflow or the secrets.

## Secrets

They live in the repository's **release** environment (Settings, Environments, release), which
only `main` and `v*` tags may use. Runs don't wait for an approval: pushing a tag is the release.
Pull requests never see them.

| Secret | What it is |
|---|---|
| `UPLOAD_KEYSTORE_BASE64` | The upload keystore (`~/keys/1s-diary-upload.jks`), base64 encoded |
| `UPLOAD_KEYSTORE_PASSWORD` | `storePassword` from `android/key.properties` |
| `UPLOAD_KEY_PASSWORD` | `keyPassword` from `android/key.properties` |
| `PLAY_SERVICE_ACCOUNT_JSON` | JSON key of the service account with Play release access (optional) |

The key's alias (`upload`) is not a secret and sits in the workflow as `UPLOAD_KEY_ALIAS`; as a
secret, GitHub would mask the word "upload" all over the logs.

The workflow checks that the bundle carries the upload certificate (SHA-256 in
`UPLOAD_CERT_SHA256` in the workflow), so a missing or wrong key fails the run instead of
producing a debug-signed bundle. If the upload key is ever replaced, update that value and the
secrets together.

## Google Play access

Without `PLAY_SERVICE_ACCOUNT_JSON` the workflow skips the upload and leaves a notice: download
the bundle from the run's artifacts and upload it in Play Console by hand. This is also how the
**very first** bundle goes in, because Play only accepts API uploads for an app that exists and
has had a release.

How access is set up (since 2027-01-01), in case it has to be redone:

1. Google Cloud Console: a project with the "Google Play Android Developer API" enabled, and in it
   a service account without any cloud roles and a JSON key for it.
2. Play Console, Users and permissions: the service account's email is invited for Little Seconds only,
   with the right to release to testing tracks. It can't release to production.
3. The JSON is the `PLAY_SERVICE_ACCOUNT_JSON` secret in the release environment; no other copy is
   kept. To replace the key, create a new one, update the secret and delete the old key.

The workflow uploads to the closed testing track (`PLAY_TRACK: alpha`) and rolls the version out
to its testers once Google has reviewed it. Promote to production in Play Console; to let the
workflow do that later, change `PLAY_TRACK` and give the service account the production right.

## Crash reports

Play Console (Android vitals) collects crashes without any SDK in the app. The workflow uploads
R8's `mapping.txt` so Java and Kotlin stack traces are readable; the GitHub runner has the
Android command-line tools, so the bundle also carries native debug symbols. Dart code is not
obfuscated (see "Obfuscation" in `docs/setup.md`).
