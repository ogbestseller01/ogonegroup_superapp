// lib/screens/fundi/journey/fundi_journey_screen.dart
//
// Fundi → customer navigation on OpenStreetMap (Tanzania only).
//  • Road route (OSRM) — never a straight line; follows real roads
//  • Turn-by-turn banner, voice, current road and road list
//  • Distance left, time left, arrival clock; re-routes when off-road
//  • Wrong-way alert: banner, voice, vibration, red marker and line back
//  • Marker glides; map turns with travel direction when navigating
//  • Zoom in / out, overview, follow and compass (same pattern as Nearby)
//  • Camera clamped to TanzaniaMap (bounds + min/max zoom)
//  • Customer (asCustomer: true): follows the fundi, no GPS needed.
// All user-visible text comes from AppLocalizations (ARB files).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../config/app_theme.dart';
import '../../../config/tanzania_map.dart';
import '../../../l10n/app_localizations.dart';
import '../../../services/api_service.dart';
import 'journey_service.dart';
import 'journey_tracker.dart';

const String _userAgentPackageName = 'com.ogonegroup.nearbyfundi';

class FundiJourneyScreen extends StatefulWidget {
  final int jobId;
  final String jobNumber;

  /// Customer view: follows the fundi, never sends GPS.
  final bool asCustomer;

  /// Ask "Start journey?" as soon as the screen opens.
  final bool promptStart;

  const FundiJourneyScreen({
    super.key,
    required this.jobId,
    required this.jobNumber,
    this.asCustomer = false,
    this.promptStart = false,
  });

  @override
  State<FundiJourneyScreen> createState() => _FundiJourneyScreenState();
}

