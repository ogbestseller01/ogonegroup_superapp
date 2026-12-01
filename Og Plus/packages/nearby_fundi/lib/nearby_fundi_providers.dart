// packages/nearby_fundi/lib/nearby_fundi_providers.dart
//
// The ONLY provider list for NearbyFundi (standalone + embedded).
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'app_navigator.dart' show navigatorKey;
import 'providers/auth_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/job_provider.dart';
import 'providers/location_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/post_provider.dart';
import 'providers/request_provider.dart';
import 'providers/service_provider.dart';
import 'providers/session_scoped.dart';
import 'providers/settings_provider.dart';
import 'providers/static_page_provider.dart';
import 'providers/technician_provider.dart';
import 'providers/theme_provider.dart';

List<SingleChildWidget> nearbyFundiProviders() => [
  // Pass navigatorKey so AuthProvider can redirect on session expiry.
  ChangeNotifierProvider<AuthProvider>(
    create: (_) => AuthProvider(navigatorKey: navigatorKey),
  ),

  // Device-level (not per user)
  ChangeNotifierProvider(create: (_) => SettingsProvider()),
  ChangeNotifierProvider(create: (_) => ThemeProvider()),
  ChangeNotifierProvider(create: (_) => LocationProvider()),
  ChangeNotifierProvider(create: (_) => StaticPageProvider()),
  ChangeNotifierProvider(create: (_) => ServiceProvider()),

  // Per-user: rebuilt on every logout / login / user switch
  perSession<PostProvider>(() => PostProvider()),
  perSession<RequestProvider>(() => RequestProvider()),
  perSession<JobProvider>(() => JobProvider()),
  perSession<TechnicianProvider>(() => TechnicianProvider()),
  perSession<NotificationProvider>(() => NotificationProvider()),
  perSession<ChatProvider>(() => ChatProvider()),
];