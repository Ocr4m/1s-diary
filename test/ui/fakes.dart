import 'dart:async';
import 'dart:io';

import 'package:app/app/app_channel.dart';
import 'package:app/app/background_work.dart';
import 'package:app/app/feedback.dart';
import 'package:app/app/app_settings.dart';
import 'package:app/app/providers.dart';
import 'package:app/app/routes.dart';
import 'package:app/app/theme.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/data/months_snapshot.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/export/month_exporter.dart';
import 'package:app/import/filmstrip_cache.dart';
import 'package:app/import/media_analyzer.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/render/render_files.dart';
import 'package:app/render/render_request.dart';
import 'package:app/render/render_service.dart';
import 'package:app/share/share_importer.dart';
import 'package:app/share/share_source.dart';
import 'package:app/ui/clip_player.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

const int GIB = 1024 * 1024 * 1024;

/// The English words the screens show, so tests name a message rather than repeat its text.
final AppLocalizations en = lookupAppLocalizations(const Locale('en'));

/// In-memory repository that records the calls the screens make.
class FakeMonthRepository implements MonthRepository {
  FakeMonthRepository({
    List<Child> children = const <Child>[],
    Map<int, List<MonthSummary>> months = const <int, List<MonthSummary>>{},
    Map<int, MonthPlan> plans = const <int, MonthPlan>{},
  }) : _children = List<Child>.of(children),
       _months = <int, List<MonthSummary>>{
         for (final entry in months.entries) entry.key: List<MonthSummary>.of(entry.value),
       },
       plans = Map<int, MonthPlan>.of(plans);

  final List<Child> _children;
  final Map<int, List<MonthSummary>> _months;
  final Map<int, MonthPlan> plans;
  final List<String> addedChildren = <String>[];
  final List<int> markedDone = <int>[];
  final List<int> discarded = <int>[];
  final Map<int, MonthPlan> savedPlans = <int, MonthPlan>{};
  final List<(int, int, int)> openedMonths = <(int, int, int)>[];
  int monthsCalls = 0;

  /// When set, [months] answers only once it completes.
  Completer<void>? monthsGate;

  /// When set, [months] fails with it.
  Exception? monthsFailure;

  /// When set, [children] fails with it.
  Exception? childrenFailure;

  /// When set, [loadPlan] fails with it.
  Exception? loadPlanFailure;

  /// When set, [openMonth] fails with it.
  Exception? openMonthFailure;

  /// When set, [addChild] and [renameChild] fail with it.
  Exception? childWriteFailure;

  /// When set, [discardMonth] fails with it.
  Exception? discardFailure;
  int collectOrphansCalls = 0;
  Exception? collectOrphansFailure;

  /// Id given to the first month [openMonth] creates; later ones count up from it.
  static const int NEW_MONTH_ID = 100;
  int _createdMonths = 0;
  final List<(int, String)> renamed = <(int, String)>[];

  @override
  Future<List<Child>> children() async {
    final failure = childrenFailure;
    if (failure != null) {
      throw failure;
    }
    return List<Child>.unmodifiable(_children);
  }

  @override
  Future<Child> addChild(String name) async {
    final failure = childWriteFailure;
    if (failure != null) {
      throw failure;
    }
    addedChildren.add(name);
    final child = Child(id: _children.length + 1, name: name);
    _children.add(child);
    return child;
  }

  @override
  Future<void> renameChild(int childId, String name) async {
    final failure = childWriteFailure;
    if (failure != null) {
      throw failure;
    }
    renamed.add((childId, name));
    final index = _children.indexWhere((child) => child.id == childId);
    _children[index] = Child(id: childId, name: name);
  }

  @override
  Future<List<MonthSummary>> months(int childId) async {
    monthsCalls++;
    await monthsGate?.future;
    final failure = monthsFailure;
    if (failure != null) {
      throw failure;
    }
    return List<MonthSummary>.unmodifiable(_months[childId] ?? const <MonthSummary>[]);
  }

