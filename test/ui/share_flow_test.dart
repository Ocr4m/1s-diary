import 'dart:async';

import 'package:app/app/app_channel.dart';
import 'package:app/app/providers.dart';
import 'package:app/app/routes.dart';
import 'package:app/app/theme.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/share/share_importer.dart' as share;
import 'package:app/share/share_source.dart';
import 'package:app/ui/share_flow.dart';
import 'package:app/ui/share_receive_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/fixtures.dart';
import 'fakes.dart';
import 'home_screen_test.dart' show emptyPlan, summaryOf;

const int CHILD_ID = 1;
const int OCTOBER_ID = 7;
const int SEPTEMBER_ID = 6;
const Child CHILD = Child(id: CHILD_ID, name: 'Mia');

final Uri uriA = Uri.parse('content://media/a.jpg');
final Uri uriB = Uri.parse('content://media/b.jpg');
final Uri uriC = Uri.parse('content://media/c.jpg');

MediaItem photoOn(String key, int day, {int month = MONTH}) {
  return item(key, DateTime.utc(YEAR, month, day, 12), MediaKind.photo);
}

share.ImportProgress progressWith(
  List<MediaItem> imported, {
  List<share.ImportFailure> failed = const <share.ImportFailure>[],
}) {
  final total = imported.length + failed.length;
  return share.ImportProgress(done: total, total: total, imported: imported, failed: failed);
}

