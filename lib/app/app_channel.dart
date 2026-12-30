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
}
