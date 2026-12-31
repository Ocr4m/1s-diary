import 'package:app/app/theme.dart';
import 'package:app/domain/month_progress.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// One child's month in a word: where it stands, so the card needs no numbers to be read.
///
/// Only the finished states are tinted; the others stay quiet so the card does not shout.
class MonthStatePill extends StatelessWidget {
  const MonthStatePill({super.key, required this.state, required this.openDays});

  final ChildMonthState state;

  /// Used by [ChildMonthState.daysOpen] only.
  final int openDays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final finished = state == ChildMonthState.shared || state == ChildMonthState.done;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: finished ? colors.secondaryContainer : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(RADIUS_L),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: SPACE_S + SPACE_XS, vertical: SPACE_XS),
        // "Shared ✓" would be read as "Shared check mark", so the spoken label drops the tick.
        child: Semantics(
          label: _spoken(AppLocalizations.of(context)),
          excludeSemantics: true,
          child: Text(
            _label(AppLocalizations.of(context)),
            style: theme.textTheme.labelMedium?.copyWith(
              color: finished ? colors.onSecondaryContainer : colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  String _spoken(AppLocalizations l10n) {
    return state == ChildMonthState.shared ? l10n.pillSharedSpoken : _label(l10n);
  }

  String _label(AppLocalizations l10n) {
    return switch (state) {
      ChildMonthState.done => l10n.pillDone,
      ChildMonthState.shared => l10n.pillShared,
      ChildMonthState.rendered => l10n.pillRendered,
      ChildMonthState.readyToRender => l10n.pillReadyToRender,
      ChildMonthState.daysOpen => l10n.pillDaysOpen(openDays),
      ChildMonthState.allFilled => l10n.pillAllFilled,
    };
  }
}
