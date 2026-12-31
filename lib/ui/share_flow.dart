import 'dart:async';

import 'package:app/app/providers.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_builder.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/share_allocation.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/share/share_source.dart';
import 'package:app/ui/share_receive_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:app/domain/share_allocation.dart' show YearMonth;

/// What [busyWorkProvider] names while a share is being imported.
const String IMPORTING_WORK = 'importing';

/// What the parent sees when a share arrives while another job owns the app: [work] is what
/// [busyWorkProvider] names, importing or rendering.
String busyMessage(AppLocalizations l10n, String work) {
  return work == IMPORTING_WORK ? l10n.busyImporting : l10n.busyRendering;
}

/// How the shared items were sorted into months.
class ShareResult {
  const ShareResult({
    required this.added,
    required this.reopened,
    required this.skippedDone,
    required this.mostAdded,
  });

  /// New items per month, counting only the month the item was captured in.
  final Map<YearMonth, int> added;

  /// Months that were rendered or exported and are drafts again because they changed.
  final List<YearMonth> reopened;

  /// Items per done month, which stay untouched.
  final Map<YearMonth, int> skippedDone;

  /// The month that got the most new items; null when nothing was added.
  final YearMonth? mostAdded;
}

/// Sorts [items] into [childId]'s months and saves the changed plans.
///
/// An item the child's months already hold with a date the parent confirmed or changed keeps
/// that date, so it joins the month that holds it, where it is already known, instead of
/// coming back on its guessed day.
///
/// A month without items is built from scratch; otherwise new items join the parent's edits.
/// Items a month already has change nothing and are not saved: saving would turn a rendered
/// month back into a draft. Items near a month's edge also join the neighbouring month's
/// borrow pool, but only if that month exists or gets own items in this share, and they get no
/// day of their own there.
Future<ShareResult> saveShare(
  MonthRepository repository,
  int childId,
  List<MediaItem> items,
  OffsetAt offsetAt,
) async {
  final existing = <YearMonth, MonthSummary>{
    for (final summary in await repository.months(childId))
      (year: summary.year, month: summary.month): summary,
  };
  final stored = await repository.storedItemsByKey(childId, items.map((item) => item.key));
  final allocation = allocateShare(
    _withoutRepeats(<MediaItem>[for (final item in items) _withStoredDate(item, stored[item.key])]),
    existing: <YearMonth, MonthStatus>{
      for (final entry in existing.entries) entry.key: entry.value.status,
    },
    offsetAt: offsetAt,
  );
  final added = <YearMonth, int>{};
  final reopened = <YearMonth>[];
  final months = <YearMonth>{...allocation.own.keys, ...allocation.pool.keys}.toList()
    ..sort(_compareMonths);
  for (final month in months) {
    final own = allocation.own[month] ?? const <MediaItem>[];
    final status = existing[month]?.status;
    final finished = status == MonthStatus.rendered || status == MonthStatus.exported;
    if (own.isEmpty && finished) {
      // Pool items alone must not turn a rendered or exported neighbour back into a draft.
      continue;
    }
    // A pool entry never creates a month; an own entry may.
    final monthId = own.isEmpty
        ? existing[month]!.id
        : await repository.openMonth(childId, month.year, month.month);
    final plan = await repository.loadPlan(monthId);
    final ownNew = _notIn(plan, own);
    final newOwn = <String>{for (final item in ownNew) item.key};
    // A finished month reopened by its own new items takes the pool items too; otherwise they
    // would reopen it on their own.
    final pool = finished && newOwn.isEmpty
        ? const <MediaItem>[]
        : _notIn(plan, allocation.pool[month] ?? const <MediaItem>[]);
    final hasNewPool = pool.isNotEmpty;
    if (newOwn.isEmpty && !hasNewPool) {
      continue;
    }
    var merged = plan;
    if (ownNew.isNotEmpty) {
      merged = plan.items.isEmpty
          ? buildMonth(year: plan.year, month: plan.month, items: ownNew, offsetAt: offsetAt)
          : plan.addItems(ownNew, offsetAt);
    }
    if (pool.isNotEmpty) {
      merged = merged.addItems(pool, offsetAt);
    }
    await repository.savePlan(monthId, merged);
    if (newOwn.isNotEmpty) {
      added[month] = newOwn.length;
    }
    if (finished) {
      reopened.add(month);
    }
  }
  return ShareResult(
    added: added,
    reopened: reopened,
    skippedDone: <YearMonth, int>{
      for (final entry in allocation.skippedDone.entries) entry.key: entry.value.length,
    },
    mostAdded: _mostAdded(added),
  );
}

