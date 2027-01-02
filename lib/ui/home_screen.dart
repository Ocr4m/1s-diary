import 'dart:async';

import 'package:app/app/providers.dart';
import 'package:app/app/routes.dart';
import 'package:app/app/theme.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/month_progress.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/children_screen.dart';
import 'package:app/ui/app_mark.dart';
import 'package:app/ui/finish_month.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/month_state_pill.dart';
import 'package:app/ui/month_title_hero.dart';
import 'package:app/ui/month_strip.dart';
import 'package:app/ui/share_hint_sheet.dart';
import 'package:app/ui/share_steps.dart';
import 'package:app/ui/states.dart';
import 'package:app/ui/undo_snack_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How far back "New month" offers months, besides the current one.
const int NEW_MONTH_CHOICES_BACK = 12;

/// Key of the app bar's menu, where "New month" lives.
const Key HOME_MENU_KEY = Key('home-menu');

enum HomeMenuAction { newMonth }

enum _MonthCardAction { remove }

/// Where the app opens: every month, newest first, with each child's progress in it.
///
/// A month opens on the child the parent viewed last; the calendar switches between children.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// True while an action runs, so a double tap can't open two dialogs.
  bool _busy = false;

  /// The first run asks for a child once; cancelling leaves the empty state's button.
  bool _askedForFirstChild = false;

  @override
  Widget build(BuildContext context) {
    final children = ref.watch(childrenProvider);
    final overviews = ref.watch(monthOverviewsProvider);
    final hasChildren = children.value?.isNotEmpty ?? false;
    // Not under another screen: the children screen the tour opens, or a receive screen that
    // asks for the child itself. Coming back on top rebuilds this, so the question follows.
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    if ((children.value?.isEmpty ?? false) && onTop) {
      _askForFirstChildOnce();
    }
    final hasMonths = overviews.value?.isNotEmpty ?? false;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: CustomScrollView(
        slivers: <Widget>[
          SliverAppBar.large(
            title: const _HomeTitle(),
            actions: <Widget>[
              // Sharing creates months by itself; the empty home keeps a visible button instead.
              if (hasChildren && hasMonths)
                PopupMenuButton<HomeMenuAction>(
                  key: HOME_MENU_KEY,
                  tooltip: l10n.homeMenuTooltip,
                  enabled: !_busy,
                  onSelected: (_) => _exclusive(_newMonth),
                  itemBuilder: (_) => <PopupMenuEntry<HomeMenuAction>>[
                    PopupMenuItem(
                      value: HomeMenuAction.newMonth,
                      child: ListTile(
                        leading: const Icon(Icons.add),
                        title: Text(l10n.homeNewMonth),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              IconButton(
                tooltip: l10n.settingsTitle,
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => Navigator.of(context).pushNamed(SETTINGS_ROUTE),
              ),
            ],
          ),
          _body(children, overviews),
        ],
      ),
    );
  }

  /// What fills the page under the title: a state, centred in the room left, or the month list.
  Widget _body(AsyncValue<List<Child>> children, AsyncValue<List<MonthOverview>> overviews) {
    final l10n = AppLocalizations.of(context);
    final childList = children.value;
    final overviewList = overviews.value;
    if (children.hasError || overviews.hasError) {
      return _centered(ErrorState(message: l10n.homeLoadError, onRetry: () => reloadMonths(ref)));
    }
    if (childList == null || overviewList == null) {
      return _centered(const CircularProgressIndicator());
    }
    if (childList.isEmpty) {
      return _centered(
        EmptyState(
          icon: Icons.child_care,
          title: l10n.homeAskForChildTitle,
          message: l10n.homeAskForChildMessage,
          action: FilledButton.icon(
            onPressed: _busy ? null : () => _exclusive(_addChild),
            icon: const Icon(Icons.person_add),
            label: Text(l10n.homeAddChild),
          ),
        ),
      );
    }
    if (overviewList.isEmpty) {
      return _centered(
        EmptyState(
          title: l10n.homeFirstMonthTitle,
          message: l10n.homeFirstMonthHint,
          action: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const ShareSteps(),
              const SizedBox(height: SPACE_L),
              const OpenGooglePhotosButton(),
              const SizedBox(height: SPACE_S),
              TextButton.icon(
                onPressed: _busy ? null : () => _exclusive(_newMonth),
                icon: const Icon(Icons.add),
                label: Text(l10n.homeNewMonth),
              ),
            ],
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(SPACE_M, SPACE_S, SPACE_M, SPACE_XL),
      sliver: SliverList.separated(
        itemCount: overviewList.length,
        separatorBuilder: (_, _) => const SizedBox(height: SPACE_M),
        itemBuilder: (context, index) {
          final overview = overviewList[index];
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: CONTENT_MAX_WIDTH),
              child: FadeIn(
                child: _MonthCard(
                  key: Key('month-${overview.year}-${overview.month}'),
                  overview: overview,
                  onTap: _busy ? null : () => _exclusive(() => _open(overview)),
                  onOpenChild: _busy ? null : (entry) => _exclusive(() => _openChild(entry)),
                  onRemove: overview.isRemovable && !_busy
                      ? () => _exclusive(() => _remove(overview))
                      : null,
                  onFinish: _busy ? null : (summary) => _exclusive(() => _finish(summary)),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _centered(Widget child) {
    // Scrolls on its own: a sliver sizing itself to the content gets the empty states' height
    // wrong by a few pixels.
    return SliverFillRemaining(child: CenteredScroll(child: child));
  }

  void _askForFirstChildOnce() {
    if (_askedForFirstChild) {
      return;
    }
    _askedForFirstChild = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_exclusive(_addChild));
      }
    });
  }

  /// Runs one action at a time and refreshes the months afterwards, whatever happened.
  Future<void> _exclusive(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await runReportingFailure(context, 'A home screen action', action);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        // Calendars, shares and renders change the counts and statuses shown here.
        ref.invalidate(monthsProvider);
      }
    }
  }

  Future<void> _addChild() async {
    await addChildInteractively(context, ref);
  }

  Future<void> _open(MonthOverview overview) async {
    await _openChild(overview.entryFor(ref.read(lastViewedChildProvider)));
  }

  Future<void> _openChild(ChildMonth entry) async {
    ref.read(lastViewedChildProvider.notifier).remember(entry.child.id);
    await Navigator.of(context).pushNamed(monthRoute(entry.summary.id));
  }

  Future<void> _finish(MonthSummary summary) async {
    await confirmAndMarkDone(context, ref, summary);
  }

  /// Undoes a mistaken "New month": discards every child's still empty month at once; the
  /// parent can undo it for a while.
  Future<void> _remove(MonthOverview overview) async {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final title = formatMonth(overview.year, overview.month, locale: locale);
    await ref
        .read(undoWindowProvider.notifier)
        .perform(
          childIds: {for (final entry in overview.entries) entry.child.id},
          action: (repository) async {
            for (final entry in overview.entries) {
              await repository.discardMonth(entry.summary.id);
            }
          },
        );
    if (mounted) {
      showUndoSnackBar(context, ref, l10n.homeMonthRemoved(title));
    }
  }

  /// Asks only for the month, creates a draft of it for every child and opens the calendar of
  /// the child viewed last.
  Future<void> _newMonth() async {
    final repository = ref.read(monthRepositoryProvider);
    final children = await ref.read(childrenProvider.future);
    // The menu that leads here only shows with children; this just guards children.first.
    if (children.isEmpty) {
      return;
    }
    final overviews = await ref.read(monthOverviewsProvider.future);
    if (!mounted) {
      return;
    }
    final chosen = await showDialog<(int, int)>(
      context: context,
      builder: (_) => NewMonthDialog(
        now: ref.read(clockProvider)(),
        existing: <(int, int)>{for (final overview in overviews) (overview.year, overview.month)},
      ),
    );
    if (chosen == null || !mounted) {
      return;
    }
    final (year, month) = chosen;
    // An undo after this would remove the new month again.
    await ref.read(undoWindowProvider.notifier).settle();
    final monthIds = <int, int>{
      for (final child in children) child.id: await repository.openMonth(child.id, year, month),
    };
    final lastViewed = ref.read(lastViewedChildProvider);
    final childId = monthIds.containsKey(lastViewed) ? lastViewed! : children.first.id;
    ref.read(lastViewedChildProvider.notifier).remember(childId);
    ref.invalidate(monthsProvider);
    if (mounted) {
      await Navigator.of(context).pushNamed(monthRoute(monthIds[childId]!));
    }
  }
}

/// One month with a block per child: name, state in words, the month's thumbnails and, once
/// shared, a way to finish it. A month every child finished shrinks to one line.
class _MonthCard extends ConsumerWidget {
  const _MonthCard({
    super.key,
    required this.overview,
    required this.onTap,
    required this.onOpenChild,
    required this.onRemove,
    required this.onFinish,
  });

  final MonthOverview overview;

  /// Opens the child last viewed; a child's own row opens that child with [onOpenChild].
  final VoidCallback? onTap;
  final void Function(ChildMonth entry)? onOpenChild;

  /// Null unless the month can be removed for all children right now.
  final VoidCallback? onRemove;

  /// Null while another action runs.
  final void Function(MonthSummary summary)? onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final now = ref.watch(clockProvider)();
    final today = LocalDate(now.year, now.month, now.day);
    final states = <ChildMonthState>[
      for (final entry in overview.entries) monthStateOf(entry.summary, today),
    ];
    final allDone = states.every((state) => state == ChildMonthState.done);
    final allShared = states.every((state) => state == ChildMonthState.shared);
    final freed = overview.entries.fold<int>(0, (sum, entry) => sum + entry.summary.storageBytes);
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(SPACE_M),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    // Very large text puts the space on its own line instead of splitting the month.
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        MonthTitleHero(
                          tag: monthHeroTag(overview.year, overview.month),
                          child: Text(
                            formatMonth(overview.year, overview.month, locale: locale),
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        if (allShared)
                          Padding(
                            padding: const EdgeInsets.only(right: SPACE_S),
                            child: Text(
                              l10n.homeFreesTotal(formatStorage(freed, locale: locale)),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (onRemove case final remove?)
                    PopupMenuButton<_MonthCardAction>(
                      tooltip: l10n.homeMonthOptionsTooltip,
                      onSelected: (_) => remove(),
                      itemBuilder: (_) => <PopupMenuEntry<_MonthCardAction>>[
                        PopupMenuItem(
                          value: _MonthCardAction.remove,
                          child: ListTile(
                            leading: const Icon(Icons.delete_outline),
                            title: Text(l10n.homeRemoveMonth),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    )
                  else
                    Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
                ],
              ),
              if (allDone) ...<Widget>[
                const SizedBox(height: SPACE_S),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        overview.entries.map((entry) => entry.child.name).join(', '),
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                    const MonthStatePill(state: ChildMonthState.done, openDays: 0),
                  ],
                ),
              ] else
                for (var index = 0; index < overview.entries.length; index++) ...<Widget>[
                  const SizedBox(height: SPACE_S),
                  _ChildProgress(
                    entry: overview.entries[index],
                    state: states[index],
                    openDays: openDaysOf(overview.entries[index].summary, today),
                    onOpen: onOpenChild,
                    onFinish: onFinish,
                  ),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ChildProgress extends ConsumerWidget {
  const _ChildProgress({
    required this.entry,
    required this.state,
    required this.openDays,
    required this.onOpen,
    required this.onFinish,
  });

  final ChildMonth entry;
  final ChildMonthState state;
  final int openDays;

  /// Opens this child's calendar: the parent tapped the row of the child they meant.
  final void Function(ChildMonth entry)? onOpen;
  final void Function(MonthSummary summary)? onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final summary = entry.summary;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final open = onOpen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InkWell(
          onTap: open == null ? null : () => open(entry),
          borderRadius: BorderRadius.circular(RADIUS_S),
          // A done row is only its name and pill, still a full-size tap target.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _header(context, theme, secondary),
                // A done month's files are gone, so there is nothing to show and no plan to load.
                if (state != ChildMonthState.done) ...<Widget>[
                  const SizedBox(height: SPACE_S),
                  _Strip(monthId: summary.id),
                ],
              ],
            ),
          ),
        ),
        if (state == ChildMonthState.shared && onFinish != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => onFinish!(summary),
              child: Text(
                AppLocalizations.of(context)
                    .homeFinish(formatStorage(summary.storageBytes, locale: locale)),
              ),
            ),
          ),
      ],
    );
  }

  /// The child's name with the pill and the count: on one line while they fit, the pill and
  /// count below the name when a long name or a large font leaves them no room.
  Widget _header(BuildContext context, ThemeData theme, TextStyle? secondary) {
    final summary = entry.summary;
    final l10n = AppLocalizations.of(context);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: SPACE_XS,
      children: <Widget>[
        Text(entry.child.name, style: theme.textTheme.bodyLarge),
        Wrap(
          spacing: SPACE_S,
          runSpacing: SPACE_XS,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            MonthStatePill(state: state, openDays: openDays),
            if (state != ChildMonthState.done)
              Semantics(
                // "27/31" would be read as "27 slash 31".
                label: l10n.homeFilledCountSemantics(summary.filledCount, summary.dayCount),
                excludeSemantics: true,
                child: Text('${summary.filledCount}/${summary.dayCount}', style: secondary),
              ),
          ],
        ),
      ],
    );
  }
}

