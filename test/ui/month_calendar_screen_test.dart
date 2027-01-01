import 'dart:async';

import 'package:app/app/providers.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/month_builder.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/portrait_crop.dart';
import 'package:app/ui/clip_preview.dart';
import 'package:app/ui/day_editor_screen.dart';
import 'package:app/ui/day_status_colors.dart';
import 'package:app/ui/day_tile.dart';
import 'package:app/ui/home_screen.dart';
import 'package:app/ui/month_calendar_screen.dart';
import 'package:app/ui/share_steps.dart';
import 'package:app/ui/render_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/fixtures.dart';
import 'fakes.dart';

const int MONTH_ID = 7;
const int CHILD_A = 1;
const int CHILD_B = 2;

/// Mid-month for the October plan; days 9 and 15-17 are in the past and still open.
final DateTime october20 = DateTime(2026, 10, 20, 10);

/// Today for the November plans: the 9th, so the 10th is still to come.
final DateTime november9 = DateTime(2026, 11, 9, 10);

const int TWELVE_TENTHS_GIB = 1288490189; // 1.2 GiB

MonthSummary summaryOf({
  MonthStatus status = MonthStatus.draft,
  int filled = 27,
  String? outputPath,
}) {
  return MonthSummary(
    id: MONTH_ID,
    childId: CHILD_A,
    year: YEAR,
    month: MONTH,
    status: status,
    filledCount: filled,
    itemCount: filled,
    dayCount: 31,
    storageBytes: TWELVE_TENTHS_GIB,
    exportCount: 0,
    outputPath: outputPath,
  );
}

/// A November plan with a photo on every day except [exceptDays].
MonthPlan novemberPlan(Set<int> exceptDays) {
  return buildMonth(
    year: 2026,
    month: 11,
    items: <MediaItem>[
      for (var day = 1; day <= 30; day++)
        if (!exceptDays.contains(day))
          item('nov-$day', DateTime.utc(2026, 11, day, 10), MediaKind.photo),
    ],
    offsetAt: plusOneHour,
  );
}

/// Day 2 is a video with two spare moving items, day 3 borrows one of them and days 9 and
/// 15-17 stay empty, which makes 27 of 31 filled.
MonthPlan plan27() {
  return build(<MediaItem>[
    ...fillerPhotos(<int>{2, 3, 9, 15, 16, 17}),
    for (var index = 0; index < 4; index++) item('video-$index', at(2), MediaKind.video),
  ]).assign(d(3), 'video-1');
}

/// The largest font size any [Text] with [text] is drawn in; the expanded title is the big one.
double largestTitleSize(WidgetTester tester, String text) {
  return find
      .text(text)
      .evaluate()
      .map((element) => DefaultTextStyle.of(element).style.fontSize ?? 0)
      .reduce((a, b) => a > b ? a : b);
}