class _FundiJourneyScreenState extends State<FundiJourneyScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _pollEvery = Duration(seconds: 4);
  static const double _offRouteM = 40;
  static const double _againstDeg = 130; // driving the opposite way
  static const double _movingMs = 2.5; // ignore direction when slower
  static const double _panelSpace = 270;

  final ApiService _api = ApiService();
  final MapController _map = MapController();
  final FlutterTts _tts = FlutterTts();
  late final AnimationController _anim;

  JourneyData? _data;
  bool _loading = true;
  bool _busy = false;
  bool _mapReady = false;
  bool _follow = true;
  bool _headingUp = true;
  bool _muted = false;
  bool _arrivedShown = false;
  String? _error;

  // Marker animation (smooth glide between GPS points)
  LatLng? _shown;
  LatLng? _animFrom;
  LatLng? _animTo;
  double _heading = 0;
  DateTime _lastFix = DateTime.now();
  final List<LatLng> _trail = [];

  // Route (road geometry from OSRM — never a straight line)
  RouteResult? _route;
  RouteProgress? _progress;
  bool _routing = false;
  int _offCount = 0;
  int _againstCount = 0;
  bool _wrongWay = false;
  double? _travelBearing; // set only while really moving
  Timer? _wrongTimer;
  DateTime _lastRoute = DateTime.fromMillisecondsSinceEpoch(0);
  final Set<String> _spoken = {};

  StreamSubscription<Position>? _posSub;
  StreamSubscription<JourneyData>? _dataSub;
  Timer? _poll;

  // ---------------------------------------------------------------
  // helpers
  // ---------------------------------------------------------------
  AppLocalizations get l10n => AppLocalizations.of(context)!;

  bool get _sw => Localizations.localeOf(context).languageCode == 'sw';

  bool get _active => _data?.journey?.isActive ?? false;
  bool get _navigating => _active && !widget.asCustomer;
  LatLng? get _dest => _data?.destination;

  double? get _remainingM {
    final d = _dest;
    final p = _shown;
    if (d == null || p == null) return null;
    return _progress?.remainingM ?? metersBetween(p, d);
  }

  int? get _etaMinutes {
    final rem = _remainingM;
    if (rem == null) return null;
    final r = _route;
    final seconds = r != null && r.distanceM > 0
        ? r.durationS * (rem / r.distanceM).clamp(0.0, 1.5)
        : rem / (30000 / 3600); // ~30 km/h fallback
    return (seconds / 60).ceil().clamp(1, 999).toInt();
  }

  String _clock(int minutesFromNow) {
    final t = DateTime.now().add(Duration(minutes: minutesFromNow));
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
  }

  String _fmtDistance(double m) => m < 1000
      ? '${(m / 10).round() * 10} m'
      : '${(m / 1000).toStringAsFixed(1)} km';

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? AppTheme.error : AppTheme.primary,
      ));
  }

  // ---------------------------------------------------------------
  // SAFE CAMERA (same idea as NearbyScreen — Tanzania only)
  // ---------------------------------------------------------------

  LatLng _clampCenter(LatLng c) {
    final b = TanzaniaMap.bounds;
    return LatLng(
      c.latitude.clamp(b.south, b.north),
      c.longitude.clamp(b.west, b.east),
    );
  }

  double _clampZoom(double z) =>
      z.clamp(TanzaniaMap.minZoom, TanzaniaMap.maxZoom);

  void _applyCamera(LatLng center, double zoom, {double? rotation}) {
    if (!_mapReady || !mounted) return;
    final c = _clampCenter(center);
    final z = _clampZoom(zoom);
    if (rotation != null) {
      _map.moveAndRotate(c, z, rotation);
    } else {
      _map.move(c, z);
    }
  }

  void _fitBoundsSafely(LatLngBounds bounds, EdgeInsets padding) {
    if (!_mapReady || !mounted) return;

    // Identical / near-identical points → give a minimum span so we zoom IN
    // instead of falling back to the whole country (same as Nearby).
    const minSpan = 0.01;
    var south = bounds.south;
    var north = bounds.north;
    var west = bounds.west;
    var east = bounds.east;

    if (north - south < minSpan) {
      final mid = (north + south) / 2;
      south = mid - minSpan / 2;
      north = mid + minSpan / 2;
    }
    if (east - west < minSpan) {
      final mid = (east + west) / 2;
      west = mid - minSpan / 2;
      east = mid + minSpan / 2;
    }

    final b = TanzaniaMap.bounds;
    final sw = LatLng(
      south.clamp(b.south, b.north),
      west.clamp(b.west, b.east),
    );
    final ne = LatLng(
      north.clamp(b.south, b.north),
      east.clamp(b.west, b.east),
    );

    if (sw.latitude >= ne.latitude || sw.longitude >= ne.longitude) {
      _applyCamera(
        LatLng((sw.latitude + ne.latitude) / 2, (sw.longitude + ne.longitude) / 2),
        14,
      );
      return;
    }

    try {
      _map.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds(sw, ne),
          padding: padding,
          maxZoom: 17,
          minZoom: TanzaniaMap.minZoom,
        ),
      );
      final cam = _map.camera;
      if (!TanzaniaMap.containsLatLng(cam.center) ||
          cam.zoom < TanzaniaMap.minZoom ||
          cam.zoom > TanzaniaMap.maxZoom) {
        _applyCamera(TanzaniaMap.center, TanzaniaMap.defaultZoom);
      }
    } catch (e) {
      debugPrint('Journey fitCamera failed: $e');
      _applyCamera(TanzaniaMap.center, TanzaniaMap.defaultZoom);
    }
  }

  // ---------------------------------------------------------------
  // lifecycle
  // ---------------------------------------------------------------
  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..addListener(_tick);
    if (!widget.asCustomer) {
      final tracker = JourneyTracker.instance;
      _posSub = tracker.positions.listen(_onPosition);
      _dataSub = tracker.updates.listen(_onServerData);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    // The tracker keeps running; only this screen stops listening.
    _posSub?.cancel();
    _dataSub?.cancel();
    _poll?.cancel();
    _wrongTimer?.cancel();
    _tts.stop();
    WakelockPlus.disable();
    _anim.dispose();
    _map.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------
  // load
  // ---------------------------------------------------------------
  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _mapReady = false;
    });

    final res = await _api.getJobJourney(widget.jobId);
    if (!mounted) return;

    if (!res.success || res.data is! Map) {
      setState(() {
        _loading = false;
        _error = res.message;
      });
      return;
    }

    final data = JourneyData.fromJson(Map<String, dynamic>.from(res.data));
    setState(() {
      _data = data;
      _loading = false;
    });

    final j = data.journey;
    if (j != null && j.last != null) {
      final last = j.last!;
      if (TanzaniaMap.containsLatLng(last)) {
        _shown = last;
      }
    }

    if (j != null && j.isActive) {
      widget.asCustomer ? _startPolling() : await _startTracking();
    } else if (!widget.asCustomer && data.destination != null) {
      await _previewOwnPosition();
    }
    if (!mounted) return;

    await _refreshRoute(force: true);
    if (!mounted) return;
    if (!_navigating) _overview();

    if (widget.promptStart &&
        !widget.asCustomer &&
        data.canStart &&
        j == null) {
      _confirmStart();
    }
  }

  /// Shows the fundi's own position before the journey starts.
  Future<void> _previewOwnPosition() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) return;

      final p = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 8),
            ),
          );
      if (!mounted) return;
      final pt = LatLng(p.latitude, p.longitude);
      if (!TanzaniaMap.containsLatLng(pt)) return;
      setState(() => _shown = pt);
    } catch (e) {
      debugPrint('Preview position error: $e');
    }
  }

  // ---------------------------------------------------------------
  // permissions
  // ---------------------------------------------------------------
  Future<bool> _ensureLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!mounted) return false;
      _snack(l10n.journeyEnableGps, error: true);
      return false;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      if (!mounted) return false;
      _snack(l10n.journeyLocationPermission, error: true);
      return false;
    }
    return mounted;
  }

  // ---------------------------------------------------------------
  // START / CANCEL
  // ---------------------------------------------------------------
  Future<void> _confirmStart() async {
    if (_busy || !mounted) return;
    final ok = await _confirm(
      l10n.journeyStartConfirmTitle,
      l10n.journeyStartConfirmBody,
      l10n.journeyStart,
    );
    if (ok == true) _startJourney();
  }

  Future<void> _startJourney() async {
    if (_busy) return;
    if (!await _ensureLocation()) return;

    setState(() => _busy = true);
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );

      final pt = LatLng(p.latitude, p.longitude);
      if (!TanzaniaMap.containsLatLng(pt)) {
        if (mounted) {
          _snack(l10n.journeyOutsideTanzania, error: true);
        }
        return;
      }

      final res = await _api.startJobJourney(
        widget.jobId,
        latitude: p.latitude,
        longitude: p.longitude,
      );
      if (!mounted) return;

      if (!res.success || res.data is! Map) {
        _snack(res.message, error: true);
        return;
      }

      final data = JourneyData.fromJson(Map<String, dynamic>.from(res.data));
      setState(() {
        _data = data;
        _shown = pt;
        _trail
          ..clear()
          ..add(pt);
        _follow = true;
        _arrivedShown = false;
        _spoken.clear();
        _resetWrongWay();
      });

      HapticFeedback.mediumImpact();

      if (data.journey?.isArrived == true) {
        _onArrived();
      } else {
        await _startTracking();
        await _refreshRoute(force: true);
        if (mounted) _recenter();
        _speak(l10n.journeyStartedSpeak);
      }
    } catch (e) {
      if (mounted) {
        _snack(l10n.journeyLocationFailed, error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelJourney() async {
    final ok = await _confirm(
      l10n.journeyCancelConfirmTitle,
      l10n.journeyCancelConfirmBody,
      l10n.journeyCancelJourney,
      destructive: true,
    );
    if (ok != true || _busy || !mounted) return;

    setState(() => _busy = true);
    final res = await _api.cancelJobJourney(widget.jobId);
    if (!mounted) return;

    if (res.success && res.data is Map) {
      await _stopTracking();
      if (!mounted) return;
      setState(() {
        _data = JourneyData.fromJson(Map<String, dynamic>.from(res.data));
        _trail.clear();
        _busy = false;
      });
      _map.rotate(0);
      _overview();
      _snack(l10n.journeyCancelledSnack);
    } else {
      setState(() => _busy = false);
      _snack(res.message, error: true);
    }
  }

  // ---------------------------------------------------------------
  // LIVE TRACKING (fundi)
  // ---------------------------------------------------------------
  Future<void> _startTracking() async {
    if (widget.asCustomer) return;
    if (!await _ensureLocation()) return;

    final LocationSettings settings;
    if (defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 5,
        intervalDuration: const Duration(seconds: 2),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: l10n.journeyInProgressNotifTitle,
          notificationText: l10n.journeyInProgressNotifText,
          enableWakeLock: true,
        ),
      );
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.automotiveNavigation,
        distanceFilter: 5,
        pauseLocationUpdatesAutomatically: false,
        // Set to true only after adding the "location" background mode
        // (UIBackgroundModes) in Info.plist / Xcode capabilities.
        allowBackgroundLocationUpdates: false,
        showBackgroundLocationIndicator: true,
      );
    } else {
      settings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      );
    }

    await JourneyTracker.instance.start(widget.jobId, settings);
    WakelockPlus.enable(); // keep the screen on while navigating
  }

  Future<void> _stopTracking() async {
    _resetWrongWay();
    _travelBearing = null;
    _poll?.cancel();
    _poll = null;
    if (!widget.asCustomer &&
        JourneyTracker.instance.isTracking(widget.jobId)) {
      await JourneyTracker.instance.stop();
    }
    WakelockPlus.disable();
  }

  void _onPosition(Position p) {
    if (!mounted || !_navigating) return;
    if (p.accuracy > 60) return; // ignore very poor GPS fixes
    final pt = LatLng(p.latitude, p.longitude);
    if (!TanzaniaMap.containsLatLng(pt)) return;
    _travelBearing = p.speed > _movingMs ? p.heading : null;
    _moveTo(
      pt,
      heading: p.speed > 1.5 ? p.heading : null,
    );
    _checkWrongWay(pt, p.accuracy);
  }

  // ---------------------------------------------------------------
  // WRONG WAY: left the road route, or driving against it
  // ---------------------------------------------------------------
  void _checkWrongWay(LatLng pt, double accuracy) {
    final r = _route;
    if (r == null || !_navigating) return;
    final progress = r.progress(pt);

    // Allow for GPS error before saying the fundi left the road.
    final limit =
    accuracy + 15 > _offRouteM ? accuracy + 15 : _offRouteM;
    final off = progress.offRouteM > limit;
    final against = !off && _isAgainstRoute(progress);

    _offCount = off ? _offCount + 1 : 0;
    _againstCount = against ? _againstCount + 1 : 0;

    // Two or three bad fixes in a row, so one GPS jump is not reported.
    if (_offCount >= 2 || _againstCount >= 3) {
      if (!_wrongWay) _raiseWrongWay();
      _refreshRoute(); // new road route from here
    }
  }

  bool _isAgainstRoute(RouteProgress progress) {
    final travel = _travelBearing;
    if (travel == null) return false;

    // Road direction: from the snapped point to the next point ahead.
    final start = progress.ahead.first;
    for (final next in progress.ahead.skip(1)) {
      if (metersBetween(start, next) < 8) continue;
      final road = bearingBetween(start, next);
      final diff = ((travel - road + 540) % 360 - 180).abs();
      return diff > _againstDeg;
    }
    return false;
  }

  void _raiseWrongWay() {
    setState(() {
      _wrongWay = true;
      _follow = true; // bring the map back to the fundi
    });
    HapticFeedback.vibrate();
    _speak(l10n.journeyWrongWaySpeak);
    _holdWrongWay();
  }

  /// Keeps the alert visible until the fundi is back on a good route.
  void _holdWrongWay() {
    _wrongTimer?.cancel();
    _wrongTimer = Timer(const Duration(seconds: 6), () {
      if (!mounted) return;
      if (_offCount == 0 && _againstCount == 0) {
        setState(() => _wrongWay = false);
        _announce();
      } else {
        _holdWrongWay();
      }
    });
  }

  void _resetWrongWay() {
    _wrongTimer?.cancel();
    _wrongWay = false;
    _offCount = 0;
    _againstCount = 0;
  }

  void _onServerData(JourneyData data) {
    if (!mounted || data.jobId != widget.jobId) return;
    setState(() => _data = data);

    final j = data.journey;
    if (j?.isArrived == true) {
      _onArrived();
    } else if (j?.isCancelled == true) {
      _stopTracking();
    }
  }

  // ---------------------------------------------------------------
  // CUSTOMER VIEW: poll the fundi position
  // ---------------------------------------------------------------
  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(_pollEvery, (_) async {
      final res = await _api.getJobJourney(widget.jobId);
      if (!mounted || !res.success || res.data is! Map) return;

      final data = JourneyData.fromJson(Map<String, dynamic>.from(res.data));
      setState(() => _data = data);

      final j = data.journey;
      if (j?.last != null && TanzaniaMap.containsLatLng(j!.last!)) {
        _moveTo(j.last!);
      }

      if (j != null && !j.isActive) {
        _stopTracking();
        if (j.isArrived) _onArrived();
      }
    });
  }

  // ---------------------------------------------------------------
  // ARRIVED  → "Nimefika"
  // ---------------------------------------------------------------
  void _onArrived() {
    _stopTracking();
    if (_dest != null) _moveTo(_dest!);
    HapticFeedback.heavyImpact();

    if (_arrivedShown || !mounted) return;
    _arrivedShown = true;
    _speak(widget.asCustomer
        ? l10n.journeyFundiArrivedSpeak
        : l10n.journeyYouArrivedSpeak);

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: const Icon(Icons.check_circle_rounded,
            color: AppTheme.success, size: 56),
        title: Text(
          widget.asCustomer
              ? l10n.journeyFundiArrivedTitle
              : l10n.journeyYouArrivedTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          widget.asCustomer
              ? l10n.journeyFundiArrivedBody
              : l10n.journeyYouArrivedBody,
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
            child: Text(l10n.journeyOk),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // MARKER ANIMATION + CAMERA
  // ---------------------------------------------------------------
  void _moveTo(LatLng pt, {double? heading}) {
    if (!TanzaniaMap.containsLatLng(pt)) return;

    final from = _shown;
    if (from == null) {
      setState(() => _shown = pt);
      _updateProgress(pt);
      return;
    }

    final d = metersBetween(from, pt);
    if (d < 1.5) return;
    if (heading != null) {
      _heading = heading;
    } else if (d > 3) {
      _heading = (bearingBetween(from, pt) + 360) % 360;
    }

    // Glide for about as long as the gap between two GPS points.
    final now = DateTime.now();
    final gap = now.difference(_lastFix).inMilliseconds.clamp(500, 3500);
    _lastFix = now;

    _animFrom = from;
    _animTo = pt;
    _anim.duration = Duration(milliseconds: gap.toInt());
    _anim.forward(from: 0);

    _trail.add(from);
    if (_trail.length > 600) _trail.removeRange(0, _trail.length - 600);

    _updateProgress(pt);
  }

  void _tick() {
    final a = _animFrom;
    final b = _animTo;
    if (a == null || b == null) return;

    final t = _anim.value;
    final p = LatLng(
      a.latitude + (b.latitude - a.latitude) * t,
      a.longitude + (b.longitude - a.longitude) * t,
    );

    setState(() => _shown = p);

    if (_follow && _mapReady && (_active || widget.asCustomer)) {
      _cameraOn(p, _map.camera.zoom);
    }
  }

  void _cameraOn(LatLng p, double zoom) {
    final z = _clampZoom(zoom);
    final c = _clampCenter(p);
    if (_navigating && _headingUp) {
      _map.moveAndRotate(c, z, -_heading);
    } else {
      _map.move(c, z);
    }
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    final zoom = _clampZoom(_map.camera.zoom + delta);
    _applyCamera(_map.camera.center, zoom);
  }

  /// Shows the whole way from the fundi to the customer (road geometry).
  void _overview() {
    if (!_mapReady || !mounted) return;
    final d = _dest;
    final p = _shown;

    setState(() => _follow = false);
    try {
      _map.rotate(0);

      // Prefer full road polyline points when we have a route.
      final roadPoints = _route?.points;
      if (roadPoints != null && roadPoints.length >= 2) {
        _fitBoundsSafely(
          LatLngBounds.fromPoints(roadPoints),
          const EdgeInsets.fromLTRB(60, 140, 70, _panelSpace),
        );
        return;
      }

      if (d != null && p != null && metersBetween(p, d) > 20) {
        final pts = <LatLng>[p, d];
        if (_progress?.ahead != null && _progress!.ahead.length > 1) {
          pts.addAll(_progress!.ahead);
        }
        _fitBoundsSafely(
          LatLngBounds.fromPoints(pts),
          const EdgeInsets.fromLTRB(60, 140, 70, _panelSpace),
        );
      } else if (d != null) {
        _applyCamera(d, 16);
      }
    } catch (e) {
      debugPrint('Journey overview error: $e');
    }
  }

  void _recenter() {
    final p = _shown ?? _dest;
    if (p == null || !_mapReady) return;
    setState(() => _follow = true);
    _cameraOn(p, 17);
  }

  // ---------------------------------------------------------------
  // ROUTE, PROGRESS AND VOICE
  // Road geometry only (OSRM). Never draw a straight A→B line.
  // ---------------------------------------------------------------
  Future<void> _refreshRoute({bool force = false}) async {
    final from = _animTo ?? _shown;
    final to = _dest;
    if (from == null || to == null || _routing) return;
    final wait = Duration(seconds: _wrongWay ? 5 : 10);
    if (!force && DateTime.now().difference(_lastRoute) < wait) {
      return;
    }

    // Only route inside Tanzania.
    if (!TanzaniaMap.containsLatLng(from) || !TanzaniaMap.containsLatLng(to)) {
      return;
    }

    _routing = true;
    _lastRoute = DateTime.now();
    if (mounted) setState(() {}); // so UI can show "finding route"
    final r = await JourneyRouteService.fetch(
      from,
      to,
      bearing: _travelBearing,
    );
    _routing = false;

    if (!mounted) return;
    if (r == null) {
      setState(() {}); // clear loading indicator
      return;
    }

    setState(() {
      _route = r;
      _progress = r.progress(_animTo ?? from);
      _offCount = 0;
      _againstCount = 0;
      _spoken.clear();
    });
    _announce();
  }

  void _updateProgress(LatLng pt) {
    final r = _route;
    if (r == null) {
      _refreshRoute(); // no road route yet: keep trying
      return;
    }
    final p = r.progress(pt);
    setState(() => _progress = p);

    // The customer view has no GPS checks: just keep its route up to date.
    if (widget.asCustomer && p.offRouteM > _offRouteM) _refreshRoute();
    _announce();
  }

  void _announce() {
    final p = _progress;
    final step = p?.next;
    if (!_navigating || _wrongWay || p == null || step == null) return;

    if (p.toNextM <= 45) {
      if (_spoken.add('${p.nextIndex}:now')) {
        _spoken.add('${p.nextIndex}:soon');
        _speak(step.text(l10n));
      }
    } else if (p.toNextM <= 300 && _spoken.add('${p.nextIndex}:soon')) {
      final m = (p.toNextM / 10).round() * 10;
      _speak(l10n.journeyInMetres(m, step.text(l10n)));
    }
  }

  Future<void> _speak(String text) async {
    if (_muted || !mounted) return;
    try {
      await _tts.setLanguage(_sw ? 'sw-TZ' : 'en-US');
      await _tts.setSpeechRate(0.5);
      await _tts.speak(text);
    } catch (e) {
      debugPrint('Voice error: $e');
    }
  }

  IconData _turnIcon(RouteStep s) {
    if (s.type == 'arrive') return Icons.flag_rounded;
    if (s.type == 'roundabout' || s.type == 'rotary') {
      return Icons.roundabout_left_rounded;
    }
    switch (s.modifier) {
      case 'left':
        return Icons.turn_left_rounded;
      case 'right':
        return Icons.turn_right_rounded;
      case 'slight left':
        return Icons.turn_slight_left_rounded;
      case 'slight right':
        return Icons.turn_slight_right_rounded;
      case 'sharp left':
        return Icons.turn_sharp_left_rounded;
      case 'sharp right':
        return Icons.turn_sharp_right_rounded;
      case 'uturn':
        return Icons.u_turn_left_rounded;
      default:
        return Icons.straight_rounded;
    }
  }

  /// The roads the fundi will pass, in order.
  void _showRoadList() {
    final r = _route;
    if (r == null) return;
    final from = _progress?.nextIndex ?? -1;
    final steps = from < 0 ? r.steps : r.steps.sublist(from);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.6,
        child: Column(
          children: [
            Text(l10n.journeyRoadsYouWillPass,
                style:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                itemCount: steps.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) => ListTile(
                  leading: Icon(_turnIcon(steps[i])),
                  title: Text(steps[i].text(l10n)),
                  trailing: steps[i].distanceM > 0
                      ? Text(_fmtDistance(steps[i].distanceM))
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  // dialogs
  // ---------------------------------------------------------------
  Future<bool?> _confirm(
      String title,
      String message,
      String yes, {
        bool destructive = false,
      }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.journeyBack),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: destructive ? AppTheme.error : AppTheme.primary,
            ),
            child: Text(yes),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          widget.jobNumber.isNotEmpty
              ? widget.jobNumber
              : l10n.journeyTitle,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        actions: [
          if (!widget.asCustomer)
            IconButton(
              tooltip: l10n.journeyVoice,
              icon: Icon(
                _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: Colors.white,
              ),
              onPressed: () {
                setState(() => _muted = !_muted);
                if (_muted) _tts.stop();
              },
            ),
          IconButton(
            tooltip: l10n.journeyRefresh,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(
          child: CircularProgressIndicator(color: AppTheme.primary))
          : _error != null
          ? _buildError()
          : _buildBody(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 52),
            const SizedBox(height: 12),
            Text(_error ?? '', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: _load, child: Text(l10n.journeyRetry)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    final data = _data!;
    final dest = data.destination;

    if (dest == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_off_rounded, size: 56),
              const SizedBox(height: 12),
              Text(
                l10n.journeyNoLocation,
                textAlign: TextAlign.center,
                style:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ],
          ),
        ),
      );
    }

    // Destination must be in Tanzania for this map.
    final safeDest =
    TanzaniaMap.containsLatLng(dest) ? dest : TanzaniaMap.center;
    final progress = _progress;

    // Road path still to drive (from OSRM). Prefer this over any straight line.
    final List<LatLng>? roadAhead = progress?.ahead;
    final List<LatLng>? fullRoad =
    (_route != null && _route!.points.length >= 2) ? _route!.points : null;

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: _shown ?? safeDest,
            initialZoom: 16,
            minZoom: TanzaniaMap.minZoom,
            maxZoom: TanzaniaMap.maxZoom,
            cameraConstraint: TanzaniaMap.constraint,
            onMapReady: () {
              _mapReady = true;
              WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _navigating ? _recenter() : _overview());
            },
            // Dragging stops auto-follow. Pinch zoom keeps following.
            onMapEvent: (e) {
              if (e.source == MapEventSource.onDrag && _follow) {
                setState(() => _follow = false);
              }
            },
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: _userAgentPackageName,
              maxZoom: 19,
            ),
            PolylineLayer(
              polylines: [
                // ── ROAD ROUTE (OSRM geometry) — never a straight line ──
                // Full remaining road path while navigating / previewing.
                if (roadAhead != null && roadAhead.length > 1)
                  Polyline(
                    points: roadAhead,
                    strokeWidth: 7,
                    color: AppTheme.primary,
                    borderStrokeWidth: 2,
                    borderColor: Colors.white,
                  )
                else if (fullRoad != null)
                  Polyline(
                    points: fullRoad,
                    strokeWidth: 7,
                    color: AppTheme.primary,
                    borderStrokeWidth: 2,
                    borderColor: Colors.white,
                  ),
                // Way back to the road when the fundi went wrong
                if (_wrongWay &&
                    _shown != null &&
                    roadAhead != null &&
                    roadAhead.isNotEmpty)
                  Polyline(
                    points: [_shown!, roadAhead.first],
                    strokeWidth: 4,
                    color: AppTheme.error,
                  ),
                // Where the fundi has already passed (breadcrumb trail)
                if (_trail.length > 1)
                  Polyline(
                    points: [..._trail, if (_shown != null) _shown!],
                    strokeWidth: 5,
                    color: AppTheme.secondary,
                  ),
              ],
            ),
            MarkerLayer(
              markers: [
                // Turns still ahead
                if (_route != null &&
                    progress != null &&
                    progress.nextIndex >= 0)
                  for (final s in _route!.steps.skip(progress.nextIndex))
                    Marker(
                      point: s.at,
                      width: 12,
                      height: 12,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border:
                          Border.all(color: AppTheme.primary, width: 3),
                        ),
                      ),
                    ),
                // Customer place
                Marker(
                  point: safeDest,
                  width: 80,
                  height: 74,
                  alignment: Alignment.topCenter,
                  rotate: true, // stays upright when the map turns
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.error,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.journeyCustomer,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                      const Icon(Icons.location_on_rounded,
                          color: AppTheme.error, size: 44),
                    ],
                  ),
                ),
                // Fundi (moves smoothly, points the way of travel)
                if (_shown != null)
                  Marker(
                    point: _shown!,
                    width: 52,
                    height: 52,
                    child: Transform.rotate(
                      angle: _heading * 3.1415926535 / 180,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                          _wrongWay ? AppTheme.error : AppTheme.primary,
                          border:
                          Border.all(color: AppTheme.secondary, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.navigation_rounded,
                            color: Colors.white, size: 26),
                      ),
                    ),
                  ),
              ],
            ),
            RichAttributionWidget(
              alignment: AttributionAlignment.bottomLeft,
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
          ],
        ),

        // Finding road route indicator (no straight-line fallback)
        if (_routing && _route == null)
          Positioned(
            top: 80,
            left: 0,
            right: 0,
            child: Center(
              child: Material(
                color: AppTheme.primary,
                elevation: 4,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        l10n.journeyFindingRoute,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // Wrong-way alert replaces the next-turn banner
        if (_navigating && _wrongWay)
          Positioned(
              left: 12, right: 12, top: 12, child: _buildWrongWayBanner())
        else if (_navigating && progress?.next != null)
          Positioned(
              left: 12, right: 12, top: 12, child: _buildBanner(progress!)),

        // Zoom, overview, compass, follow (aligned with Nearby controls)
        Positioned(
          right: 12,
          top: 120,
          child: Column(
            children: [
              _mapButton('zoom_in', Icons.add_rounded,
                  l10n.journeyZoomIn, () => _zoomBy(1)),
              _mapButton('zoom_out', Icons.remove_rounded,
                  l10n.journeyZoomOut, () => _zoomBy(-1)),
              _mapButton('overview', Icons.zoom_out_map_rounded,
                  l10n.journeyWholeRoute, _overview),
              if (_navigating)
                _mapButton(
                  'compass',
                  _headingUp ? Icons.explore_rounded : Icons.north_rounded,
                  l10n.journeyTurnMapWithMe,
                      () {
                    setState(() => _headingUp = !_headingUp);
                    if (!_headingUp) _map.rotate(0);
                    _recenter();
                  },
                ),
              _mapButton('recenter', Icons.my_location_rounded,
                  l10n.journeyFollow, _recenter,
                  selected: _follow),
            ],
          ),
        ),

        // Bottom panel
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: SafeArea(top: false, child: _buildPanel(data)),
        ),
      ],
    );
  }

  Widget _mapButton(
      String tag, IconData icon, String tooltip, VoidCallback onTap,
      {bool selected = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FloatingActionButton.small(
        heroTag: 'journey_$tag',
        tooltip: tooltip,
        backgroundColor:
        selected ? AppTheme.primary : Theme.of(context).colorScheme.surface,
        foregroundColor: selected
            ? AppTheme.secondary
            : Theme.of(context).colorScheme.onSurface,
        onPressed: onTap,
        child: Icon(icon),
      ),
    );
  }

  Widget _buildWrongWayBanner() {
    return Material(
      color: AppTheme.error,
      elevation: 6,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.wrong_location_rounded,
                color: Colors.white, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.journeyWrongWay,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900)),
                  Text(l10n.journeyRerouting,
                      style:
                      const TextStyle(color: Colors.white, fontSize: 14)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBanner(RouteProgress p) {
    final step = p.next!;
    return Material(
      color: AppTheme.primary,
      elevation: 6,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _showRoadList,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(_turnIcon(step), color: Colors.white, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_fmtDistance(p.toNextM),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900)),
                    Text(step.text(l10n),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 14)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPanel(JourneyData data) {
    final theme = Theme.of(context);
    final ink = theme.brightness == Brightness.dark
        ? Colors.white
        : AppTheme.primary;
    final j = data.journey;
    final rem = _remainingM;
    final eta = _etaMinutes;
    final road = _progress?.currentRoad ?? '';

    Color statusColor = ink;
    String statusText = l10n.journeyNotStarted;
    IconData statusIcon = Icons.schedule_rounded;

    if (j != null && j.isActive) {
      statusText = widget.asCustomer
          ? l10n.journeyFundiOnTheWay
          : l10n.journeyOnTheWay;
      statusIcon = Icons.directions_car_rounded;
    } else if (j != null && j.isArrived) {
      statusColor = AppTheme.success;
      statusText = widget.asCustomer
          ? l10n.journeyFundiArrived
          : l10n.journeyYouArrived;
      statusIcon = Icons.check_circle_rounded;
    } else if (j != null && j.isCancelled) {
      statusColor = AppTheme.error;
      statusText = l10n.journeyCancelled;
      statusIcon = Icons.cancel_rounded;
    }

    final subtitle = [
      if (data.customerName != null) data.customerName!,
      if (data.destinationPlace != null) data.destinationPlace!,
    ].join(' • ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(statusIcon, color: statusColor, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(statusText,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: statusColor)),
                    if (subtitle.isNotEmpty)
                      Text(subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: theme.hintColor, fontSize: 12.5)),
                  ],
                ),
              ),
              if (_route != null)
                IconButton(
                  tooltip: l10n.journeyRoadsYouWillPass,
                  onPressed: _showRoadList,
                  icon: Icon(Icons.alt_route_rounded, color: ink),
                ),
            ],
          ),
          if (_active && road.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('${l10n.journeyNowOn}: $road',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 13, color: ink)),
          ],
          if (rem != null && !(j?.isArrived ?? false)) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                _stat(_fmtDistance(rem), l10n.journeyDistanceLeft, ink),
                if (eta != null) ...[
                  const SizedBox(width: 8),
                  _stat(l10n.journeyEtaMin(eta), l10n.journeyTimeLeft, ink),
                  const SizedBox(width: 8),
                  _stat(_clock(eta), l10n.journeyArrival, ink),
                ],
              ],
            ),
          ],
          if (!widget.asCustomer && !(j?.isArrived ?? false)) ...[
            const SizedBox(height: 10),
            _buildActions(data),
          ],
        ],
      ),
    );
  }

  Widget _stat(String value, String label, Color ink) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: ink.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            FittedBox(
              child: Text(value,
                  style: TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 16, color: ink)),
            ),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 10.5, color: ink.withValues(alpha: 0.6))),
          ],
        ),
      ),
    );
  }

  Widget _buildActions(JourneyData data) {
    if (data.journey?.isActive == true) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _busy ? null : _cancelJourney,
          icon: const Icon(Icons.close_rounded, size: 18),
          label: Text(l10n.journeyCancelJourney),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.error,
            side: const BorderSide(color: AppTheme.error),
            minimumSize: const Size(0, 46),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
        ),
      );
    }

    // Not started (or previously cancelled) → can start
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: (_busy || !data.canStart) ? null : _confirmStart,
        icon: _busy
            ? const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
              strokeWidth: 2, color: Colors.white),
        )
            : const Icon(Icons.navigation_rounded, size: 20),
        label: Text(l10n.journeyStartJourney),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 50),
          textStyle:
          const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }
}