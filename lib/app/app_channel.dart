import 'package:app/app/background_work.dart';
import 'package:app/app/feedback.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The app's own platform channel, answered by `MainActivity`.
const String APP_CHANNEL = 'kidsdiary/app';

/// Owner names for [AppChannel.setKeepScreenOn]: the native side keeps one hold per owner, so one
/// screen letting go can't drop the hold another screen still needs.
const String SCREEN_OWNER_RENDER_PREVIEW = 'render-preview';
const String SCREEN_OWNER_SHARE_RECEIVE = 'share-receive';

/// Window settings that only the native side can change; an interface so widget tests don't hit
/// platform channels.
abstract class AppChannel {
  /// Keeps the screen from locking while [on] for [owner]; it stays on while any owner holds it.
  /// Best effort.
  Future<void> setKeepScreenOn(bool on, {required String owner});

  /// Brings Google Photos to the front; false when it isn't installed or can't be started.
  Future<bool> openGooglePhotos();

  /// Opens an https [url] in the phone's browser; false when the URL isn't https or no app can
  /// open it. The app itself has no internet access.
  Future<bool> openUrl(String url);

  /// Opens the parent's email app with [email] filled in, ready to send; false when no email app
  /// is installed. The app itself sends nothing.
  Future<bool> sendEmail(FeedbackEmail email);

  /// The phone's maker, model and Android version, or null when they can't be read.
  Future<DeviceDetails?> deviceDetails();

  /// Asks Android 13 and later to let the app show notifications; true when it may. Older
  /// versions allow them without asking.
  Future<bool> requestNotificationPermission();

  /// Keeps the app going while [kind] runs and the parent uses other apps, showing [notice]'s
  /// texts in a notification. Never fails: the job runs either way.
  Future<void> startBackgroundWork(WorkKind kind, WorkNotice notice);

  /// The running job's progress, 0..1.
  Future<void> reportBackgroundProgress(double progress);

  /// Ends the job; when the app is out of sight, a notification says how it went.
  Future<void> finishBackgroundWork({required bool succeeded});
}

/// Asks `MainActivity` to change window settings and to start other apps.
class MethodChannelAppChannel implements AppChannel {
  const MethodChannelAppChannel();

  static const MethodChannel _channel = MethodChannel(APP_CHANNEL);

  @override
  Future<void> setKeepScreenOn(bool on, {required String owner}) async {
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', <String, Object?>{
        'on': on,
        'owner': owner,
      });
    } on PlatformException catch (error) {
      debugPrint('Setting keep-screen-on failed: ${error.message}');
    } on MissingPluginException catch (error) {
      debugPrint('Keep-screen-on is not available: ${error.message}');
    }
  }

  @override
  Future<bool> openGooglePhotos() async {
    try {
      return await _channel.invokeMethod<bool>('openGooglePhotos') ?? false;
    } on PlatformException catch (error) {
      debugPrint('Opening Google Photos failed: ${error.message}');
      return false;
    } on MissingPluginException catch (error) {
      debugPrint('Opening Google Photos is not available: ${error.message}');
      return false;
    }
  }

  @override
  Future<bool> openUrl(String url) async {
    try {
      return await _channel.invokeMethod<bool>('openUrl', <String, Object?>{'url': url}) ?? false;
    } on PlatformException catch (error) {
      debugPrint('Opening a link failed: ${error.message}');
      return false;
    } on MissingPluginException catch (error) {
      debugPrint('Opening a link is not available: ${error.message}');
      return false;
    }
  }

  @override
  Future<bool> sendEmail(FeedbackEmail email) async {
    try {
      return await _channel.invokeMethod<bool>('sendEmail', <String, Object?>{
            'to': email.to,
            'subject': email.subject,
            'body': email.body,
          }) ??
          false;
    } on PlatformException catch (error) {
      debugPrint('Opening the email app failed: ${error.message}');
      return false;
    } on MissingPluginException catch (error) {
      debugPrint('Opening the email app is not available: ${error.message}');
      return false;
    }
  }

  @override
  Future<DeviceDetails?> deviceDetails() async {
    try {
      final details = await _channel.invokeMapMethod<String, Object?>('deviceDetails');
      if (details == null) {
        return null;
      }
      return DeviceDetails(
        manufacturer: details['manufacturer'] as String? ?? '',
        model: details['model'] as String? ?? '',
        androidRelease: details['release'] as String? ?? '',
        sdkInt: details['sdk'] as int? ?? 0,
      );
    } on PlatformException catch (error) {
      debugPrint('Reading the device details failed: ${error.message}');
      return null;
    } on MissingPluginException catch (error) {
      debugPrint('The device details are not available: ${error.message}');
      return null;
    }
  }

  @override
  Future<bool> requestNotificationPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestNotificationPermission') ?? false;
    } on PlatformException catch (error) {
      debugPrint('Asking to show notifications failed: ${error.message}');
      return false;
    } on MissingPluginException catch (error) {
      debugPrint('Asking to show notifications is not available: ${error.message}');
      return false;
    }
  }

  @override
  Future<void> startBackgroundWork(WorkKind kind, WorkNotice notice) {
    return _sendBackgroundWork('startBackgroundWork', <String, Object?>{
      'kind': kind.name,
      'notice': notice.toMap(),
    });
  }

  @override
  Future<void> reportBackgroundProgress(double progress) {
    return _sendBackgroundWork('reportBackgroundProgress', <String, Object?>{'progress': progress});
  }

  @override
  Future<void> finishBackgroundWork({required bool succeeded}) {
    return _sendBackgroundWork('finishBackgroundWork', <String, Object?>{'succeeded': succeeded});
  }

  // Only a convenience around the job: a failure here must never fail the job itself.
  Future<void> _sendBackgroundWork(String method, Map<String, Object?> arguments) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on PlatformException catch (error) {
      debugPrint('$method failed: ${error.message}');
    } on MissingPluginException catch (error) {
      debugPrint('$method is not available: ${error.message}');
    }
  }
}
