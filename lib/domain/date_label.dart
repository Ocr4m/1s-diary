import 'package:app/domain/local_date.dart';
import 'package:intl/intl.dart';

/// Localized short weekday and date; the locale data must be initialized by the caller.
String dateLabel(LocalDate day, String locale) {
  return DateFormat.yMMMEd(locale).format(DateTime(day.year, day.month, day.day));
}
