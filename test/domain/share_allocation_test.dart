import 'package:app/data/month_repository.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/share_allocation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

const YearMonth SEP = (year: 2026, month: 9);
const YearMonth OCT = (year: 2026, month: 10);

MediaItem photo(String key, DateTime utc) => item(key, utc, MediaKind.photo);

List<String> keys(List<MediaItem>? items) => (items ?? []).map((i) => i.key).toList();

Duration zeroOffset(DateTime utc) => Duration.zero;

void main() {
  final sep29 = photo('sep29', DateTime.utc(2026, 9, 29, 10));
  final sep30 = photo('sep30', DateTime.utc(2026, 9, 30, 10));
  final oct1 = photo('oct1', DateTime.utc(2026, 10, 1, 10));
  final oct2 = photo('oct2', DateTime.utc(2026, 10, 2, 10));

  test('itemsGoToTheirCaptureMonth', () {
    final result = allocateShare([sep29, oct2], existing: const {}, offsetAt: zeroOffset);
    expect(keys(result.own[SEP]), ['sep29']);
    expect(keys(result.own[OCT]), ['oct2']);
    // Both are edge days, and both months get own items here, so each also feeds the other.
    expect(keys(result.pool[OCT]), ['sep29']);
    expect(keys(result.pool[SEP]), ['oct2']);
    expect(result.skippedDone, isEmpty);
  });

  test('spanningShareFillsBothMonthsAndEdgePools', () {
    final result = allocateShare(
      [sep29, sep30, oct1, oct2],
      existing: const {SEP: MonthStatus.draft, OCT: MonthStatus.draft},
      offsetAt: zeroOffset,
    );
    expect(keys(result.own[SEP]), ['sep29', 'sep30']);
    expect(keys(result.own[OCT]), ['oct1', 'oct2']);
    expect(keys(result.pool[OCT]), ['sep29', 'sep30']);
    expect(keys(result.pool[SEP]), ['oct1', 'oct2']);
  });

  test('monthsCreatedByTheShareGetEachOthersEdgeItems', () {
    final sep28 = photo('sep28', DateTime.utc(2026, 9, 28, 10));
    final oct3 = photo('oct3', DateTime.utc(2026, 10, 3, 10));
    final result = allocateShare(
      [sep28, sep29, sep30, oct1, oct2, oct3],
      existing: const {},
      offsetAt: zeroOffset,
    );
    expect(keys(result.own[SEP]), ['sep28', 'sep29', 'sep30']);
    expect(keys(result.own[OCT]), ['oct1', 'oct2', 'oct3']);
    expect(keys(result.pool[OCT]), ['sep29', 'sep30']);
    expect(keys(result.pool[SEP]), ['oct1', 'oct2']);
  });

  test('aMonthCreatedByTheShareBesideAnExistingOneGetsItsEdgeItems', () {
    final result = allocateShare(
      [sep30, oct1],
      existing: const {SEP: MonthStatus.draft},
      offsetAt: zeroOffset,
    );
    expect(keys(result.pool[OCT]), ['sep30']);
    expect(keys(result.pool[SEP]), ['oct1']);
  });

  test('poolNeverCreatesAMonth', () {
    final result = allocateShare(
      [sep30],
      existing: const {SEP: MonthStatus.draft},
      offsetAt: zeroOffset,
    );
    expect(keys(result.own[SEP]), ['sep30']);
    expect(result.pool, isEmpty);
  });

  test('doneOwnMonthIsSkippedButStillFeedsNeighbourPool', () {
    final result = allocateShare(
      [sep30],
      existing: const {SEP: MonthStatus.done, OCT: MonthStatus.draft},
      offsetAt: zeroOffset,
    );
    expect(result.own, isEmpty);
    expect(keys(result.skippedDone[SEP]), ['sep30']);
    expect(keys(result.pool[OCT]), ['sep30']);
  });

  test('doneNeighbourGetsNoPool', () {
    final result = allocateShare(
      [sep30],
      existing: const {SEP: MonthStatus.draft, OCT: MonthStatus.done},
      offsetAt: zeroOffset,
    );
    expect(keys(result.own[SEP]), ['sep30']);
    expect(result.pool, isEmpty);
  });

  test('localDayDecidesTheMonth', () {
    final late = photo('late', DateTime.utc(2026, 9, 30, 23, 30));
    final result = allocateShare(
      [late],
      existing: const {},
      offsetAt: (utc) => const Duration(hours: 2),
    );
    expect(result.own.keys, [OCT]);
  });

  test('itemsMidMonthJoinNoPool', () {
    final mid = photo('mid', DateTime.utc(2026, 10, 15, 10));
    final result = allocateShare(
      [mid],
      existing: const {SEP: MonthStatus.draft, OCT: MonthStatus.draft},
      offsetAt: zeroOffset,
    );
    expect(keys(result.own[OCT]), ['mid']);
    expect(result.pool, isEmpty);
  });
}
