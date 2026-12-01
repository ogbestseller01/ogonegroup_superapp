// packages/nearby_fundi/packages/fundiapp/lib/push/fundi_push_link.dart
//
// Holds ONE pending push route until the fundi is past splash/login, then
// opens the target screen. If the fundi is not logged in yet, the link waits
// and is consumed right after login (first non-gate route).

import 'package:flutter/material.dart';

import '../app_navigator.dart' show navigatorKey;
import '../services/fcm_service.dart';
import '../services/storage_service.dart';

class FundiPushLink {
  FundiPushLink._();

  static const Duration _ttl = Duration(minutes: 10);

  static const List<String> _gateNames = [
    'splash',
    'login',
    'register',
    'otp',
    'verify',
    'forgot',
    'reset',
    'onboard',
    'welcome',
    'biometric',
    'pending',
  ];

  static Map<String, dynamic>? _pending;
  static DateTime? _at;
  static String? _current;
  static bool _busy = false;

  static void reset() {
    _pending = null;
    _at = null;
    _current = null;
    _busy = false;
  }

  /// Fresh open AND "Fundi App already open" both come through here.
  static void dispatch(Map<String, dynamic> data) {
    _pending = Map<String, dynamic>.from(data);
    _at = DateTime.now();
    tryConsume();
  }

  static void trackRoute(Route<dynamic>? route) {
    if (route is! PageRoute) return;
    _current = route.settings.name ?? '(unnamed)';
    tryConsume();
  }

  static bool _isGate(String? n) {
    final name = (n ?? '').toLowerCase();
    if (name.isEmpty || name == '/') return true;
    return _gateNames.any(name.contains);
  }

  static void tryConsume() {
    final pending = _pending;
    final at = _at;
    if (pending == null || at == null || _busy) return;

    if (DateTime.now().difference(at) > _ttl) {
      _pending = null;
      return;
    }

    if (_current == null || _isGate(_current)) return;

    _busy = true;
    Future<void>.delayed(const Duration(milliseconds: 350), () async {
      try {
        final data = _pending;
        if (data == null) return;

        if (!await _hasSession()) return; // keep pending until login

        if (navigatorKey.currentState == null) return;

        _pending = null;
        FcmService.openFromPush(data);
      } catch (e) {
        debugPrint('FundiPushLink error: $e');
      } finally {
        _busy = false;
      }
    });
  }

  static Future<bool> _hasSession() async {
    try {
      final token = await StorageService.getToken();
      return token != null && token.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}

class FundiPushObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      FundiPushLink.trackRoute(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      FundiPushLink.trackRoute(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      FundiPushLink.trackRoute(previousRoute);
}