void main() {
  late FakeMonthRepository repository;
  late FakeAppChannel appChannel;

  setUp(() {
    appChannel = FakeAppChannel();
    repository = FakeMonthRepository(
      children: const <Child>[
        Child(id: CHILD_A, name: 'Child A'),
        Child(id: CHILD_B, name: 'B'),
      ],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf()],
      },
      plans: <int, MonthPlan>{MONTH_ID: plan27()},
    );
  });

  Future<void> pumpCalendar(
    WidgetTester tester, {
    Locale? locale,
    FakeAppSettings? settings,
    DateTime? now,
  }) async {
    const screen = MonthCalendarScreen(monthId: MONTH_ID);
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          clockProvider.overrideWithValue(() => now ?? october20),
          // The day editor and the render screen opened from the calendar preview videos.
          clipPlayerFactoryProvider.overrideWithValue(FakeClipPlayers().create),
          filmstripCacheProvider.overrideWithValue(FakeFilmstripCache()),
          renderServiceProvider.overrideWithValue(FakeRenderService()),
          renderFilesProvider.overrideWithValue(FakeRenderFiles()),
          monthExporterProvider.overrideWithValue(FakeMonthExporter()),
          // "Add more items" and the empty month's button open the share hint.
          appChannelProvider.overrideWithValue(appChannel),
        ],
        locale: locale,
        settings: settings,
        home: screen,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMenuItem(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('Month actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  Finder inDialog(String text) {
    return find.descendant(of: find.byType(AlertDialog), matching: find.text(text));
  }

  String labelOf(WidgetTester tester, int day) {
    return tester.getSemantics(find.byKey(Key('day-$day'))).label;
  }

  testWidgets('calendarTitleIsTheMonth', (tester) async {
    repository.plans[MONTH_ID] = novemberPlan(<int>{9, 10, 11});
    await pumpCalendar(tester, now: november9);

    expect(find.widgetWithText(SliverAppBar, 'November 2026').first, findsOneWidget);
  });

  testWidgets('calendarTitleIsMediumWhenExpanded', (tester) async {
    repository.plans[MONTH_ID] = novemberPlan(<int>{9, 10, 11});
    await pumpCalendar(tester, now: november9);

    final theme = Theme.of(tester.element(find.byType(MonthCalendarScreen)));
    expect(largestTitleSize(tester, 'November 2026'), theme.textTheme.headlineSmall!.fontSize);
  });

  testWidgets('showsFilledCount', (tester) async {
    await pumpCalendar(tester);

    expect(find.text('October 2026'), findsWidgets);
    expect(find.text('27/31 filled'), findsOneWidget);
  });

  // The parent's Pixel left a third of the screen empty under square tiles; on a tall screen the
  // tiles grow into portrait, like the clips themselves, but never past 9:16.
  testWidgets('onATallScreenTilesGrowIntoPortraitToFillIt', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await pumpCalendar(tester);

    final tile = tester.getSize(find.byKey(const Key('day-15')));
    expect(tile.height, greaterThan(tile.width * 1.2));
    expect(tile.width / tile.height, greaterThanOrEqualTo(PORTRAIT_ASPECT - 0.001));
  });

  testWidgets('onAShortScreenTilesStaySquare', (tester) async {
    await pumpCalendar(tester);

    final tile = tester.getSize(find.byKey(const Key('day-15')));
    expect(tile.height, moreOrLessEquals(tile.width, epsilon: 0.5));
  });

  testWidgets('tileStatusAndSpares', (tester) async {
    await pumpCalendar(tester);

    expect(labelOf(tester, 2), '2, video, 2 spare');
    expect(labelOf(tester, 3), '3, borrowed, checked');
    expect(labelOf(tester, 9), '9, open');
    expect(labelOf(tester, 4), '4, photo');
    expect(find.text('+2'), findsOneWidget);
  });

  testWidgets('tilesShowAnIconPerStatus', (tester) async {
    await pumpCalendar(tester);

    final videoIcon = find.byIcon(DayStatusColors.icon(DayStatus.video));
    expect(find.descendant(of: find.byKey(const Key('day-2')), matching: videoIcon), findsOne);
    final borrowedIcon = find.byIcon(DayStatusColors.icon(DayStatus.borrowed));
    expect(find.descendant(of: find.byKey(const Key('day-3')), matching: borrowedIcon), findsOne);
    final plus = find.byIcon(DayStatusColors.icon(DayStatus.empty));
    expect(find.descendant(of: find.byKey(const Key('day-9')), matching: plus), findsOne);
  });

  testWidgets('futureDaysShowNoPlusAndTodayHasARing', (tester) async {
    repository.plans[MONTH_ID] = novemberPlan(<int>{9, 10, 11});
    await pumpCalendar(tester, now: november9);

    final plus = find.byIcon(Icons.add);
    expect(find.descendant(of: find.byKey(const Key('day-9')), matching: plus), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('day-10')), matching: plus), findsNothing);
    expect(find.descendant(of: find.byKey(const Key('day-11')), matching: plus), findsNothing);
    expect(
      find.descendant(of: find.byKey(const Key('day-9')), matching: find.byKey(DAY_TODAY_RING_KEY)),
      findsOneWidget,
    );
    expect(find.byKey(DAY_TODAY_RING_KEY), findsOneWidget);
    expect(labelOf(tester, 9), '9, open, today');
    expect(labelOf(tester, 10), '10, to come');
  });

  testWidgets('aClearedDayIsLeftEmptyAndCountsAsMissing', (tester) async {
    repository.plans[MONTH_ID] = novemberPlan(<int>{for (var day = 6; day <= 30; day++) day})
        .clear(LocalDate(2026, 11, 4));
    await pumpCalendar(tester, now: november9);

    final plus = find.byIcon(Icons.add);
    expect(find.descendant(of: find.byKey(const Key('day-4')), matching: plus), findsNothing);
    expect(labelOf(tester, 4), '4, left empty');
    expect(find.text('5 days still open · 21 to come'), findsOneWidget);
  });

  testWidgets('theCountsLineNamesTheDaysStillOpen', (tester) async {
    await pumpCalendar(tester, now: DateTime(2026, 10, 31, 10));
    expect(find.text('4 days still open'), findsOneWidget);
  });

  testWidgets('theCountsLineSaysAllFilledWhenNothingIsLeft', (tester) async {
    repository.plans[MONTH_ID] = build(fillerPhotos(<int>{}));
    await pumpCalendar(tester, now: DateTime(2026, 10, 31, 10));
    expect(find.text('All days filled'), findsOneWidget);
  });

  testWidgets('theLegendIsGone', (tester) async {
    await pumpCalendar(tester);

    expect(find.text('borrowed'), findsNothing);
    expect(find.text('motion photo'), findsNothing);
    expect(find.text('Date uncertain'), findsNothing);
  });

  testWidgets('childSwitchShowsTheCurrentChildSelected', (tester) async {
    await pumpCalendar(tester);

    final switcher = tester.widget<SegmentedButton<int>>(find.byKey(CHILD_SWITCH_KEY));
    expect(switcher.selected, <int>{CHILD_A});
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('aSingleChildHasNoSwitch', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf()],
      },
      plans: <int, MonthPlan>{MONTH_ID: plan27()},
    );
    await pumpCalendar(tester);

    expect(find.byKey(CHILD_SWITCH_KEY), findsNothing);
  });

  testWidgets('primaryButtonIsPreviewMidMonth', (tester) async {
    await pumpCalendar(tester);

    expect(find.text('Preview video'), findsOneWidget);
    expect(find.byKey(CALENDAR_PRIMARY_BUTTON_KEY), findsOneWidget);
  });

  testWidgets('primaryButtonIsCreateWhenTheMonthIsOver', (tester) async {
    await pumpCalendar(tester, now: november9);

    expect(find.text('Create video'), findsOneWidget);
    expect(find.text('Preview video'), findsNothing);
  });

  testWidgets('primaryButtonIsWatchForARenderedMonth', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[
          summaryOf(status: MonthStatus.exported, outputPath: '/renders/7/month.mp4'),
        ],
      },
      plans: <int, MonthPlan>{MONTH_ID: plan27()},
    );
    await pumpCalendar(tester);

    expect(find.text('Watch video'), findsOneWidget);
    await tester.tap(find.byKey(CALENDAR_PRIMARY_BUTTON_KEY));
    await tester.pumpAndSettle();
    expect(find.byType(RenderScreen), findsOneWidget);
  });

  testWidgets('aDoneMonthHasNoPrimaryButton', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(status: MonthStatus.done)],
      },
      plans: <int, MonthPlan>{MONTH_ID: plan27()},
    );
    await pumpCalendar(tester);

    expect(find.byKey(CALENDAR_PRIMARY_BUTTON_KEY), findsNothing);
  });

  testWidgets('uncertainDayShowsTheMarker', (tester) async {
    repository.plans[MONTH_ID] = build(<MediaItem>[
      ...fillerPhotos(<int>{9}),
      item('wa', at(9), MediaKind.video).copyWith(dateUncertain: true),
    ]);
    await pumpCalendar(tester);

    Finder markerIn(int day) {
      return find.descendant(
        of: find.byKey(Key('day-$day')),
        matching: find.byKey(DAY_DATE_UNCERTAIN_KEY),
      );
    }

    expect(markerIn(9), findsOneWidget);
    expect(markerIn(10), findsNothing);
    expect(labelOf(tester, 9), '9, video, date uncertain');
    expect(labelOf(tester, 10), '10, photo');
  });

  testWidgets('aDoneMonthShowsNoUncertainMarker', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(status: MonthStatus.done)],
      },
      plans: <int, MonthPlan>{
        MONTH_ID: build(<MediaItem>[
          ...fillerPhotos(<int>{9}),
          item('wa', at(9), MediaKind.video).copyWith(dateUncertain: true),
        ]),
      },
    );
    await pumpCalendar(tester);

    expect(find.byKey(DAY_DATE_UNCERTAIN_KEY), findsNothing);
    expect(labelOf(tester, 9), '9, video');
  });

  testWidgets('filledDaysShowTheirChosenItemsStill', (tester) async {
    await pumpCalendar(tester);

    Finder stillIn(int day) {
      return find.descendant(of: find.byKey(Key('day-$day')), matching: find.byKey(DAY_STILL_KEY));
    }

    String stillPathOf(int day) {
      final image = tester.widget<Image>(stillIn(day)).image as ResizeImage;
      return (image.imageProvider as FileImage).file.path;
    }

    expect(stillPathOf(4), '/media/photo-4.jpg');
    expect(stillPathOf(2), '/media/${repository.plans[MONTH_ID]!.slots[d(2)]!.itemKey}.jpg');
    expect(stillPathOf(3), '/media/${repository.plans[MONTH_ID]!.slots[d(3)]!.itemKey}.jpg');
    expect(stillIn(9), findsNothing);
  });

  testWidgets('dayTileFliesIntoTheDayEditor', (tester) async {
    await pumpCalendar(tester);

    await tester.tap(find.byKey(const Key('day-9')));
    await tester.pumpAndSettle();

    final tag = dayHeroTag(MONTH_ID, d(9));
    final heroes = find.byWidgetPredicate(
      (widget) => widget is Hero && widget.tag == tag,
      skipOffstage: false,
    );
    expect(heroes, findsNWidgets(2));
    expect(find.descendant(of: find.byType(DayEditorScreen), matching: heroes), findsOne);
  });

  testWidgets('aFilledDayFliesAsItsSharpFramedStill', (tester) async {
    repository.plans[MONTH_ID] = repository.plans[MONTH_ID]!.setCrop(d(2), 0);
    await pumpCalendar(tester);

    await tester.tap(find.byKey(const Key('day-2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final flying = find.byKey(DAY_HERO_PICTURE_KEY);
    expect(flying, findsOneWidget);
    final image = tester.widget<Image>(
      find.descendant(of: flying, matching: find.byType(Image)).first,
    );
    expect((image.image as ResizeImage).width, PREVIEW_DECODE_WIDTH);
    expect(image.alignment, Alignment.centerLeft);
    expect(find.descendant(of: flying, matching: find.byKey(DAY_STILL_LABEL_KEY)), findsNothing);

    await tester.pumpAndSettle();
    expect(flying, findsNothing);
  });

  testWidgets('tapOpensDayEditor', (tester) async {
    await pumpCalendar(tester);

    await tester.tap(find.byKey(const Key('day-9')));
    await tester.pumpAndSettle();

    final editor = tester.widget<DayEditorScreen>(find.byType(DayEditorScreen));
    expect(editor.monthId, MONTH_ID);
    expect(editor.day, d(9));
  });

  testWidgets('reloadsThePlanWhenTheDayEditorCloses', (tester) async {
    await pumpCalendar(tester);
    await tester.tap(find.byKey(const Key('day-9')));
    await tester.pumpAndSettle();

    final monthsCallsBefore = repository.monthsCalls;
    repository.plans[MONTH_ID] = plan27().assign(d(9), 'video-2');
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop();
    await tester.pumpAndSettle();

    expect(repository.monthsCalls, greaterThan(monthsCallsBefore));
    expect(find.text('28/31 filled'), findsOneWidget);
    expect(labelOf(tester, 9), '9, borrowed, checked');
  });

  testWidgets('renderOpensTheRenderScreen', (tester) async {
    await pumpCalendar(tester);

    await tester.tap(find.text('Preview video'));
    await tester.pumpAndSettle();

    expect(tester.widget<RenderScreen>(find.byType(RenderScreen)).monthId, MONTH_ID);
  });

  testWidgets('renderStaysHiddenUntilTheMonthStatusIsKnown', (tester) async {
    repository.monthsGate = Completer<void>();
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          clockProvider.overrideWithValue(() => october20),
        ],
        home: const MonthCalendarScreen(monthId: MONTH_ID),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('27/31 filled'), findsOneWidget);
    expect(find.text('Preview video'), findsNothing);

    repository.monthsGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Preview video'), findsOneWidget);
  });

  testWidgets('renderDisabledWhenNoDayIsFilled', (tester) async {
    final onlyDay = item('only', at(2), MediaKind.photo);
    repository.plans[MONTH_ID] = build(<MediaItem>[onlyDay]).clear(d(2));
    await pumpCalendar(tester);

    expect(find.text('0/31 filled'), findsOneWidget);
    final button = tester.widget<ButtonStyleButton>(
      find.ancestor(of: find.text('Preview video'), matching: find.bySubtype<ButtonStyleButton>()),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('doneMonthHidesRenderButAllowsOpeningDays', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(status: MonthStatus.done)],
      },
      plans: <int, MonthPlan>{MONTH_ID: plan27()},
    );
    await pumpCalendar(tester);

    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Preview video'), findsNothing);
    await tester.tap(find.byKey(const Key('day-9')));
    await tester.pumpAndSettle();
    expect(find.byType(DayEditorScreen), findsOneWidget);
  });

  testWidgets('childChipOpensTheOtherChildsSameMonth', (tester) async {
    await pumpCalendar(tester);

    await tester.tap(find.descendant(of: find.byKey(CHILD_SWITCH_KEY), matching: find.text('B')));
    await tester.pumpAndSettle();

    expect(repository.openedMonths, <(int, int, int)>[(CHILD_B, YEAR, MONTH)]);
    expect(find.byType(MonthCalendarScreen), findsOneWidget);
    expect(find.text('0/31 filled'), findsOneWidget);
    expect(find.text('Add photos & videos for B'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(MonthCalendarScreen)));
    expect(container.read(lastViewedChildProvider), CHILD_B);
  });

  testWidgets('aDoneMonthShowsNoTicks', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(status: MonthStatus.done)],
      },
      plans: <int, MonthPlan>{MONTH_ID: plan27().setCrop(d(4), 0.2)},
    );
    await pumpCalendar(tester);

    expect(find.byKey(DAY_CHECKED_KEY), findsNothing);
    expect(find.textContaining('checked'), findsNothing);
  });

  // Day 3 is borrowed by hand, which counts as checked too.
  testWidgets('theCalendarCountsCheckedDaysAndTicksThem', (tester) async {
    repository.plans[MONTH_ID] = plan27().setCrop(d(4), 0.2);
    await pumpCalendar(tester);

    expect(find.text('2 of 27 checked'), findsOneWidget);
    expect(find.byKey(DAY_CHECKED_KEY), findsNWidgets(2));
    for (final day in <String>['day-3', 'day-4']) {
      expect(
        find.descendant(of: find.byKey(Key(day)), matching: find.byKey(DAY_CHECKED_KEY)),
        findsOneWidget,
      );
    }
  });

  testWidgets('emptyChildMonthOffersAdd', (tester) async {
    repository.plans[MONTH_ID] = build(const <MediaItem>[]);
    await pumpCalendar(tester);

    expect(find.text('Preview video'), findsNothing);
    expect(find.byKey(const Key('day-9')), findsNothing);
    await tester.tap(find.text('Add photos & videos for Child A'));
    await tester.pumpAndSettle();

    expect(find.text(en.shareHint), findsOneWidget);
    expect(find.text(en.openGooglePhotos), findsOneWidget);
  });

  testWidgets('addOpensShareHintWithOpenGooglePhotos', (tester) async {
    await pumpCalendar(tester);

    await openMenuItem(tester, 'Add more items');
    expect(find.text(en.shareHint), findsOneWidget);
    await tester.tap(find.text(en.openGooglePhotos));
    await tester.pumpAndSettle();

    expect(appChannel.openGooglePhotosCalls, 1);
    expect(find.text(en.shareHint), findsNothing);
    expect(find.byType(MonthCalendarScreen), findsOneWidget);
  });

  testWidgets('missingGooglePhotosIsSaid', (tester) async {
    appChannel = FakeAppChannel(googlePhotosInstalled: false);
    await pumpCalendar(tester);

    await openMenuItem(tester, 'Add more items');
    expect(find.text(en.googlePhotosMissing), findsNothing);
    await tester.tap(find.text(en.openGooglePhotos));
    await tester.pumpAndSettle();

    expect(appChannel.openGooglePhotosCalls, 1);
    expect(find.text("Google Photos isn't installed."), findsOneWidget);
    expect(find.text(en.shareHint), findsOneWidget);
  });

  testWidgets('calendarMenuOffersAddMoreDoneDiscardForViewedChild', (tester) async {
    await pumpCalendar(tester);

    await tester.tap(find.byTooltip('Month actions'));
    await tester.pumpAndSettle();
    expect(find.text('Add more items'), findsOneWidget);
    expect(find.text('Mark done'), findsOneWidget);
    expect(find.text('Discard'), findsOneWidget);

    await tester.tap(find.text('Add more items'));
    await tester.pumpAndSettle();
    expect(find.text(en.shareHint), findsOneWidget);
  });

  testWidgets('markDoneStillAsksFirst', (tester) async {
    repository.callLog = <String>[];
    await pumpCalendar(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(MonthCalendarScreen)));
    // An action on another screen whose window is still open.
    await container
        .read(undoWindowProvider.notifier)
        .perform(
          childIds: {CHILD_B},
          action: (repository) => repository.openMonth(CHILD_B, YEAR, 9),
        );

    await openMenuItem(tester, 'Mark done');
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(repository.callLog, isNot(contains('release')));
    await tester.tap(inDialog('Mark done'));
    await tester.pumpAndSettle();

    // Done can't be undone, so the window ends before the month's media go.
    expect(repository.callLog, containsAllInOrder(<String>['release', 'markDone']));
    expect(container.read(undoWindowProvider), isFalse);
  });

  testWidgets('markDoneAsksConfirmation', (tester) async {
    await pumpCalendar(tester);

    await openMenuItem(tester, 'Mark done');
    expect(
      find.descendant(of: find.byType(AlertDialog), matching: find.textContaining('1.2 GB')),
      findsOneWidget,
    );
    await tester.tap(inDialog('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.markedDone, isEmpty);

    await openMenuItem(tester, 'Mark done');
    await tester.tap(inDialog('Mark done'));
    await tester.pumpAndSettle();
    expect(repository.markedDone, <int>[MONTH_ID]);
  });

  Future<String> doneDialogText(WidgetTester tester, MonthSummary summary) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summary],
      },
      plans: <int, MonthPlan>{MONTH_ID: plan27()},
    );
    await pumpCalendar(tester);
    await openMenuItem(tester, 'Mark done');
    final content = tester.widget<AlertDialog>(find.byType(AlertDialog)).content! as Text;
    return content.data!;
  }

  testWidgets('doneDialogWarnsThatAnUnexportedRenderIsDeletedToo', (tester) async {
    final text = await doneDialogText(
      tester,
      summaryOf(status: MonthStatus.rendered, outputPath: '/renders/7/month.mp4'),
    );

    expect(text, contains('1.2 GB'));
    expect(text, contains('and its rendered video'));
    expect(text, contains('Save to device'));
  });

  testWidgets('doneDialogForAnExportedMonthDoesNotNagAboutSaving', (tester) async {
    final text = await doneDialogText(
      tester,
      summaryOf(status: MonthStatus.exported, outputPath: '/renders/7/month.mp4'),
    );

    expect(text, contains('and its rendered video'));
    expect(text, isNot(contains('Save to device')));
  });

  testWidgets('doneDialogForADraftSaysThereIsNoVideoYet', (tester) async {
    final text = await doneDialogText(tester, summaryOf());

    expect(text, isNot(contains('rendered video')));
    expect(text, contains('has not been rendered'));
  });

  testWidgets('discardingADoneMonthAsksFirst', (tester) async {
    // A done month is no open month a restore could bring back, so it can't be undone.
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(status: MonthStatus.done)],
      },
      plans: <int, MonthPlan>{MONTH_ID: plan27()},
    );
    await pumpCalendar(tester);

    await openMenuItem(tester, 'Discard');
    final message = tester
        .widget<Text>(
          find.descendant(of: find.byType(AlertDialog), matching: find.byType(Text)).at(1),
        )
        .data!;
    expect(message, isNot(contains('Google Photos')));
    expect(message, contains('other apps'));
    await tester.tap(inDialog('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.discarded, isEmpty);

    await openMenuItem(tester, 'Discard');
    await tester.tap(inDialog('Discard'));
    await tester.pumpAndSettle();
    expect(repository.discarded, <int>[MONTH_ID]);
    expect(find.text(en.commonUndo), findsNothing);
  });

  testWidgets('theShareHintNamesGalleryGooglePhotosAndWhatsApp', (tester) async {
    await pumpCalendar(tester);

    await openMenuItem(tester, 'Add more items');

    expect(find.byType(ShareSteps), findsOneWidget);
    final hint = tester.widget<Text>(find.text(en.shareHint)).data!;
    for (final source in <String>['Gallery', 'Google Photos', 'WhatsApp']) {
      expect(hint, contains(source));
    }
  });

  testWidgets('calendarTipShowsOnTheFirstVisit', (tester) async {
    final settings = FakeAppSettings();
    await pumpCalendar(tester, settings: settings);

    expect(find.text(en.tipCalendar), findsOneWidget);

    await tester.tap(find.text(en.tipGotIt));
    await tester.pumpAndSettle();

    expect(settings.isTipSeen('calendarV2'), isTrue);
    expect(find.text(en.tipCalendar), findsNothing);
  });

  testWidgets('theUpdatedCalendarTipShowsToAParentWhoDismissedTheOldOne', (tester) async {
    final settings = FakeAppSettings();
    await settings.setTipSeen('calendar');
    await pumpCalendar(tester, settings: settings);

    expect(find.text(en.tipCalendar), findsOneWidget);
  });

  testWidgets('discardActsAtOnceAndLeavesTheCalendar', (tester) async {
    await pumpCalendar(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(navigator.pushNamed('/month/$MONTH_ID'));
    await tester.pumpAndSettle();
    expect(find.byType(MonthCalendarScreen), findsOneWidget);

    await openMenuItem(tester, 'Discard');

    expect(find.byType(AlertDialog), findsNothing);
    expect(repository.discarded, <int>[MONTH_ID]);
    // Only the calendar underneath, which the test opened first, is left.
    expect(find.byType(MonthCalendarScreen), findsOneWidget);
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('discardShowsUndoOnHome', (tester) async {
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          clockProvider.overrideWithValue(() => october20),
        ],
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('October 2026'));
    await tester.pumpAndSettle();
    expect(find.byType(MonthCalendarScreen), findsOneWidget);

    await openMenuItem(tester, 'Discard');
    await tester.pumpAndSettle();

    expect(find.byType(MonthCalendarScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('October 2026'), findsNothing);
    expect(find.text(en.monthDiscarded('October 2026')), findsOneWidget);

    await tester.tap(find.text(en.commonUndo));
    await tester.pumpAndSettle();

    expect(repository.restores, 1);
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text(en.monthDiscarded('October 2026')), findsNothing);
  });

  testWidgets('doneMonthOffersOnlyDiscard', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(status: MonthStatus.done)],
      },
      plans: <int, MonthPlan>{MONTH_ID: plan27()},
    );
    await pumpCalendar(tester);

    await tester.tap(find.byTooltip('Month actions'));
    await tester.pumpAndSettle();

    expect(find.text('Discard'), findsOneWidget);
    expect(find.text('Mark done'), findsNothing);
    expect(find.text('Add more items'), findsNothing);
  });

  testWidgets('weekStartsOnSundayInEnglish', (tester) async {
    await pumpCalendar(tester);

    final sunday = tester.getTopLeft(find.byKey(const Key('day-4'))).dx;
    expect(sunday, lessThan(tester.getTopLeft(find.byKey(const Key('day-5'))).dx));
    expect(sunday, lessThan(tester.getTopLeft(find.byKey(const Key('day-3'))).dx));
    expect(tester.getTopLeft(find.byKey(const Key('day-11'))).dx, sunday);
  });

  testWidgets('weekStartsOnMondayInGerman', (tester) async {
    await pumpCalendar(tester, locale: const Locale('de'));

    expect(find.text('Oktober 2026'), findsWidgets);
    expect(find.text('M'), findsWidgets);
    final monday = tester.getTopLeft(find.byKey(const Key('day-5'))).dx;
    expect(monday, lessThan(tester.getTopLeft(find.byKey(const Key('day-4'))).dx));
    expect(tester.getTopLeft(find.byKey(const Key('day-12'))).dx, monday);
  });

  testWidgets('calendarWeekdaysFollowTheLanguage', (tester) async {
    await pumpCalendar(tester, locale: const Locale('de'));

    expect(find.text('Oktober 2026'), findsWidgets);
    expect(find.text('M'), findsWidgets);
    expect(find.text('27/31 gefüllt'), findsOneWidget);
    expect(labelOf(tester, 2), '2, Video, 2 Reserven');
    expect(find.text('4 Tage noch offen'), findsOneWidget);
  });

  testWidgets('aFailedLoadOffersRetryWithoutRawErrorText', (tester) async {
    repository.loadPlanFailure = Exception('SqliteException: disk I/O error');
    final logged = await capturingDebugPrint(() => pumpCalendar(tester));

    expect(find.text("Couldn't load this month."), findsOneWidget);
    expect(find.textContaining('disk I/O'), findsNothing);
    expect(logged.join('\n'), contains('disk I/O error'));

    repository.loadPlanFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('27/31 filled'), findsOneWidget);
  });

  testWidgets('aFailedDiscardSaysSoAndStaysOnTheMonth', (tester) async {
    await pumpCalendar(tester);
    repository.discardFailure = Exception('SqliteException: disk I/O error');

    final logged = await capturingDebugPrint(() async {
      await openMenuItem(tester, 'Discard');
    });

    expect(tester.takeException(), isNull);
    expect(find.text(en.actionFailed), findsOneWidget);
    expect(logged.single, contains('disk I/O error'));
    expect(find.byType(MonthCalendarScreen), findsOneWidget);
  });

  testWidgets('aFailedMonthContextShowsRetryAndUnlocksNothing', (tester) async {
    repository.monthsFailure = Exception('SqliteException: disk I/O error');
    final logged = await capturingDebugPrint(() => pumpCalendar(tester));

    expect(find.text("Couldn't load this month."), findsOneWidget);
    expect(find.textContaining('disk I/O'), findsNothing);
    expect(logged.join('\n'), contains('disk I/O error'));
    expect(find.text('Preview video'), findsNothing);
    expect(find.byKey(const Key('day-9')), findsNothing);

    repository.monthsFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('27/31 filled'), findsOneWidget);
    expect(find.text('Preview video'), findsOneWidget);
    expect(find.byTooltip('Month actions'), findsOneWidget);
  });

  testWidgets('doneMonthShowsNoEditControlsWhileItsStatusLoads', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(status: MonthStatus.done)],
      },
      plans: <int, MonthPlan>{MONTH_ID: build(const <MediaItem>[])},
    )..monthsGate = Completer<void>();
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          clockProvider.overrideWithValue(() => october20),
        ],
        home: const MonthCalendarScreen(monthId: MONTH_ID),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Add photos & videos'), findsNothing);
    expect(find.text('Preview video'), findsNothing);
    expect(find.byTooltip('Month actions'), findsNothing);

    repository.monthsGate!.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('Add photos & videos'), findsNothing);
    expect(find.text('Preview video'), findsNothing);
  });

  testWidgets('emptyDoneMonthSaysDoneWithoutAddPrompt', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[Child(id: CHILD_A, name: 'Child A')],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(status: MonthStatus.done)],
      },
      plans: <int, MonthPlan>{MONTH_ID: build(const <MediaItem>[])},
    );
    await pumpCalendar(tester);

    expect(find.text('This month is done'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.textContaining('Add photos & videos'), findsNothing);
    expect(find.text('No photos or videos yet'), findsNothing);
  });
}
