import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/second_picker.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

const List<double> LIVELY_SCORES = <double>[0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0];

void main() {
  late MonthPlan plan;

  setUp(() {
    plan = build(<MediaItem>[
      item('v1', at(1), MediaKind.video),
      item('a2', at(2, 8), MediaKind.video, scores: LIVELY_SCORES),
      item('b2', at(2, 9), MediaKind.video),
      item('c2', at(2, 10), MediaKind.video),
      // Photos on days 3 and 4 keep those days from auto-borrowing the day-2 spares.
      item('p3', at(3), MediaKind.photo),
      item('p4', at(4), MediaKind.photo),
      item('p5', at(5), MediaKind.photo),
    ]);
  });

  test('exposes days, filled count and unmodifiable maps', () {
    expect(plan.days, hasLength(31));
    expect(plan.filledCount, plan.slots.length);
    expect(plan.usedKeys, containsAll(<String>['v1', 'a2', 'p5']));
    expect(() => plan.slots.clear(), throwsUnsupportedError);
    expect(() => plan.items.clear(), throwsUnsupportedError);
    expect(() => plan.captureDays.clear(), throwsUnsupportedError);
    expect(
      plan.itemsCapturedOn(d(2)).map((i) => i.key),
      unorderedEquals(<String>['a2', 'b2', 'c2']),
    );
  });

  test('assignBorrowedMarksUsed', () {
    final edited = plan.assign(d(3), 'c2');
    expect(edited.usedKeys, contains('c2'));
    expect(edited.statusOf(d(3)), DayStatus.borrowed);
    final item = edited.items['c2']!;
    expect(edited.slots[d(3)]!.startMs, bestStartMs(item.scores, item.durationMs));
    expect(edited.slots[d(3)]!.cropX, 0.5);
    expect(plan.usedKeys, isNot(contains('c2')));
  });

  test('assign uses the best start of lively videos', () {
    expect(plan.slots[d(2)]!.startMs, 500);
  });

  test('cannotUseItemTwice', () {
    final edited = plan.assign(d(3), 'c2');
    expect(
      () => edited.assign(d(9), 'c2'),
      throwsA(
        isA<ItemAlreadyUsedException>()
            .having((e) => e.usedOn, 'usedOn', d(3))
            .having((e) => e.itemKey, 'itemKey', 'c2'),
      ),
    );
  });

  test('reassigning the item already on a day keeps its second and crop', () {
    final tuned = plan.setStart(d(1), 0).setCrop(d(1), 0.2);
    final edited = tuned.assign(d(1), 'v1');
    expect(edited.slots[d(1)]!.startMs, 0);
    expect(edited.slots[d(1)]!.cropX, 0.2);
  });

  test('replacingFreesPreviousItem', () {
    final edited = plan.assign(d(1), 'b2');
    expect(edited.usedKeys, isNot(contains('v1')));
    expect(edited.usedKeys, contains('b2'));
    expect(edited.slots[d(1)]!.origin, SlotOrigin.borrowed);
  });

  test('assign rejects unknown items and days outside the month', () {
    expect(() => plan.assign(d(3), 'nope'), throwsArgumentError);
    expect(() => plan.assign(LocalDate(YEAR, 9, 30), 'c2'), throwsArgumentError);
  });

  test('clear removes the slot and frees the item', () {
    final edited = plan.clear(d(1));
    expect(edited.statusOf(d(1)), DayStatus.empty);
    expect(edited.usedKeys, isNot(contains('v1')));
  });

  test('borrowCandidatesShowUsage', () {
    final edited = plan.assign(d(3), 'c2');
    final candidates = edited.borrowCandidates(d(9));
    final used = candidates.firstWhere((c) => c.item.key == 'c2');
    expect(used.isUsed, isTrue);
    expect(used.usedOn, d(3));
    expect(used.distanceDays, 7);
    final distances = candidates.map((c) => c.distanceDays).toList();
    expect(distances, orderedEquals(<int>[...distances]..sort()));
    expect(candidates.first.item.key, 'p5');
    expect(candidates.any((c) => c.item.key == 'p5' && !c.isUsed), isFalse);
    final unused = candidates.firstWhere((c) => c.item.key == 'b2');
    expect(unused.isUsed, isFalse);
    expect(unused.usedOn, isNull);
  });

  test('borrowCandidates excludes items captured on the target and ranks by peak score', () {
    final candidates = plan.borrowCandidates(d(1));
    expect(candidates.map((c) => c.item.key), isNot(contains('v1')));
    final dayTwo = candidates.where((c) => c.distanceDays == 1).map((c) => c.item.key).toList();
    expect(dayTwo.first, 'a2');
  });

  test('addItemsKeepsEdits', () {
    final edited = plan.setStart(d(1), 1750).setCrop(d(1), 0.2).assign(d(3), 'c2');
    final fresh = item('v9', at(9), MediaKind.video);
    final merged = edited.addItems(<MediaItem>[...edited.items.values, fresh], plusOneHour);
    expect(merged.slots[d(1)]!.startMs, edited.slots[d(1)]!.startMs);
    expect(merged.slots[d(1)]!.cropX, 0.2);
    expect(merged.slots[d(3)]!.itemKey, 'c2');
    expect(merged.slots[d(9)]!.itemKey, 'v9');
    expect(merged.items.length, edited.items.length + 1);
  });

  test('a cleared day stays empty after addItems, even with a new own item', () {
    final cleared = plan.clear(d(5));
    expect(cleared.dismissedDays, contains(d(5)));
    expect(() => cleared.dismissedDays.clear(), throwsUnsupportedError);
    expect(cleared.addItems(<MediaItem>[], plusOneHour).statusOf(d(5)), DayStatus.empty);
    final fresh = item('v5', at(5, 12), MediaKind.video);
    final merged = cleared.addItems(<MediaItem>[fresh], plusOneHour);
    expect(merged.statusOf(d(5)), DayStatus.empty);
    expect(merged.itemsCapturedOn(d(5)).map((i) => i.key), contains('v5'));
    expect(merged.assign(d(5), 'p5').dismissedDays, isNot(contains(d(5))));
  });

  /// Day 11 holds an automatic borrow of day 10's spare 'c', as older versions saved it.
  MonthPlan borrowingPlan() {
    final built = build(<MediaItem>[
      ...fillerPhotos(<int>{9, 10, 11, 12}),
      item('a', at(10, 8), MediaKind.video),
      item('b', at(10, 9), MediaKind.video),
      item('c', at(10, 10), MediaKind.video),
    ]);
    return withAutoBorrow(built, d(11), 'c');
  }

  test('a cleared auto-borrow is not re-picked by addItems', () {
    final borrowed = borrowingPlan();
    expect(borrowed.statusOf(d(11)), DayStatus.borrowed);
    final merged = borrowed.clear(d(11)).addItems(<MediaItem>[], plusOneHour);
    expect(merged.statusOf(d(11)), DayStatus.empty);
  });

  test('aLegacyAutoBorrowGivesWayToAnOwnClip', () {
    final borrowed = borrowingPlan();
    expect(borrowed.slots[d(11)]!.itemKey, 'c');
    expect(borrowed.slots[d(11)]!.isAutomatic, isTrue);
    expect(borrowed.statusOf(d(12)), DayStatus.empty);
    final own = item('own', at(11), MediaKind.video);
    final merged = borrowed.addItems(<MediaItem>[own], plusOneHour);
    expect(merged.slots[d(11)]!.itemKey, 'own');
    expect(merged.slots[d(11)]!.origin, SlotOrigin.own);
    // The freed spare goes back to being a spare of its own day; it fills no other day.
    expect(merged.statusOf(d(12)), DayStatus.empty);
    expect(merged.sparesOn(d(10)), 2);
  });

  test('addItemsKeepsManualBorrow', () {
    final tuned = borrowingPlan().setCrop(d(11), 0.3);
    expect(tuned.slots[d(11)]!.isAutomatic, isFalse);
    final own = item('own', at(11), MediaKind.video);
    final merged = tuned.addItems(<MediaItem>[own], plusOneHour);
    expect(merged.slots[d(11)]!.itemKey, 'c');
    expect(merged.slots[d(11)]!.cropX, 0.3);
    final assigned = borrowingPlan().assign(d(11), 'c');
    expect(assigned.slots[d(11)]!.isAutomatic, isTrue);
  });

  test('removingAChosenItemRefillsItsDay', () {
    final removed = plan.removeItem('a2', plusOneHour);
    expect(removed.items.containsKey('a2'), isFalse);
    expect(removed.captureDays.containsKey('a2'), isFalse);
    // The next best own item takes the day, picked as the month builder would.
    expect(removed.slots[d(2)]!.itemKey, 'b2');
    expect(removed.slots[d(2)]!.origin, SlotOrigin.own);
    expect(removed.slots[d(2)]!.isAutomatic, isTrue);
    for (final day in <int>[1, 3, 4, 5]) {
      expect(removed.slots[d(day)]!.itemKey, plan.slots[d(day)]!.itemKey, reason: 'day $day');
    }
  });

  test('removingAnUnusedItemKeepsEverySlot', () {
    final tuned = plan.setStart(d(2), 0);
    final removed = tuned.removeItem('c2', plusOneHour);
    expect(removed.items.containsKey('c2'), isFalse);
    expect(removed.slots.keys, unorderedEquals(tuned.slots.keys));
    expect(removed.slots[d(2)]!.startMs, 0);
    expect(identical(tuned.removeItem('nope', plusOneHour), tuned), isTrue);
  });

  test('aDismissedDayStaysDismissedWhenItsItemGoes', () {
    final cleared = plan.clear(d(2));
    final removed = cleared.removeItem('a2', plusOneHour);
    expect(removed.statusOf(d(2)), DayStatus.empty);
    expect(removed.dismissedDays, contains(d(2)));
  });

  test('removingABorrowedItemFreesTheDay', () {
    final borrowed = borrowingPlan();
    expect(borrowed.slots[d(11)]!.itemKey, 'c');
    final removed = borrowed.removeItem('c', plusOneHour);
    expect(removed.statusOf(d(11)), DayStatus.empty);
    expect(removed.dismissedDays, isNot(contains(d(11))));
    expect(removed.slots[d(10)]!.itemKey, borrowed.slots[d(10)]!.itemKey);
    expect(removed.statusOf(d(9)), DayStatus.empty);
  });

  test('removingTheOnlyClipLeavesTheDayOpen', () {
    // Day 11's only own clip goes while day 10 still has spares; day 11 doesn't borrow one.
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{10, 11}),
      item('a', at(10, 8), MediaKind.video),
      item('b', at(10, 9), MediaKind.video),
      item('only', at(11, 8), MediaKind.video),
    ]);
    expect(plan.slots[d(11)]!.itemKey, 'only');
    final removed = plan.removeItem('only', plusOneHour);
    expect(removed.statusOf(d(11)), DayStatus.empty);
    expect(removed.dismissedDays, isNot(contains(d(11))));
    expect(removed.sparesOn(d(10)), 1);
  });

  test('isWithinBorrowReachCoversTwoDaysBeyondEitherEdge', () {
    expect(isWithinBorrowReach(LocalDate(YEAR, 9, 29), YEAR, MONTH), isTrue);
    expect(isWithinBorrowReach(LocalDate(YEAR, 9, 28), YEAR, MONTH), isFalse);
    expect(isWithinBorrowReach(LocalDate(YEAR, 11, 2), YEAR, MONTH), isTrue);
    expect(isWithinBorrowReach(LocalDate(YEAR, 11, 3), YEAR, MONTH), isFalse);
    expect(isWithinBorrowReach(d(1), YEAR, MONTH), isFalse);
    expect(isWithinBorrowReach(d(31), YEAR, MONTH), isFalse);
  });

  test('aMovedItemFillsAnEmptyDayOrBecomesASpare', () {
    final moved = itemMovedTo(item('wa', at(2), MediaKind.video), d(20), plusOneHour);
    final emptyDay = build(fillerPhotos(<int>{20})).addMovedItem(moved, plusOneHour);
    expect(emptyDay.slots[d(20)]!.itemKey, 'wa');
    expect(emptyDay.slots[d(20)]!.origin, SlotOrigin.own);
    final filledDay = build(fillerPhotos(<int>{})).addMovedItem(moved, plusOneHour);
    expect(filledDay.slots[d(20)]!.itemKey, 'photo-20');
    expect(filledDay.sparesOn(d(20)), 1);
    expect(() => filledDay.addMovedItem(moved, plusOneHour), throwsArgumentError);
  });

  test('aMovedItemFillsADismissedDayAndUndismissesIt', () {
    final cleared = build(fillerPhotos(<int>{})).clear(d(20));
    final moved = itemMovedTo(item('wa', at(2), MediaKind.video), d(20), plusOneHour);

    final filled = cleared.addMovedItem(moved, plusOneHour);

    expect(filled.slots[d(20)]!.itemKey, 'wa');
    expect(filled.slots[d(20)]!.origin, SlotOrigin.own);
    expect(filled.dismissedDays, isNot(contains(d(20))));
  });

  test('aMovedItemLandsAroundNoonOfItsNewDayAndIsTrusted', () {
    final guessed = item('wa', at(2), MediaKind.video).copyWith(dateUncertain: true);
    final moved = itemMovedTo(guessed, d(20), plusOneHour);
    expect(moved.dateUncertain, isFalse);
    expect(moved.key, 'wa');
    expect(localDateOf(moved.createTimeUtc, plusOneHour), d(20));
    final local = moved.createTimeUtc.add(plusOneHour(moved.createTimeUtc));
    expect(local.hour, 12);
    expect(itemMovedTo(guessed, d(20), plusOneHour).createTimeUtc, moved.createTimeUtc);
    // Two clips moved to one day must not look like one capture filmed at the same instant.
    final other = item('wb', at(2), MediaKind.video).copyWith(dateUncertain: true);
    final movedOther = itemMovedTo(other, d(20), plusOneHour);
    expect(movedOther.createTimeUtc, isNot(moved.createTimeUtc));
    expect(moved.isSameCaptureAs(movedOther), isFalse);
  });

  test('borrowCandidates rank by score before kind at equal distance', () {
    final ranked = build(<MediaItem>[
      item('calm-video', at(2, 8), MediaKind.video),
      item('lively-motion', at(2, 9), MediaKind.motionPhoto, scores: LIVELY_SCORES),
    ]);
    final keys = ranked.borrowCandidates(d(3)).map((c) => c.item.key).toList();
    expect(keys, <String>['lively-motion', 'calm-video']);
  });

  test('constructor rejects inconsistent slots', () {
    final slot = plan.slots[d(1)]!;
    final items = plan.items;
    final captures = plan.captureDays;
    expect(
      () => MonthPlan(
        year: YEAR,
        month: MONTH,
        items: items,
        captureDays: captures,
        slots: <LocalDate, DaySlot>{d(1): slot.copyWith(), d(2): slot.copyWith()},
      ),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => MonthPlan(
        year: YEAR,
        month: MONTH,
        items: const <String, MediaItem>{},
        captureDays: captures,
        slots: <LocalDate, DaySlot>{d(1): slot},
      ),
      throwsA(isA<AssertionError>()),
    );
  });

  test('setStartClampsAndCropClamps', () {
    var edited = plan.setStart(d(1), 99999);
    expect(edited.slots[d(1)]!.startMs, 2000);
    edited = edited.setStart(d(1), -4);
    expect(edited.slots[d(1)]!.startMs, 0);
    edited = edited.setCrop(d(1), 1.7);
    expect(edited.slots[d(1)]!.cropX, 1.0);
    edited = edited.setCrop(d(1), -0.3);
    expect(edited.slots[d(1)]!.cropX, 0.0);
    expect(() => plan.setStart(d(20), 0), throwsStateError);
    expect(() => plan.setCrop(d(20), 0.5), throwsStateError);
  });

  test('statusOf is empty without a slot', () {
    expect(plan.statusOf(d(20)), DayStatus.empty);
  });

  test('DaySlot.copyWith replaces only the given fields', () {
    final slot = plan.slots[d(1)]!;
    final copy = slot.copyWith(cropX: 0.1);
    expect(copy.cropX, 0.1);
    expect(copy.itemKey, slot.itemKey);
    expect(copy.startMs, slot.startMs);
    expect(copy.origin, slot.origin);
    expect(copy.day, slot.day);
    expect(ItemAlreadyUsedException('k', d(1)).toString(), contains('k'));
  });
}
