// lib/services/google_auth_service.dart
//
// Single place that talks to Google. Works with google_sign_in 7.x.
// Returns a Google ID token; the Laravel API (POST /v1/auth/google) verifies it.

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kDebugMode;
import 'package:google_sign_in/google_sign_in.dart';

import '../config/google_config.dart';

/// User closed the picker, OR Google refused instantly because the Android
/// OAuth client (package name / SHA-1) is wrong. [looksLikeConfigError]
/// tells the two apart.
class GoogleSignInCancelled implements Exception {
  final bool looksLikeConfigError;
  final String? details;

  const GoogleSignInCancelled({
    this.looksLikeConfigError = false,
    this.details,
  });

  @override
  String toString() =>
      'GoogleSignInCancelled(config=$looksLikeConfigError, $details)';
}

class GoogleAuthService {
  GoogleAuthService._();

  static final GoogleSignIn _google = GoogleSignIn.instance;
  static Future<void>? _init;

  static void _dbg(String msg) {
    if (kDebugMode) {
      debugPrint('[GOOGLE_DBG] $msg');
    }
  }

  /// Public entry point used by main.dart to warm the Google client at
  /// startup. Safe to call multiple times (idempotent). Does NOT throw to
  /// the caller: a failed warm-up simply falls back to lazy init on the
  /// first sign-in attempt.
  static Future<void> init() async {
    _dbg('init() called (kDebugMode=$kDebugMode)');
    try {
      await _ensureInitialized();
    } catch (e) {
      debugPrint('[GOOGLE] warm-up init failed (will retry lazily): $e');
    }
  }

  /// initialize() may only run once per app run. Safe to call repeatedly.
  static Future<void> _ensureInitialized() {
    if (_init != null) {
      _dbg('_ensureInitialized() reusing existing _init future');
      return _init!;
    }
    _dbg('_ensureInitialized() creating new _doInit future');
    return _init = _doInit();
  }

  static Future<void> _doInit() async {
    final serverClient = GoogleConfig.webClientId.isNotEmpty
        ? GoogleConfig.webClientId
        : null;
    final iosClient = defaultTargetPlatform == TargetPlatform.iOS &&
        GoogleConfig.iosClientId.isNotEmpty
        ? GoogleConfig.iosClientId
        : null;
    final watch = Stopwatch()..start();

    _dbg(
      'initialize() start | platform=${defaultTargetPlatform.name} '
          '| serverClientId=$serverClient '
          '| clientId=$iosClient',
    );

    try {
      await _google.initialize(
        serverClientId: serverClient,
        clientId: iosClient,
      );
      watch.stop();
      _dbg('initialize() SUCCESS in ${watch.elapsedMilliseconds}ms');
    } catch (e, st) {
      watch.stop();
      _dbg(
        'initialize() FAILED after ${watch.elapsedMilliseconds}ms '
            '| error=$e | runtimeType=${e.runtimeType}',
      );
      if (kDebugMode) {
        debugPrint('[GOOGLE_DBG] initialize() stack:\n$st');
      }
      _init = null; // allow retry
      rethrow;
    }
  }

  static String _classifyCancellation({
    required GoogleSignInException e,
    required int elapsedMs,
  }) {
    final raw =
    '${e.toString()} ${e.description ?? ''} ${e.details ?? ''}'.toLowerCase();

    if (raw.contains('28444') || raw.contains('developer console')) {
      return 'OAUTH_CLIENT_OR_SHA_MISMATCH ([28444] / Developer Console)';
    }
    if (raw.contains('[16]') ||
        raw.contains('matching credential') ||
        raw.contains('no credential') ||
        raw.contains('not registered') ||
        raw.contains('reauth failed')) {
      return 'CREDENTIAL_OR_SHA_MISMATCH (no matching credential / SHA-1 / test user)';
    }
    if (elapsedMs < 700) {
      return 'FAST_CANCEL_LIKELY_CONFIG_OR_ACCOUNT_SHEET_DISMISS (<700ms)';
    }
    return 'USER_CANCELED_OR_SHEET_DISMISSED (after ${elapsedMs}ms)';
  }

  /// Opens the Google account picker and returns the ID token.
  /// Throws [GoogleSignInCancelled] or [GoogleSignInException] on failure.
  static Future<String> getIdToken() async {
    _dbg('getIdToken() start');
    await _ensureInitialized();

    final watch = Stopwatch()..start();
    _dbg(
      'authenticate(scopeHint: [email, profile]) start '
          '| platform=${defaultTargetPlatform.name}',
    );

    try {
      final account = await _google.authenticate(
        scopeHint: const ['email', 'profile'],
      );
      watch.stop();
      _dbg(
        'authenticate() returned account in ${watch.elapsedMilliseconds}ms '
            '| email=${account.email} | id=${account.id}',
      );

      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        _dbg('ID TOKEN MISSING (null or empty) after authenticate()');
        throw Exception('Google did not return an ID token.');
      }
      _dbg('ID TOKEN RECEIVED (length=${idToken.length})');
      return idToken;
    } on GoogleSignInException catch (e, st) {
      watch.stop();
      final elapsed = watch.elapsedMilliseconds;
      final cause = _classifyCancellation(
        e: e,
        elapsedMs: elapsed,
      );

      debugPrint(
        '[GOOGLE] code=${e.code} (name=${e.code.name}) '
            'desc=${e.description} details=${e.details} after=${elapsed}ms',
      );
      _dbg(
        'GoogleSignInException full=${e.toString()} '
            '| likely_cause=$cause',
      );
      if (kDebugMode) {
        debugPrint('[GOOGLE_DBG] authenticate() stack:\n$st');
      }

      if (e.code == GoogleSignInExceptionCode.canceled) {
        final text =
        '${e.description ?? ''} ${e.details ?? ''} ${e.toString()}'
            .toLowerCase();
        final configHint = text.contains('[16]') ||
            text.contains('28444') ||
            text.contains('matching credential') ||
            text.contains('no credential') ||
            elapsed < 700; // no human closes it that fast
        _dbg(
          'Throwing GoogleSignInCancelled(looksLikeConfigError=$configHint, '
              'details=${e.description})',
        );
        throw GoogleSignInCancelled(
          looksLikeConfigError: configHint,
          details: e.description,
        );
      }
      rethrow;
    } catch (e, st) {
      watch.stop();
      _dbg(
        'NON-GoogleSignInException after ${watch.elapsedMilliseconds}ms: '
            '$e (${e.runtimeType})',
      );
      if (kDebugMode) {
        debugPrint('[GOOGLE_DBG] unexpected error stack:\n$st');
      }
      rethrow;
    }
  }

  static Future<void> signOut() async {
    _dbg('public signOut() called');
    try {
      await _ensureInitialized();
      await _google.signOut();
      _dbg('public signOut() succeeded');
    } catch (e) {
      _dbg('public signOut() failed: $e');
    }
  }
}