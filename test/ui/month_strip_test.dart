import 'package:app/domain/month_progress.dart';
import 'package:app/ui/month_strip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

List<StripCell> cellsUpTo(int last, {DayPhase phase = DayPhase.open}) {
  return <StripCell>[
    for (var day = 1; day <= last; day++) StripCell(day: day, stillPath: null, phase: phase),
  ];
}

Future<void> pumpStrip(WidgetTester tester, List<StripCell>? cells, {double width = 200}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: SizedBox(
          width: width,
          child: MonthStrip(cells: cells),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('stripOpensAtTheNewestDaysAndScrollsBackToTheFirst', (tester) async {
    await pumpStrip(tester, cellsUpTo(31));
    final strip = tester.getRect(find.byType(MonthStrip));
    bool shown(int day) {
      final cell = tester.getRect(find.byKey(stripCellKey(day)));
      return cell.left >= strip.left && cell.right <= strip.right;
    }

    expect(shown(31), isTrue);
    expect(shown(1), isFalse);

    await tester.drag(find.byType(MonthStrip), const Offset(2000, 0));
    await tester.pumpAndSettle();
    expect(shown(1), isTrue);
    expect(shown(31), isFalse);
  });

  testWidgets('eachCellNamesItsDay', (tester) async {
    await pumpStrip(tester, cellsUpTo(3));

    for (final day in <int>[1, 2, 3]) {
      expect(
        find.descendant(of: find.byKey(stripCellKey(day)), matching: find.text('$day')),
        findsOneWidget,
      );
    }
  });

  testWidgets('aLoadingStripTakesTheSameHeight', (tester) async {
    await pumpStrip(tester, cellsUpTo(3));
    final loaded = tester.getSize(find.byType(MonthStrip)).height;

    await pumpStrip(tester, null);
    expect(tester.getSize(find.byType(MonthStrip)).height, loaded);
    expect(find.byKey(stripCellKey(1)), findsNothing);
  });

  testWidgets('aShortMonthSoFarShowsEveryDay', (tester) async {
    await pumpStrip(tester, cellsUpTo(3));

    expect(find.byKey(stripCellKey(1)), findsOneWidget);
    expect(find.byKey(stripCellKey(3)), findsOneWidget);
  });

  testWidgets('aStillIsSharpAndFramedLikeTheVideo', (tester) async {
    await pumpStrip(tester, const <StripCell>[
      StripCell(day: 1, stillPath: '/missing/1.jpg', phase: DayPhase.filled, cropX: 1),
    ]);

    final image = tester.widget<Image>(find.byType(Image));
    final resized = image.image as ResizeImage;
    expect(resized.width, isNull);
    expect(resized.height, STRIP_DECODE_HEIGHT);
    expect(image.alignment, Alignment.centerRight);
  });

  testWidgets('everyPhaseDrawsWithoutAStillFile', (tester) async {
    final cells = <StripCell>[
      const StripCell(day: 1, stillPath: null, phase: DayPhase.filled),
      const StripCell(day: 2, stillPath: '/missing/2.jpg', phase: DayPhase.filled),
      const StripCell(day: 3, stillPath: null, phase: DayPhase.open),
      const StripCell(day: 4, stillPath: null, phase: DayPhase.leftEmpty),
    ];
    await pumpStrip(tester, cells);
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('openAndEmptyDaysKeepTheCellSize', (tester) async {
    final cells = <StripCell>[
      const StripCell(day: 1, stillPath: null, phase: DayPhase.open),
      const StripCell(day: 2, stillPath: null, phase: DayPhase.leftEmpty),
    ];
    await pumpStrip(tester, cells);

    final open = find.descendant(
      of: find.byKey(stripCellKey(1)),
      matching: find.byWidgetPredicate((widget) => widget is CustomPaint && widget.painter != null),
    );
    expect(tester.getSize(open), const Size(STRIP_CELL_WIDTH, STRIP_CELL_HEIGHT));
    final empty = find.descendant(
      of: find.byKey(stripCellKey(2)),
      matching: find.byType(DecoratedBox),
    );
    expect(tester.getSize(empty), const Size(STRIP_CELL_WIDTH, STRIP_CELL_HEIGHT));
  });

  testWidgets('eachStripOpensAtItsNewestDayWhateverAnotherWasScrolledTo', (tester) async {
    Widget strips({required bool second}) {
      return MaterialApp(
        home: Column(
          children: <Widget>[
            SizedBox(
              width: 200,
              child: MonthStrip(key: const Key('a'), cells: cellsUpTo(31)),
            ),
            if (second)
              SizedBox(
                width: 200,
                child: MonthStrip(key: const Key('b'), cells: cellsUpTo(30)),
              ),
          ],
        ),
      );
    }

    await tester.pumpWidget(strips(second: false));
    await tester.drag(find.byKey(const Key('a')), const Offset(2000, 0));
    await tester.pumpAndSettle();
    await tester.pumpWidget(strips(second: true));

    final strip = tester.getRect(find.byKey(const Key('b')));
    final newest = tester.getRect(
      find.descendant(of: find.byKey(const Key('b')), matching: find.byKey(stripCellKey(30))),
    );
    expect(newest.right, lessThanOrEqualTo(strip.right));
    expect(newest.left, greaterThanOrEqualTo(strip.left));
  });

  testWidgets('aNarrowCardStillDrawsTheStrip', (tester) async {
    await pumpStrip(tester, cellsUpTo(5), width: 10);

    expect(tester.takeException(), isNull);
  });
}
