import 'dart:io';

import 'package:app/app/theme.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/month_progress.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/clip_preview.dart';
import 'package:app/ui/day_status_colors.dart';
import 'package:material_ui/material_ui.dart';

const double _TILE_RADIUS = RADIUS_S;
const double _DASH_LENGTH = 4;
const double _DASH_GAP = 3;
const double _DASH_STROKE = 1.5;
const double _BADGE_INSET = 2;
const double _TILE_ICON_SIZE = 14;
const double _BADGE_FONT_SIZE = 10;
const double _CHECK_SIZE = 13;
const double _CHECK_ICON_SIZE = 9;

const double TODAY_RING_WIDTH = 2;
const double TODAY_RING_GAP = 2;
const double _STILL_LABEL_FONT_SIZE = 11;
const double _STILL_LABEL_ICON_SIZE = 11;

const Key DAY_STILL_KEY = Key('day-still');
const Key DAY_STILL_LABEL_KEY = Key('day-still-label');
const Key DAY_TODAY_RING_KEY = Key('day-today');
const Key DAY_STILL_FAILED_KEY = Key('day-still-failed');
const Key DAY_DATE_UNCERTAIN_KEY = Key('day-date-uncertain');
const Key DAY_CHECKED_KEY = Key('day-checked');

/// What the "date uncertain" badge shows; no word, so it reads the same in every language.
const String DATE_UNCERTAIN_MARK = '?';

/// What a day the parent left empty shows under its number.
const String DAY_LEFT_EMPTY_MARK = '–';

/// Stills are decoded about as high as a tile is in pixels on a sharp screen. By height, since a
/// tile is upright and filled: a landscape still decoded by width would be stretched and blurry.
const int TILE_DECODE_HEIGHT = 320;

const Key DAY_HERO_PICTURE_KEY = Key('day-hero-picture');

/// Links a calendar tile with the preview of the day editor it opens.
Object dayHeroTag(int monthId, LocalDate day) => 'day-$monthId-$day';

/// Flies the calendar tile both ways. A filled day flies as its still, framed like the video
/// and as sharp as the preview it turns into, so it lands without a jump; an empty day flies
/// as the tile. It never opens a second video player.
Widget dayHeroShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  final tileContext = direction == HeroFlightDirection.push ? fromHeroContext : toHeroContext;
  final tile = tileContext.findAncestorWidgetOfExactType<DayTile>();
  final stillPath = tile?.stillPath;
  if (tile == null || stillPath == null) {
    return (tileContext.widget as Hero).child;
  }
  return _FlyingStill(stillPath: stillPath, cropX: tile.cropX);
}

/// Shows the part of a still the video keeps: a 9:16 crop at [cropX] is exactly what a
/// cover fit leaves of the still in a 9:16 box with this alignment.
Alignment stillAlignment(double? cropX) {
  return cropX == null ? Alignment.center : Alignment(cropX.clamp(0.0, 1.0) * 2 - 1, 0);
}

class _FlyingStill extends StatelessWidget {
  const _FlyingStill({required this.stillPath, required this.cropX});

  final String stillPath;
  final double? cropX;

  @override
  Widget build(BuildContext context) {
    final file = FileImage(File(stillPath));
    final colors = Theme.of(context).colorScheme;
    final alignment = stillAlignment(cropX);
    // The tile's small copy is decoded already; it stands in until the sharp one is.
    final small = Image(
      image: ResizeImage(file, height: TILE_DECODE_HEIGHT),
      fit: BoxFit.cover,
      alignment: alignment,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => ColoredBox(color: colors.surfaceContainerHighest),
    );
    // The tile and the preview share their corner radius.
    return ClipRRect(
      key: DAY_HERO_PICTURE_KEY,
      borderRadius: BorderRadius.circular(_TILE_RADIUS),
      child: Image(
        // The preview's own size, so the preview finds it decoded when the flight lands.
        image: ResizeImage(file, width: PREVIEW_DECODE_WIDTH),
        fit: BoxFit.cover,
        alignment: alignment,
        excludeFromSemantics: true,
        gaplessPlayback: true,
        frameBuilder: (context, picture, frame, _) => frame == null ? small : picture,
        errorBuilder: (_, _, _) => small,
      ),
    );
  }
}

