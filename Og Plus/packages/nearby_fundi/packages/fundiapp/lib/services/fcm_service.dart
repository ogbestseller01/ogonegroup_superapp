import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../app_navigator.dart';
import '../config/app_routes.dart';
import 'api_service.dart';
import 'fcm_event_bus.dart';
import 'notification_prefs.dart';

class FcmService {
  static final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _notifications =
  FlutterLocalNotificationsPlugin();

  static const String _channelId = 'fundi_channel';
  static const String _channelName = 'NearbyFundi Notifications';

  static GlobalKey<NavigatorState> get navKey => navigatorKey;

  static StreamSubscription<RemoteMessage>? _onMessageSub;
  static StreamSubscription<RemoteMessage>? _onOpenedSub;
  static bool _listenersAttached = false;

  // ============================================================
  // PUSH: HOST MODE
  // ============================================================

  /// When true (embedded in NearbyFundi inside OG Plus) the HOST owns
  /// Firebase Messaging and local notifications: init() does nothing, and
  /// pushes arrive via handleHostMessage() / openFromPush().
  static bool hostManaged = false;

  /// Current "allow notifications" choice. The HOST should check this
  /// before showing its own banner.
  static bool get notificationsEnabled => NotificationPrefs.enabled;

  /// Call once early (main() and FundiMiniApp.initState) so the saved
  /// choice is known before any push arrives.
  static Future<void> loadPrefs() => NotificationPrefs.load();

  @pragma('vm:entry-point')
  static Future<void> onBackgroundMessage(RemoteMessage message) async {
    debugPrint('📩 Background message: ${message.messageId}');
  }

  static Future<void> init() async {
    // Always load the saved choice, even in host mode.
    await NotificationPrefs.load();

    if (hostManaged) {
      debugPrint('ℹ️ FCM owned by host app — FundiApp init skipped');
      return;
    }

    try {
      // Local notification plugin + channel (always set up, so turning
      // notifications back ON later works without a restart).
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const initSettings = InitializationSettings(android: android, iOS: ios);

      await _notifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _handleNotificationTapFromLocal,
      );

      const channel = AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Notifications from NearbyFundi',
        importance: Importance.max,
        showBadge: true,
        enableVibration: true,
        playSound: true,
      );

