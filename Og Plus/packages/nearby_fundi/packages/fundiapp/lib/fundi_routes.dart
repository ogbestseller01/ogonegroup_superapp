// packages/nearby_fundi/packages/fundiapp/lib/fundi_routes.dart
//
// The ONLY route generator: used by main.dart (standalone) and by
// FundiMiniApp (embedded mode).
import 'package:flutter/material.dart';

import 'config/app_routes.dart';
import 'models/chat_conversation.dart';
import 'payments/screens/payment_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/otp_verification_screen.dart';
import 'screens/auth/register_flow/register_location_screen.dart';
import 'screens/auth/register_flow/register_payment_account_screen.dart';
import 'screens/auth/register_flow/register_review_screen.dart';
import 'screens/auth/register_flow/register_services_screen.dart';
import 'screens/auth/register_flow/register_step1_screen.dart';
import 'screens/auth/register_flow/register_step2_screen.dart';
import 'screens/auth/register_flow/register_step3_screen.dart';
import 'screens/auth/register_flow/register_step4_screen.dart';
import 'screens/auth/register_flow/register_step5_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/chat/chat_list_screen.dart';
import 'screens/chat/fundi_chat_screen.dart';
import 'screens/fundi/fundi_home_screen.dart';
import 'screens/fundi/fundi_portfolio_screen.dart';
import 'screens/fundi/fundi_posts_screen.dart';
import 'screens/fundi/fundi_requests_screen.dart';
import 'screens/fundi/profile/edit_profile_screen.dart';
import 'screens/fundi/profile/fundi_profile_screen.dart';
import 'screens/fundi/profile/fundi_settings_screen.dart';
import 'screens/fundi/profile/manage_services_screen.dart';
import 'screens/fundi/profile/payment_account_screen.dart';
import 'screens/jobs/jobs_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/static/about_screen.dart';
import 'screens/static/contact_us_screen.dart';
import 'screens/static/faq_screen.dart';
import 'screens/static/privacy_policy_screen.dart';
import 'screens/static/terms_screen.dart';
import 'screens/tickets/tickets_screen.dart';

