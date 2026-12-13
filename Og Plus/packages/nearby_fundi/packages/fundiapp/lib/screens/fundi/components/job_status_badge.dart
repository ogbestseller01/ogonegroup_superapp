// lib/screens/fundi/components/job_status_badge.dart

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../widgets/work_status_widgets.dart';

/// Localized label for a known status, or null for an unknown one.
String? jobStatusText(String status, AppLocalizations l10n) {
  switch (status) {
    case 'pending':
      return l10n.statusPending;
    case 'on-progress':
      return l10n.jobStatusOnProgress;
    case 'completed':
      return l10n.jobStatusCompleted;
    case 'cancelled':
      return l10n.statusCancelled;
    default:
      return null;
  }
}

/// Status badge with a localized label.
class JobStatusBadge extends StatelessWidget {
  final String status;
  const JobStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final label = jobStatusText(status, AppLocalizations.of(context)!);
    // Unknown statuses keep the shared badge.
    if (label == null) return WorkStatusBadge(status: status);

    final color = workStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}