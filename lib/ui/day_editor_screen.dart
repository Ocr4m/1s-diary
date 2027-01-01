import 'dart:async';
import 'dart:math' as math;

import 'package:app/app/providers.dart';
import 'package:app/app/theme.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/portrait_crop.dart';
import 'package:app/domain/second_picker.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/borrow_sheet.dart';
import 'package:app/ui/clip_preview.dart';
import 'package:app/ui/day_tile.dart';
import 'package:app/ui/filmstrip_window.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/motion.dart';
import 'package:app/ui/states.dart';
import 'package:app/ui/tip_bubble.dart';
import 'package:app/ui/undo_snack_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const Key DAY_BAR_PREVIOUS_KEY = Key('day-bar-previous');
const Key DAY_BAR_NEXT_KEY = Key('day-bar-next');
const Key CROP_DRAG_HINT_KEY = Key('crop-drag-hint');

/// The ⋮ menu of an item in the day's list; its key is followed by the item's key.
const String ITEM_MENU_KEY_PREFIX = 'item-menu-';

/// "Send to empty day" offers empty days this far before and after the edited day.
const int SEND_RADIUS_DAYS = 7;

/// How far back "Change date…" reaches: a clip can be older than a year, e.g. one that sat in a
/// chat before it was shared.
const int DATE_PICKER_YEARS_BACK = 5;

const double PREVIEW_HEIGHT = 360;
const double EDITOR_MAX_WIDTH = CONTENT_MAX_WIDTH;
const double _EMPTY_ICON_SIZE = 40;
const double _PAGE_PADDING = SPACE_M;
const double _GAP = SPACE_M;
const double _SMALL_GAP = SPACE_S;
const double _PROGRESS_HEIGHT = SPACE_XS;

/// How long a day must be open to count as checked, so days swiped past don't.
const Duration VIEWED_AFTER = Duration(seconds: 1);

/// How long the pages take to go back to a day the parent chose to stay on.
const Duration _PAGE_BACK_DURATION = Duration(milliseconds: 300);

/// How long the pages take to turn to a day tapped in the day bar.
const Duration _DAY_BAR_DURATION = Duration(milliseconds: 300);

/// Fixes one day: which item fills it, which second of it plays and how a landscape item is
/// cropped. A horizontal swipe or the day bar goes to the month's previous or next day. Every
/// edit is saved right away; a done month is shown read-only.
class DayEditorScreen extends ConsumerStatefulWidget {
  const DayEditorScreen({super.key, required this.monthId, required this.day});

  final int monthId;

  /// The day the editor opens on.
  final LocalDate day;

  @override
  ConsumerState<DayEditorScreen> createState() => _DayEditorScreenState();
}

class _DayEditorScreenState extends ConsumerState<DayEditorScreen> {
  /// The plan with this screen's edits; null until the first edit. Edits on any day of the
  /// month go into this one plan, since saving writes the whole month.
  MonthPlan? _edited;
  bool _saving = false;

  /// An edit arrived while saving; the newest plan is saved once more afterwards.
  bool _saveAgain = false;

  /// Completes when the running save finishes; leaving the screen or a day waits for it.
  Completer<void>? _savesFinished;

  /// Saving found the month done, e.g. marked done on another screen.
  bool _doneWhileEditing = false;

  /// The last save failed, so the shown edit is not in the database yet.
  bool _unsaved = false;

  /// A discarded edit's month is being reloaded from the database; edits wait for it.
  bool _reloading = false;

  /// Leaving the screen or a day waits for a save or asks about an unsaved edit; another leave
  /// meanwhile is ignored.
  bool _leaving = false;

  /// Completes when the running "Date is right", "Change date…" or "Remove" is written and
  /// reloaded; null while none runs. Edits and leaving wait for it.
  Completer<void>? _dateChoice;

  /// A date choice, removal, clear or undo changed the month in the database, but reloading it
  /// failed: the plan shown is older than the database, and saving an edit of it would undo the
  /// change.
  bool _staleAfterChange = false;

  /// [UndoWindow.restores] when the shown plan was loaded. While an undo restores and the month
  /// reloads, the shown plan is the one the undo replaced, so edits wait.
  late int _seenRestores;

  /// [UndoWindow.restores] when the plan [_edited] builds on was loaded.
  int _editedRestores = 0;

  late final List<LocalDate> _days = LocalDate.monthDays(widget.day.year, widget.day.month);
  late final int _openedPage = widget.day.day - 1;
  late final PageController _pages = PageController(initialPage: _openedPage);

  /// The page shown, switching half way through a swipe; only its preview plays.
  late int _page = _openedPage;

  /// The page whose day was last left properly; a swipe away from it is undone when the parent
  /// keeps an unsaved edit.
  late int _settledPage = _openedPage;

  LocalDate get _shownDay => _days[_page];

  String get _locale => Localizations.localeOf(context).toLanguageTag();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// An undo started after the shown plan was loaded.
  bool get _planOutdated => ref.read(undoWindowProvider.notifier).restores != _seenRestores;

  @override
  void initState() {
    super.initState();
    // Read now, before the plan loads: an undo restoring meanwhile must count as newer.
    final window = ref.read(undoWindowProvider.notifier);
    _seenRestores = window.restores;
    if (window.restoring) {
      // The undo counted itself before this screen existed, and its state turned false before
      // this screen listened, yet the cached plan is still the one it replaces: count that plan
      // as older and load the restored one once the restore is written.
      _seenRestores = window.restores - 1;
      unawaited(_reloadAfterChange());
    }
  }

  /// The loaded plan is reloading, e.g. after an undo or a share, and the cached plan shown
  /// meanwhile may be older than the database; without an edit of its own to build on, the next
  /// edit would save that older plan.
  bool get _cachedPlanReloading =>
      _edited == null && ref.read(monthPlanProvider(widget.monthId)).isLoading;

