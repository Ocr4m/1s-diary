import 'dart:async';

import 'package:app/app/theme.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/clip_player.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

const Key RENDER_SCRUB_KEY = Key('render-scrub');
const Key RENDER_MUTE_KEY = Key('render-mute');
const Key RENDER_READY_KEY = Key('render-ready');

const double _PAUSE_ICON_SIZE = SPACE_XL * 2;
const double _PAUSE_SCRIM_ALPHA = 0.45;
const double _READY_SCRIM_ALPHA = 0.55;

/// Share of the ready message's time spent fading in, and again fading out.
const double _FADE_SHARE = 0.15;

/// The preview with the controls a parent expects of a video: tap it to pause or resume, a bar
/// to scrub, and a sound toggle. Muting is the screen's to keep, so it survives a new render.
class RenderControls extends StatelessWidget {
  const RenderControls({
    super.key,
    required this.player,
    required this.muted,
    required this.onToggleMute,
    required this.picture,
  });

  final ClipPlayer player;
  final bool muted;
  final VoidCallback onToggleMute;

  /// The video picture the tap target covers.
  final Widget picture;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: _tapToPause(context)),
          _bar(context),
        ],
      ),
    );
  }

  Widget _tapToPause(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final playing = player.isPlaying;
    return Semantics(
      button: true,
      label: playing ? l10n.renderPause : l10n.renderPlay,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => unawaited(_toggle()),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            picture,
            if (!playing)
              const Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color.fromRGBO(0, 0, 0, _PAUSE_SCRIM_ALPHA),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.play_arrow, size: _PAUSE_ICON_SIZE, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _bar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = player.duration.inMilliseconds;
    final at = player.position.inMilliseconds.clamp(0, total > 0 ? total : 0);
    return Row(
      children: <Widget>[
        IconButton(
          key: RENDER_MUTE_KEY,
          tooltip: muted ? l10n.renderUnmute : l10n.renderMute,
          icon: Icon(muted ? Icons.volume_off : Icons.volume_up),
          onPressed: onToggleMute,
        ),
        Expanded(
          child: Slider(
            key: RENDER_SCRUB_KEY,
            semanticFormatterCallback: (_) => l10n.renderScrub,
            value: at.toDouble(),
            max: total > 0 ? total.toDouble() : 1,
            onChanged: total > 0
                ? (value) => unawaited(_seek(Duration(milliseconds: value.round())))
                : null,
          ),
        ),
      ],
    );
  }

  Future<void> _toggle() async {
    try {
      await (player.isPlaying ? player.pause() : player.play());
    } on PlatformException catch (error) {
      debugPrint('Pausing or resuming the render preview failed: ${error.message}');
    }
  }

  Future<void> _seek(Duration target) async {
    try {
      await player.seekTo(target);
    } on PlatformException catch (error) {
      debugPrint('Scrubbing the render preview failed: ${error.message}');
    }
  }
}

/// A short celebration over the preview of a render that just finished: fades in, holds, fades
/// out over [duration], then calls [onDone]. Under reduced motion it just shows and disappears.
class ReadyMoment extends StatefulWidget {
  const ReadyMoment({
    super.key,
    required this.message,
    required this.duration,
    required this.onDone,
  });

  final String message;
  final Duration duration;
  final VoidCallback onDone;

  @override
  State<ReadyMoment> createState() => _ReadyMomentState();
}

class _ReadyMomentState extends State<ReadyMoment> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  Timer? _plainTimer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _plainTimer = Timer(widget.duration, widget.onDone);
    } else {
      unawaited(_controller.forward().whenComplete(widget.onDone));
    }
  }

  @override
  void dispose() {
    _plainTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plain = MediaQuery.disableAnimationsOf(context);
    final text = Text(
      widget.message,
      key: RENDER_READY_KEY,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white),
    );
    final banner = DecoratedBox(
      decoration: BoxDecoration(
        color: const Color.fromRGBO(0, 0, 0, _READY_SCRIM_ALPHA),
        borderRadius: BorderRadius.circular(RADIUS_L),
      ),
      child: Padding(padding: const EdgeInsets.all(SPACE_M), child: text),
    );
    return IgnorePointer(
      child: Center(
        child: plain
            ? banner
            : FadeTransition(
                opacity: TweenSequence<double>(<TweenSequenceItem<double>>[
                  TweenSequenceItem(tween: Tween<double>(begin: 0, end: 1), weight: _FADE_SHARE),
                  TweenSequenceItem(tween: ConstantTween<double>(1), weight: 1 - 2 * _FADE_SHARE),
                  TweenSequenceItem(tween: Tween<double>(begin: 1, end: 0), weight: _FADE_SHARE),
                ]).animate(_controller),
                child: banner,
              ),
      ),
    );
  }
}
