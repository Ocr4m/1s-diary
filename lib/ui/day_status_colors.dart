import 'package:app/domain/month_plan.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Tile colours per day status. Each pair keeps text readable in its own brightness.
class DayStatusColors {
  const DayStatusColors._({required this.fill, required this.onFill});

  final Color fill;
  final Color onFill;

  static const DayStatusColors _VIDEO_LIGHT = DayStatusColors._(
    fill: Color(0xFF2E7D32),
    onFill: Color(0xFFFFFFFF),
  );
  static const DayStatusColors _VIDEO_DARK = DayStatusColors._(
    fill: Color(0xFF81C784),
    onFill: Color(0xFF0B2E0D),
  );
  static const DayStatusColors _MOTION_PHOTO_LIGHT = DayStatusColors._(
    fill: Color(0xFF00838F),
    onFill: Color(0xFFFFFFFF),
  );
  static const DayStatusColors _MOTION_PHOTO_DARK = DayStatusColors._(
    fill: Color(0xFF4DD0E1),
    onFill: Color(0xFF00252A),
  );
  static const DayStatusColors _PHOTO_LIGHT = DayStatusColors._(
    fill: Color(0xFF1565C0),
    onFill: Color(0xFFFFFFFF),
  );
  static const DayStatusColors _PHOTO_DARK = DayStatusColors._(
    fill: Color(0xFF90CAF9),
    onFill: Color(0xFF0A2540),
  );
  static const DayStatusColors _BORROWED_LIGHT = DayStatusColors._(
    fill: Color(0xFFEF6C00),
    onFill: Color(0xFF000000),
  );
  static const DayStatusColors _BORROWED_DARK = DayStatusColors._(
    fill: Color(0xFFFFB74D),
    onFill: Color(0xFF3A1D00),
  );

  /// Empty tiles keep the surface colour and show a dashed outline instead.
  static const Color EMPTY_BORDER_LIGHT = Color(0xFF757575);
  static const Color EMPTY_BORDER_DARK = Color(0xFFBDBDBD);

  /// Spare badge: dark chip on every tile fill, so it never blends in.
  static const Color BADGE_FILL = Color(0xFF212121);
  static const Color BADGE_TEXT = Color(0xFFFFFFFF);

  /// Behind the white tick of a checked day.
  static const Color CHECKED_FILL = Color(0xFF2E7D32);

  /// Null for [DayStatus.empty], which has no fill.
  static DayStatusColors? of(DayStatus status, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (status) {
      DayStatus.video => isDark ? _VIDEO_DARK : _VIDEO_LIGHT,
      DayStatus.motionPhoto => isDark ? _MOTION_PHOTO_DARK : _MOTION_PHOTO_LIGHT,
      DayStatus.photo => isDark ? _PHOTO_DARK : _PHOTO_LIGHT,
      DayStatus.borrowed => isDark ? _BORROWED_DARK : _BORROWED_LIGHT,
      DayStatus.empty => null,
    };
  }

  static Color emptyBorder(Brightness brightness) {
    return brightness == Brightness.dark ? EMPTY_BORDER_DARK : EMPTY_BORDER_LIGHT;
  }

  /// Tiles show an icon besides the colour, so the status doesn't rest on colour
  /// alone. The empty day's plus says "tap to fill".
  static IconData icon(DayStatus status) {
    return switch (status) {
      DayStatus.video => Icons.videocam,
      DayStatus.motionPhoto => Icons.motion_photos_on,
      DayStatus.photo => Icons.photo,
      DayStatus.borrowed => Icons.swap_horiz,
      DayStatus.empty => Icons.add,
    };
  }

  /// Words for the tiles' semantics labels.
  static String label(AppLocalizations l10n, DayStatus status) {
    return switch (status) {
      DayStatus.video => l10n.dayStatusVideo,
      DayStatus.motionPhoto => l10n.dayStatusMotionPhoto,
      DayStatus.photo => l10n.dayStatusPhoto,
      DayStatus.borrowed => l10n.dayStatusBorrowed,
      DayStatus.empty => l10n.dayStatusEmpty,
    };
  }
}
