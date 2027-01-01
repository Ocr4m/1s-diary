import 'dart:io';

import 'package:app/ui/app_mark.dart';
import 'package:flutter_test/flutter_test.dart';

const String RES = 'android/app/src/main/res';

String read(String path) => File(path).readAsStringSync();

void main() {
  test('launcherIsNamedLittleSeconds', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');

    expect(manifest, contains('android:label="Little Seconds"'));
    expect(manifest, contains('android:icon="@mipmap/ic_launcher"'));
  });

  test('launcherIconIsAnAdaptiveVectorWithAThemedLayer', () {
    final adaptive = read('$RES/mipmap-anydpi-v26/ic_launcher.xml');

    expect(adaptive, contains('<background android:drawable="@color/ic_launcher_background"'));
    expect(adaptive, contains('<foreground android:drawable="@drawable/ic_launcher_foreground"'));
    expect(adaptive, contains('<monochrome android:drawable="@drawable/ic_launcher_foreground"'));
    expect(read('$RES/drawable/ic_launcher_foreground.xml'), contains('<vector'));
    expect(read('$RES/values/colors.xml'), contains('name="ic_launcher_background"'));
  });

  test('theMarkInTheAppHasTheLauncherIconsColour', () {
    final hex = APP_MARK_BACKGROUND.toARGB32().toRadixString(16).substring(2).toUpperCase();

    expect(read('$RES/values/colors.xml'), contains('name="ic_launcher_background">#$hex<'));
  });

  test('theLauncherTheStoreAndTheAppDrawTheSameStopwatch', () {
    final launcher = read('$RES/drawable/ic_launcher_foreground.xml');
    final store = read('docs/store/icon.svg');

    expect(STOPWATCH_LINES, isNotEmpty);
    for (final line in <String>[...STOPWATCH_LINES, STOPWATCH_SMILE]) {
      expect(launcher, contains('android:pathData="$line"'));
      expect(store, contains('d="$line"'));
    }
  });

  test('noLeftoverFlutterLauncherBitmaps', () {
    // minSdk 30 always uses the adaptive icon; the template's bitmaps showed the Flutter logo.
    for (final density in <String>['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
      expect(File('$RES/mipmap-$density/ic_launcher.png').existsSync(), isFalse, reason: density);
    }
  });
}
