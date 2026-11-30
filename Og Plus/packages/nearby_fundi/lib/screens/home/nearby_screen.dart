// lib/screens/home/nearby_screen.dart
//
// Nearby Fundi - clean, borderless UI (login-guarded actions + road routes)
// Search is strictly "nearby": 15 km first, widening up to 100 km max.
// Results are ranked by the server (rating, jobs, requests, reviews,
// post likes/comments, proximity).
//
// Map lifecycle (fixes "MapCamera is no longer within the cameraConstraint
// after an option change"):
// - MapOptions is built EXACTLY ONCE (first frame). Later origin changes go
//   through _mapController.move(), never through a rebuilt MapOptions.
// - Every move / fit / zoom is routed through _applyCamera(), which clamps
//   the camera to TanzaniaMap before touching the controller.
// - fitCamera() is only called with minZoom >= TanzaniaMap.minZoom and bounds
//   pre-clamped to Tanzania, so its result is always in-constraint.
//
// UI notes:
// - Suggestion list: ListTiles sit on a real Material (fixes the
//   "ListTile background color or ink splashes may be invisible" assertion).
// - Filter chips: background is painted by Material (not a child
//   AnimatedContainer) so their ink splash is visible.
// - A "clear search" button sits right after the yellow search button and
//   only shows when there is something to clear.
// - All user-facing strings come from AppLocalizations (en / sw).
//
// Search engine:
// - The location field is auto-filled with the user's current location by
//   default (editable; the "my location" button re-detects it). It waits for
//   the saved session to load, falls back to a recent last-known position,
//   and retries when the user returns after enabling location.
// - SERVICES ONLY: no category fetching / filtering in the search engine
//   (categories stay on the backend).
// - Typing a specific service (e.g. "AC Repair") auto-selects the matching
//   service chip (tick state) and moves it to the front of the row.
//
// Booking pre-fill (search -> profile -> booking dialog):
// - After every SUCCESSFUL search, the service (id, name, typed text) and the
//   searched place with its coordinates (e.g. "Bunju") are committed to
//   BookingPrefill as one SearchContext. Coordinates come from the server's
//   search origin, else the picked / passed coordinates, else a client-side
//   geocode of the typed place.
// - Every path into a technician profile re-applies that SearchContext first,
//   so the booking dialog opens with the searched service and location.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_routes.dart';
import '../../config/app_theme.dart';
import '../../config/tanzania_map.dart';
import '../../l10n/app_localizations.dart';
import '../../models/service.dart';
import '../../models/service_matcher.dart';
import '../../models/technician.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/technician_provider.dart';
import '../../services/route_service.dart';
import '../../utils/auth_guard.dart';
import '../../utils/booking_prefill.dart';
import '../../utils/image_utils.dart';
import '../../widgets/route_polylines.dart';
import '../../widgets/safe_network_image.dart';
import 'map_location_picker_screen.dart';
import 'nearby_map_screen.dart';

// ================================================================
// LOCALIZATION SHORTCUT
// ================================================================

extension _NearbyL10n on BuildContext {
  AppLocalizations get t => AppLocalizations.of(this)!;
}

// ================================================================
// RESPONSIVE CONSTANTS
// ================================================================

class ResponsiveConstants {
  static const double mobileBreakpoint = 480;
  static const double desktopBreakpoint = 1024;

  static double _width(BuildContext context) =>
      MediaQuery.sizeOf(context).width;

  static double getPadding(BuildContext context) {
    final width = _width(context);
    if (width < mobileBreakpoint) return 12.0;
    if (width < desktopBreakpoint) return 14.0;
    return 16.0;
  }

  static double getAvatarSize(BuildContext context) {
    final width = _width(context);
    if (width < mobileBreakpoint) return 40.0;
    if (width < desktopBreakpoint) return 46.0;
    return 52.0;
  }

  static int getGridColumns(BuildContext context) {
    final width = _width(context);
    if (width < mobileBreakpoint) return 1;
    if (width < desktopBreakpoint) return 2;
    return 3;
  }

  static bool isTablet(BuildContext context) {
    final width = _width(context);
    return width >= mobileBreakpoint && width < desktopBreakpoint;
  }

  static bool isDesktop(BuildContext context) =>
      _width(context) >= desktopBreakpoint;

  static double getMarkerWidth(BuildContext context) {
    final width = _width(context);
    if (width < mobileBreakpoint) return 80.0;
    if (width < desktopBreakpoint) return 90.0;
    return 100.0;
  }

  static double getMarkerHeight(BuildContext context) {
    final width = _width(context);
    if (width < mobileBreakpoint) return 84.0;
    if (width < desktopBreakpoint) return 96.0;
    return 108.0;
  }
}

// ================================================================
// CONSTANTS
// ================================================================

class NearbyConstants {
  // IMPORTANT: use your real package name (not com.example.*)
  static const String userAgentPackageName = 'com.ogonegroup.nearbyfundi';

  static const LatLng defaultMapCenter = TanzaniaMap.center;

  static const int maxHistoryEntries = 10;
  static const int recommendedCount = 2;
  static const int maxRouteTargets = 10;
  static const int routeFetchBatchSize = 4;

  static const int defaultRadiusKm = 15;
  static const int maxRadiusKm = 100;
  static const List<int> expandSteps = [15, 25, 50, 75, 100];

  static const Duration suggestionDebounce = Duration(milliseconds: 450);
  static const Duration placeSearchTimeout = Duration(seconds: 6);
  static const Duration routeFlushInterval = Duration(milliseconds: 90);
  static const int suggestionCacheSize = 40;

  static const String historyPrefsKey = 'location_search_history';

  // Current-location auto-fill
  static const Duration locationTimeout = Duration(seconds: 15);
  static const Duration reverseGeocodeTimeout = Duration(seconds: 5);

  /// Oldest cached position accepted when a fresh fix cannot be obtained.
  static const Duration maxLastKnownAge = Duration(minutes: 15);

  /// When true, the search also runs automatically right after the current
  /// location is auto-filled. Default: only fill the field.
  static const bool autoSearchAfterLocate = false;
}

// ================================================================
// UI HELPERS
// ================================================================

const Color _gold = Color(0xFFF2B93B);
const Color _goldInk = Color(0xFF8A6200);
const Color _verifiedBlue = Color(0xFF3B9BE8);
const Color _darkAccentTone = Color(0xFF6DB6F2);

bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _ink(BuildContext context) =>
    _isDark(context) ? Colors.white : AppTheme.primary;

Color _softFill(BuildContext context) => _isDark(context)
    ? Colors.white.withValues(alpha: 0.08)
    : const Color(0xFFF1F5F9);

Color _goldText(BuildContext context) => _isDark(context) ? _gold : _goldInk;

Color _tone(BuildContext context, Color color) {
  if (!_isDark(context)) return color;
  if (color == AppTheme.primary) return Colors.white;
  if (color == AppTheme.accent) return _darkAccentTone;
  return color;
}

// ================================================================
// SMALL VALUE TYPES
// ================================================================

class _Place {
  final String name;
  final String full;
  final double lat;
  final double lng;

  const _Place({
    required this.name,
    required this.full,
    required this.lat,
    required this.lng,
  });
}

// ================================================================
// SCREEN
// ================================================================

class NearbyScreen extends StatefulWidget {
  const NearbyScreen({super.key});

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _serviceSearchController =
  TextEditingController();
  final FocusNode _locationFocus = FocusNode();
  final ScrollController _serviceChipScrollController = ScrollController();
  final ScrollController _carouselController = ScrollController();
  final MapController _mapController = MapController();

  final http.Client _http = http.Client();

  late final AnimationController _pulseController;

  // Stable interaction options — never recreate.
  static const InteractionOptions _interactionOptions = InteractionOptions(
    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
  );

  // MapOptions is built EXACTLY ONCE at mount.
  MapOptions? _mapOptions;

  bool _mapReady = false;
  bool _isHeaderVisible = true;
  bool _isSearching = false;
  bool _isFetchingRoutes = false;
  bool _isLocating = false;

  int? _selectedServiceId;
  int? _selectedTechnicianId;

  /// True when the selected service was picked automatically from the typed
  /// service query (so it can be un-picked again when the query changes).
  bool _autoServiceSelected = false;

  String _serviceSearchQuery = '';
  String _currentLocale = 'en';
  String _searchedArea = '';

  int _searchRadiusKm = NearbyConstants.defaultRadiusKm;

  final Map<int, TechnicianRouteData> _routesData = {};
  int _routeRequestId = 0;
  int _routesVersion = 0;
  Timer? _routeFlushTimer;

  int _searchRequestId = 0;
  _Place? _pickedPlace;

  /// Text put in the location field by auto-detect. While the field still
  /// holds it, it does not count as something the user needs to clear.
  String? _autoFilledLocation;

  /// True once the first automatic location fill has been started.
  bool _autoFillStarted = false;

  /// True after the user edits the location field, so a background retry
  /// never overrides their choice (including deliberately leaving it empty).
  bool _userEditedLocation = false;

  /// Service list last seen, used to re-match typed text when it (re)loads.
  Object? _serviceCatalogRef;

  SharedPreferences? _prefs;
  List<String> _searchHistory = [];
  List<_Place> _placeSuggestions = [];
  final Map<String, List<_Place>> _suggestionCache = {};

  bool _showSuggestions = false;
  bool _isLoadingSuggestions = false;

  Timer? _suggestionDebounce;
  int _suggestionRequestId = 0;

  List<Technician> _rankedTechs = const [];
  Set<int> _recommendedIds = const {};
  Object? _techListRef;
  int _techHash = 0;
  int _techVersion = 0;

