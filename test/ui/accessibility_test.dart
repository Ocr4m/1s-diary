import 'dart:ui' show SemanticsAction;

import 'package:app/app/app_settings.dart';
import 'package:app/app/providers.dart';
import 'package:app/app/theme.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/clip_preview.dart';
import 'package:app/ui/day_editor_screen.dart';
import 'package:app/ui/home_screen.dart';
import 'package:app/ui/month_calendar_screen.dart';
import 'package:app/ui/render_controls.dart';
import 'package:app/ui/render_screen.dart';
import 'package:app/ui/storage_screen.dart';
import 'package:app/ui/tip_bubble.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/fixtures.dart';
import 'fakes.dart';

/// The phone the parent uses, in logical pixels.
const Size PHONE = Size(412, 915);

/// The largest text size Android offers, doubled by the system's font setting.
const double LARGE_TEXT = 2.0;

const int MONTH_ID = 7;
const int CHILD_A = 1;
const int CHILD_B = 2;

/// A name no row can show in one line at [LARGE_TEXT].
const String LONG_NAME = 'Maximiliane-Charlotte von Hohenzollern-Sigmaringen';

/// A date inside November 2026: October is over, November still has days to come.
final DateTime november9 = DateTime(2026, 11, 9, 10);
final DateTime october20 = DateTime(2026, 10, 20, 10);

/// One way the parent's phone can be set up: text size, theme and language.
class Setup {
  const Setup(this.name, {this.scale = 1.0, this.dark = false, this.german = false});

  final String name;
  final double scale;
  final bool dark;
  final bool german;

  Locale get locale => Locale(german ? 'de' : 'en');
}

const List<Setup> SETUPS = <Setup>[
  Setup('largeFont', scale: LARGE_TEXT),
  Setup('largeFontGerman', scale: LARGE_TEXT, german: true),
  Setup('darkMode', dark: true),
  Setup('darkLargeFontGerman', scale: LARGE_TEXT, dark: true, german: true),
];

MonthSummary summary({
  int id = MONTH_ID,
  int childId = CHILD_A,
  int month = 10,
  MonthStatus status = MonthStatus.draft,
  int filled = 27,
  int bytes = 1288490189,
  ExportKind? exportKind,
}) {
  return MonthSummary(
    id: id,
    childId: childId,
    year: 2026,
    month: month,
    status: status,
    filledCount: filled,
    itemCount: filled,
    dayCount: DateUtils.getDaysInMonth(2026, month),
    storageBytes: bytes,
    exportCount: 0,
    lastExportAt: exportKind == null ? null : DateTime.utc(2026, 10, 30, 12),
    lastExportKind: exportKind,
  );
}

MonthPlan emptyMonth(int month) {
  return MonthPlan(
    year: 2026,
    month: month,
    items: const <String, MediaItem>{},
    captureDays: const <String, LocalDate>{},
    slots: const <LocalDate, DaySlot>{},
  );
}

/// Day 2 is a video, days 9 and 15 to 17 stay empty.
MonthPlan octoberPlan() {
  return build(<MediaItem>[
    ...fillerPhotos(<int>{2, 9, 15, 16, 17}),
    item('video-2', at(2), MediaKind.video),
  ]);
}

/// Day 2 holds a landscape video, which the portrait output crops at its sides.
MonthPlan wideVideoPlan() {
  return build(<MediaItem>[
    ...fillerPhotos(<int>{2}),
    item('wide', at(2), MediaKind.video, width: 1920, height: 1080),
  ]);
}

/// A parent who has seen every tip but the crop drag's, so its chip shows on the preview.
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

