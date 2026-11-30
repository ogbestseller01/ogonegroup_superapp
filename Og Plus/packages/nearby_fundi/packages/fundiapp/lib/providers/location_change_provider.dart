// lib/providers/location_change_provider.dart

import 'package:flutter/foundation.dart';

import '../models/location_change.dart';
import '../services/api_service.dart';

class SubmitResult {
  final bool success;

  /// Server message for a refused request (409 / 422), otherwise null.
  final String? serverMessage;

  const SubmitResult(this.success, [this.serverMessage]);
}

class LocationChangeProvider extends ChangeNotifier {
  LocationChangeProvider({ApiService? api}) : _api = api ?? ApiService();

  final ApiService _api;

  LocationChangeOptions? _options;
  bool _loading = false;
  bool _submitting = false;
  bool _disposed = false;

  LocationChangeOptions? get options => _options;
  bool get loading => _loading;
  bool get submitting => _submitting;
  bool get hasPending => _options?.latest?.isPending ?? false;

  /// Returns false if loading failed. Old data is kept.
  Future<bool> load(String locale) async {
    if (_loading) return true;
    _loading = true;
    _notify();

    var ok = false;
    try {
      final res = await _api.getLocationChangeOptions(locale: locale);
      if (res.success && res.data is Map) {
        _options = LocationChangeOptions.fromJson(
          Map<String, dynamic>.from(res.data as Map),
        );
        ok = true;
      }
    } catch (e) {
      debugPrint('Load location failed: $e');
    }

    _loading = false;
    _notify();
    return ok;
  }

  Future<SubmitResult> submit({
    required String area,
    double? latitude,
    double? longitude,
    required String reason,
    required String locale,
  }) async {
    if (_submitting) return const SubmitResult(false);
    _submitting = true;
    _notify();

    try {
      final res = await _api.submitLocationChange(
        area: area,
        latitude: latitude,
        longitude: longitude,
        reason: reason,
        locale: locale,
      );

      // No status code = timeout: the request may have been saved.
      if (res.success || res.statusCode == 409 || res.statusCode == null) {
        await load(locale);
      }

      if (res.success) return const SubmitResult(true);
      final refused = res.statusCode == 409 || res.statusCode == 422;
      return SubmitResult(false, refused ? res.message : null);
    } catch (e) {
      debugPrint('Submit location failed: $e');
      return const SubmitResult(false);
    } finally {
      _submitting = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
