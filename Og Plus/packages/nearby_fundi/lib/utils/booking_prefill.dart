// lib/utils/booking_prefill.dart
//
// Carries the search context (selected service + search location) from the
// Nearby search screen to the booking dialog, without changing any route
// arguments. NearbyScreen writes to it, RequestDialog reads it, and
// AuthProvider clears it when the session ends.

class BookingPrefill {
  BookingPrefill._();

  /// Selected service id (chip) and its name.
  static int? serviceId;
  static String? serviceName;

  /// Raw text typed in the "filter by service" box (e.g. "AC repair").
  static String? serviceQuery;

  static double? lat;
  static double? lng;
  static String? placeName;

  static bool get hasLocation => lat != null && lng != null;

  static void setService({int? id, String? name, String? query}) {
    serviceId = id;
    serviceName = name;
    serviceQuery = query;
  }

  static void setLocation({
    required double lat,
    required double lng,
    required String placeName,
  }) {
    BookingPrefill.lat = lat;
    BookingPrefill.lng = lng;
    BookingPrefill.placeName = placeName;
  }

  static void clearLocation() {
    lat = null;
    lng = null;
    placeName = null;
  }

  static void clear() {
    setService();
    clearLocation();
  }
}
