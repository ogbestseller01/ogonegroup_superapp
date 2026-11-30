// map_logics/map_location_picker_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:fundiapp_sdk/services/osm_service.dart';
import 'package:fundiapp_sdk/widgets/osm_attribution.dart';

class MapLocationPickerScreen extends StatefulWidget {
  final LatLng? initialCenter;

  const MapLocationPickerScreen({super.key, this.initialCenter});

  @override
  State<MapLocationPickerScreen> createState() =>
      _MapLocationPickerScreenState();
}

class _MapLocationPickerScreenState extends State<MapLocationPickerScreen> {
  final MapController _mapController = MapController();

  // ── SEARCH ADDITIONS (new state only) ───────────────────────
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  List<OsmPlace> _suggestions = const [];
  bool _isSearching = false;
  bool _showSuggestions = false;
  int _searchRequestId = 0;
  int _geocodeId = 0; // only the latest tap may set the name
  // ────────────────────────────────────────────────────────────

  LatLng? _selectedPoint;
  String? _placeName;
  bool _isReverseGeocoding = false;

  // Center of Tanzania (Dodoma area)
  static const _defaultCenter = LatLng(-6.369, 34.888);

  // Slightly padded TZ bounding box (SW corner → NE corner)
  static final LatLngBounds _tanzaniaBounds = LatLngBounds(
    const LatLng(-12.0, 29.0),
    const LatLng(-0.8, 40.9),
  );

  static const double _minZoom = 5.0;
  static const double _maxZoom = 18.0;

  @override
  void initState() {
    super.initState();
    _selectedPoint = widget.initialCenter ?? _defaultCenter;
    if (widget.initialCenter != null) {
      _reverseGeocode(widget.initialCenter!);
    }
  }

