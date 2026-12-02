import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted "allow notifications" switch. Default = enabled.
class NotificationPrefs {
  NotificationPrefs._();

  static const String _key = 'fundi_notifications_enabled';
  static bool _loaded = false;

  /// Live value. Listen to this to react when the user flips the switch.
  static final ValueNotifier<bool> notifier = ValueNotifier<bool>(true);

  /// Synchronous read (valid after [load] has run once).
  static bool get enabled => notifier.value;

  static Future<void> load() async {
    if (_loaded) return;
    try {
      final p = await SharedPreferences.getInstance();
      notifier.value = p.getBool(_key) ?? true;
    } catch (e) {
      debugPrint('❌ NotificationPrefs.load error: $e');
    }
    _loaded = true;
  }

  static Future<void> save(bool value) async {
    notifier.value = value;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_key, value);
    } catch (e) {
      debugPrint('❌ NotificationPrefs.save error: $e');
    }
  }
}