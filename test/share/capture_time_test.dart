import 'package:app/domain/local_date.dart';
import 'package:app/share/capture_time.dart';
import 'package:flutter_test/flutter_test.dart';

/// Central European summer time, so a local wall-clock time differs from UTC.
Duration plusTwoHours(DateTime utc) => const Duration(hours: 2);

ResolvedCapture? resolve({
  int? dateTakenMs,
  DateTime? embeddedUtc,
  required String displayName,
  bool fromWhatsApp = false,
}) {
  return resolveCapture(
    dateTakenMs: dateTakenMs,
    embeddedUtc: embeddedUtc,
    displayName: displayName,
    fromWhatsApp: fromWhatsApp,
    offsetAt: plusTwoHours,
  );
}

void main() {
  final embedded = DateTime.utc(2026, 10, 19, 12, 0, 0);

  test('dateTakenWins', () {
    final capture = resolve(
      dateTakenMs: 1792475409000,
      embeddedUtc: embedded,
      displayName: 'PXL_20261020_055000000.mp4',
    );

    // Within a day of the Pixel name, so datetaken (05:50:09) beats the name (05:50:00).
    expect(capture!.utc, DateTime.utc(2026, 10, 20, 5, 50, 9));
    expect(capture.uncertain, isFalse);
  });

  test('embeddedUsedWithoutDateTaken', () {
    final capture = resolve(embeddedUtc: embedded, displayName: 'VID_0001.mp4');

    expect(capture!.utc, embedded);
    expect(capture.uncertain, isFalse);
  });

  test('pixelNameUsedLast', () {
    final capture = resolve(displayName: 'PXL_20261021_055809903.mp4');

    expect(capture!.utc, DateTime.utc(2026, 10, 21, 5, 58, 9, 903));
    expect(capture.uncertain, isFalse);
  });

  test('pixelMotionPhotoNameParses', () {
    expect(
      pixelNameTimeUtc('PXL_20261024_083517207.MP.jpg'),
      DateTime.utc(2026, 10, 24, 8, 35, 17, 207),
    );
  });

  test('noDateAnywhereIsNull', () {
    expect(resolve(displayName: 'IMG_0001.jpg'), isNull);
    expect(resolve(displayName: 'video.mp4', fromWhatsApp: true), isNull);
  });

  test('impossiblePixelDateGivesNull', () {
    expect(pixelNameTimeUtc('PXL_20261341_055809903.mp4'), isNull);
    expect(pixelNameTimeUtc('PXL_20260231_055809903.mp4'), isNull);
    expect(pixelNameTimeUtc('PXL_20261021_256809903.mp4'), isNull);
  });

  // A clip once arrived with a datetaken of the day it was shared, while its Pixel name said
  // 24 Oct; the camera's own name is the better witness when the two are days apart.
  test('pixelNameWinsWhenDateTakenIsDaysOff', () {
    final shared = DateTime.utc(2026, 11, 6, 13, 55, 55).millisecondsSinceEpoch;

    final capture = resolve(dateTakenMs: shared, displayName: 'PXL_20261024_063110546.mp4');

    expect(capture!.utc, DateTime.utc(2026, 10, 24, 6, 31, 10, 546));
    expect(capture.uncertain, isFalse);
  });

  test('dateTakenWinsWhenItAgreesWithThePixelNameWithinADay', () {
    final taken = DateTime.utc(2026, 10, 24, 6, 31, 20).millisecondsSinceEpoch;

    final capture = resolve(dateTakenMs: taken, displayName: 'PXL_20261024_063110546.mp4');

    expect(capture!.utc, DateTime.utc(2026, 10, 24, 6, 31, 20));
  });

  // An edited or exported copy carries the time it was written, not when it was filmed.
  test('pixelNameBeatsTheFileOwnDate', () {
    final capture = resolve(
      embeddedUtc: DateTime.utc(2026, 11, 6, 13, 55, 55),
      displayName: 'PXL_20261024_063110546.mp4',
    );

    expect(capture!.utc, DateTime.utc(2026, 10, 24, 6, 31, 10, 546));
  });

  test('whatsAppNameIsUncertainNoon', () {
    final capture = resolve(displayName: 'VID-20261021-WA0003.mp4', fromWhatsApp: true);

    expect(localDateOf(capture!.utc, plusTwoHours), const LocalDate(2026, 10, 21));
    expect(capture.utc, DateTime.utc(2026, 10, 21, 10));
    expect(capture.uncertain, isTrue);
  });

  test('whatsAppNameStaysOnItsDayAcrossOffsets', () {
    for (final hours in <int>[-11, -5, 0, 1, 2, 9, 13]) {
      Duration offset(DateTime utc) => Duration(hours: hours);

      final capture = resolveCapture(
        dateTakenMs: null,
        embeddedUtc: null,
        displayName: 'IMG-20261231-WA0012.jpg',
        fromWhatsApp: false,
        offsetAt: offset,
      );

      expect(localDateOf(capture!.utc, offset), const LocalDate(2026, 12, 31), reason: '$hours');
      expect(capture.uncertain, isTrue);
    }
  });

  test('impossibleWhatsAppDateGivesNull', () {
    expect(resolve(displayName: 'IMG-20260231-WA0001.jpg'), isNull);
  });

  test('whatsAppWithEmbeddedDateIsTrusted', () {
    final taken = DateTime.utc(2026, 10, 21, 18).millisecondsSinceEpoch;

    final capture = resolve(
      dateTakenMs: taken,
      embeddedUtc: embedded,
      displayName: 'VID-20261021-WA0003.mp4',
      fromWhatsApp: true,
    );

    // The file's own date beats WhatsApp's datetaken, which is usually the receive time.
    expect(capture!.utc, embedded);
    expect(capture.uncertain, isFalse);
  });

  test('whatsAppDateTakenIsUncertain', () {
    final taken = DateTime.utc(2026, 10, 21, 18, 4, 5).millisecondsSinceEpoch;

    final capture = resolve(
      dateTakenMs: taken,
      displayName: 'VID-20261021-WA0003.mp4',
      fromWhatsApp: true,
    );

    expect(capture!.utc, DateTime.utc(2026, 10, 21, 18, 4, 5));
    expect(capture.uncertain, isTrue);
  });

  test('localTimeCameraNameUsesTheDeviceOffset', () {
    final photo = resolve(displayName: 'IMG_20261021_143000.jpg');
    final video = resolve(displayName: 'VID_20261021_143000_001.mp4');

    expect(photo!.utc, DateTime.utc(2026, 10, 21, 12, 30));
    expect(photo.uncertain, isFalse);
    expect(video!.utc, DateTime.utc(2026, 10, 21, 12, 30));
    expect(video.uncertain, isFalse);
  });

  test('localTimeCameraNameUsesTheOffsetOfItsOwnDay', () {
    // Winter time from 25 Oct 2026 on: +1 h after the switch, +2 h before.
    Duration berlin(DateTime utc) =>
        Duration(hours: utc.isBefore(DateTime.utc(2026, 10, 25, 1)) ? 2 : 1);

    final capture = resolveCapture(
      dateTakenMs: null,
      embeddedUtc: null,
      displayName: 'IMG_20261102_090000.jpg',
      fromWhatsApp: false,
      offsetAt: berlin,
    );

    expect(capture!.utc, DateTime.utc(2026, 11, 2, 8));
  });

  test('impossibleCameraNameDateGivesNull', () {
    expect(resolve(displayName: 'IMG_20261021_246000.jpg'), isNull);
  });

  test('cameraNameDoesNotBeatAKnownDate', () {
    final capture = resolve(embeddedUtc: embedded, displayName: 'IMG_20261021_143000.jpg');

    expect(capture!.utc, embedded);
  });

  test('googlePhotosDateTakenIsTrusted', () {
    final taken = DateTime.utc(2026, 10, 21, 18, 4, 5).millisecondsSinceEpoch;

    final capture = resolve(dateTakenMs: taken, displayName: 'video.mp4');

    expect(capture!.utc, DateTime.utc(2026, 10, 21, 18, 4, 5));
    expect(capture.uncertain, isFalse);
  });

  test('whatsAppSourceIsKnownByAuthorityOrName', () {
    expect(
      isWhatsAppSource(authority: 'com.whatsapp.provider.media', displayName: 'a.jpg'),
      isTrue,
    );
    expect(
      isWhatsAppSource(authority: 'com.whatsapp.w4b.provider.media', displayName: 'a.jpg'),
      isTrue,
    );
    expect(isWhatsAppSource(authority: null, displayName: 'IMG-20261021-WA0001.jpg'), isTrue);
    expect(isWhatsAppSource(authority: null, displayName: 'VID-20261021-WA0003.mp4'), isTrue);
    expect(isWhatsAppSource(authority: 'media', displayName: 'IMG_20261021_143000.jpg'), isFalse);
    expect(
      isWhatsAppSource(
        authority: 'com.google.android.apps.photos.contentprovider',
        displayName: 'PXL_20261021_055809903.mp4',
      ),
      isFalse,
    );
  });
}
