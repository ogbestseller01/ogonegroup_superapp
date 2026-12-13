// lib/screens/fundi/components/job_ticket_actions.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/job.dart';
import '../../../providers/ticket_provider.dart';
import '../../../widgets/work_status_widgets.dart';
import '../../tickets/ticket_detail_screen.dart';
import 'fundi_ui_helpers.dart';
import 'job_status_badge.dart';

/// Opens the ticket of [job]: straight to the detail when there is one,
/// a picker when there are several, a message when there are none.
void openJobTicket(BuildContext context, WorkJob job) {
  final l10n = AppLocalizations.of(context)!;

  // Tickets of THIS job (by job id). Fall back to the global ticket list.
  var tickets = job.tickets;
  if (tickets.isEmpty) {
    tickets = context
        .read<TicketProvider>()
        .tickets
        .where((t) => t.jobId == job.id)
        .toList();
  }

  if (tickets.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.noTicketsForJob),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(12),
      ),
    );
    return;
  }

  if (tickets.length == 1) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TicketDetailScreen(ticket: tickets.first),
      ),
    );
    return;
  }

  _showTicketPicker(context, job, tickets);
}

void _showTicketPicker(
    BuildContext context,
    WorkJob job,
    List<WorkTicket> tickets,
    ) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final l10n = AppLocalizations.of(context)!;
  final ink = fundiInk(isDark);

  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
    constraints: const BoxConstraints(maxWidth: 640),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.selectTicket,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              job.jobNumber,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: ink.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: tickets.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final t = tickets[i];
                  return WorkCard(
                    onTap: () {
                      final nav = Navigator.of(sheetCtx);
                      nav.pop();
                      nav.push(
                        MaterialPageRoute(
                          builder: (_) => TicketDetailScreen(ticket: t),
                        ),
                      );
                    },
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.ticketNumber,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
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
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        JobStatusBadge(status: t.status),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}