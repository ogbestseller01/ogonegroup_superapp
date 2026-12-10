import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/job.dart';
import '../../providers/job_provider.dart';

const Color _kWarn = Color(0xFFF59E0B);
const Color _kGood = Color(0xFF16A34A);

/// Full-width "Mark job as complete" button.
class CompleteJobButton extends StatelessWidget {
  final Job job;
  final VoidCallback? onCompleted;

  const CompleteJobButton({
    super.key,
    required this.job,
    this.onCompleted,
  });

  static bool canComplete(Job job) =>
      job.status == Job.pendingStatus || job.status == Job.onProgressStatus;

  @override
  Widget build(BuildContext context) {
    if (!canComplete(job)) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () async {
          final done = await CompleteJobDialog.show(context, job);
          if (done == true) onCompleted?.call();
        },
        icon: const Icon(Icons.task_alt_rounded, size: 18),
        label: Text(
          l10n.jobCompleteButton,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _kGood,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 10),
          textStyle: const TextStyle(
            inherit: true,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}

/// Warning + type-the-job-number confirmation dialog.
class CompleteJobDialog extends StatefulWidget {
  final Job job;

  const CompleteJobDialog({super.key, required this.job});

  static Future<bool?> show(BuildContext context, Job job) {
    return showDialog<bool>(
      context: context,
      useRootNavigator: false,
      barrierDismissible: false,
      builder: (_) => CompleteJobDialog(job: job),
    );
  }

  @override
  State<CompleteJobDialog> createState() => _CompleteJobDialogState();
}

class _CompleteJobDialogState extends State<CompleteJobDialog> {
  final _controller = TextEditingController();
  bool _submitting = false;
  bool _done = false;
  String? _error;

  bool get _matches =>
      _controller.text.trim().toUpperCase() ==
          widget.job.jobNumber.trim().toUpperCase();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_matches || _submitting) return;
    FocusScope.of(context).unfocus();

    final l10n = AppLocalizations.of(context)!;
    final provider = context.read<JobProvider>();

    setState(() {
      _submitting = true;
      _error = null;
    });

    final ok = await provider.completeJob(
      widget.job.id,
      jobNumber: _controller.text.trim(),
    );

    if (!mounted) return;

    if (ok) {
      setState(() {
        _submitting = false;
        _done = true;
      });
    } else {
      setState(() {
        _submitting = false;
        _error = (provider.error?.isNotEmpty == true)
            ? provider.error
            : l10n.jobCompleteFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;

    return PopScope(
      canPop: !_submitting,
      child: Dialog(
        backgroundColor: isDark
            ? AppTheme.darkBackground
            : Theme.of(context).scaffoldBackgroundColor,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: _done ? _buildDone(l10n, isDark) : _buildForm(l10n, isDark),
        ),
      ),
    );
  }

  Widget _titleBar(String title, {required bool canClose}) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      color: AppTheme.primary,
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                inherit: true,
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.jobDialogClose,
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: canClose ? () => Navigator.pop(context, _done) : null,
          ),
        ],
      ),
    );
  }

  Widget _buildForm(AppLocalizations l10n, bool isDark) {
    final primaryText = isDark ? Colors.white : AppTheme.primary;
    final muted = primaryText.withValues(alpha: 0.65);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _titleBar(l10n.jobCompleteDialogTitle, canClose: !_submitting),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _kWarn.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _kWarn.withValues(alpha: 0.55)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: _kWarn, size: 24),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.jobCompleteWarnTitle,
                              style: TextStyle(
                                inherit: true,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: primaryText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _WarnLine(
                        icon: Icons.fact_check_outlined,
                        text: l10n.jobCompleteWarnReview,
                        color: primaryText,
                      ),
                      _WarnLine(
                        icon: Icons.payments_outlined,
                        text: l10n.jobCompleteWarnPay,
                        color: primaryText,
                      ),
                      _WarnLine(
                        icon: Icons.block_rounded,
                        text: l10n.jobCompleteWarnNoRefund,
                        color: primaryText,
                        bold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  l10n.jobNumber,
                  style: TextStyle(
                    inherit: true,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SelectableText(
                    widget.job.jobNumber,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      inherit: true,
                      fontSize: 19,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w800,
                      color: primaryText,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.jobCompleteTypeNumber,
                  style: TextStyle(
                    inherit: true,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _controller,
                  enabled: !_submitting,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: l10n.jobNumber,
                    errorText: _error,
                    errorMaxLines: 3,
                    prefixIcon: const Icon(Icons.tag_rounded),
                    suffixIcon: _matches
                        ? const Icon(Icons.check_circle_rounded, color: _kGood)
                        : null,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: (_matches && !_submitting) ? _submit : null,
                  icon: _submitting
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.2, color: Colors.white),
                  )
                      : const Icon(Icons.task_alt_rounded, size: 19),
                  label: Text(
                    _submitting
                        ? l10n.jobCompleting
                        : l10n.jobCompleteConfirmBtn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kGood,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: _kGood.withValues(alpha: 0.35),
                    disabledForegroundColor: Colors.white70,
                    minimumSize: const Size(0, 50),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15)),
                    textStyle: const TextStyle(
                      inherit: true,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _submitting ? null : () => Navigator.pop(context, false),
                child: Text(l10n.cancel),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDone(AppLocalizations l10n, bool isDark) {
    final primaryText = isDark ? Colors.white : AppTheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _titleBar(l10n.jobCompleteDoneTitle, canClose: true),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
            child: Column(
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: _kGood.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_rounded, color: _kGood, size: 52),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.jobCompleteDoneTitle,
                  style: TextStyle(
                    inherit: true,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.jobCompleteDoneBody(widget.job.jobNumber),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    inherit: true,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: primaryText.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _kGood.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _kGood.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.account_balance_wallet_outlined,
                          color: _kGood, size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.jobCompleteDemoPaid,
                          style: TextStyle(
                            inherit: true,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 50),
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
                textStyle: const TextStyle(
                  inherit: true,
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
              child: Text(l10n.jobDialogClose),
            ),
          ),
        ),
      ],
    );
  }
}

class _WarnLine extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final bool bold;

  const _WarnLine({
    required this.icon,
    required this.text,
    required this.color,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: _kWarn),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                inherit: true,
                fontSize: 13.5,
                height: 1.35,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}