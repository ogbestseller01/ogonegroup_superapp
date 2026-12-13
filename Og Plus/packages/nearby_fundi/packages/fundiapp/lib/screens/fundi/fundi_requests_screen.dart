// FILE: lib/screens/fundi/fundi_requests_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../models/job.dart';
import '../../models/request.dart';
import '../../providers/auth_provider.dart';
import '../../providers/request_provider.dart';
import '../../providers/job_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../config/app_theme.dart';
import 'components/job_details_sheet.dart';
import 'components/seen_jobs_store.dart';
import 'journey/customer_place_row.dart'; // Place where the customer booked
import 'fundi_home_screen.dart'; // for FundiHomeScreenState

class FundiRequestsScreen extends StatefulWidget {
  const FundiRequestsScreen({super.key});

  @override
  State<FundiRequestsScreen> createState() => _FundiRequestsScreenState();
}

class _FundiRequestsScreenState extends State<FundiRequestsScreen> {
  final TextEditingController _filterController = TextEditingController();
  String _filterQuery = '';
  String? _selectedStatusFilter; // null = All

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<RequestProvider>().loadMyRequests();
    });
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  List<ServiceRequest> get _filteredRequests {
    final requests = context.read<RequestProvider>().requests;
    var filtered = requests;

    if (_selectedStatusFilter != null) {
      filtered =
          filtered.where((r) => r.status == _selectedStatusFilter).toList();
    }

    if (_filterQuery.isNotEmpty) {
      final query = _filterQuery.toLowerCase();
      filtered = filtered.where((r) {
        return r.customerName.toLowerCase().contains(query) ||
            r.serviceName.toLowerCase().contains(query) ||
            r.description.toLowerCase().contains(query);
      }).toList();
    }

    return filtered;
  }

  // ─── Helpers ────────────────────────────────────────────────────────────
  double _hPad(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 360 ? 12.0 : 16.0;

  Color _accent(bool isDark) => isDark ? AppTheme.secondary : AppTheme.primary;
  Color _cardBg(bool isDark) => isDark ? AppTheme.darkSurface : Colors.white;
  Color _cardBorder(bool isDark) =>
      isDark ? AppTheme.darkBorder : AppTheme.borderLight.withOpacity(0.30);
  Color _ink(bool isDark) => isDark ? Colors.white : AppTheme.primary;
  Color _muted(bool isDark) =>
      isDark ? AppTheme.darkTextSecondary : AppTheme.greyText;

  Color _statusColor(String status, bool isDark) {
    switch (status) {
      case 'accepted':
        return _accent(isDark);
      case 'rejected':
      case 'cancelled':
        return AppTheme.error;
      case 'pending':
      default:
        return AppTheme.warning;
    }
  }

  Color _statusBgColor(String status, bool isDark) =>
      _statusColor(status, isDark).withOpacity(0.14);

  IconData _statusIcon(String status) {
    switch (status) {
      case 'accepted':
        return Icons.check_circle_outline_rounded;
      case 'rejected':
        return Icons.cancel_outlined;
      case 'cancelled':
        return Icons.do_not_disturb_on_outlined;
      case 'pending':
      default:
        return Icons.hourglass_empty_rounded;
    }
  }

  String _getStatusLabel(String status, AppLocalizations l10n) {
    switch (status) {
      case 'pending':
        return l10n.statusPending;
      case 'accepted':
        return l10n.statusAccepted;
      case 'rejected':
        return l10n.statusRejected;
      case 'cancelled':
        return l10n.statusCancelled;
      default:
        return status.toUpperCase();
    }
  }

  DateTime _toEAT(DateTime dateTime) {
    return dateTime.toUtc().add(const Duration(hours: 3));
  }

  String _formatRequestDate(DateTime dateTime) {
    final eat = _toEAT(dateTime);
    final day = eat.day.toString().padLeft(2, '0');
    final month = eat.month.toString().padLeft(2, '0');
    final year = eat.year.toString();
    final hour = eat.hour.toString().padLeft(2, '0');
    final minute = eat.minute.toString().padLeft(2, '0');
    return '$day/$month/$year • $hour:$minute';
  }

  // ─── Back to Home tab ───────────────────────────────────────────────────
  void _goBackToHome() {
    final home = context.findAncestorStateOfType<FundiHomeScreenState>();
    if (home != null) {
      home.navigateToTab(0); // same screen, no reload, no new requests
    } else {
      // Opened outside the home shell (fallback).
      Navigator.pushReplacementNamed(context, AppRoutes.home);
    }
  }

  // ─── ACCEPT / REJECT ────────────────────────────────────────────────────
  Future<void> _answerRequest(
      ServiceRequest request, {
        required bool accept,
      }) async {
    final tag = accept ? 'ACCEPT' : 'REJECT';
    final l10n = AppLocalizations.of(context)!;
    final provider = context.read<RequestProvider>();
    final jobs = context.read<JobProvider>();

    debugPrint('🟡 [$tag] tapped → request #${request.id} '
        'status=${request.status} acting=${provider.isActing(request.id)}');

    if (provider.isActing(request.id)) {
      debugPrint('⚠️ [$tag] ignored: request #${request.id} already in flight');
      return;
    }

    final success = accept
        ? await provider.acceptRequest(request.id)
        : await provider.rejectRequest(request.id);

    debugPrint('${success ? '🟢' : '🔴'} [$tag] request #${request.id} '
        'result success=$success error=${provider.error}');

    if (!mounted) {
      debugPrint('⚠️ [$tag] screen no longer mounted, skipping UI feedback');
      return;
    }

    if (success && accept) {
      debugPrint('🟢 [ACCEPT] refreshing jobs (job auto-created by the server)');
      await jobs.loadJobs(silent: true);
      if (!mounted) return;
    }

    _showSnack(
      context,
      success
          ? (accept ? l10n.requestAccepted : l10n.requestRejected)
          : (provider.error ??
          (accept ? l10n.failedToAccept : l10n.failedToReject)),
      isError: !success,
    );
  }

  // ─── Job ────────────────────────────────────────────────────────────────
  bool _openingJob = false;

  Future<void> _openJob(ServiceRequest request) async {
    final jobId = request.jobId;
    debugPrint('🟡 [VIEW JOB] request #${request.id} jobId=$jobId '
        'jobNumber=${request.jobNumber}');
    if (jobId == null || _openingJob) return;

    _openingJob = true;
    final l10n = AppLocalizations.of(context)!;
    final jobProvider = context.read<JobProvider>();
    final userId = context.read<AuthProvider>().user?.id ?? 0;

    try {
      // 1) already loaded on the dashboard?
      WorkJob? job;
      for (final j in jobProvider.jobs) {
        if (j.id == jobId) {
          job = j;
          break;
        }
      }

      // 2) otherwise fetch it by id
      job ??= await jobProvider.fetchJob(jobId);
      if (!mounted) return;

      if (job == null) {
        _showSnack(context, l10n.jobsLoadFailed, isError: true);
        return;
      }

      // Opening it here counts as "seen" (removes the NEW pill on Home).
      await SeenJobsStore(userId).markSeen(jobId);
      if (!mounted) return;

      await JobDetailsSheet.show(context, job);
    } finally {
      _openingJob = false;
    }
  }

  void _showSnack(BuildContext context, String message, {bool isError = false}) {
    final theme = Theme.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.error : theme.colorScheme.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(12),
      ),
    );
  }

  // ─── BUILD ──────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequestProvider>();
    final filteredRequests = _filteredRequests;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 0.85,
      maxScaleFactor: 1.25,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildTitleRow(context, provider, l10n, isDark),
              Expanded(
                child: provider.isLoading && provider.requests.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : Column(
                  children: [
                    _buildSearchAndFilter(context, theme, isDark),
                    _buildStatsBar(context, provider, isDark),
                    Expanded(
                      child: _buildRequestList(
                        context,
                        provider,
                        filteredRequests,
                        l10n,
                        theme,
                        isDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── TITLE ROW ──────────────────────────────────────────────────────────
  Widget _buildTitleRow(
      BuildContext context,
      RequestProvider provider,
      AppLocalizations l10n,
      bool isDark,
      ) {
    final h = _hPad(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(h, 12, h, 4),
      child: Row(
        children: [
          Tooltip(
            message: l10n.back,
            child: Material(
              color: _accent(isDark).withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _goBackToHome,
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: _accent(isDark),
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 4,
            height: 24,
            decoration: BoxDecoration(
              color: AppTheme.secondary,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.requests,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                inherit: true,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: _ink(isDark),
              ),
            ),
          ),
          Tooltip(
            message: l10n.refresh,
            child: Material(
              color: _accent(isDark).withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => provider.refresh(),
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: Icon(
                    Icons.refresh_rounded,
                    color: _accent(isDark),
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── SEARCH & FILTER ────────────────────────────────────────────────────
  Widget _buildSearchAndFilter(
      BuildContext context, ThemeData theme, bool isDark) {
    final l10n = AppLocalizations.of(context)!;
    final h = _hPad(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(h, 12, h, 8),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: _cardBg(isDark),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _cardBorder(isDark)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: TextField(
              controller: _filterController,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: _ink(isDark),
                fontWeight: FontWeight.w600,
              ),
              cursorColor: _accent(isDark),
              decoration: InputDecoration(
                hintText: l10n.filterByCustomerService,
                hintStyle:
                theme.textTheme.bodySmall?.copyWith(color: _muted(isDark)),
                prefixIcon: Icon(Icons.search_rounded, color: _accent(isDark)),
                suffixIcon: _filterQuery.isNotEmpty
                    ? IconButton(
                  icon: Icon(Icons.clear_rounded, color: _muted(isDark)),
                  onPressed: () {
                    _filterController.clear();
                    setState(() => _filterQuery = '');
                  },
                )
                    : null,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding:
                const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
              ),
              onChanged: (value) => setState(() => _filterQuery = value),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildFilterChip(l10n.filterAll, null, theme, isDark),
                const SizedBox(width: 8),
                _buildFilterChip(
                    l10n.statusPending, 'pending', theme, isDark),
                const SizedBox(width: 8),
                _buildFilterChip(
                    l10n.statusAccepted, 'accepted', theme, isDark),
                const SizedBox(width: 8),
                _buildFilterChip(
                    l10n.statusRejected, 'rejected', theme, isDark),
                const SizedBox(width: 8),
                _buildFilterChip(
                    l10n.statusCancelled, 'cancelled', theme, isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
      String label, String? value, ThemeData theme, bool isDark) {
    final isSelected = _selectedStatusFilter == value;
    final selectedBg = isDark ? AppTheme.secondary : AppTheme.primary;
    final selectedFg = isDark ? AppTheme.primary : Colors.white;

    return GestureDetector(
      onTap: () =>
          setState(() => _selectedStatusFilter = isSelected ? null : value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? selectedBg : _cardBg(isDark),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: isSelected ? selectedBg : _cardBorder(isDark)),
          boxShadow: isSelected
              ? [
            BoxShadow(
                color: selectedBg.withOpacity(0.28),
                blurRadius: 10,
                offset: const Offset(0, 3))
          ]
              : null,
        ),
        child: Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: isSelected ? selectedFg : _ink(isDark),
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // ─── STATS BAR ──────────────────────────────────────────────────────────
  Widget _buildStatsBar(
      BuildContext context, RequestProvider provider, bool isDark) {
    final h = _hPad(context);
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: h, vertical: 8),
      child: Row(
        children: [
          _buildStatCard(l10n.statTotal, provider.totalCount, _ink(isDark),
              isDark,
              icon: Icons.list_alt_rounded),
          const SizedBox(width: 8),
          _buildStatCard(
              l10n.statPending, provider.pendingCount, AppTheme.warning, isDark,
              icon: Icons.hourglass_empty_rounded),
          const SizedBox(width: 8),
          _buildStatCard(
              l10n.statAccepted, provider.acceptedCount, _accent(isDark), isDark,
              icon: Icons.check_circle_outline_rounded),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, int count, Color color, bool isDark,
      {required IconData icon}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        decoration: BoxDecoration(
          color: _cardBg(isDark),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _cardBorder(isDark)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.22 : 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color.withOpacity(0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(height: 6),
            Text(
              '$count',
              style: TextStyle(
                inherit: true,
                color: _ink(isDark),
                fontSize: 17,
                height: 1.0,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  inherit: true,
                  color: _muted(isDark),
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── REQUEST LIST ──────────────────────────────────────────────────────
  Widget _buildRequestList(
      BuildContext context,
      RequestProvider provider,
      List<ServiceRequest> requests,
      AppLocalizations l10n,
      ThemeData theme,
      bool isDark,
      ) {
    if (provider.requests.isEmpty) {
      return _buildEmptyState(
          icon: Icons.inbox_outlined, text: l10n.noRequests, isDark: isDark);
    }

    if (requests.isEmpty) {
      return _buildEmptyState(
          icon: Icons.search_off_rounded,
          text: l10n.noMatchingRequests,
          isDark: isDark);
    }

    return RefreshIndicator(
      onRefresh: () => provider.refresh(),
      child: LayoutBuilder(
        builder: (context, c) {
          final h = _hPad(context);
          final wide = c.maxWidth >= 640;
          const spacing = 12.0;
          final itemW = (c.maxWidth - 2 * h - spacing) / 2;

          final cards = requests
              .map((r) => _buildRequestCard(context, r, l10n, theme, isDark))
              .toList();

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(h, 6, h, 28),
            children: [
              if (wide)
                Wrap(
                  spacing: spacing,
                  children: cards
                      .map((card) => SizedBox(width: itemW, child: card))
                      .toList(),
                )
              else
                ...cards,
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(
      {required IconData icon, required String text, required bool isDark}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              color: _cardBg(isDark),
              shape: BoxShape.circle,
              border: Border.all(color: _cardBorder(isDark)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(icon, size: 44, color: _muted(isDark)),
          ),
          const SizedBox(height: 18),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              inherit: true,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _ink(isDark),
            ),
          ),
        ],
      ),
    );
  }

  // ─── REQUEST CARD ──────────────────────────────────────────────────────
  Widget _buildRequestCard(
      BuildContext context,
      ServiceRequest request,
      AppLocalizations l10n,
      ThemeData theme,
      bool isDark,
      ) {
    final isPending = request.isPending;
    final isAccepted = request.isAccepted;
    final isRejectedOrCancelled = request.isRejected || request.isCancelled;

    final createdDate = _formatRequestDate(request.createdAt);
    final statusColor = _statusColor(request.status, isDark);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _cardBg(isDark),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _cardBorder(isDark)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.28 : 0.07),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _statusBgColor(request.status, isDark),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(_statusIcon(request.status),
                      color: statusColor, size: 23),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: RichText(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 16,
                        fontFamily: 'Roboto', // Ensure this matches your app font
                        color: _ink(isDark),
                      ),
                      children: [
                        TextSpan(
                          text: '${l10n.serviceLabel}: ',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _ink(isDark).withOpacity(0.6),
                          ),
                        ),
                        TextSpan(
                          text: request.serviceName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _statusBgColor(request.status, isDark),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _getStatusLabel(request.status, l10n).toUpperCase(),
                    style: TextStyle(
                      inherit: true,
                      color: statusColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Customer
            Row(
              children: [
                Icon(Icons.person_outline_rounded,
                    size: 16, color: _muted(isDark)),
                const SizedBox(width: 8),
                Expanded(
                  child: RichText(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 14,
                        fontFamily: 'Roboto', // Ensure this matches your app font
                        color: _ink(isDark),
                      ),
                      children: [
                        TextSpan(
                          text: '${l10n.customerLabel}: ',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _ink(isDark).withOpacity(0.6),
                          ),
                        ),
                        TextSpan(
                          text: request.customerName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Description
            Container(
              width: double.infinity,
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withOpacity(0.04)
                    : AppTheme.navy50.withOpacity(0.6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${l10n.descriptionLabel}:',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _muted(isDark),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    request.description,
                    style: TextStyle(
                      inherit: true,
                      fontSize: 13,
                      color: isDark
                          ? Colors.white.withOpacity(0.78)
                          : AppTheme.primary.withOpacity(0.78),
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // ─── Place where the customer booked ────────────────────────
            // Shows the customer's booking point (place name) for
            // pending + accepted requests. Hidden for rejected/cancelled.
            if ((isPending || isAccepted) && request.hasBookingLocation) ...[
              CustomerPlaceRow(
                requestId: request.id,
                ink: _ink(isDark),
                labelColor: _muted(isDark),
              ),
              const SizedBox(height: 8),
            ],

            // Date
            Row(
              children: [
                Icon(Icons.access_time_rounded,
                    size: 14, color: _muted(isDark)),
                const SizedBox(width: 6),
                Text(
                  createdDate,
                  style: TextStyle(
                    inherit: true,
                    color: _muted(isDark),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),

            // Job auto-created on accept
            if (isAccepted && request.hasJob && request.jobNumber != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.work_outline_rounded,
                      size: 14, color: _accent(isDark)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: RichText(
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 11.5,
                          fontFamily: 'Roboto', // Ensure this matches your app font
                          color: _accent(isDark),
                        ),
                        children: [
                          TextSpan(
                            text: '${l10n.jobNumberLabel}: ',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          TextSpan(
                            text: request.jobNumber!,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (request.jobStatus != null) ...[
                            const TextSpan(text: ' • '),
                            TextSpan(
                              text: request.jobStatus!,
                              style: const TextStyle(fontWeight: FontWeight.w500),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],

            // Actions
            if (isPending ||
                isRejectedOrCancelled ||
                (isAccepted && request.hasJob && request.jobId != null))
              const SizedBox(height: 16),
            if (isPending) _buildPendingActions(context, request, l10n),
            if (isAccepted && request.hasJob && request.jobId != null)
              _buildAcceptedActions(request, l10n),
            if (isRejectedOrCancelled)
              _buildRejectedActions(request, theme, isDark, l10n),
          ],
        ),
      ),
    );
  }

  // ─── ACTIONS ────────────────────────────────────────────────────────────
  Widget _buildPendingActions(
      BuildContext context, ServiceRequest request, AppLocalizations l10n) {
    final acting = context.read<RequestProvider>().isActing(request.id);

    return Row(
      children: [
        Expanded(
          child: _PrimaryButton(
            label: l10n.accept,
            color: AppTheme.primary,
            loading: acting,
            onPressed:
            acting ? null : () => _answerRequest(request, accept: true),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _PrimaryButton(
            label: l10n.reject,
            color: AppTheme.error,
            outlined: true,
            onPressed:
            acting ? null : () => _answerRequest(request, accept: false),
          ),
        ),
      ],
    );
  }

  Widget _buildAcceptedActions(
      ServiceRequest request, AppLocalizations l10n) {
    return SizedBox(
      width: double.infinity,
      child: _PrimaryButton(
        label: l10n.viewJob,
        color: AppTheme.primary,
        outlined: true,
        icon: Icons.work_outline_rounded,
        onPressed: () => _openJob(request),
      ),
    );
  }

  Widget _buildRejectedActions(
      ServiceRequest request, ThemeData theme, bool isDark,
      AppLocalizations l10n) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        color: AppTheme.error.withOpacity(0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.error.withOpacity(0.20)),
      ),
      child: Center(
        child: Text(
          request.isRejected
              ? l10n.requestRejectedBanner
              : l10n.requestCancelledBanner,
          style: TextStyle(
            inherit: true,
            fontSize: 12.5,
            color: AppTheme.error.withOpacity(isDark ? 0.9 : 0.8),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

// ─── PRIMARY BUTTON ──────────────────────────────────────────────────────
class _PrimaryButton extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final bool outlined;
  final bool loading;
  final VoidCallback? onPressed; // null = disabled

  const _PrimaryButton({
    required this.label,
    required this.color,
    required this.onPressed,
    this.icon,
    this.outlined = false,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final base =
    (color == AppTheme.primary && isDark) ? AppTheme.secondary : color;
    final onBase =
    base == AppTheme.secondary ? AppTheme.primary : Colors.white;

    final Widget child;
    if (loading) {
      child = SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          color: outlined ? base : onBase,
        ),
      );
    } else if (icon == null) {
      child = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    } else {
      child = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: outlined ? base : onBase),
          const SizedBox(width: 7),
          Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      );
    }

    final shape =
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(15));
    const padding = EdgeInsets.symmetric(vertical: 13, horizontal: 10);
    const textStyle =
    TextStyle(inherit: true, fontWeight: FontWeight.w700, fontSize: 13.5);
    const minSize = Size(0, 48);

    if (outlined) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: base,
          minimumSize: minSize,
          side: BorderSide(color: base.withOpacity(0.5)),
          shape: shape,
          padding: padding,
          textStyle: textStyle,
        ),
        child: child,
      );
    }

    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: base,
        foregroundColor: onBase,
        minimumSize: minSize,
        elevation: 0,
        shape: shape,
        padding: padding,
        textStyle: textStyle,
      ),
      child: child,
    );
  }
}