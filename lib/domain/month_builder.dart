import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';

export 'package:app/domain/month_plan.dart' show BORROW_POOL_RADIUS_DAYS;

/// Builds the plan for one month: own pick per day; days without their own clip stay open.
MonthPlan buildMonth({
  required int year,
  required int month,
  required Iterable<MediaItem> items,
  required OffsetAt offsetAt,
}) {
  final empty = MonthPlan(
    year: year,
    month: month,
    items: const <String, MediaItem>{},
    captureDays: const <String, LocalDate>{},
    slots: const <LocalDate, DaySlot>{},
  );
  return empty.addItems(items, offsetAt);
}