  @override
  Widget build(BuildContext context) {
    // Undo tapped while the editor is open, or on the calendar below it.
    ref.listen<bool>(undoWindowProvider, (_, _) {
      if (_planOutdated) {
        unawaited(_reloadAfterChange());
      }
    });
    final loaded = ref.watch(monthPlanProvider(widget.monthId));
    final contextState = ref.watch(monthContextProvider(widget.monthId));
    final plan = _edited ?? loaded.value;
    // Without its context the month's status is unknown, so a failed context keeps the day
    // locked behind the same error and Retry as a failed plan.
    final failed = (plan == null && loaded.hasError) || contextState.hasError || _staleAfterChange;
    final isDone = _doneWhileEditing || contextState.value?.summary?.status == MonthStatus.done;
    // Edit controls wait until the month is known not to be done.
    final statusKnown = contextState.hasValue && !contextState.hasError;
    final title = formatDayTitle(_shownDay, locale: _locale);
    final childName = contextState.value?.child?.name;
    return PopScope(
      canPop: !_saving && !_unsaved && _dateChoice == null,
      onPopInvokedWithResult: (didPop, _) => _leave(didPop),
      child: Scaffold(
        appBar: AppBar(title: Text(childName == null ? title : '$title · $childName')),
        body: failed
            ? ErrorState(
                message: AppLocalizations.of(context).dayLoadError,
                onRetry: _staleAfterChange
                    ? () => unawaited(_reloadAfterChange())
                    : () => reloadMonths(ref),
              )
            : plan == null
            ? const Center(child: CircularProgressIndicator())
            : _dayPages(plan, editable: statusKnown && !isDone, isDone: isDone),
      ),
    );
  }

