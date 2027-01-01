import 'package:app/app/providers.dart';
import 'package:app/app/routes.dart';
import 'package:app/app/theme.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/month_progress.dart';
import 'package:app/domain/portrait_crop.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/day_tile.dart';
import 'package:app/ui/finish_month.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/month_title_hero.dart';
import 'package:app/ui/motion.dart';
import 'package:app/ui/share_hint_sheet.dart';
import 'package:app/ui/states.dart';
import 'package:app/ui/tip_bubble.dart';
import 'package:app/ui/undo_snack_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const int DAYS_PER_WEEK = 7;
const double GRID_MAX_WIDTH = CONTENT_MAX_WIDTH;
const double _GRID_SPACING = SPACE_XS;
const double _PAGE_PADDING = SPACE_M;

/// Room around the grid for today's ring, which is drawn outside its tile.
const double _GRID_RING_ROOM = TODAY_RING_GAP + TODAY_RING_WIDTH;

/// Below this the month scrolls with its title rather than squeezing the grid or overflowing.
const double _MIN_CONTENT_HEIGHT = GRID_STEP * 60;

const Key CALENDAR_PRIMARY_BUTTON_KEY = Key('calendar-primary');
const Key CHILD_SWITCH_KEY = Key('child-switch');

enum _MonthAction { addMore, markDone, discard }

/// One child's month as a calendar, each day coloured by what fills it. The app bar's menu
/// shows how to add more items, marks the month done or discards it.
class MonthCalendarScreen extends ConsumerStatefulWidget {
  const MonthCalendarScreen({super.key, required this.monthId});

  final int monthId;

  @override
  ConsumerState<MonthCalendarScreen> createState() => _MonthCalendarScreenState();
}

class _MonthCalendarScreenState extends ConsumerState<MonthCalendarScreen> {
  /// True while a child switch or month action runs, so a double tap can't start it twice.
  bool _busy = false;

