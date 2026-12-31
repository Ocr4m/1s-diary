import 'package:material_ui/material_ui.dart';

/// The one colour both themes grow from: a warm apricot that feels homely rather than techy.
const Color SEED_COLOR = Color(0xFFE8825A);

/// Layout follows an 8-dp grid; [SPACE_XS] is the half step for tightly grouped details.
const double GRID_STEP = 8;
const double SPACE_XS = GRID_STEP / 2;
const double SPACE_S = GRID_STEP;
const double SPACE_M = GRID_STEP * 2;
const double SPACE_L = GRID_STEP * 3;
const double SPACE_XL = GRID_STEP * 4;

/// Corner radii: small for tiles and thumbnails, large for cards and dialogs.
const double RADIUS_S = GRID_STEP;
const double RADIUS_L = GRID_STEP * 2.5;

/// Phones show content edge to edge; wider screens keep it at a readable width.
const double CONTENT_MAX_WIDTH = 480;

/// Lists and grids fade in this fast: noticeable, never in the way.
const Duration FADE_IN_DURATION = Duration(milliseconds: 250);

const double _BUTTON_MIN_HEIGHT = GRID_STEP * 6;
const double _BUTTON_MIN_WIDTH = GRID_STEP * 8;

ThemeData buildLightTheme() => _buildTheme(Brightness.light);

ThemeData buildDarkTheme() => _buildTheme(Brightness.dark);

/// Material 3 from [SEED_COLOR], with bolder headings and calmer, rounder surfaces.
ThemeData _buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: SEED_COLOR, brightness: brightness);
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  final text = base.textTheme;
  final textTheme = text.copyWith(
    headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
    headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
    titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
    titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
  );
  const buttonSize = Size(_BUTTON_MIN_WIDTH, _BUTTON_MIN_HEIGHT);
  final roundedLarge = RoundedRectangleBorder(borderRadius: BorderRadius.circular(RADIUS_L));
  return base.copyWith(
    textTheme: textTheme,
    // Opts Android into the back-swipe preview that shows the screen underneath.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: roundedLarge,
    ),
    dialogTheme: DialogThemeData(shape: roundedLarge),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: buttonSize),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: buttonSize),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
