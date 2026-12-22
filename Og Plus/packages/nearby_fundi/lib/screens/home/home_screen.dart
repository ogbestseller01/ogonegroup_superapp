// lib/screens/home/home_screen.dart
//
// NearbyFundi customer dashboard.
//
// Sign-in is handled by the wall dialog in the Og Plus app plus the login
// screen, so this screen has NO in-app login dialog. If it is ever opened
// without a session, it sends the user straight to the login screen.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../providers/post_provider.dart';
import '../../providers/request_provider.dart';
import '../../providers/job_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/technician_provider.dart';
import '../../providers/service_provider.dart';
import '../../providers/settings_provider.dart';

import '../../models/chat_user.dart';
import '../../l10n/app_localizations.dart';
import '../../mini_apps/nf_mini_app_launcher.dart';
import '../../mini_apps/nf_mini_apps.dart';

import 'nearby_screen.dart';
import 'blogs_screen.dart';

import '../requests/my_requests_screen.dart';
import '../jobs/jobs_screen.dart';
import '../profile/profile_screen.dart';
import '../chat/chat_list_screen.dart';

/// Warm accent used for highlights (title bar, selected icons, badges).
const Color _gold = Color(0xFFF2B93B);

/// Text/icon color that stays readable in both light and dark mode.
Color _ink(ThemeData theme) =>
    theme.brightness == Brightness.dark ? Colors.white : AppTheme.primary;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  String _currentLocale = 'en';

  // Not final: swapped when the session (and its providers) changes.
  late NotificationProvider _notif;
  late ChatProvider _chat;
  bool _pollingActive = false;
  bool _redirecting = false;

  static const double _tabletBreakpoint = 700;
  static const double _desktopBreakpoint = 1100;

  /// Tabs that draw their own app bar.
  static const Set<int> _selfContainedTabs = {2, 3};

  // ── Navigation mapping ──────────────────────────────────────────
  // Screens (IndexedStack):  0 Nearby, 1 Blog, 2 Requests, 3 Jobs, 4 Profile
  // Menu (bottom bar/rail):  0 Nearby, 1 Blog, 2 Requests, 3 Jobs, 4 CHAT,
  //                          5 Settings
  // Chat is not a tab: it opens ChatListScreen on top, so it never changes
  // _currentIndex.
  static const int _chatNavIndex = 4;
  static const int _settingsNavIndex = 5;

  int get _selectedNavIndex =>
      _currentIndex < _chatNavIndex ? _currentIndex : _settingsNavIndex;

  void _onNavSelected(int navIndex) {
    if (navIndex == _chatNavIndex) {
      HapticFeedback.selectionClick();
      _openChat();
      return;
    }
    _selectTab(navIndex == _settingsNavIndex ? 4 : navIndex);
  }

  bool get _loggedIn => context.read<AuthProvider>().isLoggedIn;

  // ================================================================
  // INIT / DISPOSE / LIFECYCLE
  // ================================================================

  @override
  void initState() {
    super.initState();
    _notif = context.read<NotificationProvider>();
    _chat = context.read<ChatProvider>();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _currentLocale = context.read<SettingsProvider>().locale;
      context.read<ServiceProvider>().fetchServices(locale: _currentLocale);

      // Chat is initialised by build() when the logged-in state is first seen.
      if (_loggedIn) _loadNotifications();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notif.stopPolling();
    _chat.stopPolling();
    super.dispose();
  }

  /// Pause the auto-checks (notifications every 2s, chat every 3s) in the
  /// background and resume them on return.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || !_loggedIn) return;

    if (state == AppLifecycleState.resumed) {
      _notif.loadNotifications(silent: true);
      _notif.startPolling();
      _chat.refreshConversations(silent: true);
      _chat.startPolling();
    } else if (state == AppLifecycleState.paused) {
      _notif.stopPolling();
      _chat.stopPolling();
    }
  }

  /// No session: go straight to the login screen (no dialog).
  void _redirectToLogin() {
    if (_redirecting) return;
    _redirecting = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
    });
  }

  List<Widget> _buildScreens() => const [
    NearbyScreen(), // 0
    BlogsScreen(), // 1
    MyRequestsScreen(), // 2
    JobsScreen(), // 3
    ProfileScreen(), // 4
  ];

  /// Also refreshes conversations so totalUnread is available on Home.
  Future<void> _initializeChat() async {
    final authProvider = context.read<AuthProvider>();
    final chatProvider = context.read<ChatProvider>();
    final user = authProvider.user;
    final token = authProvider.token;

    if (user == null || token == null) return;

    chatProvider.initialize(
      token: token,
      currentUser: ChatUser(
        id: user.id,
        name: user.name,
        email: user.email,
        phone: user.phone,
        avatar: null,
      ),
    );

    try {
      await chatProvider.refreshConversations();
    } catch (e) {
      debugPrint('Chat init / refresh error: $e');
    }

    // Keep the chat icon badge fresh (checks every few seconds).
    if (mounted) chatProvider.startPolling();
  }

  Future<void> _loadNotifications() async {
    try {
      await _notif.loadNotifications();
    } catch (e) {
      debugPrint('Notification loading error: $e');
    }
  }

  // ================================================================
  // TAB SELECTION
  // ================================================================

  void _selectTab(int index) {
    if (_currentIndex == index) return;

    HapticFeedback.selectionClick();
    setState(() => _currentIndex = index);
  }

  // ================================================================
  // ACTIONS
  // ================================================================

  void _openChat() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => ChatListScreen(onBack: () => Navigator.pop(ctx)),
      ),
    );
  }

  void _showComingSoon(String feature) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        icon: Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            color: _gold.withValues(alpha: 0.16),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.hourglass_top_rounded,
              color: _gold, size: 32),
        ),
        title: Text(
          feature,
          textAlign: TextAlign.center,
          style: GoogleFonts.nunito(
            fontWeight: FontWeight.w800,
            color: _ink(theme),
          ),
        ),
        content: Text(
          l10n.comingSoon,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.hintColor,
            height: 1.5,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding:
              const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            ),
            child: Text(l10n.done),
          ),
        ],
      ),
    );
  }

  // ================================================================
  // REFRESH
  // ================================================================

  Future<void> _refreshCurrentScreen() async {
    if (!_loggedIn) return;

    final l10n = AppLocalizations.of(context)!;

    try {
      switch (_currentIndex) {
        case 0:
          await context.read<TechnicianProvider>().refreshLastSearch();
          break;
        case 1:
          await context.read<PostProvider>().fetchPosts(refresh: true);
          break;
        case 2:
          await context.read<RequestProvider>().loadMyRequests();
          break;
        case 3:
          await context.read<JobProvider>().loadJobs();
          break;
        case 4:
          await context.read<AuthProvider>().loadUser();
          break;
      }

      if (!mounted) return;
      await _notif.loadNotifications(silent: true);

      // Also refresh chat unread count.
      if (!mounted) return;
      try {
        await context.read<ChatProvider>().refreshConversations();
      } catch (_) {}

      if (!mounted) return;
      final settings = context.read<SettingsProvider>();
      if (_currentLocale != settings.locale) {
        _currentLocale = settings.locale;
        await context
            .read<ServiceProvider>()
            .fetchServices(locale: _currentLocale);
      }

      if (!mounted) return;
      _showSnack(l10n.refreshed, AppTheme.success,
          Icons.check_circle_rounded, const Duration(seconds: 1));
    } catch (e) {
      debugPrint('Refresh error: $e');
      if (!mounted) return;
      _showSnack(l10n.refreshFailed, AppTheme.error,
          Icons.error_outline_rounded, const Duration(seconds: 3));
    }
  }

  void _showSnack(
      String message, Color color, IconData icon, Duration duration) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        duration: duration,
        backgroundColor: color,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  // ================================================================
  // NOTIFICATIONS SHEET
  // ================================================================

  void _showNotifications() {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final ink = _ink(theme);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.50,
          maxChildSize: 0.96,
          expand: false,
          builder: (sheetContext, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius:
                const BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color:
                      theme.colorScheme.onSurface.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  // ── Header ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                    child: Consumer<NotificationProvider>(
                      builder: (context, provider, _) {
                        final unread = provider.unreadCount;
                        return Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: _gold.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.notifications_active_rounded,
                                color: _gold,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.notifications,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    unread > 0
                                        ? '$unread ${l10n.unreadNotifications}'
                                        : l10n.caughtUp,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: unread > 0
                                          ? const Color(0xFFC98F00)
                                          : theme.hintColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (unread > 0)
                              TextButton.icon(
                                onPressed: () => provider.markAllAsRead(),
                                icon: const Icon(Icons.done_all_rounded,
                                    size: 18),
                                style: TextButton.styleFrom(
                                  foregroundColor: ink,
                                  backgroundColor:
                                  AppTheme.primary.withValues(alpha: 0.08),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                label: Text(
                                  l10n.markAllAsRead,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  // ── List ──
                  Expanded(
                    child: Consumer<NotificationProvider>(
                      builder: (context, provider, _) {
                        if (provider.isLoading &&
                            provider.notifications.isEmpty) {
                          return Center(
                            child: CircularProgressIndicator(
                                color: theme.primaryColor),
                          );
                        }
                        if (provider.notifications.isEmpty) {
                          return RefreshIndicator(
                            color: theme.primaryColor,
                            onRefresh: () =>
                                provider.loadNotifications(silent: true),
                            child: ListView(
                              controller: scrollController,
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(
                                  height: 320,
                                  child: _EmptyNotifications(
                                    theme: theme,
                                    title: l10n.noNotificationsYet,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return RefreshIndicator(
                          color: theme.primaryColor,
                          onRefresh: () =>
                              provider.loadNotifications(silent: true),
                          child: ListView.separated(
                            controller: scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                            itemCount: provider.notifications.length,
                            separatorBuilder: (_, __) =>
                            const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final notification =
                              provider.notifications[index];
                              return _NotificationTile(
                                notification: notification,
                                locale: _currentLocale,
                                onTap: () async {
                                  final id = notification['id'];
                                  if (id != null) {
                                    await provider.markAsRead(id.toString());
                                  }
                                  if (!mounted) return;
                                  Navigator.pop(ctx);
                                  _handleNotificationNavigation(notification);
                                },
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _handleNotificationNavigation(Map<String, dynamic> notification) {
    final type = notification['type']?.toString() ?? '';

    if (type == 'chat_message') {
      _openChat();
      return;
    }

    if (type == 'new_request' ||
        type == 'request_accepted' ||
        type == 'request_rejected') {
      _selectTab(2);
      return;
    }

    if (type.contains('job')) {
      _selectTab(3);
    }
  }

  // ================================================================
  // DRAWER
  // ================================================================

  Widget _buildDrawer(ThemeData theme, AppLocalizations l10n) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final drawerWidth = screenWidth < 400 ? screenWidth * 0.85 : 340.0;

    final user = context.watch<AuthProvider>().user;

    final name = user?.name ?? l10n.guestUser;

    // Google users often have no phone, so fall back to email.
    final phone = (user?.phone?.isNotEmpty ?? false)
        ? user!.phone!
        : (user?.email.isNotEmpty ?? false)
        ? user!.email
        : l10n.notLoggedIn;

    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';
    final ink = _ink(theme);

    return Drawer(
      width: drawerWidth,
      backgroundColor: theme.scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            // ── HEADER ──
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.paddingOf(context).top + 20,
                16,
                24,
              ),
              decoration: const BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.only(
                  bottomRight: Radius.circular(28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _gold, width: 2.5),
                        ),
                        child: CircleAvatar(
                          radius: 34,
                          backgroundColor: Colors.white,
                          child: Text(
                            initial,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded,
                            color: Colors.white),
                        style: IconButton.styleFrom(
                          backgroundColor:
                          Colors.white.withValues(alpha: 0.15),
                          shape: const CircleBorder(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.nunito(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    phone,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.nunito(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),

            // ── MENU LIST ──
            Expanded(
              child: ListView(
                padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                children: [
                  _ModernDrawerItem(
                    icon: Icons.payments_outlined,
                    label: l10n.payments,
                    ink: ink,
                    soonLabel: l10n.comingSoon,
                    onTap: () {
                      Navigator.pop(context);
                      _showComingSoon(l10n.payments);
                    },
                  ),

                  // Mini apps hosted inside NearbyFundi (registry-driven)
                  for (final app in NfMiniApps.all)
                    _ModernDrawerItem(
                      icon: app.icon,
                      label: app.label(l10n),
                      ink: ink,
                      soonLabel: app.comingSoon ? l10n.comingSoon : null,
                      onTap: () {
                        Navigator.pop(context); // close the drawer first
                        NfMiniAppLauncher.open(context, app);
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================================================================
  // NAVIGATION DATA (shared by the bottom bar and the rail)
  // ================================================================

  List<_NavSpec> _navSpecs(AppLocalizations l10n, int chatUnread) {
    return [
      _NavSpec(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        label: l10n.nearby,
      ),
      _NavSpec(
        icon: Icons.article_outlined,
        selectedIcon: Icons.article_rounded,
        label: l10n.blog,
      ),
      _NavSpec(
        icon: Icons.list_alt_outlined,
        selectedIcon: Icons.list_alt_rounded,
        label: l10n.requests,
      ),
      _NavSpec(
        icon: Icons.work_outline_rounded,
        selectedIcon: Icons.work_rounded,
        label: l10n.jobs,
      ),
      _NavSpec(
        icon: Icons.chat_bubble_outline_rounded,
        selectedIcon: Icons.chat_bubble_rounded,
        label: l10n.chat,
        badge: chatUnread,
      ),
      _NavSpec(
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings_rounded,
        label: l10n.settings,
      ),
    ];
  }

  // ================================================================
  // NAVIGATION RAIL (tablet / desktop)
  // ================================================================

  Widget _buildLargeNavigation(ThemeData theme, AppLocalizations l10n) {
    final ink = _ink(theme);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(4, 0),
          ),
        ],
      ),
      child: Consumer<ChatProvider>(
        builder: (context, chat, _) {
          final specs = _navSpecs(l10n, chat.totalUnread);

          return NavigationRail(
            backgroundColor: Colors.transparent,
            selectedIndex: _selectedNavIndex,
            onDestinationSelected: _onNavSelected,
            labelType: NavigationRailLabelType.all,
            minWidth: 86,
            groupAlignment: -0.75,
            indicatorColor: ink.withValues(alpha: 0.08),
            indicatorShape: const StadiumBorder(),
            selectedIconTheme: IconThemeData(color: ink),
            unselectedIconTheme: IconThemeData(color: theme.hintColor),
            selectedLabelTextStyle: TextStyle(
              color: ink,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
            unselectedLabelTextStyle: TextStyle(
              color: theme.hintColor,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
            destinations: [
              for (final s in specs)
                NavigationRailDestination(
                  icon: _badged(Icon(s.icon), s.badge),
                  selectedIcon: _badged(Icon(s.selectedIcon), s.badge),
                  label: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(s.label),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.only(top: 3),
                        width: identical(s, specs[_selectedNavIndex]) ? 24 : 0,
                        height: 3,
                        decoration: BoxDecoration(
                          color: _gold,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// Wraps an icon with the red unread badge when [count] > 0.
  Widget _badged(Widget icon, int count) {
    if (count <= 0) return icon;
    return Badge(
      backgroundColor: AppTheme.error,
      label: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
      child: icon,
    );
  }

  // ================================================================
  // APP BAR (responsive)
  // ================================================================

  PreferredSizeWidget _buildAppBar(ThemeData theme, AppLocalizations l10n) {
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = width < 380; // very small phones
    final buttonSize = isCompact ? 40.0 : 44.0;
    final iconSize = isCompact ? 20.0 : 22.0;

    return AppBar(
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      toolbarHeight: isCompact ? 58 : 66,
      automaticallyImplyLeading: false,
      centerTitle: false,
      leadingWidth: isCompact ? 54 : 62,
      titleSpacing: isCompact ? 4 : 8,
      iconTheme: const IconThemeData(color: Colors.white),
      systemOverlayStyle: SystemUiOverlayStyle.light,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      leading: Padding(
        padding: EdgeInsets.only(left: isCompact ? 10 : 14),
        // Center keeps the button square (it was stretched to the bar height).
        child: Center(
          child: Builder(
            builder: (barContext) {
              final unread = context.watch<ChatProvider>().totalUnread;
              return _BarButton(
                size: buttonSize,
                tooltip: l10n.menu,
                onTap: () => Scaffold.of(barContext).openDrawer(),
                child: Badge(
                  isLabelVisible: unread > 0,
                  backgroundColor: AppTheme.error,
                  smallSize: 9,
                  child: Icon(Icons.menu_rounded,
                      color: Colors.white, size: iconSize),
                ),
              );
            },
          ),
        ),
      ),
      title: Row(
        children: [
          Container(
            width: 5,
            height: isCompact ? 20 : 24,
            decoration: BoxDecoration(
              color: _gold,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          SizedBox(width: isCompact ? 8 : 10),
          Flexible(
            child: Text(
              l10n.appTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.nunito(
                fontSize: isCompact ? 18 : 21,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
      actions: [
        // Refresh
        _BarButton(
          size: buttonSize,
          tooltip: l10n.refresh,
          onTap: _refreshCurrentScreen,
          child:
          Icon(Icons.refresh_rounded, color: Colors.white, size: iconSize),
        ),
        SizedBox(width: isCompact ? 6 : 8),

        // Notifications (auto-updates every 2 seconds via provider polling)
        Consumer<NotificationProvider>(
          builder: (context, provider, _) {
            final unread = provider.unreadCount;
            return _BarButton(
              size: buttonSize,
              tooltip: l10n.notifications,
              onTap: _showNotifications,
              child: Badge(
                isLabelVisible: unread > 0,
                backgroundColor: AppTheme.error,
                label: Text(
                  unread > 9 ? '9+' : '$unread',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                child: Icon(Icons.notifications_none_rounded,
                    color: Colors.white, size: iconSize),
              ),
            );
          },
        ),
        SizedBox(width: isCompact ? 10 : 14),
      ],
    );
  }

  // ================================================================
  // BUILD
  // ================================================================

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final settings = context.watch<SettingsProvider>();
    final loggedIn = context.watch<AuthProvider>().isLoggedIn;

    // Rebuild only when the provider INSTANCE changes (new session),
    // not on every notification/chat update.
    _notif = context.select<NotificationProvider, NotificationProvider>((p) => p);
    _chat = context.select<ChatProvider, ChatProvider>((p) => p);

    // Start / stop the background checks with login state.
    if (loggedIn != _pollingActive) {
      _pollingActive = loggedIn;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (loggedIn) {
          _notif.startPolling();
          _initializeChat(); // safe to repeat; also starts chat polling
        } else {
          _notif.stopPolling();
          _chat.stopPolling();
        }
      });
    }

    if (_currentLocale != settings.locale) {
      _currentLocale = settings.locale;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<ServiceProvider>().fetchServices(locale: _currentLocale);
      });
    }

    // No session (never signed in, or signed out): straight to login.
    if (!loggedIn) {
      _redirectToLogin();
      return const Scaffold(body: SizedBox.shrink());
    }

    final screens = _buildScreens();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final largeScreen = width >= _tabletBreakpoint;
        final veryLarge = width >= _desktopBreakpoint;
        final selfContained = _selfContainedTabs.contains(_currentIndex);

        return PopScope(
          canPop: _currentIndex == 0,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _selectTab(0);
          },
          child: Scaffold(
            appBar: selfContained ? null : _buildAppBar(theme, l10n),
            drawer: _buildDrawer(theme, l10n),
            body: Row(
              children: [
                if (largeScreen) _buildLargeNavigation(theme, l10n),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: veryLarge ? 1400 : double.infinity,
                      ),
                      child: RefreshIndicator(
                        onRefresh: _refreshCurrentScreen,
                        color: theme.primaryColor,
                        backgroundColor: theme.colorScheme.surface,
                        notificationPredicate: (notification) =>
                        !selfContained && notification.depth == 0,
                        child: IndexedStack(
                          index: _currentIndex,
                          children: screens,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            bottomNavigationBar:
            largeScreen ? null : _buildBottomNavigation(theme, l10n),
          ),
        );
      },
    );
  }

  // ================================================================
  // BOTTOM NAVIGATION (6 items, responsive)
  // ================================================================

  Widget _buildBottomNavigation(ThemeData theme, AppLocalizations l10n) {
    final isDark = theme.brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = width < 380;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.04),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              isCompact ? 4 : 8,
              8,
              isCompact ? 4 : 8,
              8,
            ),
            child: Consumer<ChatProvider>(
              builder: (context, chat, _) {
                final specs = _navSpecs(l10n, chat.totalUnread);

                final count = specs.length;

                return Stack(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < count; i++)
                          _NavItem(
                            spec: specs[i],
                            selected: i == _selectedNavIndex,
                            compact: isCompact,
                            onTap: () => _onNavSelected(i),
                          ),
                      ],
                    ),
                    // Underline that slides to the active menu.
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        child: AnimatedAlign(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment(
                            -1 + 2 * _selectedNavIndex / (count - 1),
                            0,
                          ),
                          child: FractionallySizedBox(
                            widthFactor: 1 / count,
                            child: Center(
                              child: Container(
                                width: isCompact ? 20 : 26,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: _gold,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ==================================================================
// NAV SPEC + NAV ITEM
// ==================================================================

class _NavSpec {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badge;

  const _NavSpec({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.badge = 0,
  });
}

class _NavItem extends StatelessWidget {
  final _NavSpec spec;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _NavItem({
    required this.spec,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = _ink(theme);

    final pillWidth = compact ? 44.0 : 54.0;
    final pillHeight = compact ? 30.0 : 34.0;
    final iconSize = compact ? 21.0 : 24.0;
    final fontSize = compact ? 10.0 : 11.5;

    final iconColor = selected ? ink : theme.hintColor;

    Widget icon = Icon(
      selected ? spec.selectedIcon : spec.icon,
      color: iconColor,
      size: iconSize,
    );

    if (spec.badge > 0) {
      icon = Badge(
        backgroundColor: AppTheme.error,
        label: Text(
          spec.badge > 99 ? '99+' : '${spec.badge}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        child: icon,
      );
    }

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: spec.label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 9),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: pillWidth,
                  height: pillHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? ink.withValues(alpha: 0.08)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: icon,
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      spec.label,
                      maxLines: 1,
                      style: GoogleFonts.nunito(
                        fontSize: fontSize,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        color: selected ? ink : theme.hintColor,
                      ),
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

// ==================================================================
// MODERN DRAWER ITEM
// ==================================================================

class _ModernDrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color ink;
  final VoidCallback onTap;
  final String? soonLabel;

  const _ModernDrawerItem({
    required this.icon,
    required this.label,
    required this.ink,
    required this.onTap,
    this.soonLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final iconBg = isDark
        ? Colors.white.withValues(alpha: 0.1)
        : const Color(0xFFF1F5F9);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: ink, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.nunito(
                    color: ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (soonLabel != null)
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _gold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    soonLabel!,
                    style: TextStyle(
                      color: isDark ? _gold : const Color(0xFF8A6200),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                )
              else
                Icon(Icons.chevron_right_rounded,
                    color: theme.hintColor, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================================================================
// APP BAR BUTTON
// ==================================================================

class _BarButton extends StatelessWidget {
  final Widget child;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  const _BarButton({
    required this.child,
    required this.tooltip,
    required this.onTap,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: size,
            height: size,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

// ==================================================================
// EMPTY NOTIFICATIONS
// ==================================================================

class _EmptyNotifications extends StatelessWidget {
  final ThemeData theme;
  final String title;

  const _EmptyNotifications({required this.theme, required this.title});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ink = _ink(theme);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: _gold.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.notifications_none_rounded,
                  size: 44, color: ink),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.notifyWhenNew,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.hintColor,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================================================================
// NOTIFICATION TILE
// ==================================================================

class _NotificationTile extends StatelessWidget {
  final Map<String, dynamic> notification;
  final VoidCallback onTap;
  final String locale;

  const _NotificationTile({
    required this.notification,
    required this.onTap,
    required this.locale,
  });

  String _getTypeLabel(String? type, AppLocalizations l10n) {
    switch (type) {
      case 'chat_message':
        return l10n.chatLabel;
      case 'new_request':
        return l10n.newRequestLabel;
      case 'request_accepted':
        return l10n.requestAcceptedLabel;
      case 'request_rejected':
        return l10n.requestRejectedLabel;
      default:
        return l10n.notificationLabel;
    }
  }

  IconData _getIcon(String? type) {
    switch (type) {
      case 'chat_message':
        return Icons.chat_bubble_outline_rounded;
      case 'new_request':
        return Icons.request_page_outlined;
      case 'request_accepted':
        return Icons.check_circle_outline_rounded;
      case 'request_rejected':
        return Icons.cancel_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  Color _getIconColor(String? type, ThemeData theme) {
    switch (type) {
      case 'request_accepted':
        return AppTheme.success;
      case 'request_rejected':
        return AppTheme.error;
      case 'chat_message':
        return theme.brightness == Brightness.dark
            ? const Color(0xFF6DB6F2)
            : AppTheme.accent;
      default:
        return _ink(theme);
    }
  }

  String _formatCreatedAt(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) return '';
    try {
      DateTime dateTime = DateTime.parse(value.toString());
      if (dateTime.isUtc) dateTime = dateTime.toLocal();

      final day = dateTime.day.toString().padLeft(2, '0');
      final month = dateTime.month.toString().padLeft(2, '0');
      final year = dateTime.year.toString();
      final hour12 = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
      final hour = hour12.toString().padLeft(2, '0');
      final minute = dateTime.minute.toString().padLeft(2, '0');
      final period = dateTime.hour >= 12 ? 'PM' : 'AM';

      return '$day/$month/$year • $hour:$minute $period';
    } catch (e) {
      debugPrint('Invalid notification created_at: $value');
      return value.toString();
    }
  }

  /// Relative time, localized for English and Swahili.
  String _getRelativeTime(dynamic value, AppLocalizations l10n) {
    if (value == null) return '';
    try {
      DateTime dateTime = DateTime.parse(value.toString());
      if (dateTime.isUtc) dateTime = dateTime.toLocal();

      final diff = DateTime.now().difference(dateTime);

      if (diff.inSeconds < 30) return l10n.justNow;
      if (diff.inMinutes < 60) return l10n.minAgo(diff.inMinutes);
      if (diff.inHours < 24) return l10n.hrAgo(diff.inHours);
      if (diff.inDays == 1) {
        // Keep existing localized “Yesterday / Jana” behavior
        return locale == 'sw' ? 'Jana' : 'Yesterday';
      }
      if (diff.inDays < 7) return l10n.daysAgo(diff.inDays);
      return _formatCreatedAt(value);
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final ink = _ink(theme);

    final isRead = context.read<NotificationProvider>().isRead(notification);

    final title = notification['title']?.toString() ?? l10n.notificationLabel;
    final body = notification['body']?.toString() ?? '';
    final type = notification['type']?.toString() ?? '';
    final relativeTime = _getRelativeTime(notification['created_at'], l10n);
    final iconColor = _getIconColor(type, theme);

    final unreadBg = isDark
        ? _gold.withValues(alpha: 0.08)
        : _gold.withValues(alpha: 0.10);

    return Material(
      color: isRead ? theme.colorScheme.surface : unreadBg,
      elevation: isRead ? 0 : 1,
      shadowColor: Colors.black.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isRead
                  ? theme.dividerColor.withValues(alpha: 0.5)
                  : _gold.withValues(alpha: 0.6),
              width: 1.2,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(_getIcon(type), color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.nunito(
                              fontSize: 14.5,
                              height: 1.25,
                              color: ink,
                              fontWeight:
                              isRead ? FontWeight.w600 : FontWeight.w800,
                            ),
                          ),
                        ),
                        if (!isRead)
                          Container(
                            width: 9,
                            height: 9,
                            margin: const EdgeInsets.only(left: 8),
                            decoration: const BoxDecoration(
                              color: _gold,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.35,
                          color: theme.textTheme.bodySmall?.color
                              ?.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (type.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: iconColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _getTypeLabel(type, l10n),
                              style: GoogleFonts.nunito(
                                color: iconColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        if (relativeTime.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.schedule_rounded,
                                  size: 13, color: theme.hintColor),
                              const SizedBox(width: 3),
                              Text(
                                relativeTime,
                                style: GoogleFonts.nunito(
                                  color: theme.hintColor,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}