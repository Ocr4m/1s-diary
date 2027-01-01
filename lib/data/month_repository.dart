import 'dart:convert';
import 'dart:io';

import 'package:app/data/database.dart';
import 'package:app/data/months_snapshot.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/import/media_store.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

class Child {
  const Child({required this.id, required this.name});

  final int id;
  final String name;
}

enum MonthStatus { draft, rendered, exported, done }

/// How a month's video left the app; stored by name.
enum ExportKind { share, save }

class MonthSummary {
  const MonthSummary({
    required this.id,
    required this.childId,
    required this.year,
    required this.month,
    required this.status,
    required this.filledCount,
    required this.itemCount,
    required this.dayCount,
    required this.storageBytes,
    required this.exportCount,
    this.outputPath,
    this.lastExportAt,
    this.lastExportKind,
    this.filledDays = const <int>{},
  });

  final int id;
  final int childId;
  final int year;
  final int month;
  final MonthStatus status;
  final int filledCount;

  /// Items picked into the month, used on a day or not; zero means nothing was picked yet.
  final int itemCount;
  final int dayCount;

  /// Bytes of the month's files on disk, its render included. Files shared with another month
  /// count for each.
  final int storageBytes;
  final int exportCount;

  /// Where the month's video was rendered to; null until rendered and after an edit. The file
  /// may be gone, e.g. once the month is done.
  final String? outputPath;

  /// When the latest export happened and how; null for a month never exported, and for one
  /// exported before the app recorded it.
  final DateTime? lastExportAt;
  final ExportKind? lastExportKind;

  /// Day numbers that have a clip.
  final Set<int> filledDays;
}

class MonthIsDoneException implements Exception {
  const MonthIsDoneException(this.monthId);

  final int monthId;

  @override
  String toString() => 'Month $monthId is done and can no longer be edited';
}

/// Children, their months and each month's plan, plus the month lifecycle that frees media.
class MonthRepository {
  MonthRepository(AppDatabase db, MediaStore store) : this._(db, store, _DeletingFiles(store));

  MonthRepository._(this._db, this._store, this._freedFiles);

  final AppDatabase _db;
  final MediaStore _store;

  /// Every media key and render an action frees goes here, never straight to the disk, so a
  /// repository that defers deletion runs the very same code as one that deletes at once.
  final _FreedFiles _freedFiles;

  Future<List<Child>> children() async {
    final rows = await (_db.select(_db.children)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    return rows.map(_childOf).toList();
  }

  Future<Child> addChild(String name) async {
    final id = await _db.into(_db.children).insert(ChildrenCompanion.insert(name: name));
    return Child(id: id, name: name);
  }

  /// Only the name changes; the child's months and exported files keep their ids and names.
  Future<void> renameChild(int childId, String name) async {
    await (_db.update(
      _db.children,
    )..where((t) => t.id.equals(childId))).write(ChildrenCompanion(name: Value(name)));
  }

  Future<List<MonthSummary>> months(int childId) async {
    final rows =
        await (_db.select(_db.months)
              ..where((t) => t.childId.equals(childId))
              ..orderBy([(t) => OrderingTerm.asc(t.year), (t) => OrderingTerm.asc(t.month)]))
            .get();
    return <MonthSummary>[for (final row in rows) await _summaryOf(row)];
  }

  /// Gets the child's month, creating an empty draft the first time.
  Future<int> openMonth(int childId, int year, int month) async {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Must be 1..12');
    }
    return await _db.transaction(() async => (await _findOrCreateMonth(childId, year, month)).id);
  }

  Future<MonthPlan> loadPlan(int monthId) async {
    final month = await _monthRow(monthId);
    final itemRows = await (_db.select(
      _db.monthItems,
    )..where((t) => t.monthId.equals(monthId))).get();
    final slotRows = await (_db.select(_db.slots)..where((t) => t.monthId.equals(monthId))).get();
    final dismissedRows = await (_db.select(
      _db.dismissedDays,
    )..where((t) => t.monthId.equals(monthId))).get();

    return MonthPlan(
      year: month.year,
      month: month.month,
      items: {for (final row in itemRows) row.key: _itemOf(row)},
      captureDays: {for (final row in itemRows) row.key: _parseDay(row.captureDay)},
      slots: {
        for (final row in slotRows)
          LocalDate(month.year, month.month, row.day): DaySlot(
            day: LocalDate(month.year, month.month, row.day),
            itemKey: row.itemKey,
            startMs: row.startMs,
            cropX: row.cropX,
            origin: SlotOrigin.values.byName(row.origin),
            isAutomatic: row.isAutomatic,
            isViewed: row.isViewed,
          ),
      },
      dismissedDays: {for (final row in dismissedRows) LocalDate(month.year, month.month, row.day)},
    );
  }

