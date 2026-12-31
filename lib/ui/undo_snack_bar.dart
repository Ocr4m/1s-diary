import 'dart:async';

import 'package:app/app/undo_window.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shows [message] about the action [UndoWindow] just performed, with an Undo for as long as
/// its window lasts. The snack bar leaves early when the window ends early, e.g. because a share
/// or another action settled it, so its Undo is never shown for an action that can't be undone.
void showUndoSnackBar(BuildContext context, WidgetRef ref, String message) {
  final window = ref.read(undoWindowProvider.notifier);
  final entry = window.pendingEntry;
  final l10n = AppLocalizations.of(context);
  // Taken now: the screen that showed it may be gone by the time Undo is tapped, e.g. after
  // a discard went back to home.
  final messenger = ScaffoldMessenger.of(context)
    ..clearSnackBars()
    // At once rather than animated: this one must be the current snack bar right away, since
    // only that one can be hidden when the window ends.
    ..removeCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      // No duration: a snack bar with an action stays until hidden, and the window hides it when
      // it ends, through [_UndoMessage].
      content: entry == null ? Text(message) : _UndoMessage(entry: entry, message: message),
      action: entry == null
          ? null
          : SnackBarAction(
              label: l10n.commonUndo,
              onPressed: () => unawaited(_undo(window, entry, messenger, l10n.actionFailed)),
            ),
    ),
  );
}

Future<void> _undo(
  UndoWindow window,
  int entry,
  ScaffoldMessengerState messenger,
  String failedMessage,
) async {
  try {
    await window.undo(entry: entry);
  } on Exception catch (error) {
    // Broad on purpose, at this UI boundary only: restoring writes several tables, which drift
    // fails in several exception types. The action stays applied, so the parent only needs to
    // know the undo didn't work.
    debugPrint('Undoing an action failed: $error');
    if (messenger.mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failedMessage)));
    }
  }
}

/// The snack bar's text; hides the snack bar once [entry] can no longer be undone. Only the
/// current snack bar is built, so hiding the current one hides this one.
class _UndoMessage extends ConsumerStatefulWidget {
  const _UndoMessage({required this.entry, required this.message});

  final int entry;
  final String message;

  @override
  ConsumerState<_UndoMessage> createState() => _UndoMessageState();
}

class _UndoMessageState extends ConsumerState<_UndoMessage> {
  @override
  void initState() {
    super.initState();
    // The window may have ended before this snack bar got its turn.
    WidgetsBinding.instance.addPostFrameCallback((_) => _hideWhenOver());
  }

  void _hideWhenOver() {
    if (mounted && ref.read(undoWindowProvider.notifier).pendingEntry != widget.entry) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(undoWindowProvider, (_, _) => _hideWhenOver());
    return Text(widget.message);
  }
}
