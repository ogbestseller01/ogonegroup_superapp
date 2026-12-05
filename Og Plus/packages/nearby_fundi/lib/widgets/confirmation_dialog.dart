// lib/widgets/confirmation_dialog.dart
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// Reusable confirmation dialog.
///
/// Signature unchanged — callers keep using:
///   final ok = await showConfirmationDialog(context, title, message);
Future<bool?> showConfirmationDialog(
    BuildContext context,
    String title,
    String message,
    ) {
  final theme = Theme.of(context);
  final l10n = AppLocalizations.of(context)!;
  final size = MediaQuery.sizeOf(context);
  final compact = size.width < 360;

  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      final dialogTheme = Theme.of(ctx);
      return Dialog(
        backgroundColor: dialogTheme.colorScheme.surface,
        insetPadding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 24,
          vertical: 24,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: ConstrainedBox(
          // Adaptive: full width on phones, capped on tablets.
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            // Scrolls in landscape / large system fonts.
            padding: EdgeInsets.all(compact ? 18 : 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: dialogTheme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: dialogTheme.colorScheme.onSurface,
                    fontSize: compact ? 16 : 18,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: dialogTheme.textTheme.bodyMedium?.copyWith(
                    height: 1.45,
                    color: dialogTheme.colorScheme.onSurface
                        .withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor:
                          dialogTheme.colorScheme.onSurface
                              .withValues(alpha: 0.75),
                          side: BorderSide(
                            color: dialogTheme.colorScheme.onSurface
                                .withValues(alpha: 0.22),
                          ),
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          l10n.no,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primaryColor,
                          foregroundColor:
                          dialogTheme.colorScheme.onPrimary,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          l10n.yes,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}