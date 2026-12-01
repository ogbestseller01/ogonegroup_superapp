// lib/screens/fundi/profile/payment_account_screen.dart
//
// Logged-in fundi: view, add, change or remove the payout account.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/payment_account_form.dart';
import '../../../widgets/register_shell.dart'; // still needed for regSnack

class PaymentAccountScreen extends StatefulWidget {
  const PaymentAccountScreen({super.key});

  @override
  State<PaymentAccountScreen> createState() => _PaymentAccountScreenState();
}

class _PaymentAccountScreenState extends State<PaymentAccountScreen> {
  final _form = PaymentAccountFormController();

  bool _loading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });

    final auth = context.read<AuthProvider>();
    final ok = await auth.loadPaymentAccount();
    if (!mounted) return;

    final saved = auth.paymentAccount;
    if (ok && saved != null) _form.fill(saved);

    setState(() {
      _loading = false;
      _loadFailed = !ok;
    });
  }

  /// Returns null when the user cancels.
  Future<String?> _askPassword() async {
    final l10n = AppLocalizations.of(context)!;
    var value = '';

    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.payConfirmPassword),
        content: TextField(
          obscureText: true,
          autofocus: true,
          onChanged: (v) => value = v,
          onSubmitted: (v) => Navigator.pop(ctx, v),
          decoration: InputDecoration(
            hintText: l10n.payPasswordHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, value),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final password = await _askPassword();
    if (password == null || password.isEmpty || !mounted) return;

    final auth = context.read<AuthProvider>();
    final ok = await auth.savePaymentAccount(_form.toAccount(), password);
    if (!mounted) return;

    final l10n = AppLocalizations.of(context)!;

    if (ok) {
      final saved = auth.paymentAccount;
      if (saved != null) setState(() => _form.fill(saved));
      regSnack(context, l10n.paySaved);
    } else {
      regSnack(
        context,
        auth.errorMessage ?? l10n.payGenericError,
        error: true,
      );
    }
  }

  Future<void> _remove() async {
    final password = await _askPassword();
    if (password == null || password.isEmpty || !mounted) return;

    final auth = context.read<AuthProvider>();
    final ok = await auth.removePaymentAccount(password);
    if (!mounted) return;

    final l10n = AppLocalizations.of(context)!;

    if (ok) {
      setState(_form.clear);
      regSnack(context, l10n.payRemoved);
    } else {
      regSnack(
        context,
        auth.errorMessage ?? l10n.payGenericError,
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final busy = auth.isLoading;
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.payTitle),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadFailed
            ? Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                auth.errorMessage ?? l10n.payGenericError,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _load,
                child: Text(l10n.retry),
              ),
            ],
          ),
        )
            : ListView(
          padding: const EdgeInsets.all(16),
          children: [
            PaymentAccountForm(
              controller: _form,
              enabled: !busy,
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: (_form.isValid && !busy) ? _save : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: busy
                  ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : Text(l10n.paySave),
            ),
            if (auth.paymentAccount != null) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: busy ? null : _remove,
                icon: const Icon(Icons.delete_outline_rounded),
                label: Text(l10n.payRemove),
              ),
            ],
          ],
        ),
      ),
    );
  }
}