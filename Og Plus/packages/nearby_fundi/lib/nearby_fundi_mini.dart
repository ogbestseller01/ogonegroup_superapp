// packages/nearby_fundi/lib/nearby_fundi_mini.dart
//
// Public entry point for embedding NearbyFundi inside a host app.
// Host should import ONLY this file.
//
// Design:
//  * Nested MaterialApp: own localizations, theme, routes, providers.
//  * Host still owns Firebase init (main.dart skips if already initialized).
//  * Providers are scoped to this subtree.
//  * Package-local navigatorKey (app_navigator.dart) for AuthProvider 401
//    redirects.
//  * Session storage is isolated via StorageService prefix "nf_"
//    (not shared with FundiApp).
//  * The standalone app (main.dart) uses this same widget.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'app_navigator.dart' show navigatorKey;
import 'config/app_routes.dart';
import 'config/app_theme.dart';
import 'l10n/app_localizations.dart';
import 'nearby_fundi_providers.dart';
import 'nearby_fundi_routes.dart' show generateNearbyFundiRoute;
import 'providers/settings_provider.dart';
import 'providers/theme_provider.dart';

/// Host-facing widget.
///
/// ```dart
/// import 'package:nearbyfundi_sdk/nearby_fundi_mini.dart';
///
/// Navigator.of(context).push(
///   MaterialPageRoute(builder: (_) => const NearbyFundiMiniApp()),
/// );
/// ```
class NearbyFundiMiniApp extends StatelessWidget {
  const NearbyFundiMiniApp({super.key, this.initialRoute});

  /// Defaults to splash. Pass a route to skip splash when already logged in.
  final String? initialRoute;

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
            initialRoute: initialRoute ?? AppRoutes.splash,
            onGenerateRoute: generateNearbyFundiRoute,
          );
        },
      ),
    );
  }
}