/// One calendar day. A filled day is coloured by its status with a matching icon, or shows its
/// [stillPath] under a dark chip with the day number and icon; a "+N" badge shows unused moving
/// items, a "?" badge a chosen item whose date is a guess and a tick a day the parent has
/// checked. The other phases differ by more
/// than colour: open is dashed with a "+", left empty is plain with a "–", to come is faint.
/// Today gets a ring around it, outside the tile, so every tile keeps the same size.
class DayTile extends StatelessWidget {
  const DayTile({
    super.key,
    required this.heroTag,
    required this.dayOfMonth,
    required this.status,
    required this.phase,
    required this.spares,
    this.isToday = false,
    this.stillPath,
    this.cropX,
    this.dateUncertain = false,
    this.isChecked = false,
    required this.onTap,
  });

  final Object heroTag;
  final int dayOfMonth;
  final DayStatus status;
  final DayPhase phase;
  final int spares;
  final bool isToday;

  /// The chosen item's still; null, missing or unreadable shows the plain coloured tile.
  final String? stillPath;

  /// Where the video crops a wide item; the still shows the same side. Null centres it.
  final double? cropX;

  /// Whether the chosen item's date is a guess the parent hasn't confirmed yet.
  final bool dateUncertain;

  /// Whether the parent has looked at the day's clip or changed it.
  final bool isChecked;
  final VoidCallback onTap;

