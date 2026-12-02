// lib/screens/fundi/profile/fundi_profile_screen.dart
// Tab 5 = "Settings": profile on top, settings menus below.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/app_routes.dart';
import '../../../config/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/service.dart';
import '../../../models/technician.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/service_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/technician_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/app_network_image.dart';
import '../../../widgets/confirmation_dialog.dart';
import '../../notifications/notification_list_screen.dart';
import 'change_location_screen.dart';
import 'manage_services_screen.dart';

// ─── Shared look helpers ─────────────────────────────────────────────────
Color _accent(bool isDark) => isDark ? AppTheme.secondary : AppTheme.primary;
Color _cardBg(bool isDark) => isDark ? AppTheme.darkSurface : Colors.white;
Color _cardBorder(bool isDark) => isDark
    ? AppTheme.darkBorder
    : AppTheme.borderLight.withValues(alpha: 0.30);
Color _ink(bool isDark) => isDark ? Colors.white : AppTheme.primary;
Color _muted(bool isDark) =>
    isDark ? AppTheme.darkTextSecondary : AppTheme.greyText;

bool _isCompact(BuildContext context) => MediaQuery.sizeOf(context).width < 360;
double _hPad(BuildContext context) => _isCompact(context) ? 12.0 : 16.0;

List<BoxShadow> _shadow(bool isDark) => [
  BoxShadow(
    color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.07),
    blurRadius: 16,
    offset: const Offset(0, 6),
  ),
];

/// Small yellow bar used before section titles.
Widget _accentBar({required double height}) => Container(
  width: 4,
  height: height,
  decoration: BoxDecoration(
    color: AppTheme.secondary,
    borderRadius: BorderRadius.circular(4),
  ),
);

/// Package name of this SDK, so assets resolve inside the host super-app.
const String _kAssetPackage = 'fundiapp_sdk';

String _flagAsset(String localeCode) => localeCode == 'sw'
    ? 'assets/images/tzflug.png'
    : 'assets/images/englishflug.png';

class FundiProfileScreen extends StatefulWidget {
  const FundiProfileScreen({super.key});

  @override
  State<FundiProfileScreen> createState() => _FundiProfileScreenState();
}