  /// Answers a listed month's id; otherwise lists a new empty draft under the next id from
  /// [NEW_MONTH_ID] on, like the real repository creating one.
  @override
  Future<int> openMonth(int childId, int year, int month) async {
    final failure = openMonthFailure;
    if (failure != null) {
      throw failure;
    }
    openedMonths.add((childId, year, month));
    final months = _months.putIfAbsent(childId, () => <MonthSummary>[]);
    final listed = months.where((summary) => summary.year == year && summary.month == month);
    if (listed.isNotEmpty) {
      return listed.first.id;
    }
    final id = NEW_MONTH_ID + _createdMonths++;
    months.add(
      MonthSummary(
        id: id,
        childId: childId,
        year: year,
        month: month,
        status: MonthStatus.draft,
        filledCount: 0,
        itemCount: 0,
        dayCount: DateUtils.getDaysInMonth(year, month),
        storageBytes: 0,
        exportCount: 0,
      ),
    );
    plans[id] = MonthPlan(
      year: year,
      month: month,
      items: const <String, MediaItem>{},
      captureDays: const <String, LocalDate>{},
      slots: const <LocalDate, DaySlot>{},
    );
    return id;
  }

  @override
  Future<MonthPlan> loadPlan(int monthId) async {
    await loadPlanGate?.future;
    final failure = loadPlanFailure;
    if (failure != null) {
      throw failure;
    }
    return plans[monthId]!;
  }

  /// When set, [loadPlan] returns only once this completes.
  Completer<void>? loadPlanGate;

  /// When set, [savePlan] stores the plan only once this completes.
  Completer<void>? saveGate;

  /// When set, every [savePlan] fails with it after passing the gate.
  Exception? saveFailure;

  @override
  Future<void> savePlan(int monthId, MonthPlan plan) async {
    await saveGate?.future;
    final failure = saveFailure;
    if (failure != null) {
      throw failure;
    }
    savedPlans[monthId] = plan;
    plans[monthId] = plan;
  }

  final List<(int, String)> confirmedDates = <(int, String)>[];
  final List<({int childId, int fromMonthId, String itemKey, LocalDate to})> moves =
      <({int childId, int fromMonthId, String itemKey, LocalDate to})>[];

  /// When set, [confirmDate] and [moveItem] fail with it.
  Exception? dateFailure;

  /// Called once [confirmDate] or [moveItem] has written, e.g. to fail the reload after it.
  void Function()? afterDateWrite;

  @override
  Future<void> confirmDate(int monthId, String itemKey) async {
    final failure = dateFailure;
    if (failure != null) {
      throw failure;
    }
    confirmedDates.add((monthId, itemKey));
    final plan = plans[monthId]!;
    plans[monthId] = MonthPlan(
      year: plan.year,
      month: plan.month,
      items: <String, MediaItem>{
        ...plan.items,
        itemKey: plan.items[itemKey]!.copyWith(dateUncertain: false),
      },
      captureDays: plan.captureDays,
      slots: plan.slots,
      dismissedDays: plan.dismissedDays,
    );
    afterDateWrite?.call();
  }

  /// Moves the item with the plan's own edits, like the real repository without the database.
  @override
  Future<int> moveItem({
    required int childId,
    required int fromMonthId,
    required String itemKey,
    required LocalDate to,
    required OffsetAt offsetAt,
  }) async {
    final failure = dateFailure;
    if (failure != null) {
      throw failure;
    }
    moves.add((childId: childId, fromMonthId: fromMonthId, itemKey: itemKey, to: to));
    final source = plans[fromMonthId]!;
    final moved = itemMovedTo(source.items[itemKey]!, to, offsetAt);
    plans[fromMonthId] = source.removeItem(itemKey, offsetAt);
    final inSource = to.year == source.year && to.month == source.month;
    final targetId = inSource ? fromMonthId : await openMonth(childId, to.year, to.month);
    plans[targetId] = plans[targetId]!.removeItem(itemKey, offsetAt).addMovedItem(moved, offsetAt);
    // A stand-in for the real copy rules: the child's other months simply drop their copy.
    for (final monthId in _monthIdsOf(childId)) {
      if (monthId != fromMonthId && monthId != targetId) {
        plans[monthId] = plans[monthId]!.removeItem(itemKey, offsetAt);
      }
    }
    afterDateWrite?.call();
    return targetId;
  }

  final List<({int childId, int monthId, String itemKey})> removals =
      <({int childId, int monthId, String itemKey})>[];

  /// When set, [removeItem] fails with it.
  Exception? removeFailure;

  @override
  Future<void> removeItem({
    required int childId,
    required int monthId,
    required String itemKey,
    required OffsetAt offsetAt,
  }) async {
    final failure = removeFailure;
    if (failure != null) {
      throw failure;
    }
    removals.add((childId: childId, monthId: monthId, itemKey: itemKey));
    for (final id in _monthIdsOf(childId)) {
      plans[id] = plans[id]!.removeItem(itemKey, offsetAt);
    }
  }

