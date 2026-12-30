import 'package:app/domain/local_date.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime _dstStartUtc = DateTime.utc(2026, 3, 29, 1);
final DateTime _dstEndUtc = DateTime.utc(2026, 10, 25, 1);

/// Europe/Berlin-like offset: CEST (+2 h) between the DST switches, CET (+1 h) otherwise.
Duration berlin(DateTime utc) {
  final isSummerTime = !utc.isBefore(_dstStartUtc) && utc.isBefore(_dstEndUtc);
  return Duration(hours: isSummerTime ? 2 : 1);
}

void main() {
  test('maps UTC to the local day', () {
    expect(localDateOf(DateTime.utc(2026, 10, 2, 22, 30), berlin), const LocalDate(2026, 10, 3));
    expect(localDateOf(DateTime.utc(2026, 10, 2, 21, 59), berlin), const LocalDate(2026, 10, 2));
  });

  test('dstAndMidnightBoundaries', () {
    // 25 Oct 2026, 00:30 CEST = 24 Oct 22:30Z; 23:30 CET on 25 Oct = 25 Oct 22:30Z
    expect(localDateOf(DateTime.utc(2026, 10, 24, 22, 30), berlin), const LocalDate(2026, 10, 25));
    expect(localDateOf(DateTime.utc(2026, 10, 25, 22, 30), berlin), const LocalDate(2026, 10, 25));
    expect(localDateOf(DateTime.utc(2026, 10, 25, 23, 0), berlin), const LocalDate(2026, 10, 26));
  });

  test('month helpers', () {
    expect(LocalDate.daysInMonth(2028, 2), 29);
    expect(LocalDate.monthDays(2026, 10).length, 31);
    expect(const LocalDate(2026, 10, 31).addDays(1), const LocalDate(2026, 11, 1));
    expect(const LocalDate(2026, 10, 1).differenceInDays(const LocalDate(2026, 9, 30)), 1);
  });

  test('value equality, hashCode and ordering', () {
    expect(const LocalDate(2026, 10, 1), const LocalDate(2026, 10, 1));
    expect(const LocalDate(2026, 10, 1).hashCode, const LocalDate(2026, 10, 1).hashCode);
    expect(const LocalDate(2026, 10, 1).compareTo(const LocalDate(2026, 10, 2)), lessThan(0));
    expect(const LocalDate(2026, 10, 2).compareTo(const LocalDate(2026, 10, 1)), greaterThan(0));
  });

  test('deviceOffsetAt matches the platform offset', () {
    final instant = DateTime.utc(2026, 7, 1, 12);
    expect(deviceOffsetAt(instant), instant.toLocal().timeZoneOffset);
  });
}
