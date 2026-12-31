import 'dart:async';
import 'dart:math' as math;

import 'package:app/app/providers.dart';
import 'package:app/app/theme.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/states.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The one-time tips, by the id the settings remember them under.
abstract final class TipIds {
  /// V2: the tip took over the legend's explanation, so a parent who dismissed the earlier
  /// text sees it once more.
  static const String CALENDAR = 'calendarV2';
  static const String CROP_DRAG = 'cropDrag';

  /// V2: the tip took over the filmstrip's explanation, so a parent who dismissed the earlier
  /// text sees it once more.
  static const String DAY_EDITOR = 'dayEditorV2';
  static const String RECEIVE = 'receive';
  static const String UNCERTAIN_DATE = 'uncertainDate';
}

const double _BUBBLE_MAX_WIDTH = 320;
const double _BUBBLE_GAP = SPACE_XS;
const double _BUBBLE_EDGE = SPACE_M;
const double _BUBBLE_ELEVATION = 6;

/// Which tip bubble is on screen, so only one shows at a time; null when none is.
class VisibleTip extends Notifier<Object?> {
  @override
  Object? build() => null;

  /// Makes [owner] the visible tip unless another one is.
  void claim(Object owner) {
    if (state == null) {
      state = owner;
    }
  }

  void release(Object owner) {
    // A tip leaving with its screen may outlive the app's provider container in tests.
    if (ref.mounted && state == owner) {
      state = null;
    }
  }
}

final visibleTipProvider = NotifierProvider<VisibleTip, Object?>(VisibleTip.new);

/// Shows [message] in a bubble next to [child] until the parent taps "Got it", once ever per
/// [tipId]. Only one tip shows at a time, and only while [child]'s screen is on top; a waiting
/// tip shows when the visible one is dismissed. [enabled] false keeps the tip back, e.g. on a
/// day page that is not the shown one.
class TipBubble extends ConsumerStatefulWidget {
  const TipBubble({
    super.key,
    required this.tipId,
    required this.message,
    required this.child,
    this.enabled = true,
  });

  final String tipId;
  final String message;
  final Widget child;
  final bool enabled;

  @override
  ConsumerState<TipBubble> createState() => _TipBubbleState();
}

class _TipBubbleState extends ConsumerState<TipBubble> {
  final OverlayPortalController _portal = OverlayPortalController();

  /// Kept for [dispose], where `ref` can no longer be used.
  late final VisibleTip _visibleTip;
  bool _wanted = false;
  bool _dismissed = false;
  bool _syncScheduled = false;

  @override
  void initState() {
    super.initState();
    _visibleTip = ref.read(visibleTipProvider.notifier);
    // The overlay child is always there; it is empty unless this tip is the visible one.
    _portal.show();
  }

  @override
  void dispose() {
    final visibleTip = _visibleTip;
    // Providers can't change while the tree is being torn down; a waiting tip shows after.
    scheduleMicrotask(() => visibleTip.release(this));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(visibleTipProvider);
    final seen = ref.watch(appSettingsProvider).isTipSeen(widget.tipId);
    // Subscribes too: the tip gives way to a screen pushed on top and comes back after it.
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    _wanted = widget.enabled && onTop && !seen && !_dismissed;
    final owns = identical(owner, this);
    if ((_wanted && owner == null) || (!_wanted && owns)) {
      _scheduleSync();
    }
    final shown = _wanted && owns;
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: (context, info) {
        if (!shown) {
          return const SizedBox.shrink();
        }
        final anchor = MatrixUtils.transformRect(
          info.childPaintTransform,
          Offset.zero & info.childSize,
        );
        return CustomSingleChildLayout(
          delegate: _BubblePosition(anchor: anchor, safeArea: MediaQuery.paddingOf(context)),
          child: FadeIn(
            child: _Bubble(message: widget.message, onGotIt: _dismiss),
          ),
        );
      },
      child: widget.child,
    );
  }

  /// Claims or releases the visible tip after this frame: providers can't change during build.
  void _scheduleSync() {
    if (_syncScheduled) {
      return;
    }
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) {
        return;
      }
      if (_wanted) {
        _visibleTip.claim(this);
      } else {
        _visibleTip.release(this);
      }
    });
  }

  Future<void> _dismiss() async {
    setState(() => _dismissed = true);
    _visibleTip.release(this);
    try {
      await ref.read(appSettingsProvider).setTipSeen(widget.tipId);
    } on PlatformException catch (error) {
      // Only costs showing the tip once more on the next visit.
      debugPrint('Remembering tip ${widget.tipId} failed: ${error.message}');
    }
  }
}

/// Puts the bubble below its anchor, or above it when there is no room below, inside the
/// screen's safe area.
class _BubblePosition extends SingleChildLayoutDelegate {
  const _BubblePosition({required this.anchor, required this.safeArea});

  final Rect anchor;
  final EdgeInsets safeArea;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = constraints.maxWidth - safeArea.horizontal - 2 * _BUBBLE_EDGE;
    return BoxConstraints(
      maxWidth: math.max(0, math.min(_BUBBLE_MAX_WIDTH, room)),
      maxHeight: constraints.maxHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = safeArea.left + _BUBBLE_EDGE;
    final right = math.max(left, size.width - safeArea.right - _BUBBLE_EDGE - childSize.width);
    final top = safeArea.top + _BUBBLE_EDGE;
    final bottom = math.max(top, size.height - safeArea.bottom - _BUBBLE_EDGE - childSize.height);
    final below = anchor.bottom + _BUBBLE_GAP;
    final above = anchor.top - _BUBBLE_GAP - childSize.height;
    final double y;
    if (below <= bottom) {
      y = below;
    } else if (above >= top) {
      y = above;
    } else {
      y = below.clamp(top, bottom);
    }
    return Offset((anchor.center.dx - childSize.width / 2).clamp(left, right), y);
  }

  @override
  bool shouldRelayout(_BubblePosition oldDelegate) {
    return anchor != oldDelegate.anchor || safeArea != oldDelegate.safeArea;
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.onGotIt});

  final String message;
  final VoidCallback onGotIt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: colors.primaryContainer,
        elevation: _BUBBLE_ELEVATION,
        borderRadius: BorderRadius.circular(RADIUS_L),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(SPACE_M, SPACE_M, SPACE_S, SPACE_XS),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: SPACE_S),
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(color: colors.onPrimaryContainer),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: onGotIt,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.onPrimaryContainer,
                    textStyle: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  child: Text(AppLocalizations.of(context).tipGotIt),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
