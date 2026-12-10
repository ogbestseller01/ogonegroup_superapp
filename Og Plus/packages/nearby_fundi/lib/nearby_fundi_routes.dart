// packages/nearby_fundi/lib/nearby_fundi_routes.dart
//
// The ONLY route generator for NearbyFundi.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config/app_routes.dart';
import 'config/app_theme.dart';
import 'l10n/app_localizations.dart';
import 'models/chat_conversation.dart';
import 'providers/auth_provider.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/otp_verification_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/registration_success_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/chat/chat_list_screen.dart';
import 'screens/chat/chat_screen.dart';
import 'screens/home/blogs_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/home/post_detail_screen.dart';
import 'screens/jobs/job_detail_screen.dart';
import 'screens/jobs/jobs_screen.dart';
// ✅ FIXED: Pointing to the correct local path (jobs, not tickets)
import 'screens/jobs/ticket_detail_screen.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile/edit_profile_screen.dart';
import 'screens/profile/settings_screen.dart';
import 'screens/requests/my_requests_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/static/about_screen.dart';
import 'screens/static/contact_us_screen.dart';
import 'screens/static/faq_screen.dart';
import 'screens/static/privacy_policy_screen.dart';
import 'screens/static/terms_screen.dart';
import 'screens/technicians/technician_detail_screen.dart';
import 'screens/tickets/tickets_screen.dart';
import 'services/api_service.dart';

Route<dynamic> generateNearbyFundiRoute(RouteSettings routeSettings) {
  final Object? args = routeSettings.arguments;

  MaterialPageRoute<dynamic> route(Widget page) =>
      MaterialPageRoute<dynamic>(builder: (_) => page, settings: routeSettings);

  switch (routeSettings.name) {
    case AppRoutes.splash:
      return route(const SplashScreen());
    case AppRoutes.onboarding:
      return route(const OnboardingScreen());
    case AppRoutes.login:
      return route(const LoginScreen());
    case AppRoutes.register:
      return route(const RegisterScreen());
    case AppRoutes.otp:
    // arguments: String email  OR  {email, sentTo, channel, otpSent}
      return route(_otpPage(args));
    case AppRoutes.registrationSuccess:
      return route(const RegistrationSuccessScreen());
    case AppRoutes.forgot:
      return route(const ForgotPasswordScreen());
    case AppRoutes.reset:
      return route(ResetPasswordScreen(email: _stringArg(args)));
    case AppRoutes.home:
      return route(const HomeScreen());
    case AppRoutes.blogs:
      final techId = _intArg(args);
      return route(BlogsScreen(technicianId: techId > 0 ? techId : null));
    case AppRoutes.technicianDetail:
      return route(TechnicianDetailScreen(technicianId: _intArg(args)));
    case AppRoutes.postDetail:
      return route(PostDetailScreen(postId: _intArg(args)));
    case AppRoutes.myRequests:
      return route(const MyRequestsScreen());
    case AppRoutes.editProfile:
      return route(const EditProfileScreen());
    case AppRoutes.settings:
      return route(const SettingsScreen());
    case AppRoutes.about:
      return route(const AboutScreen());
    case AppRoutes.terms:
      return route(const TermsScreen());
    case AppRoutes.faq:
      return route(const FaqScreen());
    case AppRoutes.contactUs:
      return route(const ContactUsScreen());
    case AppRoutes.chatList:
      return route(const ChatListScreen());
    case AppRoutes.chatScreen:
      if (args is ChatConversation) {
        return route(ChatScreen(conversation: args));
      }
      final fundiUserId = _intArg(args);
      if (fundiUserId > 0) {
        return route(_ChatLauncher(fundiUserId: fundiUserId));
      }
      return route(const ChatListScreen());
    case AppRoutes.jobs:
    // Built WITH settings so AppRoutes.jobs stays on the stack and
    // "Back to jobs" (popUntil) works from job/ticket detail.
      return route(const JobsScreen());
    case AppRoutes.jobDetail:
      return route(JobDetailScreen(jobId: _intArg(args)));
    case AppRoutes.tickets:
      return route(const TicketsScreen());
    case AppRoutes.ticketDetail:
    // ✅ FIXED: using builder properly to generate the widget from arguments
      return MaterialPageRoute<dynamic>(
        settings: routeSettings, // keep the name: "Back to jobs" relies on it
        builder: (_) => TicketDetailScreen.fromArguments(routeSettings.arguments),
      );
    case AppRoutes.notifications:
      return route(const NotificationsScreen());
    case AppRoutes.privacyPolicy:
      return route(const PrivacyPolicyScreen());
    default:
      return route(const SplashScreen());
  }
}

/// Builds the OTP screen from route arguments (plain email or a map).
Widget _otpPage(Object? args) {
  if (args is Map) {
    return OtpVerificationScreen(
      email: args['email']?.toString() ?? '',
      sentTo: args['sentTo']?.toString(),
      channel: args['channel']?.toString(),
      otpSent: args['otpSent'] != false,
    );
  }
  return OtpVerificationScreen(email: _stringArg(args));
}

// ============================================================
// CHAT LAUNCHER
// ============================================================

enum _LaunchError { signIn, failed }

class _ChatLauncher extends StatefulWidget {
  const _ChatLauncher({required this.fundiUserId});

  final int fundiUserId;

  @override
  State<_ChatLauncher> createState() => _ChatLauncherState();
}

class _ChatLauncherState extends State<_ChatLauncher> {
  _LaunchError? _error;

  /// Only set when the SERVER answered with a message.
  String? _serverMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  void _fail(_LaunchError error, [String? serverMessage]) {
    if (!mounted) return;
    setState(() {
      _error = error;
      _serverMessage = serverMessage;
    });
  }

  Future<void> _open() async {
    if (!mounted) return;
    setState(() {
      _error = null;
      _serverMessage = null;
    });

    try {
      final myId = int.tryParse('${context.read<AuthProvider>().user?.id}') ?? 0;
      if (myId == 0) return _fail(_LaunchError.signIn);

      final res = await ApiService().getOrCreateConversation(
        customerId: myId,
        fundiId: widget.fundiUserId,
      );

      if (!res.success || res.data is! Map) {
        return _fail(
          _LaunchError.failed,
          res.statusCode != null ? res.message : null,
        );
      }

      final raw = Map<String, dynamic>.from(res.data as Map);
      final data = raw['conversation'] is Map
          ? Map<String, dynamic>.from(raw['conversation'] as Map)
          : raw;
      final conversation = ChatConversation.fromJson(data);

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(conversation: conversation),
        ),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('[ChatLauncher] $e');
      _fail(_LaunchError.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final message = switch (_error) {
      null => null,
      _LaunchError.signIn => l10n.chatSignInAgain,
      _LaunchError.failed => (_serverMessage?.isNotEmpty ?? false)
          ? _serverMessage!
          : l10n.chatOpenFailed,
    };

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        title: Text(l10n.chat),
      ),
      body: Center(
        child: message == null
            ? const CircularProgressIndicator(color: AppTheme.primary)
            : Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _open,
                child: Text(l10n.chatRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// ROUTE ARGUMENT HELPERS
// ============================================================

int _intArg(Object? args) {
  if (args is int) return args;
  if (args is String) return int.tryParse(args) ?? 0;

  if (args is Map) {
    final value = args['id'] ??
        args['jobId'] ??
        args['technicianId'] ??
        args['postId'] ??
        args['requestId'] ??
        args['userId'];

    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
  }

  return 0;
}

String _stringArg(Object? args) {
  if (args is String) return args;
  if (args is Map) return args['email']?.toString() ?? '';
  return '';
}