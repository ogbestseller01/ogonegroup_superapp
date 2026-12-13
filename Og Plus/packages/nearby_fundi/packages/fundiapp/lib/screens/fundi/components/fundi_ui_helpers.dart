// lib/screens/fundi/components/fundi_ui_helpers.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/app_theme.dart';
import '../../../providers/notification_provider.dart';

/// Color used for text/icons that must be readable in light and dark mode.
Color fundiInk(bool isDark) => isDark ? Colors.white : AppTheme.primary;

/// Relative time ("5m ago" / "Dakika 5 zilizopita").
String fundiRelativeTime(BuildContext context, dynamic value) {
  if (value == null) return '';
  return context.read<NotificationProvider>().getFormattedTime(
    value.toString(),
    locale: Localizations.localeOf(context).languageCode,
  );
}