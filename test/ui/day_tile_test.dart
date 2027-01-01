import 'dart:io';
import 'dart:ui' as ui;

import 'package:app/l10n/app_localizations.dart';
import 'package:app/app/theme.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/month_progress.dart';
import 'package:app/ui/day_status_colors.dart';
import 'package:app/ui/day_tile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

const double TILE_SIZE = 56;
const int STILL_PIXELS = 8;

/// Real-time waits for a still to load or fail, each followed by a pump.
const int MAX_LOAD_ROUNDS = 100;
const Duration LOAD_WAIT = Duration(milliseconds: 10);

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('day_tile_test');
  });

  tearDown(() {
    root.deleteSync(recursive: true);
  });

  /// A small synthetic PNG standing in for a day's still.
  Future<String> writeStill(WidgetTester tester) async {
    final path = '${root.path}/still.png';
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.purple, BlendMode.src);
      final image = await recorder.endRecording().toImage(STILL_PIXELS, STILL_PIXELS);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(path).writeAsBytesSync(png!.buffer.asUint8List());
    });
    return path;
  }

  Future<void> pumpTile(
    WidgetTester tester, {
    DayStatus status = DayStatus.empty,
    DayPhase phase = DayPhase.filled,
    bool isToday = false,
    String? stillPath,
    double? cropX,
    bool isChecked = false,
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: theme ?? buildLightTheme(),
        home: Center(
          child: SizedBox.square(
            dimension: TILE_SIZE,
            child: DayTile(
              heroTag: 'tile',
              dayOfMonth: 4,
              status: status,
              phase: phase,
              isToday: isToday,
              spares: 1,
              stillPath: stillPath,
              cropX: cropX,
              isChecked: isChecked,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
  }

  /// The file is read and decoded outside the test's fake clock; each pump hands on what has
  /// arrived, until [loaded] shows.
  Future<void> waitFor(WidgetTester tester, Finder loaded) async {
    for (var round = 0; round < MAX_LOAD_ROUNDS && loaded.evaluate().isEmpty; round++) {
      await tester.runAsync(() => Future<void>.delayed(LOAD_WAIT));
      await tester.pump();
    }
  }

  testWidgets('aFramedStillShowsTheSideTheVideoKeeps', (tester) async {
    final stillPath = await writeStill(tester);
    await pumpTile(tester, status: DayStatus.video, stillPath: stillPath, cropX: 0);
    expect(tester.widget<Image>(find.byKey(DAY_STILL_KEY)).alignment, Alignment.centerLeft);

    await pumpTile(tester, status: DayStatus.video, stillPath: stillPath, cropX: 1);
    expect(tester.widget<Image>(find.byKey(DAY_STILL_KEY)).alignment, Alignment.centerRight);

    await pumpTile(tester, status: DayStatus.video, stillPath: stillPath);
    expect(tester.widget<Image>(find.byKey(DAY_STILL_KEY)).alignment, Alignment.center);
  });

  testWidgets('aFilledDayShowsItsStillUnderTheStatusLabel', (tester) async {
    final stillPath = await writeStill(tester);
    await pumpTile(tester, status: DayStatus.video, stillPath: stillPath);
    await waitFor(tester, find.byType(RawImage));

    final image = tester.widget<Image>(find.byKey(DAY_STILL_KEY));
    final resized = image.image as ResizeImage;
    expect((resized.imageProvider as FileImage).file.path, stillPath);
    // By height: a landscape still decoded by width would be stretched to fill the upright tile.
    expect(resized.width, isNull);
    expect(resized.height, TILE_DECODE_HEIGHT);
    expect(image.fit, BoxFit.cover);
    expect(find.byType(RawImage), findsOneWidget);
    expect(find.byKey(DAY_STILL_LABEL_KEY), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.byIcon(Icons.videocam), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);
  });

  testWidgets('aCheckedDayShowsATickAndSaysSo', (tester) async {
    await pumpTile(tester, status: DayStatus.video);
    expect(find.byKey(DAY_CHECKED_KEY), findsNothing);

    await pumpTile(tester, status: DayStatus.video, isChecked: true);
    expect(find.byKey(DAY_CHECKED_KEY), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('checked')), findsOneWidget);
  });

  testWidgets('aMissingStillShowsThePlainColouredTile', (tester) async {
    await pumpTile(tester, status: DayStatus.photo, stillPath: '${root.path}/gone.jpg');
    await waitFor(tester, find.byKey(DAY_STILL_FAILED_KEY));

    expect(find.byKey(DAY_STILL_FAILED_KEY), findsOneWidget);
    expect(find.byType(RawImage), findsNothing);
    expect(find.byKey(DAY_STILL_LABEL_KEY), findsNothing);
    expect(find.text('4'), findsOneWidget);
    expect(find.byIcon(Icons.photo), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);
  });

  testWidgets('aTileWithoutAStillShowsNoImage', (tester) async {
    await pumpTile(tester, phase: DayPhase.open);

    expect(find.byType(Image), findsNothing);
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('theStillKeepsTheSemanticsLabel', (tester) async {
    final stillPath = await writeStill(tester);
    await pumpTile(tester, status: DayStatus.borrowed, stillPath: stillPath);
    await waitFor(tester, find.byType(RawImage));

    expect(tester.getSemantics(find.byType(DayTile)).label, '4, borrowed, 1 spare');
  });

  testWidgets('theStillLabelIsADarkChipInEveryTheme', (tester) async {
    final stillPath = await writeStill(tester);
    for (final theme in <ThemeData>[buildLightTheme(), buildDarkTheme()]) {
      await pumpTile(tester, status: DayStatus.photo, stillPath: stillPath, theme: theme);
      await waitFor(tester, find.byType(RawImage));

      final chip = tester.widget<DecoratedBox>(
        find.descendant(of: find.byKey(DAY_STILL_LABEL_KEY), matching: find.byType(DecoratedBox)),
      );
      expect((chip.decoration as BoxDecoration).color, DayStatusColors.BADGE_FILL);
      final label = tester.widget<Text>(
        find.descendant(of: find.byKey(DAY_STILL_LABEL_KEY), matching: find.text('4')),
      );
      expect(label.style?.color, DayStatusColors.BADGE_TEXT);
    }
  });

  testWidgets('semanticsNameTheDayPhase', (tester) async {
    await pumpTile(tester, phase: DayPhase.open, isToday: true);
    expect(tester.getSemantics(find.byType(DayTile)).label, '4, open, 1 spare, today');

    await pumpTile(tester, phase: DayPhase.leftEmpty);
    expect(tester.getSemantics(find.byType(DayTile)).label, '4, left empty, 1 spare');

    await pumpTile(tester, phase: DayPhase.toCome);
    expect(tester.getSemantics(find.byType(DayTile)).label, '4, to come, 1 spare');
  });

  testWidgets('toComeTileHasNoDashedOutline', (tester) async {
    DashedBorderPainter? dashed() {
      final paints = find.descendant(of: find.byType(DayTile), matching: find.byType(CustomPaint));
      for (final paint in tester.widgetList<CustomPaint>(paints)) {
        if (paint.foregroundPainter is DashedBorderPainter) {
          return paint.foregroundPainter! as DashedBorderPainter;
        }
      }
      return null;
    }

    await pumpTile(tester, phase: DayPhase.toCome);
    expect(dashed(), isNull);
    expect(find.byIcon(Icons.add), findsNothing);

    await pumpTile(tester, phase: DayPhase.open);
    expect(dashed(), isNotNull);
    expect(find.byIcon(Icons.add), findsOneWidget);

    await pumpTile(tester, phase: DayPhase.leftEmpty);
    expect(dashed(), isNull);
    expect(find.text(DAY_LEFT_EMPTY_MARK), findsOneWidget);
  });

  testWidgets('onlyTodayHasARing', (tester) async {
    await pumpTile(tester, phase: DayPhase.open);
    expect(find.byKey(DAY_TODAY_RING_KEY), findsNothing);

    await pumpTile(tester, phase: DayPhase.open, isToday: true);
    expect(find.byKey(DAY_TODAY_RING_KEY), findsOneWidget);
  });
}
