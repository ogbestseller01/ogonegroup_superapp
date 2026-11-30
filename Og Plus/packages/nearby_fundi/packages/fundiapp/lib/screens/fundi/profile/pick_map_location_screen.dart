// lib/screens/fundi/profile/pick_map_location_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/osm_service.dart';
import '../../../widgets/osm_attribution.dart';

class PickMapLocationScreen extends StatefulWidget {
  final LatLng? initialCenter;
  final String? initialPlaceName;

  const PickMapLocationScreen({
    super.key,
    this.initialCenter,
    this.initialPlaceName,
  });

  @override
  State<PickMapLocationScreen> createState() => _PickMapLocationScreenState();
}

class _PickMapLocationScreenState extends State<PickMapLocationScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  LatLng? _selectedPoint;
  String? _placeName;
  bool _isReverseGeocoding = false;
  int _geocodeId = 0; // only the latest tap may set the name

  // Search & suggestion state (history-free)
  int _searchId = 0; // only the latest search may show results
  bool _isSearching = false;
  List<OsmPlace> _suggestions = [];

  static const _defaultCenter = LatLng(-6.7924, 39.2083); // Dar es Salaam
  static const double _minZoom = 4.0;
  static const double _maxZoom = 18.0;

  @override
  void initState() {
    super.initState();
    _selectedPoint = widget.initialCenter ?? _defaultCenter;
    _placeName = widget.initialPlaceName;
    if (_selectedPoint != null && (_placeName == null || _placeName!.isEmpty)) {
      _reverseGeocode(_selectedPoint!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// Typing only clears old results. Search runs on submit.
  void _onSearchChanged(String query) {
    _searchId++;
    setState(() {
      _suggestions = [];
      _isSearching = false;
    });
  }

  Future<void> _searchPlaces(String query) async {
    final q = query.trim();
    if (q.length < 2) return;

    final id = ++_searchId;
    final language = Localizations.localeOf(context).languageCode;
    _searchFocusNode.unfocus();
    setState(() {
      _suggestions = [];
      _isSearching = true;
    });

    var results = <OsmPlace>[];
    var failed = false;
    try {
      results = await OsmService.search(q, language: language);
    } catch (e) {
      debugPrint('Place search error: $e');
      failed = true;
    }

    if (!mounted || id != _searchId) return;
    setState(() {
      _suggestions = results;
      _isSearching = false;
    });

    if (failed || results.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(failed ? l10n.mapSearchFailed : l10n.mapNoResults),
        ),
      );
    }
  }

  void _selectSuggestion(OsmPlace suggestion) {
    _searchId++;
    _searchFocusNode.unfocus();

    _geocodeId++; // ignore any address lookup still running
    setState(() {
      _isReverseGeocoding = false;
      _selectedPoint = suggestion.point;
      _placeName = suggestion.title;
      _suggestions = [];
      _isSearching = false;
      _searchController.text = suggestion.title;
    });

    final currentZoom = _mapController.camera.zoom.clamp(14.0, _maxZoom);
    _mapController.move(suggestion.point, currentZoom);
  }

  void _clearSearch() {
    _searchId++;
    _searchController.clear();
    setState(() {
      _suggestions = [];
      _isSearching = false;
    });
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
    if (_searchFocusNode.hasFocus) {
      _searchFocusNode.unfocus();
    }
    if (_suggestions.isNotEmpty) {
      setState(() => _suggestions = []);
    }
    setState(() => _selectedPoint = point);
    _reverseGeocode(point);
  }

  void _zoomBy(double delta) {
    final camera = _mapController.camera;
    final newZoom = (camera.zoom + delta).clamp(_minZoom, _maxZoom);
    _mapController.move(camera.center, newZoom);
  }

  void _confirm() {
    if (_selectedPoint == null || _isReverseGeocoding) return;

    final l10n = AppLocalizations.of(context)!;
    final name = (_placeName != null && _placeName!.trim().isNotEmpty)
        ? _placeName!
        : l10n.selectedLocation;

    Navigator.pop(context, {
      'lat': _selectedPoint!.latitude,
      'lng': _selectedPoint!.longitude,
      'name': name,
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.pickLocationOnMap),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _selectedPoint != null && !_isReverseGeocoding
                ? _confirm
                : null,
            child: Text(
              l10n.ok,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedPoint ?? _defaultCenter,
              initialZoom: 14,
              minZoom: _minZoom,
              maxZoom: _maxZoom,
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
                      child: const Icon(
                        Icons.location_pin,
                        color: Colors.red,
                        size: 50,
                      ),
                    ),
                  ],
                ),
            ],
          ),

          // Search bar + suggestion list overlay
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(14),
                  color: theme.colorScheme.surface,
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    textInputAction: TextInputAction.search,
                    onChanged: _onSearchChanged,
                    onSubmitted: _searchPlaces,
                    decoration: InputDecoration(
                      hintText: l10n.searchAreaHint,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _isSearching
                          ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        ),
                      )
                          : _searchController.text.isNotEmpty
                          ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: l10n.searchAreaHint,
                            icon: const Icon(Icons.arrow_forward_rounded),
                            onPressed: () =>
                                _searchPlaces(_searchController.text),
                          ),
                          IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: _clearSearch,
                          ),
                        ],
                      )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: theme.colorScheme.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                if (_suggestions.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Material(
                    elevation: 8,
                    borderRadius: BorderRadius.circular(14),
                    color: theme.colorScheme.surface,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        itemCount: _suggestions.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = _suggestions[index];
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.location_on_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              item.full,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => _selectSuggestion(item),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Zoom controls
          Positioned(
            right: 16,
            bottom: 140,
            child: Column(
              children: [
                _ZoomButton(
                  icon: Icons.add,
                  tooltip: l10n.zoomIn,
                  onPressed: () => _zoomBy(1),
                ),
                const SizedBox(height: 10),
                _ZoomButton(
                  icon: Icons.remove,
                  tooltip: l10n.zoomOut,
                  onPressed: () => _zoomBy(-1),
                ),
              ],
            ),
          ),

          // Bottom info card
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
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.place, color: theme.colorScheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _isReverseGeocoding
                                  ? Text(l10n.gettingAddress)
                                  : Text(
                                _placeName ?? l10n.tapMapToSelectLocation,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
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
                              backgroundColor: theme.colorScheme.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              l10n.useThisLocation,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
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
        icon: Icon(icon, color: theme.colorScheme.primary, size: 22),
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}