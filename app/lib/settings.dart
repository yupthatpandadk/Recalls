import 'package:shared_preferences/shared_preferences.dart';

/// Server address baked in at build time (GitHub variable SERVER_URL), can be changed in the app.
const String buildServerUrl = String.fromEnvironment('SERVER_URL', defaultValue: '');

class Settings {
  static const _kServer = 'server_url';
  static const _kNotifyOn = 'notify_on';
  static const _kNotifyCats = 'notify_categories';
  static const _kNotifyRegions = 'notify_regions';
  static const _kFeedRegions = 'feed_regions';
  static const _kLastCheck = 'last_check';

  final SharedPreferences prefs;
  Settings(this.prefs);

  static Future<Settings> load() async => Settings(await SharedPreferences.getInstance());

  String get serverUrl {
    final s = prefs.getString(_kServer) ?? buildServerUrl;
    return s.trim().replaceAll(RegExp(r'/+$'), '');
  }

  Future<void> setServerUrl(String v) => prefs.setString(_kServer, v.trim());

  bool get notificationsOn => prefs.getBool(_kNotifyOn) ?? false;
  Future<void> setNotificationsOn(bool v) => prefs.setBool(_kNotifyOn, v);

  Set<String> get notifyCategories => (prefs.getStringList(_kNotifyCats) ?? const []).toSet();
  Future<void> setNotifyCategories(Set<String> v) => prefs.setStringList(_kNotifyCats, v.toList());

  Set<String> get notifyRegions => (prefs.getStringList(_kNotifyRegions) ?? const ['DK', 'EU']).toSet();
  Future<void> setNotifyRegions(Set<String> v) => prefs.setStringList(_kNotifyRegions, v.toList());

  Set<String> get feedRegions => (prefs.getStringList(_kFeedRegions) ?? const ['DK', 'EU', 'US']).toSet();
  Future<void> setFeedRegions(Set<String> v) => prefs.setStringList(_kFeedRegions, v.toList());

  /// ISO time of the newest recall we have already notified about (server clock).
  String? get lastCheck => prefs.getString(_kLastCheck);
  Future<void> setLastCheck(String v) => prefs.setString(_kLastCheck, v);
}
