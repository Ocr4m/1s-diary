import 'dart:async';
import 'dart:io';

import 'package:app/app/app_channel.dart';
import 'package:app/app/app_settings.dart';
import 'package:app/app/providers.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/date_label.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/export/month_exporter.dart';
import 'package:app/render/render_service.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/render_controls.dart';
import 'package:app/ui/render_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/fixtures.dart';
import 'fakes.dart';

const int MONTH_ID = 7;
const int CHILD_ID = 1;
const String FILE_NAME = 'Mia – October 2026.mp4';
const String OUTPUT_PATH = '${FakeRenderFiles.RENDERS_ROOT}/$MONTH_ID/$FILE_NAME';
const String PART_PATH = '$OUTPUT_PATH.part';
const String OLD_OUTPUT_PATH = '${FakeRenderFiles.RENDERS_ROOT}/$MONTH_ID/Mia – Oktober 2026.mp4';

/// The locale a test app runs in; the render's date labels follow it.
const String TEST_LOCALE = 'en-US';

/// A day after the test's October, so the month is over unless a test says otherwise.
final DateTime afterTheMonth = DateTime(2026, 11, 10, 20);

MonthSummary summaryOf(
  MonthStatus status, {
  String? outputPath,
  DateTime? lastExportAt,
  ExportKind? lastExportKind,
}) {
  return MonthSummary(
    id: MONTH_ID,
    childId: CHILD_ID,
    year: YEAR,
    month: MONTH,
    status: status,
    filledCount: 2,
    itemCount: 2,
    dayCount: 31,
    storageBytes: 5 * BYTES_PER_MB,
    exportCount: 0,
    outputPath: outputPath,
    lastExportAt: lastExportAt,
    lastExportKind: lastExportKind,
  );
}

/// A photo on the 3rd and a video on the 5th; no other day is filled.
MonthPlan twoDayPlan() {
  return build(<MediaItem>[
    item('photo-3', at(3), MediaKind.photo),
    item('video-5', at(5), MediaKind.video),
  ]);
}

MonthPlan emptyPlan() => build(const <MediaItem>[]);

/// A video on the 3rd whose file is missing, which no render can fix.
MonthPlan planWithLostVideo() {
  return build(<MediaItem>[
    MediaItem(
      key: 'lost',
      createTimeUtc: at(3),
      kind: MediaKind.video,
      filename: 'lost.mp4',
      width: DEFAULT_WIDTH,
      height: DEFAULT_HEIGHT,
      durationMs: DEFAULT_VIDEO_DURATION_MS,
      scores: const <double>[],
      videoPath: null,
      stillPath: '/media/lost.jpg',
    ),
  ]);
}

