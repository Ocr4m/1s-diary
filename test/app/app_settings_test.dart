import 'package:app/app/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SharedPreferencesAppSettings> settings([Map<String, Object> initial = const {}]) async {
    SharedPreferences.setMockInitialValues(initial);
    return SharedPreferencesAppSettings(await SharedPreferences.getInstance());
  }

  test('languageDefaultsToSystem', () async {
    expect((await settings()).language, LanguageChoice.system);
  });

  test('languageIsRemembered', () async {
    final first = await settings();
    await first.setLanguage(LanguageChoice.de);

    final second = SharedPreferencesAppSettings(await SharedPreferences.getInstance());
    expect(second.language, LanguageChoice.de);
  });

  test('anUnknownStoredLanguageFallsBackToSystem', () async {
    expect((await settings({'language': 'klingon'})).language, LanguageChoice.system);
  });

  test('tourAndTipsAreRememberedAndResetTogether', () async {
    final store = await settings();
    await store.setTourSeen();
    await store.setTipSeen('calendar');
    expect(store.tourSeen, isTrue);
    expect(store.isTipSeen('calendar'), isTrue);
    expect(store.isTipSeen('other'), isFalse);

    await store.resetHints();

    expect(store.tourSeen, isFalse);
    expect(store.isTipSeen('calendar'), isFalse);
  });

  test('resettingHintsKeepsTheLanguage', () async {
    final store = await settings();
    await store.setLanguage(LanguageChoice.en);
    await store.setTipSeen('calendar');

    await store.resetHints();

    expect(store.language, LanguageChoice.en);
  });
}
