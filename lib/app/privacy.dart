import 'package:app/l10n/app_localizations.dart';

/// Where the published privacy policy (docs/privacy/index.html) lives, served by GitHub Pages
/// from the repo's docs folder. Empty would make the About page show the policy's text instead.
const String PRIVACY_POLICY_URL = 'https://ocr4m.github.io/1s-diary/privacy/';

/// The in-app privacy policy, one paragraph per entry, in the app's language. It says the same
/// as the published page.
List<String> privacyPolicyParagraphs(AppLocalizations l10n) {
  return <String>[
    l10n.privacyStaysOnPhone,
    l10n.privacyNothingCollected,
    l10n.privacyNoInternet,
    l10n.privacyUninstall,
  ];
}