void main() {
  final threeItems = <MediaItem>[photoOn('a', 10), photoOn('b', 11), photoOn('c', 12)];

  group('saveShare', () {
    late FakeMonthRepository repository;

    setUp(() {
      repository = FakeMonthRepository(
        children: const <Child>[CHILD],
        months: <int, List<MonthSummary>>{
          CHILD_ID: <MonthSummary>[summaryOf(OCTOBER_ID, CHILD_ID, MONTH, filled: 0)],
        },
        plans: <int, MonthPlan>{OCTOBER_ID: emptyPlan(MONTH)},
      );
    });

    test('builds an empty month with buildMonth', () async {
      final result = await saveShare(repository, CHILD_ID, threeItems, plusOneHour);

      final saved = repository.savedPlans[OCTOBER_ID]!;
      expect(saved.items.keys, containsAll(<String>['a', 'b', 'c']));
      expect(saved.filledCount, 3);
      expect(result.added, <YearMonth, int>{(year: YEAR, month: MONTH): 3});
      expect(result.mostAdded, (year: YEAR, month: MONTH));
    });

    test('adds to a month that has items without touching its slots', () async {
      final existing = await saveShare(repository, CHILD_ID, <MediaItem>[
        photoOn('a', 10),
      ], plusOneHour).then((_) => repository.plans[OCTOBER_ID]!);
      repository.savedPlans.clear();

      final result = await saveShare(repository, CHILD_ID, <MediaItem>[
        photoOn('a', 10),
        photoOn('b', 11),
      ], plusOneHour);

      final saved = repository.savedPlans[OCTOBER_ID]!;
      expect(saved.items.keys, <String>['a', 'b']);
      expect(saved.slots[LocalDate(YEAR, MONTH, 10)], existing.slots[LocalDate(YEAR, MONTH, 10)]);
      expect(result.added, <YearMonth, int>{(year: YEAR, month: MONTH): 1});
    });

    test('adds edge items to an existing neighbour month as pool only', () async {
      repository = FakeMonthRepository(
        children: const <Child>[CHILD],
        months: <int, List<MonthSummary>>{
          CHILD_ID: <MonthSummary>[
            summaryOf(OCTOBER_ID, CHILD_ID, MONTH, filled: 0),
            summaryOf(SEPTEMBER_ID, CHILD_ID, MONTH - 1, filled: 0),
          ],
        },
        plans: <int, MonthPlan>{OCTOBER_ID: emptyPlan(MONTH), SEPTEMBER_ID: emptyPlan(MONTH - 1)},
      );

      final result = await saveShare(repository, CHILD_ID, <MediaItem>[
        photoOn('edge', 1),
      ], plusOneHour);

      final september = repository.savedPlans[SEPTEMBER_ID]!;
      expect(september.items.keys, <String>['edge']);
      expect(september.slots.values.where((slot) => slot.itemKey == 'edge'), isEmpty);
      expect(result.added, <YearMonth, int>{(year: YEAR, month: MONTH): 1});
    });

    test('skips a rendered neighbour for pool items and does not reopen it', () async {
      for (final status in <MonthStatus>[MonthStatus.rendered, MonthStatus.exported]) {
        repository = FakeMonthRepository(
          children: const <Child>[CHILD],
          months: <int, List<MonthSummary>>{
            CHILD_ID: <MonthSummary>[
              summaryOf(OCTOBER_ID, CHILD_ID, MONTH, filled: 0),
              summaryOf(SEPTEMBER_ID, CHILD_ID, MONTH - 1, filled: 0, status: status),
            ],
          },
          plans: <int, MonthPlan>{OCTOBER_ID: emptyPlan(MONTH), SEPTEMBER_ID: emptyPlan(MONTH - 1)},
        );

        final result = await saveShare(repository, CHILD_ID, <MediaItem>[
          photoOn('edge', 1),
        ], plusOneHour);

        expect(repository.savedPlans.keys, <int>[OCTOBER_ID], reason: '$status');
        expect(result.reopened, isEmpty, reason: '$status');
      }
    });

    test('months created by one share get each other\'s edge items in their pools', () async {
      repository = FakeMonthRepository(children: const <Child>[CHILD]);
      final sepDays = <int>[28, 29, 30];
      final octDays = <int>[1, 2, 3];

      await saveShare(repository, CHILD_ID, <MediaItem>[
        for (final day in sepDays) photoOn('sep$day', day, month: MONTH - 1),
        for (final day in octDays) photoOn('oct$day', day),
      ], plusOneHour);

      MonthPlan savedFor(int month) {
        return repository.savedPlans.values.singleWhere((plan) => plan.month == month);
      }

      final september = savedFor(MONTH - 1);
      final october = savedFor(MONTH);
      expect(september.items.keys, containsAll(<String>['oct1', 'oct2']));
      expect(september.items.keys, isNot(contains('oct3')));
      expect(october.items.keys, containsAll(<String>['sep29', 'sep30']));
      expect(october.items.keys, isNot(contains('sep28')));
    });

    test('a rendered neighbour reopened by its own new items also takes the pool items', () async {
      repository = FakeMonthRepository(
        children: const <Child>[CHILD],
        months: <int, List<MonthSummary>>{
          CHILD_ID: <MonthSummary>[
            summaryOf(OCTOBER_ID, CHILD_ID, MONTH, filled: 0),
            summaryOf(SEPTEMBER_ID, CHILD_ID, MONTH - 1, filled: 0, status: MonthStatus.rendered),
          ],
        },
        plans: <int, MonthPlan>{OCTOBER_ID: emptyPlan(MONTH), SEPTEMBER_ID: emptyPlan(MONTH - 1)},
      );

      final result = await saveShare(repository, CHILD_ID, <MediaItem>[
        photoOn('sep29', 29, month: MONTH - 1),
        photoOn('oct1', 1),
      ], plusOneHour);

      expect(repository.savedPlans[SEPTEMBER_ID]!.items.keys, <String>['sep29', 'oct1']);
      expect(result.reopened, <YearMonth>[(year: YEAR, month: MONTH - 1)]);
    });

    test('reshare of the same items saves nothing', () async {
      await saveShare(repository, CHILD_ID, threeItems, plusOneHour);
      repository.savedPlans.clear();

      final result = await saveShare(repository, CHILD_ID, threeItems, plusOneHour);

      expect(repository.savedPlans, isEmpty);
      expect(result.added, isEmpty);
      expect(result.mostAdded, isNull);
    });

    // Google Photos names the same clip "PXL_….mp4" in one share and "video.mp4" in another; the
    // capture time stays the same.
    test('a reshare of a clip under another name adds nothing', () async {
      final first = item('sh:1|PXL_20261002_055451042.TS.mp4', at(2), MediaKind.video);
      final renamed = item('sh:1|video.mp4', at(2), MediaKind.video);
      await saveShare(repository, CHILD_ID, <MediaItem>[first], plusOneHour);
      repository.savedPlans.clear();

      final result = await saveShare(repository, CHILD_ID, <MediaItem>[renamed], plusOneHour);

      expect(repository.savedPlans, isEmpty);
      expect(result.added, isEmpty);
    });

    test('two names of one clip in one share add it once', () async {
      final result = await saveShare(repository, CHILD_ID, <MediaItem>[
        item('sh:1|PXL_20261002_055451042.TS.mp4', at(2), MediaKind.video),
        item('sh:1|video.mp4', at(2), MediaKind.video),
      ], plusOneHour);

      expect(repository.savedPlans[OCTOBER_ID]!.items.keys, <String>[
        'sh:1|PXL_20261002_055451042.TS.mp4',
      ]);
      expect(result.added, <YearMonth, int>{(year: YEAR, month: MONTH): 1});
    });

    test('a photo and a video taken at the same moment are both kept', () async {
      await saveShare(repository, CHILD_ID, <MediaItem>[
        item('sh:1|a.jpg', at(2), MediaKind.motionPhoto),
        item('sh:1|b.mp4', at(2), MediaKind.video),
      ], plusOneHour);

      expect(repository.savedPlans[OCTOBER_ID]!.items, hasLength(2));
    });

    test('burst photos and a photo beside a motion photo in one second are all kept', () async {
      await saveShare(repository, CHILD_ID, <MediaItem>[
        item('sh:1|burst1.jpg', at(2), MediaKind.photo),
        item('sh:1|burst2.jpg', at(2), MediaKind.photo),
        item('sh:1|motion.MP.jpg', at(2), MediaKind.motionPhoto),
      ], plusOneHour);

      expect(repository.savedPlans[OCTOBER_ID]!.items, hasLength(3));
    });

    test('two videos started in the same second but of other lengths are both kept', () async {
      await saveShare(repository, CHILD_ID, <MediaItem>[
        item('sh:1|mine.mp4', at(2), MediaKind.video, durationMs: 4000),
        item('sh:1|hers.mp4', at(2), MediaKind.video, durationMs: 9000),
      ], plusOneHour);

      expect(repository.savedPlans[OCTOBER_ID]!.items, hasLength(2));
    });

    test('a re-encoded 1080p copy of a 4K clip counts as the same clip', () async {
      await saveShare(repository, CHILD_ID, <MediaItem>[
        item('sh:1|PXL_1.mp4', at(2), MediaKind.video, width: 2160, height: 3840),
      ], plusOneHour);
      repository.savedPlans.clear();

      await saveShare(repository, CHILD_ID, <MediaItem>[
        item('sh:1|video.mp4', at(2), MediaKind.video, width: 1080, height: 1920),
      ], plusOneHour);

      expect(repository.savedPlans, isEmpty);
    });

    test('a reshare after a move across months changes neither month', () async {
      final guessed = photoOn('wa', 3).copyWith(dateUncertain: true);
      await saveShare(repository, CHILD_ID, <MediaItem>[guessed], plusOneHour);
      final august = await repository.moveItem(
        childId: CHILD_ID,
        fromMonthId: OCTOBER_ID,
        itemKey: 'wa',
        to: LocalDate(YEAR, 8, 14),
        offsetAt: plusOneHour,
      );
      repository.savedPlans.clear();

      final result = await saveShare(repository, CHILD_ID, <MediaItem>[guessed], plusOneHour);

      expect(result.added, isEmpty);
      expect(repository.savedPlans, isEmpty);
      expect(repository.plans[OCTOBER_ID]!.items.containsKey('wa'), isFalse);
      expect(repository.plans[august]!.items['wa']!.dateUncertain, isFalse);
    });

    test('a reshare of a guessed item nobody settled keeps its guessed day', () async {
      final guessed = photoOn('wa', 3).copyWith(dateUncertain: true);
      await saveShare(repository, CHILD_ID, <MediaItem>[guessed], plusOneHour);
      repository.savedPlans.clear();

      await saveShare(repository, CHILD_ID, <MediaItem>[guessed, photoOn('b', 4)], plusOneHour);

      final saved = repository.savedPlans[OCTOBER_ID]!;
      expect(saved.captureDays['wa'], d(3));
      expect(saved.items['wa']!.dateUncertain, isTrue);
    });

    test('reports a rendered month as reopened', () async {
      repository = FakeMonthRepository(
        children: const <Child>[CHILD],
        months: <int, List<MonthSummary>>{
          CHILD_ID: <MonthSummary>[
            summaryOf(OCTOBER_ID, CHILD_ID, MONTH, filled: 0, status: MonthStatus.rendered),
          ],
        },
        plans: <int, MonthPlan>{OCTOBER_ID: emptyPlan(MONTH)},
      );

      final result = await saveShare(repository, CHILD_ID, threeItems, plusOneHour);

      expect(result.reopened, <YearMonth>[(year: YEAR, month: MONTH)]);
    });

    test('leaves a done month alone and counts its items', () async {
      repository = FakeMonthRepository(
        children: const <Child>[CHILD],
        months: <int, List<MonthSummary>>{
          CHILD_ID: <MonthSummary>[
            summaryOf(SEPTEMBER_ID, CHILD_ID, MONTH - 1, filled: 0, status: MonthStatus.done),
          ],
        },
        plans: <int, MonthPlan>{SEPTEMBER_ID: emptyPlan(MONTH - 1)},
      );

      final result = await saveShare(repository, CHILD_ID, <MediaItem>[
        photoOn('s1', 10, month: MONTH - 1),
        photoOn('s2', 11, month: MONTH - 1),
      ], plusOneHour);

      expect(repository.savedPlans, isEmpty);
      expect(result.skippedDone, <YearMonth, int>{(year: YEAR, month: MONTH - 1): 2});
    });
  });

  group('receive screen', () {
    late FakeMonthRepository repository;
    late FakeShareSource source;
    late FakeAppChannel appChannel;
    late List<String> routes;

    setUp(() {
      repository = FakeMonthRepository(
        children: const <Child>[CHILD],
        months: <int, List<MonthSummary>>{
          CHILD_ID: <MonthSummary>[summaryOf(OCTOBER_ID, CHILD_ID, MONTH, filled: 0)],
        },
        plans: <int, MonthPlan>{OCTOBER_ID: emptyPlan(MONTH)},
      );
      source = FakeShareSource(pending: <Uri>[uriA, uriB, uriC]);
      appChannel = FakeAppChannel();
      routes = <String>[];
    });

    Future<ProviderContainer> start(
      WidgetTester tester,
      share.ImportProgress result, {
      Locale? locale,
      FakeShareImporter? importer,
      FakeMediaAnalyzer? analyzer,
      List<share.ImportProgress>? events,
      FakeAppSettings? settings,
    }) async {
      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsProvider.overrideWithValue(settings ?? FakeAppSettings(hintsSeen: true)),
            monthRepositoryProvider.overrideWithValue(repository),
            shareSourceProvider.overrideWithValue(source),
            shareImporterProvider.overrideWithValue(
              importer ?? FakeShareImporter(events ?? <share.ImportProgress>[result]),
            ),
            mediaAnalyzerProvider.overrideWithValue(analyzer ?? FakeMediaAnalyzer()),
            appChannelProvider.overrideWithValue(appChannel),
            orphanCleanupProvider.overrideWith((ref) async {}),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return MaterialApp(
                navigatorKey: ref.watch(navigatorKeyProvider),
                theme: buildLightTheme(),
                locale: locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: TextButton(
                    onPressed: () =>
                        unawaited(handlePendingShare(ProviderScope.containerOf(context))),
                    child: const Text('share'),
                  ),
                ),
                onGenerateRoute: (settings) {
                  routes.add(settings.name!);
                  return MaterialPageRoute<void>(
                    settings: settings,
                    builder: (_) => Scaffold(body: Text('route ${settings.name}')),
                  );
                },
              );
            },
          ),
        ),
      );
      return container;
    }

    Future<void> receive(WidgetTester tester) async {
      await tester.tap(find.text('share'));
      await tester.pumpAndSettle();
    }

    testWidgets('childChoiceThenImportThenSummary', (tester) async {
      await start(tester, progressWith(threeItems));
      await receive(tester);

      expect(find.text('Add 3 items for'), findsOneWidget);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(find.text('3 added to October 2026'), findsOneWidget);
      expect(repository.savedPlans[OCTOBER_ID]!.items, hasLength(3));
      await tester.tap(find.text('Open October'));
      await tester.pumpAndSettle();
      expect(routes.last, monthRoute(OCTOBER_ID));
      expect(find.byType(ShareReceiveScreen), findsNothing);
    });

    testWidgets('aShareDuringTheWindowSettlesItFirst', (tester) async {
      final importer = _ReleasesAtImport(repository, <share.ImportProgress>[
        progressWith(threeItems),
      ]);
      final container = await start(tester, progressWith(threeItems), importer: importer);
      // The parent cleared a day just before sharing.
      final window = container.read(undoWindowProvider.notifier);
      await window.perform(
        childIds: {CHILD_ID},
        action: (repository) =>
            repository.savePlan(OCTOBER_ID, emptyPlan(MONTH).clear(LocalDate(YEAR, MONTH, 1))),
      );
      expect(container.read(undoWindowProvider), isTrue);

      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      // Ended before the copy started, so a release can't delete what the share brings.
      expect(importer.releasesAtImport, 1);
      expect(container.read(undoWindowProvider), isFalse);
      expect(await window.undo(), isFalse);
      expect(repository.plans[OCTOBER_ID]!.items, hasLength(3));
    });

    testWidgets('receiveTipAsksToPickTheChild', (tester) async {
      final settings = FakeAppSettings();
      await start(tester, progressWith(threeItems), settings: settings);
      await receive(tester);

      expect(find.text(en.tipReceive), findsOneWidget);
      await tester.tap(find.text(en.tipGotIt));
      await tester.pumpAndSettle();

      expect(settings.isTipSeen('receive'), isTrue);
      expect(find.text(en.tipReceive), findsNothing);
    });

    testWidgets('noChildrenOffersAddingOne', (tester) async {
      repository = FakeMonthRepository(plans: <int, MonthPlan>{});
      await start(tester, progressWith(const <MediaItem>[]));
      await receive(tester);

      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Leo');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      expect(repository.addedChildren, <String>['Leo']);
      expect(find.text('Nothing new: these items are already in the diary.'), findsOneWidget);
    });

    testWidgets('shareWhileBusyIsRefused', (tester) async {
      final importer = FakeShareImporter(<share.ImportProgress>[progressWith(threeItems)]);
      final container = await start(tester, progressWith(threeItems), importer: importer);
      container.read(busyWorkProvider.notifier).start('rendering');

      await receive(tester);

      expect(find.text("1s Diary is busy rendering. Share again when it's done."), findsOneWidget);
      expect(find.byType(ShareReceiveScreen), findsNothing);
      expect(importer.imports, isEmpty);
    });

    testWidgets('shareFromADeepRouteLeavesOnlyHomeUnderTheReceiveScreen', (tester) async {
      final container = await start(tester, progressWith(threeItems));
      final navigator = container.read(navigatorKeyProvider).currentState!;
      unawaited(navigator.pushNamed('/a'));
      unawaited(navigator.pushNamed('/b'));
      await tester.pumpAndSettle();

      unawaited(handlePendingShare(container));
      await tester.pumpAndSettle();

      expect(find.byType(ShareReceiveScreen), findsOneWidget);
      expect(find.text('route /a', skipOffstage: false), findsNothing);
      expect(find.text('route /b', skipOffstage: false), findsNothing);

      // A second share replaces the unanswered first one instead of stacking on it.
      source.pending = <Uri>[uriA];
      unawaited(handlePendingShare(container));
      await tester.pumpAndSettle();

      expect(find.byType(ShareReceiveScreen, skipOffstage: false), findsOneWidget);
      expect(find.text('Add 1 item for'), findsOneWidget);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('share'), findsOneWidget);
    });

    testWidgets('reshareForSameChildAddsNothing', (tester) async {
      await start(tester, progressWith(threeItems));
      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();
      repository.savedPlans.clear();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      source.pending = <Uri>[uriA, uriB, uriC];

      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(repository.savedPlans, isEmpty);
      expect(find.text('Nothing new: these items are already in the diary.'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.textContaining('Open'), findsNothing);
    });

    testWidgets('renderedMonthIsReopenedAndSaid', (tester) async {
      repository = FakeMonthRepository(
        children: const <Child>[CHILD],
        months: <int, List<MonthSummary>>{
          CHILD_ID: <MonthSummary>[
            summaryOf(OCTOBER_ID, CHILD_ID, MONTH, filled: 0, status: MonthStatus.rendered),
          ],
        },
        plans: <int, MonthPlan>{OCTOBER_ID: emptyPlan(MONTH)},
      );
      await start(tester, progressWith(threeItems));
      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(find.text('October was rendered — render it again'), findsOneWidget);
    });

    testWidgets('doneMonthItemsAreReported', (tester) async {
      repository = FakeMonthRepository(
        children: const <Child>[CHILD],
        months: <int, List<MonthSummary>>{
          CHILD_ID: <MonthSummary>[
            summaryOf(SEPTEMBER_ID, CHILD_ID, MONTH - 1, filled: 0, status: MonthStatus.done),
          ],
        },
        plans: <int, MonthPlan>{SEPTEMBER_ID: emptyPlan(MONTH - 1)},
      );
      await start(
        tester,
        progressWith(<MediaItem>[
          photoOn('s1', 10, month: MONTH - 1),
          photoOn('s2', 11, month: MONTH - 1),
        ]),
      );
      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(find.text('2 skipped: September is done'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('germanReceiveSummary', (tester) async {
      await start(
        tester,
        progressWith(
          threeItems,
          failed: const <share.ImportFailure>[
            share.ImportFailure(
              filename: 'scan.jpg',
              reason: share.ImportFailureReason.noCaptureDate,
            ),
          ],
        ),
        locale: const Locale('de'),
      );
      await receive(tester);
      expect(find.text('Für wen sind diese 3 Dateien?'), findsOneWidget);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(find.text('3 hinzugefügt zu Oktober 2026'), findsOneWidget);
      expect(find.text('1 übersprungen: kein Aufnahmedatum'), findsOneWidget);
      expect(find.text('Oktober öffnen'), findsOneWidget);
      expect(find.text('Fertig'), findsOneWidget);
    });

    testWidgets('noDateItemsAreReported', (tester) async {
      await start(
        tester,
        progressWith(
          <MediaItem>[photoOn('a', 10)],
          failed: const <share.ImportFailure>[
            share.ImportFailure(
              filename: 'scan.jpg',
              reason: share.ImportFailureReason.noCaptureDate,
            ),
          ],
        ),
      );
      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(find.text('1 skipped: no capture date'), findsOneWidget);
      expect(find.text('scan.jpg'), findsOneWidget);
    });

    testWidgets('screenStaysAwakeWhileCopying', (tester) async {
      await start(tester, progressWith(threeItems));
      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(appChannel.keepScreenOn, <bool>[true, false]);
      expect(appChannel.keepScreenOnOwners, everyElement(SCREEN_OWNER_SHARE_RECEIVE));
    });

    /// Shares two items whose known size, with the margin, is more than [free].
    Future<FakeShareImporter> shareTooBigFor(WidgetTester tester, {required int free}) async {
      source = FakeShareSource(
        pending: <Uri>[uriA, uriB],
        infos: <Uri, SharedItemInfo>{
          uriA: const SharedItemInfo(displayName: 'a.mp4', sizeBytes: 600 * BYTES),
          uriB: const SharedItemInfo(displayName: 'b.mp4'),
        },
      );
      final importer = FakeShareImporter(<share.ImportProgress>[progressWith(threeItems)]);
      await start(
        tester,
        progressWith(threeItems),
        importer: importer,
        analyzer: FakeMediaAnalyzer(free: free),
      );
      // The spinner behind the dialog never settles.
      await tester.tap(find.text('share'));
      await tester.pump();
      await tester.pump();
      return importer;
    }

    testWidgets('tooLittleSpaceWarnsAndCancelCopiesNothing', (tester) async {
      final importer = await shareTooBigFor(tester, free: 1000 * BYTES);

      expect(find.text(en.lowStorageMessage), findsOneWidget);
      expect(importer.imports, isEmpty);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(ShareReceiveScreen), findsNothing);
      expect(importer.imports, isEmpty);
    });

    testWidgets('tooLittleSpaceContinueAnywayGoesOnToImport', (tester) async {
      final importer = await shareTooBigFor(tester, free: 1000 * BYTES);

      await tester.tap(find.text('Continue anyway'));
      await tester.pumpAndSettle();
      expect(find.text('Add 2 items for'), findsOneWidget);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(importer.imports, hasLength(1));
      expect(find.text('3 added to October 2026'), findsOneWidget);
    });

    testWidgets('missingSizeCountsAsZero', (tester) async {
      source = FakeShareSource(
        pending: <Uri>[uriA, uriB],
        infos: <Uri, SharedItemInfo>{
          uriA: const SharedItemInfo(displayName: 'a.mp4', sizeBytes: 600 * BYTES),
          uriB: const SharedItemInfo(displayName: 'b.mp4'),
        },
      );
      await start(
        tester,
        progressWith(threeItems),
        analyzer: FakeMediaAnalyzer(free: 1150 * BYTES),
      );
      await receive(tester);

      expect(find.text('Add 2 items for'), findsOneWidget);
      expect(find.text(en.lowStorageMessage), findsNothing);
    });

    testWidgets('anUnexpectedErrorEndsInTheFailedStateAndLetsTheParentLeave', (tester) async {
      final importer = FakeShareImporter(<share.ImportProgress>[
        progressWith(const <MediaItem>[]),
      ], error: StateError('bug in the import'));
      final container = await start(tester, progressWith(threeItems), importer: importer);
      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(find.text(en.receiveShareFailed), findsOneWidget);
      expect(container.read(busyWorkProvider), isNull);
      expect(appChannel.keepScreenOn, <bool>[true, false]);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ShareReceiveScreen), findsNothing);
    });

    testWidgets('theImportRunsAsBackgroundWorkThatSaysWhatIsBeingAdded', (tester) async {
      await start(
        tester,
        progressWith(threeItems),
        events: <share.ImportProgress>[
          share.ImportProgress(done: 1, total: 3, imported: threeItems.sublist(0, 1), failed: []),
          progressWith(threeItems),
        ],
      );
      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(appChannel.backgroundWork, <String>['start:import', 'finish:true']);
      expect(appChannel.backgroundProgress, <double>[1 / 3, 1]);
      final notice = appChannel.workNotices.single;
      expect(notice.title, en.importNotificationTitle(3, 'Mia'));
      expect(notice.progressText, en.importNotificationProgress);
      expect(notice.doneTitle, en.importNotificationDone);
      expect(notice.doneText, en.importNotificationDoneText);
      expect(notice.failedText, en.receiveShareFailed);
      expect(notice.progressChannelName, en.workProgressChannel);
      expect(notice.resultChannelName, en.workResultChannel);
      expect(find.text(en.otherAppsMeanwhile), findsNothing);
    });

    testWidgets('aFailedImportEndsItsBackgroundWorkAsFailed', (tester) async {
      final importer = FakeShareImporter(<share.ImportProgress>[
        progressWith(const <MediaItem>[]),
      ], error: StateError('bug in the import'));
      await start(tester, progressWith(threeItems), importer: importer);
      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(appChannel.backgroundWork, <String>['start:import', 'finish:false']);
    });

    testWidgets('theFirstImportAsksOnceToShowNotifications', (tester) async {
      final settings = FakeAppSettings(hintsSeen: true);
      await start(tester, progressWith(threeItems), settings: settings);
      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(appChannel.notificationPermissionRequests, 1);
      expect(settings.notificationPermissionAsked, isTrue);
    });

    testWidgets('anImportAfterTheQuestionWasAskedDoesNotAskAgain', (tester) async {
      final settings = FakeAppSettings(hintsSeen: true)..notificationPermissionAsked = true;
      await start(tester, progressWith(threeItems), settings: settings);
      await receive(tester);
      await tester.tap(find.text('Mia'));
      await tester.pumpAndSettle();

      expect(appChannel.notificationPermissionRequests, 0);
      expect(appChannel.backgroundWork, <String>['start:import', 'finish:true']);
    });

    testWidgets('tappingAChildTwiceImportsOnce', (tester) async {
      final importer = FakeShareImporter(<share.ImportProgress>[progressWith(threeItems)]);
      await start(tester, progressWith(threeItems), importer: importer);
      await receive(tester);

      await tester.tap(find.text('Mia'));
      await tester.tap(find.text('Mia'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(importer.imports, hasLength(1));
      expect(appChannel.keepScreenOn, <bool>[true, false]);
    });

    testWidgets('tappingAddTwiceAddsOneChild', (tester) async {
      repository = FakeMonthRepository(plans: <int, MonthPlan>{});
      final importer = FakeShareImporter(<share.ImportProgress>[progressWith(const <MediaItem>[])]);
      await start(tester, progressWith(const <MediaItem>[]), importer: importer);
      await receive(tester);

      await tester.enterText(find.byType(TextField), 'Leo');
      await tester.tap(find.text('Add'));
      await tester.tap(find.text('Add'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(repository.addedChildren, <String>['Leo']);
      expect(importer.imports, hasLength(1));
    });
  });
}

const int BYTES = 1024 * 1024;

/// Remembers how often the repository had released deferred files when the import began.
class _ReleasesAtImport extends FakeShareImporter {
  _ReleasesAtImport(this._repository, super.progress);

  final FakeMonthRepository _repository;
  int? releasesAtImport;

  @override
  Stream<share.ImportProgress> import(List<Uri> uris) {
    releasesAtImport = _repository.releases;
    return super.import(uris);
  }
}
