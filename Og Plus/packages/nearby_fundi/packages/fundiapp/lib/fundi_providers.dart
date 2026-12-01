// packages/nearby_fundi/packages/fundiapp/lib/fundi_providers.dart
//
// The ONLY provider list. Used by main.dart (standalone) and
// fundi_mini.dart (embedded mode).
import 'package:fundiapp_sdk/payments/chanel/mock_channel.dart';
import 'package:fundiapp_sdk/payments/provider/payment_provider.dart';
import 'package:fundiapp_sdk/providers/auth_provider.dart';
import 'package:fundiapp_sdk/providers/chat_provider.dart';
import 'package:fundiapp_sdk/providers/job_provider.dart';
import 'package:fundiapp_sdk/providers/notification_provider.dart';
import 'package:fundiapp_sdk/providers/portfolio_provider.dart';
import 'package:fundiapp_sdk/providers/post_provider.dart';
import 'package:fundiapp_sdk/providers/request_provider.dart';
import 'package:fundiapp_sdk/providers/service_provider.dart';
import 'package:fundiapp_sdk/providers/settings_provider.dart';
import 'package:fundiapp_sdk/providers/static_page_provider.dart';
import 'package:fundiapp_sdk/providers/subscription_provider.dart';
import 'package:fundiapp_sdk/providers/technician_provider.dart';
import 'package:fundiapp_sdk/providers/theme_provider.dart';
import 'package:fundiapp_sdk/providers/ticket_provider.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'app_navigator.dart';



/// Pass [authProvider] when the caller already created (and owns) one,
/// e.g. main.dart registers it in ProviderRegistry before runApp.
/// Without it, a new AuthProvider is created and disposed by Provider.
List<SingleChildWidget> fundiAppProviders({AuthProvider? authProvider}) {
  return [
    if (authProvider != null)
      ChangeNotifierProvider<AuthProvider>.value(value: authProvider)
    else
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(navigatorKey: navigatorKey),
      ),
    ChangeNotifierProvider(create: (_) => SettingsProvider()),
    ChangeNotifierProvider(create: (_) => ThemeProvider()),
    ChangeNotifierProvider(create: (_) => ServiceProvider()),
    ChangeNotifierProvider(create: (_) => TechnicianProvider()),
    ChangeNotifierProvider(create: (_) => RequestProvider()),
    ChangeNotifierProvider(create: (_) => JobProvider()),
    ChangeNotifierProvider(create: (_) => PortfolioProvider()),
    ChangeNotifierProvider(create: (_) => PostProvider()),
    ChangeNotifierProvider(create: (_) => ChatProvider()),
    ChangeNotifierProvider(create: (_) => NotificationProvider()),
    ChangeNotifierProvider(create: (_) => SubscriptionProvider()),
    ChangeNotifierProvider(create: (_) => TicketProvider()),
    ChangeNotifierProvider(create: (_) => StaticPageProvider()),
    ChangeNotifierProvider(
      create: (_) => PaymentProvider(channel: MockPaymentChannel()),
    ),
  ];
}