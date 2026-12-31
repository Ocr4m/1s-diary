import 'dart:io';
import 'dart:math' as math;

import 'package:app/domain/second_picker.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

const int MILLIS_PER_SECOND = 1000;
const double FILMSTRIP_FRAME_HEIGHT = 56;
const double ACTIVITY_BAR_HEIGHT = 24;
const double _STRIP_TO_BAR_GAP = 2;

/// Drag positions land on this grid, fine enough to aim and coarse enough to read.
const int START_SNAP_MS = 50;

/// How far one screen-reader increase or decrease moves the window.
const int SEMANTICS_STEP_MS = 250;

const Color WINDOW_COLOR = Color(0xFFFFD600);
const Color ACTIVITY_COLOR = Color(0xFFFF9800);
const double _WINDOW_BORDER_WIDTH = 3;
const double _WINDOW_FILL_ALPHA = 0.2;
const double _CORNER_RADIUS = 4;
const double _BASELINE_STROKE = 1;
const double _BASELINE_ALPHA = 0.6;

const Key ACTIVITY_BAR_KEY = Key('activity-bar');

/// A clip's frames with a draggable yellow one-second window and its loudness bar below.
///
/// Reports the new start once a drag ends; without [onChanged] the window stays put.
class FilmstripWindow extends StatefulWidget {
  const FilmstripWindow({
    super.key,
    required this.durationMs,
    required this.startMs,
    required this.scores,
    required this.framePaths,
    required this.onChanged,
  });

  final int durationMs;
  final int startMs;

  /// `SCORE_SAMPLES_PER_SECOND` loudness samples per second in 0..1; may be empty.
  final List<double> scores;

  /// Evenly spaced frames in time order; empty shows a plain strip.
  final List<String> framePaths;
  final ValueChanged<int>? onChanged;

  @override
  State<FilmstripWindow> createState() => _FilmstripWindowState();
}

class _FilmstripWindowState extends State<FilmstripWindow> {
  double _dragOriginX = 0;
  int _dragOriginMs = 0;

  /// Where the window is while a drag runs; null otherwise.
  int? _draggedMs;

  int get _maxStartMs => math.max(0, widget.durationMs - CLIP_MS);

  /// Clips shorter than a second fill the whole strip.
  int get _spanMs => math.max(widget.durationMs, CLIP_MS);

  bool get _canDrag => widget.onChanged != null && _maxStartMs > 0;

  int get _shownMs => _draggedMs ?? clampStartMs(widget.startMs, widget.durationMs);

  int _snapped(double milliseconds) {
    final snapped = (milliseconds / START_SNAP_MS).round() * START_SNAP_MS;
    return snapped.clamp(0, _maxStartMs);
  }

  void _startDrag(DragStartDetails details) {
    setState(() {
      _dragOriginX = details.localPosition.dx;
      _dragOriginMs = _shownMs;
      _draggedMs = _shownMs;
    });
  }

  void _updateDrag(DragUpdateDetails details, double width) {
    final movedMs = (details.localPosition.dx - _dragOriginX) / width * _spanMs;
    final next = _snapped(_dragOriginMs + movedMs);
    // One tick per whole second crossed, not per 50 ms step, which would buzz.
    final previous = _draggedMs;
    if (previous != null && previous ~/ MILLIS_PER_SECOND != next ~/ MILLIS_PER_SECOND) {
      hapticSelect();
    }
    setState(() => _draggedMs = next);
  }

  void _endDrag() {
    final dragged = _draggedMs;
    setState(() => _draggedMs = null);
    if (dragged != null && dragged != widget.startMs) {
      widget.onChanged?.call(dragged);
    }
  }

