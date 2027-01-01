import 'package:app/app/app_locale.dart';
import 'package:app/app/app_settings.dart';
import 'package:app/app/providers.dart';
import 'package:app/domain/date_label.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/main.dart';
import 'package:app/ui/home_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../ui/fakes.dart';

const Locale BRITISH = Locale('en', 'GB');
const Locale AUSTRIAN = Locale('de', 'AT');
const Locale FRENCH = Locale('fr', 'FR');

Future<void> pumpApp(WidgetTester tester) async {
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
}

void main() {
  setUpAll(initializeDateFormatting);

  test('keepsTheDeviceCountryForASupportedLanguage', () {
    expect(resolveAppLocale(<Locale>[BRITISH], AppLocalizations.supportedLocales), BRITISH);
  });

  test('takesTheFirstPreferredLocaleWithASupportedLanguage', () {
    expect(
      resolveAppLocale(<Locale>[FRENCH, AUSTRIAN], AppLocalizations.supportedLocales),
      AUSTRIAN,
    );
  });

  test('fallsBackToEnglishForUnsupportedLanguages', () {
    expect(
      resolveAppLocale(<Locale>[FRENCH], AppLocalizations.supportedLocales),
      const Locale('en'),
    );
    expect(resolveAppLocale(null, AppLocalizations.supportedLocales), const Locale('en'));
  });

  test('localeForSystemIsNull', () {
    expect(localeFor(LanguageChoice.system), isNull);
  });

  test('localeForDeIsGerman', () {
    expect(localeFor(LanguageChoice.de), const Locale('de'));
  });

  test('localeForEnIsEnglish', () {
    expect(localeFor(LanguageChoice.en), const Locale('en'));
  });

  testWidgets('languageOverrideSwitchesTheAppLocale', (tester) async {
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
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    expect(Localizations.localeOf(tester.element(find.byType(HomeScreen))).languageCode, 'en');

    await container.read(languageChoiceProvider.notifier).choose(LanguageChoice.de);
    await tester.pumpAndSettle();

    expect(Localizations.localeOf(tester.element(find.byType(HomeScreen))).languageCode, 'de');
  });

  testWidgets('anUnsupportedDeviceLanguageFallsBackToEnglishNotGerman', (tester) async {
    tester.platformDispatcher.localesTestValue = <Locale>[FRENCH];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpApp(tester);

    expect(Localizations.localeOf(tester.element(find.byType(HomeScreen))).languageCode, 'en');
  });

  testWidgets('anAustrianPhoneGetsGerman', (tester) async {
    tester.platformDispatcher.localesTestValue = <Locale>[AUSTRIAN];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpApp(tester);

    expect(Localizations.localeOf(tester.element(find.byType(HomeScreen))), AUSTRIAN);
  });

  testWidgets('theAppIsCalled1sDiaryInGermanToo', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWithValue(
            FakeAppSettings(language: LanguageChoice.de, hintsSeen: true),
          ),
          monthRepositoryProvider.overrideWithValue(FakeMonthRepository()),
          orphanCleanupProvider.overrideWith((ref) async {}),
          renderFilesProvider.overrideWithValue(FakeRenderFiles()),
        ],
        child: const KidsDiaryApp(),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(HomeScreen));
    expect(Localizations.localeOf(context).languageCode, 'de');
    expect(AppLocalizations.of(context).appTitle, 'Little Seconds');
  });

  testWidgets('aBritishPhoneGetsBritishDateLabels', (tester) async {
    tester.platformDispatcher.localesTestValue = <Locale>[BRITISH];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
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

    final locale = Localizations.localeOf(tester.element(find.byType(HomeScreen)));
    expect(locale, BRITISH);
    // The render screen formats the label and file name with this tag.
    expect(dateLabel(LocalDate(2026, 10, 3), locale.toLanguageTag()), 'Sat, 3 Oct 2026');
  });
}
