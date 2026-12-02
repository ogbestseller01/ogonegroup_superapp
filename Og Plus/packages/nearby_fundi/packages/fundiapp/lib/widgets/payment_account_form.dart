// lib/widgets/payment_account_form.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/payment_account.dart';
import 'register_shell.dart'; // for RegPalette

class PaymentAccountFormController {
  final type = ValueNotifier<PaymentAccountType>(PaymentAccountType.mobile);
  final accountNumber = TextEditingController();
  final accountName = TextEditingController();
  final providerName = TextEditingController();

  // "touched" flags → show inline errors only after the user typed.
  final numberTouched = ValueNotifier<bool>(false);
  final nameTouched = ValueNotifier<bool>(false);

  PaymentAccountFormController() {
    // Sensible default so the field is never blank on first open.
    providerName.text = _defaultProvider(PaymentAccountType.mobile);
    type.addListener(_onTypeChanged);
  }

  void _onTypeChanged() {
    // Swap in the new default provider only if the user hadn't customised it.
    final current = providerName.text.trim();
    final previousDefaults = {
      _defaultProvider(PaymentAccountType.mobile),
      _defaultProvider(PaymentAccountType.lipa),
      _defaultProvider(PaymentAccountType.bank),
      '',
    };
    if (previousDefaults.contains(current)) {
      providerName.text = _defaultProvider(type.value);
    }
    accountNumber.clear();
    numberTouched.value = false;
  }

  static String _defaultProvider(PaymentAccountType t) => switch (t) {
    PaymentAccountType.mobile => 'M-Pesa',
    PaymentAccountType.lipa => '',
    PaymentAccountType.bank => '',
  };

  void fill(PaymentAccount account) {
    type.value = account.type;
    accountNumber.text = _displayNumber(account.type, account.accountNumber);
    accountName.text = account.accountName;
    providerName.text = account.providerName ?? _defaultProvider(account.type);
    numberTouched.value = true;
    nameTouched.value = true;
  }

  void clear() {
    type.value = PaymentAccountType.mobile;
    accountNumber.clear();
    accountName.clear();
    providerName.text = _defaultProvider(PaymentAccountType.mobile);
    numberTouched.value = false;
    nameTouched.value = false;
  }

  String? get numberError {
    final number = cleanNumber(type.value, accountNumber.text);
    if (accountNumber.text.trim().isEmpty) return 'required';

    // Strict validation matching the Laravel backend rules
    return switch (type.value) {
      PaymentAccountType.mobile =>
      RegExp(r'^255[67]\d{8}$').hasMatch(number) ? null : 'invalid',
      PaymentAccountType.lipa =>
      RegExp(r'^\d{4,12}$').hasMatch(number) ? null : 'invalid',
      PaymentAccountType.bank =>
      RegExp(r'^\d{6,20}$').hasMatch(number) ? null : 'invalid',
    };
  }

  String? get nameError {
    if (accountName.text.trim().length < 2) return 'required';
    return null;
  }

  bool get isValid => numberError == null && nameError == null;

  PaymentAccount toAccount() {
    return PaymentAccount(
      type: type.value,
      accountNumber: cleanNumber(type.value, accountNumber.text),
      accountName: accountName.text.trim(),
      providerName:
      providerName.text.trim().isEmpty ? null : providerName.text.trim(),
    );
  }

  void dispose() {
    type.removeListener(_onTypeChanged);
    type.dispose();
    accountNumber.dispose();
    accountName.dispose();
    providerName.dispose();
    numberTouched.dispose();
    nameTouched.dispose();
  }

  /// THE CRITICAL FIX: Cleans the number exactly as Laravel expects it.
  static String cleanNumber(PaymentAccountType type, String raw) {
    // 1. Strip out PLUS signs, dashes, and spaces
    var value = raw.replaceAll(RegExp(r'[\s\-+]'), '');

    if (type == PaymentAccountType.mobile) {
      // 2. Handle "+255..." or "255..."
      if (value.startsWith('2550')) return '255${value.substring(4)}';
      if (value.startsWith('255') && value.length >= 12) return value;

      // 3. Handle "0712345678"
      if (value.startsWith('0')) return '255${value.substring(1)}';

      // 4. Handle "712345678"
      if (RegExp(r'^[67]\d{8}$').hasMatch(value)) return '255$value';
    }
    return value;
  }