  /// Replaces the month's plan; editing a rendered or exported month makes it a draft again.
  ///
  /// The old render no longer matches the plan, so its file is deleted after the commit.
  Future<void> savePlan(int monthId, MonthPlan plan) async {
    final staleRender = await _db.transaction(() => _writePlan(monthId, plan));
    await _deleteStaleRender(staleRender);
  }

  /// The parent looked at [itemKey] on [day]. The video doesn't change, so the month keeps its
  /// status and render. Nothing happens if the day has another clip by now or the month is done.
  Future<void> markViewed(int monthId, LocalDate day, String itemKey) {
    return _db.transaction(() async {
      final month = await _monthRow(monthId);
      if (month.status == MonthStatus.done.name) {
        return;
      }
      await (_db.update(_db.slots)..where(
            (t) => t.monthId.equals(monthId) & t.day.equals(day.day) & t.itemKey.equals(itemKey),
          ))
          .write(const SlotsCompanion(isViewed: Value(true)));
    });
  }

  /// The parent says an item's guessed date is right, so its marker goes. Nothing else changes:
  /// no day is refilled, and the render still matches the plan, so the month keeps its status.
  /// The item's copies in this child's other open months are confirmed too, since it is the same
  /// file; another child's copy keeps its own marker.
  Future<void> confirmDate(int monthId, String itemKey) {
    return _db.transaction(() async {
      final month = await _openMonthRow(monthId);
      await _updateCopies(
        month.childId,
        itemKey,
        const MonthItemsCompanion(dateUncertain: Value(false)),
      );
    });
  }

  /// Moves an item of [childId]'s month [fromMonthId] to the day [to], where it joins the
  /// month like a newly shared item: it fills [to] if empty, also when the parent had cleared
  /// it, else becomes a spare. The day it leaves is refilled as [MonthPlan.removeItem] does. Its
  /// date is trusted from now on and its time is set by [itemMovedTo]; the second is picked
  /// anew. [to]'s month is created as a draft when missing. Both months are saved as [savePlan]
  /// saves them, so a rendered or exported one becomes a draft again. Moving to the day the item
  /// already has only confirms its date.
  ///
  /// The item's copies in this child's other open months follow as `_moveCopies` describes;
  /// another child's copy is left alone. Answers the id of [to]'s month.
  ///
  /// Throws [MonthIsDoneException] when either month is done; nothing changes then.
  Future<int> moveItem({
    required int childId,
    required int fromMonthId,
    required String itemKey,
    required LocalDate to,
    required OffsetAt offsetAt,
  }) async {
    final (targetId, staleRenders) = await _db.transaction(() async {
      final source = await _openMonthRow(fromMonthId);
      if (source.childId != childId) {
        throw ArgumentError.value(fromMonthId, 'fromMonthId', 'Not a month of child $childId');
      }
      final plan = await loadPlan(fromMonthId);
      final item = plan.items[itemKey];
      if (item == null) {
        throw ArgumentError.value(itemKey, 'itemKey', 'Not in month $fromMonthId');
      }
      if (plan.captureDays[itemKey] == to) {
        await _updateCopies(
          childId,
          itemKey,
          const MonthItemsCompanion(dateUncertain: Value(false)),
        );
        return (fromMonthId, const <String?>[]);
      }
      final moved = itemMovedTo(item, to, offsetAt);
      final sameMonth = source.year == to.year && source.month == to.month;
      final target = sameMonth ? source : await _findOrCreateMonth(childId, to.year, to.month);
      if (target.status == MonthStatus.done.name) {
        throw MonthIsDoneException(target.id);
      }
      final removed = plan.removeItem(itemKey, offsetAt);
      // Moved just across the month's edge, the item stays to lend, as a share leaves it.
      final left = !sameMonth && isWithinBorrowReach(to, source.year, source.month)
          ? removed.addItems(<MediaItem>[moved], offsetAt)
          : removed;
      // The target may already lend the item to its edge days; that copy makes way for it.
      final before = sameMonth
          ? removed
          : (await loadPlan(target.id)).removeItem(itemKey, offsetAt);
      final staleRenders = <String?>[
        if (!sameMonth) await _writePlan(fromMonthId, left),
        await _writePlan(target.id, before.addMovedItem(moved, offsetAt)),
        ...await _moveCopies(childId, moved, offsetAt, except: <int>{fromMonthId, target.id}),
      ];
      return (target.id, staleRenders);
    });
    for (final render in staleRenders) {
      await _deleteStaleRender(render);
    }
    return targetId;
  }