  Widget _dayPages(MonthPlan plan, {required bool editable, required bool isDone}) {
    return Column(
      children: <Widget>[
        _DayBar(days: _days, page: _page, locale: _locale, onGoTo: _goToPage),
        Expanded(
          child: NotificationListener<ScrollEndNotification>(
            // Depth 0 is the pages themselves, not a day's own vertical scrolling.
            onNotification: (notification) {
              if (notification.depth == 0) {
                unawaited(_settle());
              }
              return false;
            },
            child: PageView.builder(
              controller: _pages,
              itemCount: _days.length,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (context, page) => _DayPage(
                key: ValueKey<LocalDate>(_days[page]),
                monthId: widget.monthId,
                day: _days[page],
                plan: plan,
                editable: editable,
                isDone: isDone,
                isShown: page == _page,
                isOpenedDay: page == _openedPage,
                onEdit: _apply,
                onConfirmDate: _confirmDate,
                onMoveItem: _moveItem,
                onRemoveItem: _removeItem,
                onClearDay: _clearDay,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// A day tapped in the day bar turns the pages like a swipe does, so arriving there ends in
  /// [_settle] the same way and an unsaved edit is asked about first.
  void _goToPage(int page) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(page);
      return;
    }
    unawaited(_pages.animateToPage(page, duration: _DAY_BAR_DURATION, curve: Curves.easeInOut));
  }

  /// A swipe that came to rest on another day leaves an edit that couldn't be saved like back
  /// leaves the screen: it is only dropped when the parent agrees, otherwise the pages go back to
  /// its day. A save still running needs nothing: its edit is shown on every day and a failure
  /// offers its retry wherever the parent is.
  Future<void> _settle() async {
    if (_page == _settledPage) {
      return;
    }
    if (_leaving) {
      // Back or an earlier swipe is already deciding about the edit; whatever it decides, the
      // parent is on this day now, so a later "Stay" must not go back further than here.
      _settledPage = _page;
      return;
    }
    if (!_unsaved) {
      _settledPage = _page;
      return;
    }
    final leftPage = _settledPage;
    _leaving = true;
    try {
      if (!await _mayLeaveEdit()) {
        _settledPage = leftPage;
        if (mounted) {
          unawaited(
            _pages.animateToPage(leftPage, duration: _PAGE_BACK_DURATION, curve: Curves.easeOut),
          );
        }
        return;
      }
      // E.g. a share reset the navigator while the dialog was open.
      if (!mounted) {
        return;
      }
      if (_unsaved) {
        await _discardUnsaved();
      }
      _settledPage = _page;
    } finally {
      _leaving = false;
    }
  }

  /// Drops the unsaved edit and shows the month as saved. The loaded plan may be older than the
  /// database, since a coalesced save can write one edit and fail on the next, so it is reloaded
  /// first; edits wait meanwhile, or the next one would save the whole month over the older plan.
  Future<void> _discardUnsaved() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => _reloading = true);
    ref.invalidate(monthPlanProvider(widget.monthId));
    try {
      await ref.read(monthPlanProvider(widget.monthId).future);
    } on Exception catch (error) {
      // Broad on purpose, like the load itself. Without the saved plan the edit can't safely be
      // dropped, so it stays shown with its retry.
      debugPrint('Reloading month ${widget.monthId} failed: $error');
      if (mounted) {
        setState(() => _reloading = false);
        _onSaveFailed();
      }
      return;
    }
    if (mounted) {
      setState(() {
        _edited = null;
        _unsaved = false;
        _reloading = false;
      });
    }
  }

  /// Shows [edit]'s plan at once and saves it; edits that change nothing are not saved.
  void _apply(MonthPlan Function(MonthPlan plan) edit) {
    if (_reloading ||
        _dateChoice != null ||
        _staleAfterChange ||
        _planOutdated ||
        _cachedPlanReloading) {
      return;
    }
    final current = _edited ?? ref.read(monthPlanProvider(widget.monthId)).value;
    if (current == null) {
      return;
    }
    final next = edit(current);
    if (identical(next, current)) {
      return;
    }
    if (_edited == null) {
      _editedRestores = _seenRestores;
    }
    setState(() => _edited = next);
    unawaited(_saveLatest());
  }

  /// Saves the newest plan; edits made meanwhile are coalesced into one more save.
  Future<void> _saveLatest() async {
    if (!mounted) {
      return;
    }
    if (_saving) {
      _saveAgain = true;
      return;
    }
    final repository = ref.read(monthRepositoryProvider);
    setState(() => _saving = true);
    try {
      final window = ref.read(undoWindowProvider.notifier);
      // An undo after this save would put back the month without this edit.
      await window.settle();
      if (window.restores != _editedRestores) {
        // An undo restored the month after the edit was made on the plan it replaced; saving
        // would write that plan back. The edit goes, and the month reloads as restored.
        _edited = null;
        _unsaved = false;
        return;
      }
      MonthPlan saved;
      do {
        _saveAgain = false;
        saved = _edited!;
        await repository.savePlan(widget.monthId, saved);
      } while (_saveAgain);
      _onSaved();
      unawaited(_adoptSaved(saved));
    } on MonthIsDoneException {
      if (mounted) {
        setState(() {
          _edited = null;
          _unsaved = false;
          _doneWhileEditing = true;
        });
        _showMessage(context, AppLocalizations.of(context).dayMonthDoneSnack);
      }
    } on Exception catch (error) {
      // Caught broadly on purpose, at this UI boundary only: drift reports a failed write as
      // DriftRemoteException from its background isolate, SqliteException,
      // CouldNotRollBackException or ConnectionClosedException depending on where it failed.
      // Each must keep the edit on screen and offer a retry instead of escaping unhandled.
      debugPrint('Saving month ${widget.monthId} failed: $error');
      _onSaveFailed();
    } finally {
      _saving = false;
      if (mounted) {
        setState(() {});
      }
      _savesFinished?.complete();
      _savesFinished = null;
    }
  }

  /// Reloads the saved plan and drops [_edited], so the next edit starts from the database and
  /// keeps what a share added to the month meanwhile. [_edited] stays shown until the reload is
  /// done, so the screen never flickers back to the plan from before the edit.
  Future<void> _adoptSaved(MonthPlan saved) async {
    if (!mounted) {
      return;
    }
    ref.invalidate(monthPlanProvider(widget.monthId));
    try {
      await ref.read(monthPlanProvider(widget.monthId).future);
    } on Exception catch (error) {
      // Broad on purpose, like the load itself: the edit stays shown and the next one builds on it.
      debugPrint('Reloading month ${widget.monthId} failed: $error');
      return;
    }
    // A newer edit is still waiting for its save and must stay shown.
    if (mounted && identical(_edited, saved)) {
      setState(() => _edited = null);
    }
  }

  void _onSaved() {
    if (!_unsaved) {
      return;
    }
    _unsaved = false;
    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    }
  }

  void _onSaveFailed() {
    _unsaved = true;
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.daySaveFailed),
          action: SnackBarAction(
            label: l10n.commonRetry,
            onPressed: () => unawaited(_saveLatest()),
          ),
        ),
      );
  }

  /// "Date is right": only the item's marker goes.
  Future<void> _confirmDate(MediaItem item) {
    return _runItemChange(
      (repository) => repository.confirmDate(widget.monthId, item.key),
      failed: (l10n) => l10n.dayDateChangeFailed,
    );
  }

  /// "Change date…": the item moves to [to], maybe into another month of the child.
  Future<void> _moveItem(MediaItem item, LocalDate to) async {
    final childId = _childId();
    if (childId == null) {
      _showMessage(context, AppLocalizations.of(context).dayDateChangeFailed);
      return;
    }
    await _runItemChange(
      (repository) => repository.moveItem(
        childId: childId,
        fromMonthId: widget.monthId,
        itemKey: item.key,
        to: to,
        offsetAt: deviceOffsetAt,
      ),
      failed: (l10n) => l10n.dayDateChangeFailed,
      done: (l10n) => l10n.dayMovedTo(formatDayTitle(to, locale: _locale)),
      undoableFor: childId,
    );
  }

  /// "Remove": the item leaves the child's open months, e.g. a duplicate or a wrong share.
  Future<void> _removeItem(MediaItem item) async {
    final childId = _childId();
    if (childId == null) {
      _showMessage(context, AppLocalizations.of(context).dayRemoveFailed);
      return;
    }
    await _runItemChange(
      (repository) => repository.removeItem(
        childId: childId,
        monthId: widget.monthId,
        itemKey: item.key,
        offsetAt: deviceOffsetAt,
      ),
      failed: (l10n) => l10n.dayRemoveFailed,
      done: (l10n) => l10n.dayRemoved,
      undoableFor: childId,
    );
  }

  /// "Clear day": [day] stays empty. Written like a removal rather than as a plain edit, so it
  /// can be undone.
  Future<void> _clearDay(LocalDate day) async {
    final childId = _childId();
    if (childId == null) {
      _showMessage(context, AppLocalizations.of(context).actionFailed);
      return;
    }
    final restores = _seenRestores;
    await _runItemChange(
      // Read when written: by then the screen's own edits are saved and this plan has them.
      (repository) async {
        if (ref.read(undoWindowProvider.notifier).restores != restores) {
          throw const _PlanOutdatedException();
        }
        await repository.savePlan(widget.monthId, _shownPlan()!.clear(day));
      },
      failed: (l10n) => l10n.actionFailed,
      done: (l10n) => l10n.dayCleared,
      undoableFor: childId,
    );
  }

  MonthPlan? _shownPlan() => _edited ?? ref.read(monthPlanProvider(widget.monthId)).value;

  /// Edit controls only show once the month's summary is loaded, which names its child.
  int? _childId() => ref.read(monthContextProvider(widget.monthId)).value?.summary?.childId;

  /// Runs a change the repository writes into the child's months itself: a date choice, a
  /// removal or clearing the day. The screen's own edit is saved first and edits wait until the
  /// month is reloaded: otherwise a later save of this screen's plan would undo the change, or
  /// the change would miss the edit. [failed] names what could not be done; [done] confirms it
  /// once shown. With [undoableFor], the child whose months it changes, it can be undone for a
  /// while instead of having been confirmed first.
  Future<void> _runItemChange(
    Future<void> Function(MonthRepository repository) write, {
    required String Function(AppLocalizations l10n) failed,
    String Function(AppLocalizations l10n)? done,
    int? undoableFor,
  }) async {
    if (_reloading ||
        _dateChoice != null ||
        _staleAfterChange ||
        _planOutdated ||
        _cachedPlanReloading) {
      return;
    }
    final finished = Completer<void>();
    setState(() => _dateChoice = finished);
    try {
      if (!await _saveBeforeDateChoice() || !mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      final window = ref.read(undoWindowProvider.notifier);
      try {
        if (undoableFor == null) {
          // An undo after this would put back the months without this change.
          await window.settle();
          await write(ref.read(monthRepositoryProvider));
        } else {
          await window.perform(childIds: {undoableFor}, action: write);
        }
      } on _PlanOutdatedException {
        // An undo came first; the month reloads as it restored it, and nothing was written.
        return;
      } on MonthIsDoneException catch (error) {
        if (!mounted) {
          return;
        }
        if (error.monthId == widget.monthId) {
          setState(() => _doneWhileEditing = true);
          _showMessage(context, l10n.dayMonthDoneSnack);
        } else {
          _showMessage(context, l10n.dayMoveTargetDone);
        }
        return;
      } on Exception catch (error) {
        // Broad on purpose, at this UI boundary only, like a failed save: nothing was written,
        // so the month stays as it was and the parent may try again.
        debugPrint('Changing an item in month ${widget.monthId} failed: $error');
        if (mounted) {
          _showMessage(context, failed(l10n));
        }
        return;
      }
      // Like a share: the item may now be in a new month, and the child's other months may
      // have changed their copy of it. A cached plan of one of them would write the old copy
      // back with its next edit.
      ref.invalidate(monthPlanProvider);
      ref.invalidate(monthContextProvider);
      ref.invalidate(monthsProvider);
      await _reloadAfterChange();
      if (done != null && mounted && !_staleAfterChange) {
        if (undoableFor == null) {
          _showMessage(context, done(l10n));
        } else {
          showUndoSnackBar(context, ref, done(l10n));
        }
      }
    } finally {
      if (mounted) {
        setState(() => _dateChoice = null);
      } else {
        _dateChoice = null;
      }
      finished.complete();
    }
  }

  /// Waits for a running save and retries one that failed; true once the screen's plan is in
  /// the database. A retry that fails again shows its own message and retry.
  Future<bool> _saveBeforeDateChoice() async {
    if (_saving) {
      await (_savesFinished ??= Completer<void>()).future;
    }
    if (_unsaved && mounted) {
      await _saveLatest();
    }
    return mounted && !_unsaved && !_doneWhileEditing;
  }

  /// Shows the month as a date choice, removal, clear or undo left it; until that worked, the
  /// day stays behind an error with a retry, since the plan on screen is older than the
  /// database. Waits for a restore that is still writing, so the plan loaded has what it wrote.
  Future<void> _reloadAfterChange() async {
    final window = ref.read(undoWindowProvider.notifier);
    await window.whenIdle();
    if (!mounted) {
      return;
    }
    final restores = window.restores;
    ref.invalidate(monthPlanProvider(widget.monthId));
    try {
      await ref.read(monthPlanProvider(widget.monthId).future);
    } on Exception catch (error) {
      // Broad on purpose, like the load itself.
      debugPrint('Reloading month ${widget.monthId} failed: $error');
      if (mounted) {
        setState(() => _staleAfterChange = true);
      }
      return;
    }
    if (mounted) {
      setState(() {
        _edited = null;
        _staleAfterChange = false;
        // Reloads can overlap; each one has every restore up to the count it read.
        _seenRestores = math.max(_seenRestores, restores);
      });
    }
  }

  /// Back while saving waits, so the calendar reloads a plan that has the last edit; back with
  /// an unsaved edit asks first, since the calendar would show the plan without it.
  Future<void> _leave(bool didPop) async {
    if (didPop || _leaving) {
      return;
    }
    _leaving = true;
    try {
      if (!await _mayLeaveEdit() || !mounted) {
        return;
      }
      if (_unsaved) {
        // Its retry would have nothing left to save once the screen is gone.
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
      Navigator.of(context).pop();
    } finally {
      _leaving = false;
    }
  }

  /// Waits for a running save or date choice, then asks about an edit that couldn't be saved;
  /// true when the edit may be left behind.
  Future<bool> _mayLeaveEdit() async {
    await _dateChoice?.future;
    if (_saving) {
      await (_savesFinished ??= Completer<void>()).future;
    }
    if (!mounted) {
      return false;
    }
    return !_unsaved || await _confirmDiscard();
  }

  Future<bool> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.dayDiscardChangeTitle),
        content: Text(l10n.dayDiscardChangeMessage),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.dayStay)),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDiscard),
          ),
        ],
      ),
    );
    return discard ?? false;
  }
}

