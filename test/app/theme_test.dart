import 'package:app/app/providers.dart';
import 'package:app/app/theme.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/main.dart';
import 'package:app/ui/day_status_colors.dart';
import 'package:app/ui/home_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/fakes.dart';

/// WCAG's minimum for large text and graphical objects: the bold tile numbers and outlines.
const double MIN_CONTRAST = 3;

/// WCAG contrast ratio of two opaque colours, 1 to 21.
double contrastRatio(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter = firstLuminance > secondLuminance ? firstLuminance : secondLuminance;
  final darker = firstLuminance > secondLuminance ? secondLuminance : firstLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  Future<ThemeData> themeOfApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWithValue(FakeAppSettings(hintsSeen: true)),
          monthRepositoryProvider.overrideWithValue(FakeMonthRepository()),
          orphanCleanupProvider.overrideWith((ref) async {}),
          renderFilesProvider.overrideWithValue(FakeRenderFiles()),
        ],
        child: const KidsDiaryApp(),
      ),
    );
    await tester.pumpAndSettle();
    return Theme.of(tester.element(find.byType(HomeScreen)));
  }

  test('androidUsesPredictiveBackTransitions', () {
    for (final theme in <ThemeData>[buildLightTheme(), buildDarkTheme()]) {
      expect(
        theme.pageTransitionsTheme.builders[TargetPlatform.android],
        isA<PredictiveBackPageTransitionsBuilder>(),
      );
    }
  });

  testWidgets('followsSystemDarkMode', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    final theme = await themeOfApp(tester);

    expect(theme.brightness, Brightness.dark);
    expect(theme.colorScheme.primary, buildDarkTheme().colorScheme.primary);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.system);
  });

  testWidgets('followsSystemLightMode', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    final theme = await themeOfApp(tester);

    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, buildLightTheme().colorScheme.primary);
  });

  test('bothThemesUseMaterial3FromOneSeed', () {
    final light = buildLightTheme();
    final dark = buildDarkTheme();

    expect(light.useMaterial3, isTrue);
    expect(dark.useMaterial3, isTrue);
    expect(light.colorScheme, ColorScheme.fromSeed(seedColor: SEED_COLOR));
    expect(
      dark.colorScheme,
      ColorScheme.fromSeed(seedColor: SEED_COLOR, brightness: Brightness.dark),
    );
  });

  test('dayStatusColoursHaveContrast', () {
    for (final theme in <ThemeData>[buildLightTheme(), buildDarkTheme()]) {
      final brightness = theme.brightness;
      final surface = theme.colorScheme.surface;
      for (final status in DayStatus.values) {
        final colors = DayStatusColors.of(status, brightness);
        if (colors == null) {
          // Empty tiles show the theme's text on the surface, framed by a dashed outline.
          expect(
            contrastRatio(theme.colorScheme.onSurface, surface),
            greaterThanOrEqualTo(MIN_CONTRAST),
            reason: '$status text on $brightness',
          );
          expect(
            contrastRatio(DayStatusColors.emptyBorder(brightness), surface),
            greaterThanOrEqualTo(MIN_CONTRAST),
            reason: '$status outline on $brightness',
          );
        } else {
          expect(
            contrastRatio(colors.onFill, colors.fill),
            greaterThanOrEqualTo(MIN_CONTRAST),
            reason: '$status text on $brightness',
          );
        }
      }
    }
  });

  test('spacingFollowsTheEightDpGrid', () {
    for (final space in <double>[SPACE_S, SPACE_M, SPACE_L, SPACE_XL]) {
      expect(space % GRID_STEP, 0, reason: '$space');
    }
    expect(SPACE_XS, GRID_STEP / 2);
  });
}