  /// The child's copies of [keys]; a trusted date wins over a guessed one.
  @override
  Future<Map<String, MediaItem>> storedItemsByKey(int childId, Iterable<String> keys) async {
    final found = <String, MediaItem>{};
    for (final monthId in _monthIdsOf(childId)) {
      for (final key in keys) {
        final copy = plans[monthId]?.items[key];
        if (copy != null && (found[key]?.dateUncertain ?? true)) {
          found[key] = copy;
        }
      }
    }
    return found;
  }

  Iterable<int> _monthIdsOf(int childId) {
    return <int>[
      for (final summary in _months[childId] ?? const <MonthSummary>[])
        if (plans.containsKey(summary.id)) summary.id,
    ];
  }

  @override
  Future<Set<String>> keysInMonth(int monthId) async => plans[monthId]?.items.keys.toSet() ?? {};

  final List<(int, String)> rendered = <(int, String)>[];

  /// When set, [renderOfOpenMonth] fails with it.
  Exception? renderOfOpenMonthFailure;

  /// When set, [markRendered] fails with it.
  Exception? markRenderedFailure;

  /// Shared with other fakes to check the order of calls across them.
  List<String>? callLog;

  /// Answers the summary's output path; a done month throws like the real repository.
  @override
  Future<String?> renderOfOpenMonth(int monthId) async {
    final failure = renderOfOpenMonthFailure;
    if (failure != null) {
      throw failure;
    }
    final summary = _months.values
        .expand((months) => months)
        .where((month) => month.id == monthId)
        .firstOrNull;
    if (summary?.status == MonthStatus.done) {
      throw MonthIsDoneException(monthId);
    }
    return summary?.outputPath;
  }

  @override
  Future<void> markRendered(int monthId, String outputPath) async {
    final failure = markRenderedFailure;
    if (failure != null) {
      throw failure;
    }
    rendered.add((monthId, outputPath));
    callLog?.add('markRendered');
    // Like the real repository: a new render is not yet exported.
    for (final months in _months.values) {
      final index = months.indexWhere((month) => month.id == monthId);
      if (index >= 0) {
        final old = months[index];
        months[index] = MonthSummary(
          id: old.id,
          childId: old.childId,
          year: old.year,
          month: old.month,
          status: MonthStatus.rendered,
          filledCount: old.filledCount,
          itemCount: old.itemCount,
          dayCount: old.dayCount,
          storageBytes: old.storageBytes,
          exportCount: old.exportCount,
          outputPath: outputPath,
        );
      }
    }
  }

  /// When set, [markDone] fails with it.
  Exception? markDoneFailure;

  /// When set, [markDone] marks the month only once this completes.
  Completer<void>? markDoneGate;

  @override
  Future<void> markDone(int monthId) async {
    await markDoneGate?.future;
    final failure = markDoneFailure;
    if (failure != null) {
      throw failure;
    }
    markedDone.add(monthId);
    callLog?.add('markDone');
  }

  @override
  Future<void> discardMonth(int monthId) async {
    final failure = discardFailure;
    if (failure != null) {
      throw failure;
    }
    discarded.add(monthId);
    for (final months in _months.values) {
      months.removeWhere((summary) => summary.id == monthId);
    }
  }