/// One day of the editor's pages, editing the month's [plan] through [onEdit].
class _DayPage extends ConsumerStatefulWidget {
  const _DayPage({
    super.key,
    required this.monthId,
    required this.day,
    required this.plan,
    required this.editable,
    required this.isDone,
    required this.isShown,
    required this.isOpenedDay,
    required this.onEdit,
    required this.onConfirmDate,
    required this.onMoveItem,
    required this.onRemoveItem,
    required this.onClearDay,
  });

  final int monthId;
  final LocalDate day;
  final MonthPlan plan;
  final bool editable;
  final bool isDone;

  /// Only the shown page plays its clip, so a swipe never plays two at once.
  final bool isShown;

  /// The day the calendar opened; only its preview is the calendar tile's Hero.
  final bool isOpenedDay;

  /// Shows the edited plan at once and saves it.
  final void Function(MonthPlan Function(MonthPlan plan) edit) onEdit;

  /// The parent confirmed the guessed date of an item.
  final Future<void> Function(MediaItem item) onConfirmDate;

  /// The parent moved an item to another day.
  final Future<void> Function(MediaItem item, LocalDate to) onMoveItem;

  /// The parent removed an item from the child's diary.
  final Future<void> Function(MediaItem item) onRemoveItem;

  /// The parent cleared a day, so it stays empty.
  final Future<void> Function(LocalDate day) onClearDay;

