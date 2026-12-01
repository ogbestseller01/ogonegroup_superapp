// packages/nearby_fundi/lib/nearby_fundi_gate.dart
//
// The wall dialog shown BEFORE NearbyFundi opens. The host app (Og Plus)
// imports only this file and calls `NearbyFundiGate.open(context)` when the
// NearbyFundi tile is tapped.
//
//   Login as Customer -> opens NearbyFundi (customer app)
//   Login as Fundi    -> opens FundiApp (technician app)
//   Go Home           -> closes the dialog, user stays on the Og Plus dashboard
//
// The dialog closes first and returns a choice; navigation happens afterwards
// on the host's root navigator. So pressing back inside either app lands on
// the Og Plus dashboard, never on this dialog again.

import 'package:flutter/material.dart';
import 'package:fundiapp_sdk/fundi_app_mini.dart';

import 'l10n/app_localizations.dart';
import 'nearby_fundi_mini.dart' show NearbyFundiMiniApp;

enum NearbyFundiRole { customer, fundi }

/// Texts of the dialog. By default they come from this package's own
/// translations in the host's current language (English / Kiswahili).
/// Pass your own instance to override them.
class NearbyFundiGateLabels {
  const NearbyFundiGateLabels({
    required this.title,
    required this.subtitle,
    required this.customerTitle,
    required this.customerSubtitle,
    required this.fundiTitle,
    required this.fundiSubtitle,
    required this.goHome,
  });

  factory NearbyFundiGateLabels.fromL10n(AppLocalizations l10n) =>
      NearbyFundiGateLabels(
        title: l10n.gateTitle,
        subtitle: l10n.gateSubtitle,
        customerTitle: l10n.gateCustomerTitle,
        customerSubtitle: l10n.gateCustomerSubtitle,
        fundiTitle: l10n.gateFundiTitle,
        fundiSubtitle: l10n.gateFundiSubtitle,
        goHome: l10n.gateGoHome,
      );

  final String title;
  final String subtitle;
  final String customerTitle;
  final String customerSubtitle;
  final String fundiTitle;
  final String fundiSubtitle;
  final String goHome;
}

abstract final class NearbyFundiGate {
  /// Shows the wall, then opens the chosen app and waits until it is closed.
  ///
  /// Returns `true` if an app was opened, or `false` when the user chose
  /// "Go Home" or dismissed the dialog.
  static Future<bool> open(
      BuildContext context, {
        NearbyFundiGateLabels? labels,
      }) async {
    final resolved = labels ?? await _labelsFor(context);
    if (!context.mounted) return false;

    final role = await showDialog<NearbyFundiRole>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => _GateDialog(labels: resolved),
    );

    if (role == null || !context.mounted) return false;

    final Widget page = switch (role) {
      NearbyFundiRole.customer => const NearbyFundiMiniApp(),
      NearbyFundiRole.fundi => const FundiMiniApp(),
    };

    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(builder: (_) => page),
    );
    return true;
  }

  /// Loads this package's strings for the HOST's locale. The host's widget
  /// tree does not contain our localizations delegate, so we load directly.
  static Future<NearbyFundiGateLabels> _labelsFor(BuildContext context) async {
    final hostLocale = Localizations.maybeLocaleOf(context);
    final locale =
    (hostLocale != null && AppLocalizations.delegate.isSupported(hostLocale))
        ? hostLocale
        : const Locale('en');
    final l10n = await AppLocalizations.delegate.load(locale);
    return NearbyFundiGateLabels.fromL10n(l10n);
  }
}

// ============================================================
// DIALOG
// ============================================================

class _GateDialog extends StatelessWidget {
  const _GateDialog({required this.labels});

  final NearbyFundiGateLabels labels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.colorScheme.primary;

    void choose(NearbyFundiRole? role) => Navigator.of(context).pop(role);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primary.withValues(alpha: 0.10),
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  color: primary,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                labels.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: onSurface,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                labels.subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 22),
              _RoleButton(
                icon: Icons.person_search_rounded,
                title: labels.customerTitle,
                subtitle: labels.customerSubtitle,
                filled: true,
                onTap: () => choose(NearbyFundiRole.customer),
              ),
              const SizedBox(height: 12),
              _RoleButton(
                icon: Icons.handyman_rounded,
                title: labels.fundiTitle,
                subtitle: labels.fundiSubtitle,
                filled: false,
                onTap: () => choose(NearbyFundiRole.fundi),
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () => choose(null),
                icon: const Icon(Icons.home_rounded, size: 20),
                label: Text(
                  labels.goHome,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleButton extends StatelessWidget {
  const _RoleButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.filled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final fg = filled ? Colors.white : theme.colorScheme.onSurface;

    return Material(
      color: filled ? primary : Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: filled
                ? null
                : Border.all(
              color: primary.withValues(alpha: 0.5),
              width: 1.4,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: filled ? Colors.white : primary, size: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: fg.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: fg.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}