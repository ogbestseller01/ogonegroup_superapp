// lib/screens/chat/widgets/secure_chat_dialog.dart
import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

const Color _accent = Color(0xFF26A69A);
const Color _amber = Color(0xFFFFB74D);

/// Returns true when the user taps "Got it".
Future<bool> showSecureChatDialog(BuildContext context) async {
  // Read from the screen's context: the dialog opens on the root navigator,
  // which may not have these localizations.
  final l10n = AppLocalizations.of(context)!;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SecureChatDialog(l10n: l10n),
  );
  return ok == true;
}

class _SecureChatDialog extends StatelessWidget {
  final AppLocalizations l10n;
  const _SecureChatDialog({required this.l10n});

  @override
  Widget build(BuildContext context) {
    final steps = <(IconData, String)>[
      (Icons.handshake_outlined, l10n.secureChatBargain),
      (Icons.check_circle_outline_rounded, l10n.secureChatAgreePrice),
      (Icons.lock_outline_rounded, l10n.secureChatDeposit),
      (Icons.account_balance_outlined, l10n.secureChatHoldDeposit),
      (Icons.task_alt_rounded, l10n.secureChatMarkComplete),
    ];

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: const Color(0xFF121212),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Scrolls on small screens; the buttons below stay visible.
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.verified_user_rounded,
                        color: _accent, size: 40),
                    const SizedBox(height: 10),
                    Text(
                      l10n.secureChatTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.secureChatDescription,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final (icon, text) in steps) _Step(icon, text),
                    const SizedBox(height: 4),
                    _Notice(
                      color: _amber,
                      icon: Icons.payments_rounded,
                      title: l10n.secureChatAutoPayTitle,
                      body: l10n.secureChatAutoPay,
                    ),
                    const SizedBox(height: 10),
                    _Notice(
                      color: Colors.redAccent,
                      icon: Icons.warning_amber_rounded,
                      title: l10n.secureChatWarningTitle,
                      body: l10n.secureChatWarning,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(
                      l10n.secureChatGotIt,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(
                      l10n.secureChatCancel,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Step(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _accent, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                  color: Colors.white, fontSize: 13.5, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String body;

  const _Notice({
    required this.color,
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                      color: color,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}