  @override
  ConsumerState<_DayPage> createState() => _DayPageState();
}

class _DayPageState extends ConsumerState<_DayPage> {
  /// The parent framed a picture on this page, so the drag hint has done its job.
  bool _framed = false;

  /// Runs while an unchecked clip is shown; when it ends, the parent has looked at the clip.
  Timer? _viewTimer;

  /// The clip [_viewTimer] runs or ran for; null while none is shown that could be checked.
  String? _viewedKey;

  LocalDate get _day => widget.day;

  @override
  void initState() {
    super.initState();
    _watchView();
  }

  @override
  void didUpdateWidget(_DayPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _watchView();
  }

  @override
  void dispose() {
    _viewTimer?.cancel();
    super.dispose();
  }

  /// Starts the time anew whenever another clip is shown, and stops it when the page goes.
  void _watchView() {
    final slot = widget.plan.slots[_day];
    final canCheck = widget.isShown && widget.editable && slot != null && !slot.isChecked;
    final key = canCheck ? slot.itemKey : null;
    if (key == _viewedKey) {
      return;
    }
    _viewTimer?.cancel();
    _viewedKey = key;
    if (key != null) {
      _viewTimer = Timer(VIEWED_AFTER, () => unawaited(_markViewed(key)));
    }
  }

  Future<void> _markViewed(String itemKey) async {
    try {
      await ref.read(monthRepositoryProvider).markViewed(widget.monthId, _day, itemKey);
    } on Exception catch (error) {
      // Broad on purpose: only the tick is missing, and the next look sets it.
      debugPrint('Marking $_day of month ${widget.monthId} viewed failed: $error');
    }
  }

  String get _locale => Localizations.localeOf(context).toLanguageTag();

