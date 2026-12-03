// packages/nearby_fundi/lib/main.dart
import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'nearby_fundi_mini.dart';
import 'services/app_security_middleware.dart';
import 'services/fcm_service.dart';
import 'services/google_auth_service.dart';
import 'services/security_service.dart';

// Keeps `import 'main.dart' show generateNearbyFundiRoute` working.
export 'nearby_fundi_routes.dart' show generateNearbyFundiRoute;

// ============================================================
// SECURITY SWITCH
// ============================================================
//
// SECURITY POSTPONED: SecurityService.securityEnabled = false
// (screenshots / screen recording ALLOWED).
// To turn protection back on, set securityEnabled = true in
// lib/services/security_service.dart.
//
// App Review / demo-video build (screen capture ALLOWED):
//   flutter build ipa --dart-define=REVIEW_BUILD=true
//
// kReviewBuild is true when security is postponed OR REVIEW_BUILD is set.
const bool kReviewBuild = SecurityService.reviewBuild;

// ============================================================
// ERROR LOGGING
// ============================================================

void _logError(String label, Object error, [StackTrace? stack]) {
  if (!kDebugMode) return;
  debugPrint('[$label] $error');
  if (stack != null) debugPrint('$stack');
}

// ============================================================
// BACKGROUND FIREBASE MESSAGING
// ============================================================

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp();
  }
}

// ============================================================
// MAIN
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    _logError('FlutterError', details.exceptionAsString(), details.stack);
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    // TODO: forward to your crash reporter here.
    _logError('Uncaught', error, stack);
    return true;
  };

  try {
    await AppSecurityMiddleware.initialize();
  } catch (error, stack) {
    _logError('AppSecurityMiddleware', error, stack);
    // Postponed / review build: keep going so the app opens instead of
    // staying on a blank screen (SystemNavigator.pop does nothing on iOS).
    if (!kReviewBuild) {
      try {
        await SystemChannels.platform.invokeMethod<void>('SystemNavigator.pop');
      } catch (_) {}
      return;
    }
  }

  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (error, stack) {
    _logError('Firebase init', error, stack);
  }

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // Warm the Google client so the first tap on "Continue with Google"
  // doesn't have to wait for initialize() and doesn't fail with
  // clientConfigurationError on a cold start.
  //
  // Runs AFTER Firebase so that startup order stays the same as before,
  // and is intentionally non-blocking: any failure is logged and the lazy
  // init inside GoogleAuthService.getIdToken() retries on the first tap.
  try {
    await GoogleAuthService.init();
  } catch (error, stack) {
    _logError('Google Auth init', error, stack);
  }

  // Screen-capture protection: skipped while security is postponed
  // (and in review builds).
  if (!kReviewBuild) {
    try {
      await SecurityService.enableSecureScreen();
    } catch (error, stack) {
      _logError('Secure screen', error, stack);
    }
  }

  try {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  } catch (error, stack) {
    _logError('System UI', error, stack);
  }

  runApp(const MyApp());

  unawaited(_initializeFcm());
}

Future<void> _initializeFcm() async {
  try {
    await FcmService.initialize();
  } catch (error, stack) {
    _logError('FCM init', error, stack);
  }
}

// ============================================================
// APPLICATION
// ============================================================

/// Standalone app = the same widget hosts embed, opened at splash.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => const NearbyFundiMiniApp();
}