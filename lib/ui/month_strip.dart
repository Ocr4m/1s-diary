import 'dart:io';

import 'package:app/app/theme.dart';
import 'package:app/domain/month_progress.dart';
import 'package:app/ui/day_tile.dart';
import 'package:material_ui/material_ui.dart';

/// Stills are decoded this high, just enough for a sharp cell: a month holds up to 31 of them.
/// By height, since a cell is upright and filled: by width, landscape stills would be blurry.
const int STRIP_DECODE_HEIGHT = 224;

const double STRIP_CELL_WIDTH = 36;
const double STRIP_CELL_HEIGHT = 48;
const double _CELL_GAP = SPACE_XS;
const double _LABEL_GAP = 2;
const double _DASH_WIDTH = 1.5;
const double _DASH_LENGTH = 4;
const double _DASH_GAP = 3;

/// Key of the cell for [day], its picture and its number, so tests can find it.
Key stripCellKey(int day) => Key('strip-cell-$day');

/// A month's days in one row, each numbered: stills for filled days, dashed boxes for open
/// ones and quiet boxes for days left empty on purpose.
///
/// A month is wider than a card, so the row scrolls; it opens at the newest days, since those
/// are what the parent is still working on, and the numbers say which days these are.
class MonthStrip extends StatelessWidget {
  const MonthStrip({super.key, required this.cells});

  /// Null while the month loads: the strip keeps its height, so the card does not jump.
  final List<StripCell>? cells;

  @override
  Widget build(BuildContext context) {
    final cells = this.cells;
    if (cells == null) {
      return const Visibility.maintain(
        visible: false,
        child: _StripCellView(cell: StripCell(day: 1, stillPath: null, phase: DayPhase.open)),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final cell in cells) ...<Widget>[
            _StripCellView(key: stripCellKey(cell.day), cell: cell),
            if (cell != cells.last) const SizedBox(width: _CELL_GAP),
          ],
        ],
      ),
    );
  }
}

class _StripCellView extends StatelessWidget {
  const _StripCellView({super.key, required this.cell});

  final StripCell cell;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(RADIUS_S / 2);
    // The cells are a picture of progress; the pill already says it in words.
    return ExcludeSemantics(
      child: SizedBox(
        width: STRIP_CELL_WIDTH,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: STRIP_CELL_WIDTH,
              height: STRIP_CELL_HEIGHT,
              child: _picture(colors, radius),
            ),
            const SizedBox(height: _LABEL_GAP),
            Text(
              '${cell.day}',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _picture(ColorScheme colors, BorderRadius radius) {
    return switch (cell.phase) {
      DayPhase.filled => ClipRRect(
        borderRadius: radius,
        child: _filled(cell.stillPath, colors.primaryContainer),
      ),
      DayPhase.open => CustomPaint(
        painter: _DashedBoxPainter(color: colors.outline, radius: radius),
      ),
      DayPhase.leftEmpty || DayPhase.toCome => DecoratedBox(
        decoration: BoxDecoration(color: colors.surfaceContainerHighest, borderRadius: radius),
      ),
    };
  }

  Widget _filled(String? path, Color placeholder) {
    final plain = ColoredBox(color: placeholder);
    if (path == null) {
      return plain;
    }
    return Image(
      image: ResizeImage(FileImage(File(path)), height: STRIP_DECODE_HEIGHT),
      fit: BoxFit.cover,
      alignment: stillAlignment(cell.cropX),
      excludeFromSemantics: true,
      frameBuilder: (context, picture, frame, _) => frame == null ? plain : picture,
      errorBuilder: (context, error, stackTrace) => plain,
    );
  }
}

class _DashedBoxPainter extends CustomPainter {
  const _DashedBoxPainter({required this.color, required this.radius});

  final Color color;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _DASH_WIDTH;
    final outline = Path()..addRRect(radius.toRRect(Offset.zero & size));
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += _DASH_LENGTH + _DASH_GAP) {
        canvas.drawPath(metric.extractPath(at, at + _DASH_LENGTH), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBoxPainter old) => old.color != color || old.radius != radius;
}