void main() {
  late FakeMonthRepository repository;
  late FakeRenderService renderService;
  late FakeMonthExporter exporter;
  late FakeRenderFiles files;
  late FakeClipPlayers players;
  late FakeAppChannel appChannel;

  setUp(() {
    renderService = FakeRenderService();
    exporter = FakeMonthExporter();
    files = FakeRenderFiles();
    players = FakeClipPlayers();
    appChannel = FakeAppChannel();
  });

  /// Opens the render screen on top of a start page, so that leaving it can be tested.
  Future<void> pumpRender(
    WidgetTester tester, {
    MonthStatus status = MonthStatus.draft,
    String? outputPath,
    DateTime? lastExportAt,
    ExportKind? lastExportKind,
    MonthPlan? plan,
    DateTime? now,
    AppSettings? settings,
    Future<void> Function(ProviderContainer container)? beforeOpening,
  }) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_ID, name: 'Mia')],
      months: <int, List<MonthSummary>>{
        CHILD_ID: <MonthSummary>[
          summaryOf(
            status,
            outputPath: outputPath,
            lastExportAt: lastExportAt,
            lastExportKind: lastExportKind,
          ),
        ],
      },
      plans: <int, MonthPlan>{MONTH_ID: plan ?? twoDayPlan()},
    );
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          renderServiceProvider.overrideWithValue(renderService),
          monthExporterProvider.overrideWithValue(exporter),
          renderFilesProvider.overrideWithValue(files),
          clipPlayerFactoryProvider.overrideWithValue(players.create),
          appChannelProvider.overrideWithValue(appChannel),
          clockProvider.overrideWithValue(() => now ?? afterTheMonth),
        ],
        settings: settings,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const RenderScreen(monthId: MONTH_ID)),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await beforeOpening?.call(ProviderScope.containerOf(tester.element(find.text('Open'))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  ButtonStyleButton button(WidgetTester tester, String label) {
    return tester.widget<ButtonStyleButton>(
      find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>()),
    );
  }

  testWidgets('aRenderDuringTheWindowSettlesItFirst', (tester) async {
    late ProviderContainer container;
    await pumpRender(
      tester,
      beforeOpening: (opening) async {
        container = opening;
        repository.callLog = <String>[];
        // The parent removed something just before opening the render.
        await container
            .read(undoWindowProvider.notifier)
            .perform(
              childIds: {CHILD_ID},
              action: (repository) => repository.openMonth(CHILD_ID, YEAR, 9),
            );
      },
    );

    // Ended before the new render is recorded, so no undo can put back the month without it.
    expect(repository.callLog, containsAllInOrder(<String>['release', 'markRendered']));
    expect(container.read(undoWindowProvider), isFalse);
    expect(await container.read(undoWindowProvider.notifier).undo(), isFalse);
  });

  testWidgets('rendersThenEnablesExport', (tester) async {
    renderService.gate = Completer<void>();
    await pumpRender(tester);

    expect(find.text('100%'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(bar.value, 1);
    expect(repository.rendered, isEmpty);
    expect(find.text('Share…'), findsNothing);

    renderService.gate!.complete();
    await tester.pumpAndSettle();

    expect(repository.rendered, <(int, String)>[(MONTH_ID, OUTPUT_PATH)]);
    expect(files.prepared, <String>[OUTPUT_PATH]);
    expect(files.published, <String>[OUTPUT_PATH]);
    final request = renderService.requests.single;
    expect(request.outputPath, PART_PATH);
    expect(request.segments.map((segment) => segment.label), <String>[
      dateLabel(d(3), TEST_LOCALE),
      dateLabel(d(5), TEST_LOCALE),
    ]);
    expect(button(tester, 'Share…').onPressed, isNotNull);
    expect(button(tester, 'Save to device').onPressed, isNotNull);
    expect(find.text('Back to edit'), findsOneWidget);
  });

  testWidgets('theRenderRunsAsBackgroundWorkThatSaysWhatIsBeingMade', (tester) async {
    await pumpRender(tester);

    expect(appChannel.backgroundWork, <String>['start:render', 'finish:true']);
    expect(appChannel.backgroundProgress, <double>[0.5, 1]);
    final notice = appChannel.workNotices.single;
    expect(notice.title, 'Mia · October 2026');
    expect(notice.progressText, en.renderRendering);
    expect(notice.doneTitle, en.renderReady('October 2026'));
    expect(notice.doneText, en.renderNotificationDone);
    expect(notice.failedText, en.renderNotificationFailed);
    expect(notice.progressChannelName, en.workProgressChannel);
    expect(notice.resultChannelName, en.workResultChannel);
  });

  testWidgets('aFailedRenderEndsItsBackgroundWorkAsFailed', (tester) async {
    renderService = FakeRenderService(
      failures: const <RenderFailedException>[RenderFailedException('boom')],
    );
    await pumpRender(tester);

    expect(appChannel.backgroundWork, <String>['start:render', 'finish:false']);
  });

  testWidgets('theFirstRenderAsksOnceToShowNotifications', (tester) async {
    final settings = FakeAppSettings(hintsSeen: true);
    await pumpRender(tester, settings: settings);

    expect(appChannel.notificationPermissionRequests, 1);
    expect(settings.notificationPermissionAsked, isTrue);

    await tester.tap(find.byTooltip('Render again'));
    await tester.pumpAndSettle();

    expect(renderService.requests, hasLength(2));
    expect(appChannel.notificationPermissionRequests, 1);
  });

  testWidgets('aDeclinedNotificationPermissionStillRenders', (tester) async {
    appChannel = FakeAppChannel(notificationsAllowed: false);
    await pumpRender(tester);

    expect(appChannel.notificationPermissionRequests, 1);
    expect(renderService.requests, hasLength(1));
    expect(repository.rendered, <(int, String)>[(MONTH_ID, OUTPUT_PATH)]);
  });

  testWidgets('previewLoopsTheRenderWithSound', (tester) async {
    await pumpRender(tester);

    final player = players.created.single;
    expect(player.videoPath, OUTPUT_PATH);
    expect(player.looping, isTrue);
    expect(player.volume, 1);
    expect(player.plays, 1);
    expect(find.byKey(RENDER_PREVIEW_KEY), findsOneWidget);
  });

  testWidgets('shareInvokesExporter', (tester) async {
    await pumpRender(tester);

    await tester.tap(find.text('Share…'));
    await tester.pumpAndSettle();

    expect(exporter.shared, <(int, String, String)>[(MONTH_ID, OUTPUT_PATH, FILE_NAME)]);
    expect(find.text('Shared'), findsOneWidget);
  });

  testWidgets('dismissedShareShowsNoMessage', (tester) async {
    exporter.shareOutcome = ShareOutcome.dismissed;
    await pumpRender(tester);

    await tester.tap(find.text('Share…'));
    await tester.pumpAndSettle();

    expect(exporter.shared, hasLength(1));
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('saveShowsConfirmation', (tester) async {
    await pumpRender(tester);

    await tester.tap(find.text('Save to device'));
    await tester.pumpAndSettle();

    expect(exporter.saved, <(int, String)>[(MONTH_ID, OUTPUT_PATH)]);
    expect(find.text("Saved to your device (album '1s Diary')"), findsOneWidget);
  });

  testWidgets('exportFailureShowsMessage', (tester) async {
    exporter.failure = const ExportFailedException(
      'Could not save to the gallery (permissionDenied): GalException: denied',
    );
    await pumpRender(tester);

    final logged = await capturingDebugPrint(() async {
      await tester.tap(find.text('Save to device'));
      await tester.pumpAndSettle();
    });

    expect(find.text(en.renderSaveFailed), findsOneWidget);
    expect(find.textContaining('GalException'), findsNothing);
    expect(logged.single, contains('permissionDenied'));
    expect(button(tester, 'Save to device').onPressed, isNotNull);
  });

  testWidgets('renderFailureShowsMessage', (tester) async {
    renderService = FakeRenderService(
      failures: const <RenderFailedException>[RenderFailedException('ENCODING_FAILED: boom')],
    );
    await pumpRender(tester);

    expect(find.text(en.renderFailed), findsOneWidget);
    expect(find.textContaining('ENCODING_FAILED'), findsNothing);
    expect(repository.rendered, isEmpty);
    expect(find.text('Share…'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(renderService.requests, hasLength(2));
    expect(repository.rendered, <(int, String)>[(MONTH_ID, OUTPUT_PATH)]);
    expect(find.text('Share…'), findsOneWidget);
  });

  testWidgets('existingRenderOpensStraightIntoThePreview', (tester) async {
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.exported, outputPath: OLD_OUTPUT_PATH);

    expect(renderService.requests, isEmpty);
    expect(players.created.single.videoPath, OLD_OUTPUT_PATH);
    expect(find.byTooltip('Render again'), findsOneWidget);

    await tester.tap(find.text('Share…'));
    await tester.pumpAndSettle();

    expect(exporter.shared.single.$2, OLD_OUTPUT_PATH);
  });

  testWidgets('renderAgainReplacesThePreviousRender', (tester) async {
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.rendered, outputPath: OLD_OUTPUT_PATH);

    await tester.tap(find.byTooltip('Render again'));
    await tester.pumpAndSettle();

    expect(players.created.first.disposed, isTrue);
    expect(files.deletedReplaced, <String>[OLD_OUTPUT_PATH]);
    expect(repository.rendered, <(int, String)>[(MONTH_ID, OUTPUT_PATH)]);
    expect(players.created.last.videoPath, OUTPUT_PATH);
  });

  testWidgets('renderedMonthWhoseFileIsGoneRendersAgain', (tester) async {
    await pumpRender(tester, status: MonthStatus.rendered, outputPath: OLD_OUTPUT_PATH);

    expect(files.deletedReplaced, <String>[OLD_OUTPUT_PATH]);
    expect(repository.rendered, <(int, String)>[(MONTH_ID, OUTPUT_PATH)]);
  });

  testWidgets('doneMonthShowsNoRenderControls', (tester) async {
    await pumpRender(tester, status: MonthStatus.done, outputPath: OLD_OUTPUT_PATH);

    expect(find.text('This month is done'), findsOneWidget);
    expect(renderService.requests, isEmpty);
    expect(find.text('Share…'), findsNothing);
    expect(find.text('Save to device'), findsNothing);
    expect(find.byTooltip('Render again'), findsNothing);
  });

  testWidgets('monthWithoutFilledDaysIsNotRendered', (tester) async {
    await pumpRender(tester, plan: emptyPlan());

    expect(find.text(en.renderNothing), findsOneWidget);
    expect(renderService.requests, isEmpty);
    expect(files.prepared, isEmpty);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('renderAndExportRefreshTheMonthList', (tester) async {
    renderService.gate = Completer<void>();
    await pumpRender(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(RenderScreen)));
    Future<int> callsAfterReading() async {
      // Reading reloads the list only when something invalidated it.
      await tester.runAsync(() => container.read(monthsProvider(CHILD_ID).future));
      return repository.monthsCalls;
    }

    final whileRendering = await callsAfterReading();
    expect(await callsAfterReading(), whileRendering);

    renderService.gate!.complete();
    await tester.pumpAndSettle();
    final afterRender = await callsAfterReading();
    expect(afterRender, greaterThan(whileRendering));

    await tester.tap(find.text('Save to device'));
    await tester.pumpAndSettle();
    expect(await callsAfterReading(), greaterThan(afterRender));
  });

  testWidgets('aFailedLoadOffersRetry', (tester) async {
    final failing = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_ID, name: 'Mia')],
      months: <int, List<MonthSummary>>{
        CHILD_ID: <MonthSummary>[summaryOf(MonthStatus.draft)],
      },
      plans: <int, MonthPlan>{MONTH_ID: twoDayPlan()},
    )..monthsFailure = Exception('SqliteException: database is locked');
    final logged = await capturingDebugPrint(() async {
      await tester.pumpWidget(
        testApp(
          overrides: [
            monthRepositoryProvider.overrideWithValue(failing),
            renderServiceProvider.overrideWithValue(renderService),
            renderFilesProvider.overrideWithValue(files),
            clipPlayerFactoryProvider.overrideWithValue(players.create),
            appChannelProvider.overrideWithValue(appChannel),
          ],
          home: const RenderScreen(monthId: MONTH_ID),
        ),
      );
      await tester.pumpAndSettle();
    });

    expect(find.text(en.monthLoadError), findsOneWidget);
    expect(logged.single, contains('database is locked'));

    failing.monthsFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(renderService.requests, hasLength(1));
    expect(find.text('Share…'), findsOneWidget);
  });

  testWidgets('unknownMonthSaysSo', (tester) async {
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(FakeMonthRepository()),
          renderServiceProvider.overrideWithValue(renderService),
          appChannelProvider.overrideWithValue(appChannel),
        ],
        home: const RenderScreen(monthId: MONTH_ID),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('This month no longer exists.'), findsOneWidget);
    expect(renderService.requests, isEmpty);
  });

  testWidgets('theOldVideoIsDeletedOnlyOnceTheNewOneIsRecorded', (tester) async {
    final log = <String>[];
    renderService.callLog = log;
    files
      ..callLog = log
      ..existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.exported, outputPath: OLD_OUTPUT_PATH);
    repository.callLog = log;

    await tester.tap(find.byTooltip('Render again'));
    await tester.pumpAndSettle();

    expect(log, <String>['prepare', 'render', 'publish', 'markRendered', 'deleteReplaced']);
    expect(files.deletedReplaced, <String>[OLD_OUTPUT_PATH]);
  });

  testWidgets('aFailedRenderKeepsTheOldVideoAndOffersToWatchIt', (tester) async {
    renderService = FakeRenderService(
      failures: const <RenderFailedException>[RenderFailedException('Render cancelled')],
    );
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.exported, outputPath: OLD_OUTPUT_PATH);
    await tester.tap(find.byTooltip('Render again'));
    await tester.pumpAndSettle();

    expect(find.text(en.renderFailed), findsOneWidget);
    expect(find.text(en.renderOldVideoKept), findsOneWidget);
    expect(files.existing, contains(OLD_OUTPUT_PATH));
    expect(files.published, isEmpty);
    expect(repository.rendered, isEmpty);

    await tester.tap(find.text(en.renderWatchOldVideo));
    await tester.pumpAndSettle();

    expect(players.created.last.videoPath, OLD_OUTPUT_PATH);
    expect(find.text('Share…'), findsOneWidget);
    expect(find.text(en.renderReady('October 2026')), findsNothing);
  });

  testWidgets('aFailedFirstRenderHasNoOldVideoToWatch', (tester) async {
    renderService = FakeRenderService(
      failures: const <RenderFailedException>[RenderFailedException('Render cancelled')],
    );
    await pumpRender(tester);

    expect(find.text(en.renderFailed), findsOneWidget);
    expect(find.text(en.renderWatchOldVideo), findsNothing);
    expect(find.text(en.renderOldVideoKept), findsNothing);
  });

  testWidgets('aNewVideoOfTheSameNameIsNotDeletedAsTheOldOne', (tester) async {
    files.existing.add(OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.rendered, outputPath: OUTPUT_PATH);
    await tester.tap(find.byTooltip('Render again'));
    await tester.pumpAndSettle();

    expect(files.published, <String>[OUTPUT_PATH]);
    expect(files.deletedReplaced, isEmpty);
    expect(files.existing, contains(OUTPUT_PATH));
  });

  testWidgets('anOldVideoThatCannotBeDeletedDoesNotFailTheNewOne', (tester) async {
    files
      ..existing.add(OLD_OUTPUT_PATH)
      ..deleteReplacedFailure = const FileSystemException('busy', OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.rendered, outputPath: OLD_OUTPUT_PATH);

    final logged = await capturingDebugPrint(() async {
      await tester.tap(find.byTooltip('Render again'));
      await tester.pumpAndSettle();
    });

    expect(logged.single, contains('busy'));
    expect(players.created.last.videoPath, OUTPUT_PATH);
    expect(appChannel.backgroundWork, <String>['start:render', 'finish:true']);
  });

  testWidgets('partialRenderIsNeverOpenedAsTheRender', (tester) async {
    // Left behind by a render killed before it finished; only the finished name counts.
    files.existing.add(PART_PATH);
    await pumpRender(tester, status: MonthStatus.rendered, outputPath: OUTPUT_PATH);

    expect(renderService.requests, hasLength(1));
    expect(files.existing, isNot(contains(PART_PATH)));
    expect(players.created.single.videoPath, OUTPUT_PATH);
  });

  testWidgets('prepareFailureOffersRetry', (tester) async {
    files.prepareFailure = const FileSystemException('No space left on device', '/docs');

    final logged = await capturingDebugPrint(() => pumpRender(tester));

    expect(find.text(en.renderNoRoom), findsOneWidget);
    expect(find.textContaining('No space left'), findsNothing);
    expect(logged.single, contains('No space left on device'));
    expect(renderService.requests, isEmpty);

    files.prepareFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(repository.rendered, <(int, String)>[(MONTH_ID, OUTPUT_PATH)]);
  });

  testWidgets('planThatCannotBeRenderedHasNoRetry', (tester) async {
    final logged = await capturingDebugPrint(() => pumpRender(tester, plan: planWithLostVideo()));

    expect(find.text(en.renderUnrenderable), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(logged.single, contains('lost'));
    expect(renderService.requests, isEmpty);
  });

  testWidgets('monthDoneBeforeRenderingShowsDone', (tester) async {
    await pumpRender(tester, plan: twoDayPlan());
    repository.renderOfOpenMonthFailure = const MonthIsDoneException(MONTH_ID);

    await tester.tap(find.byTooltip('Render again'));
    await tester.pumpAndSettle();

    expect(find.text('This month is done'), findsOneWidget);
    expect(renderService.requests, hasLength(1));
    expect(find.text('Share…'), findsNothing);
  });

  testWidgets('unexpectedRenderErrorOffersRetryWithoutDetails', (tester) async {
    renderService.gate = Completer<void>();
    await pumpRender(tester);
    repository.markRenderedFailure = Exception('SqliteException: disk I/O error');

    final logged = await capturingDebugPrint(() async {
      renderService.gate!.complete();
      await tester.pumpAndSettle();
    });

    expect(find.text(en.renderFailed), findsOneWidget);
    expect(find.textContaining('disk I/O'), findsNothing);
    expect(logged.single, contains('disk I/O error'));
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('loadFailureShowsAPlainMessage', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final failing = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_ID, name: 'Mia')],
    )..monthsFailure = Exception('SqliteException: database is locked');

    final logged = await capturingDebugPrint(() async {
      await tester.pumpWidget(
        testApp(
          overrides: [
            monthRepositoryProvider.overrideWithValue(failing),
            appChannelProvider.overrideWithValue(appChannel),
          ],
          home: const RenderScreen(monthId: MONTH_ID),
        ),
      );
      // The first failure is shown at once, without waiting for Riverpod's retries.
      await tester.pump();
      await tester.pump();
    });

    expect(find.text("Couldn't load this month."), findsOneWidget);
    expect(find.textContaining('locked'), findsNothing);
    expect(logged.single, contains('database is locked'));
  });

  testWidgets('monthDoneDuringExportShowsDone', (tester) async {
    await pumpRender(tester);
    exporter.failure = const MonthIsDoneException(MONTH_ID);

    await tester.tap(find.text('Share…'));
    await tester.pumpAndSettle();

    expect(find.text('This month is done'), findsOneWidget);
    expect(players.created.single.disposed, isTrue);
  });

  testWidgets('failedExportBookkeepingStillConfirmsTheSave', (tester) async {
    await pumpRender(tester);
    // The video reached the gallery; only recording the export failed.
    exporter.failure = Exception('SqliteException: disk I/O error');

    final logged = await capturingDebugPrint(() async {
      await tester.tap(find.text('Save to device'));
      await tester.pumpAndSettle();
    });

    expect(find.text("Saved to your device (album '1s Diary')"), findsOneWidget);
    expect(logged.single, contains('disk I/O error'));
  });

  testWidgets('backIsBlockedWhileRendering', (tester) async {
    renderService.gate = Completer<void>();
    await pumpRender(tester);

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(find.byType(RenderScreen), findsOneWidget);
    expect(find.text('Rendering… please wait'), findsOneWidget);

    renderService.gate!.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back to edit'));
    await tester.pumpAndSettle();

    expect(find.byType(RenderScreen), findsNothing);
  });

  testWidgets('renderingKeepsTheScreenOnStraightIntoThePreview', (tester) async {
    renderService.gate = Completer<void>();
    await pumpRender(tester);

    expect(appChannel.keepScreenOn, <bool>[true]);

    renderService.gate!.complete();
    await tester.pumpAndSettle();

    expect(players.created.single.isPlaying, isTrue);
    expect(appChannel.keepScreenOn, <bool>[true]);
  });

  testWidgets('playingTheResultKeepsTheScreenOn', (tester) async {
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.rendered, outputPath: OLD_OUTPUT_PATH);

    expect(players.created.single.isPlaying, isTrue);
    expect(appChannel.keepScreenOn, <bool>[true]);

    await tester.tap(find.text('Back to edit'));
    await tester.pumpAndSettle();

    expect(players.created.single.disposed, isTrue);
    expect(appChannel.keepScreenOn, <bool>[true, false]);
    expect(appChannel.keepScreenOnOwners, everyElement(SCREEN_OWNER_RENDER_PREVIEW));
  });

  testWidgets('aPreviewThatCannotPlayLetsTheScreenTurnOff', (tester) async {
    players = FakeClipPlayers(
      initializeFailure: PlatformException(code: 'VideoError', message: 'codec missing'),
    );
    files.existing.add(OLD_OUTPUT_PATH);
    await capturingDebugPrint(
      () => pumpRender(tester, status: MonthStatus.rendered, outputPath: OLD_OUTPUT_PATH),
    );

    expect(find.text(en.renderPreviewFailed), findsOneWidget);
    expect(appChannel.keepScreenOn, <bool>[true, false]);
  });

  testWidgets('sharingKeepsTheScreenOnUntilTheShareSheetReturns', (tester) async {
    // No preview holds the screen here, so only the share can.
    players = FakeClipPlayers(missingPaths: <String>{OLD_OUTPUT_PATH});
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.rendered, outputPath: OLD_OUTPUT_PATH);
    expect(appChannel.keepScreenOn, isEmpty);
    exporter.shareGate = Completer<void>();

    await tester.tap(find.text('Share…'));
    await tester.pump();

    expect(appChannel.keepScreenOn, <bool>[true]);

    exporter.shareGate!.complete();
    await tester.pumpAndSettle();

    expect(exporter.shared, hasLength(1));
    expect(appChannel.keepScreenOn, <bool>[true, false]);
  });

  FakeClipPlayer onlyPlayer() => players.created.single;

  testWidgets('tapPausesAndResumes', (tester) async {
    await pumpRender(tester);
    expect(onlyPlayer().isPlaying, isTrue);

    await tester.tap(find.byKey(RENDER_PREVIEW_KEY));
    await tester.pump();

    expect(onlyPlayer().isPlaying, isFalse);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);

    await tester.tap(find.byKey(RENDER_PREVIEW_KEY));
    await tester.pump();

    expect(onlyPlayer().isPlaying, isTrue);
    expect(find.byIcon(Icons.play_arrow), findsNothing);
  });

  testWidgets('scrubSeeks', (tester) async {
    await pumpRender(tester);

    final slider = find.byKey(RENDER_SCRUB_KEY);
    await tester.tapAt(tester.getCenter(slider));
    await tester.pump();

    expect(onlyPlayer().seeks, isNotEmpty);
    final target = onlyPlayer().seeks.last.inMilliseconds;
    expect(target, closeTo(FAKE_CLIP_DURATION.inMilliseconds / 2, 200));
  });

  testWidgets('muteSetsVolumeZero', (tester) async {
    await pumpRender(tester);
    expect(onlyPlayer().volume, 1);

    await tester.tap(find.byKey(RENDER_MUTE_KEY));
    await tester.pump();

    expect(onlyPlayer().volume, 0);

    await tester.tap(find.byKey(RENDER_MUTE_KEY));
    await tester.pump();

    expect(onlyPlayer().volume, 1);
  });

  group('export label', () {
    final exportedAt = DateTime.utc(2026, 10, 30, 12);

    testWidgets('sharedMonthShowsSharedOnDate', (tester) async {
      files.existing.add(OLD_OUTPUT_PATH);
      await pumpRender(
        tester,
        status: MonthStatus.exported,
        outputPath: OLD_OUTPUT_PATH,
        lastExportAt: exportedAt,
        lastExportKind: ExportKind.share,
      );

      expect(find.text('Shared on Oct 30'), findsOneWidget);
    });

    testWidgets('savedMonthShowsSavedOnDate', (tester) async {
      files.existing.add(OLD_OUTPUT_PATH);
      await pumpRender(
        tester,
        status: MonthStatus.exported,
        outputPath: OLD_OUTPUT_PATH,
        lastExportAt: exportedAt,
        lastExportKind: ExportKind.save,
      );

      expect(find.text('Saved on Oct 30'), findsOneWidget);
    });

    testWidgets('anExportFromBeforeDatesWereKeptShowsNoDate', (tester) async {
      files.existing.add(OLD_OUTPUT_PATH);
      await pumpRender(tester, status: MonthStatus.exported, outputPath: OLD_OUTPUT_PATH);

      expect(find.text('Shared ✓'), findsOneWidget);
    });
  });

  testWidgets('renderingAgainDropsTheSharedLabelAndFinish', (tester) async {
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(
      tester,
      status: MonthStatus.exported,
      outputPath: OLD_OUTPUT_PATH,
      lastExportAt: DateTime.utc(2026, 10, 30, 12),
      lastExportKind: ExportKind.share,
    );
    expect(find.text('Shared on Oct 30'), findsOneWidget);

    await tester.tap(find.byTooltip('Render again'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Shared on'), findsNothing);
    expect(find.textContaining('Finish'), findsNothing);
  });

  testWidgets('finishAppearsOnlyForSharedMonths', (tester) async {
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.rendered, outputPath: OLD_OUTPUT_PATH);

    expect(find.textContaining('Finish'), findsNothing);
  });

  testWidgets('finishAppearsForSharedMonthsWithWhatItFrees', (tester) async {
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.exported, outputPath: OLD_OUTPUT_PATH);

    expect(find.text('Finish October 2026 · frees 5.0 MB'), findsOneWidget);
  });

  testWidgets('finishAsksThenMarksDoneAndGoesHome', (tester) async {
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.exported, outputPath: OLD_OUTPUT_PATH);

    await tester.tap(find.textContaining('Finish'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(repository.markedDone, isEmpty);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(repository.markedDone, isEmpty);
    expect(find.byType(RenderScreen), findsOneWidget);

    await tester.tap(find.textContaining('Finish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark done'));
    await tester.pumpAndSettle();

    expect(repository.markedDone, <int>[MONTH_ID]);
    expect(find.byType(RenderScreen), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('aFailedFinishSaysSoAndStaysOnTheVideo', (tester) async {
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.exported, outputPath: OLD_OUTPUT_PATH);
    repository.markDoneFailure = Exception('SqliteException: disk I/O error');

    final logged = await capturingDebugPrint(() async {
      await tester.tap(find.textContaining('Finish'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark done'));
      await tester.pumpAndSettle();
    });

    expect(find.text(en.actionFailed), findsOneWidget);
    expect(logged, contains(contains('disk I/O error')));
    expect(find.byType(RenderScreen), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.ancestor(of: find.textContaining('Finish'), matching: find.byType(FilledButton)),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('finishCanNotStartAgainWhileItRuns', (tester) async {
    files.existing.add(OLD_OUTPUT_PATH);
    await pumpRender(tester, status: MonthStatus.exported, outputPath: OLD_OUTPUT_PATH);
    final marking = repository.markDoneGate = Completer<void>();
    await tester.tap(find.textContaining('Finish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark done'));
    await tester.pumpAndSettle();

    // Still marking: a second finish would fail on a month that is done by then.
    await tester.tap(find.textContaining('Finish'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    marking.complete();
    await tester.pumpAndSettle();

    expect(repository.markedDone, <int>[MONTH_ID]);
    expect(find.byType(RenderScreen), findsNothing);
  });

  group('ready moment', () {
    late List<Object?> haptics;

    setUp(() {
      haptics = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        },
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    testWidgets('aFreshRenderShowsTheReadyMomentAndBuzzes', (tester) async {
      renderService.gate = Completer<void>();
      await pumpRender(tester);
      renderService.gate!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byKey(RENDER_READY_KEY), findsOneWidget);
      expect(find.text('October 2026 is ready 🎉'), findsOneWidget);
      expect(haptics, <Object?>['HapticFeedbackType.heavyImpact']);

      await tester.pump(READY_MOMENT);
      await tester.pumpAndSettle();

      expect(find.byKey(RENDER_READY_KEY), findsNothing);
    });

    testWidgets('aMonthStillGoingOnIsAPreviewThatIsReady', (tester) async {
      renderService.gate = Completer<void>();
      await pumpRender(tester, now: DateTime(2026, 10, 31, 20));
      renderService.gate!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Preview is ready 🎉'), findsOneWidget);
      expect(find.text('October 2026 is ready 🎉'), findsNothing);
    });

    testWidgets('openingAnExistingRenderShowsNoReadyMoment', (tester) async {
      files.existing.add(OLD_OUTPUT_PATH);
      await pumpRender(tester, status: MonthStatus.rendered, outputPath: OLD_OUTPUT_PATH);

      expect(find.byKey(RENDER_READY_KEY), findsNothing);
      expect(haptics, isEmpty);
    });

    testWidgets('aSharedShareBuzzesAndADismissedOneDoesNot', (tester) async {
      files.existing.add(OLD_OUTPUT_PATH);
      await pumpRender(tester, status: MonthStatus.rendered, outputPath: OLD_OUTPUT_PATH);

      await tester.tap(find.text('Share…'));
      await tester.pumpAndSettle();

      expect(haptics, <Object?>['HapticFeedbackType.heavyImpact']);

      exporter.shareOutcome = ShareOutcome.dismissed;
      await tester.tap(find.text('Share…'));
      await tester.pumpAndSettle();

      expect(haptics, hasLength(1));
    });
  });
}