Route<dynamic> generateFundiRoute(RouteSettings settings) {
  final Object? args = settings.arguments;

  MaterialPageRoute<dynamic> route(Widget page) =>
      MaterialPageRoute(builder: (_) => page, settings: settings);

  switch (settings.name) {
  // ── Entry ─────────────────────────────────────────────
    case AppRoutes.splash:
      return route(const SplashScreen());
    case AppRoutes.onboarding:
      return route(const OnboardingScreen());
    case AppRoutes.login:
      return route(const LoginScreen());

  // ── Registration flow ─────────────────────────────────
    case AppRoutes.registerStep1:
      return route(RegisterStep1Screen(initialData: _mapOrNull(args)));

    case AppRoutes.registerServices:
      final mapArgs = _mapOrNull(args);
      return mapArgs != null
          ? route(RegisterServicesScreen(args: mapArgs))
          : route(const RegisterStep1Screen());

    case AppRoutes.registerLocation:
      final mapArgs = _mapOrNull(args);
      return mapArgs != null
          ? route(RegisterLocationScreen(args: mapArgs))
          : route(const RegisterStep1Screen());

    case AppRoutes.registerStep2:
      return route(RegisterStep2Screen(draftId: _draftId(args)));
    case AppRoutes.registerStep3:
      return route(RegisterStep3Screen(draftId: _draftId(args)));
    case AppRoutes.registerStep4:
      return route(RegisterStep4Screen(draftId: _draftId(args)));
    case AppRoutes.registerStep5:
      return route(RegisterStep5Screen(draftId: _draftId(args)));

    case AppRoutes.registerPaymentAccount:
      final id = _draftId(args);
      return id > 0
          ? route(RegisterPaymentAccountScreen(
          draftId: id, extra: _mapOrNull(args)))
          : route(const RegisterStep1Screen());

    case AppRoutes.registerReview:
      final mapArgs = _mapOrNull(args);
      if (mapArgs != null) {
        final id = _draftId(mapArgs);
        return id > 0
            ? route(RegisterReviewScreen(draftId: id, extra: mapArgs))
            : route(const RegisterStep1Screen());
      }
      if (args is int && args > 0) {
        return route(RegisterReviewScreen(draftId: args));
      }
      return route(const RegisterStep1Screen());

  // ── Auth & OTP ────────────────────────────────────────
    case AppRoutes.otp:
      final mapArgs = _mapOrNull(args);
      if (mapArgs != null) {
        final identifier = (mapArgs['identifier'] ??
            mapArgs['phone'] ??
            mapArgs['email'] ??
            '')
            .toString();
        return route(OtpVerificationScreen(
          identifier: identifier,
          email: mapArgs['email']?.toString(),
          phone: mapArgs['phone']?.toString(),
          redirectToStep2: mapArgs['redirectToStep2'] == true,
          draftId: _nullableInt(mapArgs['draftId'] ?? mapArgs['technicianId']),
        ));
      }
      return route(OtpVerificationScreen(identifier: args?.toString() ?? ''));

    case AppRoutes.forgot:
      return route(const ForgotPasswordScreen());
    case AppRoutes.reset:
      return route(ResetPasswordScreen(email: args?.toString() ?? ''));

  // ── Main fundi screens ────────────────────────────────
    case AppRoutes.home:
    case AppRoutes.notifications:
      return route(const FundiHomeScreen());
    case AppRoutes.posts:
    case AppRoutes.blog:
    case AppRoutes.createPost:
    case AppRoutes.editPost:
      return route(const FundiPostsScreen());
    case AppRoutes.portfolio:
    case AppRoutes.addPortfolio:
    case AppRoutes.editPortfolio:
      return route(const FundiPortfolioScreen());
    case AppRoutes.requests:
      return route(const FundiRequestsScreen());
    case AppRoutes.profile:
      return route(const FundiProfileScreen());
    case AppRoutes.editProfile:
      return route(const EditProfileScreen());
    case AppRoutes.manageServices:
      return route(const ManageServicesScreen());
    case AppRoutes.paymentAccount:
      return route(const PaymentAccountScreen());
    case AppRoutes.settings:
      return route(const FundiSettingsScreen());

  // ── Tickets & Jobs ────────────────────────────────────
    case AppRoutes.tickets:
      return route(const TicketsScreen());
    case AppRoutes.jobs:
      return route(const JobsScreen());

  // ── Chat ──────────────────────────────────────────────
    case AppRoutes.chatList:
      return route(const FundiChatListScreen());
    case AppRoutes.chat:
      return args is ChatConversation
          ? route(FundiChatScreen(conversation: args))
          : route(const FundiChatListScreen());

  // ── Payment ───────────────────────────────────────────
    case AppRoutes.payment:
      final mapArgs = _mapOrNull(args);
      if (mapArgs != null) {
        return route(PaymentScreen(
          reference: mapArgs['reference']?.toString() ?? 'UNKNOWN',
          requestsCount: _nullableInt(mapArgs['requestsCount']),
          customerPhone: mapArgs['customerPhone']?.toString(),
        ));
      }
      return route(const SplashScreen());

  // ── Static pages ──────────────────────────────────────
    case AppRoutes.about:
      return route(const AboutScreen());
    case AppRoutes.terms:
      return route(const TermsScreen());
    case AppRoutes.faq:
      return route(const FaqScreen());
    case AppRoutes.contactUs:
      return route(const ContactUsScreen());
    case AppRoutes.privacy:
      return route(const PrivacyPolicyScreen());

    default:
      return route(const SplashScreen());
  }
}

// ── Helpers ─────────────────────────────────────────────

Map<String, dynamic>? _mapOrNull(Object? args) =>
    (args is Map<String, dynamic> && args.isNotEmpty) ? args : null;

int _draftId(Object? args) {
  if (args is int) return args;
  if (args is String) return int.tryParse(args) ?? 0;
  if (args is num) return args.toInt();
  final map = _mapOrNull(args);
  if (map != null) {
    return _nullableInt(map['draftId'] ?? map['technicianId'] ?? map['id']) ??
        0;
  }
  return 0;
}

int? _nullableInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}