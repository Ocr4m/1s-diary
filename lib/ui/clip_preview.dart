import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:app/app/providers.dart';
import 'package:app/app/theme.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/portrait_crop.dart';
import 'package:app/domain/second_picker.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/clip_player.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

const Key PREVIEW_VIEW_KEY = Key('preview-view');
const Key PREVIEW_STILL_KEY = Key('preview-still');
const Key CROP_FRAME_KEY = Key('crop-frame');

/// Stills are decoded at most this wide; the preview is never wider on a phone.
const int PREVIEW_DECODE_WIDTH = 1080;

/// The preview plays with sound: hearing the second helps to choose it.
const double PREVIEW_VOLUME = 1;

/// How early the loop jumps back before the second's end. video_player polls the position only
/// every 100 ms, so without a margin a poll could overshoot the end by that much, and past the
/// file's end the polled position never arrives at all (it is clamped, or the player wraps).
const int LOOP_POLL_MARGIN_MS = 120;

/// The loop never jumps back sooner than this after its start, so a short clip still shows
/// something; a clip no longer than [LOOP_POLL_MARGIN_MS] is looped by the player alone.
const int MIN_LOOP_WINDOW_MS = 200;

/// How far a screen reader's increase or decrease moves the crop, as a share of its travel; the
/// drag that frames the picture needs a gesture screen reader users may not have.
const double CROP_SEMANTIC_STEP = 0.1;

const double _PREVIEW_RADIUS = RADIUS_S;
const double _OUTSIDE_CROP_ALPHA = 0.55;
const double _CROP_FRAME_STROKE = 2;

/// Loops [startMs]'s second of a moving item, or shows a photo's still. A still also stands in
/// while the video loads, when its file is gone or when it can't be played.
class ClipPreview extends ConsumerStatefulWidget {
  const ClipPreview({
    super.key,
    required this.item,
    required this.startMs,
    this.cropX,
    this.playing = true,
    this.showCropOnly = false,
    this.onCropDrag,
    this.onCropDragEnd,
  });

  final MediaItem item;
  final int startMs;

  /// Draws the 9:16 output frame at this position when the output cuts the item's sides (see
  /// [needsHorizontalCrop]); null shows the picture without a frame.
  final double? cropX;

  /// False shows the still and holds no player, e.g. for a day page that is being swiped away.
  final bool playing;

  /// Shows only what the 9:16 output keeps of an item it crops at the sides, at [cropX], so the
  /// preview looks like the video will; an item it does not crop shows whole.
  final bool showCropOnly;

  /// With [showCropOnly], a horizontal drag moves the picture under the 9:16 box and reports the
  /// new crop position while the finger moves.
  final ValueChanged<double>? onCropDrag;

  /// With [showCropOnly], the crop position a drag ended on, to be saved.
  final ValueChanged<double>? onCropDragEnd;

  @override
  ConsumerState<ClipPreview> createState() => _ClipPreviewState();
}

class _ClipPreviewState extends ConsumerState<ClipPreview> {
  ClipPlayer? _player;
  bool _ready = false;

  /// Numbers the restarts; only the newest one may play or end the restart, so a restart from a
  /// drag supersedes a loop restart that is still seeking.
  int _restartGeneration = 0;

  /// A restart is seeking; positions reported meanwhile are stale.
  bool _restarting = false;

  /// The crop position while the picture is being dragged; null otherwise.
  double? _draggedCropX;

  /// The page this preview is on, watched so the video steps aside while the page moves.
  ModalRoute<Object?>? _route;
  NavigatorState? _navigator;

  /// The page stands still: no opening, closing, back gesture or page on its way over it.
  /// Android draws the video above the app, so it ignores the page's fade and would linger
  /// on top while the page leaves; the still in its place moves and fades with the page.
  bool _pageSettled = true;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void didUpdateWidget(ClipPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.key != widget.item.key) {
      _draggedCropX = null;
    }
    if (oldWidget.item.key != widget.item.key || oldWidget.playing != widget.playing) {
      _close();
      _open();
    } else if (oldWidget.startMs != widget.startMs && _ready) {
      unawaited(_restart());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (identical(route, _route)) {
      return;
    }
    _unwatchPage();
    _route = route;
    _navigator = route?.navigator;
    route?.animation?.addStatusListener(_onPageStatus);
    route?.secondaryAnimation?.addStatusListener(_onPageStatus);
    _navigator?.userGestureInProgressNotifier.addListener(_onPageMoved);
    _pageSettled = _isPageSettled();
  }

  void _unwatchPage() {
    _route?.animation?.removeStatusListener(_onPageStatus);
    _route?.secondaryAnimation?.removeStatusListener(_onPageStatus);
    _navigator?.userGestureInProgressNotifier.removeListener(_onPageMoved);
  }

