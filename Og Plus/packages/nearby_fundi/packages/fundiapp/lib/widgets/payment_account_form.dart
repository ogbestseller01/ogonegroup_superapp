// lib/widgets/payment_account_form.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/payment_account.dart';

class PaymentAccountFormController {
  final type = ValueNotifier<PaymentAccountType>(PaymentAccountType.mobile);
  final accountNumber = TextEditingController();
  final accountName = TextEditingController();
  final providerName = TextEditingController();

  void fill(PaymentAccount account) {
    type.value = account.type;
    accountNumber.text = _displayNumber(account.type, account.accountNumber);
    accountName.text = account.accountName;
    providerName.text = account.providerName ?? '';
  }

  void clear() {
    type.value = PaymentAccountType.mobile;
    accountNumber.clear();
    accountName.clear();
    providerName.clear();
  }

  bool get isValid {
    final number = cleanNumber(type.value, accountNumber.text);
    final name = accountName.text.trim();
    if (name.length < 2) return false;

    return switch (type.value) {
      PaymentAccountType.mobile => RegExp(r'^255[67]\d{8}$').hasMatch(number),
      PaymentAccountType.lipa   => RegExp(r'^\d{4,12}$').hasMatch(number),
      PaymentAccountType.bank   => RegExp(r'^\d{6,20}$').hasMatch(number),
    };
  }

  PaymentAccount toAccount() {
    return PaymentAccount(
      type: type.value,
      accountNumber: cleanNumber(type.value, accountNumber.text),
      accountName: accountName.text.trim(),
      providerName: providerName.text.trim().isEmpty ? null : providerName.text.trim(),
    );
  }

  void dispose() {
    type.dispose();
    accountNumber.dispose();
    accountName.dispose();
    providerName.dispose();
  }

  static String cleanNumber(PaymentAccountType type, String raw) {
    var value = raw.replaceAll(RegExp(r'[\s\-+]'), '');

    if (type == PaymentAccountType.mobile) {
      if (value.startsWith('2550')) return '255${value.substring(4)}';
      if (value.startsWith('0')) return '255${value.substring(1)}';
      if (RegExp(r'^[67]\d{8}$').hasMatch(value)) return '255$value';
    }
    return value;
  }

  static String _displayNumber(PaymentAccountType type, String stored) {
    if (type == PaymentAccountType.mobile && stored.startsWith('255')) {
      return stored.substring(3);
    }
    return stored;
  }
}

class PaymentAccountForm extends StatelessWidget {
  final PaymentAccountFormController controller;
  final bool enabled;
  final VoidCallback? onChanged;

  const PaymentAccountForm({
    super.key,
    required this.controller,
    this.enabled = true,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder<PaymentAccountType>(
          valueListenable: controller.type,
          builder: (_, selected, __) {
            return SegmentedButton<PaymentAccountType>(
              segments: [
                ButtonSegment(
                  value: PaymentAccountType.mobile,
                  label: Text(l10n.payTypeMobile),
                  icon: const Icon(Icons.phone_android_rounded, size: 18),
                ),
                ButtonSegment(
                  value: PaymentAccountType.lipa,
                  label: Text(l10n.payTypeLipa),
                  icon: const Icon(Icons.qr_code_rounded, size: 18),
                ),
                ButtonSegment(
                  value: PaymentAccountType.bank,
                  label: Text(l10n.payTypeBank),
                  icon: const Icon(Icons.account_balance_rounded, size: 18),
                ),
              ],
              selected: {selected},
              onSelectionChanged: enabled
                  ? (s) {
                controller.type.value = s.first;
                controller.accountNumber.clear();
                onChanged?.call();
              }
                  : null,
            );
          },
        ),
        const SizedBox(height: 20),

        ValueListenableBuilder<PaymentAccountType>(
          valueListenable: controller.type,
          builder: (_, type, __) {
            final isMobile = type == PaymentAccountType.mobile;

            return TextFormField(
              controller: controller.accountNumber,
              enabled: enabled,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(isMobile ? 9 : 20),
              ],
              decoration: InputDecoration(
                labelText: isMobile
                    ? l10n.payMobileNumber
                    : type == PaymentAccountType.lipa
                    ? l10n.payLipaNumber
                    : l10n.payBankNumber,
                hintText: isMobile ? l10n.payMobileHint : null,
                prefixText: isMobile ? '255 ' : null,
                prefixStyle: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
                helperText: isMobile ? l10n.payMobileHelper : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => onChanged?.call(),
            );
          },
        ),
        const SizedBox(height: 16),

        TextFormField(
          controller: controller.accountName,
          enabled: enabled,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: l10n.payAccountName,
            hintText: l10n.payAccountNameHint,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => onChanged?.call(),
        ),
        const SizedBox(height: 16),

        ValueListenableBuilder<PaymentAccountType>(
          valueListenable: controller.type,
          builder: (_, type, __) {
            return TextFormField(
              controller: controller.providerName,
              enabled: enabled,
              decoration: InputDecoration(
                labelText: type == PaymentAccountType.bank
                    ? l10n.payBankName
                    : l10n.payProviderOptional,
                hintText: type == PaymentAccountType.mobile
                    ? l10n.payMobileProviderHint
                    : type == PaymentAccountType.lipa
                    ? l10n.payLipaProviderHint
                    : l10n.payBankProviderHint,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => onChanged?.call(),
            );
          },
        ),
      ],
    );
  }
}