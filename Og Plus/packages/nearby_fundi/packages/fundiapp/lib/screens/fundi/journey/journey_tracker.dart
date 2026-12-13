// lib/screens/fundi/journey/journey_tracker.dart
//
// Keeps sending the fundi position while a journey is active, even when the
// journey screen is closed. It stops on arrival, cancel or session end.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../services/api_service.dart';
import 'journey_service.dart';

class JourneyTracker {
  JourneyTracker._();
  static final JourneyTracker instance = JourneyTracker._();

  static const Duration _sendEvery = Duration(seconds: 4);

  final ApiService _api = ApiService();
  final _positions = StreamController<Position>.broadcast();
  final _updates = StreamController<JourneyData>.broadcast();

  Stream<Position> get positions => _positions.stream;
  Stream<JourneyData> get updates => _updates.stream;

  int? _jobId;
  StreamSubscription<Position>? _sub;
  Timer? _timer;
  Position? _pending; // newest position not yet accepted by the server
  bool _sending = false;

  bool isTracking(int jobId) => _jobId == jobId && _sub != null;

  Future<void> start(int jobId, LocationSettings settings) async {
    if (isTracking(jobId)) return;
    await stop();
    _jobId = jobId;

    _sub = Geolocator.getPositionStream(locationSettings: settings).listen(
          (p) {
        _pending = p;
        _positions.add(p);
      },
      onError: (e) => debugPrint('Position stream error: $e'),
    );

    // A timer (not the GPS event) sends, so the last point still reaches the
    // server when the fundi stops moving at the customer's door.
    _timer = Timer.periodic(_sendEvery, (_) => _flush());
  }

  Future<void> _flush() async {
    final p = _pending;
    final id = _jobId;
    if (p == null || id == null || _sending) return;

    _sending = true;
    _pending = null;
    try {
      final res = await _api.sendJourneyLocation(
        id,
        latitude: p.latitude,
        longitude: p.longitude,
      );
      if (id != _jobId) return;

      if (res.success && res.data is Map) {
        final data =
        JourneyData.fromJson(Map<String, dynamic>.from(res.data as Map));
        _updates.add(data);
        if (data.journey?.isActive != true) await stop();
      } else if (const [401, 403, 404, 422].contains(res.statusCode)) {
        await stop();
      } else {
        _pending ??= p; // network problem: retry
      }
    } catch (e) {
      debugPrint('Send location error: $e');
      _pending ??= p;
    } finally {
      _sending = false;
    }
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    final sub = _sub;
    _sub = null;
    _jobId = null;
    _pending = null;
    await sub?.cancel();
  }
}
