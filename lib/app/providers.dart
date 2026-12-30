import 'dart:io';

import 'package:app/app/app_channel.dart';
import 'package:app/app/app_settings.dart';
import 'package:app/data/database.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/month_progress.dart';
import 'package:app/export/month_exporter.dart';
import 'package:app/import/filmstrip_cache.dart';
import 'package:app/import/media_analyzer.dart';
import 'package:app/import/media_store.dart';
import 'package:app/import/method_channel_media_analyzer.dart';
import 'package:app/render/method_channel_render_service.dart';
import 'package:app/render/render_files.dart';
import 'package:app/render/render_service.dart';
import 'package:app/share/share_importer.dart';
import 'package:app/share/share_source.dart';
import 'package:app/ui/clip_player.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Retry setting for providers that must show their first failure: Riverpod would otherwise
/// retry a failed load again and again, and screens would show a spinner instead of an error
/// with a Retry button.
Duration? noRetry(int retryCount, Object error) => null;

/// Runs a database read for a provider, logging a failure before it reaches the screen, which
/// only shows a plain message.
Future<T> _loggedLoad<T>(String what, Future<T> Function() load) async {
  try {
    return await load();
  } on Exception catch (error) {
    // Broad on purpose: drift reports a failed read in several exception types.
    debugPrint('Loading $what failed: $error');
    rethrow;
  }
}

/// Lets flows that outlive a screen (the share flow) show dialogs and navigate.
final navigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(),
);

/// The app's documents directory; resolved asynchronously, so `main` overrides it.
final appDocumentsDirectoryProvider = Provider<Directory>(
  (ref) => throw UnimplementedError('main() overrides appDocumentsDirectoryProvider'),
);

/// The on-device settings; resolved asynchronously, so `main` overrides it.
final appSettingsProvider = Provider<AppSettings>(
  (ref) => throw UnimplementedError('main() overrides appSettingsProvider'),
);

/// The language the parent chose, or `system`; the app rebuilds when it changes.
class LanguageChoiceNotifier extends Notifier<LanguageChoice> {
  @override
  LanguageChoice build() => ref.watch(appSettingsProvider).language;

  Future<void> choose(LanguageChoice choice) async {
    state = choice;
    await ref.read(appSettingsProvider).setLanguage(choice);
  }
}

final languageChoiceProvider = NotifierProvider<LanguageChoiceNotifier, LanguageChoice>(
  LanguageChoiceNotifier.new,
);

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase.production();
  ref.onDispose(database.close);
  return database;
});

final mediaStoreProvider = Provider<MediaStore>(
  (ref) => MediaStore(ref.watch(appDocumentsDirectoryProvider)),
);

final monthRepositoryProvider = Provider<MonthRepository>(
  (ref) => MonthRepository(ref.watch(databaseProvider), ref.watch(mediaStoreProvider)),
);

final mediaAnalyzerProvider = Provider<MediaAnalyzer>((ref) => const MethodChannelMediaAnalyzer());

final filmstripCacheProvider = Provider<FilmstripCache>(
  (ref) => FilmstripCache(ref.watch(mediaAnalyzerProvider), ref.watch(mediaStoreProvider)),
);

/// Which item's filmstrip to load; the video path is needed only the first time.
typedef FilmstripRequest = ({String key, String videoPath});

/// Frames of one item's filmstrip. Not retried: a failure shows a plain strip, and a retry would
/// rerun the slow native extraction; reopening the day tries again.
final filmstripProvider = FutureProvider.family<List<String>, FilmstripRequest>(
  (ref, request) => ref.watch(filmstripCacheProvider).framesFor(request.key, request.videoPath),
  isAutoDispose: true,
  retry: noRetry,
);

final clipPlayerFactoryProvider = Provider<ClipPlayerFactory>(
  (ref) => VideoFileClipPlayer.openIfPresent,
);

final renderServiceProvider = Provider<RenderService>((ref) => const MethodChannelRenderService());

final renderFilesProvider = Provider<RenderFiles>(
  (ref) => RenderFiles(ref.watch(appDocumentsDirectoryProvider)),
);

final monthExporterProvider = Provider<MonthExporter>(
  (ref) => MonthExporter(
    const PlatformVideoSharer(),
    ref.watch(monthRepositoryProvider),
    ref.watch(clockProvider),
  ),
);

final appChannelProvider = Provider<AppChannel>((ref) => const MethodChannelAppChannel());

/// One per process: the source registers the channel's call handler when it is created.
final shareSourceProvider = Provider<ShareSource>((ref) => MethodChannelShareSource());

final shareImporterProvider = Provider<ShareImporter>(
  (ref) => ShareImporter(
    ref.watch(shareSourceProvider),
    ref.watch(mediaAnalyzerProvider),
    ref.watch(mediaStoreProvider),
  ),
);

/// Names the long work that owns the app right now (`'rendering'`, `'importing'`), or null.
/// A share arriving meanwhile is refused: both write the same month plans and files.
class BusyWork extends Notifier<String?> {
  @override
  String? build() => null;

  void start(String work) {
    state = work;
  }

  void finish() {
    state = null;
  }
}

final busyWorkProvider = NotifierProvider<BusyWork, String?>(BusyWork.new);

