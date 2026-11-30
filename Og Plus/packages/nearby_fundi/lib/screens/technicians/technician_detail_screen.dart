// Technician profile.
//
// Temporary service selection (booking flow):
// • The service searched on the Nearby screen arrives already ticked, if this
//   technician offers it. The user can switch or untick it.
// • The tick lives only in this screen's state. It is dropped once a request
//   to this technician is active, or when the screen is closed.
// • BookingPrefill is overridden only while the booking dialog is open, then
//   restored, so nothing chosen here leaks back into the search.

// App-wide move to package:material_ui is tracked separately; the two
// libraries' types cannot be mixed, so it must not be done file by file.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/service.dart';
import '../../models/service_matcher.dart';
import '../../providers/technician_provider.dart';
import '../../providers/request_provider.dart';
import '../../providers/service_provider.dart';
import '../../providers/settings_provider.dart';
import '../../utils/image_utils.dart';
import '../../models/technician.dart';
import '../../l10n/app_localizations.dart';
import '../../config/app_theme.dart';
import '../../config/app_routes.dart';
import '../../widgets/request_dialog.dart';
import '../../utils/booking_prefill.dart';

const Color _gold = Color(0xFFF2B93B);
const Color _darkAccent = Color(0xFF6DB6F2);

/// AppTheme.primary is too dark to read on dark surfaces.
Color _accentInk(ThemeData theme) =>
    theme.brightness == Brightness.dark ? _darkAccent : AppTheme.primary;

/// One selectable service on this technician's profile.
class _ServiceOption {
  final String name;

  /// Id from the technician's service list; null when unknown.
  final int? serviceId;
  final ServicePrice? price;

  const _ServiceOption({required this.name, this.serviceId, this.price});
}

/// The temporary pick for this visit.
class _ServiceSelection {
  /// Matches [_ServiceOption.name].
  final String optionName;

  /// Catalog service id; null when unknown (never invented).
  final int? serviceId;

  const _ServiceSelection({required this.optionName, this.serviceId});
}

class TechnicianDetailScreen extends StatefulWidget {
  final int technicianId;

  const TechnicianDetailScreen({
    super.key,
    required this.technicianId,
  });

  @override
  State<TechnicianDetailScreen> createState() => _TechnicianDetailScreenState();
}

class _TechnicianDetailScreenState extends State<TechnicianDetailScreen> {
  bool _isLoading = true;
  String? _error;

  /// What the search carried in, captured before anything else can change it.
  late final ServicePrefillSnapshot _carried;

  _ServiceSelection? _selection;

  /// Carried service shown first in the list.
  String? _carriedOptionName;

  /// Set when the searched service is not on this technician's list.
  String? _unlistedServiceName;

  /// The carried selection is applied once, so a refresh never undoes the
  /// user's own change.
  bool _carriedApplied = false;
  bool _isDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _carried = BookingPrefill.snapshotService();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final technicianProvider = context.read<TechnicianProvider>();
      final requestProvider = context.read<RequestProvider>();
      final serviceProvider = context.read<ServiceProvider>();
      // Without the locale the shared service list would reset to English.
      final locale = context.read<SettingsProvider>().locale;

      await technicianProvider.fetchTechnicianWithPortfolios(widget.technicianId);

      await Future.wait([
        requestProvider.loadMyRequests(),
        serviceProvider.fetchServices(locale: locale),
      ]);

