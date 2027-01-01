import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

const int SHORT_LIMIT = 80;
const int FULL_LIMIT = 4000;
const int TITLE_LIMIT = 30;

/// The text under a `## heading` line, up to the next "## " heading, trimmed.
String section(String markdown, String heading) {
  final lines = markdown.split('\n');
  final start = lines.indexWhere((line) => line.trim() == '## $heading');
  expect(start, isNot(-1), reason: 'missing section "$heading"');
  final body = <String>[];
  for (final line in lines.skip(start + 1)) {
    if (line.startsWith('## ')) {
      break;
    }
    body.add(line);
  }
  return body.join('\n').trim();
}

/// Width and height from a PNG's header: two big-endian numbers from byte 16 on.
(int, int) pngSize(File file) {
  final header = ByteData.sublistView(file.readAsBytesSync(), 16, 24);
  return (header.getUint32(0), header.getUint32(4));
}

void main() {
  const files = <String>['docs/store/en.md', 'docs/store/de.md'];

  test('shortDescriptionsFitEightyCharacters', () {
    for (final file in files) {
      final text = File(file).readAsStringSync();

      expect(section(text, 'Title'), 'Little Seconds', reason: file);
      expect(section(text, 'Title').length, lessThanOrEqualTo(TITLE_LIMIT), reason: file);
      final short = section(text, 'Short description');
      expect(short, isNotEmpty, reason: file);
      expect(short.runes.length, lessThanOrEqualTo(SHORT_LIMIT), reason: file);
    }
  });

  test('fullDescriptionsFitFourThousand', () {
    for (final file in files) {
      final full = section(File(file).readAsStringSync(), 'Full description');

      expect(full.runes.length, greaterThan(500), reason: file);
      expect(full.runes.length, lessThanOrEqualTo(FULL_LIMIT), reason: file);
    }
  });

  test('privacyPageHasBothLanguagesAndNoExternalResources', () {
    final html = File('docs/privacy/index.html').readAsStringSync();

    expect(html, contains('lang="en"'));
    expect(html, contains('lang="de"'));
    expect(html, contains('id="en"'));
    expect(html, contains('id="de"'));
    expect(html, contains('Datenschutzerklärung'));
    expect(html, contains('Your photos and videos stay on this device.'));
    expect(html, contains('Deine Fotos und Videos bleiben auf diesem Gerät.'));
    expect(html, contains('mailto:1sdiary.app@gmail.com'));
    // "Send feedback" fills in these details; the policy says so in both languages.
    expect(html, contains('the app version, the Android version and the device model'));
    expect(html, contains('die App-Version, die Android-Version und das Gerätemodell'));
    expect(html, isNot(contains('CONTACT_EMAIL')));
    expect(html, contains('2026-11-06'));
    expect(html, isNot(contains('<script')));
    expect(html, isNot(contains('<link')));
    expect(html, isNot(contains('<img')));
    expect(RegExp(r'(src|href)\s*=\s*"(https?:)?//').hasMatch(html), isFalse);
    expect(html, isNot(contains('url(')));
  });

  test('theAppAndThePublishedPrivacyPageSayTheSameAboutUninstalling', () {
    final html = File('docs/privacy/index.html').readAsStringSync();
    for (final language in <String>['en', 'de']) {
      final arb =
          jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync()) as Map<String, Object?>;
      final paragraph = arb['privacyUninstall']! as String;

      expect(html, contains('<p>$paragraph</p>'), reason: language);
    }
  });

  test('uninstallingKeepsVideosTheParentSavedOrSharedAndTheTextsSayIt', () {
    const sentences = <String, String>{
      'docs/store/en.md': 'Videos you saved to your gallery or shared stay where you put them.',
      'docs/store/de.md':
          'Videos, die du in deiner Galerie gespeichert oder geteilt hast, bleiben dort, wo du sie '
          'abgelegt hast.',
    };
    for (final entry in sentences.entries) {
      final flat = File(entry.key).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');

      expect(flat, contains(entry.value), reason: entry.key);
    }
  });

  test('theListingPromisesNoAdsPurchasesAccountInternetOrPermissions', () {
    const promises = <String, List<String>>{
      'docs/store/en.md': <String>[
        'No ads',
        'No in-app purchases',
        'No account',
        'No internet access',
        'No permissions',
      ],
      'docs/store/de.md': <String>[
        'Keine Werbung',
        'Keine In-App-Käufe',
        'Kein Konto',
        'Kein Internetzugriff',
        'Keine Berechtigungen',
      ],
    };
    for (final entry in promises.entries) {
      final full = section(File(entry.key).readAsStringSync(), 'Full description');

      for (final promise in entry.value) {
        expect(full, contains('- $promise'), reason: entry.key);
      }
    }
  });

  test('theStorePicturesHaveTheSizesGoogleRecommends', () {
    for (final language in <String>['en', 'de']) {
      final pictures = Directory('docs/store/screenshots/$language').listSync().whereType<File>();

      expect(pictures, hasLength(5), reason: language);
      for (final picture in pictures) {
        expect(pngSize(picture), (1440, 2560), reason: picture.path);
      }
      expect(pngSize(File('docs/store/feature-graphic-$language.png')), (1024, 500));
    }
  });
}
