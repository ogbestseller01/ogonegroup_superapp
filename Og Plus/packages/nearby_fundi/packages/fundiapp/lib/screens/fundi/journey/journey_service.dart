// lib/screens/fundi/journey/journey_service.dart

import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../l10n/app_localizations.dart';

const Distance _distance = Distance(roundResult: false);

double metersBetween(LatLng a, LatLng b) =>
    _distance.as(LengthUnit.Meter, a, b);

double bearingBetween(LatLng a, LatLng b) => _distance.bearing(a, b);

class JourneyInfo {
  final int id;
  final String status; // on_the_way | arrived | cancelled
  final int? distanceM;
  final LatLng? last;

  const JourneyInfo({
    required this.id,
    required this.status,
    this.distanceM,
    this.last,
  });

  bool get isActive => status == 'on_the_way';
  bool get isArrived => status == 'arrived';
  bool get isCancelled => status == 'cancelled';

  factory JourneyInfo.fromJson(Map<String, dynamic> j) {
    // Laravel may send decimals as strings.
    final lat = double.tryParse('${j['last_lat']}');
    final lng = double.tryParse('${j['last_lng']}');
    return JourneyInfo(
      id: (j['id'] as num).toInt(),
      status: j['status']?.toString() ?? 'on_the_way',
      distanceM: num.tryParse('${j['distance_m']}')?.toInt(),
      last: (lat != null && lng != null) ? LatLng(lat, lng) : null,
    );
  }
}

class JourneyData {
  final int jobId;
  final String jobNumber;
  final String? customerName;
  final LatLng? destination;
  final String? destinationPlace;
  final bool canStart;
  final JourneyInfo? journey;

  const JourneyData({
    required this.jobId,
    required this.jobNumber,
    this.customerName,
    this.destination,
    this.destinationPlace,
    this.canStart = false,
    this.journey,
  });

  factory JourneyData.fromJson(Map<String, dynamic> j) {
    final d = j['destination'];
    final jr = j['journey'];
    return JourneyData(
      jobId: (j['job_id'] as num).toInt(),
      jobNumber: j['job_number']?.toString() ?? '',
      customerName:
      j['customer'] is Map ? j['customer']['name']?.toString() : null,
      destination: d is Map
          ? LatLng((d['lat'] as num).toDouble(), (d['lng'] as num).toDouble())
          : null,
      destinationPlace: d is Map ? d['place']?.toString() : null,
      canStart: j['can_start'] == true,
      journey: jr is Map
          ? JourneyInfo.fromJson(Map<String, dynamic>.from(jr))
          : null,
    );
  }
}

/// One turn on the way.
class RouteStep {
  final String type; // depart, turn, roundabout, arrive ...
  final String modifier; // left, right, straight ...
  final String road;
  final int? exit;
  final LatLng at;
  final double distanceM; // length of the road after this turn

  const RouteStep({
    required this.type,
    required this.modifier,
    required this.road,
    required this.at,
    required this.distanceM,
    this.exit,
  });

  String text(AppLocalizations l) {
    if (type == 'arrive') return l.journeyArriveAtCustomer;

    if (type == 'depart') {
      return road.isEmpty ? l.journeyHeadOut : l.journeyHeadOutOn(road);
    }

    if (type == 'roundabout' || type == 'rotary') {
      final n = exit;
      if (n == null) {
        return road.isEmpty
            ? l.journeyEnterRoundabout
            : l.journeyEnterRoundaboutOnto(road);
      }
      return road.isEmpty
          ? l.journeyRoundaboutExit(n)
          : l.journeyRoundaboutExitOnto(n, road);
    }

    switch (modifier) {
      case 'left':
        return road.isEmpty
            ? l.journeyTurnLeft
            : l.journeyTurnLeftOnto(road);
      case 'right':
        return road.isEmpty
            ? l.journeyTurnRight
            : l.journeyTurnRightOnto(road);
      case 'slight left':
        return road.isEmpty
            ? l.journeySlightLeft
            : l.journeySlightLeftOnto(road);
      case 'slight right':
        return road.isEmpty
            ? l.journeySlightRight
            : l.journeySlightRightOnto(road);
      case 'sharp left':
        return road.isEmpty
            ? l.journeySharpLeft
            : l.journeySharpLeftOnto(road);
      case 'sharp right':
        return road.isEmpty
            ? l.journeySharpRight
            : l.journeySharpRightOnto(road);
      case 'uturn':
        return road.isEmpty ? l.journeyUturn : l.journeyUturnOnto(road);
      default:
        return road.isEmpty
            ? l.journeyContinueStraight
            : l.journeyContinueStraightOn(road);
    }
  }
}

/// Where the fundi is along the route.
class RouteProgress {
  final double offRouteM;
  final double remainingM;
  final List<LatLng> ahead; // part of the line still to drive
  final RouteStep? next;
  final int nextIndex;
  final double toNextM;
  final String currentRoad;

