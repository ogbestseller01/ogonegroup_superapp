// lib/providers/auth_issue_text.dart

import '../l10n/app_localizations.dart';
import 'auth_provider.dart';

extension AuthIssueText on AuthIssue {
  String text(AppLocalizations l) => switch (this) {
    AuthIssue.loginFailed => l.loginFailed,
    AuthIssue.network => l.loginNetworkError,
    AuthIssue.notFundiAccount => l.loginNotFundiAccount,
    AuthIssue.customerAccount => _customerAccountText(l),
    AuthIssue.savedLoginInvalid => l.loginSavedLoginInvalid,
    AuthIssue.sessionExpired => l.loginSessionExpired,
    AuthIssue.registrationExpired => l.loginRegistrationExpired,
    AuthIssue.phoneTaken => l.loginPhoneTaken,
    AuthIssue.phoneDeleted => l.loginPhoneDeleted,
    AuthIssue.emailTaken => l.loginEmailTaken,
    AuthIssue.idTaken => l.loginIdTaken,
    AuthIssue.stepsIncomplete => l.loginStepsIncomplete,
    AuthIssue.submitFailed => l.loginSubmitFailed,
  };
}

/// Shown when the email / phone belongs to a customer account.
/// Uses the active language directly, so no .arb change is needed to compile.
/// (Optional: move these two texts into your .arb files later.)
String _customerAccountText(AppLocalizations l) =>
    l.localeName.startsWith('sw')
        ? 'Umesajiliwa kama mteja. Tafadhali tumia barua pepe au namba nyingine '
        'ya simu kufungua akaunti ya fundi.'
        : 'You are registered as a customer. Please use another email or phone '
        'number to create a fundi account.';

extension AuthProviderErrorText on AuthProvider {
  /// Localized message for the current error. Falls back to the server text.
  /// Use this in the register / OTP screens too: `auth.errorText(l10n)`.
  String errorText(AppLocalizations l) {
    final i = issue;
    if (i != null) return i.text(l);
    final m = errorMessage;
    return (m != null && m.isNotEmpty) ? m : l.loginFailed;
  }
}