      if (!mounted) return;
      final tech = technicianProvider.currentTechnician;
      setState(() {
        _isLoading = false;
        if (tech != null && tech.id == widget.technicianId) {
          _applyCarriedSelection(tech, serviceProvider.localizedServices);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  // ── Temporary service selection ─────────────────────────────

  /// Priced services first, then any listed service that has no price row.
  List<_ServiceOption> _serviceOptions(Technician tech) {
    int? idFor(String name) {
      for (final s in tech.serviceObjects) {
        if (s.id > 0 && ServiceMatcher.sameName(s.name, name)) return s.id;
      }
      return null;
    }

    final options = <_ServiceOption>[];
    bool listed(String name) =>
        options.any((o) => ServiceMatcher.sameName(o.name, name));

    for (final p in tech.servicePrices) {
      if (p.name.trim().isEmpty || listed(p.name)) continue;
      options.add(
          _ServiceOption(name: p.name, serviceId: idFor(p.name), price: p));
    }
    for (final s in tech.serviceObjects) {
      if (s.name.trim().isEmpty || listed(s.name)) continue;
      options.add(
          _ServiceOption(name: s.name, serviceId: s.id > 0 ? s.id : null));
    }
    return options;
  }

  /// The catalog id wins over the profile's own ids, because it is the id the
  /// booking API expects. ServicePrice.id is deliberately never used.
  int? _bookingServiceId(_ServiceOption option, List<Service> catalog) {
    for (final s in catalog) {
      if ([s.name, s.nameEn, s.nameSw]
          .any((n) => n != null && ServiceMatcher.sameName(n, option.name))) {
        return s.id;
      }
    }
    return option.serviceId;
  }

  void _applyCarriedSelection(Technician tech, List<Service> catalog) {
    if (_carriedApplied) return;

    final options = _serviceOptions(tech);
    if (options.isEmpty) return;
    _carriedApplied = true;

    // A request is already active: there is nothing left to select.
    if (context.read<RequestProvider>().hasActiveRequest(tech.id)) return;

    final carriedId = _carried.id;
    final query = _carried.query?.trim() ?? '';

    Service? service;
    if (carriedId != null) {
      for (final s in catalog) {
        if (s.id == carriedId) {
          service = s;
          break;
        }
      }
    } else if (query.isNotEmpty) {
      service = ServiceMatcher.autoSelect(query, catalog, _locale);
    }

    final names = <String?>[
      _carried.name,
      service?.name,
      service?.nameEn,
      service?.nameSw,
    ].whereType<String>().where((n) => n.trim().isNotEmpty).toList();

    _ServiceOption? match;
    for (final o in options) {
      if (names.any((n) => ServiceMatcher.sameName(n, o.name))) {
        match = o;
        break;
      }
    }
    if (match == null && carriedId != null && carriedId > 0) {
      for (final o in options) {
        if (o.serviceId == carriedId) {
          match = o;
          break;
        }
      }
    }
    // Typed text only, for example when the catalog had not loaded.
    if (match == null && carriedId == null && query.isNotEmpty) {
      final found = ServiceMatcher.autoSelect(
        query,
        [
          for (var i = 0; i < options.length; i++)
            Service(id: i, name: options[i].name),
        ],
        _locale,
      );
      if (found != null) match = options[found.id];
    }

    if (match != null) {
      _carriedOptionName = match.name;
      _selection = _ServiceSelection(
        optionName: match.name,
        serviceId:
        carriedId ?? service?.id ?? _bookingServiceId(match, catalog),
      );
    } else if (carriedId != null && names.isNotEmpty) {
      _unlistedServiceName = names.first;
    }
  }

  String get _locale => context.read<SettingsProvider>().locale;

  /// Tap to tick; tap the ticked service again to untick.
  void _toggleService(_ServiceOption option) {
    final isSelected = _selection?.optionName == option.name;
    final catalog = context.read<ServiceProvider>().localizedServices;

    setState(() {
      _unlistedServiceName = null;
      _selection = isSelected
          ? null
          : _ServiceSelection(
        optionName: option.name,
        serviceId: _bookingServiceId(option, catalog),
      );
    });
  }

  Future<void> _showRequestModal(Technician tech) async {
    if (_isDialogOpen) return; // guards against a double tap
    _isDialogOpen = true;

    final requestProvider = context.read<RequestProvider>();
    final previous = BookingPrefill.snapshotService();

    // A profile that lists no services keeps the search values untouched.
    if (_serviceOptions(tech).isNotEmpty) {
      final selection = _selection;
      BookingPrefill.setService(
        id: selection?.serviceId,
        name: selection?.optionName,
        query: selection?.optionName,
      );
    }

    bool? sent;
    try {
      // The dialog returns true when the request was sent.
      sent = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        barrierDismissible: false,
        builder: (dialogContext) => RequestDialog(technician: tech),
      );
    } finally {
      // Ignored automatically if the session ended while the dialog was open.
      BookingPrefill.restoreService(previous);
      _isDialogOpen = false;
    }

    if (!mounted) return;

    // Cancelled or failed: keep the tick for the next attempt.
    if (sent != true && !requestProvider.hasActiveRequest(tech.id)) return;

    setState(() {
      _selection = null;
      _carriedOptionName = null;
      _unlistedServiceName = null;
    });

    // Sent, but the list is not updated yet: reload so the button changes.
    if (!requestProvider.hasActiveRequest(tech.id)) {
      await requestProvider.loadMyRequests();
    }
  }

  /// Returns to wherever the user came from, keeping search results intact.
  void _goBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacementNamed(AppRoutes.home);
    }
  }

