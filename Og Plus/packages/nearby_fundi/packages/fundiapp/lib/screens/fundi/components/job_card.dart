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

  /// Opens the map. It asks to start only if the fundi is not already going.
  void _goToCustomer(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FundiJourneyScreen(
          jobId: job.id,
          jobNumber: job.jobNumber,
          promptStart: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = fundiInk(isDark);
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
            _buildHeader(ink, labelColor),

            if (description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: ink.withValues(alpha: 0.85),
                ),
              ),
            ],

            // ── Who and where ───────────────────────────────
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 7),
              decoration: BoxDecoration(
                color: ink.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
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
                  CustomerPlaceRow(
                    jobId: job.id,
                    ink: ink,
                    labelColor: labelColor,
                  ),
                ],
              ),
            ),

            // ── Main action (hidden once the job is done) ───
            if (!job.isCompleted) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _goToCustomer(context),
                  icon: const Icon(Icons.navigation_rounded, size: 20),
                  label: Text(
                    l10n.journeyStartJourney,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.secondary,
                    foregroundColor: AppTheme.primary,
                    elevation: 0,
                    minimumSize: const Size(0, 52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],

            // ── Secondary actions ───────────────────────────
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _SecondaryButton(
                    icon: Icons.visibility_outlined,
                    label: l10n.viewJobDetails,
                    onPressed: onDetails,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SecondaryButton(
                    icon: Icons.confirmation_number_outlined,
                    label: ticketCount > 1
                        ? l10n.ticketsCount(ticketCount)
                        : l10n.viewTicket,
                    onPressed: onTicket,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Status icon, job number, date, status badge and chat.
  Widget _buildHeader(Color ink, Color labelColor) {
    final statusColor = workStatusColor(job.status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                workStatusIcon(job.status),
                color: statusColor,
                size: 23,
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
                      fontSize: 15.5,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    formatEAT(job.createdAt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: labelColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            JobChatButton(job: job),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            JobStatusBadge(status: job.status),
            if (isNew) const _NewBadge(),
          ],
        ),
      ],
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  const _SecondaryButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppTheme.secondary : AppTheme.primary;

    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 17),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: accent,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        side: BorderSide(color: accent.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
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