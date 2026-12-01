// lib/models/payment_account.dart

/// How a fundi gets paid. The value is what the API expects.
enum PaymentAccountType {
  mobile('mobile'),
  lipa('lipa'),
  bank('bank');

  const PaymentAccountType(this.value);
  final String value;

  static PaymentAccountType fromValue(String? v) =>
      PaymentAccountType.values.firstWhere(
            (t) => t.value == v,
        orElse: () => PaymentAccountType.mobile,
      );
}

class PaymentAccount {
  final int id;
  final PaymentAccountType type;
  final String? providerName;
  final String accountNumber;
  final String accountName;

  const PaymentAccount({
    this.id = 0,
    required this.type,
    this.providerName,
    required this.accountNumber,
    required this.accountName,
  });

  /// "•••• 5678" for read-only summaries.
  String get maskedNumber => accountNumber.length <= 4
      ? accountNumber
      : '•••• ${accountNumber.substring(accountNumber.length - 4)}';

  factory PaymentAccount.fromJson(Map<String, dynamic> json) {
    final provider = json['provider_name']?.toString();
    return PaymentAccount(
      id: int.tryParse('${json['id']}') ?? 0,
      type: PaymentAccountType.fromValue(json['account_type']?.toString()),
      providerName: (provider == null || provider.isEmpty) ? null : provider,
      accountNumber: json['account_number']?.toString() ?? '',
      accountName: json['account_name']?.toString() ?? '',
    );
  }

  /// Returns null when [raw] is not a payment account object.
  static PaymentAccount? tryParse(dynamic raw) =>
      raw is Map ? PaymentAccount.fromJson(Map<String, dynamic>.from(raw)) : null;

  /// Request body sent to the API.
  Map<String, dynamic> toJson() => {
    'account_type': type.value,
    'provider_name': providerName,
    'account_number': accountNumber,
    'account_name': accountName,
  };
}