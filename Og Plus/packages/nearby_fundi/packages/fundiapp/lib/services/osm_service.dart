// lib/services/osm_service.dart
//
// One place for OpenStreetMap calls. Public server rules: no search-as-you-type,
// at most 1 request per second, identify the app, cache results.

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class OsmPlace {
  final String title;
  final String full;
  final LatLng point;

  const OsmPlace({required this.title, required this.full, required this.point});
}

class OsmService {
  static const String tileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String packageName = 'com.ogonegroup.fundapp';

  static const Map<String, String> _headers = {
    'User-Agent': 'NearbyFundi/1.0 (com.ogonegroup.fundapp)',
  };
  static const Duration _gap = Duration(milliseconds: 1100);
  static const int _maxCache = 100;

  static final Map<String, dynamic> _cache = {};
  static Future<void> _queue = Future<void>.value();
  static DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  /// Waits for this request's turn (this device only).
  static Future<void> _turn() {
    final next = _queue.then((_) async {
      final wait = _gap - DateTime.now().difference(_last);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      _last = DateTime.now();
    });
    _queue = next;
    return next;
  }

  /// Throws on a network or server error.
  static Future<dynamic> _getJson(Uri url) async {
    final key = url.toString();
    if (_cache.containsKey(key)) return _cache[key];

    await _turn();
    final res = await http
        .get(url, headers: _headers)
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      throw http.ClientException('HTTP ${res.statusCode}', url);
    }

    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (_cache.length >= _maxCache) _cache.remove(_cache.keys.first);
    _cache[key] = data;
    return data;
  }

  /// Search places in Tanzania. Call only when the user presses search.
  static Future<List<OsmPlace>> search(
      String query, {
        String language = 'en',
      }) async {
    final q = query.trim();
    final data = await _getJson(
      Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': q,
        'format': 'json',
        'addressdetails': '1',
        'limit': '6',
        'countrycodes': 'tz',
        'accept-language': language,
      }),
    );

    final places = <OsmPlace>[];
    if (data is! List) return places;

    for (final item in data) {
      if (item is! Map) continue;
      final lat = double.tryParse('${item['lat']}');
      final lng = double.tryParse('${item['lon']}');
      if (lat == null || lng == null) continue;

      final full = item['display_name']?.toString() ?? q;
      places.add(OsmPlace(
        title: _shortName(item['address'], full),
        full: full,
        point: LatLng(lat, lng),
      ));
    }
    return places;
  }

  /// Short place name for a point, or null.
  /// Coordinates are rounded to 4 decimals (about 11 m) so nearby taps
  /// share one cache entry and make fewer requests.
  static Future<String?> reverse(LatLng point, {String language = 'en'}) async {
    final data = await _getJson(
      Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': point.latitude.toStringAsFixed(4),
        'lon': point.longitude.toStringAsFixed(4),
        'format': 'json',
        'addressdetails': '1',
        'zoom': '16',
        'accept-language': language,
      }),
    );

    if (data is! Map || data['display_name'] == null) return null;
    final name = _shortName(data['address'], data['display_name'].toString());
    return name.isEmpty ? null : name;
  }

  static String _shortName(dynamic address, String full) {
    if (address is Map) {
      const keys = [
        'suburb',
        'neighbourhood',
        'residential',
        'quarter',
        'city_district',
        'village',
        'town',
        'city',
        'county',
      ];
      for (final key in keys) {
        final value = address[key]?.toString().trim() ?? '';
        if (value.isEmpty) continue;
        final city =
        (address['city'] ?? address['town'] ?? address['state'])?.toString();
        return (city != null && city.isNotEmpty && city != value)
            ? '$value, $city'
            : value;
      }
    }
    return full.split(',').take(2).join(',').trim();
  }
}