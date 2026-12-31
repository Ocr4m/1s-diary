import 'package:app/app/app_channel.dart';
import 'package:app/app/app_settings.dart';

/// The long jobs that keep running while the parent uses other apps.
enum WorkKind { render, import }

/// The notification texts for one job, in the app's language: the native side has no
/// translations of its own.
class WorkNotice {
  const WorkNotice({
    required this.progressChannelName,
    required this.resultChannelName,
    required this.title,
    required this.progressText,
    required this.doneTitle,
    required this.doneText,
    required this.failedText,
  });

  /// The names Android's notification settings show for the two kinds of notification.
  final String progressChannelName;
  final String resultChannelName;

  /// What the job is about, e.g. the child and the month.
  final String title;
  final String progressText;
  final String doneTitle;
  final String doneText;
  final String failedText;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'progressChannelName': progressChannelName,
      'resultChannelName': resultChannelName,
      'title': title,
      'progressText': progressText,
      'doneTitle': doneTitle,
      'doneText': doneText,
      'failedText': failedText,
    };
  }
}

/// Asks once, at the first render or import, to show notifications: the job then shows its
/// progress and its end while the parent uses other apps. It runs whatever the answer.
Future<void> askForNotificationsOnce(AppSettings settings, AppChannel channel) async {
  if (settings.notificationPermissionAsked) {
    return;
  }
  await settings.setNotificationPermissionAsked();
  await channel.requestNotificationPermission();
}
