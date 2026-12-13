// lib/screens/fundi/components/job_card.dart

import 'package:flutter/material.dart';

import '../../../config/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/job.dart';
import '../../../widgets/work_status_widgets.dart';
import '../journey/customer_place_row.dart';
import '../journey/fundi_journey_screen.dart';
import 'fundi_ui_helpers.dart';
import 'job_chat_button.dart';
import 'job_status_badge.dart';

class JobCard extends StatelessWidget {
  final WorkJob job;
  final bool isNew;
  final VoidCallback onDetails;
  final VoidCallback onTicket;

  const JobCard({
    super.key,
    required this.job,
    required this.isNew,
    required this.onDetails,
    required this.onTicket,
  });

  /// Opens the journey screen.
  /// [startPrompt] = true asks "Start journey?" as soon as the map opens.
  void _openJourney(BuildContext context, {required bool startPrompt}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FundiJourneyScreen(
          jobId: job.id,
          jobNumber: job.jobNumber,
          promptStart: startPrompt,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSw = Localizations.localeOf(context).languageCode == 'sw';
    final ink = fundiInk(isDark);
    final accent = isDark ? AppTheme.secondary : AppTheme.primary;
    final statusColor = workStatusColor(job.status);
    final labelColor = ink.withValues(alpha: 0.6);
    final description = job.description?.trim() ?? '';
    final ticketCount = job.tickets.length;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border:
        isNew ? Border.all(color: AppTheme.secondary, width: 1.6) : null,
        boxShadow: isNew
            ? [
          BoxShadow(
            color: AppTheme.secondary.withValues(alpha: 0.30),
            blurRadius: 14,
            spreadRadius: 0.5,
          ),
        ]
            : null,
      ),
      child: WorkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header: icon, number, status, chat ──────────
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    workStatusIcon(job.status),
                    color: statusColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.jobNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          JobStatusBadge(status: job.status),
                          if (isNew) const _NewBadge(),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                JobChatButton(job: job),
              ],
            ),

            // ── Description ─────────────────────────────────
            if (description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ink.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.notes_rounded,
                        size: 16,
                        color: labelColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: ink.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // ── Meta ────────────────────────────────────────
            const SizedBox(height: 12),
            _MetaRow(
              icon: Icons.person_outline_rounded,
              label: l10n.customerLabel,
              value: job.customerName ?? '—',
              ink: ink,
              labelColor: labelColor,
            ),
            _MetaRow(
              icon: Icons.build_outlined,
              label: l10n.serviceLabel,
              value: job.serviceName ?? '—',
              ink: ink,
              labelColor: labelColor,
            ),
            _MetaRow(
              icon: Icons.access_time_rounded,
              label: l10n.createdOn,
              value: formatEAT(job.createdAt),
              ink: ink,
              labelColor: labelColor,
            ),

            CustomerPlaceRow(jobId: job.id, ink: ink, labelColor: labelColor),

            // ── Actions ─────────────────────────────────────
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, c) {
                final details = OutlinedButton.icon(
                  onPressed: onDetails,
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: Text(
                    l10n.viewJobDetails,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    side: BorderSide(color: accent.withValues(alpha: 0.5)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                );

                final ticket = ElevatedButton.icon(
                  onPressed: onTicket,
                  icon: const Icon(
                    Icons.confirmation_number_outlined,
                    size: 17,
                  ),
                  label: Text(
                    ticketCount > 1
                        ? l10n.ticketsCount(ticketCount)
                        : l10n.viewTicket,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                    isDark ? AppTheme.secondary : AppTheme.primary,
                    foregroundColor: isDark ? AppTheme.primary : Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                );

                // Very narrow cards: stack the buttons.
                if (c.maxWidth < 300) {
                  return Column(
                    children: [
                      SizedBox(width: double.infinity, child: details),
                      const SizedBox(height: 8),
                      SizedBox(width: double.infinity, child: ticket),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: details),
                    const SizedBox(width: 8),
                    Expanded(child: ticket),
                  ],
                );
              },
            ),

            // ── Journey: customer place + start journey ─────
            // Hidden once the job is finished.
            if (!job.isCompleted) ...[
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, c) {
                  final location = OutlinedButton.icon(
                    onPressed: () => _openJourney(context, startPrompt: false),
                    icon: const Icon(Icons.location_on_outlined, size: 17),
                    label: Text(
                      isSw ? 'Mahali pa mteja' : 'Customer location',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accent,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      side: BorderSide(color: accent.withValues(alpha: 0.5)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  );

                  final journey = ElevatedButton.icon(
                    onPressed: () => _openJourney(context, startPrompt: true),
                    icon: const Icon(Icons.navigation_rounded, size: 17),
                    label: Text(
                      isSw ? 'Anza safari' : 'Start journey',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.secondary,
                      foregroundColor: AppTheme.primary,
                      elevation: 0,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  );

                  if (c.maxWidth < 300) {
                    return Column(
                      children: [
                        SizedBox(width: double.infinity, child: location),
                        const SizedBox(height: 8),
                        SizedBox(width: double.infinity, child: journey),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: location),
                      const SizedBox(width: 8),
                      Expanded(child: journey),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NewBadge extends StatelessWidget {
  const _NewBadge();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.secondary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            size: 12,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 4),
          Text(
            l10n.newJobBadge,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
              color: AppTheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color ink;
  final Color labelColor;

  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.ink,
    required this.labelColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 14, color: labelColor),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: labelColor,
                    ),
                  ),
                  TextSpan(
                    text: value,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: ink),
            ),
          ),
        ],
      ),
    );
  }
}