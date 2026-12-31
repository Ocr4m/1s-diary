import 'package:shared_preferences/shared_preferences.dart';

/// Which language the app uses: the device's, or one the parent picked.
enum LanguageChoice { system, de, en }

/// Small on-device preferences: the language and which first-use hints were shown.
abstract class AppSettings {
  LanguageChoice get language;

  Future<void> setLanguage(LanguageChoice choice);

  bool get tourSeen;

  Future<void> setTourSeen();

  bool isTipSeen(String tipId);

  Future<void> setTipSeen(String tipId);

  /// Shows the tour and every tip again.
  Future<void> resetHints();

  /// Whether the app already asked to show notifications; it asks once, at the first render.
  bool get notificationPermissionAsked;

  Future<void> setNotificationPermissionAsked();
}

/// Keeps the settings in [SharedPreferences], read synchronously after one async load.
class SharedPreferencesAppSettings implements AppSettings {
  SharedPreferencesAppSettings(this._preferences);

  static const String _LANGUAGE_KEY = 'language';
  static const String _TOUR_SEEN_KEY = 'tourSeen';
  static const String _TIP_SEEN_PREFIX = 'tipSeen.';
  static const String _NOTIFICATION_PERMISSION_ASKED_KEY = 'notificationPermissionAsked';

  final SharedPreferences _preferences;

  @override
  LanguageChoice get language {
    final stored = _preferences.getString(_LANGUAGE_KEY);
    // An unknown stored name (from a newer or broken install) falls back to the device language.
    return LanguageChoice.values.where((choice) => choice.name == stored).firstOrNull ??
        LanguageChoice.system;
  }

  @override
  Future<void> setLanguage(LanguageChoice choice) async {
    await _preferences.setString(_LANGUAGE_KEY, choice.name);
  }

  @override
  bool get tourSeen => _preferences.getBool(_TOUR_SEEN_KEY) ?? false;

  @override
  Future<void> setTourSeen() async {
    await _preferences.setBool(_TOUR_SEEN_KEY, true);
  }

  @override
  bool isTipSeen(String tipId) => _preferences.getBool('$_TIP_SEEN_PREFIX$tipId') ?? false;

  @override
  Future<void> setTipSeen(String tipId) async {
    await _preferences.setBool('$_TIP_SEEN_PREFIX$tipId', true);
  }

  @override
  bool get notificationPermissionAsked =>
      _preferences.getBool(_NOTIFICATION_PERMISSION_ASKED_KEY) ?? false;

  @override
  Future<void> setNotificationPermissionAsked() async {
    await _preferences.setBool(_NOTIFICATION_PERMISSION_ASKED_KEY, true);
  }

  @override
  Future<void> resetHints() async {
    await _preferences.remove(_TOUR_SEEN_KEY);
    for (final key in _preferences.getKeys().where((key) => key.startsWith(_TIP_SEEN_PREFIX))) {
      await _preferences.remove(key);
    }
  }
}