  List<Marker> _markerCache = const [];
  Object? _markerKey;
  List<Polyline> _polylineCache = const [];
  Object? _polylineKey;

  double _carouselCardWidth = 264;
  static const double _carouselGap = 10;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final settings = context.read<SettingsProvider>();
      _currentLocale = settings.locale;
      context.read<ServiceProvider>().fetchServices(locale: _currentLocale);
      _loadSearchHistory();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_retryAutoFillOnResume());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _routeRequestId++;
    _searchRequestId++;
    _mapReady = false;
    _pulseController.dispose();
    _suggestionDebounce?.cancel();
    _routeFlushTimer?.cancel();
    _http.close();

    _locationController.dispose();
    _serviceSearchController.dispose();
    _locationFocus.dispose();
    _serviceChipScrollController.dispose();
    _carouselController.dispose();
    _mapController.dispose();

    super.dispose();
  }

  // ==============================================================
  // SAFE CAMERA APPLICATION
  // ==============================================================

  LatLng _clampCenter(LatLng c) {
    final b = TanzaniaMap.bounds;
    return LatLng(
      c.latitude.clamp(b.south, b.north),
      c.longitude.clamp(b.west, b.east),
    );
  }

  double _clampZoom(double z) =>
      z.clamp(TanzaniaMap.minZoom, TanzaniaMap.maxZoom);

  void _applyCamera(LatLng center, double zoom) {
    if (!_mapReady || !mounted) return;
    _mapController.move(_clampCenter(center), _clampZoom(zoom));
  }

  void _zoomBy(double amount) {
    if (!_mapReady || !mounted) return;
    final cam = _mapController.camera;
    _applyCamera(cam.center, cam.zoom + amount);
  }

  void _fitBoundsSafely(LatLngBounds bounds, EdgeInsets padding) {
    if (!_mapReady || !mounted) return;

    final b = TanzaniaMap.bounds;
    final sw = LatLng(
      bounds.south.clamp(b.south, b.north),
      bounds.west.clamp(b.west, b.east),
    );
    final ne = LatLng(
      bounds.north.clamp(b.south, b.north),
      bounds.east.clamp(b.west, b.east),
    );

    if (sw.latitude >= ne.latitude || sw.longitude >= ne.longitude) {
      _applyCamera(TanzaniaMap.center, TanzaniaMap.defaultZoom);
      return;
    }

    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds(sw, ne),
          padding: padding,
          maxZoom: 16,
          minZoom: TanzaniaMap.minZoom,
        ),
      );
      final cam = _mapController.camera;
      if (!TanzaniaMap.containsLatLng(cam.center) ||
          cam.zoom < TanzaniaMap.minZoom ||
          cam.zoom > TanzaniaMap.maxZoom) {
        _applyCamera(TanzaniaMap.center, TanzaniaMap.defaultZoom);
      }
    } catch (e) {
      debugPrint('fitCamera failed: $e');
      _applyCamera(TanzaniaMap.center, TanzaniaMap.defaultZoom);
    }
  }

  // ==============================================================
  // PULSE
  // ==============================================================

  void _syncPulse(bool needed) {
    if (needed == _pulseController.isAnimating) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (needed) {
        if (!_pulseController.isAnimating) _pulseController.repeat();
      } else {
        _pulseController.stop();
      }
    });
  }

  // ==============================================================
  // SEARCH HISTORY (PER-USER)
  // ==============================================================

  String get _historyKey {
    final uid = context.read<AuthProvider>().user?.id;
    return '${NearbyConstants.historyPrefsKey}_${uid ?? 'guest'}';
  }

  Future<SharedPreferences> _getPrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> _loadSearchHistory() async {
    final prefs = await _getPrefs();
    if (!mounted) return;
    setState(() => _searchHistory = prefs.getStringList(_historyKey) ?? []);
  }

  Future<void> _saveToHistory(String place) async {
    if (place.trim().isEmpty) return;
    final prefs = await _getPrefs();
    if (!mounted) return;
    final key = _historyKey;
    final history = List<String>.from(prefs.getStringList(key) ?? const []);
    history.remove(place);
    history.insert(0, place);
    if (history.length > NearbyConstants.maxHistoryEntries) {
      history.removeLast();
    }
    await prefs.setStringList(key, history);
    if (!mounted) return;
    setState(() => _searchHistory = history);
  }

  Future<void> _clearHistory() async {
    final prefs = await _getPrefs();
    if (!mounted) return;
    await prefs.remove(_historyKey);
    if (!mounted) return;
    setState(() => _searchHistory = []);
  }

  // ==============================================================
  // CURRENT LOCATION (auto-fill, editable)
  // ==============================================================

  /// Starts the default location fill once the user is known to be logged in.
  /// Called from build, because the saved session loads asynchronously and
  /// may not be ready on the first frame.
  void _scheduleInitialAutoFill() {
    if (_autoFillStarted) return;
    _autoFillStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _userEditedLocation) return;
      unawaited(_fillCurrentLocation(silent: true));
    });
  }

  /// Fills the field after the user enables GPS or grants permission in system
  /// settings. It never prompts: a prompt also fires "resumed" when closed,
  /// which would loop.
  Future<void> _retryAutoFillOnResume() async {
    if (!mounted ||
        !_autoFillStarted ||
        _isLocating ||
        _userEditedLocation ||
        _locationController.text.trim().isNotEmpty ||
        !AuthGuard.isLoggedIn(context)) {
      return;
    }

    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return;
      }
    } catch (e) {
      debugPrint('retryAutoFill error: $e');
      return;
    }

    if (!mounted || _userEditedLocation) return;
    await _fillCurrentLocation(silent: true);
  }

  /// A fresh GPS fix, or a recent cached one when the fix times out or fails
  /// (common indoors). Rethrows the original error if neither is available.
  Future<Position> _readPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: NearbyConstants.locationTimeout,
      );
    } catch (error, stack) {
      Position? last;
      try {
        last = await Geolocator.getLastKnownPosition();
      } catch (_) {
        last = null; // not supported on every platform
      }
      if (last != null &&
          DateTime.now().difference(last.timestamp) <=
              NearbyConstants.maxLastKnownAge) {
        return last;
      }
      Error.throwWithStackTrace(error, stack);
    }
  }

  /// Detects the user's position and puts a readable place name in the
  /// location field.
  ///
  /// [silent] = true (first open): no snackbars, never overwrites text the
  /// user already typed. [silent] = false (tap on the "my location" button):
  /// shows feedback and always replaces the field.
  Future<void> _fillCurrentLocation({required bool silent}) async {
    if (_isLocating || !mounted) return;
    if (!AuthGuard.isLoggedIn(context)) return;

    // Resolve strings BEFORE any await.
    final l10n = AppLocalizations.of(context)!;

    setState(() => _isLocating = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!silent) {
          _showActionSnackBar(
            l10n.pickerEnableLocation,
            actionLabel: l10n.pickerSettings,
            onAction: () => Geolocator.openLocationSettings(),
          );
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (!silent) _showActionSnackBar(l10n.pickerPermissionDenied);
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        if (!silent) {
          _showActionSnackBar(
            l10n.pickerPermissionDeniedForever,
            actionLabel: l10n.pickerSettings,
            onAction: () => Geolocator.openAppSettings(),
          );
        }
        return;
      }

      final position = await _readPosition();
      if (!mounted) return;

      final point = LatLng(position.latitude, position.longitude);
      if (!TanzaniaMap.containsLatLng(point)) {
        if (!silent) _showActionSnackBar(l10n.pickerOutsideTanzania);
        return;
      }

      // The user may have started typing while we were locating.
      if (silent &&
          (_userEditedLocation ||
              _locationController.text.trim().isNotEmpty)) {
        return;
      }

      final name =
          await _reverseGeocodeName(point) ?? _coordinateLabel(point);
      if (!mounted) return;
      if (silent &&
          (_userEditedLocation ||
              _locationController.text.trim().isNotEmpty)) {
        return;
      }

      _suggestionDebounce?.cancel();
      _suggestionRequestId++;

      _userEditedLocation = false;
      _autoFilledLocation = name;
      _locationController.text = name;
      _pickedPlace = _Place(
        name: name,
        full: name,
        lat: point.latitude,
        lng: point.longitude,
      );
      BookingPrefill.setLocation(
        lat: point.latitude,
        lng: point.longitude,
        placeName: name,
      );

      setState(() {
        _showSuggestions = false;
        _placeSuggestions = [];
        _isLoadingSuggestions = false;
      });

      if (NearbyConstants.autoSearchAfterLocate) {
        await _runSearch(
          place: name,
          lat: point.latitude,
          lng: point.longitude,
        );
      }
    } catch (e) {
      debugPrint('fillCurrentLocation error: $e');
      if (!silent && mounted) {
        _showActionSnackBar(l10n.pickerLocationFailed);
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<String?> _reverseGeocodeName(LatLng point) async {
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse'
            '?lat=${point.latitude}&lon=${point.longitude}'
            '&format=json&addressdetails=1&zoom=16',
      );

      final response = await _http
          .get(url, headers: {'User-Agent': 'NearbyFundi/1.0'})
          .timeout(NearbyConstants.reverseGeocodeTimeout);

      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) return null;
      return _nameFromReverse(data);
    } catch (e) {
      debugPrint('reverseGeocode error: $e');
      return null;
    }
  }

  String? _nameFromReverse(Map<String, dynamic> data) {
    String? fromDisplay() {
      final display = data['display_name']?.toString();
      return (display != null && display.isNotEmpty)
          ? display.split(',').take(3).join(',').trim()
          : null;
    }

    final address = data['address'];
    if (address is! Map) return fromDisplay();

    String? pick(List<String> keys) {
      for (final k in keys) {
        final v = address[k];
        if (v != null && v.toString().trim().isNotEmpty) {
          return v.toString().trim();
        }
      }
      return null;
    }

    final village = pick([
      'village',
      'hamlet',
      'suburb',
      'neighbourhood',
      'residential',
      'quarter',
    ]);
    final district = pick(['county', 'state_district', 'district']);
    final city = pick(['city', 'town', 'municipality']);
    final region = pick(['state', 'region']);

    final parts = <String>[];
    for (final c in [village, district, city, region]) {
      if (c != null && !parts.contains(c)) parts.add(c);
    }
    if (parts.isNotEmpty) return parts.take(3).join(', ');

    return fromDisplay();
  }

  // Intentionally NOT localized: stable value used as search text / history.
  String _coordinateLabel(LatLng point) =>
      'Lat: ${point.latitude.toStringAsFixed(4)}, '
          'Lng: ${point.longitude.toStringAsFixed(4)}';

  void _showActionSnackBar(
      String message, {
        String? actionLabel,
        VoidCallback? onAction,
      }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          action: (actionLabel != null && onAction != null)
              ? SnackBarAction(label: actionLabel, onPressed: onAction)
              : null,
        ),
      );
  }

  // ==============================================================
  // PLACE SUGGESTIONS
  // ==============================================================

  void _onLocationQueryChanged(String value) {
    _userEditedLocation = true;
    final query = value.trim();

    if (_pickedPlace != null && _pickedPlace!.name != query) {
      _pickedPlace = null;
    }

    _suggestionDebounce?.cancel();

    if (query.length < 2) {
      _suggestionRequestId++;
      setState(() {
        _placeSuggestions = [];
        _showSuggestions = _searchHistory.isNotEmpty;
        _isLoadingSuggestions = false;
      });
      return;
    }

    setState(() {});

    _suggestionDebounce = Timer(
      NearbyConstants.suggestionDebounce,
          () => _fetchPlaceSuggestions(query),
    );
  }

  void _cacheSuggestions(String key, List<_Place> value) {
    if (_suggestionCache.length >= NearbyConstants.suggestionCacheSize) {
      _suggestionCache.remove(_suggestionCache.keys.first);
    }
    _suggestionCache[key] = value;
  }

  Future<void> _fetchPlaceSuggestions(String query) async {
    if (!mounted) return;

    final key = query.toLowerCase();
    final requestId = ++_suggestionRequestId;

    final cached = _suggestionCache[key];
    if (cached != null) {
      setState(() {
        _placeSuggestions = cached;
        _isLoadingSuggestions = false;
        _showSuggestions = true;
      });
      return;
    }

    setState(() {
      _isLoadingSuggestions = true;
      _showSuggestions = true;
    });

    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search'
            '?q=${Uri.encodeComponent(query)}'
            '&format=json'
            '&addressdetails=1'
            '&limit=8'
            '&countrycodes=tz',
      );

      final response = await _http
          .get(url, headers: {'User-Agent': 'NearbyFundi/1.0'})
          .timeout(NearbyConstants.placeSearchTimeout);

      if (requestId != _suggestionRequestId || !mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as List<dynamic>;
        final places = <_Place>[];

        for (final item in data) {
          final value = item as Map<String, dynamic>;
          final lat = double.tryParse(value['lat']?.toString() ?? '');
          final lng = double.tryParse(value['lon']?.toString() ?? '');
          if (lat == null || lng == null) continue;
          if (!TanzaniaMap.containsLatLng(LatLng(lat, lng))) continue;

          final display = value['display_name']?.toString() ?? '';
          places.add(_Place(
            name: display.split(',').take(3).join(',').trim(),
            full: display,
            lat: lat,
            lng: lng,
          ));
        }

        _cacheSuggestions(key, places);
        setState(() => _placeSuggestions = places);
      }
    } catch (e) {
      debugPrint('Place suggestion error: $e');
    }

    if (requestId != _suggestionRequestId || !mounted) return;
    setState(() => _isLoadingSuggestions = false);
  }

  // ==============================================================
  // MAP LOCATION PICKER
  // ==============================================================

  Future<void> _openMapPicker() async {
    if (!AuthGuard.ensure(context, message: context.t.nearbySearchLoginMessage)) {
      return;
    }

    final techProvider = context.read<TechnicianProvider>();

    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => MapLocationPickerScreen(
          initialCenter: techProvider.hasSearchOrigin
              ? LatLng(techProvider.searchLat!, techProvider.searchLng!)
              : (_pickedPlace != null
              ? LatLng(_pickedPlace!.lat, _pickedPlace!.lng)
              : null),
        ),
      ),
    );

    if (result == null || !mounted) return;

    final name = result['name']?.toString() ?? '';
    final lat = (result['lat'] as num?)?.toDouble();
    final lng = (result['lng'] as num?)?.toDouble();

    if (lat == null ||
        lng == null ||
        !TanzaniaMap.containsLatLng(LatLng(lat, lng))) {
      _showErrorSnackBar(context.t.nearbyInvalidLocation);
      return;
    }

    _userEditedLocation = true;
    _locationController.text = name;
    _pickedPlace = _Place(name: name, full: name, lat: lat, lng: lng);

    await _runSearch(place: name, lat: lat, lng: lng);
  }

  // ==============================================================
  // SEARCH
  // ==============================================================

  Future<void> _performSearch() async {
    if (!AuthGuard.ensure(context, message: context.t.nearbySearchLoginMessage)) {
      return;
    }

    final place = _locationController.text.trim();

    if (place.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      _showErrorSnackBar(l10n.pleaseEnterLocation);
      return;
    }

    final picked = (_pickedPlace != null && _pickedPlace!.name == place)
        ? _pickedPlace
        : null;

    await _runSearch(place: place, lat: picked?.lat, lng: picked?.lng);
  }

  Future<void> _runSearch({
    required String place,
    double? lat,
    double? lng,
  }) async {
    if (_isSearching) return;

    final requestId = ++_searchRequestId;
    _suggestionDebounce?.cancel();
    _suggestionRequestId++;

    setState(() {
      _showSuggestions = false;
      _isSearching = true;
      _searchedArea = place;
      _selectedTechnicianId = null;
      _resetRoutes();
    });

    unawaited(_saveToHistory(place));

    final techProvider = context.read<TechnicianProvider>();
    techProvider.clearTechnicians();

    final succeeded = await _fetchTechnicians(
      techProvider,
      place: place,
      lat: lat,
      lng: lng,
    );

    if (!mounted || requestId != _searchRequestId) return;

    setState(() => _isSearching = false);
    _locationFocus.unfocus();

    if (!succeeded) {
      // Still loading means a newer search (a refresh) replaced this one.
      if (!techProvider.isLoading) {
        _showErrorSnackBar(context.t.nearbySearchFailed);
      }
      return;
    }

    // Snapshot the successful search (service + place + coordinates) so the
    // profile and the booking dialog pre-fill from it.
    await _commitSearchContext(techProvider, place, lat, lng);
    if (!mounted || requestId != _searchRequestId) return;

    _collapsePanelIfResults();
    _updateMapBounds();
    await _fetchRoutesForTechnicians();
  }

  /// The typed text to send as a keyword. Null when it only names the selected
  /// service: the service id already filters for that, and sending partial or
  /// other-language text as well could hide every result.
  String? get _searchKeyword {
    final query = _serviceSearchQuery.trim();
    if (query.isEmpty) return null;
    final namesSelected = context.read<ServiceProvider>().localizedServices.any(
          (s) =>
      s.id == _selectedServiceId &&
          ServiceMatcher.matches(s, query, _currentLocale),
    );
    return namesSelected ? null : query;
  }

  /// SERVICES ONLY: categories are no longer sent from the search engine.
  Future<bool> _fetchTechnicians(
      TechnicianProvider techProvider, {
        required String place,
        double? lat,
        double? lng,
      }) {
    if (lat != null && lng != null) {
      return techProvider.searchByCoordinates(
        lat: lat,
        lng: lng,
        serviceId: _selectedServiceId,
        radius: _searchRadiusKm,
        search: _searchKeyword,
        locale: _currentLocale,
        placeName: place,
      );
    }
    return techProvider.searchByPlace(
      place: place,
      serviceId: _selectedServiceId,
      radius: _searchRadiusKm,
      search: _searchKeyword,
      locale: _currentLocale,
    );
  }

  void _collapsePanelIfResults() {
    if (!mounted) return;
    if (context.read<TechnicianProvider>().technicians.isNotEmpty) {
      setState(() => _isHeaderVisible = false);
    }
  }

  int get _activeRadiusKm =>
      context.read<TechnicianProvider>().searchRadiusKm ?? _searchRadiusKm;

  int? get _nextExpandStep {
    final current = _activeRadiusKm;
    for (final step in NearbyConstants.expandSteps) {
      if (step > current) return step;
    }
    return null;
  }

  Future<void> _retryWithLargerRadius() async {
    final next = _nextExpandStep;
    if (next == null) return;

    setState(() => _searchRadiusKm = next);

    if (_locationController.text.trim().isNotEmpty) {
      await _performSearch();
    }
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  // ==============================================================
  // BOOKING PRE-FILL (search -> profile -> booking dialog)
  // ==============================================================

  /// Forward-geocodes a typed place (e.g. "Bunju") when neither the picked
  /// suggestion nor the server returned coordinates.
  Future<_Place?> _geocodePlace(String query) async {
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search'
            '?q=${Uri.encodeComponent(query)}'
            '&format=json&limit=1&countrycodes=tz',
      );
      final response = await _http
          .get(url, headers: {'User-Agent': 'NearbyFundi/1.0'})
          .timeout(NearbyConstants.placeSearchTimeout);
      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body);
      if (data is! List || data.isEmpty) return null;
      final item = data.first as Map<String, dynamic>;
      final lat = double.tryParse(item['lat']?.toString() ?? '');
      final lng = double.tryParse(item['lon']?.toString() ?? '');
      if (lat == null || lng == null) return null;
      if (!TanzaniaMap.containsLatLng(LatLng(lat, lng))) return null;

      final display = item['display_name']?.toString() ?? query;
      return _Place(name: query, full: display, lat: lat, lng: lng);
    } catch (e) {
      debugPrint('geocodePlace error: $e');
      return null;
    }
  }

  /// Snapshots the SUCCESSFUL search (service + place + coordinates) so the
  /// profile and booking dialog can pre-fill from it.
  Future<void> _commitSearchContext(
      TechnicianProvider techProvider,
      String place,
      double? lat,
      double? lng,
      ) async {
    // Coordinates: server origin > picked/passed coordinates > geocode.
    double? oLat;
    double? oLng;
    if (techProvider.hasSearchOrigin) {
      oLat = techProvider.searchLat;
      oLng = techProvider.searchLng;
    } else if (lat != null && lng != null) {
      oLat = lat;
      oLng = lng;
    } else {
      final g = await _geocodePlace(place);
      if (g != null) {
        oLat = g.lat;
        oLng = g.lng;
      }
    }
    if (!mounted) return;

    // Service: selected chip (id + name) and the typed text.
    String? serviceName;
    if (_selectedServiceId != null) {
      for (final s in context.read<ServiceProvider>().localizedServices) {
        if (s.id == _selectedServiceId) {
          serviceName = s.name;
          break;
        }
      }
    }
    final query = _serviceSearchQuery.trim();

    BookingPrefill.commitSearch(SearchContext(
      serviceId: _selectedServiceId,
      serviceName: serviceName,
      serviceQuery: query.isEmpty ? null : query,
      lat: oLat,
      lng: oLng,
      // The place the user typed / picked ("Bunju"), not the server's label.
      placeName: place,
    ));
  }

  /// Publishes the selected service (id + name) and the typed service text
  /// while the user edits the filters (before the next search).
  void _publishService() {
    String? name;
    if (_selectedServiceId != null) {
      final all = context.read<ServiceProvider>().localizedServices;
      for (final s in all) {
        if (s.id == _selectedServiceId) {
          name = s.name;
          break;
        }
      }
    }

    BookingPrefill.setService(
      id: _selectedServiceId,
      name: name,
      query: _serviceSearchQuery.trim().isEmpty
          ? null
          : _serviceSearchQuery.trim(),
    );
  }

  /// Every way into a profile goes through here (or re-applies the search
  /// itself): the profile and booking dialog then see the search that
  /// produced the results.
  void _openTechnicianProfile(BuildContext ctx, int technicianId) {
    BookingPrefill.reapplyLastSearch();
    Navigator.pushNamed(
      ctx,
      AppRoutes.technicianDetail,
      arguments: technicianId,
    );
  }

  // ==============================================================
  // ROAD ROUTES
  // ==============================================================

  void _resetRoutes() {
    _routeRequestId++;
    _routeFlushTimer?.cancel();
    _routeFlushTimer = null;
    _routesData.clear();
    _routesVersion++;
    _isFetchingRoutes = false;
  }

  void _onRouteLoaded(int id, TechnicianRouteData route) {
    _routesData[id] = route;
    _routesVersion++;
    _routeFlushTimer ??= Timer(NearbyConstants.routeFlushInterval, () {
      _routeFlushTimer = null;
      if (mounted) setState(() {});
    });
  }

  Future<void> _fetchRoutesForTechnicians() async {
    if (!mounted) return;

    final techProvider = context.read<TechnicianProvider>();
    if (!techProvider.hasSearchOrigin) return;

    final origin = LatLng(techProvider.searchLat!, techProvider.searchLng!);

    final targets = _rankedValid(techProvider.technicians)
        .take(NearbyConstants.maxRouteTargets)
        .where((t) => !_routesData.containsKey(t.id))
        .map((t) => RouteTarget(
      id: t.id,
      point: LatLng(t.latitude!, t.longitude!),
      fallbackKm: t.distanceKm,
    ))
        .toList();

    if (targets.isEmpty) return;

    final requestId = ++_routeRequestId;
    setState(() => _isFetchingRoutes = true);

    bool cancelled() => !mounted || requestId != _routeRequestId;

    await RouteService.instance.fetchMany(
      origin: origin,
      targets: targets,
      batchSize: NearbyConstants.routeFetchBatchSize,
      isCancelled: cancelled,
      onRoute: (id, route) {
        if (cancelled()) return;
        _onRouteLoaded(id, route);
      },
    );

    if (cancelled()) return;

    _routeFlushTimer?.cancel();
    _routeFlushTimer = null;
    setState(() => _isFetchingRoutes = false);
  }

  // ==============================================================
  // CLEAR
  // ==============================================================

  /// True when the location field holds something other than the auto-fill.
  bool get _hasTypedLocation =>
      _locationController.text.isNotEmpty &&
          _locationController.text != _autoFilledLocation;

  /// True when there is anything for the "clear search" button to reset.
  bool _hasSearchState(TechnicianProvider p) =>
      _hasTypedLocation ||
          _serviceSearchController.text.isNotEmpty ||
          _searchedArea.isNotEmpty ||
          _selectedServiceId != null ||
          p.hasSearchOrigin ||
          p.technicians.isNotEmpty;

  void _clearAllFilters() {
    _locationController.clear();
    _serviceSearchController.clear();
    _suggestionDebounce?.cancel();
    _suggestionRequestId++;
    _searchRequestId++;
    _pickedPlace = null;
    _autoFilledLocation = null;
    _userEditedLocation = false; // back to the default behaviour
    BookingPrefill.clear();

    setState(() {
      _selectedServiceId = null;
      _autoServiceSelected = false;
      _selectedTechnicianId = null;
      _serviceSearchQuery = '';
      _resetRoutes();
      _searchedArea = '';
      _showSuggestions = false;
      _placeSuggestions = [];
      _isLoadingSuggestions = false;
      _isSearching = false;
      _isHeaderVisible = true;
      _searchRadiusKm = NearbyConstants.defaultRadiusKm;
    });

    context.read<TechnicianProvider>().clearTechnicians();
    _locationFocus.unfocus();
    _applyCamera(TanzaniaMap.center, TanzaniaMap.defaultZoom);

    // Back to the default: the user's current location.
    unawaited(_fillCurrentLocation(silent: true));
  }

  // ==============================================================
  // MAP BOUNDS
  // ==============================================================

  void _updateMapBounds() {
    if (!_mapReady || !mounted) return;

    final techProvider = context.read<TechnicianProvider>();
    if (!techProvider.hasSearchOrigin) return;

    final origin = LatLng(techProvider.searchLat!, techProvider.searchLng!);
    final safeOrigin =
    TanzaniaMap.containsLatLng(origin) ? origin : TanzaniaMap.center;

    final techPoints = techProvider.technicians
        .where((t) =>
    t.latitude != null &&
        t.longitude != null &&
        TanzaniaMap.containsLatLng(LatLng(t.latitude!, t.longitude!)))
        .map((t) => LatLng(t.latitude!, t.longitude!))
        .toList();

    if (techPoints.isEmpty) {
      _applyCamera(safeOrigin, 13);
      return;
    }

    final bounds = LatLngBounds.fromPoints([safeOrigin, ...techPoints]);

    final height = MediaQuery.sizeOf(context).height;
    final topPadding =
    _isHeaderVisible ? (height * 0.34).clamp(120.0, 260.0) : 110.0;
    final bottomPadding = (height * 0.24).clamp(140.0, 200.0);

    _fitBoundsSafely(
      bounds,
      EdgeInsets.fromLTRB(60, topPadding, 60, bottomPadding),
    );
  }

  void _scrollCarouselTo(int techId) {
    if (!_carouselController.hasClients) return;

    final index = _rankedTechs.indexWhere((t) => t.id == techId);
    if (index < 0) return;

    final target = index * (_carouselCardWidth + _carouselGap);
    final max = _carouselController.position.maxScrollExtent;

    _carouselController.animateTo(
      target.clamp(0.0, max).toDouble(),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  // ==============================================================
  // SERVICES (services only - no categories)
  // ==============================================================

  List<Service> _getFilteredServices(List<Service> services) {
    final query = _serviceSearchQuery.trim();
    if (query.isEmpty) return services;
    // The selected chip always stays visible, so its tick can be seen.
    final filtered = services
        .where((service) =>
    service.id == _selectedServiceId ||
        ServiceMatcher.matches(service, query, _currentLocale))
        .toList();

    // An auto-selected chip goes first so it is never off screen.
    if (_autoServiceSelected) {
      final index = filtered.indexWhere((s) => s.id == _selectedServiceId);
      if (index > 0) filtered.insert(0, filtered.removeAt(index));
    }
    return filtered;
  }

  /// Manual chip selection.
  void _selectService(int? serviceId) {
    setState(() {
      _selectedServiceId = serviceId;
      _autoServiceSelected = false;
    });
    _publishService();
  }

  /// Typing in the service box. When the text names exactly one service
  /// (e.g. "AC Repair") that service is selected automatically, so its chip
  /// shows the tick state. Un-matching the text un-selects an auto selection.
  void _onServiceQueryChanged(String value) {
    final match = ServiceMatcher.autoSelect(
      value,
      context.read<ServiceProvider>().localizedServices,
      _currentLocale,
    );

    setState(() {
      _serviceSearchQuery = value;
      if (match != null) {
        _selectedServiceId = match.id;
        _autoServiceSelected = true;
      } else if (_autoServiceSelected) {
        _selectedServiceId = null;
        _autoServiceSelected = false;
      }
    });

    _publishService();

    if (match != null) _showFirstServiceChips();
  }

  void _showFirstServiceChips() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_serviceChipScrollController.hasClients) return;
      _serviceChipScrollController.jumpTo(0);
    });
  }

  /// Text typed before the service list finished loading still gets its
  /// matching chip ticked. A manual selection is never replaced.
  void _syncServiceCatalog(List<Service> catalog) {
    if (identical(catalog, _serviceCatalogRef)) return;
    _serviceCatalogRef = catalog;
    if (catalog.isEmpty || _serviceSearchQuery.trim().isEmpty) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_selectedServiceId != null && !_autoServiceSelected) return;
      _onServiceQueryChanged(_serviceSearchController.text);
    });
  }

  void _clearServiceQuery() {
    _serviceSearchController.clear();
    setState(() {
      _serviceSearchQuery = '';
      if (_autoServiceSelected) {
        _selectedServiceId = null;
        _autoServiceSelected = false;
      }
    });
    _publishService();
  }

  // ==============================================================
  // RANKING
  // ==============================================================

  List<Technician> _rankedValid(List<Technician> technicians) {
    return technicians
        .where((t) => t.latitude != null && t.longitude != null)
        .toList()
      ..sort(Technician.byRank);
  }

  void _syncDerived(List<Technician> technicians) {
    final hash = Object.hashAll(technicians.map((t) => Object.hash(
      t.id,
      t.latitude,
      t.longitude,
      t.rating,
      t.distanceKm,
      t.completedJobsCount,
      t.requestsCount,
      t.reviewsCount,
      t.verified,
    )));

    if (identical(technicians, _techListRef) && hash == _techHash) return;

    _techListRef = technicians;
    _techHash = hash;
    _techVersion++;

    _rankedTechs = _rankedValid(technicians);
    _recommendedIds = _rankedTechs
        .take(NearbyConstants.recommendedCount)
        .map((t) => t.id)
        .toSet();
  }

  // ==============================================================
  // AVATAR
  // ==============================================================

  Widget _buildAvatar(Technician tech, {double? size, double? iconSize}) {
    final contextSize = size ?? ResponsiveConstants.getAvatarSize(context);
    final contextIconSize = iconSize ?? contextSize * 0.5;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    final fallback = Center(
      child: Icon(
        Icons.build_rounded,
        size: contextIconSize,
        color: AppTheme.greyText,
      ),
    );

    return Container(
      width: contextSize,
      height: contextSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipOval(
        child: SafeNetworkImage(
          url: tech.profilePhoto == null
              ? null
              : ImageUtils.getFullImageUrl(tech.profilePhoto!),
          size: contextSize,
          cacheWidth: (contextSize * dpr).round(),
          fallback: fallback,
        ),
      ),
    );
  }

  Widget _buildTileAvatar(Technician tech, bool recommended, double size) {
    if (!recommended) {
      return _buildAvatar(tech, size: size + 4, iconSize: size * 0.5);
    }
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: _gold,
      ),
      child: _buildAvatar(tech, size: size, iconSize: size * 0.5),
    );
  }

  Widget _verifiedBadge(double size, double leftPad) {
    return Padding(
      padding: EdgeInsets.only(left: leftPad),
      child: Icon(Icons.verified_rounded, color: _verifiedBlue, size: size),
    );
  }

  Widget _buildRecommendationPulse(Technician tech, double size) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final value = _pulseController.value;
        final scale = 0.8 + (value * 0.45);
        final opacity = 0.50 * (1 - value);

        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: scale,
              child: Container(
                width: size + 18,
                height: size + 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _gold.withValues(alpha: opacity.clamp(0.0, 1.0)),
                    width: 3,
                  ),
                ),
              ),
            ),
            child!,
          ],
        );
      },
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: _gold,
        ),
        child: _buildAvatar(tech, size: size, iconSize: size * 0.48),
      ),
    );
  }

  Widget _infoChip(IconData icon, String text, Color color) {
    final tone = _tone(context, color);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: tone),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: tone,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _proofChips(Technician t) => [
    if (t.completedJobsCount > 0)
      _infoChip(
        Icons.task_alt_rounded,
        context.t.nearbyJobsCount(t.completedJobsCount),
        AppTheme.accent,
      ),
    if (t.requestsCount > 0)
      _infoChip(
        Icons.assignment_turned_in_rounded,
        context.t.nearbyRequestsCount(t.requestsCount),
        AppTheme.primary,
      ),
  ];

  // ==============================================================
  // TECHNICIAN LIST (bottom sheet)
  // ==============================================================

  void _showTechniciansList(
      BuildContext context,
      List<Technician> technicians,
      Set<int> recommendedIds,
      ) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final isTablet = ResponsiveConstants.isTablet(context);
    final isDesktop = ResponsiveConstants.isDesktop(context);
    final ink = _ink(context);

    final sorted = [...technicians]..sort(Technician.byRank);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      constraints: const BoxConstraints(maxWidth: 900),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) {
        return DraggableScrollableSheet(
          initialChildSize: isDesktop ? 0.6 : (isTablet ? 0.7 : 0.78),
          minChildSize: isDesktop ? 0.3 : (isTablet ? 0.4 : 0.45),
          maxChildSize: isDesktop ? 0.85 : (isTablet ? 0.9 : 0.95),
          expand: false,
          builder: (context, controller) {
            final columns = ResponsiveConstants.getGridColumns(context);
            final pad = ResponsiveConstants.getPadding(context);

            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(pad + 6, 16, pad - 2, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 5,
                        height: 26,
                        decoration: BoxDecoration(
                          color: _gold,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${sorted.length} ${l10n.fundisFound}',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                      ),
                      _SoftIconButton(
                        icon: Icons.close_rounded,
                        onTap: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: columns > 1
                      ? GridView.builder(
                    controller: controller,
                    padding: EdgeInsets.all(pad),
                    cacheExtent: 400,
                    addAutomaticKeepAlives: false,
                    gridDelegate:
                    SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: pad,
                      mainAxisSpacing: pad,
                      childAspectRatio: isDesktop ? 3.0 : 2.6,
                    ),
                    itemCount: sorted.length,
                    itemBuilder: (_, index) {
                      final tech = sorted[index];
                      return _buildListTile(
                        context,
                        tech,
                        recommendedIds.contains(tech.id),
                      );
                    },
                  )
                      : ListView.separated(
                    controller: controller,
                    padding: EdgeInsets.all(pad),
                    cacheExtent: 400,
                    addAutomaticKeepAlives: false,
                    itemCount: sorted.length,
                    separatorBuilder: (_, __) =>
                    const SizedBox(height: 12),
                    itemBuilder: (_, index) {
                      final tech = sorted[index];
                      return _buildListTile(
                        context,
                        tech,
                        recommendedIds.contains(tech.id),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ==============================================================
  // LIST TILE
  // ==============================================================

  Widget _buildListTile(
      BuildContext context,
      Technician tech,
      bool recommended,
      ) {
    final theme = Theme.of(context);
    final ink = _ink(context);

    final route = _routesData[tech.id];
    final distance = route?.distanceKm ?? tech.distanceKm;
    final duration = route?.durationMin;
    final selected = _selectedTechnicianId == tech.id;

    return Material(
      color: selected
          ? Color.alphaBlend(
        _gold.withValues(alpha: 0.14),
        theme.colorScheme.surface,
      )
          : theme.colorScheme.surface,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          final navigator = Navigator.of(context);
          setState(() => _selectedTechnicianId = tech.id);
          navigator.pop();
          // Search context (service + place) travels to the profile.
          BookingPrefill.reapplyLastSearch();
          navigator.pushNamed(
            AppRoutes.technicianDetail,
            arguments: tech.id,
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _buildTileAvatar(tech, recommended, 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            tech.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: ink,
                            ),
                          ),
                        ),
                        if (tech.verified) _verifiedBadge(16, 5),
                      ],
                    ),
                    if (tech.area != null && tech.area!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        tech.area!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.hintColor,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _infoChip(
                          Icons.directions_car_rounded,
                          context.t.nearbyKm(distance.toStringAsFixed(1)),
                          AppTheme.primary,
                        ),
                        if (duration != null)
                          _infoChip(
                            Icons.access_time_rounded,
                            context.t
                                .nearbyApproxMin(duration.toStringAsFixed(0)),
                            AppTheme.accent,
                          ),
                        if (tech.rating > 0)
                          _infoChip(
                            Icons.star_rounded,
                            tech.rating.toStringAsFixed(1),
                            AppTheme.secondary,
                          ),
                        ..._proofChips(tech),
                        if (recommended)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _gold.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              context.t.nearbyTopPick,
                              style: const TextStyle(
                                color: _goldInk,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _softFill(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.chevron_right_rounded, color: ink, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // BOTTOM CAROUSEL CARD
  // ==============================================================

  Widget _buildTechCard(
      Technician tech,
      bool recommended,
      LatLng origin,
      double cardWidth,
      ) {
    final theme = Theme.of(context);
    final ink = _ink(context);

    final route = _routesData[tech.id];
    final distance = route?.distanceKm ?? tech.distanceKm;
    final duration = route?.durationMin;
    final selected = _selectedTechnicianId == tech.id;

    final compact = cardWidth < 290;
    final avatarSize = compact ? 46.0 : 52.0;

    final String subtitle;
    if (recommended) {
      subtitle = context.t.nearbyTopPick;
    } else if (tech.completedJobsCount > 0) {
      subtitle = context.t.nearbyJobsDone(tech.completedJobsCount);
    } else {
      subtitle = (tech.area != null && tech.area!.isNotEmpty) ? tech.area! : '';
    }

    return RepaintBoundary(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedTechnicianId = selected ? null : tech.id;
          });

          if (tech.latitude != null && tech.longitude != null) {
            _applyCamera(LatLng(tech.latitude!, tech.longitude!), 15);
          }

          _showTechnicianModal(context, tech, origin, recommended);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: cardWidth,
          margin: const EdgeInsets.only(right: _carouselGap),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: selected
                ? Color.alphaBlend(
              _gold.withValues(alpha: 0.16),
              theme.colorScheme.surface,
            )
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: selected ? 0.22 : 0.14),
                blurRadius: selected ? 20 : 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildTileAvatar(tech, recommended, avatarSize),
              const SizedBox(width: 10),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: box.maxWidth,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    tech.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: ink,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14.5,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                                if (tech.verified) _verifiedBadge(15, 4),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                if (tech.rating > 0) ...[
                                  const Icon(Icons.star_rounded,
                                      color: AppTheme.secondary, size: 15),
                                  const SizedBox(width: 2),
                                  Text(
                                    tech.rating.toStringAsFixed(1),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Expanded(
                                  child: Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: recommended
                                          ? _goldText(context)
                                          : theme.hintColor,
                                      fontSize: 12,
                                      height: 1.2,
                                      fontWeight: recommended
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _infoChip(
                                  Icons.directions_car_rounded,
                                  context.t
                                      .nearbyKm(distance.toStringAsFixed(1)),
                                  AppTheme.primary,
                                ),
                                if (duration != null)
                                  _infoChip(
                                    Icons.access_time_rounded,
                                    context.t.nearbyApproxMin(
                                        duration.toStringAsFixed(0)),
                                    AppTheme.accent,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // BUILD
  // ==============================================================

  @override
  Widget build(BuildContext context) {
    final techProvider = context.watch<TechnicianProvider>();
    final serviceProvider = context.watch<ServiceProvider>();
    final settings = context.watch<SettingsProvider>();
    final theme = Theme.of(context);
    final isLoggedIn =
    context.select<AuthProvider, bool>((auth) => auth.isLoggedIn);

    // Default the location to where the user is right now (editable).
    if (isLoggedIn) _scheduleInitialAutoFill();

    if (_currentLocale != settings.locale) {
      _currentLocale = settings.locale;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<ServiceProvider>().fetchServices(locale: _currentLocale);
      });
    }

    _syncServiceCatalog(serviceProvider.services);
    final services = _getFilteredServices(serviceProvider.localizedServices);

    _syncDerived(techProvider.technicians);
    final sortedByRank = _rankedTechs;
    final recommendedIds = _recommendedIds;

    _syncPulse(techProvider.hasSearchOrigin);

    final mq = MediaQuery.of(context);
    final clampedScaler = mq.textScaler.clamp(
      minScaleFactor: 0.9,
      maxScaleFactor: 1.2,
    );

    final hasFilters = _hasTypedLocation || _selectedServiceId != null;
    final hasTechnicians = techProvider.technicians.isNotEmpty;

    final showCarousel =
        techProvider.hasSearchOrigin && sortedByRank.isNotEmpty;
    final carouselOrigin = showCarousel
        ? LatLng(techProvider.searchLat!, techProvider.searchLng!)
        : TanzaniaMap.center;

    final fontScale = clampedScaler.scale(1.0);
    final carouselHeight = (116.0 * fontScale).clamp(116.0, 142.0);
    final cardWidth = (mq.size.width * 0.8).clamp(264.0, 340.0);
    _carouselCardWidth = cardWidth;

    final controlsBottom = showCarousel ? carouselHeight + 20 : 20.0;

    return MediaQuery(
      data: mq.copyWith(textScaler: clampedScaler),
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: _buildMapView(theme, techProvider, recommendedIds),
              ),
            ),

            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      alignment: Alignment.topCenter,
                      child: _isHeaderVisible
                          ? RepaintBoundary(
                        child: _buildSearchPanel(
                          context,
                          theme,
                          services,
                          techProvider,
                          hasFilters,
                        ),
                      )
                          : _buildShowSearchButton(theme),
                    ),
                  ),
                ),
              ),
            ),

            Positioned(
              right: 12,
              bottom: controlsBottom,
              child: Column(
                children: [
                  _MapControlButton(
                    icon: Icons.add,
                    tooltip: context.t.nearbyZoomIn,
                    onPressed: () => _zoomBy(1),
                  ),
                  const SizedBox(height: 8),
                  _MapControlButton(
                    icon: Icons.remove,
                    tooltip: context.t.nearbyZoomOut,
                    onPressed: () => _zoomBy(-1),
                  ),
                  const SizedBox(height: 8),
                  _MapControlButton(
                    icon: Icons.my_location_rounded,
                    tooltip: context.t.nearbyFitTechnicians,
                    onPressed: _updateMapBounds,
                    highlighted: true,
                  ),
                ],
              ),
            ),

            if (hasTechnicians)
              Positioned(
                left: 12,
                bottom: controlsBottom,
                child: Row(
                  children: [
                    _PillButton(
                      icon: Icons.list_rounded,
                      label: '${techProvider.technicians.length}',
                      tooltip: context.t.nearbyShowList,
                      filled: true,
                      onPressed: () => _showTechniciansList(
                        context,
                        techProvider.technicians,
                        recommendedIds,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _PillButton(
                      icon: Icons.fullscreen_rounded,
                      tooltip: context.t.nearbyShowFullMap,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const NearbyMapScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

            if (showCarousel)
              Positioned(
                left: 0,
                right: 0,
                bottom: 8,
                height: carouselHeight,
                child: ListView.builder(
                  controller: _carouselController,
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  cacheExtent: 600,
                  addAutomaticKeepAlives: false,
                  padding: const EdgeInsets.fromLTRB(12, 4, 2, 8),
                  itemCount: sortedByRank.length,
                  itemBuilder: (_, index) {
                    final tech = sortedByRank[index];
                    return _buildTechCard(
                      tech,
                      recommendedIds.contains(tech.id),
                      carouselOrigin,
                      cardWidth,
                    );
                  },
                ),
              ),

            if (_isFetchingRoutes)
              Positioned(
                bottom: showCarousel ? carouselHeight + 78 : 80,
                left: 0,
                right: 0,
                child: Center(
                  child: RepaintBoundary(child: _routeLoadingBadge()),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==============================================================
  // SEARCH PANEL
  // ==============================================================

  Widget _buildShowSearchButton(ThemeData theme) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: _PillButton(
          key: const ValueKey('hidden-search'),
          icon: Icons.search_rounded,
          label: context.t.nearbySearch,
          tooltip: context.t.nearbyShowSearch,
          filled: true,
          onPressed: () => setState(() => _isHeaderVisible = true),
        ),
      ),
    );
  }

  Widget _buildSearchPanel(
      BuildContext context,
      ThemeData theme,
      List<Service> services,
      TechnicianProvider techProvider,
      bool hasFilters,
      ) {
    final l10n = AppLocalizations.of(context)!;
    final ink = _ink(context);
    final media = MediaQuery.of(context);
    final loggedIn = AuthGuard.isLoggedIn(context);
    final availableHeight = media.size.height - media.viewInsets.bottom;
    final usedRadius = techProvider.searchRadiusKm ?? _searchRadiusKm;
    final canClear = _hasSearchState(techProvider);
    final hasSuggestionContent = _isLoadingSuggestions ||
        _placeSuggestions.isNotEmpty ||
        _searchHistory.isNotEmpty;

    return Container(
      key: const ValueKey('visible-search'),
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: availableHeight * 0.58),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 5,
                    height: 22,
                    decoration: BoxDecoration(
                      color: _gold,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.t.nearbyFindFundiTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _SoftIconButton(
                    icon: Icons.keyboard_arrow_up_rounded,
                    tooltip: context.t.nearbyHideSearch,
                    size: 34,
                    iconSize: 22,
                    onTap: () => setState(() => _isHeaderVisible = false),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // ── Location field + yellow search + clear search ──
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _locationController,
                      focusNode: _locationFocus,
                      readOnly: !loggedIn,
                      textInputAction: TextInputAction.search,
                      style: const TextStyle(fontSize: 14.5),
                      decoration: InputDecoration(
                        hintText: _isLocating
                            ? context.t.pickerGettingAddress
                            : l10n.searchLocation,
                        hintStyle:
                        TextStyle(color: theme.hintColor, fontSize: 14),
                        prefixIcon:
                        Icon(Icons.search_rounded, color: ink, size: 22),
                        // "my location" (auto-detect again) + map picker
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _isLocating
                                ? Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: ink,
                                ),
                              ),
                            )
                                : IconButton(
                              tooltip: context.t.pickerMyLocation,
                              icon: Icon(Icons.my_location_rounded,
                                  color: ink, size: 22),
                              onPressed: () =>
                                  _fillCurrentLocation(silent: false),
                            ),
                            IconButton(
                              tooltip: context.t.nearbyChooseOnMap,
                              icon: Icon(Icons.map_outlined,
                                  color: ink, size: 22),
                              onPressed: _openMapPicker,
                            ),
                          ],
                        ),
                        filled: true,
                        fillColor: _softFill(context),
                        isDense: true,
                        contentPadding:
                        const EdgeInsets.symmetric(vertical: 14),
                        border: _borderless(16),
                        enabledBorder: _borderless(16),
                        focusedBorder: _borderless(16),
                      ),
                      onChanged: _onLocationQueryChanged,
                      onTap: () {
                        if (!loggedIn) {
                          _locationFocus.unfocus();
                          AuthGuard.showLoginRequired(
                            context,
                            message: context.t.nearbySearchLoginMessage,
                          );
                          return;
                        }
                        setState(() => _showSuggestions = true);
                      },
                      onSubmitted: (_) => _performSearch(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 50,
                    width: 50,
                    child: ElevatedButton(
                      onPressed: _isSearching ? null : _performSearch,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _gold,
                        foregroundColor: AppTheme.primary,
                        disabledBackgroundColor:
                        _gold.withValues(alpha: 0.55),
                        elevation: 0,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(50, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isSearching
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppTheme.primary,
                        ),
                      )
                          : const Icon(Icons.search_rounded, size: 24),
                    ),
                  ),
                  if (canClear) ...[
                    const SizedBox(width: 10),
                    Tooltip(
                      message: context.t.nearbyClearSearch,
                      child: Material(
                        color: _softFill(context),
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _clearAllFilters,
                          child: SizedBox(
                            width: 50,
                            height: 50,
                            child: Icon(
                              Icons.close_rounded,
                              color: ink,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),

              if (_showSuggestions && hasSuggestionContent)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200),
                  child: _buildSuggestions(context, theme),
                ),

              if (_searchedArea.isNotEmpty &&
                  techProvider.technicians.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: AppTheme.error.withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.location_on_rounded,
                            color: AppTheme.error, size: 16),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _searchedArea,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _gold.withValues(alpha: 0.20),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          context.t.nearbyFoundWithRadius(
                            techProvider.technicians.length,
                            usedRadius,
                          ),
                          style: TextStyle(
                            color: _goldText(context),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              if (techProvider.searchExpanded &&
                  techProvider.technicians.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 15, color: theme.hintColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          context.t.nearbyExpandedNotice(usedRadius),
                          style: TextStyle(
                            color: theme.hintColor,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 10),

              // ── Service filter (typing auto-selects the matching chip) ──
              SizedBox(
                height: 42,
                child: TextField(
                  controller: _serviceSearchController,
                  readOnly: !loggedIn,
                  onTap: () {
                    if (!loggedIn) {
                      FocusScope.of(context).unfocus();
                      AuthGuard.showLoginRequired(
                        context,
                        message: context.t.nearbyFilterLoginMessage,
                      );
                    }
                  },
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: context.t.nearbyFilterByService,
                    hintStyle:
                    TextStyle(color: theme.hintColor, fontSize: 13.5),
                    prefixIcon:
                    Icon(Icons.build_outlined, color: ink, size: 18),
                    suffixIcon: _serviceSearchQuery.isNotEmpty
                        ? IconButton(
                      tooltip: context.t.nearbyClear,
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: _clearServiceQuery,
                    )
                        : null,
                    filled: true,
                    fillColor: _softFill(context),
                    isDense: true,
                    contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10),
                    border: _borderless(14),
                    enabledBorder: _borderless(14),
                    focusedBorder: _borderless(14),
                  ),
                  onChanged: _onServiceQueryChanged,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _performSearch(),
                ),
              ),

              if (services.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: SizedBox(
                    height: 38,
                    child: ListView(
                      controller: _serviceChipScrollController,
                      scrollDirection: Axis.horizontal,
                      children: [
                        _buildChip(
                          label: context.t.nearbyAll,
                          isSelected: _selectedServiceId == null,
                          onTap: () => _selectService(null),
                        ),
                        ...services.map((service) {
                          final selected = _selectedServiceId == service.id;
                          return _buildChip(
                            label: service.name,
                            isSelected: selected,
                            onTap: () =>
                                _selectService(selected ? null : service.id),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

              if (hasFilters)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: TextButton.icon(
                    onPressed: _clearAllFilters,
                    icon: const Icon(Icons.clear_all_rounded, size: 18),
                    label: Text(context.t.nearbyClearFilters),
                    style: TextButton.styleFrom(
                      foregroundColor: ink,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  InputBorder _borderless(double radius) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(radius),
    borderSide: BorderSide.none,
  );

  // ==============================================================
  // SUGGESTIONS
  // ==============================================================
  //
  // The tinted background lives on a Material (not a colored
  // Container/DecoratedBox) so the ListTiles' own background and ink
  // splashes are painted on it and stay visible.

  Widget _buildSuggestions(BuildContext context, ThemeData theme) {
    final ink = _ink(context);
    final showHistoryHeader = _searchHistory.isNotEmpty &&
        _placeSuggestions.isEmpty &&
        !_isLoadingSuggestions;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: _softFill(context),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          children: [
            if (showHistoryHeader)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 6, 0),
                child: Row(
                  children: [
                    Text(
                      context.t.nearbyRecentSearches,
                      style: TextStyle(
                        color: theme.hintColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _clearHistory,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 28),
                      ),
                      child: Text(
                        context.t.nearbyClear,
                        style: TextStyle(color: ink, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            if (showHistoryHeader)
              ..._searchHistory.map(
                    (place) => ListTile(
                  dense: true,
                  leading: Icon(Icons.history_rounded,
                      color: theme.hintColor, size: 18),
                  title: Text(
                    place,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
                  onTap: () {
                    _userEditedLocation = true;
                    _locationController.text = place;
                    _pickedPlace = null;
                    setState(() => _showSuggestions = false);
                    _performSearch();
                  },
                ),
              ),
            if (_isLoadingSuggestions)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            ..._placeSuggestions.map((suggestion) {
              return ListTile(
                dense: true,
                leading: const Icon(Icons.location_on_outlined,
                    color: AppTheme.error, size: 18),
                title: Text(
                  suggestion.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
                subtitle: Text(
                  suggestion.full,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5),
                ),
                onTap: () {
                  _userEditedLocation = true;
                  _locationController.text = suggestion.name;
                  _pickedPlace = suggestion;
                  setState(() => _showSuggestions = false);
                  _performSearch();
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  // ==============================================================
  // MAP
  // ==============================================================

  Widget _buildMapView(
      ThemeData theme,
      TechnicianProvider techProvider,
      Set<int> recommendedIds,
      ) {
    final isTablet = ResponsiveConstants.isTablet(context);
    final isDesktop = ResponsiveConstants.isDesktop(context);
    final hasOrigin = techProvider.hasSearchOrigin;

    final origin = hasOrigin
        ? LatLng(techProvider.searchLat!, techProvider.searchLng!)
        : TanzaniaMap.center;

    final safeOrigin =
    TanzaniaMap.containsLatLng(origin) ? origin : TanzaniaMap.center;

    final technicians = hasOrigin ? _rankedTechs : const <Technician>[];

    Widget? overlay;
    if (!hasOrigin) {
      overlay = _emptyMapState(
        theme,
        Icons.map_outlined,
        context.t.nearbySearchForTechnicians,
      );
    } else if (technicians.isEmpty) {
      overlay = _emptyMapState(
        theme,
        Icons.person_search_rounded,
        context.t.nearbyNoTechniciansNearby,
        showExpandRadius: true,
      );
    }

    final polylineKey = Object.hash(
      hasOrigin,
      _techVersion,
      _routesVersion,
      _selectedTechnicianId,
    );
    if (polylineKey != _polylineKey) {
      _polylineKey = polylineKey;
      _polylineCache = buildRoutePolylines(
        routes: {
          for (final tech in technicians)
            if (_routesData[tech.id] != null) tech.id: _routesData[tech.id]!,
        },
        selectedId: _selectedTechnicianId,
        lineColor: AppTheme.primary,
        selectedColor: _gold,
      );
    }

    final markerWidth = ResponsiveConstants.getMarkerWidth(context);
    final markerHeight = ResponsiveConstants.getMarkerHeight(context);
    final avatarSize = ResponsiveConstants.getAvatarSize(context);

    final markerKey = Object.hash(
      hasOrigin,
      _techVersion,
      _routesVersion,
      _selectedTechnicianId,
      markerWidth,
      markerHeight,
      avatarSize,
      safeOrigin.latitude,
      safeOrigin.longitude,
      Localizations.localeOf(context).languageCode,
    );
    if (markerKey != _markerKey) {
      _markerKey = markerKey;
      _markerCache = _buildTechnicianMarkers(
        technicians: technicians,
        recommendedIds: recommendedIds,
        origin: safeOrigin,
        markerWidth: markerWidth,
        markerHeight: markerHeight,
        avatarSize: avatarSize,
      );
    }

    final originPulse = Marker(
      point: safeOrigin,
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

    final originMarker = Marker(
      point: safeOrigin,
      width: 60,
      height: 60,
      alignment: Alignment.bottomCenter,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.location_on_rounded,
              color: AppTheme.error,
              size: isDesktop ? 48 : (isTablet ? 42 : 38),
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
      ),
    );

    // Build MapOptions ONCE.
    _mapOptions ??= MapOptions(
      initialCenter: safeOrigin,
      initialZoom: hasOrigin
          ? (isDesktop ? 14 : (isTablet ? 13.5 : 13))
          : TanzaniaMap.defaultZoom,
      minZoom: TanzaniaMap.minZoom,
      maxZoom: TanzaniaMap.maxZoom,
      cameraConstraint: TanzaniaMap.constraint,
      onMapReady: () {
        _mapReady = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _updateMapBounds();
        });
      },
      onTap: (_, __) {
        if (_selectedTechnicianId != null) {
          setState(() => _selectedTechnicianId = null);
        }
        if (_showSuggestions) {
          setState(() => _showSuggestions = false);
          _locationFocus.unfocus();
        }
      },
      interactionOptions: _interactionOptions,
    );

    final map = FlutterMap(
      mapController: _mapController,
      options: _mapOptions!,
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: NearbyConstants.userAgentPackageName,
          maxZoom: 19,
        ),
        PolylineLayer(polylines: _polylineCache),
        MarkerLayer(
          markers: [
            if (hasOrigin) ...[originPulse, originMarker],
            ..._markerCache,
          ],
        ),
        RichAttributionWidget(
          alignment: AttributionAlignment.bottomLeft,
          attributions: [
            TextSourceAttribution(
              '© OpenStreetMap contributors',
              onTap: () {
                launchUrl(
                  Uri.parse('https://www.openstreetmap.org/copyright'),
                );
              },
            ),
          ],
        ),
      ],
    );

    return Stack(
      children: [
        Positioned.fill(child: map),
        if (overlay != null) Positioned.fill(child: overlay),
      ],
    );
  }

  List<Marker> _buildTechnicianMarkers({
    required List<Technician> technicians,
    required Set<int> recommendedIds,
    required LatLng origin,
    required double markerWidth,
    required double markerHeight,
    required double avatarSize,
  }) {
    return technicians.reversed.map((tech) {
      final route = _routesData[tech.id];
      final distance = route?.distanceKm ?? tech.distanceKm;
      final selected = _selectedTechnicianId == tech.id;
      final isRecommended = recommendedIds.contains(tech.id);

      return Marker(
        point: LatLng(tech.latitude!, tech.longitude!),
        width: markerWidth,
        height: markerHeight,
        alignment: Alignment.bottomCenter,
        child: RepaintBoundary(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() {
                _selectedTechnicianId = selected ? null : tech.id;
              });
              if (!selected) _scrollCarouselTo(tech.id);
              _showTechnicianModal(context, tech, origin, isRecommended);
            },
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (isRecommended)
                    _buildRecommendationPulse(tech, avatarSize)
                  else
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? _gold : AppTheme.primary,
                      ),
                      child: _buildAvatar(
                        tech,
                        size: avatarSize,
                        iconSize: avatarSize * 0.5,
                      ),
                    ),
                  if (distance > 0) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isRecommended || selected
                            ? _gold
                            : AppTheme.primary,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 5,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        context.t.nearbyKm(distance.toStringAsFixed(1)),
                        style: TextStyle(
                          color: isRecommended || selected
                              ? AppTheme.primary
                              : Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }).toList();
  }

  // ==============================================================
  // EMPTY MAP
  // ==============================================================

  Widget _emptyMapState(
      ThemeData theme,
      IconData icon,
      String message, {
        bool showExpandRadius = false,
      }) {
    final ink = _ink(context);
    final nextStep = _nextExpandStep;
    final current = _activeRadiusKm;

    final String subtitle = showExpandRadius
        ? (nextStep == null
        ? context.t.nearbyNoneWithinMax(NearbyConstants.maxRadiusKm)
        : context.t.nearbyNoneWithin(current))
        : context.t.nearbySearchHint;

    return Container(
      color: theme.scaffoldBackgroundColor,
      alignment: Alignment.center,
      padding: const EdgeInsets.only(top: 140, left: 24, right: 24),
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 170,
              height: 170,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 170,
                    height: 170,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.primary.withValues(alpha: 0.04),
                    ),
                  ),
                  Container(
                    width: 125,
                    height: 125,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.primary.withValues(alpha: 0.07),
                    ),
                  ),
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.primary,
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primary.withValues(alpha: 0.30),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Icon(icon, size: 38, color: _gold),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              message,
              style: TextStyle(
                color: ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.hintColor, fontSize: 13.5),
            ),
            if (showExpandRadius && nextStep != null) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _retryWithLargerRadius,
                icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                label: Text(
                  context.t.nearbySearchWiderUpTo(nextStep),
                  style: const TextStyle(fontSize: 13),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==============================================================
  // ROUTE LOADING
  // ==============================================================

  Widget _routeLoadingBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: AppTheme.primary,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: _gold,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            context.t.nearbyFindingRoutes,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // TECHNICIAN MODAL
  // ==============================================================

  Widget _statTile(
      IconData icon,
      String value,
      String label,
      Color color,
      ) {
    final tone = _tone(context, color);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Icon(icon, color: tone, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statRow(List<Widget> tiles) {
    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          tiles[i],
        ],
      ],
    );
  }

  void _showTechnicianModal(
      BuildContext context,
      Technician tech,
      LatLng origin,
      bool recommended,
      ) {
    final theme = Theme.of(context);
    final ink = _ink(context);
    final goldText = _goldText(context);
    final l10n = context.t;

    final route = _routesData[tech.id];
    final distance = route?.distanceKm ?? tech.distanceKm;
    final duration = route?.durationMin;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.colorScheme.surface,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (sheetContext) {
        final mainStats = <Widget>[
          _statTile(
            Icons.directions_car_rounded,
            l10n.nearbyKm(distance.toStringAsFixed(1)),
            l10n.nearbyStatDistance,
            AppTheme.primary,
          ),
          if (duration != null)
            _statTile(
              Icons.access_time_rounded,
              l10n.nearbyApproxMin(duration.toStringAsFixed(0)),
              l10n.nearbyStatDriveTime,
              AppTheme.accent,
            ),
          if (tech.rating > 0)
            _statTile(
              Icons.star_rounded,
              tech.rating.toStringAsFixed(1),
              l10n.nearbyStatRating,
              AppTheme.secondary,
            ),
        ];

        final proofStats = <Widget>[
          if (tech.completedJobsCount > 0)
            _statTile(
              Icons.task_alt_rounded,
              '${tech.completedJobsCount}',
              l10n.nearbyStatJobsDone,
              AppTheme.accent,
            ),
          if (tech.requestsCount > 0)
            _statTile(
              Icons.assignment_turned_in_rounded,
              '${tech.requestsCount}',
              l10n.nearbyStatRequests,
              AppTheme.primary,
            ),
          if (tech.reviewsCount > 0)
            _statTile(
              Icons.reviews_rounded,
              '${tech.reviewsCount}',
              l10n.nearbyStatReviews,
              AppTheme.secondary,
            ),
        ];

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.dividerColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: _gold,
                      ),
                      child: _buildAvatar(tech, size: 62, iconSize: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  tech.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 19,
                                    color: ink,
                                  ),
                                ),
                              ),
                              if (tech.verified) _verifiedBadge(19, 6),
                            ],
                          ),
                          if (tech.area != null && tech.area!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  const Icon(Icons.location_on_rounded,
                                      color: AppTheme.error, size: 15),
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(
                                      tech.area!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: theme.hintColor,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    _SoftIconButton(
                      icon: Icons.close_rounded,
                      onTap: () => Navigator.pop(sheetContext),
                    ),
                  ],
                ),

                if (recommended)
                  Container(
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: _gold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded,
                            color: goldText, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.nearbyRecommendedReason,
                            style: TextStyle(
                              color: goldText,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 16),

                _statRow(mainStats),
                if (proofStats.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _statRow(proofStats),
                ],

                if (tech.services.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: tech.services.map((service) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _softFill(context),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          service,
                          style: TextStyle(
                            color: ink,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      // Search context (service + place) travels to the
                      // profile and the booking dialog.
                      _openTechnicianProfile(context, tech.id);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      l10n.nearbyViewProfile,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==============================================================
  // CHIP
  // ==============================================================
  //
  // The chip background is painted by the Material itself (it animates
  // color changes), so the InkWell splash is drawn above it and stays
  // visible instead of being covered by a child decoration.
  // A selected chip shows the tick icon.

  Widget _buildChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);

    final Color background =
    isSelected ? AppTheme.primary : _softFill(context);
    final Color foreground =
    isSelected ? Colors.white : theme.colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          animationDuration: const Duration(milliseconds: 160),
          child: InkWell(
            onTap: () {
              if (!AuthGuard.ensure(
                context,
                message: context.t.nearbyFilterLoginMessage,
              )) {
                return;
              }
              onTap();
            },
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isSelected) ...[
                    const Icon(Icons.check_rounded, size: 15, color: _gold),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 13,
                      fontWeight:
                      isSelected ? FontWeight.w800 : FontWeight.w600,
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
}

// ================================================================
// SOFT ICON BUTTON
// ================================================================

class _SoftIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;
  final double iconSize;

  const _SoftIconButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 38,
    this.iconSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: _softFill(context),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: iconSize, color: _ink(context)),
        ),
      ),
    );

    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

// ================================================================
// MAP CONTROL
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
    return Material(
      color: highlighted
          ? AppTheme.primary
          : Theme.of(context).colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(
          icon,
          color: highlighted ? _gold : _ink(context),
          size: 22,
        ),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      ),
    );
  }
}

// ================================================================
// PILL BUTTON
// ================================================================

class _PillButton extends StatelessWidget {
  final IconData icon;
  final String? label;
  final String tooltip;
  final VoidCallback onPressed;
  final bool filled;

  const _PillButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.label,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : _ink(context);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: filled ? AppTheme.primary : Theme.of(context).colorScheme.surface,
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onPressed,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: label == null ? 12 : 16,
              vertical: 12,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: filled ? _gold : fg, size: 22),
                if (label != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    label!,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}