  @override
  void dispose() {
    // ── SEARCH CLEANUP (new) ──
    _searchRequestId++;
    _searchController.dispose();
    _searchFocusNode.dispose();
    // ──────────────────────────
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _reverseGeocode(LatLng point) async {
    final id = ++_geocodeId;
    _isReverseGeocoding = true;
    _placeName = null;
    if (mounted) setState(() {});

    String? name;
    try {
      name = await OsmService.reverse(point);
    } catch (e) {
      debugPrint('Reverse geocode error: $e');
    }

    if (!mounted || id != _geocodeId) return;
    setState(() {
      _placeName = name;
      _isReverseGeocoding = false;
    });
  }

  void _onMapTap(TapPosition tapPosition, LatLng point) {
    // ── SEARCH ADDITIONS ──
    _searchFocusNode.unfocus();
    setState(() {
      _suggestions = const [];
      _showSuggestions = false;
    });
    // ──────────────────────
    setState(() => _selectedPoint = point);
    _reverseGeocode(point);
  }

  void _zoomBy(double delta) {
    final cam = _mapController.camera;
    _mapController.move(cam.center, (cam.zoom + delta).clamp(_minZoom, _maxZoom));
  }

  void _confirm() {
    if (_selectedPoint == null || _isReverseGeocoding) return;
    final name = (_placeName ?? '').trim().isNotEmpty
        ? _placeName!
        : 'Selected location';
    Navigator.pop(context, {
      'lat': _selectedPoint!.latitude,
      'lng': _selectedPoint!.longitude,
      'name': name,
    });
  }

  // ── SEARCH HANDLERS ─────────────────────────────────────────
  /// Typing only clears old results. Search runs on submit.
  void _onSearchChanged(String query) {
    _searchRequestId++;
    setState(() {
      _suggestions = const [];
      _isSearching = false;
      _showSuggestions = false;
    });
  }

  Future<void> _searchPlaces(String query) async {
    final q = query.trim();
    if (q.length < 2) return;

    final requestId = ++_searchRequestId;
    _searchFocusNode.unfocus();
    setState(() => _isSearching = true);

    var places = <OsmPlace>[];
    var failed = false;
    try {
      places = await OsmService.search(q);
    } catch (e) {
      debugPrint('searchPlaces error: $e');
      failed = true;
    }

    if (!mounted || requestId != _searchRequestId) return;
    setState(() {
      _suggestions = places;
      _showSuggestions = true;
      _isSearching = false;
    });

    if (failed || places.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(failed
              ? 'Search failed. Please try again.'
              : 'No place found.'),
        ),
      );
    }
  }

  void _selectSuggestion(OsmPlace place) {
    _searchRequestId++;
    _geocodeId++; // ignore any address lookup still running

    _searchController.text = place.title;
    _searchFocusNode.unfocus();

    setState(() {
      _selectedPoint = place.point;
      _placeName = place.title;
      _suggestions = const [];
      _showSuggestions = false;
      _isSearching = false;
      _isReverseGeocoding = false;
    });

    _mapController.move(place.point, 14);
  }
  // ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Pick location on map'),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _selectedPoint != null && !_isReverseGeocoding
                ? _confirm
                : null,
            child: const Text('OK',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedPoint ?? _defaultCenter,
              initialZoom: widget.initialCenter != null ? 14 : 6,
              minZoom: _minZoom,
              maxZoom: _maxZoom,
              // Remove this line if your flutter_map version complains.
              cameraConstraint: CameraConstraint.contain(bounds: _tanzaniaBounds),
              onTap: _onMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: OsmService.tileUrl,
                userAgentPackageName: OsmService.packageName,
              ),
              if (_selectedPoint != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _selectedPoint!,
                      width: 50,
                      height: 50,
                      child: const Icon(Icons.location_pin,
                          color: Colors.red, size: 50),
                    ),
                  ],
                ),
            ],
          ),

          // ── SEARCH OVERLAY (new) ─────────────────────────────
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: _buildSearchOverlay(theme),
          ),
          // ────────────────────────────────────────────────────

          Positioned(
            right: 16,
            bottom: 140,
            child: Column(
              children: [
                _ZoomButton(
                    icon: Icons.add,
                    tooltip: 'Zoom in',
                    onPressed: () => _zoomBy(1)),
                const SizedBox(height: 10),
                _ZoomButton(
                    icon: Icons.remove,
                    tooltip: 'Zoom out',
                    onPressed: () => _zoomBy(-1)),
              ],
            ),
          ),

          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const OsmAttribution(),
                Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.place, color: theme.primaryColor),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _isReverseGeocoding
                                  ? const Text('Getting address…')
                                  : Text(
                                _placeName ??
                                    'Tap on the map to select a location',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _selectedPoint != null && !_isReverseGeocoding
                                ? _confirm
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('Use this location',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── SEARCH UI BUILDERS (new) ────────────────────────────────
  Widget _buildSearchOverlay(ThemeData theme) {
    return Column(
      children: [
        Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(12),
          color: theme.cardColor,
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            onChanged: _onSearchChanged,
            onSubmitted: _searchPlaces,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search a place in Tanzania…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isNotEmpty
                  ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Search',
                    icon: const Icon(Icons.arrow_forward_rounded),
                    onPressed: () => _searchPlaces(_searchController.text),
                  ),
                  IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchController.clear();
                      _onSearchChanged('');
                    },
                  ),
                ],
              )
                  : null,
              border: InputBorder.none,
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
        if (_isSearching)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (_showSuggestions && _suggestions.isNotEmpty)
          _buildSuggestionList(theme),
      ],
    );
  }

  Widget _buildSuggestionList(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: theme.cardColor,
        elevation: 6,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: ListView.separated(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            itemCount: _suggestions.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final p = _suggestions[index];
              return ListTile(
                dense: true,
                leading: const Icon(Icons.location_on_rounded, size: 20),
                title: Text(
                  p.full,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
                onTap: () => _selectSuggestion(p),
              );
            },
          ),
        ),
      ),
    );
  }
// ────────────────────────────────────────────────────────────
}

class _ZoomButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _ZoomButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 4,
      child: IconButton(
        icon: Icon(icon, color: theme.primaryColor, size: 22),
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}