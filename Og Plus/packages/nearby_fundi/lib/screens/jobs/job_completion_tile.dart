// lib/screens/jobs/job_completion_tile.dart
import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';

/// "Confirm completion" action shown on an in-progress job card.
/// UI only: the flow itself lives in JobsScreen.
class JobCompletionTile extends StatelessWidget {
  const JobCompletionTile({
    super.key,
    required this.sending,
    required this.onPressed,
  });

  final bool sending;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final radius = BorderRadius.circular(14);

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppTheme.success,
              Color.lerp(AppTheme.success, Colors.black, 0.18)!,
            ],
          ),
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: AppTheme.success.withValues(alpha: 0.28),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: radius,
          // Empty callback when disabled, so the tap does not
          // fall through to the card and open job details.
          onTap: onPressed ?? () {},
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: sending
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(
                    Icons.verified_user_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    sending ? l10n.sendingSmsCode : l10n.confirmCompletion,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}