  /// Removes an item from [childId]'s diary: from the month [monthId] and from the child's other
  /// open months, which hold it only to lend it to their edge days. A month that used it on a day
  /// refills that day as [MonthPlan.removeItem] does and is saved as [savePlan] saves it, so a
  /// rendered or exported one becomes a draft again. A month that only kept it as a spare just
  /// loses the row: its render still matches. Done months and another child's months keep their
  /// copy. The item's files go once no open month of any child holds it any more. Sharing the
  /// item again brings it back like a new one.
  ///
  /// Throws [MonthIsDoneException] when [monthId] is done; nothing changes then.
  Future<void> removeItem({
    required int childId,
    required int monthId,
    required String itemKey,
    required OffsetAt offsetAt,
  }) async {
    final (staleRenders, released) = await _db.transaction(() async {
      final source = await _openMonthRow(monthId);
      if (source.childId != childId) {
        throw ArgumentError.value(monthId, 'monthId', 'Not a month of child $childId');
      }
      final staleRenders = <String?>[];
      final holders = await _openMonthsHolding(childId, itemKey, except: const <int>{});
      for (final month in holders) {
        final plan = await loadPlan(month.id);
        if (plan.usedKeys.contains(itemKey)) {
          staleRenders.add(await _writePlan(month.id, plan.removeItem(itemKey, offsetAt)));
        } else {
          await (_db.delete(
            _db.monthItems,
          )..where((t) => t.monthId.equals(month.id) & t.key.equals(itemKey))).go();
        }
      }
      final stillNeeded = await _keysOfOpenMonths(excluding: null);
      return (staleRenders, stillNeeded.contains(itemKey) ? <String>{} : <String>{itemKey});
    });
    await _freedFiles.media(released);
    for (final render in staleRenders) {
      await _deleteStaleRender(render);
    }
  }

  /// [childId]'s stored copies of [keys], from any of the child's months. A copy whose date is
  /// trusted wins over a guessed one, and an open month's over a done one's. A share uses it so an
  /// item whose date the parent confirmed or changed keeps that date when shared again.
  Future<Map<String, MediaItem>> storedItemsByKey(int childId, Iterable<String> keys) async {
    final wanted = keys.toSet();
    if (wanted.isEmpty) {
      return <String, MediaItem>{};
    }
    final query = _db.select(_db.monthItems).join([
      innerJoin(_db.months, _db.months.id.equalsExp(_db.monthItems.monthId)),
    ])..where(_db.months.childId.equals(childId) & _db.monthItems.key.isIn(wanted));
    final found = <String, (MediaItem, bool)>{};
    for (final row in await query.get()) {
      final item = _itemOf(row.readTable(_db.monthItems));
      final isOpen = row.readTable(_db.months).status != MonthStatus.done.name;
      final known = found[item.key];
      if (known == null || _rank(item, isOpen) > _rank(known.$1, known.$2)) {
        found[item.key] = (item, isOpen);
      }
    }
    return <String, MediaItem>{for (final entry in found.entries) entry.key: entry.value.$1};
  }

  /// A trusted date counts most, then a copy the parent can still change.
  static int _rank(MediaItem item, bool isOpen) => (item.dateUncertain ? 0 : 2) + (isOpen ? 1 : 0);

