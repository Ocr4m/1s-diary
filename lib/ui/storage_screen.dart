import 'dart:async';

import 'package:app/app/providers.dart';
import 'package:app/app/theme.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/month_progress.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/finish_month.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/month_state_pill.dart';
import 'package:app/ui/states.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the months hold on this phone: done months keep no media, so they are left out of the
/// sum even if a few bytes remain.
int openStorageBytes(List<MonthOverview> overviews) {
  var total = 0;
  for (final overview in overviews) {
    for (final entry in overview.entries) {
      if (entry.summary.status != MonthStatus.done) {
        total += entry.summary.storageBytes;
      }
    }
  }
  return total;
}

/// Where the megabytes live: the total, then each child's month with its size and state. A
/// shared month can be finished here to free its space.
class StorageScreen extends ConsumerWidget {
  const StorageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final overviews = ref.watch(monthOverviewsProvider);
    return Scaffold(
      body: CustomScrollView(
        slivers: <Widget>[
          SliverAppBar.large(title: Text(l10n.settingsStorage)),
          ...switch (overviews) {
            AsyncData(:final value) => _content(context, ref, value),
            AsyncError() => <Widget>[
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorState(
                  message: l10n.homeLoadError,
                  onRetry: () => ref.invalidate(monthOverviewsProvider),
                ),
              ),
            ],
            _ => const <Widget>[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          },
        ],
      ),
    );
  }

  List<Widget> _content(BuildContext context, WidgetRef ref, List<MonthOverview> overviews) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final now = ref.watch(clockProvider)();
    final today = LocalDate(now.year, now.month, now.day);
    return <Widget>[
      SliverPadding(
        padding: const EdgeInsets.all(SPACE_M),
        sliver: SliverToBoxAdapter(
          child: Text(
            l10n.storageTotal(formatStorage(openStorageBytes(overviews), locale: locale)),
            style: theme.textTheme.titleMedium,
          ),
        ),
      ),
      SliverList(
        delegate: SliverChildListDelegate(<Widget>[
          for (final overview in overviews) ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(SPACE_M, SPACE_M, SPACE_M, SPACE_XS),
              child: Text(
                formatMonth(overview.year, overview.month, locale: locale),
                style: theme.textTheme.titleMedium,
              ),
            ),
            for (final entry in overview.entries) _StorageRow(entry: entry, today: today),
          ],
        ]),
      ),
    ];
  }
}

class _StorageRow extends ConsumerStatefulWidget {
  const _StorageRow({required this.entry, required this.today});

  final ChildMonth entry;
  final LocalDate today;

  @override
  ConsumerState<_StorageRow> createState() => _StorageRowState();
}

class _StorageRowState extends ConsumerState<_StorageRow> {
  /// Finish is asking or marking the month done; a second finish would fail on a month that is
  /// done by then.
  bool _finishing = false;

  /// Asks, then marks the month done; a failure is reported instead of escaping unhandled.
  Future<void> _finish(MonthSummary summary) async {
    if (_finishing) {
      return;
    }
    setState(() => _finishing = true);
    try {
      await runReportingFailure(context, 'Finishing month ${summary.id}', () async {
        await confirmAndMarkDone(context, ref, summary);
      });
    } finally {
      if (mounted) {
        setState(() => _finishing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final entry = widget.entry;
    final today = widget.today;
    final summary = entry.summary;
    final state = monthStateOf(summary, today);
    final theme = Theme.of(context);
    // Not a ListTile: its trailing widget may not take the whole width, which a long name with
    // the size and "Abschließen" at a large font does. Here the details drop below instead.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SPACE_M, vertical: SPACE_S),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: SPACE_S,
        runSpacing: SPACE_S,
        children: <Widget>[
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(entry.child.name, style: theme.textTheme.bodyLarge),
              const SizedBox(height: SPACE_XS),
              MonthStatePill(state: state, openDays: openDaysOf(summary, today)),
            ],
          ),
          if (state != ChildMonthState.done)
            Wrap(
              spacing: SPACE_S,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  formatStorage(summary.storageBytes, locale: locale),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (state == ChildMonthState.shared)
                  TextButton(
                    onPressed: _finishing ? null : () => unawaited(_finish(summary)),
                    child: Text(l10n.storageFinish),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
