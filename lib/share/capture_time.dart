import 'package:app/domain/local_date.dart';

final RegExp _pixelNamePattern = RegExp(r'^PXL_(\d{8})_(\d{6})(\d{3})');

/// Samsung's and many other cameras' names, e.g. `IMG_20261021_143000.jpg`, in device local time.
final RegExp _localCameraNamePattern = RegExp(r'^(?:IMG|VID)_(\d{8})_(\d{6})');

/// WhatsApp's names, e.g. `VID-20261021-WA0003.mp4`: only the day it was sent or received.
final RegExp _whatsAppNamePattern = RegExp(r'^(?:IMG|VID)-(\d{8})-WA\d{4}');

/// Part of WhatsApp's (and WhatsApp Business') content URI authority.
const String _WHATSAPP_AUTHORITY_PART = 'whatsapp';

/// How far Google Photos' or the file's own time may be from a Pixel file name's time and still
/// be trusted over it; recording a long clip or a time-zone slip stays well inside a day.
const Duration PIXEL_NAME_TOLERANCE = Duration(days: 1);

/// A date-only name is put at local noon, so no offset or DST switch moves it off its day.
const int _GUESSED_LOCAL_HOUR = 12;

/// When an item was captured, and whether that time is only a guess the parent should check.
class ResolvedCapture {
  const ResolvedCapture({required this.utc, required this.uncertain});

  final DateTime utc;
  final bool uncertain;

  @override
  bool operator ==(Object other) {
    return other is ResolvedCapture && other.utc == utc && other.uncertain == uncertain;
  }

  @override
  int get hashCode => Object.hash(utc, uncertain);

  @override
  String toString() => 'ResolvedCapture($utc, uncertain: $uncertain)';
}

/// Resolves when an item was captured, from the best evidence there is:
///
/// 1. the file's own date when [fromWhatsApp], since WhatsApp's `datetaken` is usually the
///    receive time; otherwise Google Photos' `datetaken` (epoch ms), then the file's own date;
/// 2. a Pixel name days away from that time wins: a clip once arrived dated the day it was
///    shared, and an edited or exported copy carries the time it was written;
/// 3. a camera name in device local time, converted with [offsetAt];
/// 4. a WhatsApp name, at local noon of its day.
///
/// WhatsApp's `datetaken` and WhatsApp names are uncertain; everything else is trusted. Null
/// when nothing is known.
ResolvedCapture? resolveCapture({
  required int? dateTakenMs,
  required DateTime? embeddedUtc,
  required String displayName,
  required bool fromWhatsApp,
  required OffsetAt offsetAt,
}) {
  final known = _knownCapture(dateTakenMs, embeddedUtc, fromWhatsApp);
  final named = pixelNameTimeUtc(displayName);
  if (named != null &&
      (known == null || known.utc.difference(named).abs() > PIXEL_NAME_TOLERANCE)) {
    return ResolvedCapture(utc: named, uncertain: false);
  }
  if (known != null) {
    return known;
  }
  final cameraLocal = _localCameraNameTime(displayName);
  if (cameraLocal != null) {
    return ResolvedCapture(utc: _utcOfLocal(cameraLocal, offsetAt), uncertain: false);
  }
  final whatsAppDay = _whatsAppNameDay(displayName);
  if (whatsAppDay != null) {
    final noon = DateTime.utc(
      whatsAppDay.year,
      whatsAppDay.month,
      whatsAppDay.day,
      _GUESSED_LOCAL_HOUR,
    );
    return ResolvedCapture(utc: _utcOfLocal(noon, offsetAt), uncertain: true);
  }
  return null;
}

/// Whether an item came from WhatsApp: by the sharing app's URI [authority], or by its name
/// when the item was forwarded through another app.
bool isWhatsAppSource({required String? authority, required String displayName}) {
  final byAuthority = authority?.toLowerCase().contains(_WHATSAPP_AUTHORITY_PART) ?? false;
  return byAuthority || _whatsAppNamePattern.hasMatch(displayName);
}

/// The UTC time in a Pixel camera file name such as `PXL_20261021_055809903.mp4`, or null when
/// the name is not one or encodes an impossible date.
DateTime? pixelNameTimeUtc(String displayName) {
  final match = _pixelNamePattern.firstMatch(displayName);
  if (match == null) {
    return null;
  }
  return _dateTimeOf(match.group(1)!, match.group(2)!, int.parse(match.group(3)!));
}

ResolvedCapture? _knownCapture(int? dateTakenMs, DateTime? embeddedUtc, bool fromWhatsApp) {
  if (embeddedUtc != null && (fromWhatsApp || dateTakenMs == null)) {
    return ResolvedCapture(utc: embeddedUtc, uncertain: false);
  }
  if (dateTakenMs != null) {
    return ResolvedCapture(
      utc: DateTime.fromMillisecondsSinceEpoch(dateTakenMs, isUtc: true),
      uncertain: fromWhatsApp,
    );
  }
  return null;
}

/// The local wall-clock time in a camera name, held in a UTC [DateTime] with no offset applied.
DateTime? _localCameraNameTime(String displayName) {
  final match = _localCameraNamePattern.firstMatch(displayName);
  if (match == null) {
    return null;
  }
  return _dateTimeOf(match.group(1)!, match.group(2)!, 0);
}

/// The day in a WhatsApp name, or null when the name is not one or the day is impossible.
LocalDate? _whatsAppNameDay(String displayName) {
  final match = _whatsAppNamePattern.firstMatch(displayName);
  if (match == null) {
    return null;
  }
  final date = _dateTimeOf(match.group(1)!, '000000', 0);
  return date == null ? null : LocalDate(date.year, date.month, date.day);
}

/// The UTC instant of a local wall-clock time. The offset is looked up at a first guess of that
/// instant, so a name from before a DST switch uses the offset of its own day.
DateTime _utcOfLocal(DateTime wallClock, OffsetAt offsetAt) {
  final guess = wallClock.subtract(offsetAt(wallClock));
  return wallClock.subtract(offsetAt(guess));
}

/// Parses `yyyymmdd` and `hhmmss` digits, or null when they are not a real date and time.
DateTime? _dateTimeOf(String date, String time, int millisecond) {
  final year = int.parse(date.substring(0, 4));
  final month = int.parse(date.substring(4, 6));
  final day = int.parse(date.substring(6, 8));
  final hour = int.parse(time.substring(0, 2));
  final minute = int.parse(time.substring(2, 4));
  final second = int.parse(time.substring(4, 6));
  final result = DateTime.utc(year, month, day, hour, minute, second, millisecond);
  // DateTime.utc rolls 31 February over into March; a name that doesn't survive is not a date.
  final survives =
      result.year == year &&
      result.month == month &&
      result.day == day &&
      result.hour == hour &&
      result.minute == minute &&
      result.second == second;
  return survives ? result : null;
}
