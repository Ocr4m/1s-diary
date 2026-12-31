import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/filmstrip_window.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const double STRIP_WIDTH = 400;
const int CLIP_DURATION_MS = 4000;

void main() {
  late List<int> changes;
  late List<Object?> haptics;

  setUp(() {
    changes = <int>[];
    haptics = <Object?>[];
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
  });

  Future<void> pumpStrip(
    WidgetTester tester, {
    int startMs = 0,
    List<double> scores = const <double>[],
    bool editable = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: STRIP_WIDTH,
              child: FilmstripWindow(
                durationMs: CLIP_DURATION_MS,
                startMs: startMs,
                scores: scores,
                framePaths: const <String>[],
                onChanged: editable ? changes.add : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('draggingAQuarterOfTheStripMovesTheStartByAQuarterOfTheClip', (tester) async {
    await pumpStrip(tester);

    await tester.drag(find.byType(FilmstripWindow), const Offset(STRIP_WIDTH / 4, 0));
    await tester.pumpAndSettle();

    expect(changes, <int>[1000]);
  });

  testWidgets('draggingPastTheEndStopsAtTheLastFullSecond', (tester) async {
    await pumpStrip(tester);

    await tester.drag(find.byType(FilmstripWindow), const Offset(STRIP_WIDTH * 2, 0));
    await tester.pumpAndSettle();

    expect(changes, <int>[3000]);
  });

  testWidgets('draggingBeforeTheStartStopsAtZero', (tester) async {
    await pumpStrip(tester, startMs: 1000);

    await tester.drag(find.byType(FilmstripWindow), const Offset(-STRIP_WIDTH, 0));
    await tester.pumpAndSettle();

    expect(changes, <int>[0]);
  });

  testWidgets('dragPositionsSnapTo50Ms', (tester) async {
    await pumpStrip(tester);

    // 13 px of 400 px is 130 ms, which snaps to 150 ms.
    await tester.drag(find.byType(FilmstripWindow), const Offset(13, 0));
    await tester.pumpAndSettle();

    expect(changes, <int>[150]);
  });

  testWidgets('withoutOnChangedTheWindowCannotBeDragged', (tester) async {
    await pumpStrip(tester, editable: false);

    await tester.drag(find.byType(FilmstripWindow), const Offset(STRIP_WIDTH / 4, 0));
    await tester.pumpAndSettle();

    expect(changes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('silentAndMissingScoresDrawAFlatBar', (tester) async {
    await pumpStrip(tester, scores: List<double>.filled(16, 0));
    expect(tester.takeException(), isNull);

    await pumpStrip(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(ACTIVITY_BAR_KEY), findsOneWidget);
  });

  testWidgets('snappingToANewSecondClicksOncePerSecond', (tester) async {
    await pumpStrip(tester);
    final gesture = await tester.startGesture(tester.getCenter(find.byType(FilmstripWindow)));

    // 100 px of 400 px is one second; 15 steps of 10 px cross only the first second mark.
    for (var step = 0; step < 15; step++) {
      await gesture.moveBy(const Offset(10, 0));
    }
    expect(haptics, <Object?>['HapticFeedbackType.selectionClick']);

    for (var step = 0; step < 10; step++) {
      await gesture.moveBy(const Offset(10, 0));
    }
    expect(haptics, hasLength(2));
    await gesture.up();
  });
}