  static String _displayNumber(PaymentAccountType type, String stored) {
    if (type == PaymentAccountType.mobile && stored.startsWith('255')) {
      return stored.substring(3); // 712345678 (9 digits) — prefix shown by widget
    }
    return stored;
  }
}

class PaymentAccountForm extends StatefulWidget {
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
  State<PaymentAccountForm> createState() => _PaymentAccountFormState();
}

class _PaymentAccountFormState extends State<PaymentAccountForm> {
  final _providerFocus = FocusNode();
  final _numberFocus = FocusNode();
  final _nameFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _providerFocus.addListener(_rebuild);
    _numberFocus.addListener(_rebuild);
    _nameFocus.addListener(_rebuild);

    widget.controller.type.addListener(_rebuild);
    widget.controller.accountNumber.addListener(_rebuild);
    widget.controller.accountName.addListener(_rebuild);
    widget.controller.providerName.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.controller.type.removeListener(_rebuild);
    widget.controller.accountNumber.removeListener(_rebuild);
    widget.controller.accountName.removeListener(_rebuild);
    widget.controller.providerName.removeListener(_rebuild);

    _providerFocus.dispose();
    _numberFocus.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _touchNumber() {
    widget.controller.numberTouched.value = true;
    widget.onChanged?.call();
  }

