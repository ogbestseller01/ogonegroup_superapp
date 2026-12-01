// packages/nearby_fundi/lib/push/nearby_push_link.dart
//
// Holds ONE pending push route until NearbyFundi is ready, then continues
// the chain:  NearbyFundi -> (Fundi App) -> deep_link.
//
// Ready =
//   fundi_app target : NearbyFundi is past its splash (no NearbyFundi login needed,
//                      Fundi App has its own session)
//   customer target  : past splash/login screens AND a stored session exists

import 'package:flutter/material.dart';
import 'package:fundiapp_sdk/fundi_app_mini.dart';

import '../app_navigator.dart' show navigatorKey;
import '../services/fcm_service.dart';
import '../services/storage_service.dart';

class NearbyPushLink {
  NearbyPushLink._();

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
  ];

  static Map<String, dynamic>? _pending;
  static DateTime? _at;
  static String? _current; // name of the route currently on top
  static bool _busy = false;

  static void reset() {
    _pending = null;
    _at = null;
    _current = null;
    _busy = false;
  }

  /// Called for a fresh open AND when NearbyFundi is already open.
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

  static bool _isSplash(String? n) =>
      (n ?? '').toLowerCase().contains('splash');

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

    final current = _current;
    if (current == null || _isSplash(current)) return;

    final toFundiApp = (pending['sub_app']?.toString() ?? '') == 'fundi_app';
    if (!toFundiApp && _isGate(current)) return;

    _busy = true;
    Future<void>.delayed(const Duration(milliseconds: 350), () async {
      try {
        final data = _pending;
        if (data == null) return;

        // Customers need a NearbyFundi session; fundis log in inside Fundi App.
        if (!toFundiApp && !await _hasSession()) return; // keep pending

        final nav = navigatorKey.currentState;
        if (nav == null) return;

        _pending = null;
        _go(nav, data);
      } catch (e) {
        debugPrint('NearbyPushLink error: $e');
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

  static void _go(NavigatorState nav, Map<String, dynamic> data) {
    final sub = data['sub_app']?.toString() ?? '';

    if (sub == 'fundi_app') {
      if (FundiMiniApp.isOpen) {
        FundiMiniApp.dispatchPush(data);
      } else {
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => FundiMiniApp(initialPush: data),
          ),
        );
      }
      return;
    }

    FcmService.openFromPush(data);
  }
}

class NearbyPushObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      NearbyPushLink.trackRoute(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      NearbyPushLink.trackRoute(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      NearbyPushLink.trackRoute(previousRoute);
}