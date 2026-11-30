// lib/utils/booking_prefill.dart
//
// Carries the SEARCH context (service + location) from the Nearby search to
// the technician profile and the booking dialog, without changing any route
// arguments.
//
// • NearbyScreen calls [commitSearch] after every successful search.
// • Every place that opens a profile calls [reapplyLastSearch] first, so the
//   profile / dialog always see the search that produced the results.
// • TechnicianDetailScreen reads it into its OWN temporary selection, and
//   only overrides the service here while the booking dialog is open.
// • RequestDialog reads it.
// • AuthProvider clears it when the session ends.

/// What one successful search looked like.
class SearchContext {
  final int? serviceId;
  final String? serviceName;
  final String? serviceQuery;
  final double? lat;
  final double? lng;
  final String? placeName;

  const SearchContext({
    this.serviceId,
    this.serviceName,
    this.serviceQuery,
    this.lat,
    this.lng,
    this.placeName,
  });

  bool get hasLocation => lat != null && lng != null;
}

/// Immutable copy of the service part of [BookingPrefill].
class ServicePrefillSnapshot {
  final int? id;
  final String? name;
  final String? query;
  final int _generation;

  const ServicePrefillSnapshot._(
      this.id, this.name, this.query, this._generation);
}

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

  /// The last successful search. Source of truth for re-applying.
  static SearchContext? _lastSearch;
  static SearchContext? get lastSearch => _lastSearch;

  /// Bumps on every [clear], so an old snapshot can never bring back data
  /// after logout, account switch or "clear search".
  static int _generation = 0;

  static bool get hasLocation => lat != null && lng != null;

  // ── Search context ────────────────────────────────────────────

  /// Remember a successful search and publish it.
  static void commitSearch(SearchContext ctx) {
    _lastSearch = ctx;
    _apply(ctx);
  }

  /// Publish the last search again. Call right before opening a profile.
  static void reapplyLastSearch() {
    final ctx = _lastSearch;
    if (ctx != null) _apply(ctx);
  }

  static void _apply(SearchContext ctx) {
    setService(
      id: ctx.serviceId,
      name: ctx.serviceName,
      query: ctx.serviceQuery,
    );
    if (ctx.hasLocation) {
      setLocation(
        lat: ctx.lat!,
        lng: ctx.lng!,
        placeName: ctx.placeName ?? '',
      );
    } else {
      clearLocation();
    }
  }

  // ── Service ───────────────────────────────────────────────────

  static void setService({int? id, String? name, String? query}) {
    serviceId = id;
    serviceName = name;
    serviceQuery = query;
  }

  static ServicePrefillSnapshot snapshotService() => ServicePrefillSnapshot._(
      serviceId, serviceName, serviceQuery, _generation);

  /// Restores [snapshot] unless [clear] ran after it was taken.
  static void restoreService(ServicePrefillSnapshot snapshot) {
    if (snapshot._generation != _generation) return;
    setService(id: snapshot.id, name: snapshot.name, query: snapshot.query);
  }

  // ── Location ──────────────────────────────────────────────────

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

  /// Logout, account switch, "clear search".
  static void clear() {
    _generation++;
    _lastSearch = null;
    setService();
    clearLocation();
  }
}