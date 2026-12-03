// lib/config/google_config.dart
class GoogleConfig {
  // The "Web application" OAuth client (Web client 1) — same value as the first
  // entry in GOOGLE_CLIENT_IDS on the backend.
  static const String webClientId =
      '911035937686-0060npubekah8kl8d3qldq2539tr3u2m.apps.googleusercontent.com';

  // iOS client (only used on iOS by google_sign_in.initialize). Leave empty
  // on Android — passing null on Android is required.
  static const String iosClientId = '';
}