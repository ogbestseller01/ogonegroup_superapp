// lib/screens/jobs/confirm_completion_prompt_modal.dart
import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';

class ConfirmCompletionPromptModal extends StatelessWidget {
  const ConfirmCompletionPromptModal._(this.l10n);

  /// Read from the calling screen: the dialog is opened on the root navigator,
  /// where AppLocalizations is not available.
  final AppLocalizations l10n;

  /// Returns true when the user chooses to continue.
  static Future<bool?> show(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return showDialog<bool>(
      context: context,
      builder: (_) => ConfirmCompletionPromptModal._(l10n),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final compact = MediaQuery.sizeOf(context).width < 360;
    final pad = compact ? 18.0 : 24.0;

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );

    return Dialog(
      backgroundColor: theme.colorScheme.surface,
      insetPadding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 20,
        vertical: 24,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        // Full width on phones, capped on tablets.
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          // Scrolls in landscape or with large system fonts.
          padding: EdgeInsets.all(pad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.success.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.task_alt_rounded,
                    color: AppTheme.success,
                    size: 40,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.completeJobTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: compact ? 18 : 21,
                  fontWeight: FontWeight.w800,
                  color: onSurface,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.completeJobBody,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: onSurface.withValues(alpha: 0.72),
                ),
              ),
              const SizedBox(height: 12),

              // NEW: Automatic payment note
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.payments_outlined,
                      size: 20,
                      color: AppTheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.completeJobAutoPayNote,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.sms_outlined,
                        size: 20, color: AppTheme.success),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.completeJobSmsNote,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: onSurface.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.success,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: shape,
                ),
                child: Text(
                  l10n.completeJobAction,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: onSurface.withValues(alpha: 0.7),
                  side: BorderSide(color: onSurface.withValues(alpha: 0.2)),
                  minimumSize: const Size.fromHeight(50),
                  shape: shape,
                ),
                child: Text(l10n.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}