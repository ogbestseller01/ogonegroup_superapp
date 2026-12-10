// lib/screens/jobs/ticket_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ticket.dart';
import '../../providers/job_provider.dart';
import '../../services/api_service.dart';

String _formatDateTime(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(l.day)}/${two(l.month)}/${l.year} ${two(l.hour)}:${two(l.minute)}';
}

/// Ticket by id. Back arrow / "Back to jobs" return to the Jobs section.
class TicketDetailScreen extends StatefulWidget {
  const TicketDetailScreen({super.key, required this.ticketId, this.jobId});

  final int ticketId;
  final int? jobId;

  /// Accepts an int (ticket id) or {'ticketId': int, 'jobId': int}.
  static Widget fromArguments(Object? args) {
    if (args is Map) {
      return TicketDetailScreen(
        ticketId: int.tryParse('${args['ticketId']}') ?? 0,
        jobId: int.tryParse('${args['jobId']}'),
      );
    }
    return TicketDetailScreen(ticketId: int.tryParse('$args') ?? 0);
  }

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen> {
  final ApiService _api = ApiService();

  Ticket? _ticket;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Ticket already inside the cached job (instant display, offline fallback).
  Ticket? _cachedTicket() {
    if (widget.jobId == null) return null;
    final job = context.read<JobProvider>().getJobById(widget.jobId!);
    final t = job?.ticket;
    if (t == null || t.id != widget.ticketId) return null;
    return t.copyWith(
      technicianName: t.technicianName ?? job!.technicianName,
      jobNumber: t.jobNumber ?? job!.jobNumber,
    );
  }

  Future<void> _load() async {
    final cached = _cachedTicket();
    setState(() {
      _loading = true;
      _error = null;
      _ticket ??= cached;
    });

    if (widget.ticketId <= 0) {
      setState(() => _loading = false);
      return;
    }

    try {
      final res = await _api.getTicket(widget.ticketId);
      if (!mounted) return;

      if (res.success && res.data is Map) {
        final raw = Map<String, dynamic>.from(res.data as Map);
        final map = raw['ticket'] is Map
            ? Map<String, dynamic>.from(raw['ticket'] as Map)
            : raw;
        final fresh = Ticket.fromJson(map);
        setState(() {
          _ticket = fresh.copyWith(
            technicianName: fresh.technicianName ?? cached?.technicianName,
            jobNumber: fresh.jobNumber ?? cached?.jobNumber,
          );
        });
      } else {
        setState(() => _error = res.message);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goBack() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      nav.pushReplacementNamed(AppRoutes.jobs);
    }
  }

  /// Pops back to the Jobs screen if it is on the stack, otherwise opens it.
  void _backToJobs() {
    final nav = Navigator.of(context);
    var found = false;
    nav.popUntil((route) {
      if (route.settings.name == AppRoutes.jobs) {
        found = true;
        return true;
      }
      return route.isFirst;
    });
    if (!found) nav.pushNamed(AppRoutes.jobs);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final ticket = _ticket;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: _goBack,
        ),
        title: Text(
          l10n.ticketDetailsTitle,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            tooltip: l10n.refresh,
            onPressed: _loading ? null : _load,
          ),
        ],
        bottom: (_loading && ticket != null)
            ? const PreferredSize(
          preferredSize: Size.fromHeight(3),
          child: LinearProgressIndicator(
            minHeight: 3,
            backgroundColor: Colors.white24,
            color: AppTheme.secondary,
          ),
        )
            : null,
      ),
      body: ticket == null
          ? Center(
        child: _loading
            ? const CircularProgressIndicator(color: AppTheme.primary)
            : Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.confirmation_number_outlined,
                  size: 56,
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: 0.3)),
              const SizedBox(height: 12),
              Text(
                _error ?? l10n.failedToSubmit,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: Text(l10n.retry)),
              TextButton(
                  onPressed: _backToJobs, child: Text(l10n.backToJobs)),
            ],
          ),
        ),
      )
          : RefreshIndicator(
        onRefresh: _load,
        color: AppTheme.primary,
        child: Center(
          child: ConstrainedBox(
            constraints:
            BoxConstraints(maxWidth: wide ? 720 : double.infinity),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                _card(
                  theme,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ticket.title,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _pill(ticket.statusLabel, ticket.statusColor),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (ticket.ticketNumber.isNotEmpty) ...[
                        _row(theme, Icons.confirmation_number_outlined,
                            ticket.ticketNumber,
                            label: l10n.ticketLabel),
                        const SizedBox(height: 8),
                      ],
                      if ((ticket.jobNumber ?? '').isNotEmpty) ...[
                        _row(theme, Icons.tag_rounded, ticket.jobNumber!,
                            label: l10n.jobNumberLabel),
                        const SizedBox(height: 8),
                      ],
                      if ((ticket.technicianName ?? '').isNotEmpty) ...[
                        _row(theme, Icons.handyman_rounded,
                            ticket.technicianName!,
                            label: l10n.fundiNameLabel),
                        const SizedBox(height: 8),
                      ],
                      _row(theme, Icons.schedule_rounded,
                          '${l10n.createdOn} ${_formatDateTime(ticket.createdAt)}'),
                      if (ticket.isCompleted) ...[
                        const SizedBox(height: 8),
                        _row(theme, Icons.check_circle_outline_rounded,
                            '${l10n.completedOnLabel} ${_formatDateTime(ticket.completedAt)}'),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _card(
                  theme,
                  Column(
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
                        (ticket.description ?? '').trim().isEmpty
                            ? '—'
                            : ticket.description!.trim(),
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
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _backToJobs,
                  icon: const Icon(Icons.work_outline_rounded),
                  label: Text(l10n.backToJobs),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primary,
                    minimumSize: const Size.fromHeight(50),
                    side: BorderSide(
                        color: AppTheme.primary.withValues(alpha: 0.35)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(ThemeData theme, Widget child) => Container(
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

  Widget _row(ThemeData theme, IconData icon, String text, {String? label}) {
    final c = theme.colorScheme.onSurface;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: c.withValues(alpha: 0.55)),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: 13.5,
                fontFamily: theme.textTheme.bodyMedium?.fontFamily,
                color: c.withValues(alpha: 0.8),
              ),
              children: [
                if (label != null)
                  TextSpan(
                    text: '$label: ',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: c.withValues(alpha: 0.55),
                    ),
                  ),
                TextSpan(text: text),
              ],
            ),
          ),
        ),
      ],
    );
  }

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