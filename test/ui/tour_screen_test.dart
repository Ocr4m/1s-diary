import 'package:app/app/providers.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/ui/children_screen.dart';
import 'package:app/ui/home_screen.dart';
import 'package:app/ui/share_steps.dart';
import 'package:app/ui/tour_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

const Child MIA = Child(id: 1, name: 'Mia');

void main() {
  late FakeAppSettings settings;

  setUp(() {
    settings = FakeAppSettings();
  });

  /// The tour as the first start shows it: the only route, replaced by home when it closes.
  Future<void> pumpTour(WidgetTester tester, {List<Child> children = const <Child>[]}) async {
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(FakeMonthRepository(children: children)),
          appChannelProvider.overrideWithValue(FakeAppChannel()),
        ],
        settings: settings,
        home: const TourScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.text(en.tourNext));
    await tester.pumpAndSettle();
  }

  testWidgets('tourHasThreePagesAndSkip', (tester) async {
    await pumpTour(tester);

    expect(find.text(en.tourWelcomeTitle), findsOneWidget);
    expect(find.text(en.tourWelcomeBody), findsOneWidget);
    expect(find.text(en.tourSkip), findsOneWidget);
    expect(find.bySemanticsLabel(en.tourPage(1, 3)), findsOneWidget);

    await next(tester);
    expect(find.text(en.tourShareTitle), findsOneWidget);
    expect(find.text(en.tourShareBody), findsOneWidget);
    expect(find.text(en.tourSkip), findsOneWidget);

    await next(tester);
    expect(find.text(en.tourChildTitle), findsOneWidget);
    expect(find.text(en.tourChildBody), findsOneWidget);
    expect(find.text(en.tourSkip), findsOneWidget);
    expect(find.text(en.tourNext), findsNothing);
    expect(find.bySemanticsLabel(en.tourPage(3, 3)), findsOneWidget);
    expect(settings.tourSeen, isFalse);
  });

  testWidgets('theTourSaysWhereToShareFrom', (tester) async {
    await pumpTour(tester);
    await next(tester);

    expect(find.byType(ShareSteps), findsOneWidget);
    for (final source in <String>['Gallery', 'Google Photos', 'WhatsApp']) {
      expect(find.textContaining(source), findsOneWidget, reason: source);
    }
  });

  testWidgets('theTourSaysThatTheVideoIsVertical', (tester) async {
    await pumpTour(tester);
    expect(find.textContaining('vertical video'), findsOneWidget);

    await next(tester);
    expect(find.textContaining('landscape'), findsOneWidget);
  });

  testWidgets('theShareStepsAreReadOutInTheTour', (tester) async {
    await pumpTour(tester);
    await next(tester);

    expect(find.bySemanticsLabel(RegExp(RegExp.escape(en.shareStepPickApp))), findsOneWidget);
  });

  testWidgets('lastPageSaysAddMyChildrenWithoutChildren', (tester) async {
    await pumpTour(tester);
    await next(tester);
    await next(tester);

    expect(find.text(en.tourAddMyChildren), findsOneWidget);
    expect(find.text(en.tourLetsGo), findsNothing);

    await tester.tap(find.text(en.tourAddMyChildren));
    await tester.pumpAndSettle();

    expect(settings.tourSeen, isTrue);
    expect(find.byType(ChildrenScreen), findsOneWidget);
    expect(find.byType(TourScreen, skipOffstage: false), findsNothing);
    // Home waits below the children screen and doesn't ask for a child on top of it.
    expect(find.byType(HomeScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('lastPageSaysLetsGoWithChildren', (tester) async {
    await pumpTour(tester, children: const <Child>[MIA]);
    await next(tester);
    await next(tester);

    expect(find.text(en.tourLetsGo), findsOneWidget);
    expect(find.text(en.tourAddMyChildren), findsNothing);

    await tester.tap(find.text(en.tourLetsGo));
    await tester.pumpAndSettle();

    expect(settings.tourSeen, isTrue);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(TourScreen, skipOffstage: false), findsNothing);
  });

  testWidgets('skippingMarksTheTourSeen', (tester) async {
    await pumpTour(tester, children: const <Child>[MIA]);

    await tester.tap(find.text(en.tourSkip));
    await tester.pumpAndSettle();

    expect(settings.tourSeen, isTrue);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(TourScreen, skipOffstage: false), findsNothing);
  });

  testWidgets('swipingTurnsThePages', (tester) async {
    await pumpTour(tester);

    await tester.fling(find.text(en.tourWelcomeTitle), const Offset(-400, 0), 1500);
    await tester.pumpAndSettle();

    expect(find.text(en.tourShareTitle), findsOneWidget);
  });
}
