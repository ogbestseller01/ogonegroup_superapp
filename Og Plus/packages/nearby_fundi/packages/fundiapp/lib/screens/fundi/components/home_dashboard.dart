// lib/screens/fundi/components/home_dashboard.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/job.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../providers/job_provider.dart';
import '../../../providers/notification_provider.dart';
import '../../../providers/request_provider.dart';
import '../../../providers/ticket_provider.dart';
import '../../../widgets/work_status_widgets.dart';
import 'home_hero_card.dart';
import 'job_card.dart';
import 'job_count_cards.dart';
import 'job_details_sheet.dart';
import 'job_search_field.dart';
import 'job_ticket_actions.dart';
import 'responsive_columns.dart';
import 'section_title.dart';
import 'seen_jobs_store.dart';

/// Home tab: welcome card, "Jobs" title, job counters, search, list of jobs.
class HomeDashboard extends StatefulWidget {
  final VoidCallback onOpenRequests;
  final VoidCallback onOpenChat;

  const HomeDashboard({
    super.key,
    required this.onOpenRequests,
    required this.onOpenChat,
  });

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  static const _filters = ['all', 'pending', 'on-progress', 'completed'];

  final _searchController = TextEditingController();
  String _filter = 'all';
  String _query = '';

  /// Job ids the fundi already opened in detail (persisted per user).
  final Set<int> _seen = {};
  bool _seenLoaded = false;
  late final SeenJobsStore _store;

  @override
  void initState() {
    super.initState();
    final userId = context.read<AuthProvider>().user?.id ?? 0;
    _store = SeenJobsStore(userId);
    _loadSeen();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSeen() async {
    _seen.addAll(await _store.load());
    if (mounted) setState(() => _seenLoaded = true);
  }

  Future<void> _markSeen(int jobId) async {
    if (_seen.contains(jobId)) return;
    setState(() => _seen.add(jobId));
    await _store.markSeen(jobId);
  }

  /// A job is "new" until its details were opened. Finished jobs are never new.
  bool _isNew(WorkJob job) =>
      _seenLoaded && !job.isCompleted && !_seen.contains(job.id);

  Future<void> _refresh() async {
    await Future.wait([
      context.read<JobProvider>().loadJobs(),
      context.read<TicketProvider>().loadTickets(),
      context.read<RequestProvider>().loadMyRequests(),
      context.read<NotificationProvider>().loadNotifications(silent: true),
      context.read<ChatProvider>().refreshConversations(silent: true),
    ]);
    // Pick up jobs opened from the Requests tab.
    _seen.addAll(await _store.load());
    if (mounted) setState(() {});
  }

  void _openDetails(WorkJob job) {
    _markSeen(job.id); // removes the NEW pop
    JobDetailsSheet.show(context, job);
  }

  /// Greeting uses the **device's standard local time** (24-hour clock).
  /// No hardcoded UTC offset — respects whatever timezone the phone is set to.
  ///
  /// Buckets:
  ///   05:00 – 11:59  →  Good morning
  ///   12:00 – 16:59  →  Good afternoon   (noon is 12:00, folded here)
  ///   17:00 – 20:59  →  Good evening
  ///   21:00 – 04:59  →  Good night
  String _greeting(AppLocalizations l10n) {
    final hour = DateTime.now().hour; // 0–23, device local standard time

    if (hour >= 21 || hour < 5) return l10n.goodNight;
    if (hour < 12) return l10n.goodMorning;
    if (hour < 17) return l10n.goodAfternoon;
    return l10n.goodEvening;
  }

  bool _matches(WorkJob j, String q) {
    bool has(String? v) => (v ?? '').toLowerCase().contains(q);
    return has(j.jobNumber) ||
        has(j.customerName) ||
        has(j.serviceName) ||
        has(j.categoryName) ||
        has(j.description) ||
        j.tickets.any((t) => has(t.ticketNumber) || has(t.title));
  }

  List<WorkJob> _apply(List<WorkJob> all) {
    final q = _query.trim().toLowerCase();
    return all.where((j) {
      if (_filter != 'all' && j.status != _filter) return false;
      return q.isEmpty || _matches(j, q);
    }).toList();
  }

  Widget _buildJobs(JobProvider provider, List<WorkJob> visible) {
    final l10n = AppLocalizations.of(context)!;
    final all = provider.jobs;

    if (provider.isLoading && all.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
      );
    }

    if (provider.error != null && all.isEmpty) {
      return WorkEmptyState(
        icon: Icons.error_outline_rounded,
        message: l10n.jobsLoadFailed,
        onRetry: provider.loadJobs,
      );
    }

    if (visible.isEmpty) {
      return WorkEmptyState(
        icon: all.isEmpty
            ? Icons.work_outline_rounded
            : Icons.search_off_rounded,
        message: all.isEmpty ? l10n.noJobsYet : l10n.noJobsFound,
      );
    }

    return ResponsiveColumns(
      children: [
        for (final job in visible)
          JobCard(
            key: ValueKey(job.id),
            job: job,
            isNew: _isNew(job),
            onDetails: () => _openDetails(job),
            onTicket: () => openJobTicket(context, job),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isTablet = MediaQuery.sizeOf(context).width >= 600;

    final user = context.watch<AuthProvider>().user;
    final jobProvider = context.watch<JobProvider>();
    context.watch<TicketProvider>(); // rebuild when tickets change
    final pendingCount = context.watch<RequestProvider>().pendingCount;
    final unreadChats = context.watch<ChatProvider>().totalUnread;

    final name = user?.name ?? l10n.homeDefaultName;
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'F';

    final allJobs = jobProvider.jobs;
    final visible = _apply(allJobs);

    final counts = <String, int>{
      'all': allJobs.length,
      for (final s in _filters.skip(1)) s: jobProvider.countByStatus(s),
    };

    final labels = <String, String>{
      'all': l10n.filterAll,
      'pending': l10n.statusPending,
      'on-progress': l10n.jobStatusOnProgress,
      'completed': l10n.jobStatusCompleted,
    };

    final hPad = isTablet ? 24.0 : 16.0;

    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 32),
        children: [
          HomeHeroCard(
            name: name,
            initial: initial,
            greeting: _greeting(l10n),
            pendingText:
            pendingCount > 0 ? l10n.pendingCount(pendingCount) : null,
            unreadChats: unreadChats,
            onChatTap: widget.onOpenChat,
            onPendingTap: widget.onOpenRequests,
            isTablet: isTablet,
          ),
          const SizedBox(height: 22),
          SectionTitle(title: l10n.jobsSectionTitle),
          const SizedBox(height: 12),
          JobCountCards(
            filters: _filters,
            counts: counts,
            labels: labels,
            selected: _filter,
            onSelected: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 14),
          JobSearchField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            onClear: () {
              _searchController.clear();
              setState(() => _query = '');
            },
          ),
          const SizedBox(height: 16),
          _buildJobs(jobProvider, visible),
        ],
      ),
    );
  }
}