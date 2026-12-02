// lib/screens/auth/register_flow/register_payment_account_screen.dart
//
// Step 6 of 7: OPTIONAL payout account. Review & submit comes next.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/app_routes.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/payment_account_form.dart';
import '../../../widgets/register_shell.dart';

class RegisterPaymentAccountScreen extends StatefulWidget {
  final int draftId;

  /// Next-of-kin data from step 5, passed on to the review screen.
  final Map<String, dynamic>? extra;

  const RegisterPaymentAccountScreen({
    super.key,
    required this.draftId,
    this.extra,
  });

  @override
  State<RegisterPaymentAccountScreen> createState() =>
      _RegisterPaymentAccountScreenState();
}

class _RegisterPaymentAccountScreenState
    extends State<RegisterPaymentAccountScreen> {
  final _form = PaymentAccountFormController();

  bool _loading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    if (!auth.hasRegistrationToken) {
      await _restart();
      return;
    }

    final step = await auth.getRegistrationStep(widget.draftId);
    if (!mounted) return;

    if (step != null && step < 5) {
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.registerStep5,
        arguments: widget.draftId,
      );
      return;
    }

    final ok = await auth.loadDraftPaymentAccount();
    if (!mounted) return;

    final saved = auth.draftPaymentAccount;
    if (ok && saved != null) _form.fill(saved);

    setState(() {
      _loading = false;
      _loadFailed = !ok;
    });
  }

  Future<void> _restart() async {
    await context.read<AuthProvider>().abandonDraft();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
        context, AppRoutes.registerStep1, (_) => false);
  }

  void _goToReview() => Navigator.pushReplacementNamed(
    context,
    AppRoutes.registerReview,
    arguments: <String, dynamic>{
      ...?widget.extra,
      'draftId': widget.draftId,
    },
  );

  void _goBack() => Navigator.pushReplacementNamed(
    context,
    AppRoutes.registerStep5,
    arguments: widget.draftId,
  );

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context)!;
    final auth = context.read<AuthProvider>();
    auth.clearError();

    final ok = await auth.saveDraftPaymentAccount(_form.toAccount());
    if (!mounted) return;

    if (ok) {
      _goToReview();
    } else {
      // This will now display the exact validation error from the backend
      regSnack(context, auth.errorMessage ?? l10n.payGenericError, error: true);
    }
  }

  Future<void> _removeAndSkip() async {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.read<AuthProvider>();
    auth.clearError();

    final ok = await auth.removeDraftPaymentAccount();
    if (!mounted) return;

    if (ok) {
      _goToReview();
    } else {
      regSnack(context, auth.errorMessage ?? l10n.payGenericError, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthProvider>();
    final p = RegPalette.of(context);
    final busy = auth.isLoading || _loading;
    final hasSaved = auth.draftPaymentAccount != null;

    return RegisterShell(
      step: 6,
      total: 7,
      title: l10n.payOptionalTitle,
      subtitle: l10n.payOptionalSubtitle,
      isLoading: busy,
      onNext: (_form.isValid && !busy) ? _save : null,
      nextLabel: l10n.regContinue,
      onBack: auth.isLoading ? null : _goBack,
      backEnabled: !auth.isLoading,
      bottom: OutlinedButton(
        onPressed: busy ? null : (hasSaved ? _removeAndSkip : _goToReview),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        child: Text(hasSaved ? l10n.payRemoveAndSkip : l10n.paySkip),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_loadFailed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                l10n.payLoadFailedOptional,
                style: TextStyle(color: p.muted, fontSize: 13),
              ),
            ),
          PaymentAccountForm(
            controller: _form,
            enabled: !busy,
            onChanged: () => setState(() {}), // Rebuilds to enable/disable the button
          ),
        ],
      ),
    );
  }
}