  /// The moved item's copies in [childId]'s other open months, which hold it only to lend it to
  /// their edge days, follow the move. A month whose edge the new day still reaches keeps lending
  /// it with the new date, without a save: its days, and so its render, stay. That holds only
  /// while an automatic borrow of it (made by an older version) stays within
  /// [BORROW_POOL_RADIUS_DAYS] of the new day, the reach it was picked from; a parent's borrow
  /// stays. Otherwise the copy goes: an unused one quietly, one a day uses through
  /// [MonthPlan.removeItem] and a save, which refills that day and makes the month a draft again.
  /// A month that held the item as its own is saved too, keeping it only to lend when in reach.
  /// Answers the renders that no longer match, for deleting after the commit.
  Future<List<String?>> _moveCopies(
    int childId,
    MediaItem moved,
    OffsetAt offsetAt, {
    required Set<int> except,
  }) async {
    final staleRenders = <String?>[];
    for (final month in await _openMonthsHolding(childId, moved.key, except: except)) {
      final plan = await loadPlan(month.id);
      final slot = plan.slots.values.where((slot) => slot.itemKey == moved.key).firstOrNull;
      final newDay = localDateOf(moved.createTimeUtc, offsetAt);
      final inReach = isWithinBorrowReach(newDay, month.year, month.month);
      // An automatic borrow stays only while its own day could still have picked the item.
      final slotKeepsIt =
          slot == null ||
          (slot.origin == SlotOrigin.borrowed &&
              (!slot.isAutomatic ||
                  slot.day.differenceInDays(newDay).abs() <= BORROW_POOL_RADIUS_DAYS));
      if (inReach && slotKeepsIt) {
        await _updateItem(month.id, moved.key, _datedAs(moved, offsetAt));
      } else if (slot == null) {
        await (_db.delete(
          _db.monthItems,
        )..where((t) => t.monthId.equals(month.id) & t.key.equals(moved.key))).go();
      } else {
        final left = plan.removeItem(moved.key, offsetAt);
        staleRenders.add(
          await _writePlan(month.id, inReach ? left.addItems(<MediaItem>[moved], offsetAt) : left),
        );
      }
    }
    return staleRenders;
  }

  /// The item row values that give a copy [moved]'s trusted date.
  MonthItemsCompanion _datedAs(MediaItem moved, OffsetAt offsetAt) {
    return MonthItemsCompanion(
      createTimeUtc: Value(moved.createTimeUtc.toUtc().toIso8601String()),
      captureDay: Value(localDateOf(moved.createTimeUtc, offsetAt).toString()),
      dateUncertain: const Value(false),
    );
  }

  Future<void> _updateItem(int monthId, String itemKey, MonthItemsCompanion changes) async {
    await (_db.update(
      _db.monthItems,
    )..where((t) => t.monthId.equals(monthId) & t.key.equals(itemKey))).write(changes);
  }

  /// [childId]'s months that are not done and hold [itemKey], except the months in [except].
  Future<List<MonthRow>> _openMonthsHolding(
    int childId,
    String itemKey, {
    required Set<int> except,
  }) async {
    final query =
        _db.select(_db.months).join([
          innerJoin(_db.monthItems, _db.monthItems.monthId.equalsExp(_db.months.id)),
        ])..where(
          _db.months.childId.equals(childId) &
              _db.months.status.equals(MonthStatus.done.name).not() &
              _db.monthItems.key.equals(itemKey),
        );
    return <MonthRow>[
      for (final row in await query.get())
        if (!except.contains(row.readTable(_db.months).id)) row.readTable(_db.months),
    ];
  }

  /// Writes [changes] to [itemKey]'s rows in [childId]'s months that are not done. A done month
  /// keeps its items as they were.
  Future<void> _updateCopies(int childId, String itemKey, MonthItemsCompanion changes) async {
    final rows =
        await (_db.select(_db.months)..where(
              (t) => t.childId.equals(childId) & t.status.equals(MonthStatus.done.name).not(),
            ))
            .get();
    final monthIds = <int>[for (final row in rows) row.id];
    await (_db.update(
      _db.monthItems,
    )..where((t) => t.key.equals(itemKey) & t.monthId.isIn(monthIds))).write(changes);
  }

  /// Replaces the month's plan rows and makes it a draft; answers the render that no longer
  /// matches, for deleting once the transaction this runs in has committed.
  Future<String?> _writePlan(int monthId, MonthPlan plan) async {
    final month = await _monthRow(monthId);
    if (month.status == MonthStatus.done.name) {
      throw MonthIsDoneException(monthId);
    }
    // A plan loaded before a day was viewed doesn't know it; saving it must not take the tick.
    final viewed = await _viewedSlots(monthId);
    await _deletePlanRows(monthId);
    await _db.batch((batch) {
      batch.insertAll(_db.monthItems, [
        for (final item in plan.items.values) _itemCompanion(monthId, item, plan.captureDays),
      ]);
      batch.insertAll(_db.slots, [
        for (final slot in plan.slots.values)
          SlotsCompanion.insert(
            monthId: monthId,
            day: slot.day.day,
            itemKey: slot.itemKey,
            startMs: slot.startMs,
            cropX: slot.cropX,
            origin: slot.origin.name,
            isAutomatic: Value(slot.isAutomatic),
            isViewed: Value(slot.isViewed || viewed.contains((slot.day.day, slot.itemKey))),
          ),
      ]);
      batch.insertAll(_db.dismissedDays, [
        for (final day in plan.dismissedDays)
          DismissedDaysCompanion.insert(monthId: monthId, day: day.day),
      ]);
    });
    await (_db.update(_db.months)..where((t) => t.id.equals(monthId))).write(
      MonthsCompanion(status: Value(MonthStatus.draft.name), outputPath: const Value(null)),
    );
    return month.outputPath;
  }