  @override
  Future<void> collectOrphans() async {
    collectOrphansCalls++;
    final failure = collectOrphansFailure;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Future<Map<int, String?>> openMonthRenders() async {
    return <int, String?>{
      for (final months in _months.values)
        for (final summary in months)
          if (summary.status != MonthStatus.done) summary.id: summary.outputPath,
    };
  }

  /// The latest snapshot, which the next [deferringFiles] belongs to.
  FakeMonthsSnapshot? _lastSnapshot;

  /// The deferred files of the action each snapshot was taken for.
  final Map<MonthsSnapshot, FakeDeferredFiles> _filesOf = <MonthsSnapshot, FakeDeferredFiles>{};
  int restores = 0;

  /// When set, [restore] writes only once this completes.
  Completer<void>? restoreGate;

  /// How often deferred files were released.
  int releases = 0;

  /// When set, every release of deferred files fails with it.
  Exception? releaseFailure;

  /// Copies the months and plans of [childIds]; plans are immutable, so a copy of the maps is
  /// enough to hold them as they are now.
  @override
  Future<MonthsSnapshot> snapshot(Set<int> childIds) async {
    callLog?.add('snapshot');
    return _lastSnapshot = FakeMonthsSnapshot(
      childIds: Set<int>.of(childIds),
      summaries: <int, List<MonthSummary>>{
        for (final childId in childIds)
          childId: List<MonthSummary>.of(_months[childId] ?? const <MonthSummary>[]),
      },
      plans: Map<int, MonthPlan>.of(plans),
    );
  }

  /// Puts the snapshot's children's months and plans back, dropping months they got since,
  /// like the real repository. Refuses a restore after the files of its action were released:
  /// the real one would bring back months whose media are gone.
  @override
  Future<void> restore(MonthsSnapshot snapshot) async {
    final saved = snapshot as FakeMonthsSnapshot;
    if (_filesOf[saved]?.released ?? false) {
      throw StateError('Restored after the deferred files were released');
    }
    await restoreGate?.future;
    restores++;
    callLog?.add('restore');
    for (final childId in saved.childIds) {
      for (final summary in _months[childId] ?? const <MonthSummary>[]) {
        plans.remove(summary.id);
      }
      final months = _months[childId] = List<MonthSummary>.of(saved.summaries[childId]!);
      for (final summary in months) {
        final plan = saved.plans[summary.id];
        if (plan != null) {
          plans[summary.id] = plan;
        }
      }
    }
  }

  /// Actions run on this fake itself, so tests see what they wrote in the same lists.
  @override
  DeferredFiles deferringFiles() {
    final files = FakeDeferredFiles(this);
    final snapshot = _lastSnapshot;
    if (snapshot != null) {
      _filesOf[snapshot] = files;
    }
    return files;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// What [FakeMonthRepository.snapshot] kept.
class FakeMonthsSnapshot implements MonthsSnapshot {
  FakeMonthsSnapshot({required this.childIds, required this.summaries, required this.plans});

  @override
  final Set<int> childIds;
  final Map<int, List<MonthSummary>> summaries;
  final Map<int, MonthPlan> plans;

  @override
  List<SnapshotMonth> get months => const <SnapshotMonth>[];
}

/// Counts releases on its [FakeMonthRepository].
class FakeDeferredFiles implements DeferredFiles {
  FakeDeferredFiles(this._owner);

  final FakeMonthRepository _owner;
  bool released = false;

  @override
  MonthRepository get repository => _owner;

  @override
  Future<void> release() async {
    released = true;
    _owner.releases++;
    _owner.callLog?.add('release');
    final failure = _owner.releaseFailure;
    if (failure != null) {
      throw failure;
    }
  }
}

class FakeMediaAnalyzer implements MediaAnalyzer {
  FakeMediaAnalyzer({this.free = 10 * GIB});

  final int free;

  @override
  Future<int> freeBytes() async => free;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// In-memory settings.
class FakeAppSettings implements AppSettings {
  /// [hintsSeen] acts like a parent who already saw the tour and every tip.
  FakeAppSettings({this.language = LanguageChoice.system, bool hintsSeen = false})
    : _tourSeen = hintsSeen,
      _allTipsSeen = hintsSeen;

  @override
  LanguageChoice language;
  bool _tourSeen;
  bool _allTipsSeen;
  final Set<String> _tipsSeen = <String>{};
  int resetHintsCalls = 0;

  @override
  bool notificationPermissionAsked = false;

  @override
  Future<void> setNotificationPermissionAsked() async {
    notificationPermissionAsked = true;
  }

  @override
  Future<void> setLanguage(LanguageChoice choice) async {
    language = choice;
  }

  @override
  bool get tourSeen => _tourSeen;

  @override
  Future<void> setTourSeen() async {
    _tourSeen = true;
  }

  @override
  bool isTipSeen(String tipId) => _allTipsSeen || _tipsSeen.contains(tipId);

  @override
  Future<void> setTipSeen(String tipId) async {
    _tipsSeen.add(tipId);
  }

  @override
  Future<void> resetHints() async {
    resetHintsCalls++;
    _tourSeen = false;
    _allTipsSeen = false;
    _tipsSeen.clear();
  }
}

/// The app's routing and navigator key around [home], with providers replaced by [overrides].
/// A MaterialApp with the app's routes for one screen. [settings] defaults to a parent who has
/// seen every hint, so a screen's tips only show in tests that ask for them.
Widget testApp({
  required List<Override> overrides,
  required Widget home,
  Locale? locale,
  AppSettings? settings,
  ThemeData? theme,
  TransitionBuilder? builder,
}) {
  return ProviderScope(
    overrides: [
      appSettingsProvider.overrideWithValue(settings ?? FakeAppSettings(hintsSeen: true)),
      ...overrides,
    ],
    child: Consumer(
      builder: (context, ref, _) => MaterialApp(
        navigatorKey: ref.watch(navigatorKeyProvider),
        theme: theme ?? buildLightTheme(),
        builder: builder,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
        onGenerateRoute: generateRoute,
      ),
    ),
  );
}

/// Completes when [future] does, for flows started from a tap.
class Tracked {
  Tracked(Future<void> future) {
    unawaited(future.then((_) => completed = true));
  }

  bool completed = false;
}

/// Length of [FakeClipPlayer]'s file unless a test says otherwise; matches the test videos.
const Duration FAKE_CLIP_DURATION = Duration(milliseconds: 4000);

/// A player that never touches the platform; tests move playback on with [advance].
class FakeClipPlayer extends ChangeNotifier implements ClipPlayer {
  FakeClipPlayer(
    this.videoPath, {
    this.duration = FAKE_CLIP_DURATION,
    this.initializeFailure,
    this.seekFailure,
  });

  final String videoPath;
  final PlatformException? initializeFailure;

  /// Thrown by every [seekTo].
  final PlatformException? seekFailure;
  final List<Duration> seeks = <Duration>[];
  int plays = 0;
  int pauses = 0;
  double? volume;
  bool looping = false;
  @override
  bool isPlaying = false;
  bool disposed = false;

  /// When set, [seekTo] finishes only once this completes, like a slow platform seek.
  Completer<void>? seekGate;

  @override
  final Duration duration;

  @override
  Duration position = Duration.zero;

  /// Reports [next] the way video_player does: clamped to the duration, then notified.
  void reportPosition(Duration next) {
    position = next > duration ? duration : next;
    notifyListeners();
  }

  /// Plays [elapsed] further like ExoPlayer: wraps to the start while looping, otherwise stops
  /// at the end and reports nothing new from then on.
  void advance(Duration elapsed) {
    if (!isPlaying) {
      return;
    }
    final next = position + elapsed;
    if (next < duration) {
      reportPosition(next);
    } else if (looping) {
      reportPosition(Duration(microseconds: next.inMicroseconds % duration.inMicroseconds));
    } else {
      isPlaying = false;
      reportPosition(duration);
    }
  }

  @override
  Future<void> initialize() async {
    final failure = initializeFailure;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Future<void> seekTo(Duration target) async {
    seeks.add(target);
    await seekGate?.future;
    final failure = seekFailure;
    if (failure != null) {
      throw failure;
    }
    reportPosition(target);
  }

  @override
  Future<void> play() async {
    plays++;
    isPlaying = true;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    pauses++;
    isPlaying = false;
    notifyListeners();
  }

  @override
  Future<void> setVolume(double next) async {
    volume = next;
  }

  @override
  Future<void> setLooping(bool next) async {
    looping = next;
  }

  @override
  Widget view() => const ColoredBox(color: Colors.black);

  @override
  Future<void> dispose() async {
    disposed = true;
    super.dispose();
  }
}

/// Creates [FakeClipPlayer]s and remembers them; paths in [missingPaths] get no player.
class FakeClipPlayers {
  FakeClipPlayers({
    this.duration = FAKE_CLIP_DURATION,
    this.initializeFailure,
    this.seekFailure,
    this.missingPaths = const <String>{},
  });

  final Duration duration;
  final PlatformException? initializeFailure;
  final PlatformException? seekFailure;
  final Set<String> missingPaths;
  final List<FakeClipPlayer> created = <FakeClipPlayer>[];

  ClipPlayer? create(String videoPath) {
    if (missingPaths.contains(videoPath)) {
      return null;
    }
    final player = FakeClipPlayer(
      videoPath,
      duration: duration,
      initializeFailure: initializeFailure,
      seekFailure: seekFailure,
    );
    created.add(player);
    return player;
  }
}

/// Answers filmstrips from memory; [failure] makes every request fail.
class FakeFilmstripCache implements FilmstripCache {
  FakeFilmstripCache({this.frames = const <String>[], this.failure});

  final List<String> frames;
  final MediaAnalysisException? failure;
  final List<String> requestedKeys = <String>[];

  @override
  Future<List<String>> framesFor(String key, String videoPath) async {
    requestedKeys.add(key);
    final error = failure;
    if (error != null) {
      throw error;
    }
    return frames;
  }
}

/// Reports [progress] for every render, waits for [gate] when set, then fails with the next of
/// [failures] while any are left.
class FakeRenderService implements RenderService {
  FakeRenderService({
    this.progress = const <double>[0.5, 1],
    List<RenderFailedException> failures = const <RenderFailedException>[],
  }) : _failures = List<RenderFailedException>.of(failures);

  final List<double> progress;
  final List<RenderFailedException> _failures;
  final List<RenderRequest> requests = <RenderRequest>[];
  Completer<void>? gate;

  /// Shared with other fakes to check the order of calls across them.
  List<String>? callLog;

  @override
  Future<void> render(RenderRequest request, {void Function(double progress)? onProgress}) async {
    requests.add(request);
    callLog?.add('render');
    for (final value in progress) {
      onProgress?.call(value);
    }
    await gate?.future;
    if (_failures.isNotEmpty) {
      throw _failures.removeAt(0);
    }
  }
}

/// Records exports; answers shares with [shareOutcome] and fails every export with [failure].
class FakeMonthExporter implements MonthExporter {
  ShareOutcome shareOutcome = ShareOutcome.shared;

  /// Thrown by every export: an [ExportFailedException], or what recording the export throws.
  Exception? failure;
  final List<(int, String, String)> shared = <(int, String, String)>[];
  final List<(int, String)> saved = <(int, String)>[];

  /// When set, a share answers only once this completes, like a share sheet that is still open.
  Completer<void>? shareGate;

  @override
  Future<ShareOutcome> share({
    required int monthId,
    required File video,
    required String fileName,
  }) async {
    await shareGate?.future;
    _failIfAsked();
    shared.add((monthId, video.path, fileName));
    return shareOutcome;
  }

  @override
  Future<void> saveToPhone({required int monthId, required File video}) async {
    _failIfAsked();
    saved.add((monthId, video.path));
  }

  void _failIfAsked() {
    final error = failure;
    if (error != null) {
      throw error;
    }
  }
}

/// Renders "live" under [RENDERS_ROOT]; only paths in [existing] exist.
class FakeRenderFiles implements RenderFiles {
  FakeRenderFiles({Set<String> existing = const <String>{}}) : existing = Set<String>.of(existing);

  static const String RENDERS_ROOT = '/docs/renders';

  final Set<String> existing;
  final List<String> prepared = <String>[];
  final List<String> deletedReplaced = <String>[];

  /// When set, [deleteReplaced] fails with it.
  FileSystemException? deleteReplacedFailure;
  final List<String> published = <String>[];

  /// When set, [prepare] fails with it.
  FileSystemException? prepareFailure;

  /// The open months and their renders of each [sweep].
  final List<Map<int, String?>> sweeps = <Map<int, String?>>[];

  /// When set, [sweep] fails with it.
  FileSystemException? sweepFailure;

  /// Shared with other fakes to check the order of calls across them.
  List<String>? callLog;

  @override
  String pathFor(int monthId, String fileName) => '$RENDERS_ROOT/$monthId/$fileName';

  @override
  String partPathFor(String outputPath) => '$outputPath.part';

  @override
  Future<bool> exists(String path) async => existing.contains(path);

  @override
  Future<void> prepare(String outputPath) async {
    final failure = prepareFailure;
    if (failure != null) {
      throw failure;
    }
    prepared.add(outputPath);
    callLog?.add('prepare');
    existing.remove(partPathFor(outputPath));
  }

  @override
  Future<void> deleteReplaced(String path) async {
    final failure = deleteReplacedFailure;
    if (failure != null) {
      throw failure;
    }
    deletedReplaced.add(path);
    callLog?.add('deleteReplaced');
    existing.remove(path);
  }

  @override
  Future<void> sweep({required Map<int, String?> openMonthRenders}) async {
    final failure = sweepFailure;
    if (failure != null) {
      throw failure;
    }
    sweeps.add(openMonthRenders);
  }

  @override
  Future<void> publish(String outputPath) async {
    published.add(outputPath);
    callLog?.add('publish');
    existing
      ..remove(partPathFor(outputPath))
      ..add(outputPath);
  }
}

/// Collects debugPrint output while [body] runs. Restored inside the test: the binding checks
/// debug variables before tear-down.
Future<List<String>> capturingDebugPrint(Future<void> Function() body) async {
  final logged = <String>[];
  final originalDebugPrint = debugPrint;
  debugPrint = (message, {wrapWidth}) => logged.add(message ?? '');
  try {
    await body();
  } finally {
    debugPrint = originalDebugPrint;
  }
  return logged;
}

/// Records the keep-screen-on calls in order, the Google Photos launches, links and emails.
class FakeAppChannel implements AppChannel {
  FakeAppChannel({
    this.googlePhotosInstalled = true,
    this.browserInstalled = true,
    this.emailAppInstalled = true,
    this.notificationsAllowed = true,
    this.device = const DeviceDetails(
      manufacturer: 'Google',
      model: 'Pixel 10a',
      androidRelease: '17',
      sdkInt: 37,
    ),
  });

  /// What every [openGooglePhotos] answers; false acts as if Google Photos were missing.
  final bool googlePhotosInstalled;

  /// What every [openUrl] answers; false acts as if no browser could open it.
  final bool browserInstalled;

  /// What every [sendEmail] answers; false acts as if no email app were installed.
  final bool emailAppInstalled;

  /// What every [requestNotificationPermission] answers.
  final bool notificationsAllowed;
  int notificationPermissionRequests = 0;

  /// What [deviceDetails] answers.
  final DeviceDetails? device;
  final List<FeedbackEmail> sentEmails = <FeedbackEmail>[];
  final List<bool> keepScreenOn = <bool>[];
  final List<String> keepScreenOnOwners = <String>[];
  final List<String> openedUrls = <String>[];
  int openGooglePhotosCalls = 0;

  @override
  Future<bool> openGooglePhotos() async {
    openGooglePhotosCalls++;
    return googlePhotosInstalled;
  }

  @override
  Future<bool> openUrl(String url) async {
    openedUrls.add(url);
    return browserInstalled;
  }

  @override
  Future<bool> sendEmail(FeedbackEmail email) async {
    sentEmails.add(email);
    return emailAppInstalled;
  }

  @override
  Future<DeviceDetails?> deviceDetails() async => device;

  @override
  Future<bool> requestNotificationPermission() async {
    notificationPermissionRequests++;
    return notificationsAllowed;
  }

  /// How background work started and ended, as `start:<kind>` and `finish:<succeeded>`.
  final List<String> backgroundWork = <String>[];
  final List<WorkNotice> workNotices = <WorkNotice>[];
  final List<double> backgroundProgress = <double>[];

  @override
  Future<void> startBackgroundWork(WorkKind kind, WorkNotice notice) async {
    backgroundWork.add('start:${kind.name}');
    workNotices.add(notice);
  }

  @override
  Future<void> reportBackgroundProgress(double progress) async {
    backgroundProgress.add(progress);
  }

  @override
  Future<void> finishBackgroundWork({required bool succeeded}) async {
    backgroundWork.add('finish:$succeeded');
  }

  @override
  Future<void> setKeepScreenOn(bool on, {required String owner}) async {
    keepScreenOn.add(on);
    keepScreenOnOwners.add(owner);
  }
}

/// Hands out the given pending URIs once and describes items from [infos].
class FakeShareSource implements ShareSource {
  FakeShareSource({List<Uri> pending = const <Uri>[], this.infos = const <Uri, SharedItemInfo>{}})
    : pending = List<Uri>.of(pending);

  List<Uri> pending;
  final Map<Uri, SharedItemInfo> infos;

  @override
  Future<List<Uri>> takePending() async {
    final taken = pending;
    pending = <Uri>[];
    return taken;
  }

  @override
  Stream<void> get arrivals => const Stream<void>.empty();

  @override
  Future<SharedItemInfo> describe(Uri uri) async {
    return infos[uri] ?? SharedItemInfo(displayName: uri.pathSegments.last);
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Emits the given share-import progress events and remembers what it was asked to import.
class FakeShareImporter implements ShareImporter {
  FakeShareImporter(this.progress, {this.error});

  final List<ImportProgress> progress;

  /// When set, thrown after [progress] was reported, like a bug inside the import.
  final Object? error;
  final List<List<Uri>> imports = <List<Uri>>[];

  @override
  Stream<ImportProgress> import(List<Uri> uris) async* {
    imports.add(uris);
    for (final event in progress) {
      yield event;
    }
    final failure = error;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
