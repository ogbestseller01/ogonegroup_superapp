// lib/services/apple_auth_service.dart
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

class AppleSignInCancelled implements Exception {
  final String details;
  AppleSignInCancelled([this.details = 'User cancelled']);
  @override
  String toString() => 'AppleSignInCancelled: $details';
}

class AppleAuthService {
  AppleAuthService._();

  /// Returns a map ready for the backend:
  /// { identityToken, nonce, name? }
  static Future<Map<String, String?>> getIdentityToken() async {
    // Generate a cryptographically secure nonce
    final rawNonce = _generateNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();

    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce, // Apple expects the *hashed* nonce
      );

      final identityToken = credential.identityToken;
      if (identityToken == null || identityToken.isEmpty) {
        throw Exception('Apple did not return an identity token');
      }

      // Name is only available on the FIRST sign-in
      String? name;
      final given = credential.givenName;
      final family = credential.familyName;
      if (given != null || family != null) {
        name = [given, family].where((e) => e != null && e.isNotEmpty).join(' ');
      }

      if (kDebugMode) {
        debugPrint('[APPLE] Got identityToken (len=${identityToken.length})');
        debugPrint('[APPLE] email=${credential.email}, name=$name');
      }

      return {
        'identityToken': identityToken,
        'nonce': rawNonce,          // send the *raw* nonce to backend if you verify it
        'name': name,
      };
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        throw AppleSignInCancelled(e.message);
      }
      rethrow;
    }
  }

  static String _generateNonce([int length = 32]) {
    const charset = '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)]).join();
  }
}