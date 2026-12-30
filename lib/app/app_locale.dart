import 'package:app/app/app_settings.dart';
import 'package:flutter/widgets.dart';

/// The language everything else falls back to; not `supported.first`, which is German because the
/// generated list is alphabetical.
const Locale FALLBACK_LOCALE = Locale('en');

/// The first preferred device locale whose language the app supports, keeping its country:
/// `en-GB` stays `en-GB`, so dates, the week start and the render's date labels read the British
/// way rather than the American one. Other languages fall back to English.
Locale resolveAppLocale(List<Locale>? preferred, Iterable<Locale> supported) {
  for (final locale in preferred ?? const <Locale>[]) {
    if (supported.any((candidate) => candidate.languageCode == locale.languageCode)) {
      return Locale.fromSubtags(languageCode: locale.languageCode, countryCode: locale.countryCode);
    }
  }
  return FALLBACK_LOCALE;
}

/// The locale a language choice forces; null for `system`, which follows the device through
/// [resolveAppLocale].
Locale? localeFor(LanguageChoice choice) {
  return switch (choice) {
    LanguageChoice.system => null,
    LanguageChoice.de => const Locale('de'),
    LanguageChoice.en => const Locale('en'),
  };
}
