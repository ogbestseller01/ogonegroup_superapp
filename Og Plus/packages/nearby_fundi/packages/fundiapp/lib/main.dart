import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'app_navigator.dart';
import 'config/app_routes.dart';
import 'config/app_theme.dart';
import 'firebase_options.dart';
import 'fundi_providers.dart';
import 'fundi_routes.dart';
import 'l10n/app_localizations.dart';
import 'providers/auth_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/theme_provider.dart';
import 'services/app_security_middleware.dart';
import 'services/fcm_service.dart';
import 'services/security_service.dart';

// Keeps `import 'main.dart' show fundiAppProviders` working for old callers.
export 'fundi_providers.dart' show fundiAppProviders;

const SystemUiOverlayStyle _kSystemUiOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
);

// ============================================================
//  FCM BACKGROUND HANDLER (top-level + vm:entry-point)
// ============================================================

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
}

// ============================================================
//  MAIN
// ============================================================
//
// SECURITY POSTPONED: SecurityService.securityEnabled = false
// (screen capture ALLOWED). Set it to true in security_service.dart
// to bring protection back.
//
// REVIEW BUILD (screen capture ALLOWED, for App Review / demo video):
//   flutter build ipa --dart-define=REVIEW_BUILD=true

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = FlutterError.presentError;
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    // Keep the app alive, but never swallow errors silently.
    // TODO: forward to your crash reporter here.
    debugPrint('Uncaught error: $error\n$stack');
    return true;
  };

  // 0/5 Security middleware
  try {
    await AppSecurityMiddleware.initialize();
  } catch (_) {
    // Postponed / review build: keep going so the app opens
    // (SystemNavigator.pop does nothing on iOS).
    if (!SecurityService.reviewBuild) {
      try {
        await SystemChannels.platform.invokeMethod('SystemNavigator.pop');
      } catch (_) {}
      return;
    }
  }

  // 1/5 Firebase
  if (Firebase.apps.isEmpty) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (_) {}
  }
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  // 2/5 Secure screen (skipped while security is postponed / review build)
  if (!SecurityService.reviewBuild) {
    try {
      await SecurityService.enableSecureScreen();
    } catch (_) {}
  }

  // 3/5 System UI
  try {
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setSystemUIOverlayStyle(_kSystemUiOverlayStyle);
  } catch (_) {}

  // 4/5 Eager AuthProvider for mini-app & FCM hooks
  final authProvider = AuthProvider(navigatorKey: navigatorKey);
  ProviderRegistry.registerAuthProvider(authProvider);

  // 5/5 Run app
  runApp(
    MultiProvider(
      providers: fundiAppProviders(authProvider: authProvider),
      child: const MyApp(),
    ),
  );

  // Background FCM setup after first frame
  unawaited(FcmService.init().catchError((_) {}));
}

// ============================================================
//  ROOT WIDGET
// ============================================================

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<ThemeProvider, SettingsProvider>(
      builder: (context, themeProvider, settings, _) {
        return MaterialApp(
          onGenerateTitle: (ctx) => AppLocalizations.of(ctx)!.appTitle,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeProvider.themeMode,
          navigatorKey: navigatorKey,
          locale: settings.currentLocale,
          supportedLocales: const [Locale('en'), Locale('sw')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          initialRoute: AppRoutes.splash,
          onGenerateRoute: generateFundiRoute,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: _kSystemUiOverlayStyle,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}

/// Kept so existing imports (e.g. FundiAppMiniApp) keep working.
@Deprecated('Use generateFundiRoute from fundi_routes.dart')
Route<dynamic> generateFundiAppRoute(RouteSettings settings) =>
    generateFundiRoute(settings);

// ============================================================
//  PROVIDER REGISTRY (legacy access point)
// ============================================================

class ProviderRegistry {
  ProviderRegistry._();

  static AuthProvider? _authProvider;

  static void registerAuthProvider(AuthProvider provider) {
    _authProvider = provider;
  }

  static AuthProvider? get authProvider => _authProvider;
}