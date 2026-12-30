import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app/share/motion_photo.dart';
import 'package:flutter_test/flutter_test.dart';

const String XMP_HEADER = 'http://ns.adobe.com/xap/1.0/\u0000';

/// `00 00 00 18 ftyp mp42` plus filler, like the start of an MP4.
final List<int> fakeMp4 = <int>[
  0x00, 0x00, 0x00, 0x18, //
  ...ascii.encode('ftypmp42'),
  ...List<int>.generate(16, (index) => index + 1),
];

/// SOI, an APP1 XMP segment, EOI, then [trailer].
Uint8List jpegWithXmp(String xmp, List<int> trailer) {
  final payload = <int>[...latin1.encode(XMP_HEADER), ...utf8.encode(xmp)];
  final segmentLength = payload.length + 2;
  return Uint8List.fromList(<int>[
    0xFF, 0xD8, //
    0xFF, 0xE1, segmentLength >> 8, segmentLength & 0xFF, ...payload, //
    0xFF, 0xD9, //
    ...trailer,
  ]);
}

String containerXmp(int videoLength) =>
    '<x:xmpmeta><rdf:Description><Container:Directory><rdf:Seq>'
    '<rdf:li><Container:Item Item:Mime="image/jpeg" Item:Semantic="Primary" '
    'Item:Length="0"/></rdf:li>'
    '<rdf:li><Container:Item Item:Mime="video/mp4" Item:Semantic="MotionPhoto" '
    'Item:Length="$videoLength" Item:Padding="0"/></rdf:li>'
    '</rdf:Seq></Container:Directory></rdf:Description></x:xmpmeta>';

void main() {
  test('containerDirectoryGivesVideoStart', () {
    final jpeg = jpegWithXmp(containerXmp(fakeMp4.length), fakeMp4);

    expect(embeddedVideoStart(jpeg), jpeg.length - fakeMp4.length);
  });

  test('microVideoOffsetGivesVideoStart', () {
    final jpeg = jpegWithXmp(
      '<rdf:Description GCamera:MicroVideo="1" GCamera:MicroVideoOffset="${fakeMp4.length}"/>',
      fakeMp4,
    );

    expect(embeddedVideoStart(jpeg), jpeg.length - fakeMp4.length);
  });

  test('trailingFtypIsTheFallback', () {
    final jpeg = jpegWithXmp('<x:xmpmeta/>', <int>[1, 2, 3, ...fakeMp4]);

    expect(embeddedVideoStart(jpeg), jpeg.length - fakeMp4.length);
  });

  test('ftypBeforeTheJpegEndIsNotAVideo', () {
    // An ftyp-looking box inside the XMP must not count; only bytes after EOI do.
    final jpeg = jpegWithXmp('<x:xmpmeta>${String.fromCharCodes(fakeMp4)}</x:xmpmeta>', <int>[]);

    expect(embeddedVideoStart(jpeg), isNull);
  });

  test('plainPhotoGivesNull', () {
    expect(embeddedVideoStart(jpegWithXmp('<x:xmpmeta/>', <int>[])), isNull);
    expect(embeddedVideoStart(Uint8List.fromList(<int>[1, 2, 3, 4, 5])), isNull);
  });

  test('lengthLargerThanFileGivesNull', () {
    final jpeg = jpegWithXmp(containerXmp(1000000), fakeMp4);

    expect(embeddedVideoStart(jpeg), isNull);
  });

  test('wrongLengthFallsBackToTheFtypSearch', () {
    final jpeg = jpegWithXmp(containerXmp(5), fakeMp4);

    expect(embeddedVideoStart(jpeg), jpeg.length - fakeMp4.length);
  });

  test('scanDataBeforeEoiIsSkipped', () {
    // SOI, SOS with a stuffed 0xFF in the scan, EOI, video.
    final jpeg = Uint8List.fromList(<int>[
      0xFF,
      0xD8,
      0xFF,
      0xDA,
      0x00,
      0x02,
      0x11,
      0xFF,
      0x00,
      0x12,
      0xFF,
      0xD9,
      ...fakeMp4,
    ]);

    expect(embeddedVideoStart(jpeg), jpeg.length - fakeMp4.length);
  });

  group('extractMotionVideo', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('motion_photo_test');
    });

    tearDown(() async {
      await dir.delete(recursive: true);
    });

    test('extractWritesExactlyTheVideoBytes', () async {
      final jpeg = jpegWithXmp(containerXmp(fakeMp4.length), fakeMp4);
      final jpegFile = await File('${dir.path}/photo.jpg').writeAsBytes(jpeg);
      final videoPath = '${dir.path}/photo.mp4';

      final found = await extractMotionVideo(jpegFile.path, videoPath);

      expect(found, isTrue);
      expect(await File(videoPath).readAsBytes(), fakeMp4);
      expect(await jpegFile.readAsBytes(), jpeg);
    });

    test('plainPhotoWritesNothing', () async {
      final jpegFile = await File('${dir.path}/photo.jpg')
          .writeAsBytes(jpegWithXmp('<x:xmpmeta/>', <int>[]));
      final videoPath = '${dir.path}/photo.mp4';

      expect(await extractMotionVideo(jpegFile.path, videoPath), isFalse);
      expect(File(videoPath).existsSync(), isFalse);
    });
  });
}