  /// The day of the month and item key of every slot the parent has looked at.
  Future<Set<(int, String)>> _viewedSlots(int monthId) async {
    final rows = await (_db.select(
      _db.slots,
    )..where((t) => t.monthId.equals(monthId) & t.isViewed)).get();
    return <(int, String)>{for (final row in rows) (row.day, row.itemKey)};
  }

  Future<void> _deleteStaleRender(String? staleRender) async {
    try {
      await _deleteRender(staleRender);
    } on FileSystemException catch (error) {
      // The edit is saved; a leftover render only costs space and is replaced by the next one.
      debugPrint('Deleting the stale render $staleRender failed: ${error.message}');
    }
  }

  /// The path of the video an open month has now, or null; a done month can't be rendered. The
  /// month keeps it until [markRendered] records the next one, so a render that fails or is
  /// killed loses nothing.
  Future<String?> renderOfOpenMonth(int monthId) async {
    return (await _openMonthRow(monthId)).outputPath;
  }

  Future<void> markRendered(int monthId, String outputPath) {
    return _db.transaction(() async {
      await _openMonthRow(monthId);
      await (_db.update(_db.months)..where((t) => t.id.equals(monthId))).write(
        MonthsCompanion(status: Value(MonthStatus.rendered.name), outputPath: Value(outputPath)),
      );
    });
  }

  Future<void> markExported(int monthId, {required ExportKind kind, required DateTime at}) {
    return _db.transaction(() async {
      final month = await _openMonthRow(monthId);
      final exportable = <String>{MonthStatus.rendered.name, MonthStatus.exported.name};
      if (!exportable.contains(month.status)) {
        throw StateError(
          'Month $monthId is ${month.status}; only a rendered or exported month can be exported',
        );
      }
      await _db.customUpdate(
        'UPDATE months SET status = ?, export_count = export_count + 1, '
        'last_export_at = ?, last_export_kind = ? WHERE id = ?',
        variables: [
          Variable.withString(MonthStatus.exported.name),
          Variable.withString(at.toUtc().toIso8601String()),
          Variable.withString(kind.name),
          Variable.withInt(monthId),
        ],
        updates: {_db.months},
      );
    });
  }

  /// Commits the status first and deletes files after, so a crash only leaves orphan folders.
  Future<void> markDone(int monthId) async {
    final (released, render) = await _db.transaction(() async {
      final render = await _outputPathOf(monthId);
      final keys = await _keysToRelease(monthId);
      await _setStatus(monthId, MonthStatus.done);
      return (keys, render);
    });
    await _freedFiles.media(released);
    await _deleteRender(render);
  }

  Future<void> discardMonth(int monthId) async {
    final (released, render) = await _db.transaction(() async {
      final render = await _outputPathOf(monthId);
      final keys = await _keysToRelease(monthId);
      await _deletePlanRows(monthId);
      await (_db.delete(_db.months)..where((t) => t.id.equals(monthId))).go();
      return (keys, render);
    });
    await _freedFiles.media(released);
    await _deleteRender(render);
  }

  Future<Set<String>> keysInMonth(int monthId) async {
    final rows = await (_db.select(_db.monthItems)..where((t) => t.monthId.equals(monthId))).get();
    return {for (final row in rows) row.key};
  }

  /// Deletes media folders no open month needs, including partial ones from interrupted imports.
  ///
  /// Call at startup before any import starts: a running import's folder isn't referenced yet.
  Future<void> collectOrphans() async {
    final referenced = <String>{
      for (final key in await _keysOfOpenMonths(excluding: null)) _store.folderNameFor(key),
    };
    final orphans = <String>[
      for (final name in await _store.folderNames())
        if (!referenced.contains(name)) name,
    ];
    await _store.deleteFolders(orphans);
  }

