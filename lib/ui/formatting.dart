import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

const int BYTES_PER_MB = 1024 * 1024;
const int BYTES_PER_GB = 1024 * BYTES_PER_MB;
const int _STORAGE_DECIMALS = 1;
const int _SECONDS_DECIMALS = 1;
const double MS_PER_SECOND = 1000;

/// Storage the way the parent reads it: `340.5 MB` below a gigabyte, `1.2 GB` above; the
/// decimal separator follows [locale] (a language tag such as `de`) when given.
String formatStorage(int bytes, {String? locale}) {
  final number = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: _STORAGE_DECIMALS,
  );
  if (bytes < BYTES_PER_GB) {
    return '${number.format(bytes / BYTES_PER_MB)} MB';
  }
  return '${number.format(bytes / BYTES_PER_GB)} GB';
}

/// `October 2026`; in [locale] (a language tag such as `de`) when given.
String formatMonth(int year, int month, {String? locale}) {
  return DateFormat('MMMM y', locale).format(DateTime(year, month));
}

String statusLabel(AppLocalizations l10n, MonthStatus status) {
  return switch (status) {
    MonthStatus.draft => l10n.statusDraft,
    MonthStatus.rendered => l10n.statusRendered,
    MonthStatus.exported => l10n.statusExported,
    MonthStatus.done => l10n.statusDone,
  };
}

/// One icon per month status, next to its label or standing in for it.
IconData statusIcon(MonthStatus status) {
  return switch (status) {
    MonthStatus.draft => Icons.edit_calendar_outlined,
    MonthStatus.rendered => Icons.movie_outlined,
    MonthStatus.exported => Icons.ios_share,
    MonthStatus.done => Icons.check_circle,
  };
}

/// `5 Oct`, as in "used on 5 Oct".
String formatShortDay(LocalDate day, {String? locale}) {
  return DateFormat('d MMM', locale).format(DateTime(day.year, day.month, day.day));
}

/// `Thu 5`; `Do. 5` in German: a neighbour in the day editor's day bar, next to the shown day's
/// full title, which already names the month.
String formatDayBarNeighbour(LocalDate day, {String? locale}) {
  return DateFormat('EEE d', locale).format(DateTime(day.year, day.month, day.day));
}

/// `Fri 2 Oct`, the day editor's title.
String formatDayTitle(LocalDate day, {String? locale}) {
  return DateFormat('EEE d MMM', locale).format(DateTime(day.year, day.month, day.day));
}

/// `14:02` in the device's time zone; tells apart the items of one day.
String formatCaptureTime(DateTime utc, {String? locale}) {
  return DateFormat.Hm(locale).format(utc.toLocal());
}

/// `1.5 s`; `1,5 s` in German.
String formatSeconds(int milliseconds, {String? locale}) {
  final number = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: _SECONDS_DECIMALS,
  );
  return '${number.format(milliseconds / MS_PER_SECOND)} s';
}

String kindLabel(AppLocalizations l10n, MediaKind kind) {
  return switch (kind) {
    MediaKind.video => l10n.kindVideo,
    MediaKind.motionPhoto => l10n.kindMotionPhoto,
    MediaKind.photo => l10n.kindPhoto,
  };
}

/// `Sat`, above the day number when choosing a day.
String formatWeekday(LocalDate day, {String? locale}) {
  return DateFormat.E(locale).format(DateTime(day.year, day.month, day.day));
}