      await _notifications
          .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);

      _attachListeners();

      if (!NotificationPrefs.enabled) {
        // User switched notifications off earlier: keep everything quiet.
        await _applyDisabledState();
        debugPrint('🔕 FCM init: notifications are disabled by the user');
        return;
      }

      final settings = await _fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        debugPrint('❌ FCM permission denied');
        return;
      }

      await _fcm.setAutoInitEnabled(true);
      await _fcm.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      final initialMessage = await _fcm.getInitialMessage();
      if (initialMessage != null) {
        _handleNotificationTapFromRemote(initialMessage);
      }

      debugPrint('✅ FCM initialized');
    } catch (e) {
      debugPrint('❌ FCM init error: $e');
    }
  }

  static void _attachListeners() {
    if (_listenersAttached) return;
    _listenersAttached = true;
    _onMessageSub = FirebaseMessaging.onMessage.listen(
      _showForegroundNotification,
    );
    _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen(
      _handleNotificationTapFromRemote,
    );
  }

  /// Optional: call if you ever need to tear listeners down.
  static Future<void> disposeListeners() async {
    await _onMessageSub?.cancel();
    await _onOpenedSub?.cancel();
    _onMessageSub = null;
    _onOpenedSub = null;
    _listenersAttached = false;
  }

  // ============================================================
  // ALLOW NOTIFICATIONS TOGGLE
  // ============================================================

  /// Turns push notifications on/off for this device.
  ///
  /// Returns the value that is actually in effect:
  ///  * enabling can return `false` if the OS permission was denied;
  ///  * disabling always returns `false` (= now off).
  ///
  /// OFF  → saves the choice, stops foreground banners, deletes the FCM
  ///        token (so the system stops showing background pushes too) and
  ///        disables auto-init so the token is not recreated on restart.
  /// ON   → asks OS permission, saves the choice, re-enables auto-init,
  ///        fetches a fresh token and sends it to the backend.
  static Future<bool> setEnabled(bool value) async {
    await NotificationPrefs.load();

    if (!value) {
      await NotificationPrefs.save(false);
      if (!hostManaged) {
        await _applyDisabledState();
      }
      debugPrint('🔕 Notifications disabled');
      return false;
    }

    // ── Enable ──
    if (hostManaged) {
      // The host owns permission and token. We only flip our flag.
      await NotificationPrefs.save(true);
      return true;
    }

    try {
      final settings = await _fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final granted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;

      if (!granted) {
        // OS-level block: keep it OFF and let the UI tell the user.
        await NotificationPrefs.save(false);
        debugPrint('❌ Notification permission denied by the OS');
        return false;
      }

      await NotificationPrefs.save(true);
      await _fcm.setAutoInitEnabled(true);
      await _fcm.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Fresh token → backend, so the server can push to this device again.
      final token = await _fcm.getToken();
      if (token != null && token.isNotEmpty) {
        await ApiService().updateFcmDeviceToken(token);
      }
      debugPrint('🔔 Notifications enabled');
      return true;
    } catch (e) {
      debugPrint('❌ setEnabled(true) error: $e');
      await NotificationPrefs.save(false);
      return false;
    }
  }

  static Future<void> _applyDisabledState() async {
    try {
      await _fcm.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: false,
        sound: false,
      );
      await _fcm.setAutoInitEnabled(false);
      await _fcm.deleteToken();
      await _notifications.cancelAll();
    } catch (e) {
      debugPrint('❌ _applyDisabledState error: $e');
    }
  }

  // ============================================================
  // SANITIZATION
  // ============================================================

  /// Returns the trimmed text if it's non-empty and not a bare number.
  /// Returns null otherwise — no placeholder fallback.
  static String? _sanitize(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    if (double.tryParse(text) != null) return null;
    return text;
  }

  // ============================================================
  // FOREGROUND HANDLER
  // ============================================================

  static void _showForegroundNotification(RemoteMessage message) {
    try {
      final type = message.data['type']?.toString() ?? 'general';

      // Chat: no tray banner ever, but screens still refresh live.
      if (type == 'chat_message') {
        debugPrint('💬 Chat push received in foreground — silent');
        FcmEventBus.instance.emit({
          'title': message.notification?.title ?? message.data['title'] ?? '',
          'body': message.notification?.body ?? message.data['body'] ?? '',
          'type': type,
          'data': message.data,
          'received_at': DateTime.now().toIso8601String(),
        });
        return;
      }

      final title = _sanitize(
        message.notification?.title ?? message.data['title']?.toString(),
      );
      final body = _sanitize(
        message.notification?.body ?? message.data['body']?.toString(),
      );

      if (title == null || body == null) {
        debugPrint(
          '⚠️ Foreground push skipped — invalid title/body '
              '(title: "${message.notification?.title}", '
              'body: "${message.notification?.body}", '
              'data.title: "${message.data['title']}", '
              'data.body: "${message.data['body']}")',
        );
        return;
      }

      // Tray banner only when the user allows notifications.
      if (NotificationPrefs.enabled) {
        debugPrint('🔔 Foreground push — title: "$title", body: "$body"');

        const android = AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: 'Notifications from NearbyFundi',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          channelShowBadge: true,
          showWhen: true,
          playSound: true,
          enableVibration: true,
        );

        const platform = NotificationDetails(android: android);

        _notifications.show(
          DateTime.now().millisecondsSinceEpoch ~/ 1000,
          title,
          body,
          platform,
          payload: message.data.isNotEmpty ? json.encode(message.data) : null,
        );
      } else {
        debugPrint('🔕 Foreground banner suppressed (notifications off)');
      }

      // In-app bell/badge refresh still works either way.
      FcmEventBus.instance.emit({
        'title': title,
        'body': body,
        'type': type,
        'data': message.data,
        'received_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('❌ Show foreground notification error: $e');
    }
  }

  // ============================================================
  // TAP HANDLERS
  // ============================================================

  static void _handleNotificationTapFromLocal(NotificationResponse response) {
    if (response.payload == null) return;
    try {
      final data = Map<String, dynamic>.from(
        json.decode(response.payload!) as Map<String, dynamic>,
      );
      _navigateBasedOnType(data);
    } catch (_) {
      _navigateToHome();
    }
  }

  static void _handleNotificationTapFromRemote(RemoteMessage message) {
    try {
      _navigateBasedOnType(message.data);
    } catch (_) {
      _navigateToHome();
    }
  }

  static void _navigateBasedOnType(Map<String, dynamic> data) {
    final type = data['type']?.toString() ?? '';
    final conversationId = data['conversation_id'];

    switch (type) {
      case 'chat_message':
        if (conversationId != null) {
          navigatorKey.currentState?.pushNamed(
            AppRoutes.chat,
            arguments: {
              'conversationId': int.tryParse(conversationId.toString()) ?? 0,
            },
          );
        } else {
          _navigateToHome();
        }
        break;
      case 'new_request':
      case 'request_accepted':
      case 'request_rejected':
      case 'request_in_progress':
      case 'request_completed':
      case 'request_on_the_way':
      case 'request_arrived':
      case 'request_cancelled':
        navigatorKey.currentState?.pushNamed(AppRoutes.requests);
        break;
      case 'post_comment':
      case 'post_like':
      case 'new_post':
        navigatorKey.currentState?.pushNamed(AppRoutes.blog);
        break;
      case 'profile_update':
        navigatorKey.currentState?.pushNamed(AppRoutes.profile);
        break;
      default:
        navigatorKey.currentState?.pushNamed(AppRoutes.notifications);
    }
  }

  static void _navigateToHome() {
    navigatorKey.currentState?.pushNamedAndRemoveUntil(
      AppRoutes.home,
          (_) => false,
    );
  }

  // ============================================================
  // PUSH: HOST ENTRY POINTS
  // ============================================================

  /// Host received a push in foreground: let screens refresh (no banner,
  /// the host already shows it). The host should skip its own banner when
  /// [notificationsEnabled] is false.
  static void handleHostMessage(Map<String, dynamic> data) {
    try {
      final type = data['type']?.toString() ?? 'general';

      FcmEventBus.instance.emit({
        'title': data['title']?.toString() ?? '',
        'body': data['body']?.toString() ?? '',
        'type': type,
        'data': data,
        'received_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('❌ handleHostMessage error: $e');
    }
  }

  /// Final step of the nested deep link (OG Plus -> NearbyFundi -> Fundi App).
  static void openFromPush(Map<String, dynamic> data) {
    try {
      _navigateBasedOnType(data);
    } catch (e) {
      debugPrint('❌ openFromPush error: $e');
      _navigateToHome();
    }
  }

  /// Returns null while notifications are off, so login / register calls
  /// never send a token to the server for a device that opted out.
  static Future<String?> getToken() async {
    try {
      await NotificationPrefs.load();
      if (!NotificationPrefs.enabled) return null;
      return await _fcm.getToken();
    } catch (e) {
      debugPrint('❌ FCM getToken error: $e');
      return null;
    }
  }
}