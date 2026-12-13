// lib/screens/fundi/components/job_chat_button.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/job.dart';
import '../../../models/request.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../providers/request_provider.dart';
import '../../chat/fundi_chat_screen.dart';

/// Opens (or creates) the chat with the customer of this job.
class JobChatButton extends StatefulWidget {
  final WorkJob job;
  const JobChatButton({super.key, required this.job});

  @override
  State<JobChatButton> createState() => _JobChatButtonState();
}

class _JobChatButtonState extends State<JobChatButton> {
  bool _opening = false;

  /// The request that created this job (it carries the customerId).
  ServiceRequest? _findRequest(RequestProvider provider) {
    for (final r in provider.requests) {
      if (r.jobNumber == widget.job.jobNumber) return r;
    }
    return null;
  }

  Future<void> _startChat() async {
    if (_opening) return;
    setState(() => _opening = true);

    final l10n = AppLocalizations.of(context)!;
    final requestProvider = context.read<RequestProvider>();
    final chatProvider = context.read<ChatProvider>();
    final authProvider = context.read<AuthProvider>();

    try {
      var request = _findRequest(requestProvider);
      if (request == null) {
        await requestProvider.refresh();
        if (!mounted) return;
        request = _findRequest(requestProvider);
      }

      if (request == null) {
        _showError(l10n.jobChatUnavailable);
        return;
      }

      final conversation = await chatProvider.getOrCreateConversation(
        customerId: request.customerId,
        fundiId: authProvider.user!.id,
      );
      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FundiChatScreen(conversation: conversation),
        ),
      );
    } catch (e) {
      debugPrint('Job chat failed: $e');
      if (mounted) _showError(l10n.jobChatUnavailable);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppTheme.secondary : AppTheme.primary;

    return Tooltip(
      message: l10n.chatWithCustomer,
      child: Material(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: _opening ? null : _startChat,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            child: _opening
                ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: accent,
              ),
            )
                : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 18,
                  color: accent,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.chat,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}