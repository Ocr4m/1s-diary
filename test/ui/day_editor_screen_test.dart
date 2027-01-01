import 'dart:async';

import 'package:app/app/app_settings.dart';
import 'package:app/app/providers.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_builder.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/portrait_crop.dart';
import 'package:app/import/media_analyzer.dart';
import 'package:app/ui/borrow_sheet.dart';
import 'package:app/ui/clip_preview.dart';
import 'package:app/ui/day_editor_screen.dart';
import 'package:app/ui/day_tile.dart';
import 'package:app/ui/filmstrip_window.dart';
import 'package:app/ui/share_flow.dart';
import 'package:app/ui/tip_bubble.dart';
import 'package:drift/native.dart' show SqliteException;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/fixtures.dart';
import 'fakes.dart';

const int MONTH_ID = 7;
const int CHILD_ID = 1;
const int LANDSCAPE_WIDTH = 1920;
const int LANDSCAPE_HEIGHT = 1080;
const int LONG_CLIP_MS = 4000;

/// Latest start of a [LONG_CLIP_MS] clip: its last second.
const int LAST_START_MS = LONG_CLIP_MS - 1000;
const int SHORT_CLIP_MS = 600;

/// video_player polls the playback position this often.
const Duration POLL = Duration(milliseconds: 100);

/// Polls a loop test plays for: four seconds.
const int LOOP_POLLS = 40;

/// A looping one-second window restarts at least this often in [LOOP_POLLS] polls.
const int MIN_RESTARTS = 3;

/// The last polls checked for a frozen position.
const int STALL_WINDOW = 10;

/// Tall enough that the whole editor fits without scrolling.
const Size TEST_SCREEN = Size(800, 2400);

/// A swipe across most of [TEST_SCREEN]'s width, fast enough to turn the page.
const Offset SWIPE_TO_NEXT_DAY = Offset(-600, 0);
const Offset SWIPE_TO_PREVIOUS_DAY = Offset(600, 0);
const double FLING_SPEED = 1500;

/// SQLite's result code for a failed disk read or write.
const int SQLITE_IOERR = 10;

SqliteException diskError() {
  return SqliteException(extendedResultCode: SQLITE_IOERR, message: 'disk I/O error');
}

MonthSummary summaryOf(MonthStatus status) {
  return MonthSummary(
    id: MONTH_ID,
    childId: CHILD_ID,
    year: YEAR,
    month: MONTH,
    status: status,
    filledCount: 0,
    itemCount: 0,
    dayCount: 31,
    storageBytes: 0,
    exportCount: 0,
  );
}

MediaItem video(
  String key,
  DateTime utc, {
  int width = DEFAULT_WIDTH,
  int height = DEFAULT_HEIGHT,
}) {
  return item(key, utc, MediaKind.video, durationMs: LONG_CLIP_MS, width: width, height: height);
}

/// Day 4 keeps video-a and lends video-b to the empty day 5.
MonthPlan planWithBorrowOnDay5() {
  return build(<MediaItem>[
    ...fillerPhotos(<int>{4, 5}),
    video('video-a', at(4, 10)),
    video('video-b', at(4, 12)),
  ]).assign(d(5), 'video-b');
}

/// [planWithBorrowOnDay5] with an unused photo "spare-N" on each of days 6 to 8, besides the
/// chosen "photo-N".
MonthPlan planWithSparesOnDays6To8() {
  return build(<MediaItem>[
    ...fillerPhotos(<int>{4, 5}),
    video('video-a', at(4, 10)),
    video('video-b', at(4, 12)),
    for (final day in <int>[6, 7, 8]) item('spare-$day', at(day, 18), MediaKind.photo),
  ]).assign(d(5), 'video-b');
}

/// Day 2 holds video-0 and the spare video-1; day 3 was cleared and day 10 is empty.
MonthPlan planWithSpareOnDay2() {
  return build(<MediaItem>[
    ...fillerPhotos(<int>{2, 3, 10}),
    video('video-0', at(2, 10)),
    video('video-1', at(2, 12)),
  ]).clear(d(3));
}

/// Days 2 and 3 each hold their own video; every other day a photo.
MonthPlan planWithVideosOnDays2And3() {
  return build(<MediaItem>[
    ...fillerPhotos(<int>{2, 3}),
    video('video-2', at(2)),
    video('video-3', at(3)),
  ]);
}

/// Day 2 holds only the WhatsApp clip "wa", whose date is a guess; day 20 is empty.
MonthPlan planWithGuessedClipOnDay2() {
  return build(<MediaItem>[
    ...fillerPhotos(<int>{2, 20}),
    video('wa', at(2)).copyWith(dateUncertain: true),
  ]);
}

/// Day 2 holds a landscape video, which the portrait output crops at its sides.
MonthPlan planWithWideVideoOnDay2() {
  return build(<MediaItem>[
    ...fillerPhotos(<int>{2}),
    video('wide', at(2), width: LANDSCAPE_WIDTH, height: LANDSCAPE_HEIGHT),
  ]);
}

/// A parent who has seen every tip but the crop drag's.
Future<FakeAppSettings> onlyTheCropHintUnseen() async {
  final settings = FakeAppSettings();
  for (final tipId in <String>[
    TipIds.CALENDAR,
    TipIds.DAY_EDITOR,
    TipIds.RECEIVE,
    TipIds.UNCERTAIN_DATE,
  ]) {
    await settings.setTipSeen(tipId);
  }
  return settings;
}

/// "Now" for the date picker: a month after [planWithGuessedClipOnDay2]'s days.
DateTime fixedNow() => DateTime(YEAR, MONTH + 1, 6, 10);

