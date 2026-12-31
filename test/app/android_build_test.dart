import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String BUILD_GRADLE = 'android/app/build.gradle.kts';

void main() {
  test('releaseSigningReadsKeyProperties', () {
    final gradle = File(BUILD_GRADLE).readAsStringSync();

    expect(gradle, contains('key.properties'));
    for (final key in ['storeFile', 'storePassword', 'keyAlias', 'keyPassword']) {
      expect(gradle, contains(key));
    }
    expect(gradle, contains('create("release")'));
    expect(gradle, contains('signingConfigs.getByName("debug")'));
    expect(gradle, contains('minSdk = 30'));
    expect(File('android/key.properties.example').existsSync(), isTrue);
  });

  test('androidElevenNeedsNoStoragePermissionToSaveVideos', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

    expect(manifest, isNot(contains('WRITE_EXTERNAL_STORAGE')));
  });

  test('buildStaysOffTheSettingsThatAndroidGradlePlugin10Removes', () {
    final properties = File('android/gradle.properties').readAsStringSync();

    // Flutter adds them back as false when they are missing, so they must be there as true.
    expect(properties, contains('android.newDsl=true'));
    expect(properties, contains('android.builtInKotlin=true'));
  });

  test('keyFilesAreGitIgnored', () {
    final ignored = File('.gitignore').readAsLinesSync().map((l) => l.trim()).toList();

    expect(ignored, contains('android/key.properties'));
    expect(ignored, contains('*.jks'));
    expect(ignored, contains('*.keystore'));
  });

  test('noGoogleOAuthLeftovers', () {
    final gradle = File(BUILD_GRADLE).readAsStringSync();

    expect(gradle.toLowerCase(), isNot(contains('oauth')));
    expect(gradle, isNot(contains('SHA-1')));
  });
}
