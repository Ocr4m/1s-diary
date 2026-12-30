import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';

typedef YearMonth = ({int year, int month});

/// Where the items of one share go: [own] items belong to a month's days, [pool] items only
/// feed a neighbouring month's borrow pool, [skippedDone] items belong to a month that is
/// already done and stay untouched.
class ShareAllocation {
  const ShareAllocation({required this.own, required this.pool, required this.skippedDone});

  final Map<YearMonth, List<MediaItem>> own;
  final Map<YearMonth, List<MediaItem>> pool;
  final Map<YearMonth, List<MediaItem>> skippedDone;
}

/// A neighbour's pool takes edge items when the month exists or gets own items in this share,
/// and isn't done; a pool item alone never creates a month.
ShareAllocation allocateShare(
  List<MediaItem> items, {
  required Map<YearMonth, MonthStatus> existing,
  required OffsetAt offsetAt,
}) {
  final own = <YearMonth, List<MediaItem>>{};
  final skippedDone = <YearMonth, List<MediaItem>>{};
  final edgeItems = <(YearMonth, MediaItem)>[];

  for (final item in items) {
    final day = localDateOf(item.createTimeUtc, offsetAt);
    final month = (year: day.year, month: day.month);
    final target = existing[month] == MonthStatus.done ? skippedDone : own;
    target.putIfAbsent(month, () => <MediaItem>[]).add(item);
    final neighbour = _edgeNeighbour(day);
    if (neighbour != null) {
      edgeItems.add((neighbour, item));
    }
  }

  // Only once every item is sorted is it known which months this share creates.
  final pool = <YearMonth, List<MediaItem>>{};
  for (final (neighbour, item) in edgeItems) {
    final status = existing[neighbour];
    final isTarget = own.containsKey(neighbour) || (status != null && status != MonthStatus.done);
    if (isTarget) {
      pool.putIfAbsent(neighbour, () => <MediaItem>[]).add(item);
    }
  }
  return ShareAllocation(own: own, pool: pool, skippedDone: skippedDone);
}

/// The adjacent month whose edge day is within the borrow radius of [day], if any.
YearMonth? _edgeNeighbour(LocalDate day) {
  final previousLastDay = LocalDate(day.year, day.month, 1).addDays(-1);
  if (day.differenceInDays(previousLastDay).abs() <= BORROW_POOL_RADIUS_DAYS) {
    return (year: previousLastDay.year, month: previousLastDay.month);
  }
  final lastDay = LocalDate(day.year, day.month, LocalDate.daysInMonth(day.year, day.month));
  final nextFirstDay = lastDay.addDays(1);
  if (day.differenceInDays(nextFirstDay).abs() <= BORROW_POOL_RADIUS_DAYS) {
    return (year: nextFirstDay.year, month: nextFirstDay.month);
  }
  return null;
}
