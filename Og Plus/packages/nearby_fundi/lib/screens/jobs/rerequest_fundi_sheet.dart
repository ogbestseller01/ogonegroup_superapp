// lib/screens/jobs/rerequest_fundi_sheet.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/job.dart';
import '../../providers/job_provider.dart';

Future<bool?> showRerequestFundiSheet(BuildContext context, Job job) {
  final l10n = AppLocalizations.of(context)!;
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => RerequestFundiSheet(job: job, l10n: l10n),
  );
}

class RerequestFundiSheet extends StatefulWidget {
  const RerequestFundiSheet({super.key, required this.job, required this.l10n});

  final Job job;
  final AppLocalizations l10n;

  @override
  State<RerequestFundiSheet> createState() => _RerequestFundiSheetState();
}

class _RerequestFundiSheetState extends State<RerequestFundiSheet> {
  static const int _minLength = 10;
  static const int _maxLength = 1000;

  final TextEditingController _description = TextEditingController();

  bool _submitting = false;
  String? _error;

  AppLocalizations get l10n => widget.l10n;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();

    final text = _description.text.trim();
    if (text.isEmpty) {
      setState(() => _error = l10n.rebookDescriptionRequired);
      return;
    }
    if (text.length < _minLength) {
      setState(() => _error = l10n.rebookDescriptionTooShort);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final provider = context.read<JobProvider>();
    final success = await provider.rebookJob(widget.job.id, description: text);
    if (!mounted) return;

    if (success) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _submitting = false;
      _error = (provider.error?.isNotEmpty == true)
          ? provider.error
          : l10n.failedToSubmit;
    });
  }

  // Helper to check if the error is the "already pending" backend error
  bool get _isAlreadyPending =>
      _error?.toLowerCase().contains('already have an open or pending request') ?? false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final onSurface = colors.onSurface;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final job = widget.job;
    final name = job.technicianName.trim();

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: bottomInset + 20,
          ),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_submitting) ...[
                    const LinearProgressIndicator(
                      backgroundColor: Colors.transparent,
                      color: AppTheme.primary,
                      minHeight: 3,
                    ),
                    const SizedBox(height: 12),
                  ],

                  // ── Header ──
                  Row(
                    children: [
                      _avatar(name, job.technicianPhoto),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.rebookTitle(name.isEmpty ? l10n.fundi : name),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: onSurface,
                              ),
                            ),
                            if (job.technicianArea != null &&
                                job.technicianArea!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Icon(Icons.location_on_outlined,
                                      size: 14,
                                      color: onSurface.withValues(alpha: 0.55)),
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(
                                      job.technicianArea!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: onSurface.withValues(alpha: 0.6),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _submitting
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.rebookSubtitle,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      color: onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Service ──
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: AppTheme.primary.withValues(alpha: 0.18)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.handyman_outlined,
                            size: 20, color: AppTheme.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: TextStyle(
                                fontSize: 14,
                                color: onSurface,
                                fontFamily: theme.textTheme.bodyMedium?.fontFamily,
                              ),
                              children: [
                                TextSpan(
                                  text: '${l10n.serviceLabel}: ',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: onSurface.withValues(alpha: 0.6),
                                  ),
                                ),
                                TextSpan(
                                  text: job.serviceName,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Icon(Icons.lock_outline_rounded,
                            size: 16, color: AppTheme.primary),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Description ──
                  TextField(
                    controller: _description,
                    enabled: !_submitting && !_isAlreadyPending, // Disable if already pending
                    autofocus: true,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: _maxLength,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.newline,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    decoration: InputDecoration(
                      labelText: l10n.describeIssue,
                      hintText: l10n.describeHint,
                      alignLabelWithHint: true,
                      errorText: _error,
                      errorMaxLines: 3,
                      filled: true,
                      fillColor: colors.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: colors.outline),
                      ),
                    ),
                  ),

                  // ── NEW: Shortcut to My Requests if already pending ──
                  if (_isAlreadyPending) ...[
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop(false); // Close sheet
                        Navigator.of(context).pushNamedAndRemoveUntil(
                          AppRoutes.myRequests,
                              (route) => route.isFirst,
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.list_alt_rounded, size: 19),
                      label: Text(
                        'View My Pending Requests', // Or add this to l10n
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: _submitting
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                          : const Icon(Icons.send_rounded, size: 19),
                      label: Text(
                        _submitting ? l10n.sending : l10n.rebookSend,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],

                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _avatar(String name, String? photo) {
    final initial = name.isEmpty ? null : name.characters.first.toUpperCase();
    final fallback = initial == null
        ? const Icon(Icons.handyman_rounded, color: Colors.white)
        : Text(
      initial,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
    );

    if (photo == null || photo.isEmpty) {
      return CircleAvatar(
        radius: 24,
        backgroundColor: AppTheme.primary,
        child: fallback,
      );
    }

    return CircleAvatar(
      radius: 24,
      backgroundColor: AppTheme.primary,
      foregroundImage: NetworkImage(photo),
      onForegroundImageError: (_, __) {},
      child: fallback,
    );
  }
}