/// A month's thumbnails; reserves their height while loading so the card does not jump, and
/// shows nothing when the plan can't be loaded, as the card is still useful without it.
class _Strip extends ConsumerWidget {
  const _Strip({required this.monthId});

  final int monthId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Null while loading: the strip then only reserves its height.
    return MonthStrip(cells: ref.watch(monthStripProvider(monthId)).value);
  }
}

/// Lets the parent choose which month to start; pops with `(year, month)`. Months that already
/// exist are listed but can't be chosen. It defaults to the previous month, the usual case at
/// the start of a month, or else to the nearest free one.
class NewMonthDialog extends StatefulWidget {
  const NewMonthDialog({super.key, required this.now, required this.existing});

  final DateTime now;
  final Set<(int, int)> existing;

  @override
  State<NewMonthDialog> createState() => _NewMonthDialogState();
}

class _NewMonthDialogState extends State<NewMonthDialog> {
  late final List<(int, int)> _choices = <(int, int)>[
    for (var back = 0; back <= NEW_MONTH_CHOICES_BACK; back++)
      _yearMonth(DateTime(widget.now.year, widget.now.month - back)),
  ];
  late (int, int)? _selected = _initialChoice();

  (int, int)? _initialChoice() {
    final previous = _yearMonth(DateTime(widget.now.year, widget.now.month - 1));
    if (!widget.existing.contains(previous)) {
      return previous;
    }
    return _choices.where((choice) => !widget.existing.contains(choice)).firstOrNull;
  }