  bool _isPageSettled() {
    final route = _route;
    if (route == null) {
      return true;
    }
    final opened = route.animation?.status ?? AnimationStatus.completed;
    final covered = route.secondaryAnimation?.status ?? AnimationStatus.dismissed;
    final gesture = _navigator?.userGestureInProgress ?? false;
    return opened == AnimationStatus.completed && covered == AnimationStatus.dismissed && !gesture;
  }

  void _onPageStatus(AnimationStatus _) => _onPageMoved();

  void _onPageMoved() {
    final settled = _isPageSettled();
    if (settled != _pageSettled && mounted) {
      setState(() => _pageSettled = settled);
    }
  }

  @override
  void dispose() {
    _unwatchPage();
    _close();
    super.dispose();
  }

  void _open() {
    final videoPath = widget.item.videoPath;
    if (!widget.playing || !widget.item.isMoving || videoPath == null) {
      return;
    }
    final player = ref.read(clipPlayerFactoryProvider)(videoPath);
    if (player == null) {
      return;
    }
    _player = player;
    unawaited(_start(player));
  }

  Future<void> _start(ClipPlayer player) async {
    try {
      await player.initialize();
      await player.setVolume(PREVIEW_VOLUME);
      // The player itself wraps at the file's end, so it never reaches its ENDED state, which
      // video_player answers with its own pause and seek to the end, racing our restart.
      await player.setLooping(true);
    } on PlatformException catch (error) {
      _fallBackToStill(player, error);
      return;
    }
    // Whoever replaced or closed the player meanwhile has disposed it.
    if (!identical(_player, player)) {
      return;
    }
    player.addListener(_loopAtTheEndOfTheSecond);
    await _restart();
    if (identical(_player, player)) {
      setState(() => _ready = true);
    }
  }

  /// Disposes the player; the one who clears [_player] owns its disposal.
  void _close() {
    final player = _player;
    if (player == null) {
      return;
    }
    _player = null;
    _ready = false;
    _restarting = false;
    player.removeListener(_loopAtTheEndOfTheSecond);
    unawaited(player.dispose());
  }

  void _fallBackToStill(ClipPlayer player, PlatformException error) {
    debugPrint('Cannot preview ${widget.item.filename}: ${error.message ?? error.code}');
    if (identical(_player, player)) {
      setState(_close);
    }
  }

  void _loopAtTheEndOfTheSecond() {
    final player = _player;
    if (player == null || _restarting) {
      return;
    }
    final durationMs = player.duration.inMilliseconds;
    final positionMs = player.position.inMilliseconds;
    final startMs = _loopStartMs(durationMs);
    final loopEndMs = _loopEndMs(startMs, durationMs);
    // Before the start: the player wrapped at the file's end.
    final wrapped = positionMs < startMs;
    if (wrapped || (loopEndMs != null && positionMs >= loopEndMs)) {
      unawaited(_restart());
    }
  }

  /// The chosen start, kept inside the file: it can be a little shorter than its metadata said,
  /// and a start past its end would loop forever.
  int _loopStartMs(int durationMs) {
    if (durationMs <= 0) {
      return widget.startMs;
    }
    return math.max(0, math.min(widget.startMs, durationMs - CLIP_MS));
  }

  /// Position at which to jump back to [startMs]; null leaves the looping to the player.
  int? _loopEndMs(int startMs, int durationMs) {
    final endMs = durationMs > 0 ? math.min(startMs + CLIP_MS, durationMs) : startMs + CLIP_MS;
    final windowMs = endMs - startMs;
    if (windowMs <= LOOP_POLL_MARGIN_MS) {
      return null;
    }
    final shortestMs = math.min(windowMs, MIN_LOOP_WINDOW_MS);
    return startMs + math.max(windowMs - LOOP_POLL_MARGIN_MS, shortestMs);
  }

