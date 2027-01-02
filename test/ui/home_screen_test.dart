import 'package:app/app/providers.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/ui/children_screen.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/app_mark.dart';
import 'package:app/ui/home_screen.dart';
import 'package:app/ui/month_strip.dart';
import 'package:app/ui/month_title_hero.dart';
import 'package:app/ui/month_calendar_screen.dart';
import 'package:app/ui/settings_screen.dart';
import 'package:app/ui/share_steps.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

const int CHILD_A = 1;
const int CHILD_B = 2;
const int A_SEPTEMBER = 1;
const int A_OCTOBER = 2;
const int B_OCTOBER = 3;
const Child FIRST_CHILD = Child(id: CHILD_A, name: 'Child A');
const Child SECOND_CHILD = Child(id: CHILD_B, name: 'Child B');

MonthSummary summaryOf(
  int id,
  int childId,
  int month, {
  required int filled,
  int? items,
  MonthStatus status = MonthStatus.draft,
  int storageBytes = 0,
  Set<int> filledDays = const <int>{},
}) {
  return MonthSummary(
    id: id,
    childId: childId,
    year: 2026,
    month: month,
    status: status,
    filledCount: filled,
    itemCount: items ?? filled,
    dayCount: DateUtils.getDaysInMonth(2026, month),
    storageBytes: storageBytes,
    exportCount: 0,
    filledDays: filledDays,
  );
}

MonthPlan emptyPlan(int month) {
  return MonthPlan(
    year: 2026,
    month: month,
    items: const <String, MediaItem>{},
    captureDays: const <String, LocalDate>{},
    slots: const <LocalDate, DaySlot>{},
  );
}

/// A plan whose [days] are filled, each with a still that does not exist on disk.
MonthPlan planWithDays(int month, Set<int> days) {
  final items = <String, MediaItem>{
    for (final day in days)
      'item$day': MediaItem(
        key: 'item$day',
        createTimeUtc: DateTime.utc(2026, month, day, 10),
        kind: MediaKind.photo,
        filename: 'item$day.jpg',
        width: 1080,
        height: 1920,
        durationMs: 0,
        scores: const <double>[],
        videoPath: null,
        stillPath: '/missing/item$day.jpg',
      ),
  };
  return MonthPlan(
    year: 2026,
    month: month,
    items: items,
    captureDays: <String, LocalDate>{
      for (final day in days) 'item$day': LocalDate(2026, month, day),
    },
    slots: <LocalDate, DaySlot>{
      for (final day in days)
        LocalDate(2026, month, day): DaySlot(
          day: LocalDate(2026, month, day),
          itemKey: 'item$day',
          startMs: 0,
          cropX: 0.5,
          origin: SlotOrigin.own,
        ),
    },
  );
}

Set<int> daysUpTo(int last) => <int>{for (var day = 1; day <= last; day++) day};

/// Child A has September and October, Child B only October.
FakeMonthRepository twoChildrenRepository() {
  return FakeMonthRepository(
    children: const <Child>[FIRST_CHILD, SECOND_CHILD],
    months: <int, List<MonthSummary>>{
      CHILD_A: <MonthSummary>[
        summaryOf(A_SEPTEMBER, CHILD_A, 9, filled: 20),
        summaryOf(A_OCTOBER, CHILD_A, 10, filled: 27),
      ],
      CHILD_B: <MonthSummary>[summaryOf(B_OCTOBER, CHILD_B, 10, filled: 12)],
    },
    plans: <int, MonthPlan>{
      A_SEPTEMBER: emptyPlan(9),
      A_OCTOBER: emptyPlan(10),
      B_OCTOBER: emptyPlan(10),
    },
  );
}