  const RouteProgress({
    required this.offRouteM,
    required this.remainingM,
    required this.ahead,
    required this.next,
    required this.nextIndex,
    required this.toNextM,
    required this.currentRoad,
  });
}

class RouteResult {
  final List<LatLng> points;
  final double distanceM;
  final double durationS;
  final List<RouteStep> steps;
  late final List<double> _along; // metres from the start to each point

  RouteResult(this.points, this.distanceM, this.durationS, this.steps) {
    var total = 0.0;
    _along = [0];
    for (var i = 1; i < points.length; i++) {
      total += metersBetween(points[i - 1], points[i]);
      _along.add(total);
    }
  }

  RouteProgress progress(LatLng p) {
    var best = double.infinity;
    var index = 0;
    var snapped = points.first;
    var done = 0.0;

    // Nearest point on the line (flat-earth maths is fine at street scale).
    final k = math.cos(p.latitude * math.pi / 180);
    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i];
      final b = points[i + 1];
      final dx = (b.longitude - a.longitude) * k;
      final dy = b.latitude - a.latitude;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0
          ? 0.0
          : ((((p.longitude - a.longitude) * k) * dx +
          (p.latitude - a.latitude) * dy) /
          len2)
          .clamp(0.0, 1.0)
          .toDouble();
      final q = LatLng(
        a.latitude + dy * t,
        a.longitude + (b.longitude - a.longitude) * t,
      );
      final d = metersBetween(p, q);
      if (d < best) {
        best = d;
        index = i;
        snapped = q;
        done = _along[i] + (_along[i + 1] - _along[i]) * t;
      }
    }

    final total = _along.last;
    // OSRM step lengths and our line length differ slightly: rescale.
    final scale = distanceM > 0 ? total / distanceM : 1.0;

    RouteStep? next;
    var nextIndex = -1;
    var toNext = 0.0;
    var road = '';
    var stepStart = 0.0;
    for (var i = 0; i < steps.length; i++) {
      final at = stepStart * scale;
      if (at > done + 8) {
        next = steps[i];
        nextIndex = i;
        toNext = at - done;
        break;
      }
      road = steps[i].road;
      stepStart += steps[i].distanceM;
    }

    return RouteProgress(
      offRouteM: best,
      remainingM: math.max(0, total - done),
      ahead: [snapped, ...points.sublist(index + 1)],
      next: next,
      nextIndex: nextIndex,
      toNextM: toNext,
      currentRoad: road,
    );
  }
}

/// Road route from OpenStreetMap data (OSRM).
/// NOTE: router.project-osrm.org is a free demo server. For real users run
/// your own OSRM instance (or a paid router) and change [_base].
class JourneyRouteService {
  static const String _base = 'https://router.project-osrm.org';

  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 8),
    headers: {'User-Agent': 'com.ogonegroup.nearbyfundi'},
  ));

  /// [bearing] is the travel direction, so a new route starts the way the
  /// fundi is already driving instead of the opposite way.
  static Future<RouteResult?> fetch(LatLng from, LatLng to,
      {double? bearing}) async {
    if (bearing != null) {
      final r = await _request(from, to, bearing);
      if (r != null) return r;
    }
    return _request(from, to, null); // no bearing, or nothing matched it
  }

  static Future<RouteResult?> _request(
      LatLng from, LatLng to, double? bearing) async {
    try {
      final url = '$_base/route/v1/driving/'
          '${from.longitude},${from.latitude};${to.longitude},${to.latitude}';
      final res = await _dio.get(url, queryParameters: {
        'overview': 'full',
        'geometries': 'geojson',
        'steps': 'true',
        if (bearing != null) 'bearings': '${bearing.round() % 360},60;',
      });

      final routes = (res.data is Map) ? res.data['routes'] : null;
      if (routes is! List || routes.isEmpty) return null;

      final r = routes.first as Map;

      LatLng point(dynamic c) =>
          LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble());

      final coords = (r['geometry']?['coordinates'] as List?) ?? const [];
      final points = <LatLng>[for (final c in coords) point(c)];
      if (points.length < 2) return null;

      final steps = <RouteStep>[
        for (final leg in (r['legs'] as List? ?? const []))
          for (final s in (leg['steps'] as List? ?? const []))
            RouteStep(
              type: s['maneuver']?['type']?.toString() ?? '',
              modifier: s['maneuver']?['modifier']?.toString() ?? '',
              exit: (s['maneuver']?['exit'] as num?)?.toInt(),
              road: s['name']?.toString() ?? '',
              at: point(s['maneuver']['location']),
              distanceM: (s['distance'] as num?)?.toDouble() ?? 0,
            ),
      ];

      return RouteResult(
        points,
        (r['distance'] as num).toDouble(),
        (r['duration'] as num).toDouble(),
        steps,
      );
    } catch (e) {
      debugPrint('Journey route error: $e');
      return null;
    }
  }
}