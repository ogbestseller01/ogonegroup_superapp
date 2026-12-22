// lib/screens/home/nearby_map_screen.dart
//
// Full-screen nearby map: ranked technicians, road routes, card list.
// - Fundis at the same place share ONE marker with a count badge; tapping it
//   cycles through them (their card scrolls into view).
// - MapOptions is built once; every camera move waits for onMapReady.
// - Strings come from AppLocalizations (en / sw).
// - Opening a profile re-applies the last search so booking pre-fills.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../config/tanzania_map.dart';
import '../../l10n/app_localizations.dart';
import '../../models/technician.dart';
import '../../providers/technician_provider.dart';
import '../../services/route_service.dart';
import '../../utils/booking_prefill.dart';
import '../../utils/image_utils.dart';
import '../../utils/technician_groups.dart';
import '../../widgets/route_polylines.dart';

extension _NearbyMapL10n on BuildContext {
  AppLocalizations get t => AppLocalizations.of(this)!;
}

const Color _gold = Color(0xFFF2B93B);

// IMPORTANT: use your real package name (not com.example.*)
const String _userAgentPackageName = 'com.ogonegroup.nearbyfundi';

Color _ink(ThemeData theme) =>
    theme.brightness == Brightness.dark ? Colors.white : AppTheme.primary;

class NearbyMapScreen extends StatefulWidget {
  const NearbyMapScreen({super.key});

  @override
  State<NearbyMapScreen> createState() => _NearbyMapScreenState();
}