class _FundiProfileScreenState extends State<FundiProfileScreen> {
  /// Blocks double taps on the notification switch while it is applying.
  bool _notifBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TechnicianProvider>().fetchMyProfile();
      context.read<ServiceProvider>().fetchServices(forceRefresh: true);
    });
  }

  // ───────────── ACTIONS ─────────────

  Future<void> _refreshAll() => Future.wait([
    context.read<TechnicianProvider>().fetchMyProfile(),
    context.read<ServiceProvider>().fetchServices(forceRefresh: true),
    context.read<AuthProvider>().refreshUser(),
  ]);

  void _reloadProfile() {
    if (mounted) context.read<TechnicianProvider>().fetchMyProfile();
  }

  Future<void> _goToEditProfile() async {
    await Navigator.pushNamed(context, AppRoutes.editProfile);
    _reloadProfile();
  }

  /// Opens the manage-services flow (admin-approved changes).
  Future<void> _editServices() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ManageServicesScreen()),
    );
    _reloadProfile();
  }

  /// Location changes need a reason and admin approval.
  Future<void> _changeLocation() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ChangeLocationScreen()),
    );
    _reloadProfile();
  }

  Future<void> _logout() async {
    final l10n = AppLocalizations.of(context)!;
    final confirm = await showConfirmationDialog(
        context, l10n.logout, l10n.logoutConfirmation);
    if (confirm != true || !mounted) return;
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
  }

  /// Push notifications switch. The provider talks to FcmService, which
  /// saves the choice, deletes/restores the FCM token and tells the server.
  Future<void> _onNotificationsChanged(
      bool value, SettingsProvider settings) async {
    if (_notifBusy) return;

    // Read these BEFORE the await (no BuildContext use across async gaps).
    final messenger = ScaffoldMessenger.of(context);
    final blockedText = AppLocalizations.of(context)!.notifBlockedByOs;

    setState(() => _notifBusy = true);
    final applied = await settings.updateNotificationStatus(value);
    if (!mounted) return;
    setState(() => _notifBusy = false);

    // Turning ON failed: the phone's OS settings block this app.
    if (!applied && value) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(blockedText),
          ),
        );
    }
  }

  // ───────────── SMALL HELPERS ─────────────

  String _maskNida(String nida) {
    if (nida.length <= 8) return nida;
    return '${nida.substring(0, 4)}'
        '${'*' * (nida.length - 8)}'
        '${nida.substring(nida.length - 4)}';
  }

  String? _categoryLabel(List<Service> catalog, Service service) {
    if (service.categories.isNotEmpty) {
      return service.categories.map((c) => c.name).join(', ');
    }
    for (final s in catalog) {
      if (s.id == service.id && s.categories.isNotEmpty) {
        return s.categories.map((c) => c.name).join(', ');
      }
    }
    return null;
  }

  // ───────────── LANGUAGE SHEET ─────────────

  void _showLanguageSheet(
      SettingsProvider settings, AuthProvider auth, AppLocalizations l10n) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Future<void> pick(BuildContext ctx, String code) async {
      await settings.updateLocale(code);
      await auth.updateLocale(code);
      if (ctx.mounted) Navigator.pop(ctx);
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? AppTheme.darkBorder : Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                l10n.language,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _ink(isDark),
                ),
              ),
              const SizedBox(height: 18),
              _langTile(
                label: l10n.languageEnglish,
                localeCode: 'en',
                selected: settings.locale == 'en',
                isDark: isDark,
                onTap: () => pick(ctx, 'en'),
              ),
              const SizedBox(height: 10),
              _langTile(
                label: l10n.languageSwahili,
                localeCode: 'sw',
                selected: settings.locale == 'sw',
                isDark: isDark,
                onTap: () => pick(ctx, 'sw'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _langTile({
    required String label,
    required String localeCode,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final activeColor = _accent(isDark);

    return Material(
      color: selected ? activeColor.withValues(alpha: 0.10) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? activeColor : _cardBorder(isDark),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              _FlagPng(asset: _flagAsset(localeCode), height: 22, width: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? activeColor : _ink(isDark),
                  ),
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded, color: activeColor, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── PROFILE SECTIONS ─────────────

  Widget _titleRow(AppLocalizations l10n, bool isDark) {
    final h = _hPad(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(h + 2, 16, h, 4),
      child: Row(
        children: [
          _accentBar(height: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.settings,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: _ink(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(bool isDark, String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: _muted(isDark),
          ),
        ),
      ),
    );
  }

  Widget _infoLine(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Row(
      children: [
        Icon(icon, size: 14, color: Colors.white.withValues(alpha: 0.75)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ),
      ],
    ),
  );

  /// Rounded status badge (verified / pending).
  Widget _pill({
    required String text,
    required Color background,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w800,
          fontSize: 11,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _header(
      bool isDark, AppLocalizations l10n, AuthProvider auth, Technician? t) {
    final compact = _isCompact(context);
    final user = auth.user;
    final name = user?.name ?? '';
    final email = user?.email ?? '';
    final phone = user?.phone ?? '';
    final avatarSize = compact ? 68.0 : 84.0;
    final verified = t?.verified ?? false;

    final initial = Container(
      color: Colors.white,
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : 'F',
        style: TextStyle(
          fontSize: compact ? 30 : 38,
          fontWeight: FontWeight.w800,
          color: AppTheme.primary,
        ),
      ),
    );

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(compact ? 16 : 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primary, AppTheme.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.30),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -40,
            top: -50,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.secondary.withValues(alpha: 0.30),
                    AppTheme.secondary.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.secondary, width: 2),
                    ),
                    child: SizedBox(
                      width: avatarSize,
                      height: avatarSize,
                      child: ClipOval(
                        child: AppNetworkImage(
                          path: t?.profilePhoto,
                          fallback: initial,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Material(
                      color: AppTheme.secondary,
                      shape: const CircleBorder(
                        side: BorderSide(color: AppTheme.primary, width: 2),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _goToEditProfile,
                        child: const SizedBox(
                          width: 30,
                          height: 30,
                          child: Icon(Icons.edit_rounded,
                              size: 16, color: AppTheme.primary),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(width: compact ? 12 : 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 17 : 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: Colors.white,
                      ),
                    ),
                    if (email.isNotEmpty)
                      _infoLine(Icons.mail_outline_rounded, email),
                    if (phone.isNotEmpty)
                      _infoLine(Icons.phone_outlined, phone),
                    if (t != null) ...[
                      const SizedBox(height: 10),
                      _pill(
                        text: verified
                            ? l10n.verifiedLabel
                            : (t.verificationStatus ?? l10n.pending)
                            .toUpperCase(),
                        background:
                        verified ? AppTheme.success : AppTheme.secondary,
                        foreground:
                        verified ? Colors.white : AppTheme.primary,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card(bool isDark, {required Widget child}) {
    return Material(
      color: _cardBg(isDark),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: _cardBorder(isDark)),
      ),
      child: child,
    );
  }

  Widget _servicesCard(
      bool isDark, AppLocalizations l10n, Technician? t, List<Service> catalog) {
    final services = t?.services ?? const <Service>[];

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: _shadow(isDark),
      ),
      child: _card(
        isDark,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: _editServices,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _accent(isDark).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(Icons.build_circle_outlined,
                          color: _accent(isDark)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${l10n.servicesIOffer} (${services.length})',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: _ink(isDark),
                        ),
                      ),
                    ),
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _accent(isDark).withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(Icons.edit_outlined,
                          size: 19, color: _accent(isDark)),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: services.isEmpty
                  ? Text(
                l10n.noServicesSelected,
                style: TextStyle(fontSize: 13, color: _muted(isDark)),
              )
                  : Column(
                children: [
                  for (final s in services)
                    _serviceTile(isDark, s, _categoryLabel(catalog, s)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _serviceTile(bool isDark, Service s, String? category) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : AppTheme.navy50.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _accent(isDark).withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.name,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: _ink(isDark),
            ),
          ),
          if (category != null) ...[
            const SizedBox(height: 5),
            Text(
              category,
              style: TextStyle(fontSize: 12, color: _muted(isDark)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailsCard(bool isDark, AppLocalizations l10n, Technician? t) {
    final rows = <MapEntry<String, String>>[];

    if (t != null) {
      if ((t.bio ?? '').isNotEmpty) rows.add(MapEntry(l10n.bio, t.bio!));
      if (t.experience > 0) {
        rows.add(MapEntry(l10n.experience, '${t.experience} ${l10n.years}'));
      }
      if ((t.area ?? '').isNotEmpty) rows.add(MapEntry(l10n.area, t.area!));
      if ((t.nida ?? '').isNotEmpty) {
        rows.add(MapEntry(l10n.nidaNumber, _maskNida(t.nida!)));
      }
      rows.add(MapEntry(
        l10n.accountStatus,
        t.verified
            ? l10n.active
            : (t.verificationStatus ?? l10n.pending).toUpperCase(),
      ));
    }

    final labelW = _isCompact(context) ? 86.0 : 108.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg(isDark),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _cardBorder(isDark)),
        boxShadow: _shadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _accentBar(height: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.profileDetails,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _ink(isDark),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < rows.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: labelW,
                  child: Text(
                    rows[i].key,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _muted(isDark),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    rows[i].value,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                      color: _ink(isDark),
                    ),
                  ),
                ),
              ],
            ),
            if (i < rows.length - 1)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Divider(height: 1, color: _cardBorder(isDark)),
              ),
          ],
        ],
      ),
    );
  }

  // ───────────── MENU BUILDING BLOCKS ─────────────

  Widget _iconBadge(bool isDark, IconData icon, {Color? color}) {
    final c = color ?? _accent(isDark);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: c, size: 21),
    );
  }

  Widget _menuCard(bool isDark, List<Widget> rows) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      children.add(rows[i]);
      if (i < rows.length - 1) {
        children.add(Divider(
          height: 1,
          indent: 68,
          endIndent: 16,
          color: _cardBorder(isDark),
        ));
      }
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: _shadow(isDark),
      ),
      child: _card(isDark, child: Column(children: children)),
    );
  }

  Widget _menuTile(
      bool isDark, {
        required IconData icon,
        required String title,
        String? subtitle,
        Widget? trailing,
        Color? color,
        required VoidCallback onTap,
      }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            _iconBadge(isDark, icon, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: color ?? _ink(isDark),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: _muted(isDark)),
                    ),
                  ],
                ],
              ),
            ),
            trailing ??
                Icon(Icons.arrow_forward_ios_rounded,
                    size: 14, color: _muted(isDark)),
          ],
        ),
      ),
    );
  }

  Widget _switchTile(
      bool isDark, {
        required IconData icon,
        required String title,
        String? subtitle,
        required bool value,
        required ValueChanged<bool> onChanged,
      }) {
    final accent = _accent(isDark);
    return _menuTile(
      isDark,
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: () => onChanged(!value),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        thumbColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? accent : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected)
              ? accent.withValues(alpha: 0.45)
              : null,
        ),
      ),
    );
  }

  // ───────────── SETTINGS MENUS ─────────────

  Widget _settingsMenus(bool isDark, AppLocalizations l10n) {
    final settings = context.watch<SettingsProvider>();
    final auth = context.read<AuthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final isDarkMode = themeProvider.isDarkMode;

    return Column(
      children: [
        // ── Preferences ──
        _sectionLabel(isDark, l10n.settingsPreferences),
        _menuCard(isDark, [
          _switchTile(
            isDark,
            icon: Icons.notifications_outlined,
            title: l10n.pushNotifications,
            subtitle: l10n.receiveAlerts,
            value: settings.notificationsEnabled,
            onChanged: (val) => _onNotificationsChanged(val, settings),
          ),
          _menuTile(
            isDark,
            icon: Icons.notifications_active_rounded,
            title: l10n.viewNotifications,
            subtitle: l10n.seeAllNotifications,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const NotificationListScreen()),
            ),
          ),
          _menuTile(
            isDark,
            icon: Icons.language_outlined,
            title: l10n.language,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _FlagPng(
                    asset: _flagAsset(settings.locale), height: 20, width: 28),
                const SizedBox(width: 8),
                Text(
                  settings.locale == 'sw'
                      ? l10n.languageSwahili
                      : l10n.languageEnglish,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _accent(isDark),
                  ),
                ),
                Icon(Icons.arrow_drop_down, color: _accent(isDark)),
              ],
            ),
            onTap: () => _showLanguageSheet(settings, auth, l10n),
          ),
          _switchTile(
            isDark,
            icon: isDarkMode
                ? Icons.dark_mode_rounded
                : Icons.light_mode_rounded,
            title: l10n.settingsDarkMode,
            subtitle: isDarkMode ? l10n.settingsDarkOn : l10n.settingsLightOn,
            value: isDarkMode,
            onChanged: (val) => themeProvider
                .setThemeMode(val ? ThemeMode.dark : ThemeMode.light),
          ),
        ]),
        const SizedBox(height: 22),

        // ── Information ──
        _sectionLabel(isDark, l10n.settingsInformation),
        _menuCard(isDark, [
          _menuTile(
            isDark,
            icon: Icons.info_outline_rounded,
            title: l10n.aboutUs,
            onTap: () => Navigator.pushNamed(context, AppRoutes.about),
          ),
          _menuTile(
            isDark,
            icon: Icons.help_outline_rounded,
            title: l10n.faq,
            onTap: () => Navigator.pushNamed(context, AppRoutes.faq),
          ),
          _menuTile(
            isDark,
            icon: Icons.description_outlined,
            title: l10n.terms,
            onTap: () => Navigator.pushNamed(context, AppRoutes.terms),
          ),
          _menuTile(
            isDark,
            icon: Icons.privacy_tip_rounded,
            title: l10n.privacyPolicy,
            onTap: () => Navigator.pushNamed(context, AppRoutes.privacy),
          ),
          _menuTile(
            isDark,
            icon: Icons.contact_mail_outlined,
            title: l10n.contactUs,
            onTap: () => Navigator.pushNamed(context, AppRoutes.contactUs),
          ),
        ]),
        const SizedBox(height: 22),

        // ── Account ──
        _sectionLabel(isDark, l10n.settingsAccount),
        _menuCard(isDark, [
          _menuTile(
            isDark,
            icon: Icons.logout_rounded,
            title: l10n.logout,
            color: AppTheme.error,
            onTap: _logout,
          ),
        ]),
      ],
    );
  }

  // ───────────── BUILD ─────────────

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final tech = context.watch<TechnicianProvider>();
    final catalog = context.watch<ServiceProvider>().services;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final t = tech.technician;
    final h = _hPad(context);

    // Spinner only on the first load; later refreshes keep the page.
    final firstLoad = tech.isLoading && t == null;

    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 0.85,
      maxScaleFactor: 1.25,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _titleRow(l10n, isDark),
              Expanded(
                child: firstLoad
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                  onRefresh: _refreshAll,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(h, 12, h, 24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          children: [
                            // ── Profile ──
                            _sectionLabel(isDark, l10n.profile),
                            _header(isDark, l10n, auth, t),
                            const SizedBox(height: 18),
                            _servicesCard(isDark, l10n, t, catalog),
                            const SizedBox(height: 18),
                            _detailsCard(isDark, l10n, t),
                            const SizedBox(height: 18),
                            _menuCard(isDark, [
                              _menuTile(
                                isDark,
                                icon: Icons.edit_location_alt_outlined,
                                title: l10n.locTitle,
                                subtitle: l10n.locNeedsApproval,
                                onTap: _changeLocation,
                              ),
                              _menuTile(
                                isDark,
                                icon: Icons
                                    .account_balance_wallet_outlined,
                                title: l10n.payTitle,
                                subtitle: l10n.paySubtitle,
                                onTap: () => Navigator.pushNamed(
                                    context, AppRoutes.paymentAccount),
                              ),
                            ]),
                            const SizedBox(height: 26),

                            // ── Settings menus ──
                            _settingsMenus(isDark, l10n),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════ FLAG IMAGE ═════════════════════════════════════════════

class _FlagPng extends StatelessWidget {
  final String asset;
  final double height;
  final double width;

  const _FlagPng({required this.asset, this.height = 20, this.width = 28});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Image.asset(
        asset,
        package: _kAssetPackage,
        height: height,
        width: width,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Container(
          height: height,
          width: width,
          alignment: Alignment.center,
          color: primary.withValues(alpha: 0.10),
          child: Icon(Icons.flag_rounded, size: height * 0.7, color: primary),
        ),
      ),
    );
  }
}