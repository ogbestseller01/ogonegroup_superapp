import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/job.dart';
import '../../providers/job_provider.dart';
import 'complete_job_dialog.dart';
import 'job_review_sheet.dart';

String _formatDate(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/'
      '${l.month.toString().padLeft(2, '0')}/${l.year}';
}

String _formatDateTime(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  return '${_formatDate(l)} '
      '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

class JobDetailScreen extends StatefulWidget {
  const JobDetailScreen({
    super.key,
    required this.jobId,
    this.onPay,
  });

  final int jobId;
  final VoidCallback? onPay;

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  bool _fetched = false;
  bool _completing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<JobProvider>();

      if (provider.getJobById(widget.jobId) == null) {
        await provider.ensureJob(widget.jobId);
      } else {
        provider.refreshJob(widget.jobId);
      }

      if (mounted) setState(() => _fetched = true);
    });
  }

  Future<void> _retry() async {
    setState(() => _fetched = false);
    await context.read<JobProvider>().loadJobs();
    if (mounted) setState(() => _fetched = true);
  }

  void _goBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed(AppRoutes.jobs);
    }
  }

  Widget _backButton() => IconButton(
    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    onPressed: _goBack,
  );

  void _snack(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        backgroundColor: error ? AppTheme.error : AppTheme.success,
      ));
  }

  Future<void> _markComplete(Job job) async {
    if (_completing) return;
    final l10n = AppLocalizations.of(context)!;

    setState(() => _completing = true);
    final done = await CompleteJobDialog.show(context, job);
    if (!mounted) return;
    setState(() => _completing = false);

    if (done != true) return;

    _snack(l10n.jobCompletedSuccess);

    final updated = context.read<JobProvider>().getJobById(job.id);
    if (updated != null && updated.canReview) {
      await _openReview(updated);
    }
  }

  Future<void> _openReview(Job job) async {
    final submitted = await showJobReviewSheet(context, job);
    if (submitted == true && mounted) {
      await context.read<JobProvider>().refreshJob(job.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<JobProvider>();
    final theme = Theme.of(context);
    final job = provider.getJobById(widget.jobId);

    if (job == null) {
      final waiting = !_fetched || provider.isLoading;
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          automaticallyImplyLeading: false,
          leading: _backButton(),
          title: Text(l10n.jobs),
        ),
        body: Center(
          child: waiting
              ? const CircularProgressIndicator(color: AppTheme.primary)
              : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.jobNotFound),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _retry, child: Text(l10n.retry)),
            ],
          ),
        ),
      );
    }

    final ticket = job.ticket;
    final wide = MediaQuery.sizeOf(context).width >= 600;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: _backButton(),
        title: Text(
          job.serviceName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        bottom: _completing
            ? const PreferredSize(
          preferredSize: Size.fromHeight(4),
          child: LinearProgressIndicator(
            backgroundColor: Colors.white24,
            color: AppTheme.secondary,
          ),
        )
            : null,
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.refreshJob(widget.jobId),
        color: AppTheme.primary,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 720 : double.infinity),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                _card(
                  theme: theme,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              job.serviceName,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                '${l10n.statusLabel}: ',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.55),
                                ),
                              ),
                              _pill(job.statusLabel, job.statusColor),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _row(Icons.handyman_outlined, job.serviceName, theme,
                          label: l10n.serviceLabel),
                      if (job.jobNumber.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _row(Icons.tag_rounded, job.jobNumber, theme,
                            label: l10n.jobNumberLabel),
                      ],
                      const SizedBox(height: 8),
                      _row(Icons.handyman_rounded, job.technicianName, theme,
                          label: l10n.fundiNameLabel),
                      if (job.technicianArea != null &&
                          job.technicianArea!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _row(Icons.location_on_outlined, job.technicianArea!,
                            theme,
                            label: l10n.placeLabel),
                      ],
                      if (job.startedAt != null) ...[
                        const SizedBox(height: 8),
                        _row(
                          Icons.play_circle_outline_rounded,
                          '${l10n.startedOn} ${_formatDate(job.startedAt)}',
                          theme,
                        ),
                      ],
                      if (job.isCompleted) ...[
                        const SizedBox(height: 8),
                        _row(
                          Icons.check_circle_outline_rounded,
                          '${l10n.completedOnLabel} ${_formatDate(job.completedAt)}',
                          theme,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _card(
                  theme: theme,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.descriptionLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.55),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        job.description.isEmpty ? '—' : job.description,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.5,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                if (ticket != null) ...[
                  const SizedBox(height: 14),
                  _card(
                    theme: theme,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.ticketLabel,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.55),
                                ),
                              ),
                            ),
                            _pill(ticket.statusLabel, ticket.statusColor),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (ticket.ticketNumber.isNotEmpty) ...[
                          _row(Icons.confirmation_number_outlined,
                              ticket.ticketNumber, theme),
                          const SizedBox(height: 8),
                        ],
                        _row(
                          Icons.handyman_rounded,
                          ticket.technicianName ?? job.technicianName,
                          theme,
                        ),
                        const SizedBox(height: 8),
                        _row(
                          Icons.schedule_rounded,
                          '${l10n.createdOn} ${_formatDateTime(ticket.createdAt)}',
                          theme,
                        ),
                        if (ticket.isCompleted) ...[
                          const SizedBox(height: 8),
                          _row(
                            Icons.check_circle_outline_rounded,
                            '${l10n.completedOnLabel} ${_formatDateTime(ticket.completedAt)}',
                            theme,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (job.isCompleted) ...[
                  const SizedBox(height: 14),
                  _card(
                    theme: theme,
                    child: job.review != null
                        ? JobReviewCard(review: job.review!)
                        : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.yourReview,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.55),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.howWasTheJob(job.technicianName),
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.45,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                if (job.isOnProgress || job.isPending) ...[
                  if (widget.onPay != null) ...[
                    ElevatedButton.icon(
                      onPressed: widget.onPay,
                      icon: const Icon(Icons.account_balance_wallet_rounded),
                      label: Text(l10n.payForJob),
                      style: _btnStyle(AppTheme.secondary).copyWith(
                        foregroundColor:
                        const WidgetStatePropertyAll(AppTheme.primary),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  ElevatedButton.icon(
                    onPressed: _completing ? null : () => _markComplete(job),
                    icon: _completing
                        ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                        : const Icon(Icons.task_alt_rounded),
                    label: Text(
                      _completing
                          ? l10n.jobCompleting
                          : l10n.jobCompleteButton,
                    ),
                    style: _btnStyle(AppTheme.success),
                  ),
                  const SizedBox(height: 10),
                ],
                if (job.canReview) ...[
                  ElevatedButton.icon(
                    onPressed: () => _openReview(job),
                    icon: const Icon(Icons.star_rounded),
                    label: Text(l10n.rateThisJob),
                    style: _btnStyle(AppTheme.secondary).copyWith(
                      foregroundColor:
                      const WidgetStatePropertyAll(AppTheme.primary),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (!job.isCompleted && job.technicianUserId != 0)
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pushNamed(
                        context,
                        AppRoutes.chatScreen,
                        arguments: job.technicianUserId,
                      );
                    },
                    icon: const Icon(Icons.chat_bubble_outline_rounded),
                    label: Text(
                      l10n.chatToGetContact,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: _btnStyle(AppTheme.accent),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  ButtonStyle _btnStyle(Color bg) => ElevatedButton.styleFrom(
    backgroundColor: bg,
    foregroundColor: Colors.white,
    elevation: 0,
    padding: const EdgeInsets.symmetric(vertical: 14),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    ),
  );

  Widget _card({required Widget child, required ThemeData theme}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: child,
  );

  Widget _row(IconData icon, String text, ThemeData theme, {String? label}) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 16,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: 13.5,
                  fontFamily: theme.textTheme.bodyMedium?.fontFamily,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                ),
                children: [
                  if (label != null)
                    TextSpan(
                      text: '$label: ',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.55),
                      ),
                    ),
                  TextSpan(text: text),
                ],
              ),
            ),
          ),
        ],
      );

  Widget _pill(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    ),
  );
}