class _NearbyMapScreenState extends State<NearbyMapScreen>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  final ScrollController _cardsController = ScrollController();

  static const double _minZoom = TanzaniaMap.minZoom;
  static const double _maxZoom = TanzaniaMap.maxZoom;
  static const int _routeBatchSize = 4;
  static const int _maxRouteTargets = 12;
  static const double _cardGap = 12;
  static const int _fallbackRadiusKm = 15;

  final Map<int, TechnicianRouteData> _routesData = {};
  bool _isFetchingRoutes = false;
  int? _selectedTechId;
  int _routeRequestId = 0;

  late final AnimationController _pulseController;

  MapOptions? _mapOptions;
  bool _mapReady = false;
  double _cardWidth = 260;

  // Sorted technicians, rebuilt only when the provider list changes.
  List<Technician>? _cachedSource;
  List<Technician> _cachedSorted = const [];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fetchRoutesForTechnicians();
    });
  }

  @override
  void dispose() {
    _routeRequestId++; // cancel any in-flight route loading
    _mapReady = false;
    _pulseController.dispose();
    _cardsController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  // ==============================================================
  // DATA
  // ==============================================================

  List<Technician> _rankedFor(TechnicianProvider p) {
    final source = p.technicians;
    if (!identical(source, _cachedSource)) {
      _cachedSource = source;
      _cachedSorted = source
          .where((t) => t.latitude != null && t.longitude != null)
          .toList()
        ..sort(Technician.byRank);
    }
    return _cachedSorted;
  }

  LatLng? _originOf(TechnicianProvider p) =>
      p.hasSearchOrigin ? LatLng(p.searchLat!, p.searchLng!) : null;

  // ==============================================================
  // NAVIGATION
  // ==============================================================

  void _openProfile(int technicianId) {
    BookingPrefill.reapplyLastSearch();
    Navigator.pushNamed(
      context,
      AppRoutes.technicianDetail,
      arguments: technicianId,
    );
  }

  Future<void> _openDirectionsInGoogleMaps({
    required LatLng? origin,
    required LatLng destination,
  }) async {
    final Uri url = origin != null
        ? Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
          '&origin=${origin.latitude},${origin.longitude}'
          '&destination=${destination.latitude},${destination.longitude}'
          '&travelmode=driving',
    )
        : Uri.parse(
      'https://www.google.com/maps/search/?api=1'
          '&query=${destination.latitude},${destination.longitude}',
    );

    // Resolve before any await so context is never used across the gap.
    final failMessage = context.t.nearbyCouldNotOpenMaps;
    final messenger = ScaffoldMessenger.of(context);

    var launched = false;
    try {
      launched = await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched && mounted) {
      messenger.showSnackBar(SnackBar(content: Text(failMessage)));
    }
  }

  // ==============================================================
  // ROUTES (one request per place, shared by everyone at that place)
  // ==============================================================

  Future<void> _fetchRoutesForTechnicians() async {
    final provider = context.read<TechnicianProvider>();
    final origin = _originOf(provider);
    if (origin == null) return;

    final ranked = _rankedFor(provider);
    if (ranked.isEmpty) return;

    final groups = groupByLocation(ranked)
        .where((g) => !_routesData.containsKey(g.lead.id))
        .take(_maxRouteTargets)
        .toList();
    final byLead = {for (final g in groups) g.lead.id: g};

    final requestId = ++_routeRequestId;

    setState(() {
      _isFetchingRoutes = true;
      _selectedTechId ??= ranked.first.id;
    });

    bool cancelled() => !mounted || requestId != _routeRequestId;

    await RouteService.instance.fetchMany(
      origin: origin,
      targets: [
        for (final g in groups)
          RouteTarget(
            id: g.lead.id,
            point: g.point,
            fallbackKm: g.lead.distanceKm,
          ),
      ],
      batchSize: _routeBatchSize,
      isCancelled: cancelled,
      onRoute: (id, route) {
        if (cancelled()) return;
        setState(() {
          for (final t in byLead[id]?.members ?? const <Technician>[]) {
            _routesData[t.id] = route;
          }
        });
      },
    );

    if (cancelled()) return;

    setState(() => _isFetchingRoutes = false);
    _fitAllMarkers(origin, ranked);
  }

  Future<void> _refresh() async {
    final provider = context.read<TechnicianProvider>();

    setState(() {
      _routeRequestId++;
      _routesData.clear();
      _isFetchingRoutes = false;
      _selectedTechId = null;
      _cachedSource = null;
      _mapReady = false; // the map is rebuilt while loading
    });

    await provider.refreshLastSearch();
    if (!mounted) return;

    await _fetchRoutesForTechnicians();
  }

  // ==============================================================
  // CAMERA
  // ==============================================================

  void _zoomBy(double delta) {
    if (!_mapReady || !mounted) return;
    final camera = _mapController.camera;
    _mapController.move(
      camera.center,
      (camera.zoom + delta).clamp(_minZoom, _maxZoom).toDouble(),
    );
  }

  /// fitCamera guarded so a bad bounds/constraint pair can never crash.
  void _safeFit(CameraFit fit) {
    if (!_mapReady || !mounted) return;
    try {
      _mapController.fitCamera(fit);
    } catch (e) {
      debugPrint('NearbyMapScreen fitCamera failed: $e');
    }
  }

  /// Identical positions count once, so the camera never gets a zero-size box.
  void _fitAllMarkers(LatLng? searchPoint, List<Technician> techs) {
    if (!_mapReady || !mounted) return;

    final seen = <String>{};
    final points = <LatLng>[];

    void add(LatLng p) {
      final key =
          '${p.latitude.toStringAsFixed(5)},${p.longitude.toStringAsFixed(5)}';
      if (seen.add(key)) points.add(p);
    }

    if (searchPoint != null) add(searchPoint);
    for (final t in techs) {
      if (t.latitude != null && t.longitude != null) {
        add(LatLng(t.latitude!, t.longitude!));
      }
    }

    if (points.isEmpty) return;
    if (points.length == 1) {
      _mapController.move(points.first, 14);
      return;
    }

    _safeFit(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.fromLTRB(50, 90, 50, 200),
        maxZoom: 16,
      ),
    );
  }

  void _fitCurrent() {
    if (!_mapReady || !mounted) return;
    final p = context.read<TechnicianProvider>();
    _fitAllMarkers(_originOf(p), _rankedFor(p));
  }

  void _scrollCardIntoView(int techId) {
    if (!_cardsController.hasClients) return;
    final index = _cachedSorted.indexWhere((t) => t.id == techId);
    if (index < 0) return;

    _cardsController.animateTo(
      (index * (_cardWidth + _cardGap))
          .clamp(0.0, _cardsController.position.maxScrollExtent)
          .toDouble(),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  void _selectTechnician(Technician tech, LatLng? searchPoint) {
    setState(() => _selectedTechId = tech.id);
    _scrollCardIntoView(tech.id);

    if (searchPoint == null || tech.latitude == null || tech.longitude == null) {
      return;
    }
    final target = LatLng(tech.latitude!, tech.longitude!);
    if (target.latitude == searchPoint.latitude &&
        target.longitude == searchPoint.longitude) {
      if (_mapReady) _mapController.move(target, 15);
      return;
    }
    _safeFit(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints([searchPoint, target]),
        padding: const EdgeInsets.fromLTRB(70, 110, 70, 230),
        maxZoom: 16,
      ),
    );
  }

  /// Tap on a marker. When several fundis share the place, each tap selects
  /// the next one.
  void _selectGroup(TechnicianGroup group, LatLng? searchPoint) {
    var next = group.lead;
    final i = group.members.indexWhere((t) => t.id == _selectedTechId);
    if (i >= 0) next = group.members[(i + 1) % group.count];
    _selectTechnician(next, searchPoint);
  }

  // ==============================================================
  // BUILD
  // ==============================================================

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TechnicianProvider>();
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    final searchPoint = _originOf(provider);
    final ranked = _rankedFor(provider);

    final LatLng center;
    var zoom = 13.0;
    if (searchPoint != null) {
      center = searchPoint;
    } else if (ranked.isNotEmpty) {
      center = LatLng(ranked.first.latitude!, ranked.first.longitude!);
      if (ranked.length > 1) zoom = 12;
    } else {
      center = TanzaniaMap.center;
      zoom = TanzaniaMap.defaultZoom;
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          provider.searchPlace != null
              ? '${l10n.near} "${provider.searchPlace}"'
              : l10n.nearbyMap,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        ),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _refresh,
            tooltip: l10n.nearbyRefresh,
          ),
        ],
      ),
      body: provider.isLoading
          ? const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      )
          : ranked.isEmpty
          ? _buildEmptyState(theme)
          : _buildMap(theme, provider, ranked, searchPoint, center, zoom),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined,
                size: 64, color: theme.hintColor.withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text(
              context.t.nearbyNoTechniciansFound,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              context.t.nearbyTryAnotherLocation,
              textAlign: TextAlign.center,
              style:
              theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(
      ThemeData theme,
      TechnicianProvider provider,
      List<Technician> ranked,
      LatLng? searchPoint,
      LatLng center,
      double zoom,
      ) {
    final mq = MediaQuery.of(context);
    final ink = _ink(theme);

    _cardWidth = (mq.size.width * 0.78).clamp(250.0, 320.0);

    const cardsHeight = 118.0;
    final cardsBottom = 26.0 + mq.padding.bottom;
    final controlsBottom = cardsHeight + cardsBottom + 14;

    final radiusKm = provider.searchRadiusKm ?? _fallbackRadiusKm;

    // One line / one marker per place.
    final groups = groupByLocation(ranked);

    _mapOptions ??= MapOptions(
      initialCenter: center,
      initialZoom: zoom,
      minZoom: _minZoom,
      maxZoom: _maxZoom,
      cameraConstraint: TanzaniaMap.constraint,
      onMapReady: () {
        _mapReady = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _fitCurrent());
      },
      onTap: (_, __) {
        if (_selectedTechId != null) setState(() => _selectedTechId = null);
      },
    );

    return Stack(
      children: [
        // MAP
        RepaintBoundary(
          child: FlutterMap(
            mapController: _mapController,
            options: _mapOptions!,
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: _userAgentPackageName,
                maxZoom: 19,
              ),
              if (searchPoint != null)
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: searchPoint,
                      radius: radiusKm * 1000.0,
                      useRadiusInMeter: true,
                      color: AppTheme.primary.withValues(alpha: 0.04),
                      borderColor: AppTheme.primary.withValues(alpha: 0.2),
                      borderStrokeWidth: 1.5,
                    ),
                  ],
                ),
              if (searchPoint != null)
                PolylineLayer(
                  polylines: buildRoutePolylines(
                    routes: {
                      for (final g in groups)
                        if (_routesData[g.lead.id] != null)
                          g.lead.id: _routesData[g.lead.id]!,
                    },
                    selectedId: leadIdFor(groups, _selectedTechId),
                    lineColor: AppTheme.primary,
                    selectedColor: _gold,
                  ),
                ),
              MarkerLayer(
                markers: [
                  if (searchPoint != null) ...[
                    _buildOriginPulse(searchPoint),
                    _buildOriginMarker(searchPoint),
                  ],
                  // Worst-to-best so top picks sit on top.
                  for (final group in groups.reversed)
                    _buildGroupMarker(
                      group,
                      searchPoint,
                      isSelected: group.contains(_selectedTechId),
                    ),
                ],
              ),
              RichAttributionWidget(
                alignment: AttributionAlignment.bottomLeft,
                attributions: [
                  TextSourceAttribution(
                    '© OpenStreetMap contributors',
                    onTap: () => launchUrl(
                      Uri.parse('https://www.openstreetmap.org/copyright'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // TOP INFO BAR
        Positioned(
          top: 12,
          left: 16,
          right: 16,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.10),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_on_rounded, size: 16, color: ink),
                  const SizedBox(width: 6),
                  Text(
                    context.t.nearbyMapSummary(ranked.length, radiusKm),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ink,
                      fontSize: 13,
                    ),
                  ),
                  if (_isFetchingRoutes) ...[
                    const SizedBox(width: 10),
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _gold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),

        // MAP CONTROLS
        Positioned(
          right: 14,
          bottom: controlsBottom,
          child: Column(
            children: [
              _MapControlButton(
                icon: Icons.add_rounded,
                tooltip: context.t.nearbyZoomIn,
                onPressed: () => _zoomBy(1),
              ),
              const SizedBox(height: 10),
              _MapControlButton(
                icon: Icons.remove_rounded,
                tooltip: context.t.nearbyZoomOut,
                onPressed: () => _zoomBy(-1),
              ),
              const SizedBox(height: 10),
              _MapControlButton(
                icon: Icons.center_focus_strong_rounded,
                tooltip: context.t.nearbyFitAll,
                onPressed: () => _fitAllMarkers(searchPoint, ranked),
                highlighted: true,
              ),
            ],
          ),
        ),

        // HORIZONTAL CARD LIST (every technician)
        Positioned(
          left: 0,
          right: 0,
          bottom: cardsBottom,
          child: SizedBox(
            height: cardsHeight,
            child: RepaintBoundary(
              child: ListView.separated(
                controller: _cardsController,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: ranked.length,
                cacheExtent: 400,
                separatorBuilder: (_, __) => const SizedBox(width: _cardGap),
                itemBuilder: (context, index) {
                  final tech = ranked[index];
                  return RepaintBoundary(
                    child: _buildHorizontalCard(
                      tech,
                      index + 1,
                      searchPoint,
                      _selectedTechId == tech.id,
                      _cardWidth,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==============================================================
  // MARKERS
  // ==============================================================

  Marker _buildOriginPulse(LatLng point) {
    return Marker(
      point: point,
      width: 90,
      height: 90,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            final v = _pulseController.value;
            return Center(
              child: Container(
                width: 28 + (v * 56),
                height: 28 + (v * 56),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.error.withValues(alpha: 0.22 * (1 - v)),
                  border: Border.all(
                    color: AppTheme.error.withValues(alpha: 0.5 * (1 - v)),
                    width: 1.5,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Marker _buildOriginMarker(LatLng point) {
    return Marker(
      point: point,
      width: 60,
      height: 70,
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.location_on_rounded,
            color: AppTheme.error,
            size: 40,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 6,
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppTheme.error,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              context.t.nearbyYou,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _photo(Technician tech, double size) {
    final fallback = Icon(Icons.build_rounded,
        color: AppTheme.primary, size: size * 0.46);
    if (tech.profilePhoto == null) return fallback;
    return ClipOval(
      child: Image.network(
        ImageUtils.getFullImageUrl(tech.profilePhoto!),
        fit: BoxFit.cover,
        cacheWidth: (size * 2).round(),
        cacheHeight: (size * 2).round(),
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }

  /// One marker per place; the best ranked fundi at that place is shown.
  Marker _buildGroupMarker(
      TechnicianGroup group,
      LatLng? searchPoint, {
        required bool isSelected,
      }) {
    final tech = group.lead;
    final distance = _routesData[tech.id]?.distanceKm ?? tech.distanceKm;

    final avatar = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(
          color: isSelected ? _gold : AppTheme.primary,
          width: isSelected ? 2.8 : 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: _photo(tech, 48),
    );

    return Marker(
      point: group.point,
      width: 90,
      height: 110,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _selectGroup(group, searchPoint),
        child: AnimatedScale(
          scale: isSelected ? 1.12 : 1.0,
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.bottomCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              withCountBadge(avatar, group.count),
              const SizedBox(height: 5),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isSelected ? _gold : AppTheme.primary,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  context.t.nearbyKm(distance.toStringAsFixed(1)),
                  style: TextStyle(
                    color: isSelected ? AppTheme.primary : Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // HORIZONTAL CARD
  // ==============================================================

  Widget _buildHorizontalCard(
      Technician tech,
      int position,
      LatLng? searchPoint,
      bool isSelected,
      double cardWidth,
      ) {
    final theme = Theme.of(context);
    final ink = _ink(theme);
    final route = _routesData[tech.id];
    final distance = route?.distanceKm ?? tech.distanceKm;
    final duration = route?.durationMin;
    final isTop = position == 1;

    return GestureDetector(
      onTap: () => _selectTechnician(tech, searchPoint),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: cardWidth,
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected ? _gold : Colors.transparent,
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isSelected ? 0.16 : 0.08),
              blurRadius: isSelected ? 14 : 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Avatar + rank badge
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(
                      color: isSelected || isTop ? _gold : AppTheme.primary,
                      width: 2,
                    ),
                  ),
                  child: _photo(tech, 46),
                ),
                Positioned(
                  left: -4,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: isTop ? _gold : AppTheme.primary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '#$position',
                      style: TextStyle(
                        color: isTop ? AppTheme.primary : Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          tech.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: ink,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (tech.verified)
                        const Padding(
                          padding: EdgeInsets.only(left: 3),
                          child: Icon(
                            Icons.verified_rounded,
                            color: Color(0xFF3B9BE8),
                            size: 14,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (tech.rating > 0) ...[
                        const Icon(Icons.star_rounded,
                            color: AppTheme.secondary, size: 14),
                        const SizedBox(width: 2),
                        Text(
                          tech.rating.toStringAsFixed(1),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 11.5),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          tech.completedJobsCount > 0
                              ? context.t
                              .nearbyJobsDone(tech.completedJobsCount)
                              : (tech.area ?? context.t.nearbyNearYou),
                          style: TextStyle(
                              fontSize: 11.5, color: theme.hintColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      _miniChip(
                        Icons.directions_car_rounded,
                        context.t.nearbyKm(distance.toStringAsFixed(1)),
                      ),
                      if (duration != null)
                        _miniChip(
                          Icons.access_time_rounded,
                          context.t.nearbyApproxMinShort(
                              duration.toStringAsFixed(0)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),

            // Actions
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _cardAction(
                  tooltip: context.t.nearbyViewProfile,
                  color: AppTheme.primary.withValues(alpha: 0.10),
                  icon: Icons.arrow_forward_ios_rounded,
                  iconColor: ink,
                  iconSize: 16,
                  onTap: () => _openProfile(tech.id),
                ),
                const SizedBox(height: 6),
                _cardAction(
                  tooltip: context.t.nearbyDirections,
                  color: _gold,
                  icon: Icons.directions_rounded,
                  iconColor: AppTheme.primary,
                  iconSize: 20,
                  onTap: () => _openDirectionsInGoogleMaps(
                    origin: searchPoint,
                    destination: LatLng(tech.latitude!, tech.longitude!),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardAction({
    required String tooltip,
    required Color color,
    required IconData icon,
    required Color iconColor,
    required double iconSize,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, color: iconColor, size: iconSize),
          ),
        ),
      ),
    );
  }

  Widget _miniChip(IconData icon, String text) {
    final ink = _ink(Theme.of(context));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: ink),
          const SizedBox(width: 3),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }
}

// ================================================================
// MAP CONTROL BUTTON
// ================================================================

class _MapControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool highlighted;

  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: highlighted ? AppTheme.primary : theme.colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: highlighted ? _gold : _ink(theme), size: 22),
        constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
      ),
    );
  }
}