  /// A done month is read-only, so a guessed date there could never be settled.
  bool _isUncertain(MediaItem item) => !widget.isDone && item.dateUncertain;

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final editable = widget.editable;
    final isDone = widget.isDone;
    final slot = plan.slots[_day];
    final current = slot == null ? null : plan.items[slot.itemKey];
    final cropsSides = current != null && needsHorizontalCrop(current.width, current.height);
    final ownItems = _sortedOwnItems(plan);
    final borrowedUncertain =
        slot != null &&
        current != null &&
        slot.origin == SlotOrigin.borrowed &&
        _isUncertain(current);
    // The uncertain-date tip goes with the first "Date uncertain" chip on the page.
    final tipItemKey = borrowedUncertain
        ? current.key
        : ownItems.where(_isUncertain).firstOrNull?.key;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(_PAGE_PADDING),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: EDITOR_MAX_WIDTH),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (isDone) ...<Widget>[const _DoneNote(), const SizedBox(height: _GAP)],
              if (slot == null || current == null)
                _hero(_emptyPreview(plan, editable: editable, isDone: isDone))
              else ...<Widget>[
                _preview(current, slot, cropsSides),
                const SizedBox(height: _SMALL_GAP),
                Text(_describe(plan, current, slot), textAlign: TextAlign.center),
                // An own item shows its chip in the list below; a borrowed one is listed on its
                // own day only, but its "?" shows on this day's tile, so it is settled here too.
                if (borrowedUncertain)
                  Center(
                    child: _dateChip(
                      current,
                      editable: editable,
                      withTip: tipItemKey == current.key,
                    ),
                  ),
                if (current.isMoving) ...<Widget>[
                  const SizedBox(height: _GAP),
                  _filmstrip(current, slot, editable: editable, isDone: isDone),
                ],
              ],
              const SizedBox(height: _GAP),
              _ownItems(plan, ownItems, editable: editable, tipItemKey: tipItemKey),
              if (editable && slot != null) ...<Widget>[
                const SizedBox(height: _GAP),
                _actions(plan),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The calendar tile the editor was opened from grows into this.
  Widget _hero(Widget child) {
    if (!widget.isOpenedDay) {
      return child;
    }
    return Hero(
      tag: dayHeroTag(widget.monthId, _day),
      flightShuttleBuilder: dayHeroShuttle,
      child: child,
    );
  }

  /// An empty day offers its one way to fill it: borrowing from a nearby day. A done month's
  /// empty day only says it is empty.
  Widget _emptyPreview(MonthPlan plan, {required bool editable, required bool isDone}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(SPACE_L),
        child: Column(
          children: <Widget>[
            Icon(Icons.hide_image_outlined, size: _EMPTY_ICON_SIZE, color: colors.primary),
            const SizedBox(height: _SMALL_GAP),
            Text(
              isDone ? l10n.dayEmptyDone : l10n.dayEmpty,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (plan.dismissedDays.contains(_day)) ...<Widget>[
              const SizedBox(height: SPACE_XS),
              Text(
                l10n.dayStaysEmpty,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
            if (editable) ...<Widget>[
              const SizedBox(height: _GAP),
              FilledButton.tonalIcon(
                onPressed: () => _borrow(plan),
                icon: const Icon(Icons.swap_horiz),
                label: Text(l10n.dayBorrow),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Shows the day as the video will: an item the output crops shows only what it keeps, and
  /// dragging it frames it.
  Widget _preview(MediaItem current, DaySlot slot, bool cropsSides) {
    final canFrame = widget.editable && cropsSides;
    final showHint =
        canFrame && !_framed && !ref.watch(appSettingsProvider).isTipSeen(TipIds.CROP_DRAG);
    return SizedBox(
      height: PREVIEW_HEIGHT,
      child: Center(
        child: Stack(
          children: <Widget>[
            // The tile lands on the picture itself, not on the taller row it sits in.
            _hero(
              ClipPreview(
                item: current,
                startMs: slot.startMs,
                cropX: cropsSides ? slot.cropX : null,
                playing: widget.isShown,
                showCropOnly: cropsSides,
                onCropDragEnd: canFrame ? _saveCrop : null,
              ),
            ),
            if (showHint)
              Positioned(
                // The whole width of the narrow 9:16 box, so "Zum Ausrichten ziehen" fits too.
                left: 0,
                right: 0,
                bottom: _SMALL_GAP,
                // The hint sits on the picture, so a drag that starts on it frames too.
                // The crop preview's own semantics carry the hint, so the chip is not read twice.
                child: ExcludeSemantics(
                  child: IgnorePointer(child: Center(child: _cropDragHint())),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cropDragHint() {
    return Chip(
      key: CROP_DRAG_HINT_KEY,
      avatar: const Icon(Icons.swipe),
      label: Text(AppLocalizations.of(context).dayDragToFrame, overflow: TextOverflow.ellipsis),
      labelStyle: Theme.of(context).textTheme.labelMedium,
      visualDensity: VisualDensity.compact,
    );
  }

  /// Saves a crop the parent framed; the first one also retires the drag hint for good.
  void _saveCrop(double cropX) {
    widget.onEdit((plan) => plan.setCrop(_day, cropX));
    if (_framed) {
      return;
    }
    setState(() => _framed = true);
    unawaited(ref.read(appSettingsProvider).setTipSeen(TipIds.CROP_DRAG));
  }

  /// `Video · borrowed from Fri 2 Oct · 1.5 s–2.5 s`
  String _describe(MonthPlan plan, MediaItem current, DaySlot slot) {
    final l10n = AppLocalizations.of(context);
    final parts = <String>[kindLabel(l10n, current.kind)];
    final captureDay = plan.captureDays[current.key];
    if (slot.origin == SlotOrigin.borrowed && captureDay != null) {
      parts.add(l10n.dayBorrowedFrom(formatDayTitle(captureDay, locale: _locale)));
    }
    if (current.isMoving) {
      final endMs = slot.startMs + math.min<int>(CLIP_MS, current.durationMs);
      parts.add(
        '${formatSeconds(slot.startMs, locale: _locale)}–'
        '${formatSeconds(endMs, locale: _locale)}',
      );
    }
    return parts.join(' · ');
  }

  Widget _filmstrip(
    MediaItem current,
    DaySlot slot, {
    required bool editable,
    required bool isDone,
  }) {
    final videoPath = current.videoPath;
    // A done month keeps no media, so there is nothing to take frames from.
    final frames = isDone || videoPath == null
        ? const AsyncValue<List<String>>.data(<String>[])
        : ref.watch(filmstripProvider((key: current.key, videoPath: videoPath)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: _PROGRESS_HEIGHT,
          child: frames.isLoading ? const LinearProgressIndicator() : null,
        ),
        TipBubble(
          tipId: TipIds.DAY_EDITOR,
          message: AppLocalizations.of(context).tipDayEditor,
          enabled: editable && widget.isShown,
          child: FilmstripWindow(
            durationMs: current.durationMs,
            startMs: slot.startMs,
            scores: current.scores,
            framePaths: frames.value ?? const <String>[],
            onChanged: editable
                ? (startMs) => widget.onEdit((plan) => plan.setStart(_day, startMs))
                : null,
          ),
        ),
      ],
    );
  }

  /// The items captured on this day, oldest first.
  List<MediaItem> _sortedOwnItems(MonthPlan plan) {
    return plan.itemsCapturedOn(_day)..sort((a, b) {
      final byTime = a.createTimeUtc.compareTo(b.createTimeUtc);
      return byTime != 0 ? byTime : a.key.compareTo(b.key);
    });
  }

  Widget _ownItems(
    MonthPlan plan,
    List<MediaItem> items, {
    required bool editable,
    required String? tipItemKey,
  }) {
    final usedOn = <String, LocalDate>{
      for (final slot in plan.slots.values) slot.itemKey: slot.day,
    };
    final emptyDays = _emptyDaysNear(plan);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(l10n.dayOtherItems, style: Theme.of(context).textTheme.titleMedium),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: _SMALL_GAP),
            child: Text(l10n.dayNoOtherItems),
          ),
        for (final item in items)
          _ownItemTile(
            item,
            usedOn[item.key],
            emptyDays,
            editable: editable,
            withTip: item.key == tipItemKey,
          ),
      ],
    );
  }

  Widget _ownItemTile(
    MediaItem item,
    LocalDate? usedOn,
    List<LocalDate> emptyDays, {
    required bool editable,
    required bool withTip,
  }) {
    final isCurrent = usedOn == _day;
    final canSend = editable && usedOn == null && emptyDays.isNotEmpty;
    final l10n = AppLocalizations.of(context);
    final Widget usage;
    if (isCurrent) {
      usage = Text(l10n.dayChosenForThisDay);
    } else if (usedOn != null) {
      usage = Text(l10n.borrowUsedOn(formatShortDay(usedOn, locale: _locale)));
    } else {
      usage = Text(l10n.dayNotUsed);
    }
    final subtitle = _isUncertain(item)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              usage,
              const SizedBox(height: SPACE_XS),
              _dateChip(item, editable: editable, withTip: withTip),
            ],
          )
        : usage;
    return ListTile(
      key: Key('item-${item.key}'),
      contentPadding: EdgeInsets.zero,
      leading: ItemThumbnail(item: item, dimmed: usedOn != null && !isCurrent),
      title: Text(
        '${formatCaptureTime(item.createTimeUtc, locale: _locale)} · ${kindLabel(l10n, item.kind)}',
      ),
      subtitle: subtitle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (isCurrent)
            const Icon(Icons.check_circle)
          else if (canSend)
            TextButton(
              onPressed: () => _sendToEmptyDay(item, emptyDays),
              child: Text(l10n.daySendToEmptyDay),
            ),
          if (editable) _itemMenu(item),
        ],
      ),
      onTap: editable ? () => _choose(item, usedOn) : null,
    );
  }

  /// "Change date…" for any item, e.g. one a share put on the wrong day, and "Remove", e.g. for
  /// a duplicate or a wrong share.
  Widget _itemMenu(MediaItem item) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<_ItemAction>(
      key: Key('$ITEM_MENU_KEY_PREFIX${item.key}'),
      tooltip: l10n.dayItemMenu,
      onSelected: (action) => unawaited(_onItemAction(item, action)),
      itemBuilder: (context) => <PopupMenuEntry<_ItemAction>>[
        PopupMenuItem<_ItemAction>(
          value: _ItemAction.changeDate,
          child: ListTile(
            leading: const Icon(Icons.edit_calendar_outlined),
            title: Text(l10n.dayChangeDate),
          ),
        ),
        PopupMenuItem<_ItemAction>(
          value: _ItemAction.remove,
          child: ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.dayRemoveItem),
          ),
        ),
      ],
    );
  }

  Future<void> _onItemAction(MediaItem item, _ItemAction action) async {
    switch (action) {
      case _ItemAction.changeDate:
        final to = await _pickDay(item);
        if (to != null && mounted) {
          await widget.onMoveItem(item, to);
        }
      case _ItemAction.remove:
        // Acts at once; the parent can undo it for a while.
        await widget.onRemoveItem(item);
    }
  }

  /// Marks an item whose date is a guess; tapping it offers to settle the date. [withTip] puts
  /// the one-time tip that explains the marker next to it.
  Widget _dateChip(MediaItem item, {required bool editable, required bool withTip}) {
    final l10n = AppLocalizations.of(context);
    final chip = ActionChip(
      avatar: const Icon(Icons.help_outline),
      label: Text(l10n.dateUncertain),
      visualDensity: VisualDensity.compact,
      onPressed: editable ? () => unawaited(_offerDateChoices(item)) : null,
    );
    if (!withTip) {
      return chip;
    }
    return TipBubble(
      tipId: TipIds.UNCERTAIN_DATE,
      message: l10n.tipUncertainDate,
      enabled: editable && widget.isShown,
      child: chip,
    );
  }

  /// "Date is right" or "Change date…" for an item whose date is a guess.
  Future<void> _offerDateChoices(MediaItem item) async {
    final choice = await showModalBottomSheet<_DateChoice>(
      context: context,
      sheetAnimationStyle: sheetAnimation(context),
      builder: (context) => const _DateChoiceSheet(),
    );
    if (choice == null || !mounted) {
      return;
    }
    switch (choice) {
      case _DateChoice.confirm:
        await widget.onConfirmDate(item);
      case _DateChoice.change:
        final to = await _pickDay(item);
        if (to != null && mounted) {
          await widget.onMoveItem(item, to);
        }
    }
  }

  /// A day from [DATE_PICKER_YEARS_BACK] years ago up to today, starting at the item's present day.
  Future<LocalDate?> _pickDay(MediaItem item) async {
    final now = ref.read(clockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = DateTime(today.year - DATE_PICKER_YEARS_BACK, today.month, today.day);
    final captured = widget.plan.captureDays[item.key] ?? _day;
    final current = DateTime(captured.year, captured.month, captured.day);
    final initialDate = current.isBefore(firstDate)
        ? firstDate
        : current.isAfter(today)
        ? today
        : current;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: today,
      helpText: AppLocalizations.of(context).dayPickDateHelp,
    );
    return picked == null ? null : LocalDate(picked.year, picked.month, picked.day);
  }

  /// Replacing or clearing a filled day.
  Widget _actions(MonthPlan plan) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: _SMALL_GAP,
      runSpacing: _SMALL_GAP,
      alignment: WrapAlignment.center,
      children: <Widget>[
        OutlinedButton.icon(
          onPressed: () => _borrow(plan),
          icon: const Icon(Icons.swap_horiz),
          label: Text(l10n.dayBorrow),
        ),
        TextButton.icon(
          onPressed: () => unawaited(widget.onClearDay(_day)),
          icon: const Icon(Icons.delete_outline),
          label: Text(l10n.dayClear),
        ),
      ],
    );
  }

  /// Empty days of this month within [SEND_RADIUS_DAYS], nearest first, earlier on ties.
  /// Cleared days count as empty.
  List<LocalDate> _emptyDaysNear(MonthPlan plan) {
    final emptyDays = <LocalDate>[];
    for (var distance = 1; distance <= SEND_RADIUS_DAYS; distance++) {
      for (final candidate in <LocalDate>[_day.addDays(-distance), _day.addDays(distance)]) {
        final inMonth = candidate.year == plan.year && candidate.month == plan.month;
        if (inMonth && !plan.slots.containsKey(candidate)) {
          emptyDays.add(candidate);
        }
      }
    }
    return emptyDays;
  }

  void _choose(MediaItem item, LocalDate? usedOn) {
    if (usedOn == _day) {
      return;
    }
    if (usedOn != null) {
      _showMessage(
        context,
        AppLocalizations.of(context).dayAlreadyUsedOn(formatShortDay(usedOn, locale: _locale)),
      );
      return;
    }
    hapticSelect();
    widget.onEdit((plan) => plan.assign(_day, item.key));
  }

  Future<void> _sendToEmptyDay(MediaItem item, List<LocalDate> emptyDays) async {
    final target = await showDialog<LocalDate>(
      context: context,
      builder: (context) => _EmptyDayDialog(days: emptyDays, locale: _locale),
    );
    if (target == null || !mounted) {
      return;
    }
    hapticSelect();
    widget.onEdit((plan) => plan.assign(target, item.key));
  }

  Future<void> _borrow(MonthPlan plan) async {
    final key = await BorrowSheet.show(context, day: _day, candidates: plan.borrowCandidates(_day));
    if (key == null || !mounted) {
      return;
    }
    hapticSelect();
    widget.onEdit((plan) => plan.assign(_day, key));
  }
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Clear day found that an undo replaced the plan it was about to clear.
class _PlanOutdatedException implements Exception {
  const _PlanOutdatedException();
}

enum _DateChoice { confirm, change }

enum _ItemAction { changeDate, remove }

/// Why the date is uncertain, and the two ways to settle it.
class _DateChoiceSheet extends StatelessWidget {
  const _DateChoiceSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: Text(l10n.dateUncertain),
            subtitle: Text(l10n.dayDateUncertainExplanation),
          ),
          ListTile(
            leading: const Icon(Icons.check),
            title: Text(l10n.dayDateIsRight),
            onTap: () => Navigator.of(context).pop(_DateChoice.confirm),
          ),
          ListTile(
            leading: const Icon(Icons.edit_calendar_outlined),
            title: Text(l10n.dayChangeDate),
            onTap: () => Navigator.of(context).pop(_DateChoice.change),
          ),
        ],
      ),
    );
  }
}

