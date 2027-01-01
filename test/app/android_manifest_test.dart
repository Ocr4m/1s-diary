import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String MANIFEST = 'android/app/src/main/AndroidManifest.xml';

void main() {
  test('appDataIsNotBackedUp', () {
    final manifest = File(MANIFEST).readAsStringSync();

    expect(manifest, contains('android:allowBackup="false"'));
  });

  test('manifestEnablesBackInvokedCallback', () {
    final manifest = File(MANIFEST).readAsStringSync();

    expect(manifest, contains('android:enableOnBackInvokedCallback="true"'));
  });

  test('mainActivityReceivesSharedPhotosAndVideos', () {
    final manifest = File(MANIFEST).readAsStringSync();

    expect(manifest, contains('android.intent.action.SEND"'));
    expect(manifest, contains('android.intent.action.SEND_MULTIPLE'));
    expect(manifest, contains('image/*'));
    expect(manifest, contains('video/*'));
    expect(manifest, contains('android:launchMode="singleTask"'));
  });

  test('noForegroundServiceOrNotificationPermission', () {
    final manifest = File(MANIFEST).readAsStringSync();

    // Play asks for a declaration and a video for each foreground service type.
    expect(manifest, isNot(contains('<service')));
    expect(manifest, isNot(contains('FOREGROUND_SERVICE')));
    expect(manifest, isNot(contains('POST_NOTIFICATIONS')));
  });

  test('thePermissionsOfTheVideoLibraryAreRemoved', () {
    final manifest = File(MANIFEST).readAsStringSync();

    // Media3 asks for both, for streaming and for playback with the screen off; the app does
    // neither, and the store page promises that it needs no permissions.
    for (final name in <String>['ACCESS_NETWORK_STATE', 'WAKE_LOCK']) {
      expect(
        manifest,
        contains('<uses-permission android:name="android.permission.$name" tools:node="remove"/>'),
      );
    }
  });

  test('googlePhotosIsQueryableForTheAddHint', () {
    final manifest = File(MANIFEST).readAsStringSync();

    expect(manifest, contains('<package android:name="com.google.android.apps.photos"'));
  });

  test('theShareOutProviderAndReceiverStayPrivate', () {
    final manifest = File(MANIFEST).readAsStringSync();
    final paths = File('android/app/src/main/res/xml/share_out_paths.xml').readAsStringSync();

    final provider = RegExp(r'<provider[^>]*>').firstMatch(manifest)![0]!;
    expect(provider, contains('androidx.core.content.FileProvider'));
    expect(provider, contains(r'android:authorities="${applicationId}.shareout"'));
    expect(provider, contains('android:exported="false"'));
    final receiver = RegExp(r'<receiver[^>]*>').firstMatch(manifest)![0]!;
    expect(receiver, contains('.export.ShareTargetReceiver'));
    expect(receiver, contains('android:exported="false"'));
    // Only the folder of the video being shared, never the database or the media.
    expect(RegExp(r'<(cache|files|root|external)[a-z-]*-path').allMatches(paths).length, 1);
    expect(paths, contains('<cache-path name="share_out" path="share-out/" />'));
  });

  test('splashUsesTheMarkOnTheSeedColour', () {
    for (final folder in <String>['values-v31', 'values-night-v31']) {
      final styles = File('android/app/src/main/res/$folder/styles.xml').readAsStringSync();

      expect(
        styles,
        contains('<item name="android:windowSplashScreenBackground">@color/ic_launcher_background'),
      );
      expect(
        styles,
        contains(
          '<item name="android:windowSplashScreenAnimatedIcon">@drawable/ic_launcher_foreground',
        ),
      );
      expect(styles, contains('name="NormalTheme"'));
    }
  });

  test('launchBackgroundBeforeAndroid12IsTheSeedColour', () {
    for (final folder in <String>['drawable', 'drawable-v21']) {
      final drawable = File('android/app/src/main/res/$folder/launch_background.xml')
          .readAsStringSync();

      expect(drawable, contains('android:drawable="@color/ic_launcher_background"'));
      expect(drawable, isNot(contains('white')));
    }
  });
}
