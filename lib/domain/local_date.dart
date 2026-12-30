/// Returns the UTC offset in effect at the given UTC instant.
typedef OffsetAt = Duration Function(DateTime utc);

/// A calendar date without time or time zone.
class LocalDate implements Comparable<LocalDate> {
  const LocalDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  /// Calendar arithmetic goes through UTC midnight, which has no DST gaps.
  DateTime get _utcMidnight => DateTime.utc(year, month, day);

  LocalDate addDays(int days) {
    final shifted = _utcMidnight.add(Duration(days: days));
    return LocalDate(shifted.year, shifted.month, shifted.day);
  }

  /// Number of days from [other] to this date (positive if this is later).
  int differenceInDays(LocalDate other) {
    return _utcMidnight.difference(other._utcMidnight).inDays;
  }

  static int daysInMonth(int year, int month) {
    // Day 0 of the next month is the last day of this month.
    return DateTime.utc(year, month + 1, 0).day;
  }

  static List<LocalDate> monthDays(int year, int month) {
    return List<LocalDate>.generate(
      daysInMonth(year, month),
      (index) => LocalDate(year, month, index + 1),
      growable: false,
    );
  }

  @override
  int compareTo(LocalDate other) {
    final yearOrder = year.compareTo(other.year);
    if (yearOrder != 0) {
      return yearOrder;
    }
    final monthOrder = month.compareTo(other.month);
    if (monthOrder != 0) {
      return monthOrder;
    }
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) {
    return other is LocalDate && other.year == year && other.month == month && other.day == day;
  }

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() {
    return '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }
}

/// Offset of the device's current time zone at the given instant.
Duration deviceOffsetAt(DateTime utc) => utc.toLocal().timeZoneOffset;

/// Local calendar day of a UTC instant under the given time-zone offset function.
LocalDate localDateOf(DateTime utc, OffsetAt offsetAt) {
  final local = utc.add(offsetAt(utc));
  return LocalDate(local.year, local.month, local.day);
}