/// [item] with the date of its [stored] copy when the parent settled that one.
MediaItem _withStoredDate(MediaItem item, MediaItem? stored) {
  if (stored == null || stored.dateUncertain) {
    return item;
  }
  return item.copyWith(createTimeUtc: stored.createTimeUtc, dateUncertain: false);
}

/// The items of one share without a second name of a capture already in it.
List<MediaItem> _withoutRepeats(List<MediaItem> items) {
  final kept = <MediaItem>[];
  for (final item in items) {
    if (!kept.any(item.isSameCaptureAs)) {
      kept.add(item);
    }
  }
  return kept;
}

/// [items] the month's plan holds neither by key nor as the same capture under another key.
List<MediaItem> _notIn(MonthPlan plan, List<MediaItem> items) {
  return <MediaItem>[
    for (final item in items)
      if (!plan.items.containsKey(item.key) && !plan.items.values.any(item.isSameCaptureAs)) item,
  ];
}

int _compareMonths(YearMonth a, YearMonth b) {
  return a.year != b.year ? a.year.compareTo(b.year) : a.month.compareTo(b.month);
}

/// The month with the most new items; the later month wins a tie, as the newer memories.
YearMonth? _mostAdded(Map<YearMonth, int> added) {
  YearMonth? best;
  for (final month in added.keys.toList()..sort(_compareMonths)) {
    if (best == null || added[month]! >= added[best]!) {
      best = month;
    }
  }
  return best;
}

/// Takes the items other apps shared and shows the receive screen for them on top of home; a
/// refusal dialog instead while a render or another import owns the app. Does nothing when
/// nothing is pending.
Future<void> handlePendingShare(ProviderContainer container) async {
  final navigator = container.read(navigatorKeyProvider).currentState;
  if (navigator == null) {
    // Not mounted yet; the items stay pending until the next call.
    return;
  }
  await _waitForCleanup(container);
  final List<Uri> uris;
  try {
    uris = await container.read(shareSourceProvider).takePending();
  } on ShareCopyException catch (error) {
    debugPrint('Reading the shared items failed: ${error.message}');
    return;
  }
  if (uris.isEmpty || !navigator.mounted) {
    return;
  }
  final busy = container.read(busyWorkProvider);
  if (busy != null) {
    await showDialog<void>(
      context: navigator.context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(l10n.busyTitle),
          content: Text(busyMessage(l10n, busy)),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonOk)),
          ],
        );
      },
    );
    return;
  }
  // Back to home first: a screen left open below could later save a plan without the shared
  // items, and an unanswered receive screen would otherwise stack under the new one.
  navigator.popUntil((route) => route.isFirst);
  await navigator.push(MaterialPageRoute<void>(builder: (_) => ShareReceiveScreen(uris: uris)));
}

/// The start-up cleanup deletes media no month references yet, which is what freshly imported
/// files are; an import must not begin before it ends.
Future<void> _waitForCleanup(ProviderContainer container) async {
  try {
    await container.read(orphanCleanupProvider.future);
  } on Exception catch (error) {
    // Broad on purpose: a failed cleanup only leaves files behind and must not block a share.
    debugPrint('Start-up cleanup failed: $error');
  }
}
