// lib/screens/jobs/jobs_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/job.dart';
import '../../providers/job_provider.dart';
import '../../widgets/pay_job_dialog.dart';
import 'confirm_completion_modal.dart';
import 'confirm_completion_prompt_modal.dart';
import 'job_card.dart';
import 'job_review_sheet.dart';

class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key});

  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  bool _initialLoadDone = false;
  int? _sendingJobId; // job whose SMS code is being sent

  // ── Filter state ──────────────────────────────────────────
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _statusFilter; // null = All

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await context.read<JobProvider>().loadJobs();
      if (mounted) setState(() => _initialLoadDone = true);
    });
    _searchController.addListener(() {
      setState(() => _searchQuery = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _handleBack() {
    final navigator = Navigator.of(context);

    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushNamedAndRemoveUntil(
        AppRoutes.home,
            (route) => false,
      );
    }
  }

  void _openChat(Job job) {
    if (job.technicianUserId == 0) return;
    Navigator.pushNamed(
      context,
      AppRoutes.chatScreen,
      arguments: job.technicianUserId,
    );
  }

  void _openJob(Job job) {
    Navigator.pushNamed(context, AppRoutes.jobDetail, arguments: job.id);
  }

  Future<void> _rate(Job job) async {
    final submitted = await showJobReviewSheet(context, job);
    if (submitted == true && mounted) {
      await context.read<JobProvider>().refreshJob(job.id);
    }
  }

  void _snack(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        backgroundColor: error ? AppTheme.error : AppTheme.success,
      ));
  }

  // Same flow as JobDetailScreen: prompt → send SMS → enter code → review.
  Future<void> _markComplete(Job job) async {
    if (_sendingJobId != null) return;
    final l10n = AppLocalizations.of(context)!;

    final shouldSend = await ConfirmCompletionPromptModal.show(context);
    if (shouldSend != true || !mounted || _sendingJobId != null) return;

    final provider = context.read<JobProvider>();
    setState(() => _sendingJobId = job.id);

    final sent = await provider.requestCompletion(job.id);
    if (!mounted) return;
    setState(() => _sendingJobId = null);

    if (!sent) {
      _snack(provider.error ?? l10n.couldNotSendSms, error: true);
      return;
    }

    final done = await ConfirmCompletionModal.show(context, job.id);
    if (done != true || !mounted) return;

    // ─────────────────────────────────────────────────────────
    // AUTOMATIC PAYMENT LOGIC
    // ─────────────────────────────────────────────────────────
    // Once the OTP is verified, the job is marked as completed.
    // We then show the message that payment was released automatically.
    _snack(l10n.jobCompletedSuccess);

    // Optional: If you have a provider method to trigger the automatic payout,
    // call it here before refreshing.
    // await provider.releasePayment(job.id);

    // Refresh the job to get its updated state (Completed + Paid)
    final updated = provider.getJobById(job.id);
    if (updated != null && updated.canReview) {
      await _rate(updated);
    }
  }

  Future<void> _refresh() => context.read<JobProvider>().loadJobs(silent: true);

  // ─────────────────────────────────────────────────────────────
  // Filtering helpers
  // ─────────────────────────────────────────────────────────────
  bool _matchesFilter(Job job) {
    if (_searchQuery.isNotEmpty) {
      final name = job.serviceName.toLowerCase();
      final tech = job.technicianName.toLowerCase();
      final desc = job.description.toLowerCase();
      final match = name.contains(_searchQuery) ||
          tech.contains(_searchQuery) ||
          desc.contains(_searchQuery);
      if (!match) return false;
    }
    if (_statusFilter != null && job.status != _statusFilter) {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<JobProvider>();
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final hPad = MediaQuery.of(context).size.width > 600 ? 28.0 : 16.0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(
            l10n.jobs,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          elevation: 0,
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
            onPressed: _handleBack,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              onPressed: () => provider.loadJobs(),
              tooltip: l10n.refresh,
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _refresh,
          color: AppTheme.primary,
          child: _body(provider, l10n, theme, hPad),
        ),
      ),
    );
  }

  Widget _body(
      JobProvider provider, AppLocalizations l10n, ThemeData theme, double hPad) {
    if (provider.jobs.isEmpty && (provider.isLoading || !_initialLoadDone)) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      );
    }

    if (provider.jobs.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          Icon(
            Icons.work_outline_rounded,
            size: 72,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              provider.error ?? l10n.noJobsYet,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              l10n.noJobsHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ),
        ],
      );
    }

    // ── Counts (from full list, not filtered) ─────────────────
    final allJobs = provider.jobs;
    final total = allJobs.length;
    final pendingCount = allJobs.where((j) => j.isPending).length;
    final inProgressCount = allJobs.where((j) => j.isOnProgress).length;

    // ── Filtered list ────────────────────────────────────────
    final filtered = allJobs.where(_matchesFilter).toList();
    final active = filtered.where((j) => !j.isCompleted).toList();
    final done = filtered.where((j) => j.isCompleted).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 28),
      children: [
        _searchBar(theme, l10n),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _chip(null, l10n.allLabel),
              const SizedBox(width: 8),
              _chip(Job.pendingStatus, l10n.statusPending),
              const SizedBox(width: 8),
              _chip(Job.onProgressStatus, l10n.statusInProgress),
              const SizedBox(width: 8),
              _chip(Job.completedStatus, l10n.statusCompleted),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _statCard(
                icon: Icons.list_alt_rounded,
                iconColor: AppTheme.primary,
                value: total,
                label: l10n.statTotal,
                theme: theme,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statCard(
                icon: Icons.hourglass_empty_rounded,
                iconColor: AppTheme.accent,
                value: pendingCount,
                label: l10n.statusPending,
                theme: theme,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statCard(
                icon: Icons.check_circle_outline_rounded,
                iconColor: AppTheme.success,
                value: inProgressCount,
                label: l10n.statusInProgress,
                theme: theme,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),

        if (filtered.isEmpty) ...[
          const SizedBox(height: 40),
          Icon(
            Icons.filter_alt_off_rounded,
            size: 56,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              l10n.noJobsMatchFilter,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],

        if (active.isNotEmpty) ...[
          _sectionTitle(l10n.activeJobs, active.length, theme),
          const SizedBox(height: 10),
          ...active.map((j) => _jobCard(j)),
        ],
        if (done.isNotEmpty) ...[
          if (active.isNotEmpty) const SizedBox(height: 8),
          _sectionTitle(l10n.completedJobs, done.length, theme),
          const SizedBox(height: 10),
          ...done.map((j) => _jobCard(j)),
        ],
      ],
    );
  }

  Widget _searchBar(ThemeData theme, AppLocalizations l10n) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: l10n.filterByFundiOrService,
          hintStyle: TextStyle(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
            fontSize: 14,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
          ),
          suffixIcon: _searchQuery.isEmpty
              ? null
              : IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: () => _searchController.clear(),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Colors.transparent,
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        ),
        style: TextStyle(
          fontSize: 14,
          color: theme.colorScheme.onSurface,
        ),
      ),
    );
  }

  Widget _chip(String? key, String label) {
    final selected = _statusFilter == key;
    return GestureDetector(
      onTap: () => setState(() => _statusFilter = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected
                ? AppTheme.primary
                : AppTheme.primary.withValues(alpha: 0.25),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.primary,
          ),
        ),
      ),
    );
  }

  Widget _statCard({
    required IconData icon,
    required Color iconColor,
    required int value,
    required String label,
    required ThemeData theme,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(height: 8),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, int count, ThemeData theme) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _jobCard(Job job) {
    return JobCard(
      key: ValueKey(job.id),
      job: job,
      sending: _sendingJobId == job.id,
      onOpen: () => _openJob(job),
      onChat: () => _openChat(job),
      onRate: () => _rate(job),
      onConfirm: _sendingJobId == null ? () => _markComplete(job) : null,
      onPay: () => showPayJobDialog(context),
    );
  }
}