void main() {
  late FakeMonthRepository repository;
  late FakeClipPlayers players;
  late FakeFilmstripCache filmstrips;

  setUp(() {
    players = FakeClipPlayers();
    filmstrips = FakeFilmstripCache();
  });

  Future<void> pumpEditor(
    WidgetTester tester,
    MonthPlan plan,
    int day, {
    MonthStatus status = MonthStatus.draft,
    Exception? monthsFailure,
    Completer<void>? monthsGate,
    Locale? locale,
    AppSettings? settings,
  }) async {
    tester.view.physicalSize = TEST_SCREEN;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repository =
        FakeMonthRepository(
            children: const <Child>[Child(id: CHILD_ID, name: 'Child A')],
            months: <int, List<MonthSummary>>{
              CHILD_ID: <MonthSummary>[summaryOf(status)],
            },
            plans: <int, MonthPlan>{MONTH_ID: plan},
          )
          ..monthsFailure = monthsFailure
          ..monthsGate = monthsGate;
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          clipPlayerFactoryProvider.overrideWithValue(players.create),
          filmstripCacheProvider.overrideWithValue(filmstrips),
          clockProvider.overrideWithValue(fixedNow),
        ],
        home: DayEditorScreen(monthId: MONTH_ID, day: d(day)),
        locale: locale,
        settings: settings,
      ),
    );
    await tester.pumpAndSettle();
  }

  MonthPlan saved() => repository.savedPlans[MONTH_ID]!;

  /// The shown day's preview: the box the picture is shown in.
  Finder previewBox() {
    return find.descendant(of: find.byType(ClipPreview), matching: find.byType(AspectRatio));
  }

  ClipPreview shownPreview(WidgetTester tester) =>
      tester.widget<ClipPreview>(find.byType(ClipPreview));

  Finder inItem(String key, Finder matching) {
    return find.descendant(of: find.byKey(Key('item-$key')), matching: matching);
  }

  /// A plain edit, saved like every edit: [planWithSparesOnDays6To8]'s unused photo of [day]
  /// becomes the day's pick. Clear day can be undone, so it is written differently.
  Future<void> chooseSpare(WidgetTester tester, int day) {
    return tester.tap(find.byKey(Key('item-spare-$day')));
  }

  /// A plain edit of the shown day's clip: its second moves on by a quarter of the strip.
  Future<void> dragTheWindowAQuarterOn(WidgetTester tester) async {
    final width = tester.getSize(find.byType(FilmstripWindow)).width;
    await tester.drag(find.byType(FilmstripWindow), Offset(width / 4, 0));
    await tester.pumpAndSettle();
  }

  testWidgets('aDayOpenForASecondCountsAsViewed', (tester) async {
    await pumpEditor(tester, planWithVideosOnDays2And3(), 2);
    expect(repository.viewedDays, isEmpty);

    await tester.pump(VIEWED_AFTER);
    expect(repository.viewedDays, <(int, LocalDate, String)>[(MONTH_ID, d(2), 'video-2')]);
    expect(repository.savedPlans, isEmpty);

    await tester.pump(VIEWED_AFTER);
    expect(repository.viewedDays, hasLength(1));
  });

  testWidgets('aDaySwipedPastDoesNotCountAsViewed', (tester) async {
    await pumpEditor(tester, planWithVideosOnDays2And3(), 2);
    await tester.fling(find.byType(PageView), SWIPE_TO_NEXT_DAY, FLING_SPEED);
    await tester.pumpAndSettle();
    final seen = <LocalDate>[for (final view in repository.viewedDays) view.$2];
    expect(seen, isNot(contains(d(3))));

    await tester.pump(VIEWED_AFTER);
    expect(repository.viewedDays.last.$2, d(3));
  });

  testWidgets('aDayOfADoneMonthIsNotMarkedViewed', (tester) async {
    await pumpEditor(tester, planWithVideosOnDays2And3(), 2, status: MonthStatus.done);
    await tester.pump(VIEWED_AFTER);

    expect(repository.viewedDays, isEmpty);
  });

  testWidgets('usedItemShowsBadgeAndCannotBeChosen', (tester) async {
    final plan = planWithBorrowOnDay5();
    expect(plan.slots[d(5)]!.itemKey, 'video-b');
    await pumpEditor(tester, plan, 4);

    expect(inItem('video-b', find.text('used on 5 Oct')), findsOneWidget);
    expect(inItem('video-a', find.byIcon(Icons.check_circle)), findsOneWidget);

    await tester.tap(find.byKey(const Key('item-video-b')));
    await tester.pumpAndSettle();

    expect(find.text('Already used on 5 Oct'), findsOneWidget);
    expect(repository.savedPlans, isEmpty);
    expect(inItem('video-a', find.byIcon(Icons.check_circle)), findsOneWidget);
  });

  testWidgets('theDayListsItsClipsAndNamesTheOneInTheVideo', (tester) async {
    await pumpEditor(tester, planWithBorrowOnDay5(), 4);

    expect(find.text('Clips from this day'), findsOneWidget);
    expect(inItem('video-a', find.text('In the video')), findsOneWidget);
    // The filmstrip's explanation lives in the day editor's tip, not on the page.
    expect(find.textContaining('Orange shows how loud it is'), findsNothing);
    expect(en.tipDayEditor, contains('Orange shows how loud it is'));
  });

  testWidgets('sendSpareToEmptyDay', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);

    await tester.tap(find.text('Send to empty day'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(find.descendant(of: dialog, matching: find.text('3')), findsOneWidget);
    expect(find.descendant(of: dialog, matching: find.text('10')), findsNothing);

    await tester.tap(find.descendant(of: dialog, matching: find.text('3')));
    await tester.pumpAndSettle();

    expect(saved().slots[d(3)]!.itemKey, 'video-1');
    expect(saved().slots[d(2)]!.itemKey, 'video-0');
    expect(saved().dismissedDays, isNot(contains(d(3))));
    expect(inItem('video-1', find.text('used on 3 Oct')), findsOneWidget);
  });

  testWidgets('onlyAWideItemIsFramedByDragging', (tester) async {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2, 3}),
      video('wide', at(2), width: LANDSCAPE_WIDTH, height: LANDSCAPE_HEIGHT),
      video('tall', at(3)),
    ]);
    await pumpEditor(tester, plan, 2);
    expect(shownPreview(tester).showCropOnly, isTrue);
    expect(shownPreview(tester).onCropDragEnd, isNotNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpEditor(tester, plan, 3);
    expect(shownPreview(tester).showCropOnly, isFalse);
    expect(shownPreview(tester).onCropDragEnd, isNull);
    expect(tester.widget<AspectRatio>(previewBox()).aspectRatio, DEFAULT_WIDTH / DEFAULT_HEIGHT);
    expect(find.byKey(CROP_FRAME_KEY), findsNothing);
  });

  testWidgets('croppableItemShowsOnlyTheCrop', (tester) async {
    await pumpEditor(tester, planWithWideVideoOnDay2().setCrop(d(2), 0.2), 2);

    expect(tester.widget<AspectRatio>(previewBox()).aspectRatio, 9 / 16);
    expect(find.byKey(CROP_FRAME_KEY), findsNothing);
    // The whole picture is laid out at its own aspect, so the crop fills the box exactly.
    final box = tester.getRect(previewBox());
    final picture = tester.getRect(find.byKey(PREVIEW_VIEW_KEY));
    final crop = portraitCrop(width: LANDSCAPE_WIDTH, height: LANDSCAPE_HEIGHT, cropX: 0.2);
    expect(picture.width, closeTo(box.width / crop.width, 1e-6));
    expect(picture.height, closeTo(box.height, 1e-6));
    expect(picture.left, closeTo(box.left - crop.left * picture.width, 1e-6));
  });

  testWidgets('theCalendarTileLandsOnThePictureItself', (tester) async {
    await pumpEditor(tester, planWithWideVideoOnDay2(), 2);

    final hero = find.byWidgetPredicate(
      (widget) => widget is Hero && widget.tag == dayHeroTag(MONTH_ID, d(2)),
    );
    expect(tester.getRect(hero), tester.getRect(previewBox()));
  });

  testWidgets('theStillStaysUnderThePlayingVideo', (tester) async {
    await pumpEditor(tester, planWithWideVideoOnDay2(), 2);

    final layers = tester.widget<Stack>(
      find.ancestor(of: find.byKey(PREVIEW_VIEW_KEY), matching: find.byType(Stack)).first,
    );
    expect(layers.children.first.key, PREVIEW_STILL_KEY);
    expect(
      tester.getRect(find.byKey(PREVIEW_STILL_KEY)),
      tester.getRect(find.byKey(PREVIEW_VIEW_KEY)),
    );
  });

  testWidgets('theVideoGivesWayToTheStillWhileThePageMoves', (tester) async {
    await pumpEditor(tester, planWithWideVideoOnDay2(), 2);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    expect(find.byKey(PREVIEW_VIEW_KEY), findsOneWidget);

    // The back gesture: Android draws the video over the page, so it would not fade with it.
    navigator.didStartUserGesture();
    await tester.pump();
    expect(find.byKey(PREVIEW_VIEW_KEY), findsNothing);
    expect(find.byKey(PREVIEW_STILL_KEY), findsOneWidget);
    navigator.didStopUserGesture();
    await tester.pump();
    expect(find.byKey(PREVIEW_VIEW_KEY), findsOneWidget);

    // Another editor opening on top: neither page shows its video until it has settled.
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => DayEditorScreen(monthId: MONTH_ID, day: d(2)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(PREVIEW_VIEW_KEY), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byKey(PREVIEW_VIEW_KEY), findsOneWidget);

    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(PREVIEW_VIEW_KEY), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byKey(PREVIEW_VIEW_KEY), findsOneWidget);
  });

  testWidgets('aPhotoWiderThan9To16IsCroppedLikeAVideo', (tester) async {
    final photo = item('photo-3-4', at(2), MediaKind.photo, width: 3000, height: 4000);
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      photo,
    ]).setCrop(d(2), 0.2);
    await pumpEditor(tester, plan, 2);

    expect(tester.widget<AspectRatio>(previewBox()).aspectRatio, 9 / 16);
    final box = tester.getRect(previewBox());
    final still = tester.getRect(find.byKey(PREVIEW_STILL_KEY));
    expect(still.width, closeTo(box.width / 0.75, 1e-6));
    expect(still.left, closeTo(box.left - 0.2 * 0.25 * still.width, 1e-6));
  });

  testWidgets('noCropSlider', (tester) async {
    await pumpEditor(tester, planWithWideVideoOnDay2(), 2);

    expect(find.byType(Slider), findsNothing);
    expect(find.text('Crop position'), findsNothing);
  });

  testWidgets('draggingThePictureSavesTheCrop', (tester) async {
    await pumpEditor(tester, planWithWideVideoOnDay2(), 2);

    // Dragging the picture right shows more of its left side.
    await tester.drag(previewBox(), const Offset(2000, 0));
    await tester.pumpAndSettle();
    expect(saved().slots[d(2)]!.cropX, 0);
    expect(saved().slots[d(2)]!.isAutomatic, isFalse);
    expect(tester.getRect(find.byKey(PREVIEW_VIEW_KEY)).left, tester.getRect(previewBox()).left);

    await tester.drag(previewBox(), const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(saved().slots[d(2)]!.cropX, 1);
    expect(tester.getRect(find.byKey(PREVIEW_VIEW_KEY)).right, tester.getRect(previewBox()).right);
  });

  testWidgets('thePictureFollowsTheFingerBeforeItIsSaved', (tester) async {
    await pumpEditor(tester, planWithWideVideoOnDay2().setCrop(d(2), 1), 2);
    final gesture = await tester.startGesture(tester.getCenter(previewBox()));

    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(2000, 0));
    await tester.pump();
    expect(tester.getRect(find.byKey(PREVIEW_VIEW_KEY)).left, tester.getRect(previewBox()).left);
    expect(repository.savedPlans, isEmpty);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(saved().slots[d(2)]!.cropX, 0);
  });

  testWidgets('dragHintShowsUntilTheFirstDrag', (tester) async {
    final settings = await onlyTheCropHintUnseen();
    await pumpEditor(tester, planWithWideVideoOnDay2(), 2, settings: settings);
    expect(find.byKey(CROP_DRAG_HINT_KEY), findsOneWidget);
    expect(find.text('Drag to frame'), findsOneWidget);

    // Swiping to an upright day shows no hint: there is nothing to frame.
    await tester.fling(find.byType(PageView), SWIPE_TO_PREVIOUS_DAY, FLING_SPEED);
    await tester.pumpAndSettle();
    expect(find.text('Thu 1 Oct · Child A'), findsOneWidget);
    expect(find.byKey(CROP_DRAG_HINT_KEY), findsNothing);
    await tester.fling(find.byType(PageView), SWIPE_TO_NEXT_DAY, FLING_SPEED);
    await tester.pumpAndSettle();
    expect(find.byKey(CROP_DRAG_HINT_KEY), findsOneWidget);

    await tester.drag(previewBox(), const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(CROP_DRAG_HINT_KEY), findsNothing);
    expect(settings.isTipSeen(TipIds.CROP_DRAG), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpEditor(tester, planWithWideVideoOnDay2(), 2, settings: settings);
    expect(find.byKey(CROP_DRAG_HINT_KEY), findsNothing);
  });

  testWidgets('theCropMovesWithTheScreenReaderToo', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpEditor(tester, planWithWideVideoOnDay2().setCrop(d(2), 0.5), 2);

    expect(tester.getSemantics(find.bySemanticsLabel('Crop position')).value, '50%');
    final crop = find.semantics.byLabel('Crop position');
    tester.semantics.increase(crop);
    await tester.pumpAndSettle();
    expect(saved().slots[d(2)]!.cropX, closeTo(0.5 + CROP_SEMANTIC_STEP, 1e-9));
    tester.semantics.decrease(crop);
    await tester.pumpAndSettle();
    tester.semantics.decrease(crop);
    await tester.pumpAndSettle();
    expect(saved().slots[d(2)]!.cropX, closeTo(0.5 - CROP_SEMANTIC_STEP, 1e-9));
    handle.dispose();
  });

  testWidgets('draggingTheWindowSavesTheStartAndSeeksThePreview', (tester) async {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]);
    // No scores: the guess is the middle second.
    expect(plan.slots[d(2)]!.startMs, 1500);
    await pumpEditor(tester, plan, 2);

    final width = tester.getSize(find.byType(FilmstripWindow)).width;
    await tester.drag(find.byType(FilmstripWindow), Offset(width / 4, 0));
    await tester.pumpAndSettle();

    expect(saved().slots[d(2)]!.startMs, 2500);
    expect(players.created.single.seeks.last, const Duration(milliseconds: 2500));
  });

  /// Lets [player] run for [polls] position polls of [step] and returns the positions it reported
  /// after each poll was handled.
  Future<List<int>> playFor(
    WidgetTester tester,
    FakeClipPlayer player,
    int polls, {
    Duration step = POLL,
  }) async {
    final positions = <int>[];
    for (var poll = 0; poll < polls; poll++) {
      player.advance(step);
      await tester.pump();
      positions.add(player.position.inMilliseconds);
    }
    return positions;
  }

  /// The player keeps playing inside [startMs, endMs) and keeps coming back to [startMs].
  void expectLoopsBetween(FakeClipPlayer player, List<int> positions, int startMs, int endMs) {
    expect(player.isPlaying, isTrue);
    expect(positions, everyElement(allOf(greaterThanOrEqualTo(startMs), lessThan(endMs))));
    final restarts = player.seeks.where((seek) => seek.inMilliseconds == startMs).length;
    expect(restarts, greaterThanOrEqualTo(MIN_RESTARTS));
    // A stalled loop reports the same position over and over.
    expect(positions.skip(positions.length - STALL_WINDOW).toSet().length, greaterThan(1));
  }

  testWidgets('previewLoopsTheChosenSecond', (tester) async {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]);
    await pumpEditor(tester, plan, 2);
    final player = players.created.single;
    expect(player.videoPath, '/media/clip.mp4');
    expect(player.looping, isTrue);
    expect(player.seeks, <Duration>[const Duration(milliseconds: 1500)]);
    expect(player.plays, 1);

    // The next poll would come up to 100 ms late, so the loop ends a margin early.
    player.reportPosition(const Duration(milliseconds: 2300));
    await tester.pump();
    expect(player.seeks, hasLength(1));

    player.reportPosition(const Duration(milliseconds: 2400));
    await tester.pump();
    expect(player.seeks, hasLength(2));
    expect(player.seeks.last, const Duration(milliseconds: 1500));

    expectLoopsBetween(player, await playFor(tester, player, LOOP_POLLS), 1500, 2500);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(player.disposed, isTrue);
  });

  testWidgets('previewPlaysWithSound', (tester) async {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]);
    await pumpEditor(tester, plan, 2);

    expect(players.created.single.volume, 1);
  });

  testWidgets('aClipShorterThanASecondKeepsLooping', (tester) async {
    players = FakeClipPlayers(duration: const Duration(milliseconds: SHORT_CLIP_MS));
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      item('short', at(2), MediaKind.video, durationMs: SHORT_CLIP_MS),
    ]);
    expect(plan.slots[d(2)]!.startMs, 0);
    await pumpEditor(tester, plan, 2);
    final player = players.created.single;

    expectLoopsBetween(player, await playFor(tester, player, LOOP_POLLS), 0, SHORT_CLIP_MS);
  });

  testWidgets('aWindowAtTheEndOfTheFileKeepsLooping', (tester) async {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]).setStart(d(2), LONG_CLIP_MS);
    expect(plan.slots[d(2)]!.startMs, LAST_START_MS);
    await pumpEditor(tester, plan, 2);
    final player = players.created.single;

    expectLoopsBetween(player, await playFor(tester, player, LOOP_POLLS), LAST_START_MS, 4000);

    // A late poll after jank: the native loop has already wrapped to the file's start.
    player.advance(const Duration(milliseconds: 1200));
    await tester.pump();
    expect(player.position, const Duration(milliseconds: LAST_START_MS));
    expectLoopsBetween(player, await playFor(tester, player, LOOP_POLLS), LAST_START_MS, 4000);
  });

  testWidgets('draggingToTheEndKeepsLooping', (tester) async {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]);
    await pumpEditor(tester, plan, 2);
    final player = players.created.single;

    final width = tester.getSize(find.byType(FilmstripWindow)).width;
    await tester.drag(find.byType(FilmstripWindow), Offset(width, 0));
    await tester.pumpAndSettle();
    expect(saved().slots[d(2)]!.startMs, LAST_START_MS);

    expectLoopsBetween(player, await playFor(tester, player, LOOP_POLLS), LAST_START_MS, 4000);
  });

  testWidgets('aDragDuringALoopRestartWins', (tester) async {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]);
    await pumpEditor(tester, plan, 2);
    final player = players.created.single;
    final gate = player.seekGate = Completer<void>();
    player.reportPosition(const Duration(milliseconds: 2400));
    await tester.pump();
    expect(player.seeks.last, const Duration(milliseconds: 1500));

    final width = tester.getSize(find.byType(FilmstripWindow)).width;
    await tester.drag(find.byType(FilmstripWindow), Offset(width / 4, 0));
    await tester.pump();
    expect(player.seeks.last, const Duration(milliseconds: 2500));
    player.seekGate = null;
    gate.complete();
    await tester.pumpAndSettle();

    expect(player.position, const Duration(milliseconds: 2500));
    expectLoopsBetween(player, await playFor(tester, player, LOOP_POLLS), 2500, 3500);
  });

  testWidgets('aFailingSeekFallsBackToTheStill', (tester) async {
    players = FakeClipPlayers(seekFailure: PlatformException(code: 'SeekError'));
    final logged = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => logged.add(message ?? '');
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]);
    try {
      await pumpEditor(tester, plan, 2);
    } finally {
      debugPrint = originalDebugPrint;
    }

    expect(tester.takeException(), isNull);
    expect(logged.single, contains('SeekError'));
    expect(find.byKey(PREVIEW_STILL_KEY), findsOneWidget);
    expect(players.created.single.disposed, isTrue);
  });

  testWidgets('aMissingVideoFileShowsTheStillWithoutAPlayer', (tester) async {
    players = FakeClipPlayers(missingPaths: const <String>{'/media/clip.mp4'});
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]);
    await pumpEditor(tester, plan, 2);

    expect(players.created, isEmpty);
    expect(find.byKey(PREVIEW_STILL_KEY), findsOneWidget);
    expect(find.byType(FilmstripWindow), findsOneWidget);
  });

  testWidgets('photoShowsTheStillWithoutAPlayer', (tester) async {
    await pumpEditor(tester, planWithBorrowOnDay5(), 6);

    expect(players.created, isEmpty);
    expect(find.byType(FilmstripWindow), findsNothing);
    expect(find.byKey(PREVIEW_STILL_KEY), findsOneWidget);
  });

  testWidgets('playerFailureFallsBackToTheStill', (tester) async {
    players = FakeClipPlayers(initializeFailure: PlatformException(code: 'VideoError'));
    final logged = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => logged.add(message ?? '');
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]);
    try {
      await pumpEditor(tester, plan, 2);
    } finally {
      // Restored inside the test: the binding checks debug variables before tear-down.
      debugPrint = originalDebugPrint;
    }

    expect(tester.takeException(), isNull);
    expect(logged.single, contains('VideoError'));
    expect(find.byKey(PREVIEW_STILL_KEY), findsOneWidget);
    expect(players.created.single.disposed, isTrue);
  });

  testWidgets('filmstripFramesComeFromTheCache', (tester) async {
    filmstrips = FakeFilmstripCache(frames: const <String>['/f/frame_00.jpg', '/f/frame_01.jpg']);
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]);
    await pumpEditor(tester, plan, 2);

    expect(filmstrips.requestedKeys, <String>['clip']);
    final strip = tester.widget<FilmstripWindow>(find.byType(FilmstripWindow));
    expect(strip.framePaths, <String>['/f/frame_00.jpg', '/f/frame_01.jpg']);
  });

  testWidgets('filmstripFailureLeavesAPlainStripThatStillDrags', (tester) async {
    filmstrips = FakeFilmstripCache(failure: const MediaAnalysisException('no frames'));
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('clip', at(2)),
    ]);
    await pumpEditor(tester, plan, 2);

    final strip = tester.widget<FilmstripWindow>(find.byType(FilmstripWindow));
    expect(strip.framePaths, isEmpty);
    expect(strip.onChanged, isNotNull);
  });

  testWidgets('tappingAnUnusedItemSwapsItIn', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);

    // The row's middle may be its "Send to empty day" button, so tap the label.
    await tester.tap(inItem('video-1', find.text('Not used')));
    await tester.pumpAndSettle();

    expect(saved().slots[d(2)]!.itemKey, 'video-1');
    expect(inItem('video-1', find.byIcon(Icons.check_circle)), findsOneWidget);
    expect(players.created.first.disposed, isTrue);
    expect(players.created.last.videoPath, '/media/video-1.mp4');
  });

  testWidgets('choosingAnItemClicks', (tester) async {
    final haptics = <Object?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await pumpEditor(tester, planWithSpareOnDay2(), 2);

    await tester.tap(inItem('video-1', find.text('Not used')));
    await tester.pumpAndSettle();

    expect(haptics, <Object?>['HapticFeedbackType.selectionClick']);
  });

  testWidgets('tappingTheCurrentItemDoesNothing', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);

    await tester.tap(find.byKey(const Key('item-video-0')));
    await tester.pumpAndSettle();

    expect(repository.savedPlans, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('anEditAfterAShareIntoTheMonthKeepsTheSharedItem', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    await tester.tap(inItem('video-1', find.text('Not used')));
    await tester.pumpAndSettle();

    // A share sorts an item into this month while the editor stays open, then refreshes.
    final shared = item('shared', at(20, 15), MediaKind.photo);
    await saveShare(repository, CHILD_ID, <MediaItem>[shared], plusOneHour);
    ProviderScope.containerOf(tester.element(find.byType(DayEditorScreen)))
        .invalidate(monthPlanProvider);
    await tester.pumpAndSettle();
    await tester.tap(inItem('video-0', find.text('Not used')));
    await tester.pumpAndSettle();

    expect(saved().slots[d(2)]!.itemKey, 'video-0');
    expect(saved().items.keys, contains('shared'));
  });

  testWidgets('borrowSheetDimsUsedItemsAndBorrowsUnusedOnes', (tester) async {
    // Day 2 borrowed video-b automatically; clearing it frees video-b again.
    final plan = build(<MediaItem>[
      video('video-a', at(4, 10)),
      video('video-b', at(4, 12)),
      item('photo-6', at(6), MediaKind.photo),
    ]).clear(d(2));
    await pumpEditor(tester, plan, 9);

    await tester.tap(find.text('Borrow…'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BorrowSheet);
    expect(find.descendant(of: sheet, matching: find.text('used on 6 Oct')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('used on 4 Oct')), findsOneWidget);

    await tester.tap(find.byKey(const Key('candidate-photo-6')));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    expect(repository.savedPlans, isEmpty);

    await tester.tap(find.byKey(const Key('candidate-video-b')));
    await tester.pumpAndSettle();

    expect(sheet, findsNothing);
    expect(saved().slots[d(9)]!.itemKey, 'video-b');
    expect(saved().slots[d(9)]!.origin, SlotOrigin.borrowed);
  });

  testWidgets('emptyDayOffersBorrowingAsItsOneAction', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 10);

    expect(find.text(en.dayEmpty), findsOneWidget);
    expect(find.text('Borrow…'), findsOneWidget);
    expect(find.text('Clear day'), findsNothing);
  });

  testWidgets('clearDayEmptiesTheDayAndKeepsItEmpty', (tester) async {
    await pumpEditor(tester, planWithBorrowOnDay5(), 6);

    await tester.tap(find.text('Clear day'));
    await tester.pumpAndSettle();

    expect(saved().slots[d(6)], isNull);
    expect(saved().dismissedDays, contains(d(6)));
    expect(find.text(en.dayEmpty), findsOneWidget);
    expect(find.byKey(const Key('item-photo-6')), findsOneWidget);
  });

  testWidgets('clearDayCanBeUndone', (tester) async {
    await pumpEditor(tester, planWithBorrowOnDay5(), 6);
    await tester.tap(find.text('Clear day'));
    await tester.pumpAndSettle();
    expect(find.text(en.dayCleared), findsOneWidget);

    await tester.tap(find.text(en.commonUndo));
    await tester.pumpAndSettle();

    expect(repository.plans[MONTH_ID]!.slots[d(6)]!.itemKey, 'photo-6');
    expect(repository.plans[MONTH_ID]!.dismissedDays, isNot(contains(d(6))));
    expect(find.text(en.dayEmpty), findsNothing);
    expect(inItem('photo-6', find.byIcon(Icons.check_circle)), findsOneWidget);
  });

  testWidgets('doneMonthIsReadOnly', (tester) async {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{2}),
      video('wide', at(2, 10), width: LANDSCAPE_WIDTH, height: LANDSCAPE_HEIGHT),
      video('spare', at(2, 12)),
    ]);
    await pumpEditor(
      tester,
      plan,
      2,
      status: MonthStatus.done,
      settings: await onlyTheCropHintUnseen(),
    );

    expect(find.text('This month is done'), findsOneWidget);
    expect(find.byKey(PREVIEW_VIEW_KEY), findsOneWidget);
    expect(find.text('Clear day'), findsNothing);
    expect(find.text('Borrow…'), findsNothing);
    expect(find.text('Send to empty day'), findsNothing);
    expect(shownPreview(tester).showCropOnly, isTrue);
    expect(shownPreview(tester).onCropDragEnd, isNull);
    expect(find.byKey(CROP_DRAG_HINT_KEY), findsNothing);
    expect(tester.widget<FilmstripWindow>(find.byType(FilmstripWindow)).onChanged, isNull);

    await tester.tap(find.byKey(const Key('item-spare')));
    await tester.pumpAndSettle();
    expect(repository.savedPlans, isEmpty);
  });

  testWidgets('leavingWhileSavingWaitsForTheSave', (tester) async {
    await pumpEditor(tester, planWithSparesOnDays6To8(), 6);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => DayEditorScreen(monthId: MONTH_ID, day: d(7)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    repository.saveGate = Completer<void>();

    await chooseSpare(tester, 7);
    await tester.pump();
    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Wed 7 Oct · Child A'), findsOneWidget);

    repository.saveGate!.complete();
    await tester.pumpAndSettle();

    expect(saved().slots[d(7)]!.itemKey, 'spare-7');
    expect(find.text('Wed 7 Oct · Child A'), findsNothing);
    expect(find.text('Tue 6 Oct · Child A'), findsOneWidget);
  });

  /// Opens day 7's editor on top of day 6's, so leaving it shows day 6 again.
  Future<NavigatorState> pumpEditorOnTopOfAnother(WidgetTester tester) async {
    await pumpEditor(tester, planWithSparesOnDays6To8(), 6);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => DayEditorScreen(monthId: MONTH_ID, day: d(7)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return navigator;
  }

  testWidgets('aFailedSaveKeepsTheEditAndOffersARetry', (tester) async {
    await pumpEditor(tester, planWithSparesOnDays6To8(), 6);
    repository.saveFailure = diskError();

    final logged = await capturingDebugPrint(() async {
      await chooseSpare(tester, 6);
      await tester.pumpAndSettle();
    });

    expect(tester.takeException(), isNull);
    expect(logged.single, contains('disk I/O error'));
    expect(find.text("Couldn't save"), findsOneWidget);
    expect(inItem('spare-6', find.byIcon(Icons.check_circle)), findsOneWidget);
    expect(repository.savedPlans, isEmpty);

    repository.saveFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(saved().slots[d(6)]!.itemKey, 'spare-6');
    expect(find.text("Couldn't save"), findsNothing);
  });

  testWidgets('leavingWithAnUnsavedEditAsksFirst', (tester) async {
    final navigator = await pumpEditorOnTopOfAnother(tester);
    repository.saveFailure = diskError();
    await capturingDebugPrint(() async {
      await chooseSpare(tester, 7);
      await tester.pumpAndSettle();
    });

    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Discard unsaved change?'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.text('Wed 7 Oct · Child A'), findsOneWidget);
    expect(inItem('spare-7', find.byIcon(Icons.check_circle)), findsOneWidget);

    await navigator.maybePop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(find.text('Wed 7 Oct · Child A'), findsNothing);
    expect(find.text('Tue 6 Oct · Child A'), findsOneWidget);
    expect(find.text("Couldn't save"), findsNothing);
    expect(repository.savedPlans, isEmpty);
  });

  testWidgets('aSaveFailingWhileLeavingAsksFirst', (tester) async {
    final navigator = await pumpEditorOnTopOfAnother(tester);
    repository.saveGate = Completer<void>();
    repository.saveFailure = diskError();
    await chooseSpare(tester, 7);
    await tester.pump();
    await navigator.maybePop();
    await tester.pumpAndSettle();

    await capturingDebugPrint(() async {
      repository.saveGate!.complete();
      await tester.pumpAndSettle();
    });

    expect(find.text('Discard unsaved change?'), findsOneWidget);
    expect(find.text('Wed 7 Oct · Child A'), findsOneWidget);
  });

  testWidgets('titleShowsTheDayAndTheChild', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);

    expect(find.text('Fri 2 Oct · Child A'), findsOneWidget);
  });

  testWidgets('aFailedLoadOffersRetryWithoutRawErrorText', (tester) async {
    tester.view.physicalSize = TEST_SCREEN;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_ID, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_ID: <MonthSummary>[summaryOf(MonthStatus.draft)],
      },
      plans: <int, MonthPlan>{MONTH_ID: planWithSpareOnDay2()},
    )..loadPlanFailure = diskError();
    final logged = await capturingDebugPrint(() async {
      await tester.pumpWidget(
        testApp(
          overrides: [
            monthRepositoryProvider.overrideWithValue(repository),
            clipPlayerFactoryProvider.overrideWithValue(players.create),
            filmstripCacheProvider.overrideWithValue(filmstrips),
          ],
          home: DayEditorScreen(monthId: MONTH_ID, day: d(2)),
        ),
      );
      await tester.pumpAndSettle();
    });

    expect(find.text("Couldn't load this day."), findsOneWidget);
    expect(find.textContaining('disk I/O'), findsNothing);
    expect(logged.join('\n'), contains('disk I/O error'));

    repository.loadPlanFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(PREVIEW_VIEW_KEY), findsOneWidget);
  });

  testWidgets('aFailedMonthContextShowsRetryAndKeepsTheDayLocked', (tester) async {
    final logged = await capturingDebugPrint(
      () => pumpEditor(tester, planWithSpareOnDay2(), 2, monthsFailure: diskError()),
    );

    expect(find.text("Couldn't load this day."), findsOneWidget);
    expect(find.textContaining('disk I/O'), findsNothing);
    expect(logged.join('\n'), contains('disk I/O error'));
    expect(find.text('Clear day'), findsNothing);
    expect(find.text('Borrow…'), findsNothing);

    repository.monthsFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Clear day'), findsOneWidget);
  });

  testWidgets('doneMonthStaysLockedWhileItsStatusLoads', (tester) async {
    final gate = Completer<void>();
    await pumpEditor(tester, planWithSpareOnDay2(), 10, status: MonthStatus.done, monthsGate: gate);

    expect(find.text('Borrow…'), findsNothing);
    expect(find.text('Send to empty day'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('This month is done'), findsOneWidget);
    expect(find.text('Borrow…'), findsNothing);
    expect(find.text('Send to empty day'), findsNothing);
  });

  testWidgets('emptyDayOfADoneMonthOffersNoBorrowing', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 10, status: MonthStatus.done);

    expect(find.text('This month is done'), findsOneWidget);
    expect(find.text(en.dayEmptyDone), findsOneWidget);
    expect(find.text(en.dayEmpty), findsNothing);
    expect(find.text('Borrow…'), findsNothing);
  });

  Future<void> swipe(WidgetTester tester, Offset offset, {Finder? on}) async {
    await tester.fling(on ?? find.byType(PageView), offset, FLING_SPEED);
    await tester.pumpAndSettle();
  }

  testWidgets('aFlingOnThePreviewGoesToTheNextAndPreviousDay', (tester) async {
    await pumpEditor(tester, planWithVideosOnDays2And3(), 2);

    await swipe(tester, SWIPE_TO_NEXT_DAY, on: find.byKey(PREVIEW_VIEW_KEY));
    expect(find.text('Sat 3 Oct · Child A'), findsOneWidget);
    expect(find.text('Video · 1.5 s–2.5 s'), findsOneWidget);
    expect(find.byKey(const Key('item-video-3')), findsOneWidget);

    await swipe(tester, SWIPE_TO_PREVIOUS_DAY);
    await swipe(tester, SWIPE_TO_PREVIOUS_DAY);
    expect(find.text('Thu 1 Oct · Child A'), findsOneWidget);
    expect(find.byKey(const Key('item-photo-1')), findsOneWidget);
  });

  testWidgets('swipingStaysInsideTheMonth', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 31);

    await swipe(tester, SWIPE_TO_NEXT_DAY);

    expect(find.text('Sat 31 Oct · Child A'), findsOneWidget);
  });

  testWidgets('swipingReachesEmptyDays', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 9);

    await swipe(tester, SWIPE_TO_NEXT_DAY);

    expect(find.text('Sat 10 Oct · Child A'), findsOneWidget);
    expect(find.text(en.dayEmpty), findsOneWidget);
  });

  testWidgets('draggingTheYellowBoxKeepsTheDay', (tester) async {
    await pumpEditor(tester, planWithVideosOnDays2And3(), 2);

    final width = tester.getSize(find.byType(FilmstripWindow)).width;
    await tester.fling(find.byType(FilmstripWindow), Offset(width / 4, 0), FLING_SPEED);
    await tester.pumpAndSettle();

    expect(find.text('Fri 2 Oct · Child A'), findsOneWidget);
    expect(saved().slots[d(2)]!.startMs, 2500);
  });

  testWidgets('aDragOnThePreviewDoesNotChangeTheDay', (tester) async {
    await pumpEditor(tester, planWithWideVideoOnDay2(), 2);
    PageController pages() => tester.widget<PageView>(find.byType(PageView)).controller!;

    await tester.fling(previewBox(), SWIPE_TO_NEXT_DAY, FLING_SPEED);
    await tester.pumpAndSettle();

    expect(pages().page, 1);
    expect(find.text('Fri 2 Oct · Child A'), findsOneWidget);
    expect(saved().slots[d(2)]!.cropX, 1);

    // Beside the preview the same drag still turns the page.
    await swipe(tester, SWIPE_TO_NEXT_DAY);
    expect(pages().page, 2);
    expect(find.text('Sat 3 Oct · Child A'), findsOneWidget);
  });

  testWidgets('aDragOnADoneMonthsPreviewTurnsThePage', (tester) async {
    await pumpEditor(tester, planWithWideVideoOnDay2(), 2, status: MonthStatus.done);

    await swipe(tester, SWIPE_TO_NEXT_DAY, on: previewBox());

    expect(find.text('Sat 3 Oct · Child A'), findsOneWidget);
    expect(repository.savedPlans, isEmpty);
  });

  testWidgets('dayBarGoesToTheNextDay', (tester) async {
    await pumpEditor(tester, planWithVideosOnDays2And3(), 2);
    expect(
      find.descendant(of: find.byKey(DAY_BAR_PREVIOUS_KEY), matching: find.text('Thu 1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(DAY_BAR_NEXT_KEY), matching: find.text('Sat 3')),
      findsOneWidget,
    );
    expect(find.byTooltip('Next day: Sat 3 Oct'), findsOneWidget);

    await tester.tap(find.byKey(DAY_BAR_NEXT_KEY));
    await tester.pumpAndSettle();
    expect(find.text('Sat 3 Oct · Child A'), findsOneWidget);
    expect(find.byKey(const Key('item-video-3')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(DAY_BAR_NEXT_KEY), matching: find.text('Sun 4')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(DAY_BAR_PREVIOUS_KEY));
    await tester.pumpAndSettle();
    expect(find.text('Fri 2 Oct · Child A'), findsOneWidget);
  });

  testWidgets('dayBarNamesTheNeighboursInGerman', (tester) async {
    await pumpEditor(tester, planWithVideosOnDays2And3(), 2, locale: const Locale('de'));

    expect(
      find.descendant(of: find.byKey(DAY_BAR_PREVIOUS_KEY), matching: find.text('Do. 1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(DAY_BAR_NEXT_KEY), matching: find.text('Sa. 3')),
      findsOneWidget,
    );
  });

  testWidgets('dayBarHidesBeforeTheFirstDay', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 1);
    expect(find.byKey(DAY_BAR_PREVIOUS_KEY), findsNothing);
    expect(find.byKey(DAY_BAR_NEXT_KEY), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpEditor(tester, planWithSpareOnDay2(), 31);
    expect(find.byKey(DAY_BAR_NEXT_KEY), findsNothing);
    expect(find.byKey(DAY_BAR_PREVIOUS_KEY), findsOneWidget);
  });

  testWidgets('aDayBarTapAwayFromAnUnsavedEditAsksFirst', (tester) async {
    await pumpEditor(tester, planWithSparesOnDays6To8(), 6);
    repository.saveFailure = diskError();
    await capturingDebugPrint(() async {
      await chooseSpare(tester, 6);
      await tester.pumpAndSettle();
    });

    await tester.tap(find.byKey(DAY_BAR_NEXT_KEY));
    await tester.pumpAndSettle();
    expect(find.text('Discard unsaved change?'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.text('Tue 6 Oct · Child A'), findsOneWidget);
    expect(inItem('spare-6', find.byIcon(Icons.check_circle)), findsOneWidget);

    await tester.tap(find.byKey(DAY_BAR_NEXT_KEY));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Wed 7 Oct · Child A'), findsOneWidget);
    expect(find.text("Couldn't save"), findsNothing);
    expect(repository.savedPlans, isEmpty);
  });

  testWidgets('withReducedMotionTheDayBarJumps', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpEditor(tester, planWithVideosOnDays2And3(), 2);

    await tester.tap(find.byKey(DAY_BAR_NEXT_KEY));
    await tester.pump();

    // Already there after one frame: the pages did not glide.
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, 2);
    expect(find.text('Sat 3 Oct · Child A'), findsOneWidget);
  });

  testWidgets('onlyTheShownDayHoldsAPlayerDuringASwipe', (tester) async {
    await pumpEditor(tester, planWithVideosOnDays2And3(), 2);
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(PREVIEW_VIEW_KEY)));
    Iterable<FakeClipPlayer> open() => players.created.where((player) => !player.disposed);

    // Less than half way: day 3 shows, but day 2 still plays alone.
    await gesture.moveBy(const Offset(-100, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-100, 0));
    await tester.pump();
    expect(find.byKey(const Key('item-video-3')), findsOneWidget);
    expect(open().single.videoPath, '/media/video-2.mp4');

    // Past half way the next day takes over.
    await gesture.moveBy(const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(open().single.videoPath, '/media/video-3.mp4');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(players.created.map((player) => player.videoPath), <String>[
      '/media/video-2.mp4',
      '/media/video-3.mp4',
    ]);
    expect(open().single.videoPath, '/media/video-3.mp4');
    expect(find.text('Sat 3 Oct · Child A'), findsOneWidget);
  });

  testWidgets('anEditOnASwipedToDayChangesThatDay', (tester) async {
    await pumpEditor(tester, planWithSparesOnDays6To8(), 6);

    await swipe(tester, SWIPE_TO_NEXT_DAY);
    await chooseSpare(tester, 7);
    await tester.pumpAndSettle();

    expect(saved().slots[d(7)]!.itemKey, 'spare-7');
    expect(saved().slots[d(6)]!.itemKey, 'photo-6');
    expect(find.text('Wed 7 Oct · Child A'), findsOneWidget);
    expect(inItem('spare-7', find.byIcon(Icons.check_circle)), findsOneWidget);
  });

  testWidgets('swipingAwayFromAnUnsavedEditAsksFirst', (tester) async {
    await pumpEditor(tester, planWithSparesOnDays6To8(), 6);
    repository.saveFailure = diskError();
    await capturingDebugPrint(() async {
      await chooseSpare(tester, 6);
      await tester.pumpAndSettle();
    });

    await swipe(tester, SWIPE_TO_NEXT_DAY);
    expect(find.text('Discard unsaved change?'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.text('Tue 6 Oct · Child A'), findsOneWidget);
    expect(inItem('spare-6', find.byIcon(Icons.check_circle)), findsOneWidget);

    await swipe(tester, SWIPE_TO_NEXT_DAY);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Wed 7 Oct · Child A'), findsOneWidget);
    expect(find.text("Couldn't save"), findsNothing);

    await swipe(tester, SWIPE_TO_PREVIOUS_DAY);
    expect(find.text('Discard unsaved change?'), findsNothing);
    expect(find.text('Tue 6 Oct · Child A'), findsOneWidget);
    expect(inItem('photo-6', find.byIcon(Icons.check_circle)), findsOneWidget);
    expect(repository.savedPlans, isEmpty);
  });

  testWidgets('swipingWhileSavingKeepsTheEdit', (tester) async {
    await pumpEditor(tester, planWithSparesOnDays6To8(), 6);
    repository.saveGate = Completer<void>();
    await chooseSpare(tester, 6);
    await tester.pump();

    await swipe(tester, SWIPE_TO_NEXT_DAY);
    expect(find.text('Wed 7 Oct · Child A'), findsOneWidget);
    repository.saveGate!.complete();
    await tester.pumpAndSettle();
    await swipe(tester, SWIPE_TO_PREVIOUS_DAY);

    expect(saved().slots[d(6)]!.itemKey, 'spare-6');
    expect(find.text('Tue 6 Oct · Child A'), findsOneWidget);
    expect(inItem('spare-6', find.byIcon(Icons.check_circle)), findsOneWidget);
  });

  testWidgets('discardingOnASwipeKeepsWhatAnEarlierSaveWrote', (tester) async {
    await pumpEditor(tester, planWithSparesOnDays6To8(), 6);
    final firstSave = repository.saveGate = Completer<void>();
    await chooseSpare(tester, 6);
    await tester.pump();
    await swipe(tester, SWIPE_TO_NEXT_DAY);
    // Arrives while day 6's save runs, so both are saved once more together.
    await chooseSpare(tester, 7);
    await tester.pump();

    final secondSave = repository.saveGate = Completer<void>();
    firstSave.complete();
    await tester.pump();
    expect(saved().slots[d(6)]!.itemKey, 'spare-6');
    repository.saveFailure = diskError();
    await capturingDebugPrint(() async {
      secondSave.complete();
      await tester.pumpAndSettle();
    });
    expect(find.text("Couldn't save"), findsOneWidget);
    repository
      ..saveGate = null
      ..saveFailure = null;

    await swipe(tester, SWIPE_TO_NEXT_DAY);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Thu 8 Oct · Child A'), findsOneWidget);
    await chooseSpare(tester, 8);
    await tester.pumpAndSettle();

    expect(saved().slots[d(6)]!.itemKey, 'spare-6');
    expect(saved().slots[d(7)]!.itemKey, 'photo-7');
    expect(saved().slots[d(8)]!.itemKey, 'spare-8');
  });

  testWidgets('aDiscardWhoseReloadFailsKeepsTheEditAndItsRetry', (tester) async {
    await pumpEditor(tester, planWithSparesOnDays6To8(), 6);
    repository.saveFailure = diskError();
    await capturingDebugPrint(() async {
      await chooseSpare(tester, 6);
      await tester.pumpAndSettle();
    });
    repository.loadPlanFailure = diskError();

    final logged = await capturingDebugPrint(() async {
      await swipe(tester, SWIPE_TO_NEXT_DAY);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
    });
    expect(logged.join('\n'), contains('Reloading month'));
    expect(find.text("Couldn't save"), findsOneWidget);

    repository
      ..loadPlanFailure = null
      ..saveFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(saved().slots[d(6)]!.itemKey, 'spare-6');
  });

  testWidgets('stayingAfterASwipeDuringBackReturnsToTheLastDayLeft', (tester) async {
    final navigator = await pumpEditorOnTopOfAnother(tester);
    final save = repository.saveGate = Completer<void>();
    repository.saveFailure = diskError();
    await chooseSpare(tester, 7);
    await tester.pump();
    await navigator.maybePop();
    await tester.pump();

    // Back waits for the save, and the parent swipes on meanwhile.
    await swipe(tester, SWIPE_TO_NEXT_DAY);
    expect(find.text('Thu 8 Oct · Child A'), findsOneWidget);
    await capturingDebugPrint(() async {
      save.complete();
      await tester.pumpAndSettle();
    });
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();

    await swipe(tester, SWIPE_TO_NEXT_DAY);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();

    expect(find.text('Thu 8 Oct · Child A'), findsOneWidget);
  });

  testWidgets('aDoneMonthSwipesReadOnly', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 1, status: MonthStatus.done);

    await swipe(tester, SWIPE_TO_NEXT_DAY);

    expect(find.text('Fri 2 Oct · Child A'), findsOneWidget);
    expect(find.text('This month is done'), findsOneWidget);
    expect(find.text('Clear day'), findsNothing);
    expect(find.text('Borrow…'), findsNothing);
  });

  testWidgets('onlyTheOpenedDayFliesFromTheCalendar', (tester) async {
    Finder heroOf(int day) {
      return find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == dayHeroTag(MONTH_ID, d(day)),
      );
    }

    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    expect(heroOf(2), findsOneWidget);

    await swipe(tester, SWIPE_TO_NEXT_DAY);
    expect(find.byType(Hero), findsNothing);
  });

  Future<void> openDateChoices(WidgetTester tester) async {
    await tester.tap(inItem('wa', find.text('Date uncertain')));
    await tester.pumpAndSettle();
  }

  testWidgets('uncertainItemOffersDateIsRightAndChangeDate', (tester) async {
    await pumpEditor(tester, planWithGuessedClipOnDay2(), 2);

    expect(inItem('wa', find.text('Date uncertain')), findsOneWidget);
    await openDateChoices(tester);

    expect(find.text('Date is right'), findsOneWidget);
    expect(find.text('Change date…'), findsOneWidget);
    expect(repository.confirmedDates, isEmpty);
    expect(repository.moves, isEmpty);
  });

  testWidgets('aDoneMonthShowsNoDateUncertainChip', (tester) async {
    await pumpEditor(tester, planWithGuessedClipOnDay2(), 2, status: MonthStatus.done);

    // Read-only, so a chip could never be settled.
    expect(find.text('Date uncertain'), findsNothing);
    expect(find.byIcon(Icons.help_outline), findsNothing);
  });

  testWidgets('dateIsRightRemovesTheMarker', (tester) async {
    await pumpEditor(tester, planWithGuessedClipOnDay2(), 2);
    await openDateChoices(tester);

    await tester.tap(find.text('Date is right'));
    await tester.pumpAndSettle();

    expect(repository.confirmedDates, <(int, String)>[(MONTH_ID, 'wa')]);
    expect(inItem('wa', find.text('Date uncertain')), findsNothing);
    expect(inItem('wa', find.byIcon(Icons.check_circle)), findsOneWidget);
    expect(repository.savedPlans, isEmpty);
  });

  testWidgets('changeDateMovesTheItemAndLeavesTheDay', (tester) async {
    await pumpEditor(tester, planWithGuessedClipOnDay2(), 2);
    await openDateChoices(tester);

    await tester.tap(find.text('Change date…'));
    await tester.pumpAndSettle();
    final picker = find.byType(DatePickerDialog);
    expect(picker, findsOneWidget);
    final dialog = tester.widget<DatePickerDialog>(picker);
    expect(dialog.firstDate, DateTime(YEAR - 5, MONTH + 1, 6));
    expect(dialog.lastDate, DateTime(YEAR, MONTH + 1, 6));
    expect(dialog.initialDate, DateTime(YEAR, MONTH, 2));
    await tester.tap(find.descendant(of: picker, matching: find.text('20')));
    await tester.tap(find.descendant(of: picker, matching: find.text('OK')));
    await tester.pumpAndSettle();

    expect(repository.moves.single.itemKey, 'wa');
    expect(repository.moves.single.fromMonthId, MONTH_ID);
    expect(repository.moves.single.childId, CHILD_ID);
    expect(repository.moves.single.to, d(20));
    expect(find.byKey(const Key('item-wa')), findsNothing);
    expect(find.text('No photo or video this day – borrow one'), findsOneWidget);
    expect(find.text('Moved to Tue 20 Oct'), findsOneWidget);
  });

  testWidgets('aDateChoiceSavesThePendingEditFirst', (tester) async {
    await pumpEditor(tester, planWithGuessedClipOnDay2(), 2);
    repository.saveFailure = diskError();
    await capturingDebugPrint(() async {
      await dragTheWindowAQuarterOn(tester);
      await openDateChoices(tester);
      await tester.tap(find.text('Date is right'));
      await tester.pumpAndSettle();
    });

    // The edit still can't be saved, so nothing may write the month over it.
    expect(repository.confirmedDates, isEmpty);
    expect(find.text("Couldn't save"), findsOneWidget);

    repository.saveFailure = null;
    await openDateChoices(tester);
    await tester.tap(find.text('Date is right'));
    await tester.pumpAndSettle();

    expect(repository.confirmedDates, <(int, String)>[(MONTH_ID, 'wa')]);
    expect(saved().slots[d(2)]!.startMs, 2500);
    expect(repository.plans[MONTH_ID]!.slots[d(2)]!.startMs, 2500);
    expect(repository.plans[MONTH_ID]!.items['wa']!.dateUncertain, isFalse);
    expect(inItem('wa', find.text('Date uncertain')), findsNothing);
  });

  testWidgets('aFailedMoveKeepsTheMarkerAndSaysSo', (tester) async {
    await pumpEditor(tester, planWithGuessedClipOnDay2(), 2);
    repository.dateFailure = diskError();
    await openDateChoices(tester);

    await capturingDebugPrint(() async {
      await tester.tap(find.text('Date is right'));
      await tester.pumpAndSettle();
    });

    expect(find.text("Couldn't change the date. Please try again."), findsOneWidget);
    expect(inItem('wa', find.text('Date uncertain')), findsOneWidget);
  });

  testWidgets('aFailedReloadAfterADateChoiceBlocksEditsUntilRetried', (tester) async {
    await pumpEditor(tester, planWithGuessedClipOnDay2(), 2);
    repository.afterDateWrite = () => repository.loadPlanFailure = diskError();
    await openDateChoices(tester);

    await capturingDebugPrint(() async {
      await tester.tap(find.text('Date is right'));
      await tester.pumpAndSettle();
    });

    // The plan on screen predates the choice; an edit of it would be saved over the choice.
    expect(find.text("Couldn't load this day."), findsOneWidget);
    expect(find.text('Clear day'), findsNothing);

    repository.loadPlanFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load this day."), findsNothing);
    expect(inItem('wa', find.text('Date uncertain')), findsNothing);
    expect(find.text('Clear day'), findsOneWidget);
  });

  Future<void> moveWaTo20(WidgetTester tester) async {
    await openDateChoices(tester);
    await tester.tap(find.text('Change date…'));
    await tester.pumpAndSettle();
    final picker = find.byType(DatePickerDialog);
    await tester.tap(find.descendant(of: picker, matching: find.text('20')));
    await tester.tap(find.descendant(of: picker, matching: find.text('OK')));
    await tester.pumpAndSettle();
  }

  testWidgets('aMoveRefreshesANeighbourMonthLoadedBefore', (tester) async {
    await pumpEditor(tester, planWithGuessedClipOnDay2(), 2);
    final november = await repository.openMonth(CHILD_ID, YEAR, MONTH + 1);
    repository.plans[november] = buildMonth(
      year: YEAR,
      month: MONTH + 1,
      items: <MediaItem>[repository.plans[MONTH_ID]!.items['wa']!],
      offsetAt: plusOneHour,
    );
    final container = ProviderScope.containerOf(tester.element(find.byType(DayEditorScreen)));
    final cached = await container.read(monthPlanProvider(november).future);
    expect(cached.items.keys, contains('wa'));

    await moveWaTo20(tester);

    // A stale November would write the old copy back with its next edit.
    final reloaded = await container.read(monthPlanProvider(november).future);
    expect(reloaded.items.keys, isNot(contains('wa')));
    expect(identical(reloaded, repository.plans[november]), isTrue);
  });

  testWidgets('aBorrowedItemWithAGuessedDateCanBeSettledFromTheDayItFills', (tester) async {
    final plan = build(<MediaItem>[
      ...fillerPhotos(<int>{4, 5}),
      video('video-a', at(4, 10)),
      video('video-b', at(4, 12)).copyWith(dateUncertain: true),
    ]).assign(d(5), 'video-b');
    expect(plan.slots[d(5)]!.itemKey, 'video-b');
    expect(plan.slots[d(5)]!.origin, SlotOrigin.borrowed);
    await pumpEditor(tester, plan, 5);

    await tester.tap(find.text('Date uncertain'));
    await tester.pumpAndSettle();
    expect(find.text('Change date…'), findsOneWidget);
    await tester.tap(find.text('Date is right'));
    await tester.pumpAndSettle();

    expect(repository.confirmedDates, <(int, String)>[(MONTH_ID, 'video-b')]);
    expect(find.text('Date uncertain'), findsNothing);
  });

  Future<void> openItemMenu(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key('$ITEM_MENU_KEY_PREFIX$key')));
    await tester.pumpAndSettle();
  }

  testWidgets('everyItemOffersChangeDateAndRemove', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);

    await openItemMenu(tester, 'video-1');

    expect(find.text('Change date…'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);
  });

  testWidgets('aDoneMonthOffersNoItemMenu', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2, status: MonthStatus.done);

    expect(find.byKey(const Key('${ITEM_MENU_KEY_PREFIX}video-1')), findsNothing);
  });

  testWidgets('changeDateFromTheMenuMovesATrustedItem', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    await openItemMenu(tester, 'video-1');

    await tester.tap(find.text('Change date…'));
    await tester.pumpAndSettle();
    final picker = find.byType(DatePickerDialog);
    await tester.tap(find.descendant(of: picker, matching: find.text('10')));
    await tester.tap(find.descendant(of: picker, matching: find.text('OK')));
    await tester.pumpAndSettle();

    expect(repository.moves.single.itemKey, 'video-1');
    expect(repository.moves.single.to, d(10));
    expect(find.byKey(const Key('item-video-1')), findsNothing);
    expect(find.text('Moved to Sat 10 Oct'), findsOneWidget);
  });

  testWidgets('removeActsAtOnceAndUndoBringsItBack', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    await openItemMenu(tester, 'video-1');

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(repository.removals.single.itemKey, 'video-1');
    expect(find.byKey(const Key('item-video-1')), findsNothing);
    expect(find.text(en.dayRemoved), findsOneWidget);

    await tester.tap(find.text(en.commonUndo));
    await tester.pumpAndSettle();

    expect(repository.restores, 1);
    expect(find.byKey(const Key('item-video-1')), findsOneWidget);
    expect(find.text(en.dayRemoved), findsNothing);
  });

  testWidgets('removingTheChosenItemRefillsTheDay', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    await openItemMenu(tester, 'video-0');

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(repository.removals, <({int childId, int monthId, String itemKey})>[
      (childId: CHILD_ID, monthId: MONTH_ID, itemKey: 'video-0'),
    ]);
    expect(find.byKey(const Key('item-video-0')), findsNothing);
    expect(inItem('video-1', find.byIcon(Icons.check_circle)), findsOneWidget);
    expect(find.text('Removed'), findsOneWidget);
    expect(repository.savedPlans, isEmpty);
  });

  testWidgets('anEditAfterARemoveEndsItsUndo', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    await openItemMenu(tester, 'video-1');
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text(en.commonUndo), findsOneWidget);

    await dragTheWindowAQuarterOn(tester);

    // An undo now would put back the month without this edit.
    expect(saved().slots[d(2)]!.startMs, 2500);
    expect(repository.releases, 1);
    expect(find.text(en.commonUndo), findsNothing);
    expect(repository.restores, 0);
  });

  /// Removes video-1 from [planWithSpareOnDay2]'s day 2 and taps Undo; the restore waits for
  /// [restoreGate] when given.
  Future<void> removeVideo1AndTapUndo(WidgetTester tester, {Completer<void>? restoreGate}) async {
    await openItemMenu(tester, 'video-1');
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    repository.restoreGate = restoreGate;
    await tester.tap(find.text(en.commonUndo));
    await tester.pump();
  }

  testWidgets('anEditWhileAnUndoRestoresDoesNotOverwriteIt', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    final restoring = Completer<void>();
    await removeVideo1AndTapUndo(tester, restoreGate: restoring);

    // Still the plan without video-1 on screen, while the restore writes.
    await dragTheWindowAQuarterOn(tester);
    restoring.complete();
    await tester.pumpAndSettle();

    expect(repository.restores, 1);
    expect(repository.savedPlans, isEmpty);
    expect(repository.plans[MONTH_ID]!.items.keys, contains('video-1'));
    expect(find.byKey(const Key('item-video-1')), findsOneWidget);

    // Once reloaded, edits build on the restored month again.
    await dragTheWindowAQuarterOn(tester);
    expect(saved().items.keys, contains('video-1'));
    expect(saved().slots[d(2)]!.startMs, 2500);
  });

  testWidgets('clearDayWhileAnUndoRestoresDoesNotOverwriteIt', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    final restoring = Completer<void>();
    await removeVideo1AndTapUndo(tester, restoreGate: restoring);

    await tester.tap(find.text('Clear day'));
    await tester.pump();
    restoring.complete();
    await tester.pumpAndSettle();

    expect(repository.savedPlans, isEmpty);
    expect(repository.plans[MONTH_ID]!.slots[d(2)], isNotNull);
    expect(repository.plans[MONTH_ID]!.items.keys, contains('video-1'));
    expect(find.text(en.dayCleared), findsNothing);
  });

  testWidgets('anEditorOpenedWhileAnUndoRestoresDoesNotSaveTheReplacedPlan', (tester) async {
    tester.view.physicalSize = TEST_SCREEN;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_ID, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_ID: <MonthSummary>[summaryOf(MonthStatus.draft)],
      },
      plans: <int, MonthPlan>{MONTH_ID: planWithSpareOnDay2()},
    );
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          clipPlayerFactoryProvider.overrideWithValue(players.create),
          filmstripCacheProvider.overrideWithValue(filmstrips),
          clockProvider.overrideWithValue(fixedNow),
        ],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DayEditorScreen(monthId: MONTH_ID, day: d(2)),
              ),
            ),
            child: const Text('Open day'),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(tester.element(find.text('Open day')));
    final window = container.read(undoWindowProvider.notifier);
    // Removed on another screen, e.g. the calendar, whose plan of the month is cached.
    await window.perform(
      childIds: <int>{CHILD_ID},
      action: (repository) => repository.removeItem(
        childId: CHILD_ID,
        monthId: MONTH_ID,
        itemKey: 'video-1',
        offsetAt: deviceOffsetAt,
      ),
    );
    container.invalidate(monthPlanProvider);
    await container.read(monthPlanProvider(MONTH_ID).future);
    final restoring = Completer<void>();
    repository.restoreGate = restoring;
    unawaited(window.undo());
    await tester.pump();

    await tester.tap(find.text('Open day'));
    await tester.pumpAndSettle();
    // The cached plan is the one the restore replaces; an edit of it must not be saved.
    await dragTheWindowAQuarterOn(tester);
    restoring.complete();
    await tester.pumpAndSettle();

    expect(repository.restores, 1);
    expect(repository.savedPlans, isEmpty);
    expect(repository.plans[MONTH_ID]!.items.keys, contains('video-1'));
    expect(find.byKey(const Key('item-video-1')), findsOneWidget);

    // Once reloaded, edits build on the restored month.
    await dragTheWindowAQuarterOn(tester);
    expect(saved().items.keys, contains('video-1'));
  });

  testWidgets('anEditWaitsWhileTheCachedPlanReloads', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    final container = ProviderScope.containerOf(tester.element(find.byType(DayEditorScreen)));
    // A share added a clip to day 2 and invalidated the month; its reload is still running.
    repository.plans[MONTH_ID] = repository.plans[MONTH_ID]!.addMovedItem(
      video('shared', at(2, 14)),
      deviceOffsetAt,
    );
    final loading = Completer<void>();
    repository.loadPlanGate = loading;
    container.invalidate(monthPlanProvider);
    await tester.pump();

    await dragTheWindowAQuarterOn(tester);

    expect(repository.savedPlans, isEmpty);
    loading.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-shared')), findsOneWidget);
    await dragTheWindowAQuarterOn(tester);
    expect(saved().items.keys, contains('shared'));
  });

  testWidgets('anEditWhoseSaveFindsANewerRestoreIsDropped', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    final container = ProviderScope.containerOf(tester.element(find.byType(DayEditorScreen)));
    final window = container.read(undoWindowProvider.notifier);
    // An undoable action of another screen is still writing, and an undo of it waits behind it:
    // the edit is made on the plan from before the restore, and its save waits for both.
    final writing = Completer<void>();
    unawaited(window.perform(childIds: <int>{CHILD_ID}, action: (_) => writing.future));
    await tester.pump();
    unawaited(window.undo());
    await tester.pump();

    await dragTheWindowAQuarterOn(tester);
    writing.complete();
    await tester.pumpAndSettle();

    expect(repository.restores, 1);
    expect(repository.savedPlans, isEmpty);
    expect(find.byKey(const Key('item-video-1')), findsOneWidget);
    expect(find.text(en.daySaveFailed), findsNothing);
  });

  testWidgets('aFailedReloadAfterAnUndoLocksTheDayUntilRetried', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    await openItemMenu(tester, 'video-1');
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    repository.loadPlanFailure = diskError();

    await capturingDebugPrint(() async {
      await tester.tap(find.text(en.commonUndo));
      await tester.pumpAndSettle();
    });

    // The plan on screen is the one the undo replaced; an edit of it would be saved over it.
    expect(find.text("Couldn't load this day."), findsOneWidget);
    expect(find.text('Clear day'), findsNothing);
    expect(find.byType(FilmstripWindow), findsNothing);

    repository.loadPlanFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load this day."), findsNothing);
    expect(find.byKey(const Key('item-video-1')), findsOneWidget);
    await dragTheWindowAQuarterOn(tester);
    expect(saved().items.keys, contains('video-1'));
  });

  testWidgets('aFailedRemoveKeepsTheItemAndSaysSo', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    repository.removeFailure = diskError();
    await openItemMenu(tester, 'video-1');

    await capturingDebugPrint(() async {
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
    });

    expect(find.text("Couldn't remove it. Please try again."), findsOneWidget);
    expect(find.text(en.commonUndo), findsNothing);
    expect(find.byKey(const Key('item-video-1')), findsOneWidget);
  });

  testWidgets('changeDateCanBeUndone', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    await openItemMenu(tester, 'video-1');
    await tester.tap(find.text('Change date…'));
    await tester.pumpAndSettle();
    final picker = find.byType(DatePickerDialog);
    await tester.tap(find.descendant(of: picker, matching: find.text('10')));
    await tester.tap(find.descendant(of: picker, matching: find.text('OK')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-video-1')), findsNothing);
    expect(find.text('Moved to Sat 10 Oct'), findsOneWidget);

    await tester.tap(find.text(en.commonUndo));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-video-1')), findsOneWidget);
    expect(repository.plans[MONTH_ID]!.captureDays['video-1'], d(2));
  });

  testWidgets('theUndoMessageLeavesWhenTheWindowEnds', (tester) async {
    await pumpEditor(tester, planWithSpareOnDay2(), 2);
    await openItemMenu(tester, 'video-1');
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text(en.commonUndo), findsOneWidget);

    await tester.pump(UNDO_WINDOW);
    await tester.pumpAndSettle();

    expect(find.text(en.commonUndo), findsNothing);
    expect(repository.releases, 1);
    expect(find.byKey(const Key('item-video-1')), findsNothing);
  });

  testWidgets('theDatePickerSpeaksGerman', (tester) async {
    await pumpEditor(tester, planWithGuessedClipOnDay2(), 2, locale: const Locale('de'));

    await tester.tap(inItem('wa', find.text('Datum unsicher')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Datum ändern…'));
    await tester.pumpAndSettle();

    final picker = find.byType(DatePickerDialog);
    expect(find.descendant(of: picker, matching: find.textContaining('Oktober')), findsWidgets);
    expect(
      find.descendant(of: picker, matching: find.text('Wann wurde das aufgenommen?')),
      findsOne,
    );
  });
}