  static (int, int) _yearMonth(DateTime date) => (date.year, date.month);

  DropdownMenuItem<(int, int)> _choice(
    int year,
    int month,
    String locale, {
    required bool started,
    required AppLocalizations l10n,
  }) {
    final label = formatMonth(year, month, locale: locale);
    final disabledColor = Theme.of(context).disabledColor;
    return DropdownMenuItem(
      value: (year, month),
      enabled: !started,
      child: started
          ? Text(l10n.newMonthStarted(label), style: TextStyle(color: disabledColor))
          : Text(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = _selected;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return AlertDialog(
      title: Text(l10n.homeNewMonth),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.newMonthDialogMessage),
          const SizedBox(height: SPACE_M),
          DropdownButton<(int, int)>(
            value: selected,
            isExpanded: true,
            items: <DropdownMenuItem<(int, int)>>[
              for (final (year, month) in _choices)
                _choice(
                  year,
                  month,
                  locale,
                  started: widget.existing.contains((year, month)),
                  l10n: l10n,
                ),
            ],
            onChanged: (choice) => setState(() => _selected = choice),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonCancel)),
        FilledButton(
          onPressed: selected == null ? null : () => Navigator.of(context).pop(selected),
          child: Text(l10n.newMonthStart),
        ),
      ],
    );
  }
}

/// The app's icon and name. The icon is drawn at the title's own size, so it grows and shrinks
/// with the collapsing bar and the font size.
class _HomeTitle extends StatelessWidget {
  const _HomeTitle();

  /// A little taller than the letters, as an icon beside a word looks smaller than it is.
  static const double _MARK_TO_FONT = 1.15;
  static const double _GAP_TO_MARK = 0.25;
  static const double _FALLBACK_FONT_SIZE = 22;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fontSize = DefaultTextStyle.of(context).style.fontSize ?? _FALLBACK_FONT_SIZE;
    final markSize = MediaQuery.textScalerOf(context).scale(fontSize) * _MARK_TO_FONT;
    return Semantics(
      label: l10n.appTitle,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppMark(size: markSize),
          SizedBox(width: markSize * _GAP_TO_MARK),
          Flexible(child: Text(l10n.appTitle, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}