/// Deletes media no open month needs, and partial or unneeded renders. Runs once per app start,
/// before any import or render can begin: the start screen awaits it and both start behind that
/// screen. Never retried: Riverpod would otherwise rerun a failed cleanup later, possibly while
/// an import or a render is writing files nothing references yet.
final orphanCleanupProvider = FutureProvider<void>((ref) async {
  final repository = ref.read(monthRepositoryProvider);
  // Leftover files only cost space; the next app start tries again.
  try {
    await repository.collectOrphans();
  } on FileSystemException catch (error) {
    debugPrint('Removing unused media failed: ${error.message}');
  }
  try {
    await ref
        .read(renderFilesProvider)
        .sweep(openMonthRenders: await repository.openMonthRenders());
  } on FileSystemException catch (error) {
    debugPrint('Removing unused renders failed: ${error.message}');
  }
}, retry: noRetry);

final childrenProvider = FutureProvider<List<Child>>((ref) {
  final repository = ref.watch(monthRepositoryProvider);
  return _loggedLoad('the children', repository.children);
}, retry: noRetry);

final monthsProvider = FutureProvider.family<List<MonthSummary>, int>((ref, childId) {
  final repository = ref.watch(monthRepositoryProvider);
  return _loggedLoad('the months of child $childId', () => repository.months(childId));
}, retry: noRetry);

final monthPlanProvider = FutureProvider.family<MonthPlan, int>((ref, monthId) {
  final repository = ref.watch(monthRepositoryProvider);
  return _loggedLoad('month $monthId', () => repository.loadPlan(monthId));
}, retry: noRetry);

/// The home strip of a month: its plan's cells up to today. Load failures show as no strip,
/// since the card must stay usable without it.
final monthStripProvider = FutureProvider.family<List<StripCell>, int>((ref, monthId) async {
  final plan = await ref.watch(monthPlanProvider(monthId).future);
  final now = ref.watch(clockProvider)();
  return monthStrip(plan, LocalDate(now.year, now.month, now.day));
}, retry: noRetry);

/// Loads everything the month screens show again after a failure.
void reloadMonths(WidgetRef ref) {
  ref.invalidate(childrenProvider);
  ref.invalidate(monthsProvider);
  ref.invalidate(monthPlanProvider);
}

/// A month's owner and summary; null parts when the month is not listed (yet).
class MonthContext {
  const MonthContext({this.child, this.summary});

  final Child? child;
  final MonthSummary? summary;
}

/// Finds the child whose month list holds [monthId]; the repository has no lookup by month.
final monthContextProvider = FutureProvider.family<MonthContext, int>((ref, monthId) async {
  for (final child in await ref.watch(childrenProvider.future)) {
    final months = await ref.watch(monthsProvider(child.id).future);
    final summary = months.where((candidate) => candidate.id == monthId).firstOrNull;
    if (summary != null) {
      return MonthContext(child: child, summary: summary);
    }
  }
  return const MonthContext();
}, retry: noRetry);

/// One child's row of a calendar month.
class ChildMonth {
  const ChildMonth({required this.child, required this.summary});

  final Child child;
  final MonthSummary summary;
}

/// A calendar month across the children who have it, in the children's order.
class MonthOverview {
  const MonthOverview({required this.year, required this.month, required this.entries});

  final int year;
  final int month;
  final List<ChildMonth> entries;

  /// True when no child has picked anything for this month and none marked it done, so
  /// removing it for everyone only undoes a mistaken "New month".
  bool get isRemovable {
    return entries.every(
      (entry) => entry.summary.itemCount == 0 && entry.summary.status != MonthStatus.done,
    );
  }

  /// [preferredChildId]'s row when that child has this month, otherwise the first child's.
  ChildMonth entryFor(int? preferredChildId) {
    return entries.where((entry) => entry.child.id == preferredChildId).firstOrNull ??
        entries.first;
  }
}

/// Every month any child has, newest first.
final monthOverviewsProvider = FutureProvider<List<MonthOverview>>((ref) async {
  final byMonth = <(int, int), List<ChildMonth>>{};
  for (final child in await ref.watch(childrenProvider.future)) {
    for (final summary in await ref.watch(monthsProvider(child.id).future)) {
      byMonth
          .putIfAbsent((summary.year, summary.month), () => <ChildMonth>[])
          .add(ChildMonth(child: child, summary: summary));
    }
  }
  final keys = byMonth.keys.toList()
    ..sort((a, b) {
      final (yearA, monthA) = a;
      final (yearB, monthB) = b;
      return yearA != yearB ? yearB.compareTo(yearA) : monthB.compareTo(monthA);
    });
  return <MonthOverview>[
    for (final key in keys) MonthOverview(year: key.$1, month: key.$2, entries: byMonth[key]!),
  ];
}, retry: noRetry);

/// The child whose calendar the parent looked at last, so the next month opens on them too.
/// Kept in memory only: after a restart the first child is a fine default.
class LastViewedChild extends Notifier<int?> {
  @override
  int? build() => null;

  void remember(int childId) {
    state = childId;
  }
}

final lastViewedChildProvider = NotifierProvider<LastViewedChild, int?>(LastViewedChild.new);