  String get _locale => Localizations.localeOf(context).toLanguageTag();

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(monthPlanProvider(widget.monthId));
    final contextState = ref.watch(monthContextProvider(widget.monthId));
    // Without its context the month's status is unknown, so a failed context must not unlock
    // anything a done month forbids; it gets the same error and Retry as a failed plan.
    final failed = plan.hasError || contextState.hasError;
    final monthContext = failed ? null : contextState.value;
    final loaded = plan.value;
    final l10n = AppLocalizations.of(context);
    final summary = monthContext?.summary;
    // The month is the title; the segmented switch below it names the child.
    final title = loaded != null
        ? formatMonth(loaded.year, loaded.month, locale: _locale)
        : summary != null
        ? formatMonth(summary.year, summary.month, locale: _locale)
        : l10n.monthTitleFallback;
    // Without a known month there is nothing for the home card's title to fly to.
    final month = loaded != null
        ? (year: loaded.year, month: loaded.month)
        : summary != null
        ? (year: summary.year, month: summary.month)
        : null;
    final heroTag = month == null ? null : monthHeroTag(month.year, month.month);
    return Scaffold(
      body: failed
          ? _scrollPage(
              title,
              null,
              heroTag,
              _centered(ErrorState(message: l10n.monthLoadError, onRetry: () => reloadMonths(ref))),
            )
          : loaded == null
          ? _scrollPage(title, summary, heroTag, _centered(const CircularProgressIndicator()))
          : _body(
              title,
              heroTag!,
              loaded,
              monthContext ?? const MonthContext(),
              // Whether the month is done is unknown until the context resolves.
              statusKnown: monthContext != null,
            ),
    );
  }

  /// A collapsing title over [sliver], which fills the height left under it or flows below.
  Widget _scrollPage(String title, MonthSummary? summary, Object? heroTag, Widget sliver) {
    return CustomScrollView(
      slivers: <Widget>[
        SliverAppBar.medium(
          title: heroTag == null ? Text(title) : MonthTitleHero(tag: heroTag, child: Text(title)),
          actions: <Widget>[if (summary != null) _menu(summary)],
        ),
        sliver,
      ],
    );
  }

  Widget _menu(MonthSummary summary) {
    final isDone = summary.status == MonthStatus.done;
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<_MonthAction>(
      tooltip: l10n.monthActionsTooltip,
      enabled: !_busy,
      onSelected: (action) => _exclusive(() => _onAction(summary, action)),
      itemBuilder: (_) => <PopupMenuEntry<_MonthAction>>[
        if (!isDone)
          PopupMenuItem(
            value: _MonthAction.addMore,
            child: _MenuEntry(icon: Icons.add_photo_alternate_outlined, label: l10n.monthAddMore),
          ),
        if (!isDone)
          PopupMenuItem(
            value: _MonthAction.markDone,
            child: _MenuEntry(icon: Icons.check_circle_outline, label: l10n.monthMarkDone),
          ),
        PopupMenuItem(
          value: _MonthAction.discard,
          child: _MenuEntry(icon: Icons.delete_outline, label: l10n.commonDiscard),
        ),
      ],
    );
  }

  /// A state in the middle of the room left under the title; it scrolls on its own, as a sliver
  /// sizing itself to such content gets its height wrong by a few pixels.
  Widget _centered(Widget child) => SliverFillRemaining(child: CenteredScroll(child: child));

  Widget _body(
    String title,
    Object heroTag,
    MonthPlan plan,
    MonthContext monthContext, {
    required bool statusKnown,
  }) {
    final summary = monthContext.summary;
    final isDone = summary?.status == MonthStatus.done;
    if (plan.items.isEmpty) {
      return _scrollPage(
        title,
        summary,
        heroTag,
        // Sized to its text, which may outgrow the screen; the page scrolls then.
        SliverToBoxAdapter(
          child: _emptyBody(plan, monthContext, isDone: isDone, canAdd: statusKnown && !isDone),
        ),
      );
    }
    return Column(
      children: <Widget>[
        Expanded(
          child: _scrollPage(
            title,
            summary,
            heroTag,
            // A fixed height answers the sliver's intrinsic-size question cheaply; the sliver
            // then stretches it to the room left under the title.
            SliverFillRemaining(
              hasScrollBody: false,
              child: SizedBox(
                // The texts around the grid grow with the font, so the room they need does too.
                height: MediaQuery.textScalerOf(context).scale(_MIN_CONTENT_HEIGHT),
                child: Padding(
                  padding: const EdgeInsets.all(_PAGE_PADDING),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: GRID_MAX_WIDTH),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _header(plan, isDone),
                          _childChips(monthContext.child),
                          const SizedBox(height: SPACE_L),
                          // Over the first week, where the parent's eye goes for a day to tap.
                          TipBubble(
                            tipId: TipIds.CALENDAR,
                            message: AppLocalizations.of(context).tipCalendar,
                            child: _weekdayRow(),
                          ),
                          const SizedBox(height: SPACE_S),
                          // The grid takes the height left over, so the month fills the screen.
                          Expanded(
                            child: FadeIn(child: _grid(plan, isDone: isDone)),
                          ),
                          if (!isDone) ...<Widget>[
                            const SizedBox(height: SPACE_M),
                            _countsLine(plan),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (statusKnown && !isDone && summary != null)
          SafeArea(
            minimum: const EdgeInsets.all(_PAGE_PADDING),
            child: SizedBox(width: double.infinity, child: _primaryButton(plan, summary)),
          ),
      ],
    );
  }

  /// One main action that follows the month: look at it mid-month, make it once it is over,
  /// watch it when it exists. All three open the render screen, which knows the rest.
  Widget _primaryButton(MonthPlan plan, MonthSummary summary) {
    final l10n = AppLocalizations.of(context);
    final action = monthPrimaryAction(
      status: summary.status,
      hasRender: summary.outputPath != null,
      monthOver: isMonthOver(plan.year, plan.month, _today),
    );
    final onPressed = plan.filledCount == 0
        ? null
        : () => Navigator.of(context).pushNamed(renderRoute(widget.monthId));
    return switch (action) {
      MonthPrimaryAction.preview => FilledButton.tonalIcon(
        key: CALENDAR_PRIMARY_BUTTON_KEY,
        onPressed: onPressed,
        icon: const Icon(Icons.play_circle_outline),
        label: Text(l10n.monthPreviewVideo),
      ),
      MonthPrimaryAction.create => FilledButton.icon(
        key: CALENDAR_PRIMARY_BUTTON_KEY,
        onPressed: onPressed,
        icon: const Icon(Icons.movie_creation_outlined),
        label: Text(l10n.monthCreateVideo),
      ),
      MonthPrimaryAction.watch => FilledButton.icon(
        key: CALENDAR_PRIMARY_BUTTON_KEY,
        onPressed: onPressed,
        icon: const Icon(Icons.play_arrow),
        label: Text(l10n.monthWatchVideo),
      ),
    };
  }

  /// The device's calendar day, from the app's clock so tests and midnight changes agree.
  LocalDate get _today {
    final now = ref.watch(clockProvider)().toLocal();
    return LocalDate(now.year, now.month, now.day);
  }

  /// Under the grid, where the legend was: what is left to do this month, in words.
  Widget _countsLine(MonthPlan plan) {
    final l10n = AppLocalizations.of(context);
    final counts = _counts(plan);
    final text = counts.open == 0 && counts.toCome == 0
        ? l10n.monthAllDaysFilled
        : l10n.monthDaysOpenLine(counts.open, counts.toCome);
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
  }

  ({int open, int toCome}) _counts(MonthPlan plan) {
    return dayCounts(
      year: plan.year,
      month: plan.month,
      filledDays: <int>{for (final day in plan.slots.keys) day.day},
      today: _today,
    );
  }

  /// A month without items yet: one button shows how to add them by sharing from another app.
  /// A done month only says so.
  Widget _emptyBody(
    MonthPlan plan,
    MonthContext monthContext, {
    required bool isDone,
    required bool canAdd,
  }) {
    final name = monthContext.child?.name;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(_PAGE_PADDING),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: GRID_MAX_WIDTH),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _header(plan, isDone),
              _childChips(monthContext.child),
              Center(
                child: isDone
                    ? EmptyState(
                        icon: Icons.check_circle_outline,
                        title: l10n.monthDoneTitle,
                        message: l10n.monthDoneEmptyMessage,
                      )
                    : EmptyState(
                        icon: Icons.add_photo_alternate_outlined,
                        title: l10n.monthEmptyTitle,
                        message: l10n.monthEmptyMessage,
                        action: canAdd
                            ? FilledButton.icon(
                                onPressed: _busy ? null : () => _exclusive(_showHint),
                                icon: const Icon(Icons.photo_library_outlined),
                                label: Text(
                                  name == null ? l10n.monthAddPhotos : l10n.monthAddPhotosFor(name),
                                ),
                              )
                            : null,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(MonthPlan plan, bool isDone) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: SPACE_M,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          l10n.monthFilled(plan.filledCount, plan.days.length),
          style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (!isDone && plan.filledCount > 0)
          Text(
            l10n.monthChecked(plan.checkedCount, plan.filledCount),
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        if (isDone)
          Chip(
            avatar: Icon(statusIcon(MonthStatus.done)),
            label: Text(statusLabel(l10n, MonthStatus.done)),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }

  /// Shown only with two or more children; one tap opens the same month of the other child.
  Widget _childChips(Child? current) {
    final children = ref.watch(childrenProvider).value ?? const <Child>[];
    if (current == null || children.length < 2) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: SPACE_S),
      child: SegmentedButton<int>(
        key: CHILD_SWITCH_KEY,
        showSelectedIcon: false,
        segments: <ButtonSegment<int>>[
          for (final child in children)
            ButtonSegment<int>(value: child.id, label: Text(child.name)),
        ],
        selected: <int>{current.id},
        onSelectionChanged: _busy
            ? null
            : (selection) {
                final target = children.firstWhere((child) => child.id == selection.first);
                if (target.id != current.id) {
                  hapticSelect();
                  _exclusive(() => _switchTo(target));
                }
              },
      ),
    );
  }

  /// Weekday initials in the order the locale starts its week with.
  Widget _weekdayRow() {
    final localizations = MaterialLocalizations.of(context);
    final first = localizations.firstDayOfWeekIndex;
    final theme = Theme.of(context);
    final style = theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return ExcludeSemantics(
      child: Row(
        children: <Widget>[
          for (var column = 0; column < DAYS_PER_WEEK; column++)
            Expanded(
              child: Center(
                child: Text(
                  localizations.narrowWeekdays[(first + column) % DAYS_PER_WEEK],
                  style: style,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _grid(MonthPlan plan, {required bool isDone}) {
    final today = _today;
    final firstWeekday = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    // DateTime.weekday is 1 = Monday .. 7 = Sunday; the modulo maps Sunday to 0.
    final leadingBlanks =
        (DateTime(plan.year, plan.month).weekday % DAYS_PER_WEEK - firstWeekday + DAYS_PER_WEEK) %
        DAYS_PER_WEEK;
    final days = plan.days;
    final rows = (leadingBlanks + days.length + DAYS_PER_WEEK - 1) ~/ DAYS_PER_WEEK;
    return LayoutBuilder(
      builder: (context, constraints) => GridView.count(
        padding: const EdgeInsets.all(_GRID_RING_ROOM),
        crossAxisCount: DAYS_PER_WEEK,
        mainAxisSpacing: _GRID_SPACING,
        crossAxisSpacing: _GRID_SPACING,
        childAspectRatio: tileAspect(
          Size(
            constraints.maxWidth - 2 * _GRID_RING_ROOM,
            constraints.maxHeight - 2 * _GRID_RING_ROOM,
          ),
          rows,
        ),
        children: <Widget>[
          for (var blank = 0; blank < leadingBlanks; blank++) const SizedBox.shrink(),
          for (final day in days) _tile(plan, day, today, isDone: isDone),
        ],
      ),
    );
  }

  Widget _tile(MonthPlan plan, LocalDate day, LocalDate today, {required bool isDone}) {
    return DayTile(
      key: Key('day-${day.day}'),
      heroTag: dayHeroTag(widget.monthId, day),
      dayOfMonth: day.day,
      status: plan.statusOf(day),
      phase: dayPhase(
        day: day,
        today: today,
        filled: plan.slots.containsKey(day),
        leftEmpty: plan.dismissedDays.contains(day),
      ),
      isToday: day == today,
      spares: plan.sparesOn(day),
      stillPath: plan.items[plan.slots[day]?.itemKey]?.stillPath,
      cropX: plan.slots[day]?.cropX,
      // A done month is read-only, so its "?" could never be settled.
      dateUncertain: !isDone && (plan.items[plan.slots[day]?.itemKey]?.dateUncertain ?? false),
      isChecked: !isDone && (plan.slots[day]?.isChecked ?? false),
      onTap: () => _openDay(day),
    );
  }

  /// Reloads afterwards: the editor may have changed the day, and the month list's count.
  Future<void> _openDay(LocalDate day) async {
    await Navigator.of(context).pushNamed(dayEditorRoute(widget.monthId, day));
    if (!mounted) {
      return;
    }
    // Read before invalidating: right after, the context is loading and has no value.
    _reload(ref.read(monthContextProvider(widget.monthId)).value?.child);
  }

  Future<void> _switchTo(Child child) async {
    final plan = ref.read(monthPlanProvider(widget.monthId)).value;
    if (plan == null) {
      return;
    }
    // An undo after this could remove the month it opens.
    await ref.read(undoWindowProvider.notifier).settle();
    final monthId = await ref
        .read(monthRepositoryProvider)
        .openMonth(child.id, plan.year, plan.month);
    if (mounted) {
      ref.read(lastViewedChildProvider.notifier).remember(child.id);
      await Navigator.of(context).pushReplacementNamed(monthRoute(monthId));
    }
  }

  /// Runs one action at a time.
  Future<void> _exclusive(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await runReportingFailure(context, 'Month ${widget.monthId} action', action);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// Items arrive by sharing, which asks which child they are for, so this only explains.
  Future<void> _showHint() => showShareHint(context);

  Future<void> _onAction(MonthSummary summary, _MonthAction action) async {
    switch (action) {
      case _MonthAction.addMore:
        await _showHint();
      case _MonthAction.markDone:
        if (await confirmAndMarkDone(context, ref, summary) && mounted) {
          _reload(ref.read(monthContextProvider(widget.monthId)).value?.child);
        }
      case _MonthAction.discard:
        await _discard(summary);
    }
  }

  /// Acts at once and goes back to home, which offers the undo. A done month is no open month
  /// an undo could bring back, so it still asks first.
  Future<void> _discard(MonthSummary summary) async {
    final title = formatMonth(summary.year, summary.month, locale: _locale);
    final message = AppLocalizations.of(context).monthDiscarded(title);
    if (summary.status == MonthStatus.done) {
      if (!await _confirmDiscard(summary)) {
        return;
      }
      await ref.read(undoWindowProvider.notifier).settle();
      await ref.read(monthRepositoryProvider).discardMonth(summary.id);
    } else {
      await ref
          .read(undoWindowProvider.notifier)
          .perform(
            childIds: {summary.childId},
            action: (repository) => repository.discardMonth(summary.id),
          );
    }
    if (!mounted) {
      return;
    }
    ref.invalidate(monthsProvider(summary.childId));
    Navigator.of(context).pop();
    if (summary.status != MonthStatus.done) {
      // The app's one messenger shows it on home, under the calendar going away.
      showUndoSnackBar(context, ref, message);
    }
  }

  /// Shows the month afresh: its plan, and the child's months, which the context watches.
  void _reload(Child? child) {
    ref.invalidate(monthPlanProvider(widget.monthId));
    if (child == null) {
      ref.invalidate(monthContextProvider(widget.monthId));
    } else {
      ref.invalidate(monthsProvider(child.id));
    }
  }

  Future<bool> _confirmDiscard(MonthSummary summary) {
    final l10n = AppLocalizations.of(context);
    final locale = _locale;
    return _confirm(
      title: l10n.monthDiscardTitle(formatMonth(summary.year, summary.month, locale: locale)),
      message: l10n.monthDiscardMessage(formatStorage(summary.storageBytes, locale: locale)),
      action: l10n.commonDiscard,
    );
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
  }) async {
    final cancel = AppLocalizations.of(context).commonCancel;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(cancel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(action)),
        ],
      ),
    );
    return confirmed ?? false;
  }
}

class _MenuEntry extends StatelessWidget {
  const _MenuEntry({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ListTile(leading: Icon(icon), title: Text(label), contentPadding: EdgeInsets.zero);
  }
}

/// Width / height of a calendar tile so [rows] weeks fill [area]: taller than wide on a tall
/// screen, like the clips, but never narrower than 9:16; square, with the grid scrolling, when
/// the height runs short.
double tileAspect(Size area, int rows) {
  if (!area.height.isFinite || rows <= 0) {
    return 1;
  }
  final width = (area.width - _GRID_SPACING * (DAYS_PER_WEEK - 1)) / DAYS_PER_WEEK;
  final height = (area.height - _GRID_SPACING * (rows - 1)) / rows;
  if (width <= 0 || height <= 0) {
    return 1;
  }
  return (width / height).clamp(PORTRAIT_ASPECT, 1).toDouble();
}
