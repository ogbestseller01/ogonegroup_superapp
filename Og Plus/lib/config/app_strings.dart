import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

// Re-export so `context.t` works in any file that imports this.
export '../l10n/app_localizations.dart';

/// `context.t.someKey`
extension AppL10n on BuildContext {
  AppLocalizations get t => AppLocalizations.of(this)!;
}

extension ServiceTitles on AppLocalizations {
  /// Translated title for known slugs, "Coming soon" otherwise.
  String serviceTitle(String slug) {
    switch (slug) {
      case 'nearbyfundi':
        return nearbyFundi;
      case 'msosi':
        return msosi;
      case 'laundry':
        return laundry;
      case 'osha':
        return osha;
      case 'hama':
        return hama;
      case 'nimepoteza':
        return nimepoteza;
      case 'safaripoa':
        return safariPoa;
      case 'duma':
        return duma;
      case 'dalali':
        return dalaliOnline;
      case 'coming_soon':
        return comingSoon;
      default:
        return comingSoon;
    }
  }

  /// Title for display and search. Slugs without a translation
  /// (demo, fundiapp, ...) use the app's own name instead of "Coming soon".
  String appTitle(String slug, String fallbackName) {
    switch (slug) {
      case 'nearbyfundi':
      case 'msosi':
      case 'laundry':
      case 'osha':
      case 'hama':
      case 'nimepoteza':
      case 'safaripoa':
      case 'duma':
      case 'dalali':
        return serviceTitle(slug);
      default:
        return fallbackName;
    }
  }
}