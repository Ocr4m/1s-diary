import 'dart:io';
import 'dart:typed_data';

import 'package:app/domain/media_item.dart';
import 'package:app/import/media_analyzer.dart';
import 'package:app/import/media_store.dart';
import 'package:app/share/share_importer.dart';
import 'package:app/share/share_source.dart';
import 'package:flutter_test/flutter_test.dart';

const int DATE_TAKEN_MS = 1792475409000;
const String VIDEO_NAME = 'PXL_20261020_054952254.mp4';
const String PHOTO_NAME = 'PXL_20261020_054952254.jpg';
const String GALLERY_AUTHORITY = 'media';
const String WHATSAPP_AUTHORITY = 'com.whatsapp.provider.media';
const String WHATSAPP_VIDEO_NAME = 'VID-20261021-WA0003.mp4';
const int DURATION_MS = 3000;
const VideoAnalysis VIDEO_ANALYSIS = VideoAnalysis(
  durationMs: DURATION_MS,
  displayWidth: 1080,
  displayHeight: 1920,
  scores: <double>[0.1, 0.2],
);
const ImageSize IMAGE_SIZE = ImageSize(displayWidth: 3000, displayHeight: 4000);

/// A JPEG (SOI, EOI) followed by a 16-byte MP4 `ftyp` box, like a motion photo without XMP.
final Uint8List motionBytes = Uint8List.fromList(<int>[
  0xFF, 0xD8, 0xFF, 0xD9, //
  0, 0, 0, 16, 0x66, 0x74, 0x79, 0x70, 0x69, 0x73, 0x6F, 0x6D, 0, 0, 0, 0,
]);
final Uint8List plainBytes = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xD9]);

/// An MP4's first box: size 16, `ftyp`, brand `isom`.
final Uint8List videoBytes = Uint8List.fromList(<int>[
  0, 0, 0, 16, 0x66, 0x74, 0x79, 0x70, 0x69, 0x73, 0x6F, 0x6D, 0, 0, 0, 0, //
]);

/// A HEIC's first box, also `ftyp` but with the image brand `heic`.
final Uint8List heicBytes = Uint8List.fromList(<int>[
  0, 0, 0, 16, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63, 0, 0, 0, 0, //
]);

/// `%PDF-1.4`.
final Uint8List pdfBytes = Uint8List.fromList(<int>[
  0x25,
  0x50,
  0x44,
  0x46,
  0x2D,
  0x31,
  0x2E,
  0x34,
]);

/// A fixed device offset, so local-time names convert the same on every test machine.
Duration plusTwoHours(DateTime utc) => const Duration(hours: 2);

class FakeSource implements ShareSource {
  final Map<Uri, SharedItemInfo> infos = <Uri, SharedItemInfo>{};
  final Map<Uri, Uint8List> bytes = <Uri, Uint8List>{};
  final Set<Uri> failingCopies = <Uri>{};
  final Set<Uri> copiesWithoutRoom = <Uri>{};
  final Set<Uri> failingDescribes = <Uri>{};
  final List<Uri> copied = <Uri>[];

  Uri add(
    String name, {
    String? mime,
    int? dateTakenMs = DATE_TAKEN_MS,
    Uint8List? content,
    String authority = GALLERY_AUTHORITY,
  }) {
    final uri = Uri.parse('content://$authority/$name');
    infos[uri] = SharedItemInfo(
      displayName: name,
      mimeType: mime,
      dateTakenMs: dateTakenMs,
      authority: authority,
    );
    bytes[uri] = content ?? plainBytes;
    return uri;
  }

  @override
  Future<SharedItemInfo> describe(Uri uri) async {
    if (failingDescribes.contains(uri)) {
      throw const ShareCopyException('cannot read item');
    }
    return infos[uri]!;
  }

  @override
  Future<int> copy(Uri uri, String destPath) async {
    copied.add(uri);
    if (failingCopies.contains(uri)) {
      throw const ShareCopyException('copy broke');
    }
    if (copiesWithoutRoom.contains(uri)) {
      throw const ShareStorageFullException('ENOSPC');
    }
    File(destPath).writeAsBytesSync(bytes[uri]!);
    return bytes[uri]!.length;
  }