  void _touchName() {
    widget.controller.nameTouched.value = true;
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final c = widget.controller;
    final enabled = widget.enabled;
    final p = RegPalette.of(context);

    return ValueListenableBuilder<PaymentAccountType>(
      valueListenable: c.type,
      builder: (_, type, __) {
        final isMobile = type == PaymentAccountType.mobile;
        final isBank = type == PaymentAccountType.bank;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Type chips ────────────────────────────────────
            _SectionLabel(l10n.payTypeLabel, palette: p),
            const SizedBox(height: 8),
            Row(
              children: [
                _TypeChip(
                  label: l10n.payTypeMobile,
                  icon: Icons.phone_android_rounded,
                  selected: type == PaymentAccountType.mobile,
                  enabled: enabled,
                  palette: p,
                  onTap: () {
                    c.type.value = PaymentAccountType.mobile;
                    widget.onChanged?.call();
                  },
                ),
                const SizedBox(width: 8),
                _TypeChip(
                  label: l10n.payTypeLipa,
                  icon: Icons.qr_code_rounded,
                  selected: type == PaymentAccountType.lipa,
                  enabled: enabled,
                  palette: p,
                  onTap: () {
                    c.type.value = PaymentAccountType.lipa;
                    widget.onChanged?.call();
                  },
                ),
                const SizedBox(width: 8),
                _TypeChip(
                  label: l10n.payTypeBank,
                  icon: Icons.account_balance_rounded,
                  selected: type == PaymentAccountType.bank,
                  enabled: enabled,
                  palette: p,
                  onTap: () {
                    c.type.value = PaymentAccountType.bank;
                    widget.onChanged?.call();
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ── Provider (before account number) ─────────────
            _SectionLabel(
              isBank ? l10n.payBankName : l10n.payProviderOptional,
              palette: p,
              // FIX: Removed optional: !isBank to prevent double "(optional)" text
            ),
            const SizedBox(height: 8),
            TextField(
              controller: c.providerName,
              focusNode: _providerFocus,
              enabled: enabled,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              onChanged: (_) => widget.onChanged?.call(),
              decoration: _decor(
                context,
                hint: isMobile
                    ? l10n.payMobileProviderHint
                    : type == PaymentAccountType.lipa
                    ? l10n.payLipaProviderHint
                    : l10n.payBankProviderHint,
                icon: Icons.sim_card_outlined,
                focused: _providerFocus.hasFocus, // FIX: correct focus state
                palette: p,
              ),
            ),
            const SizedBox(height: 18),

            // ── Account number ───────────────────────────────
            _SectionLabel(
              isMobile
                  ? l10n.payMobileNumber
                  : isBank
                  ? l10n.payBankNumber
                  : l10n.payLipaNumber,
              palette: p,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: c.accountNumber,
              focusNode: _numberFocus,
              enabled: enabled,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [
                // Allow digits, spaces, dashes, and plus signs while typing
                FilteringTextInputFormatter.allow(RegExp(r'[0-9 +\-]')),
                LengthLimitingTextInputFormatter(isMobile ? 13 : 20),
              ],
              onChanged: (_) {
                _touchNumber();
                widget.onChanged?.call();
              },
              decoration: _decor(
                context,
                hint: isMobile
                    ? l10n.payMobileHint
                    : isBank
                    ? l10n.payBankNumberHint
                    : l10n.payLipaNumberHint,
                icon: Icons.numbers_rounded,
                focused: _numberFocus.hasFocus,
                palette: p,
                prefixText: isMobile ? '+255 ' : null,
                helper: isMobile ? l10n.payMobileHelper : null,
                error: c.numberTouched.value && c.numberError != null
                    ? (c.numberError == 'required'
                    ? l10n.payNumberRequired
                    : l10n.payNumberInvalid)
                    : null,
              ),
              onSubmitted: (_) => _nameFocus.requestFocus(),
            ),
            const SizedBox(height: 18),

            // ── Account name ─────────────────────────────────
            _SectionLabel(l10n.payAccountName, palette: p),
            const SizedBox(height: 8),
            TextField(
              controller: c.accountName,
              focusNode: _nameFocus,
              enabled: enabled,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                _touchName();
                widget.onChanged?.call();
              },
              decoration: _decor(
                context,
                hint: l10n.payAccountNameHint,
                icon: Icons.person_outline_rounded,
                focused: _nameFocus.hasFocus,
                palette: p,
                error: c.nameTouched.value && c.nameError != null
                    ? l10n.payAccountNameRequired
                    : null,
              ),
            ),

            const SizedBox(height: 12),
            Text(
              l10n.paySecurityNote,
              style: TextStyle(color: p.muted, fontSize: 12, height: 1.4),
            ),
          ],
        );
      },
    );
  }

  // ── Decor builder ─────────────────────────────────────────
  InputDecoration _decor(
      BuildContext context, {
        required String hint,
        required IconData icon,
        required bool focused,
        required RegPalette palette,
        String? prefixText,
        String? helper,
        String? error,
      }) {
    final theme = Theme.of(context);
    final hasError = error != null;
    final borderColor = hasError
        ? theme.colorScheme.error
        : focused
        ? palette.link
        : (palette.isDark
        ? Colors.white.withValues(alpha: 0.22)
        : Colors.black.withValues(alpha: 0.20));

    OutlineInputBorder outline([double w = 1.4, Color? c]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c ?? borderColor, width: w),
        );

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: theme.hintColor.withValues(alpha: 0.7),
        fontSize: 14.5,
      ),
      prefixIcon: Icon(icon, size: 20, color: theme.hintColor),
      prefixText: prefixText,
      prefixStyle: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: palette.text,
      ),
      helperText: helper,
      helperStyle: TextStyle(
        color: palette.muted,
        fontSize: 12,
        height: 1.3,
      ),
      filled: true,
      fillColor: palette.field,
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: outline(1.4, borderColor),
      enabledBorder: outline(1.4, borderColor),
      focusedBorder: outline(1.8, palette.link),
      errorBorder: outline(1.4, theme.colorScheme.error),
      focusedErrorBorder: outline(1.8, theme.colorScheme.error),
      disabledBorder: outline(1.2, borderColor.withValues(alpha: 0.4)),
      errorText: error,
      errorStyle: const TextStyle(fontSize: 12, height: 1.2),
    );
  }
}

// ── Small widgets ─────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String text;
  final RegPalette palette;
  final bool optional;
  const _SectionLabel(this.text, {required this.palette, this.optional = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: palette.text,
            letterSpacing: 0.2,
          ),
        ),
        if (optional) ...[
          const SizedBox(width: 6),
          Text(
            '(optional)',
            style: TextStyle(
              fontSize: 11.5,
              fontStyle: FontStyle.italic,
              color: palette.muted,
            ),
          ),
        ],
      ],
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final RegPalette palette;
  final VoidCallback onTap;

  const _TypeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? palette.link
        : (palette.isDark
        ? Colors.white.withValues(alpha: 0.20)
        : Colors.black.withValues(alpha: 0.20));

    return Expanded(
      child: Material(
        color: selected ? palette.link.withValues(alpha: 0.12) : palette.field,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: enabled ? onTap : null,
          child: Container(
            height: 52,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: borderColor,
                width: selected ? 1.8 : 1.4,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? palette.link : palette.text,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight:
                      selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? palette.link : palette.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}