// lib/widgets/pay_job_dialog.dart
import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../l10n/app_localizations.dart';

enum _PayOption { newJob, existingPaidJob }

/// Asks how the customer wants to pay. Both options are "coming soon".
Future<void> showPayJobDialog(BuildContext context) async {
  // Read from the calling screen: the dialog's own context has no l10n.
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);

  final choice = await showDialog<_PayOption>(
    context: context,
    builder: (_) => _PayJobDialog(l10n: l10n),
  );
  if (choice == null || !context.mounted) return;

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(l10n.comingSoon, textAlign: TextAlign.center),
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppTheme.primary,
      duration: const Duration(seconds: 2),
      shape: const StadiumBorder(),
    ));
}

class _PayJobDialog extends StatelessWidget {
  const _PayJobDialog({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Dialog(
      backgroundColor: theme.colorScheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.account_balance_wallet_rounded,
                  size: 44, color: AppTheme.secondary),
              const SizedBox(height: 12),
              Text(
                l10n.payJobTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: onSurface),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.payJobSubtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: onSurface.withValues(alpha: 0.65)),
              ),
              const SizedBox(height: 18),
              _option(context, Icons.add_card_rounded, l10n.payNewJob,
                  l10n.payNewJobDesc, _PayOption.newJob),
              const SizedBox(height: 10),
              _option(context, Icons.swap_horiz_rounded,
                  l10n.assignFundiPaidJob, l10n.assignFundiPaidJobDesc,
                  _PayOption.existingPaidJob),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(BuildContext context, IconData icon, String title,
      String subtitle, _PayOption value) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.pop(context, value),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppTheme.secondary.withValues(alpha: 0.22),
                child: Icon(icon, color: onSurface),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: onSurface)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: onSurface.withValues(alpha: 0.65))),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded,
                  color: onSurface.withValues(alpha: 0.5)),
            ],
          ),
        ),
      ),
    );
  }
}