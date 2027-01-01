import 'package:app/app/feedback.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final AppLocalizations en = lookupAppLocalizations(const Locale('en'));
final AppLocalizations de = lookupAppLocalizations(const Locale('de'));

const DeviceDetails PIXEL = DeviceDetails(
  manufacturer: 'Google',
  model: 'Pixel 10a',
  androidRelease: '17',
  sdkInt: 37,
);

void main() {
  test('feedbackGoesToTheAppsAddress', () {
    final email = feedbackEmail(en, version: '1.0.0 (10000)', device: PIXEL);

    expect(email.to, '1sdiary.app@gmail.com');
    expect(email.subject, en.feedbackEmailSubject);
  });

  test('feedbackCarriesTheVersionAndTheDevice', () {
    final email = feedbackEmail(en, version: '1.0.0 (10000)', device: PIXEL);

    expect(email.body, contains('Little Seconds 1.0.0 (10000)'));
    expect(email.body, contains('Android 17 (API 37)'));
    expect(email.body, contains('Google Pixel 10a'));
  });

  test('theWritingSpaceComesBeforeTheDetails', () {
    final email = feedbackEmail(en, version: '1.0.0 (10000)', device: PIXEL);

    // Email apps put the cursor at the start of the body: that is where the parent writes.
    expect(email.body, startsWith('\n'));
    expect(email.body.indexOf('1.0.0'), greaterThan(email.body.indexOf('---')));
  });

  test('unknownDetailsAreLeftOut', () {
    final email = feedbackEmail(en, version: null, device: null);

    expect(email.body, isNot(contains('null')));
    expect(email.body, isNot(contains('Android')));
    expect(email.body, contains('Little Seconds'));
  });

  test('germanFeedbackReadsInGerman', () {
    final email = feedbackEmail(de, version: '1.0.0 (10000)', device: PIXEL);

    expect(email.subject, de.feedbackEmailSubject);
    expect(email.subject, isNot(en.feedbackEmailSubject));
    expect(email.body, contains('Android 17 (API 37)'));
  });

  test('deviceNameSkipsAManufacturerTheModelAlreadyNames', () {
    expect(deviceName(PIXEL), 'Google Pixel 10a');
    expect(
      deviceName(
        const DeviceDetails(
          manufacturer: 'OnePlus',
          model: 'OnePlus 12',
          androidRelease: '15',
          sdkInt: 35,
        ),
      ),
      'OnePlus 12',
    );
    expect(
      deviceName(
        const DeviceDetails(
          manufacturer: 'samsung',
          model: 'SM-S911B',
          androidRelease: '16',
          sdkInt: 36,
        ),
      ),
      'samsung SM-S911B',
    );
  });
}
