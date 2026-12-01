// packages/nearby_fundi/lib/nearby_fundi_mini.dart
//
// Public entry point for embedding NearbyFundi inside a host app.
// Host should import ONLY this file.
//
// PUSH:
//  * Host (OG Plus) calls NearbyFundiMiniApp.useHostPush() once at boot.
//  * Host opens it with `initialPush` (raw FCM data) or, when already open,
//    calls NearbyFundiMiniApp.dispatchPush(data).

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:fundiapp_sdk/fundi_app_mini.dart';
import 'package:provider/provider.dart';

import 'app_navigator.dart' show navigatorKey;
import 'config/app_routes.dart';
import 'config/app_theme.dart';
import 'l10n/app_localizations.dart';
import 'nearby_fundi_providers.dart';
import 'nearby_fundi_routes.dart' show generateNearbyFundiRoute;
import 'providers/settings_provider.dart';
import 'providers/theme_provider.dart';
import 'push/nearby_push_link.dart';
import 'services/fcm_service.dart';

/// Host-facing widget.
///
/// ```dart
/// import 'package:nearbyfundi_sdk/nearby_fundi_mini.dart';
///
/// Navigator.of(context).push(
///   MaterialPageRoute(builder: (_) => const NearbyFundiMiniApp()),
/// );
/// ```
class NearbyFundiMiniApp extends StatefulWidget {
  const NearbyFundiMiniApp({super.key, this.initialRoute, this.initialPush});

  /// Defaults to splash. Pass a route to skip splash when already logged in.
  final String? initialRoute;

  /// Raw FCM data (target_user_id, mini_app, sub_app, deep_link, type, ...).
  /// Opened after splash/login: NearbyFundi -> Fundi App -> deep_link.
  final Map<String, dynamic>? initialPush;

  // ── PUSH: host API ──────────────────────────────────────

  static int _openCount = 0;

  /// True while a NearbyFundiMiniApp is mounted.
  static bool get isOpen => _openCount > 0;

  /// Call ONCE from the host at boot: the host owns FCM + local
  /// notifications, so NearbyFundi and Fundi App must not initialise them.
  static void useHostPush() {
    FcmService.hostManaged = true;
    FundiMiniApp.useHostPush();
  }

  /// Host tapped a push while NearbyFundi is already open.
  static void dispatchPush(Map<String, dynamic> data) =>
      NearbyPushLink.dispatch(data);

  /// Host received a push in foreground: refresh badges/lists (no banner).
  static void deliverForeground(Map<String, dynamic> data) {
    if (!isOpen) return;

    if ((data['sub_app']?.toString() ?? '') == 'fundi_app') {
      if (FundiMiniApp.isOpen) FundiMiniApp.deliverForeground(data);
      return;
    }
    FcmService.handleHostMessage(data);
  }

  @override
  State<NearbyFundiMiniApp> createState() => _NearbyFundiMiniAppState();
}

class _NearbyFundiMiniAppState extends State<NearbyFundiMiniApp> {
  final NearbyPushObserver _pushObserver = NearbyPushObserver();

  @override
  void initState() {
    super.initState();
    NearbyFundiMiniApp._openCount++;
    NearbyPushLink.reset();

    final push = widget.initialPush;
    if (push != null) {
      NearbyPushLink.dispatch(push);
    }
  }

  @override
  void dispose() {
    NearbyFundiMiniApp._openCount--;
    if (NearbyFundiMiniApp._openCount <= 0) {
      NearbyFundiMiniApp._openCount = 0;
      NearbyPushLink.reset();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: nearbyFundiProviders(),
      child: Consumer2<ThemeProvider, SettingsProvider>(
        builder: (context, themeProvider, settings, _) {
          return MaterialApp(
            onGenerateTitle: (ctx) => AppLocalizations.of(ctx)!.appTitle,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            locale: Locale(settings.locale),
            supportedLocales: const [Locale('en'), Locale('sw')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            navigatorKey: navigatorKey,
            navigatorObservers: [_pushObserver],
            initialRoute: widget.initialRoute ?? AppRoutes.splash,
            onGenerateRoute: generateNearbyFundiRoute,
          );
        },
      ),
    );
  }
}