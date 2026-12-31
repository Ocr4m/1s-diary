import 'package:app/l10n/app_localizations.dart';

/// Where feedback from the app goes; also the contact address in the store and privacy policy.
const String FEEDBACK_EMAIL = '1sdiary.app@gmail.com';

/// The phone the app runs on, as Android reports it.
class DeviceDetails {
  const DeviceDetails({
    required this.manufacturer,
    required this.model,
    required this.androidRelease,
    required this.sdkInt,
  });

  final String manufacturer;
  final String model;

  /// The Android version the parent knows, such as `17`.
  final String androidRelease;

  /// The API level, such as `37`.
  final int sdkInt;
}

/// An email the parent's email app opens ready to send; nothing leaves the phone unless they
/// send it themselves.
class FeedbackEmail {
  const FeedbackEmail({required this.to, required this.subject, required this.body});

  final String to;
  final String subject;
  final String body;
}

/// `Google Pixel 10a`, but `OnePlus 12` where the model already starts with the manufacturer.
String deviceName(DeviceDetails device) {
  final model = device.model.trim();
  final manufacturer = device.manufacturer.trim();
  if (manufacturer.isEmpty || model.toLowerCase().startsWith(manufacturer.toLowerCase())) {
    return model;
  }
  return '$manufacturer $model';
}

/// The feedback email in the app's language: room to write at the top, then the app version and
/// the device, which help with problems. Details that aren't known are left out.
FeedbackEmail feedbackEmail(
  AppLocalizations l10n, {
  required String? version,
  required DeviceDetails? device,
}) {
  final details = <String>[
    if (version == null) l10n.appTitle else '${l10n.appTitle} $version',
    if (device != null) ...<String>[
      l10n.feedbackAndroidVersion(device.androidRelease, '${device.sdkInt}'),
      deviceName(device),
    ],
  ];
  return FeedbackEmail(
    to: FEEDBACK_EMAIL,
    subject: l10n.feedbackEmailSubject,
    body: l10n.feedbackEmailBody(details.join('\n')),
  );
}