void main() {
  late FakeMonthRepository repository;

  setUp(() {
    repository = twoChildrenRepository();
  });

  Future<void> pumpHome(WidgetTester tester, {DateTime? today, FakeAppChannel? appChannel}) async {
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          clockProvider.overrideWithValue(() => today ?? DateTime(2026, 11, 5)),
          appChannelProvider.overrideWithValue(appChannel ?? FakeAppChannel()),
        ],
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> chooseNewMonthFromMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(HOME_MENU_KEY));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.homeNewMonth));
    await tester.pumpAndSettle();
  }

  Finder monthCard(int year, int month) => find.byKey(Key('month-$year-$month'));

  Finder inCard(int month, String text) {
    return find.descendant(of: monthCard(2026, month), matching: find.text(text));
  }

  Finder inDialog(String text) {
    return find.descendant(of: find.byType(AlertDialog), matching: find.text(text));
  }

  void rememberChild(WidgetTester tester, int childId) {
    ProviderScope.containerOf(tester.element(find.byType(HomeScreen)))
        .read(lastViewedChildProvider.notifier)
        .remember(childId);
  }

  int openedCalendarMonthId(WidgetTester tester) {
    return tester.widget<MonthCalendarScreen>(find.byType(MonthCalendarScreen)).monthId;
  }

  testWidgets('theTitleDrawsTheAppIconBesideTheName', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpHome(tester);

    expect(find.byType(AppMark), findsWidgets);
    expect(find.text('Little Seconds'), findsWidgets);
    // A screen reader hears the app's name.
    expect(find.bySemanticsLabel('Little Seconds'), findsWidgets);
    semantics.dispose();
  });

  testWidgets('homeListsMonthsWithPerChildSummary', (tester) async {
    await pumpHome(tester);

    expect(monthCard(2026, 10), findsOneWidget);
    expect(monthCard(2026, 9), findsOneWidget);
    expect(
      tester.getTopLeft(monthCard(2026, 10)).dy,
      lessThan(tester.getTopLeft(monthCard(2026, 9)).dy),
    );
    expect(inCard(10, 'October 2026'), findsOneWidget);
    expect(inCard(10, 'Child A'), findsOneWidget);
    expect(inCard(10, '27/31'), findsOneWidget);
    expect(inCard(10, 'Child B'), findsOneWidget);
    expect(inCard(10, '12/31'), findsOneWidget);
    expect(inCard(9, 'Child A'), findsOneWidget);
    expect(inCard(9, '20/30'), findsOneWidget);
    expect(inCard(9, 'Child B'), findsNothing);
  });

  testWidgets('tappingAMonthOpensTheFirstChildWhenNoneWasViewed', (tester) async {
    await pumpHome(tester);

    await tester.tap(inCard(10, 'October 2026'));
    await tester.pumpAndSettle();

    expect(openedCalendarMonthId(tester), A_OCTOBER);
  });

  testWidgets('tappingAMonthOpensTheLastViewedChild', (tester) async {
    await pumpHome(tester);
    rememberChild(tester, CHILD_B);

    await tester.tap(inCard(10, 'October 2026'));
    await tester.pumpAndSettle();
    expect(openedCalendarMonthId(tester), B_OCTOBER);

    // September has no row for Child B, so it opens the child that has one.
    Navigator.of(tester.element(find.byType(MonthCalendarScreen))).pop();
    await tester.pumpAndSettle();
    await tester.tap(inCard(9, 'September 2026'));
    await tester.pumpAndSettle();
    expect(openedCalendarMonthId(tester), A_SEPTEMBER);
  });

  testWidgets('tappingAChildsRowOpensThatChildsCalendar', (tester) async {
    await pumpHome(tester);
    rememberChild(tester, CHILD_A);

    await tester.tap(inCard(10, 'Child B'));
    await tester.pumpAndSettle();
    expect(openedCalendarMonthId(tester), B_OCTOBER);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen, skipOffstage: false)),
    );
    expect(container.read(lastViewedChildProvider), CHILD_B);

    Navigator.of(tester.element(find.byType(MonthCalendarScreen))).pop();
    await tester.pumpAndSettle();
    final strips = find.descendant(of: monthCard(2026, 10), matching: find.byType(MonthStrip));
    await tester.tap(strips.first);
    await tester.pumpAndSettle();
    expect(openedCalendarMonthId(tester), A_OCTOBER);
  });

  Finder monthHero(int year, int month) {
    return find.byWidgetPredicate(
      (widget) => widget is Hero && widget.tag == monthHeroTag(year, month),
    );
  }

  testWidgets('monthTitleFliesIntoTheCalendar', (tester) async {
    await pumpHome(tester);
    expect(monthHero(2026, 10), findsOneWidget);

    await tester.tap(monthCard(2026, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(openedCalendarMonthId(tester), A_OCTOBER);

    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(MonthCalendarScreen), matching: monthHero(2026, 10)),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('noHeroUnderReducedMotion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpHome(tester);

    final hero = monthHero(2026, 10);
    expect(hero, findsOneWidget);
    final mode = find.ancestor(of: hero, matching: find.byType(HeroMode)).first;
    expect(tester.widget<HeroMode>(mode).enabled, isFalse);
  });

  testWidgets('newMonthAsksOnlyForTheMonth', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[FIRST_CHILD, SECOND_CHILD],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(A_SEPTEMBER, CHILD_A, 9, filled: 20)],
      },
      plans: <int, MonthPlan>{A_SEPTEMBER: emptyPlan(9)},
    );
    await pumpHome(tester);

    await chooseNewMonthFromMenu(tester);
    expect(inDialog('October 2026'), findsOneWidget);
    expect(inDialog('Child A'), findsNothing);
    expect(inDialog('Child B'), findsNothing);
    await tester.tap(inDialog('Start month'));
    await tester.pumpAndSettle();

    expect(repository.openedMonths, <(int, int, int)>[(CHILD_A, 2026, 10), (CHILD_B, 2026, 10)]);
    expect(openedCalendarMonthId(tester), FakeMonthRepository.NEW_MONTH_ID);
  });

  testWidgets('newMonthOpensTheLastViewedChild', (tester) async {
    await pumpHome(tester);
    rememberChild(tester, CHILD_B);

    await chooseNewMonthFromMenu(tester);
    await tester.tap(inDialog('Start month'));
    await tester.pumpAndSettle();

    final (childB, _, _) = repository.openedMonths.last;
    expect(childB, CHILD_B);
    expect(openedCalendarMonthId(tester), FakeMonthRepository.NEW_MONTH_ID + 1);
  });

  testWidgets('newMonthDisablesMonthsThatAlreadyExist', (tester) async {
    await pumpHome(tester);

    await chooseNewMonthFromMenu(tester);

    // October exists, so the default moves to the nearest free month.
    expect(inDialog('November 2026'), findsOneWidget);
    await tester.tap(inDialog('November 2026'));
    await tester.pumpAndSettle();
    final items = tester.widgetList<DropdownMenuItem<(int, int)>>(
      find.byType(DropdownMenuItem<(int, int)>),
    );
    final byMonth = <(int, int), bool>{for (final item in items) item.value!: item.enabled};
    expect(byMonth[(2026, 10)], isFalse);
    expect(byMonth[(2026, 9)], isFalse);
    expect(byMonth[(2026, 8)], isTrue);
  });

  testWidgets('newMonthInJanuaryDefaultsToDecemberOfThePreviousYear', (tester) async {
    await pumpHome(tester, today: DateTime(2026, 1, 15));

    await chooseNewMonthFromMenu(tester);

    expect(inDialog('December 2025'), findsOneWidget);
  });

  testWidgets('doubleTapOnNewMonthOpensOneDialog', (tester) async {
    await pumpHome(tester);

    // Two presses before a frame: a second tap gesture would hit the first dialog's barrier,
    // so the button's callback is called twice directly.
    final menu = tester.widget<PopupMenuButton<HomeMenuAction>>(find.byKey(HOME_MENU_KEY));
    menu.onSelected!(HomeMenuAction.newMonth);
    menu.onSelected!(HomeMenuAction.newMonth);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('noMonthsYetOffersToStartTheFirstMonth', (tester) async {
    repository = FakeMonthRepository(children: const <Child>[FIRST_CHILD]);
    await pumpHome(tester);

    expect(find.text('Start your first month'), findsOneWidget);
    expect(find.text(en.homeFirstMonthHint), findsOneWidget);
    expect(find.textContaining('Choose a month'), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    await tester.ensureVisible(find.text('New month'));
    await tester.tap(find.text('New month'));
    await tester.pumpAndSettle();
    expect(inDialog('October 2026'), findsOneWidget);
  });

  testWidgets('noMonthsYetOffersToOpenGooglePhotos', (tester) async {
    repository = FakeMonthRepository(children: const <Child>[FIRST_CHILD]);
    final appChannel = FakeAppChannel(googlePhotosInstalled: false);
    await pumpHome(tester, appChannel: appChannel);

    await tester.tap(find.text(en.openGooglePhotos));
    await tester.pumpAndSettle();

    expect(appChannel.openGooglePhotosCalls, 1);
    expect(find.text(en.googlePhotosMissing), findsOneWidget);
  });

  testWidgets('emptyHomeMentionsGalleryGooglePhotosAndWhatsApp', (tester) async {
    repository = FakeMonthRepository(children: const <Child>[FIRST_CHILD]);
    await pumpHome(tester);

    expect(find.byType(ShareSteps), findsOneWidget);
    final hint = tester.widget<Text>(find.text(en.homeFirstMonthHint)).data!;
    for (final source in <String>['Gallery', 'Google Photos', 'WhatsApp']) {
      expect(hint, contains(source));
    }
  });

  testWidgets('childrenReachableFromSettings', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byTooltip(en.settingsTitle));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.text(en.settingsChildren));
    await tester.pumpAndSettle();

    expect(find.byType(ChildrenScreen), findsOneWidget);
  });

  testWidgets('firstRunWithoutChildrenAsksForAChild', (tester) async {
    repository = FakeMonthRepository();
    await pumpHome(tester);

    expect(inDialog('Add child'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Child A');
    await tester.tap(inDialog('Add'));
    await tester.pumpAndSettle();

    expect(repository.addedChildren, <String>['Child A']);
    expect(find.text('Start your first month'), findsOneWidget);
  });

  testWidgets('cancellingTheFirstChildLeavesOneWayToAddIt', (tester) async {
    repository = FakeMonthRepository();
    await pumpHome(tester);

    await tester.tap(inDialog('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.text('Add a child'));
    await tester.pumpAndSettle();
    expect(inDialog('Add child'), findsOneWidget);
  });

  testWidgets('aFailedLoadOffersRetryWithoutRawErrorText', (tester) async {
    repository.monthsFailure = Exception('SqliteException: disk I/O error');
    final logged = await capturingDebugPrint(() => pumpHome(tester));

    expect(find.text("Couldn't load your months."), findsOneWidget);
    expect(find.textContaining('disk I/O'), findsNothing);
    expect(logged.join('\n'), contains('disk I/O error'));

    repository.monthsFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(monthCard(2026, 10), findsOneWidget);
  });

  testWidgets('aFailedNewMonthSaysSoAndStaysUsable', (tester) async {
    await pumpHome(tester);
    repository.openMonthFailure = Exception('SqliteException: disk I/O error');

    final logged = await capturingDebugPrint(() async {
      await chooseNewMonthFromMenu(tester);
      await tester.tap(inDialog('Start month'));
      await tester.pumpAndSettle();
    });

    expect(tester.takeException(), isNull);
    expect(find.text(en.actionFailed), findsOneWidget);
    expect(logged.single, contains('disk I/O error'));
    expect(find.byType(MonthCalendarScreen), findsNothing);
    expect(tester.widget<PopupMenuButton<HomeMenuAction>>(find.byKey(HOME_MENU_KEY)).enabled, true);
  });

  /// Child A and B both have an empty November; October has items for Child A only.
  FakeMonthRepository withEmptyNovember({MonthStatus novemberStatus = MonthStatus.draft}) {
    return FakeMonthRepository(
      children: const <Child>[FIRST_CHILD, SECOND_CHILD],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[
          summaryOf(A_OCTOBER, CHILD_A, 10, filled: 27),
          summaryOf(4, CHILD_A, 11, filled: 0, status: novemberStatus),
        ],
        CHILD_B: <MonthSummary>[
          summaryOf(B_OCTOBER, CHILD_B, 10, filled: 0),
          summaryOf(5, CHILD_B, 11, filled: 0),
        ],
      },
    );
  }

  Finder monthOptions(int month) {
    return find.descendant(of: monthCard(2026, month), matching: find.byTooltip('Month options'));
  }

  testWidgets('anEmptyMonthCanBeRemovedForAllChildrenInOneStep', (tester) async {
    repository = withEmptyNovember();
    await pumpHome(tester);

    await tester.tap(monthOptions(11));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove month'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(repository.discarded, <int>[4, 5]);
    expect(monthCard(2026, 11), findsNothing);
    expect(monthCard(2026, 10), findsOneWidget);
  });

  testWidgets('removingAnEmptyMonthCanBeUndone', (tester) async {
    repository = withEmptyNovember();
    await pumpHome(tester);
    await tester.tap(monthOptions(11));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove month'));
    await tester.pumpAndSettle();
    expect(find.text(en.homeMonthRemoved('November 2026')), findsOneWidget);

    await tester.tap(find.text(en.commonUndo));
    await tester.pumpAndSettle();

    // Both children's Novembers come back.
    expect(monthCard(2026, 11), findsOneWidget);
    expect([for (final month in await repository.months(CHILD_A)) month.id], contains(4));
    expect([for (final month in await repository.months(CHILD_B)) month.id], contains(5));
    expect(find.text(en.homeMonthRemoved('November 2026')), findsNothing);
  });

  testWidgets('aMonthWithItemsForAnyChildCannotBeRemovedFromHome', (tester) async {
    repository = withEmptyNovember();
    await pumpHome(tester);

    expect(monthOptions(10), findsNothing);
    expect(monthOptions(11), findsOneWidget);
  });

  testWidgets('aDoneEmptyMonthCannotBeRemovedFromHome', (tester) async {
    repository = withEmptyNovember(novemberStatus: MonthStatus.done);
    await pumpHome(tester);

    expect(monthOptions(11), findsNothing);
  });

  Finder stripCellOf(int month, int day) {
    return find.descendant(of: monthCard(2026, month), matching: find.byKey(stripCellKey(day)));
  }

  testWidgets('cardsShowAStripPerChild', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[FIRST_CHILD, SECOND_CHILD],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[
          summaryOf(A_OCTOBER, CHILD_A, 10, filled: 3, filledDays: daysUpTo(3)),
        ],
        CHILD_B: <MonthSummary>[
          summaryOf(B_OCTOBER, CHILD_B, 10, filled: 2, filledDays: daysUpTo(2)),
        ],
      },
      plans: <int, MonthPlan>{
        A_OCTOBER: planWithDays(10, daysUpTo(3)),
        B_OCTOBER: planWithDays(10, daysUpTo(2)),
      },
    );
    await pumpHome(tester, today: DateTime(2026, 10, 3));

    // On the 3rd of October: A has days 1-3 filled, B has 1-2 filled and the 3rd still open.
    expect(find.byType(MonthStrip), findsNWidgets(2));
    expect(stripCellOf(10, 1), findsNWidgets(2));
    expect(stripCellOf(10, 3), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('pillWordsFollowTheState', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[FIRST_CHILD, SECOND_CHILD],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[
          summaryOf(1, CHILD_A, 11, filled: 3, filledDays: daysUpTo(3)),
          summaryOf(2, CHILD_A, 10, filled: 3, status: MonthStatus.rendered),
          summaryOf(3, CHILD_A, 9, filled: 3, status: MonthStatus.done),
          summaryOf(4, CHILD_A, 8, filled: 3),
        ],
        CHILD_B: <MonthSummary>[
          summaryOf(5, CHILD_B, 11, filled: 5, filledDays: daysUpTo(5)),
          summaryOf(6, CHILD_B, 10, filled: 3, status: MonthStatus.exported),
        ],
      },
      plans: <int, MonthPlan>{
        1: planWithDays(11, daysUpTo(3)),
        2: planWithDays(10, daysUpTo(3)),
        4: planWithDays(8, daysUpTo(3)),
        5: planWithDays(11, daysUpTo(5)),
        6: planWithDays(10, daysUpTo(3)),
      },
    );
    // Four cards: a tall window builds them all.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 3000);
    addTearDown(tester.view.reset);
    await pumpHome(tester);

    expect(inCard(11, en.pillDaysOpen(2)), findsOneWidget);
    expect(inCard(11, en.pillAllFilled), findsOneWidget);
    expect(inCard(10, en.pillRendered), findsOneWidget);
    expect(inCard(10, en.pillShared), findsOneWidget);
    expect(inCard(9, en.pillDone), findsOneWidget);
    expect(inCard(8, en.pillReadyToRender), findsOneWidget);
    expect(en.pillDaysOpen(1), '1 day open');
    expect(en.pillDaysOpen(2), '2 days open');
  });

  testWidgets('sharedRowOffersFinishWithItsSize', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[FIRST_CHILD, SECOND_CHILD],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(A_OCTOBER, CHILD_A, 10, filled: 3)],
        CHILD_B: <MonthSummary>[
          summaryOf(
            B_OCTOBER,
            CHILD_B,
            10,
            filled: 3,
            status: MonthStatus.exported,
            storageBytes: 870 * BYTES_PER_MB,
          ),
        ],
      },
      plans: <int, MonthPlan>{
        A_OCTOBER: planWithDays(10, daysUpTo(3)),
        B_OCTOBER: planWithDays(10, daysUpTo(3)),
      },
    );
    await pumpHome(tester);

    final finish = en.homeFinish('870.0 MB');
    expect(inCard(10, finish), findsOneWidget);
    // Only a shared row offers it, and one shared child of two does not sum a header.
    expect(find.textContaining('frees'), findsOneWidget);
    await tester.tap(inCard(10, finish));
    await tester.pumpAndSettle();
    expect(find.byType(MonthCalendarScreen), findsNothing);
    await tester.tap(inDialog(en.monthMarkDone));
    await tester.pumpAndSettle();

    expect(repository.markedDone, <int>[B_OCTOBER]);
  });

  testWidgets('theHeaderSumsWhatFinishingFreesOnlyWhenEveryChildIsShared', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[FIRST_CHILD, SECOND_CHILD],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[
          summaryOf(
            A_OCTOBER,
            CHILD_A,
            10,
            filled: 3,
            status: MonthStatus.exported,
            storageBytes: 870 * BYTES_PER_MB,
          ),
        ],
        CHILD_B: <MonthSummary>[
          summaryOf(
            B_OCTOBER,
            CHILD_B,
            10,
            filled: 3,
            status: MonthStatus.exported,
            storageBytes: 530 * BYTES_PER_MB,
          ),
        ],
      },
      plans: <int, MonthPlan>{
        A_OCTOBER: planWithDays(10, daysUpTo(3)),
        B_OCTOBER: planWithDays(10, daysUpTo(3)),
      },
    );
    await pumpHome(tester);

    expect(inCard(10, en.homeFreesTotal('1.4 GB')), findsOneWidget);

    // With very large text the month's name keeps its line (the test font is extra wide).
    final title = inCard(10, 'October 2026');
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    final oneLine = tester.getSize(title).height;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();

    expect(tester.getSize(title).height, lessThan(oneLine * 2));
  });

  testWidgets('doneRowHasNoStrip', (tester) async {
    // The done month has no plan in the fake: loading one for a strip would fail the test.
    repository = FakeMonthRepository(
      children: const <Child>[FIRST_CHILD, SECOND_CHILD],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[
          summaryOf(A_OCTOBER, CHILD_A, 10, filled: 3, status: MonthStatus.done),
        ],
        CHILD_B: <MonthSummary>[summaryOf(B_OCTOBER, CHILD_B, 10, filled: 3)],
      },
      plans: <int, MonthPlan>{B_OCTOBER: planWithDays(10, daysUpTo(3))},
    );
    await pumpHome(tester);

    expect(find.byType(MonthStrip), findsOneWidget);
    expect(inCard(10, en.pillDone), findsOneWidget);
    expect(inCard(10, 'Child A'), findsOneWidget);
  });

  testWidgets('allDoneMonthIsCompact', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[FIRST_CHILD, SECOND_CHILD],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[
          summaryOf(A_OCTOBER, CHILD_A, 10, filled: 3, status: MonthStatus.done),
        ],
        CHILD_B: <MonthSummary>[
          summaryOf(B_OCTOBER, CHILD_B, 10, filled: 3, status: MonthStatus.done),
        ],
      },
    );
    await pumpHome(tester);

    expect(inCard(10, 'October 2026'), findsOneWidget);
    expect(inCard(10, 'Child A, Child B'), findsOneWidget);
    expect(inCard(10, en.pillDone), findsOneWidget);
    expect(inCard(10, 'Child A'), findsNothing);
    expect(
      find.descendant(of: monthCard(2026, 10), matching: find.byType(LinearProgressIndicator)),
      findsNothing,
    );
    await tester.tap(monthCard(2026, 10));
    await tester.pumpAndSettle();
    expect(openedCalendarMonthId(tester), A_OCTOBER);
  });

  testWidgets('noMegabytesOnCards', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[FIRST_CHILD],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[
          summaryOf(A_OCTOBER, CHILD_A, 10, filled: 3, storageBytes: 340 * BYTES_PER_MB),
        ],
      },
      plans: <int, MonthPlan>{A_OCTOBER: planWithDays(10, daysUpTo(3))},
    );
    await pumpHome(tester);

    expect(find.textContaining('MB'), findsNothing);
    expect(find.textContaining('GB'), findsNothing);
  });

  testWidgets('newMonthLivesInTheMenu', (tester) async {
    await pumpHome(tester);

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text(en.homeNewMonth), findsNothing);
    await chooseNewMonthFromMenu(tester);

    expect(inDialog('November 2026'), findsOneWidget);
  });

  testWidgets('aStillThatIsMissingDoesNotBreakTheStrip', (tester) async {
    final plan = planWithDays(10, daysUpTo(2));
    repository = FakeMonthRepository(
      children: const <Child>[FIRST_CHILD],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[summaryOf(A_OCTOBER, CHILD_A, 10, filled: 2)],
      },
      plans: <int, MonthPlan>{A_OCTOBER: plan},
    );
    await pumpHome(tester, today: DateTime(2026, 10, 3));

    expect(stripCellOf(10, 1), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
