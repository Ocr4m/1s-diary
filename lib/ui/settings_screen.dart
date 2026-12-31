import 'dart:async';

import 'package:app/app/app_settings.dart';
import 'package:app/app/feedback.dart';
import 'package:app/app/privacy.dart';
import 'package:app/app/providers.dart';
import 'package:app/app/routes.dart';
import 'package:app/app/theme.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/app_mark.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/storage_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

const double _ABOUT_MARK_SIZE = SPACE_XL * 2;
const double _LICENSE_MARK_SIZE = SPACE_XL + SPACE_M;

/// The installed build's name and version, read once from the platform.
final packageInfoProvider = FutureProvider<PackageInfo>(
  (ref) => PackageInfo.fromPlatform(),
  retry: noRetry,
);

/// `1.2.3 (45)`: the version the parent sees in the store, then the build number.
String versionLabel(PackageInfo info) => '${info.version} (${info.buildNumber})';

/// Children, language, the hints and what the app is: everything that isn't a month.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final children = ref.watch(childrenProvider).value;
    final language = ref.watch(languageChoiceProvider);
    final overviews = ref.watch(monthOverviewsProvider).value;
    final storage = overviews == null
        ? null
        : formatStorage(
            openStorageBytes(overviews),
            locale: Localizations.localeOf(context).toLanguageTag(),
          );
    return Scaffold(
      body: CustomScrollView(
        slivers: <Widget>[
          SliverAppBar.large(title: Text(l10n.settingsTitle)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: SPACE_S),
            sliver: SliverList(
              delegate: SliverChildListDelegate(<Widget>[
                ListTile(
                  leading: const Icon(Icons.people_outline),
                  title: Text(l10n.settingsChildren),
                  subtitle: children == null
                      ? null
                      : Text(
                          children.isEmpty
                              ? l10n.childrenEmptyTitle
                              : children.map((child) => child.name).join(', '),
                        ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).pushNamed(CHILDREN_ROUTE),
                ),
                ListTile(
                  leading: const Icon(Icons.language),
                  title: Text(l10n.settingsLanguage),
                  subtitle: Text(languageLabel(l10n, language)),
                  onTap: () => unawaited(_chooseLanguage(context, ref, language)),
                ),
                ListTile(
                  leading: const Icon(Icons.lightbulb_outline),
                  title: Text(l10n.settingsShowHintsAgain),
                  subtitle: Text(l10n.settingsShowHintsAgainSubtitle),
                  onTap: () => unawaited(_showHintsAgain(context, ref)),
                ),
                ListTile(
                  leading: const Icon(Icons.storage_outlined),
                  title: Text(l10n.settingsStorage),
                  subtitle: storage == null ? null : Text(storage),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).pushNamed(STORAGE_ROUTE),
                ),
                ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: Text(l10n.settingsFeedback),
                  subtitle: Text(l10n.settingsFeedbackSubtitle),
                  onTap: () => unawaited(_sendFeedback(context, ref)),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(l10n.settingsAbout),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => const AboutScreen())),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _chooseLanguage(BuildContext context, WidgetRef ref, LanguageChoice current) async {
    final chosen = await showDialog<LanguageChoice>(
      context: context,
      builder: (context) => _LanguageDialog(current: current),
    );
    if (chosen != null && chosen != current) {
      await ref.read(languageChoiceProvider.notifier).choose(chosen);
    }
  }

  /// Opens the email app with a feedback email; without one, shows the address to copy.
  Future<void> _sendFeedback(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final channel = ref.read(appChannelProvider);
    final info = await ref
        .read(packageInfoProvider.future)
        .then<PackageInfo?>((info) => info, onError: (Object _) => null);
    final email = feedbackEmail(
      l10n,
      version: info == null ? null : versionLabel(info),
      device: await channel.deviceDetails(),
    );
    if (await channel.sendEmail(email)) {
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.feedbackNoEmailApp(FEEDBACK_EMAIL)),
        action: SnackBarAction(
          label: l10n.feedbackCopyAddress,
          onPressed: () => unawaited(Clipboard.setData(const ClipboardData(text: FEEDBACK_EMAIL))),
        ),
      ),
    );
  }

  /// Clears the tour and every tip, then shows the tour right away: on the next start existing
  /// children would mark it seen again. The tips show on each screen's next visit.
  Future<void> _showHintsAgain(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    await ref.read(appSettingsProvider).resetHints();
    await navigator.pushNamed(TOUR_ROUTE);
  }
}

/// How a language choice reads in the list; the languages always in their own words.
String languageLabel(AppLocalizations l10n, LanguageChoice choice) {
  return switch (choice) {
    LanguageChoice.system => l10n.languageSystem,
    LanguageChoice.de => l10n.languageGerman,
    LanguageChoice.en => l10n.languageEnglish,
  };
}

/// Pops with the language picked, or nothing when dismissed.
class _LanguageDialog extends StatelessWidget {
  const _LanguageDialog({required this.current});

  final LanguageChoice current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.settingsLanguage),
      contentPadding: const EdgeInsets.symmetric(vertical: SPACE_M),
      content: RadioGroup<LanguageChoice>(
        groupValue: current,
        onChanged: (choice) => Navigator.of(context).pop(choice),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final choice in LanguageChoice.values)
              RadioListTile<LanguageChoice>(
                value: choice,
                title: Text(languageLabel(l10n, choice)),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonCancel)),
      ],
    );
  }
}

/// The app's name and version, the privacy policy and the open-source licenses.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key, this.privacyPolicyUrl = PRIVACY_POLICY_URL});

  /// Where the published policy lives; empty shows the policy's text in the app instead.
  final String privacyPolicyUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final info = ref.watch(packageInfoProvider).value;
    final version = info == null ? null : versionLabel(info);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsAbout)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: SPACE_L),
        children: <Widget>[
          const Center(child: AppMark(size: _ABOUT_MARK_SIZE)),
          const SizedBox(height: SPACE_M),
          Text(l10n.appTitle, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: SPACE_XS),
          Text(
            l10n.aboutTagline,
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          if (version != null) ...<Widget>[
            const SizedBox(height: SPACE_XS),
            Text(
              l10n.aboutVersion(version),
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: SPACE_L),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l10n.aboutPrivacyPolicy),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => unawaited(_openPrivacyPolicy(context, ref)),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: Text(l10n.aboutLicenses),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showLicensePage(
              context: context,
              applicationName: l10n.appTitle,
              applicationVersion: version,
              applicationIcon: const Padding(
                padding: EdgeInsets.all(SPACE_M),
                child: AppMark(size: _LICENSE_MARK_SIZE),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The published page in the browser when there is one, else the same text in the app.
  Future<void> _openPrivacyPolicy(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    if (privacyPolicyUrl.isNotEmpty &&
        await ref.read(appChannelProvider).openUrl(privacyPolicyUrl)) {
      return;
    }
    await navigator.push(MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen()));
  }
}

/// The privacy policy as text, for as long as it isn't published, or when no browser opens it.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodyLarge;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.privacyTitle)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: CONTENT_MAX_WIDTH),
          child: ListView(
            padding: const EdgeInsets.all(SPACE_L),
            children: <Widget>[
              for (final paragraph in privacyPolicyParagraphs(l10n)) ...<Widget>[
                Text(paragraph, style: style),
                const SizedBox(height: SPACE_M),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
