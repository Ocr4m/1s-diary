import 'package:app/app/theme.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const double _ILLUSTRATION_ICON_SIZE = 48;

/// Runs a tapped [action]. A failure is logged as [what] and the parent sees the localized
/// "That didn't work" on [context]'s screen instead of an error escaping unhandled; the details
/// only go to the log.
Future<void> runReportingFailure(
  BuildContext context,
  String what,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final message = AppLocalizations.of(context).actionFailed;
  try {
    await action();
  } on Exception catch (error) {
    // Broad on purpose, at this UI boundary only: drift reports a failed write in several
    // exception types, and each must end with a message rather than an unhandled error.
    debugPrint('$what failed: $error');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

/// A friendly "nothing here yet" with one clear next [action]. Sized to its content, so callers
/// centre it or put it into a scrolling column.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, this.icon, required this.title, required this.message, this.action});

  /// Left out where [action] brings its own pictures.
  final IconData? icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final icon = this.icon;
    final action = this.action;
    return Padding(
      padding: const EdgeInsets.all(SPACE_L),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            DecoratedBox(
              decoration: BoxDecoration(color: colors.primaryContainer, shape: BoxShape.circle),
              child: Padding(
                padding: const EdgeInsets.all(SPACE_L),
                child: Icon(icon, size: _ILLUSTRATION_ICON_SIZE, color: colors.onPrimaryContainer),
              ),
            ),
            const SizedBox(height: SPACE_L),
          ],
          Text(title, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: SPACE_S),
          Text(
            message,
            style: theme.textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...<Widget>[const SizedBox(height: SPACE_L), action],
        ],
      ),
    );
  }
}

/// Fills a screen's body with [child] centred, scrolling when it doesn't fit.
class CenteredScroll extends StatelessWidget {
  const CenteredScroll({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: CONTENT_MAX_WIDTH),
          child: child,
        ),
      ),
    );
  }
}

/// Fades [child] in once when it first appears. Semantics stay on throughout, so screen readers
/// never wait for the animation.
class FadeIn extends StatelessWidget {
  const FadeIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: FADE_IN_DURATION,
      curve: Curves.easeOut,
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, alwaysIncludeSemantics: true, child: child),
      child: child,
    );
  }
}

/// A plain failure message with a Retry button; the details go to the log, never on screen.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CenteredScroll(
      child: Padding(
        padding: const EdgeInsets.all(SPACE_L),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.error_outline,
              size: _ILLUSTRATION_ICON_SIZE,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: SPACE_M),
            Text(message, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: SPACE_L),
            FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(AppLocalizations.of(context).commonRetry),
            ),
          ],
        ),
      ),
    );
  }
}
