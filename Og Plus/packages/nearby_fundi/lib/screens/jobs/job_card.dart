import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/job.dart';
import 'job_review_sheet.dart';

String _formatDate(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/'
      '${l.month.toString().padLeft(2, '0')}/${l.year}';
}

/// One job on the Jobs list. UI only: all actions are passed in.
class JobCard extends StatelessWidget {
  const JobCard({
    super.key,
    required this.job,
    required this.sending,
    required this.onOpen,
    required this.onChat,
    required this.onRate,
    required this.onConfirm,
    required this.onPay,
    this.onRebook,
    this.onViewTicket,
  });

  final Job job;
  final bool sending;
  final VoidCallback onOpen;
  final VoidCallback onChat;
  final VoidCallback onRate;
  final VoidCallback? onConfirm;
  final VoidCallback onPay;
  final VoidCallback? onRebook;
  final VoidCallback? onViewTicket;

  bool get _showRebook => onRebook != null && job.canRebook;
  bool get _showTicket =>
      onViewTicket != null && job.ticket != null && job.ticket!.id > 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final sub = onSurface.withValues(alpha: 0.65);
    final name = job.technicianName.trim();

    final narrow = MediaQuery.sizeOf(context).width < 360;
    final pad = narrow ? 12.0 : 16.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: 5, color: job.statusColor),
              Padding(
                padding: EdgeInsets.all(pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 23,
                          backgroundColor: AppTheme.primary,
                          child: name.isEmpty
                              ? const Icon(Icons.handyman_rounded,
                              color: Colors.white)
                              : Text(
                            name.characters.first.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _info(
                                Icons.handyman_outlined,
                                job.serviceName,
                                onSurface,
                                label: l10n.serviceLabel,
                                isTitle: true,
                              ),
                              if (job.jobNumber.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                _info(
                                  Icons.tag_rounded,
                                  job.jobNumber,
                                  sub,
                                  label: l10n.jobNumberLabel,
                                ),
                              ],
                              const SizedBox(height: 4),
                              _info(
                                Icons.person_outline_rounded,
                                job.technicianName,
                                sub,
                                label: l10n.fundiNameLabel,
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Text(
                                    '${l10n.statusLabel}: ',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: sub,
                                    ),
                                  ),
                                  _statusPill(),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (job.technicianArea != null &&
                        job.technicianArea!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _info(
                        Icons.location_on_outlined,
                        job.technicianArea!,
                        sub,
                        label: l10n.placeLabel,
                      ),
                    ],
                    if (job.startedAt != null) ...[
                      const SizedBox(height: 6),
                      _info(
                        Icons.play_circle_outline_rounded,
                        '${l10n.startedOn} ${_formatDate(job.startedAt)}',
                        sub,
                      ),
                    ],
                    if (job.isCompleted) ...[
                      const SizedBox(height: 6),
                      _info(
                        Icons.check_circle_outline_rounded,
                        '${l10n.completedOnLabel} ${_formatDate(job.completedAt)}',
                        sub,
                      ),
                    ],
                    if (job.description.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${l10n.descriptionLabel}:',
                              style: TextStyle(
                                fontSize: 12,
                                color: sub,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              job.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.4,
                                color: sub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // ── View ticket (any status) ──
                    if (_showTicket) ...[
                      const SizedBox(height: 12),
                      _button(
                        icon: Icons.confirmation_number_outlined,
                        label: l10n.viewTicket,
                        onPressed: onViewTicket,
                        foreground: AppTheme.primary,
                      ),
                    ],

                    // ── Completed: review + request again ──
                    if (job.isCompleted) ...[
                      const SizedBox(height: 12),
                      if (job.review != null)
                        Row(
                          children: [
                            RatingStars(rating: job.review!.rating, size: 18),
                            const SizedBox(width: 8),
                            if (job.review!.comment != null)
                              Expanded(
                                child: Text(
                                  job.review!.comment!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5, color: sub),
                                ),
                              ),
                          ],
                        )
                      else
                        _button(
                          icon: Icons.star_rounded,
                          label: l10n.rateThisJob,
                          onPressed: onRate,
                          foreground: AppTheme.primary,
                          background: AppTheme.secondary,
                        ),
                      if (_showRebook) ...[
                        const SizedBox(height: 10),
                        _button(
                          icon: Icons.replay_rounded,
                          label: l10n.rebookFundi,
                          onPressed: onRebook,
                          foreground: Colors.white,
                          background: AppTheme.primary,
                        ),
                      ],
                    ],

                    // ── Active ──
                    if (job.technicianUserId != 0 && !job.isCompleted) ...[
                      const SizedBox(height: 14),
                      _button(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: l10n.chatToGetContact,
                        onPressed: onChat,
                        foreground: Colors.white,
                        background: AppTheme.primary,
                      ),
                    ],
                    if (!job.isCompleted) ...[
                      const SizedBox(height: 10),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _button(
                                icon: Icons.visibility_outlined,
                                label: l10n.viewDetails,
                                onPressed: onOpen,
                                foreground: onSurface,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: _contactSoon(l10n, onSurface)),
                          ],
                        ),
                      ),
                    ],
                    if (job.isOnProgress || job.isPending) ...[
                      const SizedBox(height: 14),
                      _button(
                        icon: Icons.account_balance_wallet_rounded,
                        label: l10n.payForJob,
                        onPressed: onPay,
                        foreground: AppTheme.primary,
                        background: AppTheme.secondary,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: sending ? null : onConfirm,
                          icon: sending
                              ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                              : const Icon(Icons.task_alt_rounded, size: 19),
                          label: Text(
                            sending
                                ? l10n.jobCompleting
                                : l10n.jobCompleteButton,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.success,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 48),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusPill() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: job.statusColor.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      job.statusLabel,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: job.statusColor,
      ),
    ),
  );

  Widget _info(
      IconData icon,
      String text,
      Color color, {
        String? label,
        bool isTitle = false,
      }) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: isTitle ? 16.5 : 13,
                  color: color,
                  fontWeight: isTitle ? FontWeight.w800 : FontWeight.normal,
                ),
                children: [
                  if (label != null)
                    TextSpan(
                      text: '$label: ',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: isTitle ? 15 : 13,
                        color: color.withValues(alpha: 0.65),
                      ),
                    ),
                  TextSpan(text: text),
                ],
              ),
            ),
          ),
        ],
      );

  Widget _button({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    required Color foreground,
    Color? background,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: foreground,
        backgroundColor: background,
        side: background == null
            ? BorderSide(color: foreground.withValues(alpha: 0.25))
            : BorderSide.none,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactSoon(AppLocalizations l10n, Color onSurface) {
    final muted = onSurface.withValues(alpha: 0.45);
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: onSurface.withValues(alpha: 0.12)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              l10n.contactFundi,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: AppTheme.secondary,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                l10n.comingSoon,
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}