void main() {
  late FakeClipPlayers players;

  setUp(() {
    players = FakeClipPlayers();
  });

  /// Pumps [home] on a phone-sized screen in [setup] with the providers every screen needs.
  Future<void> pump(
    WidgetTester tester,
    Widget home,
    FakeMonthRepository repository,
    Setup setup, {
    DateTime? now,
    AppSettings? settings,
  }) async {
    tester.view.physicalSize = PHONE;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          clockProvider.overrideWithValue(() => now ?? november9),
          clipPlayerFactoryProvider.overrideWithValue(players.create),
          filmstripCacheProvider.overrideWithValue(FakeFilmstripCache()),
          renderServiceProvider.overrideWithValue(FakeRenderService()),
          renderFilesProvider.overrideWithValue(FakeRenderFiles()),
          monthExporterProvider.overrideWithValue(FakeMonthExporter()),
          appChannelProvider.overrideWithValue(FakeAppChannel()),
        ],
        settings: settings,
        theme: setup.dark ? buildDarkTheme() : buildLightTheme(),
        locale: setup.locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(setup.scale)),
          child: child!,
        ),
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// No overflow, every control big enough and named.
  Future<void> expectUsable(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  }

  FakeMonthRepository homeRepository() {
    return FakeMonthRepository(
      children: const <Child>[
        Child(id: CHILD_A, name: LONG_NAME),
        Child(id: CHILD_B, name: 'B'),
      ],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[
          summary(id: 1, month: 9, status: MonthStatus.exported, exportKind: ExportKind.share),
          summary(id: 2, month: 10),
          summary(id: 3, month: 11, filled: 7),
          summary(id: 8, month: 8, status: MonthStatus.done, bytes: 0),
        ],
        CHILD_B: <MonthSummary>[
          summary(id: 4, childId: CHILD_B, month: 9, status: MonthStatus.exported),
          summary(id: 7, childId: CHILD_B, month: 8, status: MonthStatus.done, bytes: 0),
          summary(id: 5, childId: CHILD_B, month: 10, status: MonthStatus.done, bytes: 0),
          summary(id: 6, childId: CHILD_B, month: 11, filled: 7),
        ],
      },
      plans: <int, MonthPlan>{for (var id = 1; id <= 8; id++) id: emptyMonth(10)},
    );
  }

  for (final setup in SETUPS) {
    group(setup.name, () {
      testWidgets('home', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester, const HomeScreen(), homeRepository(), setup);

        await expectUsable(tester);
        handle.dispose();
      });

      testWidgets('calendarMidMonth', (tester) async {
        final handle = tester.ensureSemantics();
        final repository = FakeMonthRepository(
          children: const <Child>[
            Child(id: CHILD_A, name: LONG_NAME),
            Child(id: CHILD_B, name: 'Maximilian-Alexander'),
          ],
          months: <int, List<MonthSummary>>{
            CHILD_A: <MonthSummary>[summary()],
          },
          plans: <int, MonthPlan>{MONTH_ID: octoberPlan()},
        );
        await pump(
          tester,
          const MonthCalendarScreen(monthId: MONTH_ID),
          repository,
          setup,
          now: october20,
        );

        expect(find.byType(SegmentedButton<int>), findsOneWidget);
        await expectUsable(tester);
        expect(find.bySemanticsLabel(LONG_NAME), findsWidgets);
        handle.dispose();
      });

      testWidgets('calendarOver', (tester) async {
        final handle = tester.ensureSemantics();
        final repository = FakeMonthRepository(
          children: const <Child>[Child(id: CHILD_A, name: 'Mia')],
          months: <int, List<MonthSummary>>{
            CHILD_A: <MonthSummary>[summary(status: MonthStatus.rendered)],
          },
          plans: <int, MonthPlan>{MONTH_ID: octoberPlan()},
        );
        await pump(tester, const MonthCalendarScreen(monthId: MONTH_ID), repository, setup);

        await expectUsable(tester);
        handle.dispose();
      });

      testWidgets('dayEditorWithCropPreview', (tester) async {
        final handle = tester.ensureSemantics();
        final repository = FakeMonthRepository(
          children: const <Child>[Child(id: CHILD_A, name: 'Mia')],
          months: <int, List<MonthSummary>>{
            CHILD_A: <MonthSummary>[summary()],
          },
          plans: <int, MonthPlan>{MONTH_ID: wideVideoPlan()},
        );
        final settings = await onlyTheCropHintUnseen();
        await pump(
          tester,
          DayEditorScreen(monthId: MONTH_ID, day: d(2)),
          repository,
          setup,
          settings: settings,
        );

        expect(find.byKey(CROP_DRAG_HINT_KEY), findsOneWidget);
        await expectUsable(tester);
        handle.dispose();
      });

      testWidgets('render', (tester) async {
        final handle = tester.ensureSemantics();
        final repository = FakeMonthRepository(
          children: const <Child>[Child(id: CHILD_A, name: 'Mia')],
          months: <int, List<MonthSummary>>{
            CHILD_A: <MonthSummary>[
              summary(status: MonthStatus.exported, exportKind: ExportKind.share),
            ],
          },
          plans: <int, MonthPlan>{MONTH_ID: octoberPlan()},
        );
        await pump(tester, const RenderScreen(monthId: MONTH_ID), repository, setup);

        await expectUsable(tester);
        handle.dispose();
      });

      testWidgets('storage', (tester) async {
        final handle = tester.ensureSemantics();
        // The shared month is first, so its Finish button is on screen next to the long name.
        final repository = FakeMonthRepository(
          children: const <Child>[Child(id: CHILD_A, name: LONG_NAME)],
          months: <int, List<MonthSummary>>{
            CHILD_A: <MonthSummary>[
              summary(id: 1, month: 10, status: MonthStatus.exported),
              summary(id: 2, month: 9),
            ],
          },
        );
        await pump(tester, const StorageScreen(), repository, setup);

        expect(find.byType(TextButton), findsWidgets);

        await expectUsable(tester);
        handle.dispose();
      });

      testWidgets('undoSnackBar', (tester) async {
        final handle = tester.ensureSemantics();
        final repository = FakeMonthRepository(
          children: const <Child>[Child(id: CHILD_A, name: 'Mia')],
          months: <int, List<MonthSummary>>{
            CHILD_A: <MonthSummary>[summary(id: 3, month: 11, filled: 0)],
          },
          plans: <int, MonthPlan>{3: emptyMonth(11)},
        );
        await pump(tester, const HomeScreen(), repository, setup);
        await tester.tap(
          find.byTooltip(
            AppLocalizations.of(tester.element(find.byType(HomeScreen))).homeMonthOptionsTooltip,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pumpAndSettle();

        final undo = AppLocalizations.of(tester.element(find.byType(Scaffold).first)).commonUndo;
        expect(find.byType(SnackBarAction), findsOneWidget);
        expect(find.bySemanticsLabel(undo), findsOneWidget);
        await expectUsable(tester);
        handle.dispose();
      });
    });
  }

  group('semantics', () {
    const english = Setup('semanticsEnglish');
    const german = Setup('semanticsGerman', german: true);

    testWidgets('homePillAndCountAreSpokenAsWords', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, const HomeScreen(), homeRepository(), english);

      // The card merges its children into one node, so the words are matched inside it.
      expect(find.bySemanticsLabel(RegExp('✓')), findsNothing);
      expect(find.bySemanticsLabel(RegExp(r'Shared\b')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('27/31')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('27 of 31 days filled')), findsWidgets);
      handle.dispose();
    });

    testWidgets('homePillAndCountAreSpokenAsWordsInGerman', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, const HomeScreen(), homeRepository(), german);

      expect(find.bySemanticsLabel(RegExp('✓')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Geteilt')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('27 von 31 Tagen gefüllt')), findsWidgets);
      handle.dispose();
    });

    testWidgets('childSwitchNamesEachChild', (tester) async {
      final handle = tester.ensureSemantics();
      final repository = FakeMonthRepository(
        children: const <Child>[
          Child(id: CHILD_A, name: 'Mia'),
          Child(id: CHILD_B, name: 'Noah'),
        ],
        months: <int, List<MonthSummary>>{
          CHILD_A: <MonthSummary>[summary()],
        },
        plans: <int, MonthPlan>{MONTH_ID: octoberPlan()},
      );
      await pump(tester, const MonthCalendarScreen(monthId: MONTH_ID), repository, english);

      final noah = tester.getSemantics(find.bySemanticsLabel('Noah')).getSemanticsData();
      expect(noah.label, 'Noah');
      expect(noah.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(noah.hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('dayBarNamesItsNeighbours', (tester) async {
      final handle = tester.ensureSemantics();
      final repository = FakeMonthRepository(
        children: const <Child>[Child(id: CHILD_A, name: 'Mia')],
        months: <int, List<MonthSummary>>{
          CHILD_A: <MonthSummary>[summary()],
        },
        plans: <int, MonthPlan>{MONTH_ID: octoberPlan()},
      );
      await pump(tester, DayEditorScreen(monthId: MONTH_ID, day: d(5)), repository, english);

      expect(find.bySemanticsLabel(RegExp(r'^.*Sun 4.*$')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp(r'^.*Tue 6.*$')), findsWidgets);
      // The label leaves out the month; the tooltip around the button names the whole day.
      expect(
        tester.getSemantics(find.byKey(DAY_BAR_PREVIOUS_KEY)).parent!.tooltip,
        'Previous day: Sun 4 Oct',
      );
      expect(
        tester.getSemantics(find.byKey(DAY_BAR_NEXT_KEY)).parent!.tooltip,
        'Next day: Tue 6 Oct',
      );
      expect(tester.getSemantics(find.byKey(DAY_BAR_NEXT_KEY)).flagsCollection.isButton, isTrue);
      handle.dispose();
    });

    testWidgets('cropPreviewIsASliderAndItsChipIsNotReadTwice', (tester) async {
      final handle = tester.ensureSemantics();
      final repository = FakeMonthRepository(
        children: const <Child>[Child(id: CHILD_A, name: 'Mia')],
        months: <int, List<MonthSummary>>{
          CHILD_A: <MonthSummary>[summary()],
        },
        plans: <int, MonthPlan>{MONTH_ID: wideVideoPlan()},
      );
      final settings = await onlyTheCropHintUnseen();
      await pump(
        tester,
        DayEditorScreen(monthId: MONTH_ID, day: d(2)),
        repository,
        english,
        settings: settings,
      );

      final preview = tester.getSemantics(
        find.descendant(
          of: find.byType(ClipPreview),
          matching: find.bySemanticsLabel(RegExp('Crop')),
        ),
      );
      expect(preview.flagsCollection.isSlider, isTrue);
      expect(preview.getSemanticsData().hasAction(SemanticsAction.increase), isTrue);
      expect(preview.getSemanticsData().hasAction(SemanticsAction.decrease), isTrue);
      expect(preview.hint, en.dayDragToFrame);
      expect(find.bySemanticsLabel(en.dayDragToFrame), findsNothing);
      handle.dispose();
    });

    testWidgets('renderControlsHaveLabels', (tester) async {
      final handle = tester.ensureSemantics();
      final repository = FakeMonthRepository(
        children: const <Child>[Child(id: CHILD_A, name: 'Mia')],
        months: <int, List<MonthSummary>>{
          CHILD_A: <MonthSummary>[
            summary(status: MonthStatus.exported, exportKind: ExportKind.share),
          ],
        },
        plans: <int, MonthPlan>{MONTH_ID: octoberPlan()},
      );
      await pump(tester, const RenderScreen(monthId: MONTH_ID), repository, english);

      expect(find.bySemanticsLabel(RegExp('Pause|Play')), findsOneWidget);
      // The icon button is named by its tooltip, which a screen reader speaks as its label.
      expect(tester.getSemantics(find.byKey(RENDER_MUTE_KEY)).tooltip, 'Mute');
      expect(find.semantics.byValue(en.renderScrub), findsOneWidget);
      handle.dispose();
    });
  });
}
