// FILE: lib/screens/fundi/fundi_home_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../config/app_routes.dart';
import '../../models/chat_user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/technician_provider.dart';
import '../../providers/request_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/job_provider.dart';
import '../../providers/ticket_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/notification_bell_icon.dart';
import '../../l10n/app_localizations.dart';

import '../chat/chat_list_screen.dart';
import 'components/floating_nav_bar.dart';
import 'components/fundi_drawer.dart';
import 'components/home_dashboard.dart';
import 'components/notifications_sheet.dart';
import 'fundi_posts_screen.dart';
import 'fundi_requests_screen.dart';
import 'profile/fundi_profile_screen.dart';

// ================================================================
// FUNDI HOME SCREEN
// ================================================================

class FundiHomeScreen extends StatefulWidget {
  const FundiHomeScreen({super.key});

  @override
  State<FundiHomeScreen> createState() => FundiHomeScreenState(); // <-- Public state
}

// Note: no underscore, so other screens can find it.
class FundiHomeScreenState extends State<FundiHomeScreen>
    with WidgetsBindingObserver {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  int _currentIndex = 0;
  bool _isRefreshing = false;

  late final NotificationProvider _notif;
  late final ChatProvider _chat;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();

    _notif = context.read<NotificationProvider>();
    _chat = context.read<ChatProvider>();

    WidgetsBinding.instance.addObserver(this);

    _screens = [
      HomeDashboard(
        onOpenRequests: () => navigateToTab(2),
        onOpenChat: () => navigateToTab(3),
      ),
      const FundiPostsScreen(),
      const FundiRequestsScreen(),
      const FundiChatListScreen(),
      const FundiProfileScreen(), // tab 5 = Settings (profile + settings menus)
    ];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initializeData();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopPolling();
    super.dispose();
  }

  /// Pause the auto-checks in the background, resume on return.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed) {
      _loadAll();
      _startPolling();
    } else if (state == AppLifecycleState.paused) {
      _stopPolling();
    }
  }

  // ==============================================================
  // AUTO CHECK (notifications every 15s, chat every 3s)
  // ==============================================================

  void _startPolling() {
    _notif.startPolling();
    _chat.startPolling();
  }

  void _stopPolling() {
    _notif.stopPolling();
    _chat.stopPolling();
  }

  // ==============================================================
  // DATA
  // ==============================================================

  /// Each load is isolated: one failing request never blocks the others.
  Future<void> _safe(Future<dynamic> Function() load) async {
    try {
      await load();
    } catch (e) {
      debugPrint('Home load error: $e');
    }
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    await Future.wait([
      _safe(() => context.read<TechnicianProvider>().fetchMyProfile()),
      _safe(() => context.read<RequestProvider>().loadMyRequests()),
      _safe(() => _notif.loadNotifications(silent: true)),
      _safe(() => context.read<JobProvider>().loadJobs()),
      _safe(() => context.read<TicketProvider>().loadTickets()),
      _safe(() => _chat.refreshConversations(silent: true)),
    ]);
  }

  void _initializeData() {
    _initializeChat();
    _loadAll();
    _startPolling();
  }

  Future<void> _manualRefresh() async {
    if (_isRefreshing) return;

    setState(() => _isRefreshing = true);

    try {
      await _loadAll();
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _initializeChat() {
    final auth = context.read<AuthProvider>();

    final user = auth.user;
    final token = auth.token;

    if (user == null || token == null) return;

    _chat.initialize(
      token: token,
      currentUser: ChatUser(
        id: user.id,
        name: user.name,
        email: user.email ?? '',
        phone: user.phone,
        avatar: null,
      ),
    );
  }

  // <-- Public so other tabs can call it
  void navigateToTab(int index) {
    if (!mounted) return;
    if (_currentIndex == index) return;
    setState(() => _currentIndex = index);
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  // ==============================================================
  // NOTIFICATIONS
  // ==============================================================

  void _showNotifications() {
    showFundiNotifications(
      context,
      onSelect: (notification) {
        _notif.markAsRead(notification['id']);
        if (mounted) _handleNotificationTap(notification);
      },
    );
  }

  void _handleNotificationTap(Map<String, dynamic> notification) {
    final type = notification['type']?.toString() ?? '';

    if (type == 'chat_message') {
      navigateToTab(3);
    } else if (type == 'new_request' ||
        type == 'request_accepted' ||
        type == 'request_rejected') {
      navigateToTab(2);
    } else {
      // Jobs and tickets now live on the dashboard (tab 0).
      navigateToTab(0);
    }
  }

  // ==============================================================
  // LOGOUT
  // ==============================================================

  Future<void> _logoutWithConfirmation(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;

    final confirm = await showConfirmationDialog(
      context,
      l10n.logout,
      l10n.logoutConfirmation,
    );

    if (confirm == true) {
      _stopPolling();
      _chat.disconnect(); // clears chat data for the next user

      if (!context.mounted) return;
      await context.read<AuthProvider>().logout();

      if (context.mounted) {
        Navigator.pushReplacementNamed(context, AppRoutes.login);
      }
    }
  }

  // ==============================================================
  // BUILD
  // ==============================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    final isDark = theme.brightness == Brightness.dark;
    final compact = MediaQuery.sizeOf(context).width < 360;

    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 0.85,
      maxScaleFactor: 1.25,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor:
        isDark ? AppTheme.darkBackground : theme.scaffoldBackgroundColor,
        drawer: FundiDrawer(onLogout: () => _logoutWithConfirmation(context)),
        appBar: AppBar(
          automaticallyImplyLeading: false,
          centerTitle: false,
          titleSpacing: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
          ),
          leading: IconButton(
            icon: const Icon(Icons.menu_rounded, color: Colors.white),
            onPressed: _openDrawer,
            tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
          ),
          title: Row(
            children: [
              Container(
                width: 4,
                height: compact ? 18 : 22,
                decoration: BoxDecoration(
                  color: AppTheme.secondary,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  l10n.fundiDashboard,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    inherit: true,
                    color: Colors.white,
                    fontSize: compact ? 18 : 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
            ],
          ),
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              tooltip: l10n.refresh,
              onPressed: _isRefreshing ? null : _manualRefresh,
              icon: _isRefreshing
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
                  : const Icon(Icons.refresh_rounded, color: Colors.white),
            ),
            // Bell updates by itself (auto-check every 15 seconds)
            NotificationBellIcon(onTap: _showNotifications),
            const SizedBox(width: 8),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final width =
            constraints.maxWidth > 900 ? 900.0 : constraints.maxWidth;

            return Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: width,
                height: constraints.maxHeight,
                child: _screens[_currentIndex],
              ),
            );
          },
        ),
        bottomNavigationBar: Consumer2<ChatProvider, RequestProvider>(
          builder: (context, chat, requests, _) => FundiFloatingNavBar(
            currentIndex: _currentIndex,
            onTap: navigateToTab,
            homeLabel: l10n.home,
            blogLabel: l10n.blog,
            requestsLabel: l10n.requests,
            chatLabel: l10n.chat,
            settingsLabel: l10n.settings,
            requestsBadge: requests.pendingCount,
            chatBadge: chat.totalUnread,
          ),
        ),
      ),
    );
  }
}