  void _nudge(int deltaMs) {
    final next = _snapped((widget.startMs + deltaMs).toDouble());
    if (next != widget.startMs) {
      widget.onChanged?.call(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final strip = _strip(context, width);
        final locale = Localizations.localeOf(context).toLanguageTag();
        return Semantics(
          slider: true,
          label: AppLocalizations.of(context).dayChosenSecond,
          value: formatSeconds(_shownMs, locale: locale),
          increasedValue: formatSeconds(
            _snapped((_shownMs + SEMANTICS_STEP_MS).toDouble()),
            locale: locale,
          ),
          decreasedValue: formatSeconds(
            _snapped((_shownMs - SEMANTICS_STEP_MS).toDouble()),
            locale: locale,
          ),
          onIncrease: _canDrag ? () => _nudge(SEMANTICS_STEP_MS) : null,
          onDecrease: _canDrag ? () => _nudge(-SEMANTICS_STEP_MS) : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Positions are measured from the touch-down point, so the touch slop isn't lost.
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: _canDrag ? _startDrag : null,
            onHorizontalDragUpdate: _canDrag ? (details) => _updateDrag(details, width) : null,
            onHorizontalDragEnd: _canDrag ? (_) => _endDrag() : null,
            onHorizontalDragCancel: _canDrag ? () => setState(() => _draggedMs = null) : null,
            child: strip,
          ),
        );
      },
    );
  }

  Widget _strip(BuildContext context, double width) {
    final windowWidth = width * CLIP_MS / _spanMs;
    final windowLeft = width * _shownMs / _spanMs;
    return SizedBox(
      width: width,
      height: FILMSTRIP_FRAME_HEIGHT + _STRIP_TO_BAR_GAP + ACTIVITY_BAR_HEIGHT,
      child: Stack(
        children: <Widget>[
          Column(
            children: <Widget>[
              _frames(context),
              const SizedBox(height: _STRIP_TO_BAR_GAP),
              SizedBox(
                height: ACTIVITY_BAR_HEIGHT,
                width: double.infinity,
                child: CustomPaint(
                  key: ACTIVITY_BAR_KEY,
                  painter: ActivityBarPainter(
                    scores: widget.scores,
                    durationMs: _spanMs,
                    color: ACTIVITY_COLOR,
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            left: windowLeft,
            top: 0,
            bottom: 0,
            width: windowWidth,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: WINDOW_COLOR.withValues(alpha: _WINDOW_FILL_ALPHA),
                  border: Border.all(color: WINDOW_COLOR, width: _WINDOW_BORDER_WIDTH),
                  borderRadius: BorderRadius.circular(_CORNER_RADIUS),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _frames(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(_CORNER_RADIUS),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: SizedBox(
          height: FILMSTRIP_FRAME_HEIGHT,
          width: double.infinity,
          child: Row(
            children: <Widget>[
              for (final path in widget.framePaths)
                Expanded(
                  child: Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    height: FILMSTRIP_FRAME_HEIGHT,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One bar per score sample, placed by time; a baseline keeps silent clips visibly flat.
class ActivityBarPainter extends CustomPainter {
  const ActivityBarPainter({required this.scores, required this.durationMs, required this.color});

  final List<double> scores;
  final int durationMs;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final baseline = Paint()
      ..color = color.withValues(alpha: _BASELINE_ALPHA)
      ..strokeWidth = _BASELINE_STROKE;
    final baselineY = size.height - _BASELINE_STROKE / 2;
    canvas.drawLine(Offset(0, baselineY), Offset(size.width, baselineY), baseline);
    if (durationMs <= 0) {
      return;
    }
    final bar = Paint()..color = color;
    final sampleWidth = size.width * SCORE_SAMPLE_MS / durationMs;
    for (var index = 0; index < scores.length; index++) {
      final left = index * sampleWidth;
      final score = scores[index];
      if (left >= size.width) {
        break;
      }
      // Also skips NaN, which compares false.
      if (!(score > 0)) {
        continue;
      }
      final height = size.height * math.min(score, 1.0);
      canvas.drawRect(
        Rect.fromLTRB(
          left,
          size.height - height,
          math.min(left + sampleWidth, size.width),
          size.height,
        ),
        bar,
      );
    }
  }

  @override
  bool shouldRepaint(ActivityBarPainter oldDelegate) {
    return oldDelegate.scores != scores ||
        oldDelegate.durationMs != durationMs ||
        oldDelegate.color != color;
  }
}