  /// Every month that is not done, of all children, with the render its row points at; those
  /// renders are worth keeping, any other file in an open month's folder is not.
  Future<Map<int, String?>> openMonthRenders() async {
    final rows = await (_db.select(
      _db.months,
    )..where((t) => t.status.equals(MonthStatus.done.name).not())).get();
    return {for (final row in rows) row.id: row.outputPath};
  }

  /// The open months of [childIds] as stored now, for [restore] to bring back after an action.
  /// Done months are left out: no action changes them, and a restore never touches them.
  Future<MonthsSnapshot> snapshot(Set<int> childIds) {
    return _db.transaction(() async {
      final rows =
          await (_db.select(_db.months)
                ..where(
                  (t) => t.childId.isIn(childIds) & t.status.equals(MonthStatus.done.name).not(),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.id)]))
              .get();
      return MonthsSnapshot(
        childIds: childIds,
        months: <SnapshotMonth>[for (final row in rows) await _snapshotOf(row)],
      );
    });
  }

  /// Puts the open months of the snapshot's children back exactly as [snapshot] holds them:
  /// each month with its id and every column, so also its status, render path and exports, and
  /// its item, slot and dismissed-day rows. An open month the snapshot doesn't know, e.g. one a
  /// move created, goes with its rows. Done months and other children's months stay as they
  /// are. Files are not touched: a [DeferredFiles] that has not released them still has them.
  ///
  /// One transaction, so a process killed meanwhile leaves the action applied, never half
  /// undone. Throws [MonthIsDoneException], and changes nothing, when a month of the snapshot,
  /// or the month now in its place, is done: that month can no longer go back to being open.
  Future<void> restore(MonthsSnapshot snapshot) {
    return _db.transaction(() async {
      for (final month in snapshot.months) {
        await _refuseIfDone(month.row);
      }
      final restored = <int>{for (final month in snapshot.months) month.row.id};
      final open =
          await (_db.select(_db.months)..where(
                (t) =>
                    t.childId.isIn(snapshot.childIds) &
                    t.status.equals(MonthStatus.done.name).not(),
              ))
              .get();
      for (final row in open) {
        await _deletePlanRows(row.id);
        if (!restored.contains(row.id)) {
          await (_db.delete(_db.months)..where((t) => t.id.equals(row.id))).go();
        }
      }
      for (final month in snapshot.months) {
        if (!await _db.update(_db.months).replace(month.row)) {
          await _db.into(_db.months).insert(month.row);
        }
        await _db.batch((batch) {
          batch.insertAll(_db.monthItems, month.items);
          batch.insertAll(_db.slots, month.slots);
          batch.insertAll(_db.dismissedDays, month.dismissedDays);
        });
      }
    });
  }

  /// A repository on the same database and store whose actions keep the files they free until
  /// [DeferredFiles.release], so an undo within the window finds them still there.
  DeferredFiles deferringFiles() {
    final collected = _CollectedFiles();
    return DeferredFiles._(MonthRepository._(_db, _store, collected), collected);
  }

  Future<SnapshotMonth> _snapshotOf(MonthRow row) async {
    return (
      row: row,
      items:
          await (_db.select(_db.monthItems)
                ..where((t) => t.monthId.equals(row.id))
                ..orderBy([(t) => OrderingTerm.asc(t.key)]))
              .get(),
      slots:
          await (_db.select(_db.slots)
                ..where((t) => t.monthId.equals(row.id))
                ..orderBy([(t) => OrderingTerm.asc(t.day)]))
              .get(),
      dismissedDays:
          await (_db.select(_db.dismissedDays)
                ..where((t) => t.monthId.equals(row.id))
                ..orderBy([(t) => OrderingTerm.asc(t.day)]))
              .get(),
    );
  }

  /// A snapshot month may come back only while neither it nor the month now holding its child,
  /// year and month is done.
  Future<void> _refuseIfDone(MonthRow snapshotRow) async {
    final current = await (_db.select(
      _db.months,
    )..where((t) => t.id.equals(snapshotRow.id))).getSingleOrNull();
    final occupant = await _findMonth(snapshotRow.childId, snapshotRow.year, snapshotRow.month);
    for (final row in <MonthRow?>[current, occupant]) {
      if (row != null && row.status == MonthStatus.done.name) {
        throw MonthIsDoneException(row.id);
      }
    }
  }

  /// Deletes the collected [keys] no open month of any child holds now, and the collected
  /// [renders] no open month's row points at now. Deciding now, not when an action freed them,
  /// keeps what a restore brought back and what another child got meanwhile; a done month's
  /// row may still name its render, but done months keep no render.
  Future<void> _releaseFreed(Set<String> keys, Set<String> renders) async {
    if (keys.isEmpty && renders.isEmpty) {
      return;
    }
    final (held, current) = await _db.transaction(() async {
      final held = await _keysOfOpenMonths(excluding: null);
      final current = (await openMonthRenders()).values.nonNulls.toSet();
      return (held, current);
    });
    final deleting = _DeletingFiles(_store);
    await deleting.media(keys.difference(held));
    for (final render in renders.difference(current)) {
      await deleting.render(render);
    }
  }

  /// Keys of this month that no other open (non-done) month still uses.
  Future<Set<String>> _keysToRelease(int monthId) async {
    final mine = await keysInMonth(monthId);
    final stillNeeded = await _keysOfOpenMonths(excluding: monthId);
    return mine.difference(stillNeeded);
  }

  Future<Set<String>> _keysOfOpenMonths({required int? excluding}) async {
    final query = _db.select(_db.monthItems).join([
      innerJoin(_db.months, _db.months.id.equalsExp(_db.monthItems.monthId)),
    ])..where(_db.months.status.equals(MonthStatus.done.name).not());
    if (excluding != null) {
      query.where(_db.months.id.equals(excluding).not());
    }
    final rows = await query.get();
    return {for (final row in rows) row.read(_db.monthItems.key)!};
  }

  /// Renders are large, so one no row points at any more must not stay behind.
  Future<void> _deleteRender(String? outputPath) async {
    if (outputPath != null) {
      await _freedFiles.render(outputPath);
    }
  }

  Future<void> _deletePlanRows(int monthId) async {
    await (_db.delete(_db.monthItems)..where((t) => t.monthId.equals(monthId))).go();
    await (_db.delete(_db.slots)..where((t) => t.monthId.equals(monthId))).go();
    await (_db.delete(_db.dismissedDays)..where((t) => t.monthId.equals(monthId))).go();
  }

  Future<void> _setStatus(int monthId, MonthStatus status) async {
    await (_db.update(
      _db.months,
    )..where((t) => t.id.equals(monthId))).write(MonthsCompanion(status: Value(status.name)));
  }

  /// The child's month, inserted as an empty draft when missing; runs inside the caller's
  /// transaction.
  Future<MonthRow> _findOrCreateMonth(int childId, int year, int month) async {
    final existing = await _findMonth(childId, year, month);
    if (existing != null) {
      return existing;
    }
    final id = await _db
        .into(_db.months)
        .insert(
          MonthsCompanion.insert(
            childId: childId,
            year: year,
            month: month,
            status: MonthStatus.draft.name,
          ),
        );
    return _monthRow(id);
  }

  Future<MonthRow?> _findMonth(int childId, int year, int month) {
    return (_db.select(_db.months)
          ..where((t) => t.childId.equals(childId) & t.year.equals(year) & t.month.equals(month)))
        .getSingleOrNull();
  }

  Future<MonthRow> _openMonthRow(int monthId) async {
    final row = await _monthRow(monthId);
    if (row.status == MonthStatus.done.name) {
      throw MonthIsDoneException(monthId);
    }
    return row;
  }

  Future<String?> _outputPathOf(int monthId) async {
    final row = await (_db.select(
      _db.months,
    )..where((t) => t.id.equals(monthId))).getSingleOrNull();
    return row?.outputPath;
  }

  Future<MonthRow> _monthRow(int monthId) async {
    final row = await (_db.select(
      _db.months,
    )..where((t) => t.id.equals(monthId))).getSingleOrNull();
    if (row == null) {
      throw StateError('Unknown month $monthId');
    }
    return row;
  }

  Future<MonthSummary> _summaryOf(MonthRow row) async {
    final items = await (_db.select(_db.monthItems)..where((t) => t.monthId.equals(row.id))).get();
    final filled = await (_db.select(_db.slots)..where((t) => t.monthId.equals(row.id))).get();
    final lastExportAt = row.lastExportAt;
    final lastExportKind = row.lastExportKind;
    // The render is often the month's largest file, and marking done deletes it too.
    var bytes = await _sizeOf(row.outputPath);
    for (final item in items) {
      bytes += await _sizeOf(item.videoPath) + await _sizeOf(item.stillPath);
    }
    return MonthSummary(
      id: row.id,
      childId: row.childId,
      year: row.year,
      month: row.month,
      status: MonthStatus.values.byName(row.status),
      filledCount: filled.length,
      itemCount: items.length,
      dayCount: LocalDate.daysInMonth(row.year, row.month),
      storageBytes: bytes,
      exportCount: row.exportCount,
      outputPath: row.outputPath,
      // Unreadable values (a newer version's kind, a damaged row) read as "never exported"
      // rather than making the whole month list fail to load.
      lastExportAt: lastExportAt == null ? null : DateTime.tryParse(lastExportAt),
      lastExportKind: lastExportKind == null ? null : ExportKind.values.asNameMap()[lastExportKind],
      filledDays: <int>{for (final slot in filled) slot.day},
    );
  }

  Future<int> _sizeOf(String? path) async {
    if (path == null) {
      return 0;
    }
    final file = File(path);
    return await file.exists() ? await file.length() : 0;
  }

  Child _childOf(ChildRow row) => Child(id: row.id, name: row.name);

  MonthItemsCompanion _itemCompanion(
    int monthId,
    MediaItem item,
    Map<String, LocalDate> captureDays,
  ) {
    return MonthItemsCompanion.insert(
      monthId: monthId,
      key: item.key,
      createTimeUtc: item.createTimeUtc.toUtc().toIso8601String(),
      captureDay: captureDays[item.key]!.toString(),
      kind: item.kind.name,
      filename: item.filename,
      width: item.width,
      height: item.height,
      durationMs: item.durationMs,
      scoresJson: jsonEncode(item.scores),
      videoPath: Value(item.videoPath),
      stillPath: item.stillPath,
      dateUncertain: Value(item.dateUncertain),
    );
  }

  MediaItem _itemOf(MonthItemRow row) {
    return MediaItem(
      key: row.key,
      createTimeUtc: DateTime.parse(row.createTimeUtc),
      kind: MediaKind.values.byName(row.kind),
      filename: row.filename,
      width: row.width,
      height: row.height,
      durationMs: row.durationMs,
      scores: <double>[
        for (final score in jsonDecode(row.scoresJson) as List<dynamic>) (score as num).toDouble(),
      ],
      videoPath: row.videoPath,
      stillPath: row.stillPath,
      dateUncertain: row.dateUncertain,
    );
  }

  /// Parses the `yyyy-mm-dd` form written by [LocalDate.toString].
  LocalDate _parseDay(String text) {
    final parts = text.split('-').map(int.parse).toList();
    return LocalDate(parts[0], parts[1], parts[2]);
  }
}