/// `‹ Thu 5   Fri 6 Oct   Sat 7 ›`: the shown day between its neighbours, which a tap goes to.
/// The month's first and last day have one neighbour only.
class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.days,
    required this.page,
    required this.locale,
    required this.onGoTo,
  });

  final List<LocalDate> days;
  final int page;
  final String locale;
  final ValueChanged<int> onGoTo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final previous = page > 0 ? days[page - 1] : null;
    final next = page < days.length - 1 ? days[page + 1] : null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _SMALL_GAP, vertical: SPACE_XS),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: EDITOR_MAX_WIDTH),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: previous == null
                      ? null
                      : _neighbour(
                          key: DAY_BAR_PREVIOUS_KEY,
                          day: previous,
                          tooltip: l10n.dayBarPrevious(formatDayTitle(previous, locale: locale)),
                          icon: Icons.chevron_left,
                          iconAlignment: IconAlignment.start,
                          onPressed: () => onGoTo(page - 1),
                        ),
                ),
              ),
              Expanded(
                child: Semantics(
                  // Announces the day a swipe or a tap arrived at.
                  liveRegion: true,
                  child: Text(
                    formatDayTitle(days[page], locale: locale),
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: next == null
                      ? null
                      : _neighbour(
                          key: DAY_BAR_NEXT_KEY,
                          day: next,
                          tooltip: l10n.dayBarNext(formatDayTitle(next, locale: locale)),
                          icon: Icons.chevron_right,
                          iconAlignment: IconAlignment.end,
                          onPressed: () => onGoTo(page + 1),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _neighbour({
    required Key key,
    required LocalDate day,
    required String tooltip,
    required IconData icon,
    required IconAlignment iconAlignment,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: TextButton.icon(
        key: key,
        onPressed: onPressed,
        icon: Icon(icon),
        iconAlignment: iconAlignment,
        label: Text(formatDayBarNeighbour(day, locale: locale), overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

class _DoneNote extends StatelessWidget {
  const _DoneNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Card(
      child: ListTile(
        leading: const Icon(Icons.lock_outline),
        title: Text(l10n.monthDoneTitle),
        subtitle: Text(l10n.dayDoneNote, style: theme.textTheme.bodySmall),
      ),
    );
  }
}

/// Day numbers with their weekday, like the calendar; resolves to the chosen day.
class _EmptyDayDialog extends StatelessWidget {
  const _EmptyDayDialog({required this.days, required this.locale});

  final List<LocalDate> days;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.daySendDialogTitle),
      content: Wrap(
        spacing: _SMALL_GAP,
        runSpacing: _SMALL_GAP,
        children: <Widget>[
          for (final day in days)
            Semantics(
              label: formatDayTitle(day, locale: locale),
              button: true,
              excludeSemantics: true,
              onTap: () => Navigator.of(context).pop(day),
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(day),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(formatWeekday(day, locale: locale)),
                    Text('${day.day}'),
                  ],
                ),
              ),
            ),
        ],
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonCancel)),
      ],
    );
  }
}
