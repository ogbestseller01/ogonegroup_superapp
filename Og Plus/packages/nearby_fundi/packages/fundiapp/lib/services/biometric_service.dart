// lib/services/biometric_service.dart
//
// Real device biometrics through local_auth 3.x. Nothing is simulated:
// success is returned only when the operating system confirms the user.
// This unlocks things on the phone; it does not prove identity to the server.
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

class BiometricService {
  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<BiometricCapability> checkCapability() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      final types = await _auth.getAvailableBiometrics();
      return BiometricCapability(
        isDeviceSupported: supported,
        canCheckBiometrics: canCheck,
        availableBiometrics: types.map(_name).toSet().toList(),
      );
    } catch (e) {
      debugPrint('BiometricService.checkCapability error: $e');
      return BiometricCapability.empty();
    }
  }

  /// [stickyAuth] retries after the app returns from the background.
  /// [biometricOnly] false also allows the phone PIN / pattern / passcode.
  static Future<BiometricResult> authenticate({
    required String reason,
    bool stickyAuth = true,
    bool biometricOnly = true,
  }) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: biometricOnly,
        persistAcrossBackgrounding: stickyAuth,
      );
      return ok
          ? BiometricResult.success()
          : BiometricResult.failed('Authentication failed.', code: 'failed');
    } on LocalAuthException catch (e) {
      return BiometricResult.failed(_message(e.code), code: e.code.name);
    } catch (e) {
      debugPrint('BiometricService.authenticate error: $e');
      return BiometricResult.failed('Authentication is not available.',
          code: 'unknownError');
    }
  }

  static String _name(BiometricType type) => switch (type) {
    BiometricType.face => 'Face',
    BiometricType.fingerprint => 'Fingerprint',
    BiometricType.iris => 'Iris',
    _ => 'Biometrics', // Android reports only "strong" / "weak"
  };

  static String _message(LocalAuthExceptionCode code) => switch (code) {
    LocalAuthExceptionCode.noBiometricHardware =>
    'This phone has no biometric sensor.',
    LocalAuthExceptionCode.noBiometricsEnrolled =>
    'Add a fingerprint or face in your phone settings first.',
    LocalAuthExceptionCode.noCredentialsSet =>
    'Set a screen lock in your phone settings first.',
    LocalAuthExceptionCode.temporaryLockout =>
    'Too many attempts. Wait a moment and try again.',
    LocalAuthExceptionCode.biometricLockout =>
    'Biometrics are locked. Unlock your phone with your PIN first.',
    LocalAuthExceptionCode.userCanceled => 'Cancelled.',
    _ => 'Authentication is not available. Try again.',
  };
}

class BiometricCapability {
  final bool isDeviceSupported;
  final bool canCheckBiometrics;
  final List<String> availableBiometrics;

  const BiometricCapability({
    required this.isDeviceSupported,
    required this.canCheckBiometrics,
    required this.availableBiometrics,
  });

  factory BiometricCapability.empty() => const BiometricCapability(
    isDeviceSupported: false,
    canCheckBiometrics: false,
    availableBiometrics: <String>[],
  );

  /// True when any biometric is enrolled (name kept for existing callers).
  bool get hasFingerprint => availableBiometrics.isNotEmpty;

  bool get isReady => isDeviceSupported && canCheckBiometrics && hasFingerprint;

  String get label {
    if (!isDeviceSupported) return 'Biometrics not supported on this device';
    if (!canCheckBiometrics) return 'Biometric hardware unavailable';
    if (availableBiometrics.isEmpty) return 'No biometrics enrolled';
    return availableBiometrics.join(' + ');
  }
}

class BiometricResult {
  final bool ok;
  final String? error;
  final String? code;

  const BiometricResult._(this.ok, this.error, this.code);

  factory BiometricResult.success() => const BiometricResult._(true, null, null);

  factory BiometricResult.failed(String error, {String? code}) =>
      BiometricResult._(false, error, code);
}