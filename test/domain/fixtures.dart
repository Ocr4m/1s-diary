import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_builder.dart';
import 'package:app/domain/month_plan.dart';

const int DEFAULT_VIDEO_DURATION_MS = 3000;
const int DEFAULT_WIDTH = 1080;
const int DEFAULT_HEIGHT = 1920;

/// Builds a [MediaItem]; photos get no duration, scores or video path.
MediaItem item(
  String key,
  DateTime utc,
  MediaKind kind, {
  List<double> scores = const <double>[],
  int? durationMs,
  int width = DEFAULT_WIDTH,
  int height = DEFAULT_HEIGHT,
}) {
  final isPhoto = kind == MediaKind.photo;
  return MediaItem(
    key: key,
    createTimeUtc: utc,
    kind: kind,
    filename: '$key.jpg',
    width: width,
    height: height,
    durationMs: isPhoto ? 0 : (durationMs ?? DEFAULT_VIDEO_DURATION_MS),
    scores: isPhoto ? const <double>[] : scores,
    videoPath: isPhoto ? null : '/media/$key.mp4',
    stillPath: '/media/$key.jpg',
  );
}

const int YEAR = 2026;
const int MONTH = 10;

/// Fixed +1 h offset used by all month tests.
Duration plusOneHour(DateTime utc) => const Duration(hours: 1);

LocalDate d(int day) => LocalDate(YEAR, MONTH, day);

DateTime at(int day, [int hour = 10]) => DateTime.utc(YEAR, MONTH, day, hour);

MonthPlan build(Iterable<MediaItem> items) {
  return buildMonth(year: YEAR, month: MONTH, items: items, offsetAt: plusOneHour);
}

/// A plain photo for every day not in [exceptDays], so those days never borrow.
List<MediaItem> fillerPhotos(Set<int> exceptDays) {
  return <MediaItem>[
    for (var day = 1; day <= 31; day++)
      if (!exceptDays.contains(day)) item('photo-$day', at(day), MediaKind.photo),
  ];
}

/// Puts an automatic borrow of [itemKey] on [day], as versions before 2026-11-25 filled empty days
/// by themselves; months saved then still hold such slots.
MonthPlan withAutoBorrow(MonthPlan plan, LocalDate day, String itemKey) {
  return MonthPlan(
    year: plan.year,
    month: plan.month,
    items: plan.items,
    captureDays: plan.captureDays,
    slots: <LocalDate, DaySlot>{
      ...plan.slots,
      day: DaySlot(
        day: day,
        itemKey: itemKey,
        startMs: 0,
        cropX: 0.5,
        origin: SlotOrigin.borrowed,
        isAutomatic: true,
      ),
    },
    dismissedDays: plan.dismissedDays,
  );
}
