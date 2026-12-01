import 'dart:async';
import 'dart:developer' as dev;
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nearbyfundi_sdk/nearby_fundi_mini.dart'; // PUSH
import 'package:provider/provider.dart';

import 'config/app_routes.dart';
import 'config/app_theme.dart';
import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'providers/banner_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/system_update_provider.dart';
import 'screens/dashboard/super_app_dashboard.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'services/app_security_middleware.dart';
import 'services/fcm_token_service.dart';
import 'services/internet_checker.dart';
import 'services/notification_hub.dart'; // PUSH
import 'services/security_service.dart';
import 'widgets/app_gates.dart';
import 'widgets/developer_mode_gate.dart';

final GlobalKey<NavigatorState> rootNavigatorKey =
GlobalKey<NavigatorState>();

// Follows the master switch in SecurityService.securityEnabled.
// (false = security postponed, true = gate enforced)
const bool _kEnforceSecurityGate = SecurityService.securityEnabled;
const String _kApiHealthUrl = String.fromEnvironment('API_HEALTH_URL');

// SECURITY POSTPONED: SecurityService.securityEnabled = false
// (screen capture ALLOWED, developer-mode check OFF).
// To turn protection back on, set securityEnabled = true in
// security_service.dart.
//
// REVIEW BUILD (screen capture ALLOWED, developer-mode check OFF):
//   flutter build ipa --dart-define=REVIEW_BUILD=true
// NORMAL BUILD (all protection ON when securityEnabled = true):
//   flutter build ipa

@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
}

void main() {
  runZonedGuarded(_bootstrap, _reportError);
}

Future<void> _bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  GoogleFonts.config.allowRuntimeFetching = false;

  try {
    await AppSecurityMiddleware.initialize();
  } catch (e, st) {
    _reportError(e, st, context: 'Security middleware violation');

    // Security postponed / review build: never stop here, keep going so
    // the app opens instead of staying on a blank screen
    // (SystemNavigator.pop does nothing on iOS).
    if (!SecurityService.reviewBuild) {
      try {
        await SystemChannels.platform.invokeMethod('SystemNavigator.pop');
      } catch (_) {}

      return;
    }
  }

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    _reportError(details.exception, details.stack);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    _reportError(error, stack);
    return true;
  };

  // Screen-capture protection: skipped while security is postponed
  // (the check is inside SecurityService.init()).
  await _safeInit(
    'SecurityService',
        () => SecurityService.instance.init(),
  );

  await _safeInit('Firebase', _initFirebase);

  // PUSH: OG Plus owns FCM + local notifications. Mini apps must not
  // initialise their own (token, tap callback and getInitialMessage are
  // per-process and "first caller wins").
  NearbyFundiMiniApp.useHostPush();

  if (Firebase.apps.isNotEmpty) {
    await _safeInit('FCM background', () async {
      FirebaseMessaging.onBackgroundMessage(
        _firebaseBackgroundHandler,
      );
    });

    unawaited(
      FcmTokenService.register().catchError((error, stack) {
        _reportError(
          error,
          stack,
          context: 'FcmTokenService.register',
        );
      }),
    );

    // PUSH: foreground banners (Android), tap routing, cold-start taps.
    unawaited(
      NotificationHub.init(navigatorKey: rootNavigatorKey)
          .catchError((error, stack) {
        _reportError(
          error,
          stack,
          context: 'NotificationHub.init',
        );
      }),
    );
  }

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => BannerProvider()..fetchBanners(),
        ),
        ChangeNotifierProvider(
          create: (_) => SystemUpdateProvider()..load(),
        ),
      ],
      child: const OgPlusApp(),
    ),
  );
}

Future<void> _initFirebase() async {
  if (Firebase.apps.isNotEmpty) return;

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on FirebaseException catch (e) {
    if (e.code != 'duplicate-app') rethrow;
  }
}

Future<void> _safeInit(
    String name,
    Future<void> Function() init,
    ) async {
  try {
    await init();
  } catch (e, st) {
    _reportError(e, st, context: 'Init failed: $name');
  }
}

void _reportError(
    Object error,
    StackTrace? stack, {
      String? context,
    }) {
  dev.log(
    context ?? 'Uncaught error',
    name: 'OgPlus',
    error: error,
    stackTrace: stack,
  );
}

class OgPlusApp extends StatelessWidget {
  const OgPlusApp({super.key});

  static const InternetChecker _checker =
  InternetChecker(apiHealthUrl: _kApiHealthUrl);

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      navigatorObservers: [NotificationHub.observer], // PUSH
      title: 'Og Plus',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: settings.themeMode,
      locale: settings.locale,
      localizationsDelegates:
      AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      initialRoute: AppRoutes.splash,
      builder: (context, child) {
        return MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.3,
          child: SecurityGate(
            enforce: _kEnforceSecurityGate,
            checker: _checker,
            child: DeveloperModeGate(
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      onGenerateRoute: _onGenerateRoute,
    );
  }

  static Route<dynamic> _onGenerateRoute(RouteSettings route) {
    final Widget page = switch (route.name) {
      AppRoutes.splash => const SplashScreen(),
      AppRoutes.dashboard => const SuperAppDashboard(),
      AppRoutes.settings => const SettingsScreen(),
      _ => _UnknownRoutePage(route.name),
    };

    return MaterialPageRoute(
      settings: route,
      builder: (_) => page,
    );
  }
}

class _UnknownRoutePage extends StatelessWidget {
  const _UnknownRoutePage(this.name);

  final String? name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Text('Page not found: ${name ?? '(unknown)'}'),
      ),
    );
  }
}