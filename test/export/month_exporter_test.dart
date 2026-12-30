import 'dart:io';

import 'package:app/app/app_channel.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/export/month_exporter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';

class _FakeSharer implements VideoSharer {
  ShareOutcome outcome = ShareOutcome.shared;
  Object? failure;
  int saves = 0;

  @override
  Future<ShareOutcome> share(File video, {required String fileName}) async {
    return outcome;
  }

  @override
  Future<void> saveToGallery(File video) async {
    final error = failure;
    if (error != null) {
      throw error;
    }
    saves++;
  }
}

class _MockRepository extends Mock implements MonthRepository {}

final DateTime testNow = DateTime.utc(2026, 11, 3, 18, 30);

void main() {
  late _FakeSharer sharer;
  late _MockRepository repository;
  late MonthExporter exporter;
  final video = File('/out/month.mp4');

  setUpAll(() {
    registerFallbackValue(ExportKind.share);
    registerFallbackValue(testNow);
  });

  setUp(() {
    sharer = _FakeSharer();
    repository = _MockRepository();
    when(
      () => repository.markExported(
        any(),
        kind: any(named: 'kind'),
        at: any(named: 'at'),
      ),
    ).thenAnswer((_) async {});
    exporter = MonthExporter(sharer, repository, () => testNow);
  });

  test('shareMarksExportedOnlyWhenShared', () async {
    final shared = await exporter.share(monthId: 7, video: video, fileName: 'a.mp4');
    expect(shared, ShareOutcome.shared);
    verify(() => repository.markExported(7, kind: ExportKind.share, at: testNow)).called(1);

    sharer.outcome = ShareOutcome.dismissed;
    final dismissed = await exporter.share(monthId: 7, video: video, fileName: 'a.mp4');

    expect(dismissed, ShareOutcome.dismissed);
    verifyNoMoreInteractions(repository);
  });

  test('saveToPhoneMarksExported', () async {
    await exporter.saveToPhone(monthId: 3, video: video);

    expect(sharer.saves, 1);
    verify(() => repository.markExported(3, kind: ExportKind.save, at: testNow)).called(1);
  });

  test('shareRecordsAShareAndSaveRecordsASave', () async {
    await exporter.share(monthId: 7, video: video, fileName: 'a.mp4');
    await exporter.saveToPhone(monthId: 7, video: video);

    verifyInOrder(<void Function()>[
      () => repository.markExported(7, kind: ExportKind.share, at: testNow),
      () => repository.markExported(7, kind: ExportKind.save, at: testNow),
    ]);
  });

  test('saveFailureDoesNotMarkExported', () async {
    sharer.failure = const ExportFailedException('no space');

    await expectLater(
      exporter.saveToPhone(monthId: 3, video: video),
      throwsA(isA<ExportFailedException>()),
    );

    verifyNever(
      () => repository.markExported(
        any(),
        kind: any(named: 'kind'),
        at: any(named: 'at'),
      ),
    );
  });

  test('namesFile', () async {
    await initializeDateFormatting('en_US');

    expect(videoFileName('Child A', 2026, 10, 'en_US'), 'Child A – October 2026.mp4');
  });

  group('videoFileName', () {
    setUp(() async => initializeDateFormatting('en_US'));

    test('sanitizesPathHostileChildName', () {
      expect(videoFileName('A/B', 2026, 10, 'en_US'), 'A_B – October 2026.mp4');
    });

    test('rejectsTraversal', () {
      final name = videoFileName('../x', 2026, 10, 'en_US');

      expect(name, isNot(contains('/')));
      expect(name, isNot(startsWith('..')));
    });

    test('emptyNameFallsBack', () {
      expect(videoFileName('  ', 2026, 10, 'en_US'), 'Child – October 2026.mp4');
    });
  });

  group('PlatformVideoSharer', () {
    final missing = File('/nonexistent/month.mp4');

    test('shareReportsMissingFile', () async {
      await expectLater(
        () => const PlatformVideoSharer().share(missing, fileName: 'a.mp4'),
        throwsA(isA<ExportFailedException>()),
      );
    });

    group('share', () {
      const channel = MethodChannel(APP_CHANNEL);
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      late Directory dir;
      late File video;

      setUp(() {
        TestWidgetsFlutterBinding.ensureInitialized();
        dir = Directory.systemTemp.createTempSync('platform_sharer_test');
        video = File('${dir.path}/render.mp4')..writeAsStringSync('video');
      });

      tearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        dir.deleteSync(recursive: true);
      });

      void answer(Object? Function(MethodCall call) reply) {
        messenger.setMockMethodCallHandler(channel, (call) async => reply(call));
      }

      test('handsTheVideoToTheAppsOwnShareSheet', () async {
        MethodCall? received;
        answer((call) {
          received = call;
          return SHARE_RESULT_SHARED;
        });

        final outcome = await const PlatformVideoSharer().share(video, fileName: 'Tom – Oct.mp4');

        expect(outcome, ShareOutcome.shared);
        expect(received!.method, 'shareVideo');
        expect(received!.arguments, <String, Object?>{
          'path': video.path,
          'fileName': 'Tom – Oct.mp4',
          'mimeType': 'video/mp4',
        });
      });

      test('aClosedSheetIsDismissed', () async {
        answer((call) => SHARE_RESULT_DISMISSED);

        expect(
          await const PlatformVideoSharer().share(video, fileName: 'a.mp4'),
          ShareOutcome.dismissed,
        );
      });

      test('aSheetThatCannotOpenFails', () async {
        answer((call) => throw PlatformException(code: 'NO_SHARE_TARGET', message: 'none'));

        await expectLater(
          () => const PlatformVideoSharer().share(video, fileName: 'a.mp4'),
          throwsA(isA<ExportFailedException>()),
        );
      });

      test('anUnknownAnswerFails', () async {
        answer((call) => 'maybe');

        await expectLater(
          () => const PlatformVideoSharer().share(video, fileName: 'a.mp4'),
          throwsA(isA<ExportFailedException>()),
        );
      });
    });

    test('saveReportsMissingFile', () async {
      await expectLater(
        () => const PlatformVideoSharer().saveToGallery(missing),
        throwsA(isA<ExportFailedException>()),
      );
    });
  });
}
