import 'dart:io';

import 'package:app/data/database.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_builder.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/import/media_store.dart';
import 'package:app/ui/share_flow.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/fixtures.dart';

/// Collects debugPrint output while [body] runs.
Future<List<String>> capturingDebugPrint(Future<void> Function() body) async {
  final logged = <String>[];
  final originalDebugPrint = debugPrint;
  debugPrint = (message, {wrapWidth}) => logged.add(message ?? '');
  try {
    await body();
  } finally {
    debugPrint = originalDebugPrint;
  }
  return logged;
}

/// A fixed export time, so tests don't depend on the wall clock.
final DateTime exportedAt = DateTime.utc(2026, 11, 3, 18, 30, 15, 250);

void main() {
  late Directory root;
  late MediaStore store;
  late AppDatabase db;
  late MonthRepository repository;

  setUp(() {
    root = Directory.systemTemp.createTempSync('month_repository_test');
    store = MediaStore(root);
    db = AppDatabase(NativeDatabase.memory());
    repository = MonthRepository(db, store);
  });

  tearDown(() async {
    await db.close();
    root.deleteSync(recursive: true);
  });

  /// An item whose paths point into the store; files are written when [withFiles] is set.
  Future<MediaItem> storedItem(
    String key,
    int day,
    MediaKind kind, {
    bool withFiles = true,
    String content = 'x',
  }) async {
    final isPhoto = kind == MediaKind.photo;
    if (withFiles) {
      await store.prepare(key);
      File(store.stillPathFor(key)).writeAsStringSync(content);
      if (!isPhoto) {
        File(store.videoPathFor(key)).writeAsStringSync(content);
      }
      await store.markImported(key);
    }
    return MediaItem(
      key: key,
      createTimeUtc: at(day),
      kind: kind,
      filename: '$key.jpg',
      width: DEFAULT_WIDTH,
      height: DEFAULT_HEIGHT,
      durationMs: isPhoto ? 0 : 3000,
      scores: isPhoto ? const <double>[] : const <double>[0.1, 0.9, 0.2, 0.3],
      videoPath: isPhoto ? null : store.videoPathFor(key),
      stillPath: store.stillPathFor(key),
    );
  }

  MonthPlan planOf(List<MediaItem> items) => build(items);

  Future<int> newMonth(String childName) async {
    final child = await repository.addChild(childName);
    return repository.openMonth(child.id, YEAR, MONTH);
  }

  bool exists(String key) =>
      Directory(root.path)
          .listSync(recursive: true)
          .any((entity) => entity.path.contains(store.folderNameFor(key)));

  group('markViewed', () {
    test('checksTheDayAndKeepsTheFinishedVideo', () async {
      final monthId = await newMonth('Mia');
      await repository.savePlan(monthId, planOf([await storedItem('a', 3, MediaKind.video)]));
      await repository.markRendered(monthId, '/out/month.mp4');
      expect((await repository.loadPlan(monthId)).slots[d(3)]!.isChecked, isFalse);

      await repository.markViewed(monthId, d(3), 'a');

      final loaded = await repository.loadPlan(monthId);
      expect(loaded.slots[d(3)]!.isChecked, isTrue);
      expect(loaded.slots[d(3)]!.isAutomatic, isTrue);
      expect(loaded.checkedCount, 1);
      expect(await repository.renderOfOpenMonth(monthId), '/out/month.mp4');
    });

    // The editor saves the plan it loaded, which doesn't know of days viewed since.
    test('survivesSavingAPlanLoadedBefore', () async {
      final monthId = await newMonth('Mia');
      await repository.savePlan(
        monthId,
        planOf([
          await storedItem('a', 3, MediaKind.video),
          await storedItem('b', 4, MediaKind.video),
        ]),
      );
      final older = await repository.loadPlan(monthId);
      await repository.markViewed(monthId, d(3), 'a');

      await repository.savePlan(monthId, older.setCrop(d(4), 0.2));

      final loaded = await repository.loadPlan(monthId);
      expect(loaded.slots[d(3)]!.isChecked, isTrue);
      expect(loaded.checkedCount, 2);
    });

    test('endsWhenTheDayGetsAnotherClipByItself', () async {
      final monthId = await newMonth('Mia');
      final plan = planOf([
        await storedItem('a', 3, MediaKind.video),
        await storedItem('b', 3, MediaKind.video),
      ]);
      await repository.savePlan(monthId, plan);
      final chosen = plan.slots[d(3)]!.itemKey;
      await repository.markViewed(monthId, d(3), chosen);

      final viewed = await repository.loadPlan(monthId);
      await repository.savePlan(monthId, viewed.removeItem(chosen, plusOneHour));

      final loaded = await repository.loadPlan(monthId);
      expect(loaded.slots[d(3)]!.itemKey, isNot(chosen));
      expect(loaded.slots[d(3)]!.isChecked, isFalse);
    });

    test('ignoresAClipTheDayNoLongerHasAndADoneMonth', () async {
      final monthId = await newMonth('Mia');
      await repository.savePlan(monthId, planOf([await storedItem('a', 3, MediaKind.video)]));
      await repository.markViewed(monthId, d(3), 'gone');
      expect((await repository.loadPlan(monthId)).checkedCount, 0);

      await repository.markDone(monthId);
      await repository.markViewed(monthId, d(3), 'a');
      expect((await repository.loadPlan(monthId)).checkedCount, 0);
    });
  });

  test('planRoundTrip', () async {
    final video = await storedItem('video', 3, MediaKind.video);
    final photo = await storedItem('photo', 4, MediaKind.photo);
    final spare = await storedItem('spare', 5, MediaKind.motionPhoto);
    final other = await storedItem('other', 12, MediaKind.photo);
    final unused = await storedItem('other2', 12, MediaKind.photo);
    final spare2 = await storedItem('spare2', 5, MediaKind.motionPhoto);
    var plan = planOf([video, photo, spare, spare2, other, unused]);
    plan = plan.setStart(d(3), 1000).setCrop(d(3), 0.2);
    // An automatic borrow, as older versions saved them; they must still load as they were.
    plan = withAutoBorrow(plan, d(6), plan.slots[d(5)]!.itemKey == 'spare' ? 'spare2' : 'spare');
    plan = plan.assign(d(8), 'other2'); // borrowed, manual
    plan = plan.clear(d(10));
    final monthId = await newMonth('Mia');

    await repository.savePlan(monthId, plan);
    final loaded = await repository.loadPlan(monthId);

    expect(loaded.year, YEAR);
    expect(loaded.month, MONTH);
    expect(loaded.dismissedDays, {d(10)});
    expect(loaded.slots.keys.toSet(), plan.slots.keys.toSet());
    for (final day in plan.days) {
      expect(loaded.statusOf(day), plan.statusOf(day), reason: '$day');
      final expected = plan.slots[day];
      final actual = loaded.slots[day];
      expect(actual?.itemKey, expected?.itemKey);
      expect(actual?.startMs, expected?.startMs);
      expect(actual?.cropX, expected?.cropX);
      expect(actual?.origin, expected?.origin);
      expect(actual?.isAutomatic, expected?.isAutomatic);
    }
    expect(loaded.slots[d(3)]!.cropX, 0.2);
    expect(loaded.slots[d(3)]!.startMs, 1000);
    expect(loaded.slots[d(3)]!.isAutomatic, isFalse);
    expect(loaded.slots[d(4)]!.isAutomatic, isTrue);
    expect(loaded.slots[d(6)]!.origin, SlotOrigin.borrowed);
    expect(loaded.slots[d(6)]!.isAutomatic, isTrue);
    expect(loaded.slots[d(8)]!.origin, SlotOrigin.borrowed);
    expect(loaded.slots[d(8)]!.isAutomatic, isFalse);
    expect(loaded.captureDays, plan.captureDays);
    for (final entry in plan.items.entries) {
      final back = loaded.items[entry.key]!;
      expect(back.createTimeUtc, entry.value.createTimeUtc);
      expect(back.kind, entry.value.kind);
      expect(back.scores, entry.value.scores);
      expect(back.videoPath, entry.value.videoPath);
      expect(back.stillPath, entry.value.stillPath);
      expect(back.durationMs, entry.value.durationMs);
    }
  });

  test('uncertainFlagRoundTrips', () async {
    final guessed = (await storedItem('guessed', 3, MediaKind.video)).copyWith(dateUncertain: true);
    final known = await storedItem('known', 4, MediaKind.photo);
    final monthId = await newMonth('Mia');

    await repository.savePlan(monthId, planOf([guessed, known]));
    final loaded = await repository.loadPlan(monthId);

    expect(loaded.items['guessed']!.dateUncertain, isTrue);
    expect(loaded.items['known']!.dateUncertain, isFalse);
  });

  test('savePlanReplacesPreviousRows', () async {
    final first = await storedItem('first', 3, MediaKind.photo);
    final monthId = await newMonth('Mia');
    await repository.savePlan(monthId, planOf([first]));
    await repository.savePlan(monthId, planOf(<MediaItem>[]));

    final loaded = await repository.loadPlan(monthId);

    expect(loaded.items, isEmpty);
    expect(loaded.slots, isEmpty);
  });

  test('editingExportedReturnsToDraft', () async {
    final photo = await storedItem('photo', 3, MediaKind.photo);
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    await repository.markRendered(monthId, '/out/month.mp4');
    await repository.markExported(monthId, kind: ExportKind.share, at: exportedAt);

    await repository.savePlan(monthId, planOf([photo]));

    final summary = (await repository.months(childId)).single;
    expect(summary.status, MonthStatus.draft);
    expect(summary.exportCount, 1);
  });

  test('doneIsReadOnly', () async {
    final monthId = await newMonth('Mia');
    await repository.markDone(monthId);

    expect(
      () => repository.savePlan(monthId, planOf(<MediaItem>[])),
      throwsA(isA<MonthIsDoneException>()),
    );
  });

  test('releaseKeepsSharedMedia', () async {
    final shared = await storedItem('K', 3, MediaKind.video);
    final onlyA = await storedItem('A-only', 4, MediaKind.photo);
    final monthA = await newMonth('A');
    final monthB = await newMonth('B');
    await repository.savePlan(monthA, planOf([shared, onlyA]));
    await repository.savePlan(monthB, planOf([shared]));

    await repository.markDone(monthA);

    expect(File(store.videoPathFor('K')).existsSync(), isTrue);
    expect(exists('A-only'), isFalse);

    await repository.markDone(monthB);

    expect(exists('K'), isFalse);
  });

  test('discardReleasesMediaAndDeletesMonth', () async {
    final photo = await storedItem('photo', 3, MediaKind.photo);
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    await repository.savePlan(monthId, planOf([photo]));

    await repository.discardMonth(monthId);

    expect(exists('photo'), isFalse);
    expect(await repository.months(childId), isEmpty);
  });

  test('collectOrphansRemovesUnreferencedAndPartialFolders', () async {
    final kept = await storedItem('kept', 3, MediaKind.photo);
    await storedItem('orphan', 4, MediaKind.photo);
    await store.prepare('partial');
    File(store.stillPathFor('partial')).writeAsStringSync('half');
    final monthId = await newMonth('Mia');
    await repository.savePlan(monthId, planOf([kept]));

    await repository.collectOrphans();

    expect(exists('kept'), isTrue);
    expect(exists('orphan'), isFalse);
    expect(exists('partial'), isFalse);
  });

  test('collectOrphansIgnoresDoneMonths', () async {
    final photo = await storedItem('photo', 3, MediaKind.photo);
    final monthId = await newMonth('Mia');
    await repository.savePlan(monthId, planOf([photo]));
    await repository.markDone(monthId);
    await storedItem('photo', 3, MediaKind.photo);

    await repository.collectOrphans();

    expect(exists('photo'), isFalse);
  });

  test('openMonthRendersListsMonthsThatAreNotDoneWithTheirRender', () async {
    final child = await repository.addChild('Mia');
    final august = await repository.openMonth(child.id, YEAR, 8);
    final september = await repository.openMonth(child.id, YEAR, 9);
    final october = await repository.openMonth(child.id, YEAR, 10);
    await repository.markRendered(september, '/renders/$september/month.mp4');
    await repository.markRendered(october, '/renders/$october/month.mp4');
    await repository.markDone(september);

    expect(await repository.openMonthRenders(), <int, String?>{
      august: null,
      october: '/renders/$october/month.mp4',
    });
  });

  test('openMonthIsIdempotent', () async {
    final child = await repository.addChild('Mia');

    final first = await repository.openMonth(child.id, YEAR, MONTH);
    final second = await repository.openMonth(child.id, YEAR, MONTH);

    expect(second, first);
    expect(await repository.months(child.id), hasLength(1));
  });

  test('addedChildIsListed', () async {
    final child = await repository.addChild('Mia');

    final stored = (await repository.children()).single;
    expect(stored.id, child.id);
    expect(stored.name, 'Mia');
  });

  test('renameChildKeepsItsMonths', () async {
    final child = await repository.addChild('Mia');
    final other = await repository.addChild('Leo');
    final monthId = await repository.openMonth(child.id, 2026, 10);

    await repository.renameChild(child.id, 'Mila');

    final names = (await repository.children()).map((stored) => stored.name);
    expect(names, <String>['Mila', 'Leo']);
    expect((await repository.months(child.id)).single.id, monthId);
    expect((await repository.months(other.id)), isEmpty);
  });

  test('storageBytesSumsFiles', () async {
    final video = await storedItem('video', 3, MediaKind.video, content: '12345');
    final photo = await storedItem('photo', 4, MediaKind.photo, content: '123');
    final missing = await storedItem('missing', 5, MediaKind.photo, withFiles: false);
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    await repository.savePlan(monthId, planOf([video, photo, missing]));

    final summary = (await repository.months(childId)).single;

    // video: 5 + 5, photo: 3, missing: none.
    expect(summary.storageBytes, 13);
    expect(summary.filledCount, 3);
    expect(summary.dayCount, 31);
  });

  test('keysInMonthListsItemKeys', () async {
    final photo = await storedItem('photo', 3, MediaKind.photo);
    final monthId = await newMonth('Mia');
    await repository.savePlan(monthId, planOf([photo]));

    expect(await repository.keysInMonth(monthId), {'photo'});
  });

  test('markDoneSetsStatusDone', () async {
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;

    await repository.markDone(monthId);

    expect((await repository.months(childId)).single.status, MonthStatus.done);
  });

  test('renderAndExportOnDoneMonthThrow', () async {
    final monthId = await newMonth('Mia');
    await repository.markDone(monthId);

    expect(
      () => repository.markRendered(monthId, '/out.mp4'),
      throwsA(isA<MonthIsDoneException>()),
    );
    expect(
      () => repository.markExported(monthId, kind: ExportKind.share, at: exportedAt),
      throwsA(isA<MonthIsDoneException>()),
    );
  });

  test('markExportedRecordsKindAndTime', () async {
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    expect((await repository.months(childId)).single.lastExportAt, isNull);
    expect((await repository.months(childId)).single.lastExportKind, isNull);
    await repository.markRendered(monthId, '/out.mp4');

    await repository.markExported(monthId, kind: ExportKind.share, at: exportedAt);
    final later = exportedAt.add(const Duration(days: 2));
    await repository.markExported(monthId, kind: ExportKind.save, at: later);

    final summary = (await repository.months(childId)).single;
    expect(summary.lastExportAt, later);
    expect(summary.lastExportAt!.isUtc, isTrue);
    expect(summary.lastExportKind, ExportKind.save);
    expect(summary.exportCount, 2);
  });

  test('unreadableExportFieldsLeaveTheMonthListWorking', () async {
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    await repository.markRendered(monthId, '/out.mp4');
    await repository.markExported(monthId, kind: ExportKind.share, at: exportedAt);
    // A value this version doesn't know, as a newer version or a damaged row could leave.
    await (db.update(db.months)..where((t) => t.id.equals(monthId))).write(
      const MonthsCompanion(lastExportKind: Value('mail'), lastExportAt: Value('yesterday')),
    );

    final summary = (await repository.months(childId)).single;

    expect(summary.lastExportKind, isNull);
    expect(summary.lastExportAt, isNull);
    expect(summary.exportCount, 1);
  });

  test('summaryListsFilledDays', () async {
    final video = await storedItem('video', 3, MediaKind.video);
    final photo = await storedItem('photo', 4, MediaKind.photo);
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    await repository.savePlan(monthId, planOf([video, photo]).clear(d(10)));

    final summary = (await repository.months(childId)).single;

    expect(summary.filledDays, {3, 4});
  });

  test('markExportedRequiresRendered', () async {
    final monthId = await newMonth('Mia');

    await expectLater(
      repository.markExported(monthId, kind: ExportKind.share, at: exportedAt),
      throwsStateError,
    );
  });

  test('reexportIncrementsCount', () async {
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    await repository.markRendered(monthId, '/out.mp4');
    await repository.markExported(monthId, kind: ExportKind.share, at: exportedAt);
    await repository.markExported(monthId, kind: ExportKind.share, at: exportedAt);

    final summary = (await repository.months(childId)).single;
    expect(summary.exportCount, 2);
    expect(summary.status, MonthStatus.exported);
  });

  test('savePlanClearsOutputPath', () async {
    final monthId = await newMonth('Mia');
    await repository.markRendered(monthId, '/out.mp4');

    await repository.savePlan(monthId, planOf(<MediaItem>[]));

    final row = await (db.select(db.months)..where((t) => t.id.equals(monthId))).getSingle();
    expect(row.outputPath, isNull);
  });

  /// A render file of [monthId] in the documents folder, recorded by [MonthRepository.markRendered].
  Future<File> renderedFile(int monthId) async {
    final file = File('${root.path}/renders/month-$monthId.mp4')
      ..createSync(recursive: true)
      ..writeAsStringSync('video');
    await repository.markRendered(monthId, file.path);
    return file;
  }

  test('summaryCountsItemsEvenOnClearedDays', () async {
    final photo = await storedItem('photo', 4, MediaKind.photo);
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    expect((await repository.months(childId)).single.itemCount, 0);

    await repository.savePlan(monthId, planOf([photo]).clear(d(4)));

    final summary = (await repository.months(childId)).single;
    expect(summary.itemCount, 1);
    expect(summary.filledCount, 0);
  });

  test('summaryCarriesOutputPath', () async {
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    expect((await repository.months(childId)).single.outputPath, isNull);

    await repository.markRendered(monthId, '/out/month.mp4');

    expect((await repository.months(childId)).single.outputPath, '/out/month.mp4');
  });

  test('storageBytesIncludesTheRender', () async {
    final photo = await storedItem('photo', 4, MediaKind.photo, content: '123');
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    await repository.savePlan(monthId, planOf([photo]));
    await renderedFile(monthId);

    // photo: 3, render: 'video' is 5.
    expect((await repository.months(childId)).single.storageBytes, 8);
  });

  test('markDoneDeletesRenderFile', () async {
    final monthId = await newMonth('Mia');
    final render = await renderedFile(monthId);

    await repository.markDone(monthId);

    expect(render.existsSync(), isFalse);
  });

  test('discardDeletesRenderFile', () async {
    final monthId = await newMonth('Mia');
    final render = await renderedFile(monthId);

    await repository.discardMonth(monthId);

    expect(render.existsSync(), isFalse);
  });

  test('savePlanDeletesStaleRenderFile', () async {
    final monthId = await newMonth('Mia');
    final render = await renderedFile(monthId);

    await repository.savePlan(monthId, planOf(<MediaItem>[]));

    expect(render.existsSync(), isFalse);
  });

  test('renderOfOpenMonthAnswersThePathAndChangesNothing', () async {
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    final render = await renderedFile(monthId);
    await repository.markExported(monthId, kind: ExportKind.share, at: exportedAt);

    final current = await repository.renderOfOpenMonth(monthId);

    // The old video stays the month's own until a new one is finished.
    final summary = (await repository.months(childId)).single;
    expect(current, render.path);
    expect(summary.status, MonthStatus.exported);
    expect(summary.outputPath, render.path);
  });

  test('renderOfOpenMonthOnDoneMonthThrows', () async {
    final monthId = await newMonth('Mia');
    await repository.markDone(monthId);

    await expectLater(repository.renderOfOpenMonth(monthId), throwsA(isA<MonthIsDoneException>()));
  });

  test('savePlanSurvivesAFailedRenderDeletion', () async {
    final monthId = await newMonth('Mia');
    final childId = (await repository.children()).single.id;
    // A non-empty folder where the render should be cannot be deleted as a file.
    final blocked = Directory('${root.path}/renders/blocked.mp4')..createSync(recursive: true);
    File('${blocked.path}/inside').writeAsStringSync('x');
    await repository.markRendered(monthId, blocked.path);

    final logged = await capturingDebugPrint(
      () => repository.savePlan(monthId, planOf(<MediaItem>[])),
    );

    expect((await repository.months(childId)).single.status, MonthStatus.draft);
    expect(logged.single, contains('blocked.mp4'));
  });

  test('missingRenderFileIsFine', () async {
    final doneMonth = await newMonth('A');
    final discarded = await newMonth('B');
    final childId = (await repository.children()).first.id;
    await repository.markRendered(doneMonth, '${root.path}/renders/gone.mp4');
    await repository.markRendered(discarded, '${root.path}/renders/gone-too.mp4');

    await repository.markDone(doneMonth);
    await repository.discardMonth(discarded);

    expect((await repository.months(childId)).single.status, MonthStatus.done);
  });

  test('openMonthRejectsInvalidMonth', () async {
    final child = await repository.addChild('Mia');

    await expectLater(repository.openMonth(child.id, YEAR, 13), throwsArgumentError);
    await expectLater(repository.openMonth(child.id, YEAR, 0), throwsArgumentError);
  });

  test('foreignKeysAreEnforced', () async {
    expect(() => repository.openMonth(999, YEAR, MONTH), throwsA(isA<Exception>()));
  });

  test('discardKeepsFilesSharedWithOpenMonth', () async {
    final shared = await storedItem('K', 3, MediaKind.photo);
    final monthA = await newMonth('A');
    final monthB = await newMonth('B');
    await repository.savePlan(monthA, planOf([shared]));
    await repository.savePlan(monthB, planOf([shared]));

    await repository.discardMonth(monthA);

    expect(exists('K'), isTrue);
  });

  group('uncertain dates', () {
    late int childId;
    late int october;

    /// Mia's October: a guessed WhatsApp clip alone on day 3, a photo on day 4 and day 20 empty.
    Future<MediaItem> guessedOctober() async {
      final guessed = (await storedItem('wa', 3, MediaKind.video)).copyWith(dateUncertain: true);
      final photo = await storedItem('photo', 4, MediaKind.photo);
      childId = (await repository.addChild('Mia')).id;
      october = await repository.openMonth(childId, YEAR, MONTH);
      await repository.savePlan(october, planOf([guessed, photo]));
      return guessed;
    }

    Future<MonthStatus> statusOf(int monthId) async {
      final row = await (db.select(db.months)..where((t) => t.id.equals(monthId))).getSingle();
      return MonthStatus.values.byName(row.status);
    }

    test('confirmDateClearsTheMarker', () async {
      final guessed = await guessedOctober();
      final before = await repository.loadPlan(october);
      final render = await renderedFile(october);

      await repository.confirmDate(october, 'wa');

      final after = await repository.loadPlan(october);
      expect(after.items['wa']!.dateUncertain, isFalse);
      expect(after.items['wa']!.createTimeUtc, guessed.createTimeUtc);
      expect(after.captureDays, before.captureDays);
      expect(after.slots.keys, unorderedEquals(before.slots.keys));
      for (final day in before.slots.keys) {
        expect(after.slots[day]!.itemKey, before.slots[day]!.itemKey);
        expect(after.slots[day]!.startMs, before.slots[day]!.startMs);
      }
      // Only the marker changed, so the render still shows the month as planned.
      expect(await statusOf(october), MonthStatus.rendered);
      expect(render.existsSync(), isTrue);
    });

    test('moveWithinTheMonthFillsAnEmptyTargetDay', () async {
      await guessedOctober();

      final target = await repository.moveItem(
        childId: childId,
        fromMonthId: october,
        itemKey: 'wa',
        to: d(20),
        offsetAt: plusOneHour,
      );

      expect(target, october);
      final plan = await repository.loadPlan(october);
      final moved = plan.items['wa']!;
      expect(moved.dateUncertain, isFalse);
      expect(localDateOf(moved.createTimeUtc, plusOneHour), d(20));
      expect(plan.captureDays['wa'], d(20));
      expect(plan.slots[d(20)]!.itemKey, 'wa');
      expect(plan.slots[d(20)]!.origin, SlotOrigin.own);
      expect(plan.slots[d(3)], isNull);
      expect(plan.slots[d(4)]!.itemKey, 'photo');
    });

    test('moveToTheSameDayConfirmsTheDate', () async {
      final guessed = await guessedOctober();

      final target = await repository.moveItem(
        childId: childId,
        fromMonthId: october,
        itemKey: 'wa',
        to: d(3),
        offsetAt: plusOneHour,
      );

      expect(target, october);
      final plan = await repository.loadPlan(october);
      expect(plan.items['wa']!.dateUncertain, isFalse);
      expect(plan.items['wa']!.createTimeUtc, guessed.createTimeUtc);
      expect(plan.slots[d(3)]!.itemKey, 'wa');
    });

    test('moveToAFilledDayBecomesASpare', () async {
      await guessedOctober();
      // A photo on every other day, day 3 included, so no day borrows the moved clip.
      final plan = await repository.loadPlan(october);
      await repository.savePlan(october, plan.addItems(fillerPhotos(<int>{4}), plusOneHour));

      await repository.moveItem(
        childId: childId,
        fromMonthId: october,
        itemKey: 'wa',
        to: d(4),
        offsetAt: plusOneHour,
      );

      final moved = await repository.loadPlan(october);
      expect(moved.slots[d(4)]!.itemKey, 'photo');
      expect(moved.slots[d(3)]!.itemKey, 'photo-3');
      expect(moved.captureDays['wa'], d(4));
      expect(moved.sparesOn(d(4)), 1);
      expect(moved.items['wa']!.dateUncertain, isFalse);
    });

    test('movingAcrossMonthsUpdatesBothPlans', () async {
      await guessedOctober();
      final august = LocalDate(YEAR, 8, 14);

      final target = await repository.moveItem(
        childId: childId,
        fromMonthId: october,
        itemKey: 'wa',
        to: august,
        offsetAt: plusOneHour,
      );

      expect(target, isNot(october));
      final months = await repository.months(childId);
      final created = months.singleWhere((month) => month.id == target);
      expect((created.year, created.month), (YEAR, 8));
      expect(created.status, MonthStatus.draft);
      final source = await repository.loadPlan(october);
      expect(source.items.containsKey('wa'), isFalse);
      expect(source.slots[d(3)], isNull);
      final moved = await repository.loadPlan(target);
      expect(moved.slots[august]!.itemKey, 'wa');
      expect(moved.items['wa']!.dateUncertain, isFalse);
      // The media stays: the new month still holds the item's files.
      expect(File(store.videoPathFor('wa')).existsSync(), isTrue);
    });

    test('moveIntoARenderedMonthReopensIt', () async {
      await guessedOctober();
      final september = await repository.openMonth(childId, YEAR, 9);
      final other = await storedItem('sept', 3, MediaKind.photo);
      await repository.savePlan(
        september,
        buildMonth(year: YEAR, month: 9, items: [other], offsetAt: plusOneHour),
      );
      final septemberRender = await renderedFile(september);
      final octoberRender = await renderedFile(october);

      final target = await repository.moveItem(
        childId: childId,
        fromMonthId: october,
        itemKey: 'wa',
        to: LocalDate(YEAR, 9, 10),
        offsetAt: plusOneHour,
      );

      expect(target, september);
      expect(await statusOf(september), MonthStatus.draft);
      expect(await statusOf(october), MonthStatus.draft);
      expect(septemberRender.existsSync(), isFalse);
      expect(octoberRender.existsSync(), isFalse);
      final plan = await repository.loadPlan(september);
      expect(plan.slots[LocalDate(YEAR, 9, 10)]!.itemKey, 'wa');
    });

    test('moveFromOrToADoneMonthIsRefused', () async {
      await guessedOctober();
      final september = await repository.openMonth(childId, YEAR, 9);
      await repository.markDone(september);

      await expectLater(
        repository.moveItem(
          childId: childId,
          fromMonthId: october,
          itemKey: 'wa',
          to: LocalDate(YEAR, 9, 10),
          offsetAt: plusOneHour,
        ),
        throwsA(isA<MonthIsDoneException>()),
      );
      final unchanged = await repository.loadPlan(october);
      expect(unchanged.slots[d(3)]!.itemKey, 'wa');
      expect(unchanged.items['wa']!.dateUncertain, isTrue);

      await repository.markDone(october);
      await expectLater(
        repository.moveItem(
          childId: childId,
          fromMonthId: october,
          itemKey: 'wa',
          to: LocalDate(YEAR, 8, 10),
          offsetAt: plusOneHour,
        ),
        throwsA(isA<MonthIsDoneException>()),
      );
      await expectLater(
        repository.confirmDate(october, 'wa'),
        throwsA(isA<MonthIsDoneException>()),
      );
      // The refused move created no month.
      final months = await repository.months(childId);
      expect(months.map((month) => month.month), unorderedEquals(<int>[9, 10]));
    });

    test('moveOnlyAffectsThisChild', () async {
      final guessed = await guessedOctober();
      final brother = await repository.addChild('Ben');
      final brothersOctober = await repository.openMonth(brother.id, YEAR, MONTH);
      await repository.savePlan(brothersOctober, planOf([guessed]));

      await repository.moveItem(
        childId: childId,
        fromMonthId: october,
        itemKey: 'wa',
        to: d(20),
        offsetAt: plusOneHour,
      );
      await repository.confirmDate(october, 'photo');

      final his = await repository.loadPlan(brothersOctober);
      expect(his.items['wa']!.dateUncertain, isTrue);
      expect(his.items['wa']!.createTimeUtc, guessed.createTimeUtc);
      expect(his.captureDays['wa'], d(3));
      expect(his.slots[d(3)]!.itemKey, 'wa');
    });

    /// Mia's October with the guessed clip "wa" on day 31, and her November, rendered, holding
    /// the clip only to lend it. Without [novemberPhotos] November's first day borrows it
    /// automatically, as older versions left it; with them it is only on offer.
    Future<int> clipLentToNovember({bool novemberPhotos = false}) async {
      final guessed = (await storedItem('wa', 31, MediaKind.video)).copyWith(dateUncertain: true);
      childId = (await repository.addChild('Mia')).id;
      october = await repository.openMonth(childId, YEAR, MONTH);
      await repository.savePlan(october, planOf([guessed]));
      final november = await repository.openMonth(childId, YEAR, 11);
      final built = buildMonth(
        year: YEAR,
        month: 11,
        items: <MediaItem>[
          guessed,
          if (novemberPhotos)
            for (var day = 1; day <= 30; day++)
              item('nov-$day', DateTime.utc(YEAR, 11, day, 10), MediaKind.photo),
        ],
        offsetAt: plusOneHour,
      );
      await repository.savePlan(
        november,
        novemberPhotos ? built : withAutoBorrow(built, LocalDate(YEAR, 11, 1), 'wa'),
      );
      await renderedFile(november);
      return november;
    }

    Future<void> moveClipTo(int day) {
      return repository.moveItem(
        childId: childId,
        fromMonthId: october,
        itemKey: 'wa',
        to: d(day),
        offsetAt: plusOneHour,
      );
    }

    test('aNeighbourStillWithinReachKeepsLendingTheClipWithItsNewDate', () async {
      final november = await clipLentToNovember();
      expect((await repository.loadPlan(november)).slots[LocalDate(YEAR, 11, 1)]!.itemKey, 'wa');

      await moveClipTo(30);

      final copy = await repository.loadPlan(november);
      expect(copy.items['wa']!.dateUncertain, isFalse);
      expect(copy.captureDays['wa'], d(30));
      expect(copy.slots[LocalDate(YEAR, 11, 1)]!.itemKey, 'wa');
      expect(await statusOf(november), MonthStatus.rendered);
    });

    test('aNeighbourOutOfReachDropsTheClipAndRefillsTheDayItLent', () async {
      final november = await clipLentToNovember();

      await moveClipTo(15);

      final dropped = await repository.loadPlan(november);
      expect(dropped.items.containsKey('wa'), isFalse);
      expect(dropped.slots[LocalDate(YEAR, 11, 1)], isNull);
      // Its video no longer shows the month as planned.
      expect(await statusOf(november), MonthStatus.draft);
    });

    test('aBorrowOutOfReachOfItsDayIsDroppedThoughTheMonthEdgeIsInReach', () async {
      final guessed = (await storedItem('wa', 31, MediaKind.video)).copyWith(dateUncertain: true);
      childId = (await repository.addChild('Mia')).id;
      october = await repository.openMonth(childId, YEAR, MONTH);
      await repository.savePlan(october, planOf([guessed]));
      // November 1 has its own photo; November 2 borrowed the clip automatically, as older
      // versions did.
      final november = await repository.openMonth(childId, YEAR, 11);
      final built = buildMonth(
        year: YEAR,
        month: 11,
        items: <MediaItem>[guessed, item('nov-1', DateTime.utc(YEAR, 11, 1, 10), MediaKind.photo)],
        offsetAt: plusOneHour,
      );
      await repository.savePlan(november, withAutoBorrow(built, LocalDate(YEAR, 11, 2), 'wa'));
      final lent = (await repository.loadPlan(november)).slots[LocalDate(YEAR, 11, 2)]!;
      expect((lent.itemKey, lent.isAutomatic), ('wa', true));
      await renderedFile(november);

      // October 30 still reaches November 1, but is three days from November 2.
      await moveClipTo(30);

      final after = await repository.loadPlan(november);
      expect(after.slots[LocalDate(YEAR, 11, 2)], isNull);
      expect(after.captureDays['wa'], d(30));
      expect(after.items['wa']!.dateUncertain, isFalse);
      expect(await statusOf(november), MonthStatus.draft);
    });

    test('anUnusedCopyOutOfReachGoesWithoutReopeningItsMonth', () async {
      final november = await clipLentToNovember(novemberPhotos: true);
      expect((await repository.loadPlan(november)).usedKeys, isNot(contains('wa')));

      await moveClipTo(15);

      final dropped = await repository.loadPlan(november);
      expect(dropped.items.containsKey('wa'), isFalse);
      expect(await statusOf(november), MonthStatus.rendered);
    });

    test('aMoveJustAcrossTheEdgeKeepsOfferingTheClipToTheMonthItLeft', () async {
      final november = await clipLentToNovember();

      final target = await repository.moveItem(
        childId: childId,
        fromMonthId: october,
        itemKey: 'wa',
        to: LocalDate(YEAR, 11, 1),
        offsetAt: plusOneHour,
      );

      expect(target, november);
      final arrived = await repository.loadPlan(november);
      expect(arrived.slots[LocalDate(YEAR, 11, 1)]!.itemKey, 'wa');
      expect(arrived.slots[LocalDate(YEAR, 11, 1)]!.origin, SlotOrigin.own);
      final left = await repository.loadPlan(october);
      expect(left.captureDays['wa'], LocalDate(YEAR, 11, 1));
      expect(left.items['wa']!.dateUncertain, isFalse);
      // October keeps the clip to borrow by hand, but no day takes it by itself.
      expect(left.items, contains('wa'));
      expect(left.usedKeys, isNot(contains('wa')));
      expect(left.borrowCandidates(d(31)).map((candidate) => candidate.item.key), contains('wa'));
    });

    test('moveIntoADismissedDayFillsIt', () async {
      await guessedOctober();
      final plan = await repository.loadPlan(october);
      await repository.savePlan(october, plan.clear(d(20)));

      await moveClipTo(20);

      final moved = await repository.loadPlan(october);
      expect(moved.slots[d(20)]!.itemKey, 'wa');
      expect(moved.dismissedDays, isNot(contains(d(20))));
    });

    test('storedItemsByKeyFindsThisChildsCopiesTrustedFirst', () async {
      final november = await clipLentToNovember();
      await repository.confirmDate(november, 'wa');
      final brother = await repository.addChild('Ben');
      final hisOctober = await repository.openMonth(brother.id, YEAR, MONTH);
      final his = await storedItem('his', 3, MediaKind.photo);
      await repository.savePlan(hisOctober, planOf([his]));

      final found = await repository.storedItemsByKey(childId, <String>['wa', 'his', 'nope']);

      expect(found.keys, <String>['wa']);
      expect(found['wa']!.dateUncertain, isFalse);
    });

    test('reshareAfterAMoveAcrossMonthsChangesNeitherMonth', () async {
      final guessed = await guessedOctober();
      final august = await repository.moveItem(
        childId: childId,
        fromMonthId: october,
        itemKey: 'wa',
        to: LocalDate(YEAR, 8, 14),
        offsetAt: plusOneHour,
      );
      final octoberBefore = await repository.loadPlan(october);
      final augustBefore = await repository.loadPlan(august);

      final result = await saveShare(repository, childId, <MediaItem>[guessed], plusOneHour);

      expect(result.added, isEmpty);
      final octoberAfter = await repository.loadPlan(october);
      final augustAfter = await repository.loadPlan(august);
      expect(octoberAfter.items.keys, unorderedEquals(octoberBefore.items.keys));
      expect(octoberAfter.items.containsKey('wa'), isFalse);
      expect(augustAfter.items.keys, unorderedEquals(augustBefore.items.keys));
      expect(augustAfter.items['wa']!.dateUncertain, isFalse);
    });
  });

  test('failedFileDeletionLeavesMonthDoneAndOrphansAreCollected', () async {
    final failing = _FailingMediaStore(root);
    final failingRepository = MonthRepository(db, failing);
    final photo = await storedItem('photo', 3, MediaKind.photo);
    final other = await storedItem('other', 4, MediaKind.photo);
    final doneMonth = await newMonth('A');
    final discarded = await newMonth('B');
    final childId = (await repository.children()).first.id;
    await repository.savePlan(doneMonth, planOf([photo]));
    await repository.savePlan(discarded, planOf([other]));

    await expectLater(failingRepository.markDone(doneMonth), throwsA(isA<FileSystemException>()));
    await expectLater(
      failingRepository.discardMonth(discarded),
      throwsA(isA<FileSystemException>()),
    );

    final months = await repository.months(childId);
    expect(months.single.status, MonthStatus.done);
    expect(exists('photo'), isTrue);
    await repository.collectOrphans();
    expect(exists('photo'), isFalse);
    expect(exists('other'), isFalse);
  });

  group('removing items', () {
    late int childId;
    late int october;

    /// Mia's October, rendered: two clips on day 3, one chosen and one spare, and a photo on
    /// every other day, so no day borrows the spare.
    Future<void> twoClipsOnDayThree() async {
      final first = await storedItem('a', 3, MediaKind.video);
      final second = await storedItem('b', 3, MediaKind.video);
      final photo = await storedItem('photo', 4, MediaKind.photo);
      childId = (await repository.addChild('Mia')).id;
      october = await repository.openMonth(childId, YEAR, MONTH);
      await repository.savePlan(
        october,
        planOf([
          first,
          second,
          photo,
          ...fillerPhotos(<int>{3, 4}),
        ]),
      );
      await renderedFile(october);
    }

    Future<MonthStatus> statusOf(int monthId) async {
      final row = await (db.select(db.months)..where((t) => t.id.equals(monthId))).getSingle();
      return MonthStatus.values.byName(row.status);
    }

    Future<void> remove(String key, {int? fromMonthId}) {
      return repository.removeItem(
        childId: childId,
        monthId: fromMonthId ?? october,
        itemKey: key,
        offsetAt: plusOneHour,
      );
    }

    test('removingTheChosenItemRefillsItsDayAndDropsTheRender', () async {
      await twoClipsOnDayThree();
      final chosen = (await repository.loadPlan(october)).slots[d(3)]!.itemKey;
      final spare = chosen == 'a' ? 'b' : 'a';
      final render = File((await repository.months(childId)).single.outputPath!);

      await remove(chosen);

      final plan = await repository.loadPlan(october);
      expect(plan.items.containsKey(chosen), isFalse);
      expect(plan.slots[d(3)]!.itemKey, spare);
      expect(plan.slots[d(4)]!.itemKey, 'photo');
      expect(await statusOf(october), MonthStatus.draft);
      expect(render.existsSync(), isFalse);
      expect(exists(chosen), isFalse);
      expect(exists(spare), isTrue);
    });

    test('removingASpareKeepsTheMonthAndItsRender', () async {
      await twoClipsOnDayThree();
      final before = await repository.loadPlan(october);
      final spare = before.slots[d(3)]!.itemKey == 'a' ? 'b' : 'a';
      final render = File((await repository.months(childId)).single.outputPath!);

      await remove(spare);

      final plan = await repository.loadPlan(october);
      expect(plan.items.containsKey(spare), isFalse);
      expect(plan.slots[d(3)]!.itemKey, before.slots[d(3)]!.itemKey);
      expect(plan.slots[d(3)]!.startMs, before.slots[d(3)]!.startMs);
      // The video still shows the month as planned.
      expect(await statusOf(october), MonthStatus.rendered);
      expect(render.existsSync(), isTrue);
      expect(exists(spare), isFalse);
    });

    test('removingAlsoDropsTheCopyANeighbourMonthLends', () async {
      final clip = await storedItem('clip', 31, MediaKind.video);
      childId = (await repository.addChild('Mia')).id;
      october = await repository.openMonth(childId, YEAR, MONTH);
      await repository.savePlan(october, planOf([clip]));
      final november = await repository.openMonth(childId, YEAR, 11);
      final built = buildMonth(
        year: YEAR,
        month: 11,
        items: <MediaItem>[clip],
        offsetAt: plusOneHour,
      );
      // November 1 borrowed the clip automatically, as older versions did.
      await repository.savePlan(november, withAutoBorrow(built, LocalDate(YEAR, 11, 1), 'clip'));
      await renderedFile(november);
      expect((await repository.loadPlan(november)).slots[LocalDate(YEAR, 11, 1)]!.itemKey, 'clip');

      await remove('clip');

      expect((await repository.loadPlan(october)).items, isEmpty);
      final lent = await repository.loadPlan(november);
      expect(lent.items, isEmpty);
      expect(lent.slots, isEmpty);
      expect(await statusOf(november), MonthStatus.draft);
      expect(exists('clip'), isFalse);
    });

    test('removingLeavesAnotherChildsCopyAndItsMedia', () async {
      await twoClipsOnDayThree();
      final brother = await repository.addChild('Ben');
      final hisOctober = await repository.openMonth(brother.id, YEAR, MONTH);
      final shared = (await repository.loadPlan(october)).items['a']!;
      await repository.savePlan(hisOctober, planOf([shared]));

      await remove('a');

      final his = await repository.loadPlan(hisOctober);
      expect(his.items.containsKey('a'), isTrue);
      expect(his.slots[d(3)]!.itemKey, 'a');
      expect(exists('a'), isTrue);
    });

    test('removingFromADoneMonthChangesNothing', () async {
      await twoClipsOnDayThree();
      await repository.markDone(october);

      await expectLater(remove('a'), throwsA(isA<MonthIsDoneException>()));

      expect((await repository.loadPlan(october)).items.containsKey('a'), isTrue);
    });

    test('removingFromAnotherChildsMonthIsRefused', () async {
      await twoClipsOnDayThree();
      final brother = await repository.addChild('Ben');

      await expectLater(
        repository.removeItem(
          childId: brother.id,
          monthId: october,
          itemKey: 'a',
          offsetAt: plusOneHour,
        ),
        throwsArgumentError,
      );

      expect((await repository.loadPlan(october)).items.containsKey('a'), isTrue);
    });
  });

  group('snapshots and deferred files', () {
    late int childId;
    late int october;

    /// Mia's October, rendered and shared: two clips on day 3, one chosen and one spare, and a
    /// photo on every other day.
    Future<File> sharedOctober() async {
      final first = await storedItem('a', 3, MediaKind.video);
      final second = await storedItem('b', 3, MediaKind.video);
      childId = (await repository.addChild('Mia')).id;
      october = await repository.openMonth(childId, YEAR, MONTH);
      await repository.savePlan(
        october,
        planOf([
          first,
          second,
          ...fillerPhotos(<int>{3}),
        ]),
      );
      final render = await renderedFile(october);
      await repository.markExported(october, kind: ExportKind.share, at: exportedAt);
      return render;
    }

    Future<String> chosenOnDayThree() async {
      return (await repository.loadPlan(october)).slots[d(3)]!.itemKey;
    }

    /// Every month, item, slot and dismissed-day row in a fixed order, to compare whole states.
    Future<List<Object>> allRows() async {
      return <Object>[
        ...await (db.select(db.months)..orderBy([(t) => OrderingTerm.asc(t.id)])).get(),
        ...await (db.select(
          db.monthItems,
        )..orderBy([(t) => OrderingTerm.asc(t.monthId), (t) => OrderingTerm.asc(t.key)])).get(),
        ...await (db.select(
          db.slots,
        )..orderBy([(t) => OrderingTerm.asc(t.monthId), (t) => OrderingTerm.asc(t.day)])).get(),
        ...await (db.select(
          db.dismissedDays,
        )..orderBy([(t) => OrderingTerm.asc(t.monthId), (t) => OrderingTerm.asc(t.day)])).get(),
      ];
    }

    test('restoreAfterRemoveBringsBackItemsSlotsAndTheSharedStatus', () async {
      final render = await sharedOctober();
      final chosen = await chosenOnDayThree();
      final before = await allRows();
      final snapshot = await repository.snapshot(<int>{childId});
      final deferred = repository.deferringFiles();
      await deferred.repository.removeItem(
        childId: childId,
        monthId: october,
        itemKey: chosen,
        offsetAt: plusOneHour,
      );
      expect((await repository.loadPlan(october)).items.containsKey(chosen), isFalse);
      expect((await repository.months(childId)).single.status, MonthStatus.draft);

      await repository.restore(snapshot);

      expect(await allRows(), before);
      final plan = await repository.loadPlan(october);
      expect(plan.slots[d(3)]!.itemKey, chosen);
      final summary = (await repository.months(childId)).single;
      expect(summary.status, MonthStatus.exported);
      expect(summary.outputPath, render.path);
      expect(summary.exportCount, 1);
      expect(summary.lastExportAt, exportedAt);
      expect(summary.lastExportKind, ExportKind.share);
      expect(render.existsSync(), isTrue);
      expect(exists(chosen), isTrue);
    });

    test('restoreAfterMoveDeletesTheMonthTheMoveCreated', () async {
      await sharedOctober();
      final chosen = await chosenOnDayThree();
      final before = await allRows();
      final snapshot = await repository.snapshot(<int>{childId});
      final august = await repository.deferringFiles().repository.moveItem(
        childId: childId,
        fromMonthId: october,
        itemKey: chosen,
        to: LocalDate(YEAR, 8, 14),
        offsetAt: plusOneHour,
      );
      expect(august, isNot(october));

      await repository.restore(snapshot);

      expect(await allRows(), before);
      expect([for (final month in await repository.months(childId)) month.id], <int>[october]);
    });

    test('restoreAfterDiscardBringsBackTheMonthWithItsId', () async {
      final render = await sharedOctober();
      final before = await allRows();
      final snapshot = await repository.snapshot(<int>{childId});
      await repository.deferringFiles().repository.discardMonth(october);
      expect(await repository.months(childId), isEmpty);

      await repository.restore(snapshot);

      expect(await allRows(), before);
      final summary = (await repository.months(childId)).single;
      expect(summary.id, october);
      expect(summary.status, MonthStatus.exported);
      expect(render.existsSync(), isTrue);
      expect(exists('a'), isTrue);
      expect(exists('b'), isTrue);
    });

    test('restoreAfterDiscardReplacesTheMonthOpenedInItsPlace', () async {
      await sharedOctober();
      final before = await allRows();
      final snapshot = await repository.snapshot(<int>{childId});
      final deferred = repository.deferringFiles().repository;
      await deferred.discardMonth(october);
      final reopened = await deferred.openMonth(childId, YEAR, MONTH);
      expect(reopened, isNot(october));

      await repository.restore(snapshot);

      expect(await allRows(), before);
    });

    test('restoreWritesEmptyColumnsBackEmpty', () async {
      final photo = await storedItem('photo', 4, MediaKind.photo);
      childId = (await repository.addChild('Mia')).id;
      october = await repository.openMonth(childId, YEAR, MONTH);
      await repository.savePlan(october, planOf([photo]));
      final before = await allRows();
      final snapshot = await repository.snapshot(<int>{childId});
      await renderedFile(october);
      await repository.markExported(october, kind: ExportKind.save, at: exportedAt);

      await repository.restore(snapshot);

      expect(await allRows(), before);
      final summary = (await repository.months(childId)).single;
      expect(summary.outputPath, isNull);
      expect(summary.lastExportAt, isNull);
      expect(summary.lastExportKind, isNull);
      expect(summary.exportCount, 0);
    });

    test('restoreTouchesOnlyTheCoveredChildrensOpenMonths', () async {
      await sharedOctober();
      final september = await repository.openMonth(childId, YEAR, 9);
      final septemberPhoto = await storedItem('sept', 3, MediaKind.photo);
      await repository.savePlan(
        september,
        buildMonth(year: YEAR, month: 9, items: [septemberPhoto], offsetAt: plusOneHour),
      );
      await repository.markDone(september);
      final brother = await repository.addChild('Ben');
      final hisOctober = await repository.openMonth(brother.id, YEAR, MONTH);
      final snapshot = await repository.snapshot(<int>{childId});
      final hisPhoto = await storedItem('his', 5, MediaKind.photo);
      await repository.savePlan(hisOctober, planOf([hisPhoto]));
      await repository.discardMonth(october);

      await repository.restore(snapshot);

      expect((await repository.loadPlan(hisOctober)).items.keys, <String>['his']);
      expect((await repository.loadPlan(september)).items.keys, <String>['sept']);
      final statuses = {
        for (final month in await repository.months(childId)) month.id: month.status,
      };
      expect(statuses, {september: MonthStatus.done, october: MonthStatus.exported});
    });

    test('restoreIsRefusedOnceASnapshotMonthIsDone', () async {
      await sharedOctober();
      final snapshot = await repository.snapshot(<int>{childId});
      await repository.markDone(october);

      await expectLater(repository.restore(snapshot), throwsA(isA<MonthIsDoneException>()));

      expect((await repository.months(childId)).single.status, MonthStatus.done);
    });

    test('snapshotCannotBeChanged', () async {
      await sharedOctober();

      final snapshot = await repository.snapshot(<int>{childId});

      expect(() => snapshot.childIds.add(99), throwsUnsupportedError);
      expect(() => snapshot.months.clear(), throwsUnsupportedError);
      expect(() => snapshot.months.single.items.clear(), throwsUnsupportedError);
      expect(() => snapshot.months.single.slots.clear(), throwsUnsupportedError);
      expect(() => snapshot.months.single.dismissedDays.clear(), throwsUnsupportedError);
    });

    test('deferredRemoveKeepsFilesUntilRelease', () async {
      final render = await sharedOctober();
      final chosen = await chosenOnDayThree();
      final deferred = repository.deferringFiles();
      await deferred.repository.removeItem(
        childId: childId,
        monthId: october,
        itemKey: chosen,
        offsetAt: plusOneHour,
      );
      expect(exists(chosen), isTrue);
      expect(render.existsSync(), isTrue);

      await deferred.release();

      expect(exists(chosen), isFalse);
      expect(render.existsSync(), isFalse);
      expect(exists(chosen == 'a' ? 'b' : 'a'), isTrue);
    });

    test('releaseKeepsAKeyAnotherChildStillHolds', () async {
      await sharedOctober();
      final chosen = await chosenOnDayThree();
      final deferred = repository.deferringFiles();
      await deferred.repository.removeItem(
        childId: childId,
        monthId: october,
        itemKey: chosen,
        offsetAt: plusOneHour,
      );
      expect(exists(chosen), isTrue);
      // The brother gets the same clip before the window ends.
      final brother = await repository.addChild('Ben');
      final hisOctober = await repository.openMonth(brother.id, YEAR, MONTH);
      await repository.savePlan(hisOctober, planOf([await storedItem(chosen, 3, MediaKind.video)]));

      await deferred.release();

      expect(exists(chosen), isTrue);
    });

    test('releaseAfterRestoreDeletesNothing', () async {
      final render = await sharedOctober();
      final snapshot = await repository.snapshot(<int>{childId});
      final deferred = repository.deferringFiles();
      await deferred.repository.discardMonth(october);
      await repository.restore(snapshot);

      await deferred.release();

      expect(render.existsSync(), isTrue);
      expect(exists('a'), isTrue);
      expect(exists('b'), isTrue);
    });

    test('releaseDeletesTheRenderOfAMonthMarkedDone', () async {
      final render = await sharedOctober();
      final deferred = repository.deferringFiles();
      await deferred.repository.markDone(october);
      expect(render.existsSync(), isTrue);

      await deferred.release();

      // The done month's row still names the file, but done months keep no render.
      expect(render.existsSync(), isFalse);
      expect(exists('a'), isFalse);
    });

    test('releaseTwiceDeletesOnlyOnce', () async {
      await sharedOctober();
      final chosen = await chosenOnDayThree();
      final deferred = repository.deferringFiles();
      await deferred.repository.removeItem(
        childId: childId,
        monthId: october,
        itemKey: chosen,
        offsetAt: plusOneHour,
      );
      await deferred.release();
      // Shared again after the window: its files land before any month holds it.
      await storedItem(chosen, 3, MediaKind.video);

      await deferred.release();

      expect(exists(chosen), isTrue);
    });
  });
}

class _FailingMediaStore extends MediaStore {
  const _FailingMediaStore(super.root);

  @override
  Future<void> deleteKeys(Iterable<String> keys) {
    throw const FileSystemException('disk failure');
  }
}
