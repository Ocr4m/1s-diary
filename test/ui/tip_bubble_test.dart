import 'package:app/app/providers.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/ui/day_editor_screen.dart';
import 'package:app/ui/tip_bubble.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/fixtures.dart';
import 'fakes.dart';

const String FIRST_TIP = 'first';
const String SECOND_TIP = 'second';
const String FIRST_MESSAGE = 'The first tip';
const String SECOND_MESSAGE = 'The second tip';
const int MONTH_ID = 7;
const int CHILD_ID = 1;

/// Tall enough that the whole day editor fits without scrolling.
const Size TEST_SCREEN = Size(800, 2400);

void main() {
  late FakeAppSettings settings;

  setUp(() {
    settings = FakeAppSettings();
  });

  Future<void> pumpTips(WidgetTester tester, List<(String, String)> tips) async {
    await tester.pumpWidget(
      testApp(
        overrides: const [],
        settings: settings,
        home: Scaffold(
          body: Column(
            children: <Widget>[
              for (final (tipId, message) in tips)
                TipBubble(tipId: tipId, message: message, child: Text('anchor $tipId')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('tipShowsOnceAndGotItDismissesForGood', (tester) async {
    await pumpTips(tester, const <(String, String)>[(FIRST_TIP, FIRST_MESSAGE)]);

    expect(find.text(FIRST_MESSAGE), findsOneWidget);
    expect(find.text('anchor $FIRST_TIP'), findsOneWidget);

    await tester.tap(find.text(en.tipGotIt));
    await tester.pumpAndSettle();

    expect(find.text(FIRST_MESSAGE), findsNothing);
    expect(settings.isTipSeen(FIRST_TIP), isTrue);

    // The next visit of the screen doesn't show it again.
    await tester.pumpWidget(const SizedBox());
    await pumpTips(tester, const <(String, String)>[(FIRST_TIP, FIRST_MESSAGE)]);
    expect(find.text(FIRST_MESSAGE), findsNothing);
    expect(find.text('anchor $FIRST_TIP'), findsOneWidget);
  });

  testWidgets('onlyOneTipAtATime', (tester) async {
    await pumpTips(tester, const <(String, String)>[
      (FIRST_TIP, FIRST_MESSAGE),
      (SECOND_TIP, SECOND_MESSAGE),
    ]);

    expect(find.text(FIRST_MESSAGE), findsOneWidget);
    expect(find.text(SECOND_MESSAGE), findsNothing);
    expect(find.text(en.tipGotIt), findsOneWidget);

    await tester.tap(find.text(en.tipGotIt));
    await tester.pumpAndSettle();

    expect(find.text(FIRST_MESSAGE), findsNothing);
    expect(find.text(SECOND_MESSAGE), findsOneWidget);
    expect(settings.isTipSeen(SECOND_TIP), isFalse);
  });

  testWidgets('aTipWaitsWhileAnotherScreenIsOnTop', (tester) async {
    await pumpTips(tester, const <(String, String)>[(FIRST_TIP, FIRST_MESSAGE)]);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));

    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(
          body: TipBubble(tipId: SECOND_TIP, message: SECOND_MESSAGE, child: Text('top')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The covered screen's tip gives way to the one on screen.
    expect(find.text(FIRST_MESSAGE), findsNothing);
    expect(find.text(SECOND_MESSAGE), findsOneWidget);

    navigator.pop();
    await tester.pumpAndSettle();

    expect(find.text(FIRST_MESSAGE), findsOneWidget);
    expect(settings.isTipSeen(FIRST_TIP), isFalse);
  });

  testWidgets('theTipIdsAreTheFourScreens', (tester) async {
    expect(
      <String>[TipIds.CALENDAR, TipIds.DAY_EDITOR, TipIds.RECEIVE, TipIds.UNCERTAIN_DATE],
      // The calendar and day editor tips took over the legend and filmstrip explanations, so they
      // show once more to a parent who dismissed the earlier text.
      <String>['calendarV2', 'dayEditorV2', 'receive', 'uncertainDate'],
    );
  });

  group('day editor', () {
    Future<void> pumpEditor(WidgetTester tester, MonthPlan plan, int day) async {
      tester.view.physicalSize = TEST_SCREEN;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = FakeMonthRepository(
        children: const <Child>[Child(id: CHILD_ID, name: 'Child A')],
        months: <int, List<MonthSummary>>{
          CHILD_ID: <MonthSummary>[
            const MonthSummary(
              id: MONTH_ID,
              childId: CHILD_ID,
              year: YEAR,
              month: MONTH,
              status: MonthStatus.draft,
              filledCount: 0,
              itemCount: 0,
              dayCount: 31,
              storageBytes: 0,
              exportCount: 0,
            ),
          ],
        },
        plans: <int, MonthPlan>{MONTH_ID: plan},
      );
      await tester.pumpWidget(
        testApp(
          overrides: [
            monthRepositoryProvider.overrideWithValue(repository),
            clipPlayerFactoryProvider.overrideWithValue(FakeClipPlayers().create),
            filmstripCacheProvider.overrideWithValue(FakeFilmstripCache()),
          ],
          settings: settings,
          home: DayEditorScreen(monthId: MONTH_ID, day: d(day)),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Day 2 holds a photo with a sure date, day 3 the WhatsApp photo "wa", whose date is a
    /// guess.
    MonthPlan planWithGuessedPhotoOnDay3() {
      return build(<MediaItem>[
        ...fillerPhotos(<int>{3}),
        item('wa', at(3), MediaKind.photo).copyWith(dateUncertain: true),
      ]);
    }

    testWidgets('uncertainDateTipShowsWithTheFirstUncertainItem', (tester) async {
      await settings.setTipSeen(TipIds.DAY_EDITOR);
      await pumpEditor(tester, planWithGuessedPhotoOnDay3(), 2);

      expect(find.text(en.tipUncertainDate), findsNothing);

      // A fresh app: the editor opened on day 2 would otherwise stay on day 2.
      await tester.pumpWidget(const SizedBox());
      await pumpEditor(tester, planWithGuessedPhotoOnDay3(), 3);

      expect(find.text(en.tipUncertainDate), findsOneWidget);
      expect(find.text(en.dateUncertain), findsOneWidget);

      await tester.tap(find.text(en.tipGotIt));
      await tester.pumpAndSettle();

      expect(settings.isTipSeen(TipIds.UNCERTAIN_DATE), isTrue);
      expect(find.text(en.tipUncertainDate), findsNothing);
    });

    testWidgets('theDayEditorTipComesWithTheFilmstrip', (tester) async {
      await pumpEditor(
        tester,
        build(<MediaItem>[
          ...fillerPhotos(<int>{2}),
          item('clip', at(2), MediaKind.video, durationMs: 4000),
        ]),
        2,
      );

      expect(find.text(en.tipDayEditor), findsOneWidget);
    });

    testWidgets('theUpdatedDayEditorTipShowsToAParentWhoDismissedTheOldOne', (tester) async {
      await settings.setTipSeen('dayEditor');
      await pumpEditor(
        tester,
        build(<MediaItem>[
          ...fillerPhotos(<int>{2}),
          item('clip', at(2), MediaKind.video, durationMs: 4000),
        ]),
        2,
      );

      expect(find.text(en.tipDayEditor), findsOneWidget);
    });
  });
}