/// The files freed by actions on [repository], kept until [release], so an undo within the
/// window can restore a month whose media and render are still on disk.
///
/// Nothing is kept across a process kill: the next start's `collectOrphans` and render sweep
/// remove what an unreleased window freed.
class DeferredFiles {
  DeferredFiles._(this.repository, this._collected);

  /// Shares the database and store; runs every action as the immediate repository does, except
  /// that freed files wait here.
  final MonthRepository repository;
  final _CollectedFiles _collected;

  /// Deletes the collected files that are still unused now, as [MonthRepository] would have at
  /// once. Each file is handed over only once, so a second call doesn't delete a file that is
  /// being imported again but not yet held by a month. Throws [FileSystemException] when a
  /// deletion fails; what was left goes at the next start.
  Future<void> release() {
    final keys = Set<String>.of(_collected.keys);
    final renders = Set<String>.of(_collected.renders);
    _collected.clear();
    return repository._releaseFreed(keys, renders);
  }
}

/// Where a [MonthRepository] sends the media keys and renders an action frees.
abstract interface class _FreedFiles {
  Future<void> media(Set<String> keys);

  Future<void> render(String outputPath);
}

/// Deletes freed files at once.
class _DeletingFiles implements _FreedFiles {
  const _DeletingFiles(this._store);

  final MediaStore _store;

  @override
  Future<void> media(Set<String> keys) => _store.deleteKeys(keys);

  @override
  Future<void> render(String outputPath) async {
    try {
      await File(outputPath).delete();
    } on PathNotFoundException {
      // Never written, or already gone: nothing to free.
    }
  }
}

/// Keeps freed files for [DeferredFiles.release].
class _CollectedFiles implements _FreedFiles {
  final Set<String> keys = <String>{};
  final Set<String> renders = <String>{};

  @override
  Future<void> media(Set<String> keys) async => this.keys.addAll(keys);

  @override
  Future<void> render(String outputPath) async => renders.add(outputPath);

  void clear() {
    keys.clear();
    renders.clear();
  }
}
