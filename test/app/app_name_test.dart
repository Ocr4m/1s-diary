import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String OLD_NAME = '1s Diary';

/// Where a parent, tester or visitor reads the app's name. The changelog isn't listed: its older
/// entries describe the app under the name it had then.
const List<String> PLACES = <String>[
  'lib',
  'android/app/src/main',
  'docs/store',
  'docs/testers.md',
  'docs/releasing.md',
  'docs/setup.md',
  '.github',
  'tool/store_screenshots',
  'README.md',
  'pubspec.yaml',
];

const List<String> TEXT_ENDINGS = <String>[
  '.dart', '.arb', '.xml', '.kt', '.md', '.html', '.yml', '.yaml', '.svg', //
];

Iterable<File> textFiles(String path) {
  final files = FileSystemEntity.isDirectorySync(path)
      ? Directory(path).listSync(recursive: true).whereType<File>()
      : <File>[File(path)];
  return files.where((file) => TEXT_ENDINGS.any(file.path.endsWith));
}

void main() {
  test('theOldNameIsGoneWhereverPeopleReadIt', () {
    final leftovers = <String>[
      for (final place in PLACES)
        for (final file in textFiles(place))
          if (file.readAsStringSync().contains(OLD_NAME)) file.path,
    ];

    expect(leftovers, isEmpty);
  });

  test('thePrivacyPageNamesTheAppAndItsFormerName', () {
    final html = File('docs/privacy/index.html').readAsStringSync();

    expect(html, contains('<h1>Little Seconds: Privacy policy</h1>'));
    expect(html, contains('<h1>Little Seconds: Datenschutzerklärung</h1>'));
    expect(html, contains('formerly called 1s Diary'));
    expect(html, contains('früher 1s Diary'));
  });
}
