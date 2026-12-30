import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

MediaItem photoOn(int day) => item('photo-$day', at(day), MediaKind.photo);

void main() {
  test('prefersVideoThenMotionThenPhoto', () {
    final plan = build(<MediaItem>[
      item('p1', at(1), MediaKind.photo),
      item('v1', at(1, 11), MediaKind.video),
      item('p2', at(2), MediaKind.photo),
      item('m2', at(2, 11), MediaKind.motionPhoto),
      item('p4', at(4), MediaKind.photo),
    ]);
    expect(plan.slots[d(1)]!.itemKey, 'v1');
    expect(plan.statusOf(d(1)), DayStatus.video);
    expect(plan.slots[d(2)]!.itemKey, 'm2');
    expect(plan.statusOf(d(2)), DayStatus.motionPhoto);
    expect(plan.slots[d(4)]!.itemKey, 'p4');
    expect(plan.statusOf(d(4)), DayStatus.photo);
    expect(plan.slots[d(4)]!.origin, SlotOrigin.own);
    expect(plan.slots[d(4)]!.cropX, 0.5);
  });

  test('ties go to the best window score then the earliest capture', () {
    final calm = <double>[0, 0, 0, 0, 0, 0, 0, 0];
    final lively = <double>[1, 1, 1, 1, 0, 0, 0, 0];
    final plan = build(<MediaItem>[
      item('calm', at(1, 9), MediaKind.video, scores: calm),
      item('lively', at(1, 12), MediaKind.video, scores: lively),
      item('early', at(2, 8), MediaKind.video, scores: calm),
      item('late', at(2, 9), MediaKind.video, scores: calm),
    ]);
    expect(plan.slots[d(1)]!.itemKey, 'lively');
    expect(plan.slots[d(2)]!.itemKey, 'early');
  });

  test('uses the local day, not the UTC day', () {
    final plan = build(<MediaItem>[
      item('late', DateTime.utc(YEAR, MONTH, 5, 23, 30), MediaKind.photo),
    ]);
    expect(plan.slots[d(6)]!.itemKey, 'late');
    expect(plan.slots.containsKey(d(5)), isFalse);
  });

  test('aSpareStaysOnItsDay', () {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2, 3}),
      item('a', at(2, 8), MediaKind.video),
      item('b', at(2, 9), MediaKind.video),
      item('c', at(2, 10), MediaKind.video),
    ]);
    expect(plan.slots[d(2)]!.itemKey, 'a');
    expect(plan.statusOf(d(3)), DayStatus.empty);
    expect(plan.sparesOn(d(2)), 2);
  });

  test('noDayIsFilledFromAnotherDay', () {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{4, 5, 6, 7, 8, 10, 12, 13}),
      item('4a', at(4, 8), MediaKind.video),
      item('4b', at(4, 9), MediaKind.video),
      item('6a', at(6, 8), MediaKind.video),
      item('6b', at(6, 9), MediaKind.motionPhoto),
      item('7a', at(7, 8), MediaKind.photo),
      item('7b', at(7, 9), MediaKind.photo),
      item('10a', at(10, 8), MediaKind.video),
      item('10b', at(10, 9), MediaKind.video),
    ]);
    for (final day in <int>[5, 8, 12, 13]) {
      expect(plan.statusOf(d(day)), DayStatus.empty, reason: 'day $day');
    }
    expect(plan.slots.values.where((slot) => slot.origin == SlotOrigin.borrowed), isEmpty);
  });

  test('outsideMonthItemsOnlyBorrowableByHand', () {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{1}),
      item('sep', DateTime.utc(YEAR, 9, 30, 10), MediaKind.video),
    ]);
    expect(plan.statusOf(d(1)), DayStatus.empty);
    expect(plan.borrowCandidates(d(1)).map((candidate) => candidate.item.key), contains('sep'));
    expect(plan.assign(d(1), 'sep').statusOf(d(1)), DayStatus.borrowed);
    expect(plan.days, hasLength(31));
  });

  test('outside month items alone never get a slot of their own', () {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{}),
      item('sep', DateTime.utc(YEAR, 9, 30, 10), MediaKind.video),
    ]);
    expect(plan.usedKeys, isNot(contains('sep')));
    expect(plan.items, contains('sep'));
  });
}