  void _showPortfolioModal(PortfolioItem item, List<PortfolioItem> items, int initialIndex) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PortfolioModal(
        items: items,
        initialIndex: initialIndex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final technicianProvider = context.watch<TechnicianProvider>();
    final requestProvider = context.watch<RequestProvider>();
    final tech = technicianProvider.currentTechnician;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final alreadySent =
        tech != null && requestProvider.hasActiveRequest(tech.id);
    final selection = alreadySent ? null : _selection;

    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth > 600;
    final horizontalPadding = isTablet ? 32.0 : 16.0;
    final portfolioColumns = isTablet ? 3 : 2;

    if (_isLoading || technicianProvider.isLoading) {
      return Scaffold(
        appBar: _buildAppBar(l10n, theme),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null || technicianProvider.error != null || tech == null) {
      return Scaffold(
        appBar: _buildAppBar(l10n, theme),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded, size: 56, color: AppTheme.error),
                const SizedBox(height: 16),
                Text(
                  technicianProvider.error ?? _error ?? l10n.technicianNotFound,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _loadData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  ),
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: _buildAppBar(l10n, theme, techName: tech.name),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeroProfile(tech, l10n, theme),
                if (tech.bio != null && tech.bio!.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _buildBioSection(tech.bio!, l10n, theme),
                ],
                const SizedBox(height: 24),
                _buildServicesSection(
                    tech, selection, alreadySent, l10n, theme),
                const SizedBox(height: 24),
                _buildPortfolioSection(
                  tech,
                  portfolioColumns,
                  l10n,
                  theme,
                  _showPortfolioModal,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _buildBookingBar(
          tech, selection, alreadySent, l10n, theme),
    );
  }

  Widget _buildBookingBar(
      Technician tech,
      _ServiceSelection? selection,
      bool alreadySent,
      AppLocalizations l10n,
      ThemeData theme,
      ) {
    final ink = _accentInk(theme);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.3)),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 768),
              child: alreadySent
                  ? _buildAlreadySentWidget(l10n, theme)
                  : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (selection != null) ...[
                    Row(
                      children: [
                        Icon(Icons.check_circle_rounded,
                            size: 18, color: ink),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${l10n.profileSelectedService}: '
                                '${selection.optionName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.profileClearSelection,
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () => setState(() => _selection = null),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  ElevatedButton.icon(
                    onPressed: () => _showRequestModal(tech),
                    icon: const Icon(Icons.handyman_rounded,
                        color: Colors.white, size: 20),
                    label: Text(
                      selection == null
                          ? l10n.requestThisFundi
                          : l10n.profileRequestService(selection.optionName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(AppLocalizations l10n, ThemeData theme, {String? techName}) {
    return AppBar(
      title: Text(
        techName ?? l10n.technician,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
        onPressed: _goBack,
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          onPressed: _loadData,
          tooltip: l10n.refresh,
        ),
      ],
      backgroundColor: AppTheme.primary,
      elevation: 0,
      scrolledUnderElevation: 0,
    );
  }

  Widget _buildHeroProfile(Technician tech, AppLocalizations l10n, ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 44,
                backgroundColor: AppTheme.primary.withValues(alpha: 0.10),
                backgroundImage: tech.profilePhoto != null
                    ? NetworkImage(ImageUtils.getFullImageUrl(tech.profilePhoto!))
                    : null,
                child: tech.profilePhoto == null
                    ? Text(
                  tech.name.isNotEmpty ? tech.name[0].toUpperCase() : '?',
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                )
                    : null,
              ),
              Positioned(
                bottom: 2,
                right: 2,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: tech.isOnline ? Colors.green : Colors.grey,
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.colorScheme.surface, width: 2.5),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  tech.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 21,
                  ),
                ),
              ),
              if (tech.verified)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Icon(Icons.verified_rounded, color: AppTheme.accent, size: 20),
                ),
            ],
          ),
          if (tech.area != null) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_on_rounded, size: 16, color: AppTheme.error),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    tech.area!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: theme.hintColor, fontSize: 13.5),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Divider(height: 1, color: theme.dividerColor.withValues(alpha: 0.4)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _statItem(
                  Icons.star_rounded,
                  tech.rating.toStringAsFixed(1),
                  l10n.rating,
                  AppTheme.secondary,
                  theme,
                ),
              ),
              Container(width: 1, height: 36, color: theme.dividerColor.withValues(alpha: 0.4)),
              Expanded(
                child: _statItem(
                  Icons.work_history_rounded,
                  tech.completedJobsCount.toString(),
                  l10n.jobsCompleted,
                  AppTheme.primary,
                  theme,
                ),
              ),
              Container(width: 1, height: 36, color: theme.dividerColor.withValues(alpha: 0.4)),
              Expanded(
                child: _statItem(
                  Icons.work_outline_rounded,
                  '${tech.experience} ${l10n.years}',
                  l10n.experience,
                  AppTheme.primary,
                  theme,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statItem(IconData icon, String value, String label, Color color, ThemeData theme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: theme.hintColor, fontSize: 12),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text, ThemeData theme, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildBioSection(String bio, AppLocalizations l10n, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(l10n.about, theme),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor.withValues(alpha: 0.3)),
          ),
          child: Text(
            bio,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5, fontSize: 14.5),
          ),
        ),
      ],
    );
  }

  Widget _buildServicesSection(
      Technician tech,
      _ServiceSelection? selection,
      bool alreadySent,
      AppLocalizations l10n,
      ThemeData theme,
      ) {
    final options = _serviceOptions(tech);

    // The searched service is listed first so its tick is easy to see.
    final carriedIndex =
    options.indexWhere((o) => o.name == _carriedOptionName);
    if (carriedIndex > 0) options.insert(0, options.removeAt(carriedIndex));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(l10n.servicesAndRate, theme),
        if (options.isNotEmpty && !alreadySent) ...[
          if (_unlistedServiceName != null)
            _buildUnlistedNotice(_unlistedServiceName!, l10n, theme)
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                l10n.profileTapToSelectService,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.hintColor, fontSize: 12.5),
              ),
            ),
        ],
        for (var i = 0; i < options.length; i++) ...[
          if (i != 0) const SizedBox(height: 8),
          _buildServiceTile(
            options[i],
            selected: selection?.optionName == options[i].name,
            onTap: alreadySent ? null : () => _toggleService(options[i]),
            l10n: l10n,
            theme: theme,
          ),
        ],
        if (tech.hourlyRate != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.schedule_rounded,
                    color: _accentInk(theme), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.hourlyRate,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
                Text(
                  '${l10n.tzs} ${tech.hourlyRate!.toStringAsFixed(0)}',
                  style: TextStyle(
                    color: _accentInk(theme),
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildUnlistedNotice(
      String service, AppLocalizations l10n, ThemeData theme) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.profileServiceNotListed(service),
              style: theme.textTheme.bodySmall
                  ?.copyWith(fontWeight: FontWeight.w600, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServiceTile(
      _ServiceOption option, {
        required bool selected,
        required VoidCallback? onTap,
        required AppLocalizations l10n,
        required ThemeData theme,
      }) {
    final ink = _accentInk(theme);
    final price = option.price;
    final hasPrice =
        price != null && (price.minPrice > 0 || price.maxPrice > 0);

    return Semantics(
      button: onTap != null,
      selected: selected,
      child: Material(
        color: selected
            ? Color.alphaBlend(
            ink.withValues(alpha: 0.10), theme.colorScheme.surface)
            : theme.colorScheme.surface,
        animationDuration: const Duration(milliseconds: 160),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? ink : theme.dividerColor.withValues(alpha: 0.3),
            width: selected ? 1.8 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? AppTheme.primary : Colors.transparent,
                    border: Border.all(
                      color: selected ? AppTheme.primary : theme.hintColor,
                      width: 1.6,
                    ),
                  ),
                  child: selected
                      ? const Icon(Icons.check_rounded,
                      size: 16, color: _gold)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        option.name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight:
                          selected ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 14.5,
                        ),
                      ),
                      if (price != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          hasPrice
                              ? '${price.minPrice.toStringAsFixed(0)} - ${price.maxPrice.toStringAsFixed(0)} ${l10n.tzs}'
                              : l10n.profileNoFixedPrice,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: hasPrice ? ink : theme.hintColor,
                            fontWeight:
                            hasPrice ? FontWeight.w800 : FontWeight.w400,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPortfolioSection(
      Technician tech,
      int columns,
      AppLocalizations l10n,
      ThemeData theme,
      Function(PortfolioItem, List<PortfolioItem>, int) onTap,
      ) {
    final items = tech.portfolios;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          l10n.portfolio,
          theme,
          trailing: items.isNotEmpty
              ? Text(
            '${items.length} ${l10n.items}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.hintColor,
              fontSize: 13,
            ),
          )
              : null,
        ),
        if (items.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.dividerColor.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                Icon(Icons.photo_library_outlined, size: 44, color: theme.hintColor.withValues(alpha: 0.6)),
                const SizedBox(height: 8),
                Text(
                  l10n.noPortfolioItems,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemBuilder: (context, index) {
              final item = items[index];
              return PortfolioGridCard(
                item: item,
                onTap: () => onTap(item, items, index),
                theme: theme,
              );
            },
          ),
      ],
    );
  }

  Widget _buildAlreadySentWidget(AppLocalizations l10n, ThemeData theme) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.hourglass_empty_rounded, size: 20, color: theme.hintColor),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              l10n.requestAlreadySent,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.hintColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────
// PORTFOLIO GRID CARD (supports multiple images)
// ──────────────────────────────────────────────────────────────────────────

class PortfolioGridCard extends StatelessWidget {
  final PortfolioItem item;
  final VoidCallback onTap;
  final ThemeData theme;

  const PortfolioGridCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final firstImage = item.firstImage;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.dividerColor.withValues(alpha: 0.3)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (firstImage != null)
              Image.network(
                ImageUtils.getFullImageUrl(firstImage),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Icon(Icons.broken_image_outlined, size: 36, color: theme.hintColor),
                ),
              )
            else
              Container(
                color: theme.colorScheme.surfaceContainerHighest,
                child: Icon(Icons.photo_library_outlined, size: 36, color: theme.hintColor),
              ),

            // Multiple images indicator
            if (item.hasMultipleImages)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.photo_library_rounded, size: 14, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        '${item.images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────
// PORTFOLIO MODAL (swipe between portfolio posts + images inside)
// ──────────────────────────────────────────────────────────────────────────

class PortfolioModal extends StatefulWidget {
  final List<PortfolioItem> items;
  final int initialIndex;

  const PortfolioModal({
    super.key,
    required this.items,
    required this.initialIndex,
  });

  @override
  State<PortfolioModal> createState() => _PortfolioModalState();
}

class _PortfolioModalState extends State<PortfolioModal> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalItems = widget.items.length;

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: BoxDecoration(
        color: theme.brightness == Brightness.dark
            ? const Color(0xFF0D1F1F)
            : Colors.black,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_currentIndex + 1} / $totalItems',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Portfolio posts (swipe left/right between posts)
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemCount: totalItems,
              itemBuilder: (context, index) {
                final item = widget.items[index];
                return _PortfolioImagesViewer(item: item);
              },
            ),
          ),

          // Dots for portfolio posts
          if (totalItems > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 20, top: 8),
              child: SafeArea(
                top: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(totalItems, (i) {
                    final active = i == _currentIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: active ? Colors.white : Colors.white30,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PortfolioImagesViewer extends StatefulWidget {
  final PortfolioItem item;

  const _PortfolioImagesViewer({required this.item});

  @override
  State<_PortfolioImagesViewer> createState() => _PortfolioImagesViewerState();
}

class _PortfolioImagesViewerState extends State<_PortfolioImagesViewer> {
  late PageController _imageController;
  int _currentImageIndex = 0;

  @override
  void initState() {
    super.initState();
    _imageController = PageController();
  }

  @override
  void dispose() {
    _imageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.item.images;

    if (images.isEmpty) {
      return const Center(
        child: Icon(Icons.broken_image_outlined, size: 64, color: Colors.white54),
      );
    }

    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _imageController,
            onPageChanged: (i) => setState(() => _currentImageIndex = i),
            itemCount: images.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: InteractiveViewer(
                  child: Center(
                    child: Image.network(
                      ImageUtils.getFullImageUrl(images[index].url),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Center(
                        child: Icon(Icons.broken_image_outlined, size: 64, color: Colors.white54),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Image counter inside portfolio post
        if (images.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 12, top: 8),
            child: Text(
              '${_currentImageIndex + 1} / ${images.length}',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
      ],
    );
  }
}