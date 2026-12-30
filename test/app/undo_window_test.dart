import 'dart:async';
import 'dart:io';

import 'package:app/app/providers.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/database.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/import/media_store.dart';
import 'package:app/render/render_files.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/fixtures.dart';
import '../ui/fakes.dart';

const String RENDER_NAME = 'Mia October 2026.mp4';

void main() {
  group('on the real repository', () {
    late Directory root;
    late MediaStore store;
    late AppDatabase db;
    late MonthRepository repository;
    late ProviderContainer container;
    late int childId;
    late int october;

    setUp(() async {
      root = Directory.systemTemp.createTempSync('undo_window_test');
      store = MediaStore(root);
      db = AppDatabase(NativeDatabase.memory());
      repository = MonthRepository(db, store);
      container = ProviderContainer(
        overrides: [monthRepositoryProvider.overrideWithValue(repository)],
      );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
      root.deleteSync(recursive: true);
    });

    UndoWindow window() => container.read(undoWindowProvider.notifier);

    /// A photo on [day] whose files are in the store.
    Future<MediaItem> storedPhoto(String key, int day) async {
      await store.prepare(key);
      File(store.stillPathFor(key)).writeAsStringSync('x');
      await store.markImported(key);
      return item(key, at(day), MediaKind.photo);
    }

    bool exists(String key) =>
        Directory(root.path)
            .listSync(recursive: true)
            .any((entity) => entity.path.contains(store.folderNameFor(key)));

    /// Mia's October with photos "a" on day 3 and "b" on day 4, rendered and shared.
    Future<File> sharedOctober() async {
      childId = (await repository.addChild('Mia')).id;
      october = await repository.openMonth(childId, YEAR, MONTH);
      await repository.savePlan(
        october,
        build([await storedPhoto('a', 3), await storedPhoto('b', 4)]),
      );
      final render = File(RenderFiles(root).pathFor(october, RENDER_NAME))
        ..createSync(recursive: true)
        ..writeAsStringSync('video');
      await repository.markRendered(october, render.path);
      await repository.markExported(october, kind: ExportKind.share, at: DateTime.utc(2026, 11));
      return render;
    }

    Future<void> remove(MonthRepository on, String key) {
      return on.removeItem(childId: childId, monthId: october, itemKey: key, offsetAt: plusOneHour);
    }

    test('undoRestoresWhatTheActionChanged', () async {
      final render = await sharedOctober();
      final cached = await container.read(monthPlanProvider(october).future);
      expect(cached.items.keys, containsAll(<String>['a', 'b']));

      await window().perform(childIds: {childId}, action: (repository) => remove(repository, 'a'));
      expect((await repository.loadPlan(october)).items.keys, <String>['b']);
      expect(container.read(undoWindowProvider), isTrue);

      expect(await window().undo(), isTrue);

      expect(container.read(undoWindowProvider), isFalse);
      // The cached plan was invalidated, so every screen loads the restored month.
      final reloaded = await container.read(monthPlanProvider(october).future);
      expect(reloaded.items.keys, containsAll(<String>['a', 'b']));
      expect(reloaded.slots[d(3)]!.itemKey, 'a');
      final summary = (await container.read(monthsProvider(childId).future)).single;
      expect(summary.status, MonthStatus.exported);
      expect(summary.outputPath, render.path);
      expect(exists('a'), isTrue);
      expect(render.existsSync(), isTrue);
      expect(await window().undo(), isFalse);
    });

    test('settleReleasesTheFreedFiles', () async {
      final render = await sharedOctober();
      await window().perform(childIds: {childId}, action: (repository) => remove(repository, 'a'));
      expect(exists('a'), isTrue);

      await window().settle();

      expect(exists('a'), isFalse);
      expect(render.existsSync(), isFalse);
      expect(exists('b'), isTrue);
      expect(container.read(undoWindowProvider), isFalse);
      expect(await window().undo(), isFalse);
      expect((await repository.loadPlan(october)).items.keys, <String>['b']);
    });

    test('aSecondActionSettlesTheFirst', () async {
      await sharedOctober();
      await window().perform(childIds: {childId}, action: (repository) => remove(repository, 'a'));

      await window().perform(childIds: {childId}, action: (repository) => remove(repository, 'b'));

      expect(exists('a'), isFalse);
      expect(exists('b'), isTrue);
      expect(await window().undo(), isTrue);
      // Only the second action comes back: the first one's window ended when it started.
      expect((await repository.loadPlan(october)).items.keys, <String>['b']);
      expect(exists('b'), isTrue);
    });

    test('aFailedActionLeavesNothingPending', () async {
      await sharedOctober();
      await window().perform(childIds: {childId}, action: (repository) => remove(repository, 'a'));

      await expectLater(
        window().perform(
          childIds: {childId},
          action: (repository) async {
            await remove(repository, 'b');
            throw const FileSystemException('disk full');
          },
        ),
        throwsA(isA<FileSystemException>()),
      );

      expect(container.read(undoWindowProvider), isFalse);
      expect(await window().undo(), isFalse);
      // The first window was settled, and what the failed action wrote stays with its files freed.
      expect(exists('a'), isFalse);
      expect(exists('b'), isFalse);
      expect((await repository.loadPlan(october)).items, isEmpty);
    });

    test('aProcessKillKeepsTheActionAndTheNextStartFreesItsFiles', () async {
      final render = await sharedOctober();
      await window().perform(childIds: {childId}, action: (repository) => remove(repository, 'a'));

      // Killed within the window: the container goes without the window ever settling.
      container.dispose();
      container = ProviderContainer();
      expect(exists('a'), isTrue);
      expect(render.existsSync(), isTrue);

      // The next start, on the same database and files.
      final restarted = MonthRepository(db, store);
      await restarted.collectOrphans();
      await RenderFiles(root).sweep(openMonthRenders: await restarted.openMonthRenders());

      expect(exists('a'), isFalse);
      expect(render.existsSync(), isFalse);
      expect(exists('b'), isTrue);
      expect((await restarted.loadPlan(october)).items.keys, <String>['b']);
      expect((await restarted.months(childId)).single.status, MonthStatus.draft);
    });
  });

  group('on a fake repository', () {
    late FakeMonthRepository repository;
    late ProviderContainer container;

    setUp(() {
      repository = FakeMonthRepository(
        children: const <Child>[Child(id: 1, name: 'Mia')],
        plans: <int, MonthPlan>{},
      );
      container = ProviderContainer(
        overrides: [monthRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
    });

    UndoWindow window() => container.read(undoWindowProvider.notifier);

    Future<int> openOctober() => window().perform(
      childIds: {1},
      action: (repository) => repository.openMonth(1, YEAR, MONTH),
    );

    testWidgets('theWindowEndsAfterFiveSecondsAndReleasesFiles', (tester) async {
      expect(UNDO_WINDOW, const Duration(seconds: 5));
      final monthId = await openOctober();
      expect(monthId, FakeMonthRepository.NEW_MONTH_ID);

      await tester.pump(UNDO_WINDOW - const Duration(milliseconds: 1));
      expect(container.read(undoWindowProvider), isTrue);
      expect(repository.releases, 0);

      await tester.pump(const Duration(milliseconds: 1));
      expect(container.read(undoWindowProvider), isFalse);
      expect(repository.releases, 1);

      expect(await window().undo(), isFalse);
      expect(repository.restores, 0);
      expect(await repository.months(1), hasLength(1));
    });

    testWidgets('undoBeforeTheWindowEndsRestoresAndThenReleases', (tester) async {
      repository.callLog = <String>[];
      await openOctober();
      await tester.pump(UNDO_WINDOW - const Duration(milliseconds: 1));

      expect(await window().undo(), isTrue);
      await tester.pump(UNDO_WINDOW);

      // Restored first; releasing afterwards keeps what the restore brought back.
      expect(repository.callLog, <String>['snapshot', 'restore', 'release']);
      expect(await repository.months(1), isEmpty);
    });

    testWidgets('restoresCountsUndosBeforeTheyWriteAndWhenIdleWaitsForThem', (tester) async {
      await openOctober();
      final gate = repository.restoreGate = Completer<void>();
      var counted = -1;
      container.listen<bool>(undoWindowProvider, (_, _) => counted = window().restores);

      final undone = window().undo();
      var idle = false;
      unawaited(window().whenIdle().then((_) => idle = true));
      await tester.pump();

      // Counted when the state turned false, before the restore wrote anything.
      expect(counted, 1);
      expect(repository.restores, 0);
      expect(idle, isFalse);
      gate.complete();
      expect(await undone, isTrue);
      await tester.pump();
      expect(idle, isTrue);
      expect(await window().undo(), isFalse);
      expect(window().restores, 1);
    });

    testWidgets('restoringLastsFromTheCountUntilTheRestoreIsWritten', (tester) async {
      await openOctober();
      final gate = repository.restoreGate = Completer<void>();
      expect(window().restoring, isFalse);

      final undone = window().undo();
      await tester.pump();

      // A screen opened now reads the new count while the cached plan is still the old one.
      expect(window().restores, 1);
      expect(window().restoring, isTrue);
      gate.complete();
      expect(await undone, isTrue);
      expect(window().restoring, isFalse);
    });

    testWidgets('anUndoForAnEarlierEntryDoesNothing', (tester) async {
      await openOctober();
      final first = window().pendingEntry;
      await window().perform(
        childIds: {1},
        action: (repository) => repository.openMonth(1, YEAR, MONTH + 1),
      );

      expect(await window().undo(entry: first), isFalse);
      expect(await repository.months(1), hasLength(2));
      expect(container.read(undoWindowProvider), isTrue);
      await window().settle();
    });

    testWidgets('aFailingReleaseIsLoggedAndEndsTheWindow', (tester) async {
      repository.releaseFailure = const FileSystemException('busy', '/media/a');
      await openOctober();

      final logged = await capturingDebugPrint(() => window().settle());

      expect(logged.single, contains('busy'));
      expect(container.read(undoWindowProvider), isFalse);
      expect(await window().undo(), isFalse);
    });
  });
}