  Future<void> _restart() async {
    final player = _player;
    if (player == null) {
      return;
    }
    final generation = ++_restartGeneration;
    _restarting = true;
    try {
      await player.seekTo(Duration(milliseconds: _loopStartMs(player.duration.inMilliseconds)));
      // A newer restart seeks again and plays itself.
      if (generation != _restartGeneration || !identical(_player, player)) {
        return;
      }
      await player.play();
    } on PlatformException catch (error) {
      _fallBackToStill(player, error);
    } finally {
      if (generation == _restartGeneration) {
        _restarting = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    if (widget.showCropOnly && needsHorizontalCrop(item.width, item.height)) {
      return _croppable(context);
    }
    final cropX = widget.cropX;
    return AspectRatio(
      aspectRatio: item.width > 0 && item.height > 0 ? item.width / item.height : PORTRAIT_ASPECT,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_PREVIEW_RADIUS),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            _picture(context),
            if (cropX != null && needsHorizontalCrop(item.width, item.height))
              CustomPaint(
                key: CROP_FRAME_KEY,
                painter: CropFramePainter(
                  portraitCrop(width: item.width, height: item.height, cropX: cropX),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _picture(BuildContext context) {
    final player = _player;
    if (player == null || !_ready || !_pageSettled) {
      return _still(context);
    }
    // The still stays underneath: the video's view is empty until its first frame arrives.
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        _still(context),
        KeyedSubtree(key: PREVIEW_VIEW_KEY, child: player.view()),
      ],
    );
  }

  bool get _canDrag => widget.onCropDrag != null || widget.onCropDragEnd != null;

  double get _shownCropX => _draggedCropX ?? widget.cropX ?? CENTER_CROP_X;

  /// The 9:16 box with the part of the picture the output keeps; draggable when asked for.
  Widget _croppable(BuildContext context) {
    final item = widget.item;
    final crop = portraitCrop(width: item.width, height: item.height, cropX: _shownCropX);
    final framed = AspectRatio(
      aspectRatio: PORTRAIT_ASPECT,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_PREVIEW_RADIUS),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final pictureWidth = constraints.maxWidth / crop.width;
            // The whole picture is laid out at its own aspect and shifted, and the box clips it:
            // the video is a platform view, so the still and the video take the same plain
            // layout and the one clip above, rather than a transform.
            return Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  left: -crop.left * pictureWidth,
                  top: 0,
                  bottom: 0,
                  width: pictureWidth,
                  child: _picture(context),
                ),
              ],
            );
          },
        ),
      ),
    );
    if (!_canDrag) {
      return framed;
    }
    final percent = NumberFormat.percentPattern(Localizations.localeOf(context).toLanguageTag());
    final increased = _nudged(CROP_SEMANTIC_STEP);
    final decreased = _nudged(-CROP_SEMANTIC_STEP);
    return Semantics(
      container: true,
      slider: true,
      label: AppLocalizations.of(context).dayCropPosition,
      // Says what the visible "Drag to frame" chip says, which is left out of the reading.
      hint: AppLocalizations.of(context).dayDragToFrame,
      value: percent.format(_shownCropX),
      increasedValue: percent.format(increased),
      decreasedValue: percent.format(decreased),
      onIncrease: () => widget.onCropDragEnd?.call(increased),
      onDecrease: () => widget.onCropDragEnd?.call(decreased),
      child: GestureDetector(
        // The increase and decrease above stand in for the drag; the drag's own scroll actions
        // would compete with the pages' swipe for a screen reader.
        excludeFromSemantics: true,
        onHorizontalDragStart: (_) => setState(() => _draggedCropX = _shownCropX),
        onHorizontalDragUpdate: _onCropDragUpdate,
        onHorizontalDragEnd: (_) => _onCropDragEnd(),
        onHorizontalDragCancel: () => setState(() => _draggedCropX = null),
        child: framed,
      ),
    );
  }

  double _nudged(double step) => (_shownCropX + step).clamp(0.0, 1.0);

  void _onCropDragUpdate(DragUpdateDetails details) {
    final item = widget.item;
    final cropX = cropAfterDrag(
      cropX: _shownCropX,
      dx: details.primaryDelta ?? details.delta.dx,
      previewWidth: context.size?.width ?? 0,
      width: item.width,
      height: item.height,
    );
    setState(() => _draggedCropX = cropX);
    widget.onCropDrag?.call(cropX);
  }

  void _onCropDragEnd() {
    final cropX = _draggedCropX;
    setState(() => _draggedCropX = null);
    if (cropX != null) {
      widget.onCropDragEnd?.call(cropX);
    }
  }

  Widget _still(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Image(
      key: PREVIEW_STILL_KEY,
      image: ResizeImage(FileImage(File(widget.item.stillPath)), width: PREVIEW_DECODE_WIDTH),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => ColoredBox(
        color: colors.surfaceContainerHighest,
        child: Icon(Icons.image_not_supported_outlined, color: colors.onSurfaceVariant),
      ),
    );
  }
}

/// Darkens what the portrait output leaves out and outlines what it keeps.
class CropFramePainter extends CustomPainter {
  const CropFramePainter(this.crop);

  final NormalizedRect crop;

  @override
  void paint(Canvas canvas, Size size) {
    final kept = Rect.fromLTWH(
      crop.left * size.width,
      crop.top * size.height,
      crop.width * size.width,
      crop.height * size.height,
    );
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(kept);
    canvas.drawPath(outside, Paint()..color = Colors.black.withValues(alpha: _OUTSIDE_CROP_ALPHA));
    canvas.drawRect(
      kept.deflate(_CROP_FRAME_STROKE / 2),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = _CROP_FRAME_STROKE,
    );
  }

  @override
  bool shouldRepaint(CropFramePainter oldDelegate) => oldDelegate.crop != crop;
}
