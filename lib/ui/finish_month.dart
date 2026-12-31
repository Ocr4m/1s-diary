import 'package:app/app/providers.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/formatting.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Asks whether to mark [summary]'s month as done, then does it; true when it is done.
///
/// Shared by the calendar's menu and the render screen's finish button, so both warn the same
/// way about what is deleted.
Future<bool> confirmAndMarkDone(BuildContext context, WidgetRef ref, MonthSummary summary) async {
  if (!await _confirmDone(context, summary)) {
    return false;
  }
  // Done deletes the media for good, so no undo may restore a month after it.
  await ref.read(undoWindowProvider.notifier).settle();
  await ref.read(monthRepositoryProvider).markDone(summary.id);
  ref.invalidate(monthPlanProvider(summary.id));
  ref.invalidate(monthsProvider(summary.childId));
  return true;
}

Future<bool> _confirmDone(BuildContext context, MonthSummary summary) async {
  final l10n = AppLocalizations.of(context);
  final locale = Localizations.localeOf(context).toLanguageTag();
  final storage = formatStorage(summary.storageBytes, locale: locale);
  final message = summary.outputPath != null
      ? l10n.monthMarkDoneWithVideoMessage(storage)
      : l10n.monthMarkDoneMessage(storage);
  // The render is deleted with the media, so an unsaved one would be lost for good.
  final videoNote = switch (summary.status) {
    MonthStatus.exported || MonthStatus.done => '',
    MonthStatus.rendered => ' ${l10n.monthVideoNotExported}',
    MonthStatus.draft => ' ${l10n.monthVideoNotRendered}',
  };
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        l10n.monthMarkDoneTitle(formatMonth(summary.year, summary.month, locale: locale)),
      ),
      content: Text('$message$videoNote'),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.monthMarkDone),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
