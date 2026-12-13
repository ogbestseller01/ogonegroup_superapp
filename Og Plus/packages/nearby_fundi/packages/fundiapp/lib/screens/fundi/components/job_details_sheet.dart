// lib/screens/fundi/components/job_details_sheet.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/job.dart';
import '../../../providers/job_provider.dart';
import '../../../widgets/work_status_widgets.dart';
import '../../tickets/ticket_detail_screen.dart';
import 'fundi_ui_helpers.dart';
import 'job_status_badge.dart';

/// Responsive job details (bottom sheet on phones, centered on tablets).
class JobDetailsSheet extends StatefulWidget {
  final WorkJob job;
  final ScrollController controller;

  const JobDetailsSheet({
    super.key,
    required this.job,
    required this.controller,
  });

  static Future<void> show(BuildContext context, WorkJob job) {
    return showModalBottomSheet<void>(
      context: context,
      // Stay inside FundiApp's navigator so its providers, theme and
      // translations remain available when embedded in the host app.
      useRootNavigator: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, controller) =>
            JobDetailsSheet(job: job, controller: controller),
      ),
    );
  }

  @override
  State<JobDetailsSheet> createState() => _JobDetailsSheetState();
}

class _JobDetailsSheetState extends State<JobDetailsSheet> {
  late WorkJob _job;

  @override
  void initState() {
    super.initState();
    _job = widget.job;
  }

  Future<void> _refresh() async {
    final fresh = await context.read<JobProvider>().fetchJob(_job.id);
    if (fresh != null && mounted) setState(() => _job = fresh);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;
    final ink = fundiInk(isDark);
    final labelColor = ink.withValues(alpha: 0.6);
    final statusColor = workStatusColor(_job.status);
    final description = _job.description?.trim() ?? '';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark
            ? AppTheme.darkBackground
            : Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // ── Title bar ───────────────────────────
          Container(
            width: double.infinity,
            color: AppTheme.primary,
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 8),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.jobDetails,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.jobDialogClose,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              color: AppTheme.primary,
              onRefresh: _refresh,
              child: ListView(
                controller: widget.controller,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  // ── Summary ───────────────────────────
                  WorkCard(
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            workStatusIcon(_job.status),
                            color: statusColor,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.jobNumberLabel,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: labelColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _job.jobNumber,
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: ink,
                                ),
                              ),
                              if (_job.serviceName != null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  _job.serviceName!,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: ink.withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        JobStatusBadge(status: _job.status),
                      ],
                    ),
                  ),

                  // ── Description ───────────────────────
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    WorkCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.description_outlined,
                                size: 16,
                                color: labelColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                l10n.descriptionLabel,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: labelColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            description,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // ── Details ───────────────────────────
                  const SizedBox(height: 12),
                  WorkCard(
                    child: Column(
                      children: [
                        WorkInfoRow(
                          icon: Icons.person_outline_rounded,
                          label: l10n.customerLabel,
                          value: _job.customerName ?? '—',
                        ),
                        if (_job.categoryName != null)
                          WorkInfoRow(
                            icon: Icons.category_outlined,
                            label: l10n.categoryLabel,
                            value: _job.categoryName!,
                          ),
                        WorkInfoRow(
                          icon: Icons.access_time_rounded,
                          label: l10n.createdOn,
                          value: formatEAT(_job.createdAt),
                        ),
                        if (_job.startedAt != null)
                          WorkInfoRow(
                            icon: Icons.play_circle_outline_rounded,
                            label: l10n.startedOn,
                            value: formatEAT(_job.startedAt),
                          ),
                        if (_job.completedAt != null)
                          WorkInfoRow(
                            icon: Icons.check_circle_outline_rounded,
                            label: l10n.completedOnLabel,
                            value: formatEAT(_job.completedAt),
                          ),
                        if (_job.notes != null)
                          WorkInfoRow(
                            icon: Icons.sticky_note_2_outlined,
                            label: l10n.notes,
                            value: _job.notes!,
                          ),
                      ],
                    ),
                  ),

                  // ── Tickets ───────────────────────────
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        width: 4,
                        height: 22,
                        decoration: BoxDecoration(
                          color: AppTheme.secondary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        l10n.ticketsCount(_job.tickets.length),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_job.tickets.isEmpty)
                    WorkEmptyState(
                      icon: Icons.confirmation_number_outlined,
                      message: l10n.noTicketsForJob,
                    )
                  else
                    ..._job.tickets.map(
                          (t) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: WorkCard(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TicketDetailScreen(ticket: t),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.ticketNumber,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                        color: ink,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      t.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: ink,
                                      ),
                                    ),
                                    WorkMetaLine(
                                      icon: Icons.access_time_rounded,
                                      text: formatEAT(t.createdAt),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              JobStatusBadge(status: t.status),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}