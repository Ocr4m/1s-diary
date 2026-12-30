import 'dart:async';

import 'package:app/app/providers.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/data/months_snapshot.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long an action can be undone: long enough to read the message and tap Undo, short
/// enough that the files it freed don't wait long.
const Duration UNDO_WINDOW = Duration(seconds: 5);

/// One undoable action: its children's open months as they were before it, and the files it
/// freed, kept on disk so that restoring the months finds them.
typedef _Entry = ({int id, MonthsSnapshot snapshot, DeferredFiles files});

/// Lets the parent take back the last remove, clear, move or discard for [UNDO_WINDOW] instead
/// of confirming it first. The state is true while an action can be undone.
///
/// The action is written at once; only its freed files wait. So a process killed during the
/// window leaves the action applied, and the next start's sweeps delete those files. Every
/// step runs one after the other, so an entry is either restored or released, never both in the
/// wrong order: files are released only once nothing will restore their months any more.
class UndoWindow extends Notifier<bool> {
  _Entry? _pending;
  Timer? _timer;
  int _entries = 0;
  int _restores = 0;
  bool _restoring = false;

  /// Completes when the steps started so far are done.
  Future<void> _steps = Future<void>.value();

  @override
  bool build() {
    // A disposed container is a process that ends: nothing settles, as after a kill.
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
      _pending = null;
    });
    return false;
  }

  /// Names the action that can be undone now, so an Undo shown for one action never undoes a
  /// later one; null when none can.
  int? get pendingEntry => _pending?.id;

  /// Counts the undos that started restoring. A screen holding a plan it loaded before the
  /// count changed holds what the restore replaced: saving it would undo the undo. The count
  /// goes up before the restore writes and before the state turns false, so a listener of the
  /// state already sees the new count.
  int get restores => _restores;

  /// True from the moment [restores] goes up until the restore has written and the plans are
  /// invalidated. A screen opened meanwhile already reads the new count, yet the cached plan it
  /// gets is still the one the restore replaces, so it must count that plan as older.
  bool get restoring => _restoring;

  /// Completes once every step started so far is done, e.g. a restore that is still writing:
  /// a plan loaded afterwards has what it wrote.
  Future<void> whenIdle() => _inTurn(() async {});

  /// Runs [action] on a repository that keeps the files it frees, after ending any earlier
  /// window, and opens a new window to undo it. [childIds] are the children whose open months
  /// [action] may change: an undo puts all of their open months back.
  ///
  /// A failing [action] opens no window and rethrows; what it wrote before failing stays, and
  /// the files it freed are released.
  Future<T> perform<T>({
    required Set<int> childIds,
    required Future<T> Function(MonthRepository repository) action,
  }) {
    return _inTurn(() async {
      await _settlePending();
      final repository = ref.read(monthRepositoryProvider);
      final snapshot = await repository.snapshot(childIds);
      final deferred = repository.deferringFiles();
      var succeeded = false;
      final T result;
      try {
        result = await action(deferred.repository);
        succeeded = true;
      } finally {
        if (!succeeded) {
          await _release(deferred);
        }
      }
      _pending = (id: ++_entries, snapshot: snapshot, files: deferred);
      _timer = Timer(UNDO_WINDOW, () => unawaited(settle()));
      _setPending(true);
      return result;
    });
  }

  /// Puts the months back as they were before the pending action and reloads every screen;
  /// false when nothing can be undone any more, or when [entry] is given and is no longer the
  /// pending one. A failed restore leaves the action applied, releases its files and rethrows.
  Future<bool> undo({int? entry}) {
    return _inTurn(() async {
      if (_pending == null || (entry != null && entry != pendingEntry)) {
        return false;
      }
      _restores++;
      _restoring = true;
      try {
        final pending = _take()!;
        try {
          await ref.read(monthRepositoryProvider).restore(pending.snapshot);
        } finally {
          // After a restore the months use the files again, so the release keeps them.
          await _release(pending.files);
        }
        if (ref.mounted) {
          ref.invalidate(monthPlanProvider);
          ref.invalidate(monthsProvider);
          ref.invalidate(monthContextProvider);
        }
        return true;
      } finally {
        _restoring = false;
      }
    });
  }

  /// Ends the window: the pending action stays and the files it freed are deleted. Imports,
  /// renders and other writes await this first, so a later undo can't overwrite what they write
  /// and a release can't delete a file they bring back.
  Future<void> settle() => _inTurn(_settlePending);

  Future<void> _settlePending() async {
    final pending = _take();
    if (pending != null) {
      await _release(pending.files);
    }
  }

  _Entry? _take() {
    final pending = _pending;
    _pending = null;
    _timer?.cancel();
    _timer = null;
    if (pending != null) {
      _setPending(false);
    }
    return pending;
  }

  /// Never fails: files left behind only cost space, and the next start's sweeps delete them.
  Future<void> _release(DeferredFiles files) async {
    try {
      await files.release();
    } on Exception catch (error) {
      // Broad on purpose: deleting fails with FileSystemException, and deciding which files are
      // still used reads the database, which drift fails in several exception types.
      debugPrint('Deleting the files an action freed failed: $error');
    }
  }

  void _setPending(bool pending) {
    if (ref.mounted) {
      state = pending;
    }
  }

  /// Runs [step] once every step started before it is done.
  Future<T> _inTurn<T>(Future<T> Function() step) {
    final result = _steps.then((_) => step());
    _steps = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}

final undoWindowProvider = NotifierProvider<UndoWindow, bool>(UndoWindow.new);
