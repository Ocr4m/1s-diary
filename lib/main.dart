import 'dart:async';

import 'package:app/app/app_locale.dart';
import 'package:app/app/app_settings.dart';
import 'package:app/app/providers.dart';
import 'package:app/app/routes.dart';
import 'package:app/app/theme.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/share_flow.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Dates are formatted in the app's locale with the device's country (e.g. en-GB), whose intl
  // data Material localizations don't load.
  await initializeDateFormatting();
  final documents = await getApplicationDocumentsDirectory();
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        appDocumentsDirectoryProvider.overrideWithValue(documents),
        appSettingsProvider.overrideWithValue(SharedPreferencesAppSettings(preferences)),
      ],
      child: const KidsDiaryApp(),
    ),
  );
}

class KidsDiaryApp extends ConsumerStatefulWidget {
  const KidsDiaryApp({super.key});

  @override
  ConsumerState<KidsDiaryApp> createState() => _KidsDiaryAppState();
}

class _KidsDiaryAppState extends ConsumerState<KidsDiaryApp> {
  StreamSubscription<void>? _arrivals;

  @override
  void initState() {
    super.initState();
    // A share that started the app is handled by the start screen, once home is on screen.
    _arrivals = ref.read(shareSourceProvider).arrivals.listen((_) => _handleShare());
  }

  @override
  void dispose() {
    unawaited(_arrivals?.cancel());
    super.dispose();
  }

  void _handleShare() {
    unawaited(handlePendingShare(ProviderScope.containerOf(context)));
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      navigatorKey: ref.watch(navigatorKeyProvider),
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ThemeMode.system,
      // A forced language wins; null leaves the device's locale to resolveAppLocale.
      locale: localeFor(ref.watch(languageChoiceProvider)),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: resolveAppLocale,
      initialRoute: START_ROUTE,
      onGenerateRoute: generateRoute,
    );
  }
}
