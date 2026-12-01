// lib/services/notification_hub.dart
//
// The ONLY owner of Firebase Messaging + local notifications in the app.
// Mini apps (NearbyFundi, Fundi App) never talk to FCM when embedded.
//
//   background / terminated -> OS draws the banner (notification payload)
//   foreground (Android)    -> local notification here
//   foreground (iOS)        -> OS banner (presentation options)
//   tap                     -> OG Plus -> NearbyFundi -> Fundi App -> deep_link

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:nearbyfundi_sdk/nearby_fundi_mini.dart';

import '../config/app_routes.dart';

class NotificationHub {
  NotificationHub._();

  static const String _channelId = 'fundi_channel';
  static const String _channelName = 'NearbyFundi Notifications';

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    _channelId,
    _channelName,
    description: 'Notifications from NearbyFundi',
    importance: Importance.max,
    showBadge: true,
    enableVibration: true,
    playSound: true,
  );

  static final FlutterLocalNotificationsPlugin _local =
  FlutterLocalNotificationsPlugin();

  static GlobalKey<NavigatorState>? _navKey;
  static bool _started = false;

  /// True once the first real screen (after splash) is on the host navigator.
  static bool _hostReady = false;

  /// A tap that arrived before the host was ready (cold start).
  static Map<String, dynamic>? _queued;

  /// Add to MaterialApp.navigatorObservers.
  static final NavigatorObserver observer = _HubObserver();

  // ============================================================
  // INIT
  // ============================================================

  static Future<void> init({
    required GlobalKey<NavigatorState> navigatorKey,
  }) async {
    if (_started) return;
    _started = true;
    _navKey = navigatorKey;

    final fcm = FirebaseMessaging.instance;

    try {
      await fcm.requestPermission(alert: true, badge: true, sound: true);
    } catch (e) {
      debugPrint('NotificationHub: permission error: $e');
    }

    await _local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: _onLocalTap,
    );

    final android = _local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(_channel);
    await android?.requestNotificationsPermission();

    // iOS shows the banner itself while the app is open.
    await fcm.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen(_onForeground);
    FirebaseMessaging.onMessageOpenedApp
        .listen((m) => _open(_clean(m.data)));

    // Cold start via tap on a system banner.
    final initial = await fcm.getInitialMessage();
    if (initial != null) {
      _open(_clean(initial.data));
    }

    debugPrint('NotificationHub: ready');
  }

  // ============================================================
  // FOREGROUND
  // ============================================================

  static void _onForeground(RemoteMessage m) {
    final data = _clean(m.data);

    // Let the mini apps refresh badges / lists (no banners from them).
    try {
      NearbyFundiMiniApp.deliverForeground(data);
    } catch (e) {
      debugPrint('NotificationHub: deliverForeground error: $e');
    }

    // Chat is silent by design.
    if ((data['type']?.toString() ?? '') == 'chat_message') return;

    // iOS: the OS already shows the banner.
    if (!Platform.isAndroid) return;

    final title = _valid(m.notification?.title ?? data['title']?.toString());
    final body = _valid(m.notification?.body ?? data['body']?.toString());
    if (title == null || body == null) {
      debugPrint('NotificationHub: foreground push skipped (invalid text)');
      return;
    }

    _local.show(
      DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: 'Notifications from NearbyFundi',
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          channelShowBadge: true,
          playSound: true,
          enableVibration: true,
        ),
      ),
      payload: jsonEncode(data),
    );
  }

  // ============================================================
  // TAP
  // ============================================================

  static void _onLocalTap(NotificationResponse r) {
    final payload = r.payload;
    if (payload == null || payload.isEmpty) return;
    try {
      _open(_clean(jsonDecode(payload) as Map));
    } catch (_) {}
  }

  static void _open(Map<String, dynamic> data) {
    // Only NearbyFundi pushes are routed; anything else just opens OG Plus.
    if ((data['mini_app']?.toString() ?? '') != 'nearby_fundi') return;

    if (!_hostReady) {
      _queued = data; // cold start: wait until splash is gone
      return;
    }
    _openNearbyFundi(data);
  }

  static void _openNearbyFundi(Map<String, dynamic> data) {
    final nav = _navKey?.currentState;
    if (nav == null) {
      _queued = data;
      return;
    }

    // Already inside NearbyFundi: don't stack a second copy, just deliver.
    if (NearbyFundiMiniApp.isOpen) {
      NearbyFundiMiniApp.dispatchPush(data);
      return;
    }

    nav.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/nearby-fundi'),
        builder: (_) => NearbyFundiMiniApp(initialPush: data),
      ),
    );
  }

  static void _onHostReady() {
    if (_hostReady) return;
    _hostReady = true;

    final queued = _queued;
    _queued = null;
    if (queued != null) {
      Future<void>.delayed(
        const Duration(milliseconds: 400),
            () => _openNearbyFundi(queued),
      );
    }
  }

  // ============================================================
  // HELPERS
  // ============================================================

  static Map<String, dynamic> _clean(Map raw) =>
      Map<String, dynamic>.from(raw);

  static String? _valid(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    if (double.tryParse(text) != null) return null;
    return text;
  }
}

/// Marks the host "ready" as soon as a page other than splash is shown.
class _HubObserver extends NavigatorObserver {
  void _check(Route<dynamic>? route) {
    if (route is PageRoute && route.settings.name != AppRoutes.splash) {
      NotificationHub._onHostReady();
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _check(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _check(newRoute);
}