  /// Read out in the app's language: `4, borrowed, 1 spare, date uncertain, checked, today`.
  String semanticsLabel(AppLocalizations l10n) {
    final word = switch (phase) {
      DayPhase.filled => DayStatusColors.label(l10n, status),
      DayPhase.open => l10n.dayPhaseOpen,
      DayPhase.leftEmpty => l10n.dayPhaseLeftEmpty,
      DayPhase.toCome => l10n.dayPhaseToCome,
    };
    var label = l10n.daySemantics(dayOfMonth, word, spares);
    if (dateUncertain) {
      label = l10n.daySemanticsDateUncertain(label);
    }
    if (isChecked) {
      label = l10n.daySemanticsChecked(label);
    }
    return isToday ? l10n.daySemanticsToday(label) : label;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final scheme = theme.colorScheme;
    // Only a filled day has a status colour; the other phases are told apart by shape.
    final colors = phase == DayPhase.filled ? DayStatusColors.of(status, brightness) : null;
    final fill = switch (phase) {
      DayPhase.filled => colors?.fill ?? Colors.transparent,
      DayPhase.open => Colors.transparent,
      DayPhase.leftEmpty => scheme.surfaceContainerHigh,
      DayPhase.toCome => scheme.surfaceContainerLow,
    };
    final textColor = switch (phase) {
      DayPhase.filled => colors?.onFill ?? scheme.onSurface,
      DayPhase.open || DayPhase.leftEmpty => scheme.onSurface,
      DayPhase.toCome => scheme.onSurfaceVariant,
    };
    final iconColor = colors?.onFill ?? DayStatusColors.emptyBorder(brightness);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(_TILE_RADIUS));
    final plainLabel = Padding(
      padding: const EdgeInsets.all(_BADGE_INSET),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              '$dayOfMonth',
              style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
            ),
            if (phase == DayPhase.leftEmpty)
              Text(DAY_LEFT_EMPTY_MARK, style: TextStyle(color: textColor))
            else if (phase != DayPhase.toCome)
              Icon(DayStatusColors.icon(status), size: _TILE_ICON_SIZE, color: iconColor),
          ],
        ),
      ),
    );
    final still = stillPath;
    return Semantics(
      label: semanticsLabel(AppLocalizations.of(context)),
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: <Widget>[
          if (isToday) _todayRing(scheme.primary),
          Hero(
            tag: heroTag,
            flightShuttleBuilder: dayHeroShuttle,
            child: Material(
              color: fill,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: CustomPaint(
                foregroundPainter: phase == DayPhase.open
                    ? DashedBorderPainter(DayStatusColors.emptyBorder(brightness))
                    : null,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (still != null && colors != null) _still(still, plainLabel) else plainLabel,
                    if (spares > 0)
                      Positioned(
                        top: _BADGE_INSET,
                        right: _BADGE_INSET,
                        child: _SpareBadge(spares: spares),
                      ),
                    if (dateUncertain)
                      const Positioned(
                        top: _BADGE_INSET,
                        left: _BADGE_INSET,
                        child: DateUncertainBadge(key: DAY_DATE_UNCERTAIN_KEY),
                      ),
                    if (isChecked)
                      const Positioned(
                        right: _BADGE_INSET,
                        bottom: _BADGE_INSET,
                        child: _CheckedBadge(key: DAY_CHECKED_KEY),
                      ),
                    // On top, so the ripple shows over the still.
                    Material(
                      type: MaterialType.transparency,
                      child: InkWell(customBorder: shape, onTap: onTap),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _todayRing(Color color) {
    const outset = TODAY_RING_GAP + TODAY_RING_WIDTH;
    return Positioned(
      left: -outset,
      top: -outset,
      right: -outset,
      bottom: -outset,
      child: IgnorePointer(
        child: DecoratedBox(
          key: DAY_TODAY_RING_KEY,
          decoration: BoxDecoration(
            border: Border.all(color: color, width: TODAY_RING_WIDTH),
            borderRadius: BorderRadius.circular(_TILE_RADIUS + outset),
          ),
        ),
      ),
    );
  }

  /// Until the still is decoded, and when it can't be, the tile looks as it does without one.
  Widget _still(String path, Widget plainLabel) {
    return Image(
      key: DAY_STILL_KEY,
      image: ResizeImage(FileImage(File(path)), height: TILE_DECODE_HEIGHT),
      fit: BoxFit.cover,
      alignment: stillAlignment(cropX),
      excludeFromSemantics: true,
      frameBuilder: (context, picture, frame, _) {
        if (frame == null) {
          return plainLabel;
        }
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            picture,
            Align(
              alignment: Alignment.bottomLeft,
              child: _StillLabel(dayOfMonth: dayOfMonth, status: status),
            ),
          ],
        );
      },
      errorBuilder: (_, _, _) => KeyedSubtree(key: DAY_STILL_FAILED_KEY, child: plainLabel),
    );
  }
}

/// The day number and type icon on a dark chip: readable on any still, and it leaves the
/// still's own colours alone.
class _StillLabel extends StatelessWidget {
  const _StillLabel({required this.dayOfMonth, required this.status});

  final int dayOfMonth;
  final DayStatus status;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: DAY_STILL_LABEL_KEY,
      padding: const EdgeInsets.all(_BADGE_INSET),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: DayStatusColors.BADGE_FILL,
            borderRadius: BorderRadius.circular(_TILE_RADIUS),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _BADGE_INSET),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '$dayOfMonth',
                  style: const TextStyle(
                    color: DayStatusColors.BADGE_TEXT,
                    fontSize: _STILL_LABEL_FONT_SIZE,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Icon(
                  DayStatusColors.icon(status),
                  size: _STILL_LABEL_ICON_SIZE,
                  color: DayStatusColors.BADGE_TEXT,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SpareBadge extends StatelessWidget {
  const _SpareBadge({required this.spares});

  final int spares;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DayStatusColors.BADGE_FILL,
        borderRadius: BorderRadius.circular(_TILE_RADIUS),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: SPACE_XS),
        child: Text(
          '+$spares',
          style: const TextStyle(color: DayStatusColors.BADGE_TEXT, fontSize: _BADGE_FONT_SIZE),
        ),
      ),
    );
  }
}

/// The tick on a day the parent has checked; the white rim keeps it apart from green tiles.
class _CheckedBadge extends StatelessWidget {
  const _CheckedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _CHECK_SIZE,
      height: _CHECK_SIZE,
      decoration: BoxDecoration(
        color: DayStatusColors.CHECKED_FILL,
        shape: BoxShape.circle,
        border: Border.all(color: DayStatusColors.BADGE_TEXT),
      ),
      child: const Icon(Icons.check, size: _CHECK_ICON_SIZE, color: DayStatusColors.BADGE_TEXT),
    );
  }
}

/// The "?" on a tile whose item's date is a guess.
class DateUncertainBadge extends StatelessWidget {
  const DateUncertainBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DayStatusColors.BADGE_FILL,
        borderRadius: BorderRadius.circular(_TILE_RADIUS),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: SPACE_XS),
        child: Text(
          DATE_UNCERTAIN_MARK,
          style: TextStyle(
            color: DayStatusColors.BADGE_TEXT,
            fontSize: _BADGE_FONT_SIZE,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Dashed rounded outline of the open days.
class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _DASH_STROKE;
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(_TILE_RADIUS)));
    for (final metric in outline.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + _DASH_LENGTH), paint);
        distance += _DASH_LENGTH + _DASH_GAP;
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter oldDelegate) => oldDelegate.color != color;
}
