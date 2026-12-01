// Public entry point for embedding FundiApp inside NearbyFundi (or any host).
// Hosts import ONLY this file.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'app_navigator.dart' show navigatorKey; // fundiapp's OWN key
import 'config/app_routes.dart';
import 'config/app_theme.dart';
import 'fundi_routes.dart' show generateFundiRoute;
import 'l10n/app_localizations.dart';
import 'main.dart';
import 'providers/settings_provider.dart';
import 'providers/theme_provider.dart';
import 'push/fundi_push_link.dart'; // PUSH
import 'services/fcm_service.dart'; // PUSH

class FundiMiniApp extends StatefulWidget {
  const FundiMiniApp({super.key, this.initialRoute, this.initialPush});

  /// Public constant so NearbyFundi never imports fundiapp's AppRoutes.
  static const String loginRoute = AppRoutes.login;

  /// Defaults to splash. Pass [loginRoute] to open the login screen directly.
  final String? initialRoute;

  /// Raw FCM data from the host push. Opened after the fundi is logged in:
  /// Fundi App -> deep_link.
  final Map<String, dynamic>? initialPush;

  // ── PUSH: host API ──────────────────────────────────────

  static int _openCount = 0;

  /// True while a FundiMiniApp is mounted.
  static bool get isOpen => _openCount > 0;

  /// Host owns FCM + local notifications (see NearbyFundiMiniApp.useHostPush).
  static void useHostPush() {
    FcmService.hostManaged = true;
  }

  /// Push tapped while Fundi App is already open.
  static void dispatchPush(Map<String, dynamic> data) =>
      FundiPushLink.dispatch(data);

  /// Push received in foreground: refresh badges/lists (no banner).
  static void deliverForeground(Map<String, dynamic> data) {
    if (!isOpen) return;
    FcmService.handleHostMessage(data);
  }

  @override
  State<FundiMiniApp> createState() => _FundiMiniAppState();
}

class _FundiMiniAppState extends State<FundiMiniApp> {
  final FundiPushObserver _pushObserver = FundiPushObserver();

  @override
  void initState() {
    super.initState();
    FundiMiniApp._openCount++;
    FundiPushLink.reset();

    final push = widget.initialPush;
    if (push != null) {
      FundiPushLink.dispatch(push);
    }
  }

  @override
  void dispose() {
    FundiMiniApp._openCount--;
    if (FundiMiniApp._openCount <= 0) {
      FundiMiniApp._openCount = 0;
      FundiPushLink.reset();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: fundiAppProviders(),
      child: Consumer2<ThemeProvider, SettingsProvider>(
        builder: (context, themeProvider, settings, _) {
          return MaterialApp(
            onGenerateTitle: (ctx) => AppLocalizations.of(ctx)!.appTitle,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            locale: settings.currentLocale,
            supportedLocales: const [Locale('en'), Locale('sw')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            navigatorKey: navigatorKey,
            navigatorObservers: [_pushObserver], // PUSH
            initialRoute: widget.initialRoute ?? AppRoutes.splash,
            onGenerateRoute: generateFundiRoute,
          );
        },
      ),
    );
  }
}