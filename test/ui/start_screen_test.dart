import 'dart:async';
import 'dart:io';

import 'package:app/app/providers.dart';
import 'package:app/app/routes.dart';
import 'package:app/app/theme.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/share/share_importer.dart';
import 'package:app/ui/home_screen.dart';
import 'package:app/ui/share_receive_screen.dart';
import 'package:app/ui/start_screen.dart';
import 'package:app/ui/tour_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  late FakeMonthRepository repository;
  late Completer<void> cleanup;
  late int cleanups;
  late FakeAppSettings settings;

  setUp(() {
    repository = FakeMonthRepository(children: const <Child>[Child(id: 1, name: 'Mia')]);
    cleanups = 0;
    settings = FakeAppSettings();
  });

  Future<void> startApp(WidgetTester tester, FakeShareSource source) async {
    // Created here: a completer made in setUp lives outside the test's fake-async zone.
    cleanup = Completer<void>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWithValue(settings),
          monthRepositoryProvider.overrideWithValue(repository),
          shareSourceProvider.overrideWithValue(source),
          shareImporterProvider.overrideWithValue(FakeShareImporter(const <ImportProgress>[])),
          mediaAnalyzerProvider.overrideWithValue(FakeMediaAnalyzer()),
          appChannelProvider.overrideWithValue(FakeAppChannel()),
          orphanCleanupProvider.overrideWith((ref) {
            cleanups++;
            return cleanup.future;
          }),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            navigatorKey: ref.watch(navigatorKeyProvider),
            theme: buildLightTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            initialRoute: START_ROUTE,
            onGenerateRoute: generateRoute,
          ),
        ),
      ),
    );
  }

  testWidgets('startScreenCleansUpThenGoesHome', (tester) async {
    await startApp(tester, FakeShareSource());
    await tester.pump();

    expect(find.byType(StartScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(cleanups, 1);

    cleanup.complete();
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(StartScreen), findsNothing);
    expect(find.byType(ShareReceiveScreen), findsNothing);
  });

  testWidgets('aFailedCleanupStillOpensHome', (tester) async {
    for (final Object failure in <Object>[
      const FileSystemException('disk full'),
      StateError('bug in the cleanup'),
    ]) {
      await startApp(tester, FakeShareSource());
      await tester.pump();

      cleanup.completeError(failure);
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget, reason: '$failure');
      expect(find.byType(StartScreen), findsNothing, reason: '$failure');
      // A fresh app for the next failure.
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('anUnexpectedErrorTakingTheShareIsLoggedAndHomeStays', (tester) async {
    await startApp(tester, _ThrowingShareSource());
    await tester.pump();

    final logged = await capturingDebugPrint(() async {
      cleanup.complete();
      await tester.pumpAndSettle();
    });

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(logged.join('\n'), contains('bug in takePending'));
  });

  testWidgets('shareThatStartedTheAppIsShownOnTopOfHomeAndStays', (tester) async {
    final source = FakeShareSource(pending: <Uri>[Uri.parse('content://media/1')]);
    await startApp(tester, source);
    await tester.pump();
    expect(find.byType(ShareReceiveScreen), findsNothing);

    cleanup.complete();
    await tester.pumpAndSettle();

    expect(find.byType(ShareReceiveScreen), findsOneWidget);
    expect(find.byType(HomeScreen, skipOffstage: false), findsOneWidget);
    // Nothing navigates away from the receive screen later.
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(ShareReceiveScreen), findsOneWidget);
    expect(source.pending, isEmpty);
  });

  testWidgets('firstStartShowsTheTourThenHome', (tester) async {
    repository = FakeMonthRepository();
    await startApp(tester, FakeShareSource());
    cleanup.complete();
    await tester.pumpAndSettle();

    expect(find.byType(TourScreen), findsOneWidget);
    expect(find.byType(HomeScreen, skipOffstage: false), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.text(en.tourSkip));
    await tester.pumpAndSettle();

    expect(settings.tourSeen, isTrue);
    expect(find.byType(TourScreen, skipOffstage: false), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    // Without children, home asks for the first one once the tour is gone.
    expect(find.text(en.childrenAdd), findsOneWidget);
  });

  testWidgets('existingChildrenSkipTheTour', (tester) async {
    await startApp(tester, FakeShareSource());
    cleanup.complete();
    await tester.pumpAndSettle();

    expect(find.byType(TourScreen, skipOffstage: false), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(settings.tourSeen, isTrue);
  });

  testWidgets('seenTourIsNotShownAgain', (tester) async {
    repository = FakeMonthRepository();
    await settings.setTourSeen();
    await startApp(tester, FakeShareSource());
    cleanup.complete();
    await tester.pumpAndSettle();

    expect(find.byType(TourScreen, skipOffstage: false), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('aShareThatStartsAFreshInstallWaitsForTheTour', (tester) async {
    repository = FakeMonthRepository();
    final source = FakeShareSource(pending: <Uri>[Uri.parse('content://media/1')]);
    await startApp(tester, source);
    cleanup.complete();
    await tester.pumpAndSettle();

    expect(find.byType(TourScreen), findsOneWidget);
    expect(find.byType(ShareReceiveScreen, skipOffstage: false), findsNothing);
    expect(source.pending, isNotEmpty);

    await tester.tap(find.text(en.tourSkip));
    await tester.pumpAndSettle();

    expect(find.byType(ShareReceiveScreen), findsOneWidget);
    expect(find.byType(HomeScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(TourScreen, skipOffstage: false), findsNothing);
    expect(source.pending, isEmpty);
    // The receive screen asks for the first child itself; home's question must not cover it.
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('childrenThatCannotBeLoadedLeaveTheTourForTheNextStart', (tester) async {
    repository = FakeMonthRepository()..childrenFailure = const FileSystemException('disk');
    await startApp(tester, FakeShareSource());
    await capturingDebugPrint(() async {
      cleanup.complete();
      await tester.pumpAndSettle();
    });

    expect(find.byType(TourScreen, skipOffstage: false), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(settings.tourSeen, isFalse);
  });
}

/// Fails in a way the share flow doesn't expect, like a bug.
class _ThrowingShareSource extends FakeShareSource {
  @override
  Future<List<Uri>> takePending() async => throw StateError('bug in takePending');
}