  @override
  Future<List<Uri>> takePending() async => <Uri>[];

  @override
  Stream<void> get arrivals => const Stream<void>.empty();
}

class FakeAnalyzer implements MediaAnalyzer {
  DateTime? embedded;

  /// When true, [analyzeVideo] fails like a video the decoder can't read.
  bool failVideos = false;
  final List<String> embeddedPaths = <String>[];
  final List<(String, String, int, int)> frames = <(String, String, int, int)>[];

  @override
  Future<VideoAnalysis> analyzeVideo(String path) async {
    if (failVideos) {
      throw MediaAnalysisException('decoder crashed on $path');
    }
    return VIDEO_ANALYSIS;
  }

  @override
  Future<ImageSize> probeImage(String path) async => IMAGE_SIZE;

  @override
  Future<void> writeFrame(
    String path,
    String destPath, {
    required int atMs,
    required int heightPx,
  }) async {
    frames.add((path, destPath, atMs, heightPx));
    File(destPath).writeAsBytesSync(plainBytes);
  }

  @override
  Future<DateTime?> embeddedCaptureTime(String path) async {
    embeddedPaths.add(path);
    return embedded;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('$invocation');
}

void main() {
  late Directory root;
  late MediaStore store;
  late FakeSource source;
  late FakeAnalyzer analyzer;
  late ShareImporter importer;

  setUp(() {
    root = Directory.systemTemp.createTempSync('share_importer_test');
    store = MediaStore(root);
    source = FakeSource();
    analyzer = FakeAnalyzer();
    importer = ShareImporter(source, analyzer, store, offsetAt: plusTwoHours);
  });

  tearDown(() {
    root.deleteSync(recursive: true);
  });

  Future<ImportProgress> run(List<Uri> uris) => importer.import(uris).last;

  Future<List<String>> leftoverFolders() async {
    final names = await store.folderNames();
    return <String>[
      for (final name in names)
        if (name != INCOMING_FOLDER) name,
    ];
  }

  test('videoIsCopiedAnalyzedAndGetsAFrameStill', () async {
    final uri = source.add(VIDEO_NAME, mime: 'video/mp4', content: videoBytes);

    final result = await run(<Uri>[uri]);

    final item = result.imported.single;
    final key = shareKey(DateTime.utc(2026, 10, 20, 5, 50, 9), VIDEO_NAME);
    expect(item.kind, MediaKind.video);
    expect(item.key, key);
    expect(item.videoPath, store.videoPathFor(key));
    expect(File(store.videoPathFor(key)).readAsBytesSync(), videoBytes);
    expect(item.durationMs, DURATION_MS);
    expect(item.width, 1080);
    expect(analyzer.frames.single.$3, DURATION_MS ~/ 2);
    expect(analyzer.frames.single.$2, store.stillPathFor(key));
    expect(await store.hasFiles(key), isTrue);
    expect(File(store.incomingPathFor(0, VIDEO_NAME)).existsSync(), isFalse);
  });

  test('mpegMimeIsStillAVideo', () async {
    final uri = source.add(VIDEO_NAME, mime: 'video/mpeg', content: videoBytes);

    final result = await run(<Uri>[uri]);

    expect(result.imported.single.kind, MediaKind.video);
  });

  test('videoWithoutMimeIsKnownByItsBytes', () async {
    for (final mime in <String?>[null, 'application/octet-stream', 'image/jpeg']) {
      final name = 'clip-${mime ?? 'none'}.mp4'.replaceAll('/', '-');
      final uri = source.add(name, mime: mime, content: videoBytes);

      final result = await run(<Uri>[uri]);

      expect(result.imported.single.kind, MediaKind.video, reason: '$mime');
      expect(File(result.imported.single.videoPath!).readAsBytesSync(), videoBytes);
    }
  });

  test('jpegWithoutMimeIsAPhotoOrMotionPhotoByItsBytes', () async {
    final plain = source.add('plain.jpg', content: plainBytes);
    final moving = source.add(PHOTO_NAME, mime: 'application/octet-stream', content: motionBytes);

    final result = await run(<Uri>[plain, moving]);

    expect(result.imported.map((item) => item.kind), <MediaKind>[
      MediaKind.photo,
      MediaKind.motionPhoto,
    ]);
  });

  test('heicIsAPhotoDespiteItsFtypBox', () async {
    final uri = source.add('IMG_1.heic', mime: 'image/heic', content: heicBytes);

    final result = await run(<Uri>[uri]);

    expect(result.imported.single.kind, MediaKind.photo);
  });

  test('pdfWithoutMimeIsUnsupportedAndLeavesNothing', () async {
    final uri = source.add('doc.pdf', content: pdfBytes);

    final result = await run(<Uri>[uri]);

    expect(result.imported, isEmpty);
    expect(result.failed.single.filename, 'doc.pdf');
    expect(result.failed.single.reason, ImportFailureReason.unsupported);
    expect(await leftoverFolders(), isEmpty);
    expect(File(store.incomingPathFor(0, 'doc.pdf')).existsSync(), isFalse);
  });

  test('motionPhotoGetsItsVideoCutOut', () async {
    final uri = source.add(PHOTO_NAME, mime: 'image/jpeg', content: motionBytes);

    final result = await run(<Uri>[uri]);

    final item = result.imported.single;
    expect(item.kind, MediaKind.motionPhoto);
    expect(File(item.videoPath!).lengthSync(), 16);
    expect(File(item.stillPath).readAsBytesSync(), motionBytes);
    expect(item.durationMs, DURATION_MS);
    expect(analyzer.frames, isEmpty);
  });

  test('plainPhotoIsAPhoto', () async {
    final uri = source.add(PHOTO_NAME, mime: 'image/jpeg');

    final result = await run(<Uri>[uri]);

    final item = result.imported.single;
    expect(item.kind, MediaKind.photo);
    expect(item.videoPath, isNull);
    expect(item.width, 3000);
    expect(item.durationMs, 0);
  });

  test('keyUsesDateTakenAndName', () async {
    final uri = source.add(VIDEO_NAME, mime: 'video/mp4', content: videoBytes);

    final result = await run(<Uri>[uri]);

    expect(result.imported.single.key, 'sh:1792475409000|PXL_20261020_054952254.mp4');
    expect(result.imported.single.createTimeUtc, DateTime.utc(2026, 10, 20, 5, 50, 9));
  });

  test('missingDateTakenFallsBackToEmbeddedThenName', () async {
    final embedded = source.add('a.jpg', mime: 'image/jpeg', dateTakenMs: null);
    analyzer.embedded = DateTime.utc(2026, 1, 2, 3, 4, 5);
    final first = await run(<Uri>[embedded]);
    analyzer.embedded = null;
    final named = source.add(PHOTO_NAME, mime: 'image/jpeg', dateTakenMs: null);
    final second = await run(<Uri>[named]);

    expect(first.imported.single.createTimeUtc, DateTime.utc(2026, 1, 2, 3, 4, 5));
    expect(second.imported.single.createTimeUtc, DateTime.utc(2026, 10, 20, 5, 49, 52, 254));
  });

  test('embeddedDateIsReadFromAFileWithTheSharedExtension', () async {
    // The native side only gives up early on a dateless image when it sees an image extension.
    final uri = source.add('IMG_0002.JPG', mime: 'image/jpeg', dateTakenMs: null);

    await run(<Uri>[uri]);

    expect(analyzer.embeddedPaths.single, endsWith('.jpg'));
  });

  test('noDateAnywhereIsReportedAndNotImported', () async {
    final uri = source.add('IMG_0001.jpg', mime: 'image/jpeg', dateTakenMs: null);

    final result = await run(<Uri>[uri]);

    expect(result.imported, isEmpty);
    expect(result.failed.single.filename, 'IMG_0001.jpg');
    expect(result.failed.single.reason, ImportFailureReason.noCaptureDate);
    expect(await leftoverFolders(), isEmpty);
    expect(File(store.incomingPathFor(0, 'IMG_0001.jpg')).existsSync(), isFalse);
  });

  test('knownKeyIsReusedWithoutCopying', () async {
    final uri = source.add(PHOTO_NAME, mime: 'image/jpeg', content: motionBytes);
    await run(<Uri>[uri]);
    source.copied.clear();

    final again = await run(<Uri>[uri]);

    expect(source.copied, isEmpty);
    expect(again.imported.single.kind, MediaKind.motionPhoto);
    expect(again.imported.single.durationMs, DURATION_MS);
  });

  test('reusedVideoAndPhotoKeepTheirKinds', () async {
    final video = source.add(VIDEO_NAME, mime: 'video/mp4', content: videoBytes);
    final photo = source.add('p.jpg', mime: 'image/jpeg', dateTakenMs: DATE_TAKEN_MS + 1000);
    await run(<Uri>[video, photo]);
    source.copied.clear();

    final again = await run(<Uri>[video, photo]);

    expect(source.copied, isEmpty);
    expect(again.imported.map((item) => item.kind), <MediaKind>[MediaKind.video, MediaKind.photo]);
  });

  test('failedCopyLeavesNoFolderAndOthersContinue', () async {
    final broken = source.add('broken.mp4', mime: 'video/mp4', content: videoBytes);
    final fine = source.add(PHOTO_NAME, mime: 'image/jpeg');
    source.failingCopies.add(broken);

    final result = await run(<Uri>[broken, fine]);

    expect(result.failed.single.filename, 'broken.mp4');
    expect(result.failed.single.reason, ImportFailureReason.unreadable);
    expect(result.imported.single.filename, PHOTO_NAME);
    expect(await leftoverFolders(), hasLength(1));
  });

  test('aCopyThatFillsTheDeviceIsNotBlamedOnTheSharingApp', () async {
    final tooBig = source.add('big.mp4', mime: 'video/mp4', content: videoBytes);
    source.copiesWithoutRoom.add(tooBig);

    final result = await run(<Uri>[tooBig]);

    expect(result.failed.single.reason, ImportFailureReason.unsavable);
    expect(await leftoverFolders(), isEmpty);
  });

  test('describeFailureIsThatItemsFailure', () async {
    final broken = source.add('broken.jpg', mime: 'image/jpeg');
    final fine = source.add(PHOTO_NAME, mime: 'image/jpeg');
    source.failingDescribes.add(broken);

    final result = await run(<Uri>[broken, fine]);

    expect(result.failed.single.reason, ImportFailureReason.unreadable);
    expect(result.imported, hasLength(1));
  });

  test('analysisFailureIsSaidPlainly', () async {
    final uri = source.add(VIDEO_NAME, mime: 'video/mp4', content: videoBytes);
    analyzer.failVideos = true;

    final result = await run(<Uri>[uri]);

    expect(result.failed.single.reason, ImportFailureReason.unanalyzable);
    expect(await leftoverFolders(), isEmpty);
  });

  test('progressIsReportedPerItem', () async {
    final a = source.add('a.jpg', mime: 'image/jpeg');
    final b = source.add('b.jpg', mime: 'image/jpeg', dateTakenMs: DATE_TAKEN_MS + 1);

    final progress = await importer.import(<Uri>[a, b]).toList();

    expect(progress.map((step) => step.done), <int>[0, 1, 2]);
    expect(progress.every((step) => step.total == 2), isTrue);
    expect(progress.last.imported, hasLength(2));
  });

  test('unsupportedMimeIsReported', () async {
    final uri = source.add('doc.pdf', mime: 'application/pdf');

    final result = await run(<Uri>[uri]);

    expect(result.failed.single.filename, 'doc.pdf');
    expect(result.failed.single.reason, ImportFailureReason.unsupported);
    expect(source.copied, isEmpty);
    expect(await leftoverFolders(), isEmpty);
  });

  test('whatsAppShareImportsUncertain', () async {
    final uri = source.add(
      WHATSAPP_VIDEO_NAME,
      mime: 'video/mp4',
      dateTakenMs: null,
      content: videoBytes,
      authority: WHATSAPP_AUTHORITY,
    );

    final result = await run(<Uri>[uri]);

    final item = result.imported.single;
    // Noon local (+2 h) on the day in the name.
    final noon = DateTime.utc(2026, 10, 21, 10);
    expect(item.createTimeUtc, noon);
    expect(item.key, shareKey(noon, WHATSAPP_VIDEO_NAME));
    expect(item.dateUncertain, isTrue);
  });

  test('whatsAppDateTakenWithoutEmbeddedDateImportsUncertain', () async {
    final uri = source.add(
      'clip.mp4',
      mime: 'video/mp4',
      content: videoBytes,
      authority: WHATSAPP_AUTHORITY,
    );

    final result = await run(<Uri>[uri]);

    expect(result.imported.single.createTimeUtc, DateTime.utc(2026, 10, 20, 5, 50, 9));
    expect(result.imported.single.dateUncertain, isTrue);
  });

  test('whatsAppItemWithEmbeddedDateImportsTrusted', () async {
    final uri = source.add(
      WHATSAPP_VIDEO_NAME,
      mime: 'video/mp4',
      content: videoBytes,
      authority: WHATSAPP_AUTHORITY,
    );
    analyzer.embedded = DateTime.utc(2026, 10, 19, 7, 1, 2);

    final result = await run(<Uri>[uri]);

    // WhatsApp's datetaken is no reason to skip the file's own date, which beats it.
    expect(analyzer.embeddedPaths, hasLength(1));
    expect(result.imported.single.createTimeUtc, DateTime.utc(2026, 10, 19, 7, 1, 2));
    expect(result.imported.single.dateUncertain, isFalse);
  });

  test('reusedWhatsAppItemStaysUncertain', () async {
    final uri = source.add(
      WHATSAPP_VIDEO_NAME,
      mime: 'video/mp4',
      dateTakenMs: null,
      content: videoBytes,
      authority: WHATSAPP_AUTHORITY,
    );
    await run(<Uri>[uri]);

    final again = await run(<Uri>[uri]);

    expect(again.imported.single.dateUncertain, isTrue);
    expect(await leftoverFolders(), hasLength(1));
  });

  test('galleryShareImportsTrusted', () async {
    final uri = source.add('IMG_20261021_143000.jpg', mime: 'image/jpeg');

    final result = await run(<Uri>[uri]);

    expect(result.imported.single.createTimeUtc, DateTime.utc(2026, 10, 20, 5, 50, 9));
    expect(result.imported.single.dateUncertain, isFalse);
    expect(analyzer.embeddedPaths, isEmpty);
  });

  test('localTimeCameraNameImportsTrustedWithoutOtherDates', () async {
    final uri = source.add('IMG_20261021_143000.jpg', mime: 'image/jpeg', dateTakenMs: null);

    final result = await run(<Uri>[uri]);

    expect(result.imported.single.createTimeUtc, DateTime.utc(2026, 10, 21, 12, 30));
    expect(result.imported.single.dateUncertain, isFalse);
  });

  test('pixelNameOverrideIsReusedWithoutCopying', () async {
    // datetaken is days after the Pixel name, so the key is built from the name.
    final shared = DateTime.utc(2026, 11, 6, 13, 55, 55).millisecondsSinceEpoch;
    final uri = source.add(VIDEO_NAME, mime: 'video/mp4', dateTakenMs: shared, content: videoBytes);
    final first = await run(<Uri>[uri]);
    source.copied.clear();

    final again = await run(<Uri>[uri]);

    expect(again.imported.single.key, first.imported.single.key);
    expect(source.copied, isEmpty);
  });
}
