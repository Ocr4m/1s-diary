import 'package:app/app/app_locale.dart';
import 'package:app/app/app_settings.dart';
import 'package:app/app/providers.dart';
import 'package:app/app/theme.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/children_screen.dart';
import 'package:app/ui/settings_screen.dart';
import 'package:app/ui/tour_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'fakes.dart';

const String POLICY_URL = 'https://example.org/1s-diary/privacy';

/// The largest font size any [Text] with [text] is drawn in; the expanded title is the big one.
double largestTitleSize(WidgetTester tester, String text) {
  return find
      .text(text)
      .evaluate()
      .map((element) => DefaultTextStyle.of(element).style.fontSize ?? 0)
      .reduce((a, b) => a > b ? a : b);
}

MonthSummary storageSummary(
  int id,
  int childId,
  int month,
  int bytes, {
  MonthStatus status = MonthStatus.draft,
}) {
  return MonthSummary(
    id: id,
    childId: childId,
    year: 2026,
    month: month,
    status: status,
    filledCount: 3,
    itemCount: 3,
    dayCount: 30,
    storageBytes: bytes,
    exportCount: 0,
    filledDays: const <int>{},
  );
}

void main() {
  late FakeAppSettings settings;
  late FakeAppChannel appChannel;
  late FakeMonthRepository repository;

  setUp(() {
    settings = FakeAppSettings(hintsSeen: true);
    appChannel = FakeAppChannel();
    repository = FakeMonthRepository(
      children: const <Child>[
        Child(id: 1, name: 'Mia'),
        Child(id: 2, name: 'Leo'),
      ],
    );
    PackageInfo.setMockInitialValues(
      appName: 'Little Seconds',
      packageName: 'dev.kidsdiary.app',
      version: '1.2.3',
      buildNumber: '45',
      buildSignature: '',
    );
  });

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          appChannelProvider.overrideWithValue(appChannel),
        ],
        settings: settings,
        home: screen,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('settingsTitleIsLargeWhenExpanded', (tester) async {
    await pumpScreen(tester, const SettingsScreen());

    final theme = Theme.of(tester.element(find.byType(SettingsScreen)));
    expect(largestTitleSize(tester, en.settingsTitle), theme.textTheme.headlineMedium!.fontSize);
  });

  testWidgets('settingsListsChildrenLanguageHintsAbout', (tester) async {
    await pumpScreen(tester, const SettingsScreen());

    expect(find.text(en.settingsTitle), findsWidgets);
    expect(find.text(en.settingsChildren), findsOneWidget);
    expect(find.text('Mia, Leo'), findsOneWidget);
    expect(find.text(en.settingsLanguage), findsOneWidget);
    expect(find.text(en.languageSystem), findsOneWidget);
    expect(find.text(en.settingsShowHintsAgain), findsOneWidget);
    expect(find.text(en.settingsAbout), findsOneWidget);

    await tapText(tester, en.settingsChildren);
    expect(find.byType(ChildrenScreen), findsOneWidget);
  });

  testWidgets('choosingDeutschSwitchesTheApp', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWithValue(settings),
          monthRepositoryProvider.overrideWithValue(repository),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: buildLightTheme(),
            locale: localeFor(ref.watch(languageChoiceProvider)),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tapText(tester, en.settingsLanguage);
    expect(find.text(en.languageGerman), findsOneWidget);
    expect(find.text(en.languageEnglish), findsOneWidget);
    await tapText(tester, en.languageGerman);

    final de = lookupAppLocalizations(const Locale('de'));
    expect(settings.language, LanguageChoice.de);
    expect(find.text(de.settingsTitle), findsWidgets);
    expect(find.text(en.settingsTitle), findsNothing);
    expect(find.text(de.languageGerman), findsOneWidget);

    await tapText(tester, de.settingsLanguage);
    await tapText(tester, de.languageSystem);
    expect(settings.language, LanguageChoice.system);
    expect(find.text(en.settingsTitle), findsWidgets);
  });

  testWidgets('showHintsAgainResetsTourAndTips', (tester) async {
    await pumpScreen(tester, const SettingsScreen());

    await tapText(tester, en.settingsShowHintsAgain);

    expect(settings.resetHintsCalls, 1);
    expect(settings.isTipSeen('calendarV2'), isFalse);
    // The tour shows right away: on the next start, existing children would skip it.
    expect(find.byType(TourScreen), findsOneWidget);

    await tapText(tester, en.tourSkip);

    expect(settings.tourSeen, isTrue);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(settings.isTipSeen('calendarV2'), isFalse);
  });

  testWidgets('sendFeedbackOpensTheEmailAppWithTheDetails', (tester) async {
    await pumpScreen(tester, const SettingsScreen());

    await tapText(tester, en.settingsFeedback);

    expect(appChannel.sentEmails, hasLength(1));
    final email = appChannel.sentEmails.single;
    expect(email.to, '1sdiary.app@gmail.com');
    expect(email.subject, en.feedbackEmailSubject);
    expect(email.body, contains('Little Seconds 1.2.3 (45)'));
    expect(email.body, contains('Android 17 (API 37)'));
    expect(email.body, contains('Google Pixel 10a'));
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('withoutAnEmailAppTheAddressCanBeCopied', (tester) async {
    appChannel = FakeAppChannel(emailAppInstalled: false);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
      call,
    ) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpScreen(tester, const SettingsScreen());

    await tapText(tester, en.settingsFeedback);

    expect(find.text(en.feedbackNoEmailApp('1sdiary.app@gmail.com')), findsOneWidget);
    await tapText(tester, en.feedbackCopyAddress);
    expect(copied, '1sdiary.app@gmail.com');
  });

  testWidgets('aboutShowsVersionAndOpensLicenses', (tester) async {
    await pumpScreen(tester, const SettingsScreen());

    await tapText(tester, en.settingsAbout);

    expect(find.byType(AboutScreen), findsOneWidget);
    expect(find.text('Little Seconds'), findsWidgets);
    expect(find.text(en.aboutVersion('1.2.3 (45)')), findsOneWidget);

    await tapText(tester, en.aboutLicenses);

    expect(find.byType(LicensePage), findsOneWidget);
    expect(find.text('Little Seconds'), findsWidgets);
    expect(find.text('1.2.3 (45)'), findsOneWidget);
  });

  testWidgets('privacyShowsTheTextWhenNoUrlIsSet', (tester) async {
    await pumpScreen(tester, const AboutScreen(privacyPolicyUrl: ''));

    await tapText(tester, en.aboutPrivacyPolicy);

    expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
    for (final paragraph in <String>[
      en.privacyStaysOnPhone,
      en.privacyNothingCollected,
      en.privacyNoInternet,
      en.privacyUninstall,
    ]) {
      expect(find.text(paragraph), findsOneWidget, reason: paragraph);
    }
    expect(appChannel.openedUrls, isEmpty);
  });

  testWidgets('privacyOpensThePublishedPolicyWhenAUrlIsSet', (tester) async {
    await pumpScreen(tester, const AboutScreen(privacyPolicyUrl: POLICY_URL));

    await tapText(tester, en.aboutPrivacyPolicy);

    expect(appChannel.openedUrls, <String>[POLICY_URL]);
    expect(find.byType(PrivacyPolicyScreen), findsNothing);
  });

  testWidgets('privacyFallsBackToTheTextWithoutABrowser', (tester) async {
    appChannel = FakeAppChannel(browserInstalled: false);
    await pumpScreen(tester, const AboutScreen(privacyPolicyUrl: POLICY_URL));

    await tapText(tester, en.aboutPrivacyPolicy);

    expect(appChannel.openedUrls, <String>[POLICY_URL]);
    expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
  });

  testWidgets('thePrivacyPolicyReadsInGerman', (tester) async {
    await tester.pumpWidget(
      testApp(
        overrides: [appChannelProvider.overrideWithValue(appChannel)],
        settings: settings,
        locale: const Locale('de'),
        home: const PrivacyPolicyScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final de = lookupAppLocalizations(const Locale('de'));
    expect(find.text(de.privacyTitle), findsOneWidget);
    expect(find.text(de.privacyNoInternet), findsOneWidget);
  });

  testWidgets('settingsShowsTheTotal', (tester) async {
    repository = FakeMonthRepository(
      children: const <Child>[
        Child(id: 1, name: 'Mia'),
        Child(id: 2, name: 'Leo'),
      ],
      months: <int, List<MonthSummary>>{
        1: <MonthSummary>[
          storageSummary(1, 1, 10, 300 * BYTES_PER_MB),
          storageSummary(2, 1, 9, 0, status: MonthStatus.done),
        ],
        2: <MonthSummary>[storageSummary(3, 2, 10, 200 * BYTES_PER_MB)],
      },
    );
    await pumpScreen(tester, const SettingsScreen());

    expect(find.text(en.settingsStorage), findsOneWidget);
    expect(find.text('500.0 MB'), findsOneWidget);
  });
}
