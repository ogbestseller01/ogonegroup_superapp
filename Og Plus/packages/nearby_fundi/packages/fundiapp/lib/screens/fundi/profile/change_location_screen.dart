// lib/screens/fundi/profile/change_location_screen.dart
//
// Fundi asks to change location: pick it, give a reason in the
// confirmation modal, then wait for admin approval.

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../config/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/location_change_provider.dart';
import '../../../services/osm_service.dart';
import '../../../widgets/osm_attribution.dart';
import 'pick_map_location_screen.dart';

const int _kReasonMin = 10;
const int _kReasonMax = 1000;

/// Creates its own provider, so main.dart needs no change.
class ChangeLocationScreen extends StatelessWidget {
  const ChangeLocationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => LocationChangeProvider(),
      child: const _ChangeLocationView(),
    );
  }
}

class _ChangeLocationView extends StatefulWidget {
  const _ChangeLocationView();

  @override
  State<_ChangeLocationView> createState() => _ChangeLocationViewState();
}

class _ChangeLocationViewState extends State<_ChangeLocationView> {
  final TextEditingController _areaC = TextEditingController();
  final FocusNode _areaFocus = FocusNode();

  double? _lat;
  double? _lng;
  String _draftReason = '';
  bool _started = false;

  /// True while the reason modal is open, to stop a double tap.
  bool _confirming = false;

  // Place search (runs on submit only, never while typing)
  int _searchId = 0; // only the latest search may show results
  bool _searching = false;
  List<OsmPlace> _suggestions = [];

  LocationChangeProvider get _provider =>
      context.read<LocationChangeProvider>();

  @override
  void initState() {
    super.initState();
    // Provider and locale are safe to use after the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _load();
      if (mounted) setState(() => _started = true);
    });
  }

  @override
  void dispose() {
    _areaC.dispose();
    _areaFocus.dispose();
    super.dispose();
  }

  String get _lang => Localizations.localeOf(context).languageCode;

  Future<void> _load() async {
    if (!mounted) return;
    final ok = await _provider.load(_lang);
    if (!mounted || ok || _provider.options == null) return;
    _snack(AppLocalizations.of(context)!.locLoadFailed, AppTheme.error);
  }

  // ───────────── SEARCH ─────────────

  Future<void> _searchPlaces() async {
    final q = _areaC.text.trim();
    if (q.length < 2 || _searching) return;

    final id = ++_searchId;
    final language = _lang;
    _areaFocus.unfocus();
    setState(() {
      _suggestions = [];
      _searching = true;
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
      _searching = false;
    });

    if (failed || results.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      _snack(
        failed ? l10n.mapSearchFailed : l10n.mapNoResults,
        failed ? AppTheme.error : AppTheme.warning,
      );
    }
  }

  void _selectSuggestion(OsmPlace place) {
    _searchId++;
    _areaFocus.unfocus();
    setState(() {
      _areaC.text = place.title;
      _lat = place.point.latitude;
      _lng = place.point.longitude;
      _suggestions = [];
      _searching = false;
    });
  }

  // ───────────── MAP PICKER ─────────────

  Future<void> _pickOnMap() async {
    final current = _provider.options?.current;
    final lat = _lat ?? current?.latitude;
    final lng = _lng ?? current?.longitude;

    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => PickMapLocationScreen(
          initialCenter:
          (lat != null && lng != null) ? LatLng(lat, lng) : null,
        ),
      ),
    );

    if (result == null || !mounted) return;
    final l10n = AppLocalizations.of(context)!;
    // The map returns this placeholder when it found no place name.
    if (result['name'] == l10n.selectedLocation) {
      _snack(l10n.locNoPlaceName, AppTheme.error);
      return;
    }
    _searchId++;
    setState(() {
      _areaC.text = result['name'] as String? ?? '';
      _lat = result['lat'] as double?;
      _lng = result['lng'] as double?;
      _suggestions = [];
      _searching = false;
    });
  }

  // ───────────── SUBMIT ─────────────

  Future<void> _reviewAndSubmit() async {
    final options = _provider.options;
    final area = _areaC.text.trim();
    if (_confirming || options == null || area.isEmpty) return;
    if (_provider.hasPending || _provider.submitting) return;
    FocusScope.of(context).unfocus();

    // Read the strings here, under this screen's localizations, and hand
    // them to the dialog. The dialog must not look them up itself.
    final l10n = AppLocalizations.of(context)!;

    _confirming = true;
    final reason = await showDialog<String>(
      context: context,
      useRootNavigator: false,
      barrierDismissible: false,
      builder: (_) => _ReasonDialog(
        l10n: l10n,
        currentArea: options.current.area,
        newArea: area,
        initialReason: _draftReason,
        onChanged: (v) => _draftReason = v,
      ),
    );
    _confirming = false;

    if (reason == null || !mounted) return;

    final result = await _provider.submit(
      area: area,
      latitude: _lat,
      longitude: _lng,
      reason: reason,
      locale: _lang,
    );
    if (!mounted) return;

    if (result.success) {
      setState(() {
        _draftReason = '';
        _areaC.clear();
        _lat = null;
        _lng = null;
        _suggestions = [];
      });
      _snack(l10n.locSubmitted, AppTheme.success);
    } else {
      _snack(result.serverMessage ?? l10n.locSubmitFailed, AppTheme.error);
    }
  }

  void _snack(String message, Color color) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // ───────────── UI ─────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<LocationChangeProvider>();

    return PopScope(
      canPop: !provider.submitting,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.white),
          title: Text(l10n.locTitle),
          actions: [
            IconButton(
              tooltip: l10n.refresh,
              icon: const Icon(Icons.refresh_rounded),
              onPressed:
              provider.loading || provider.submitting ? null : _load,
            ),
          ],
        ),
        body: SafeArea(child: _body(l10n, provider)),
      ),
    );
  }

  Widget _body(AppLocalizations l10n, LocationChangeProvider provider) {
    final options = provider.options;
    if (options == null && (!_started || provider.loading)) {
      return const Center(child: CircularProgressIndicator());
    }

    if (options == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 48),
              const SizedBox(height: 12),
              Text(l10n.locLoadFailed, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _load, child: Text(l10n.svcRetry)),
            ],
          ),
        ),
      );
    }

    final latest = options.latest;
    final busy = provider.submitting;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.location_on_rounded),
              title: Text(l10n.locCurrent),
              subtitle: Text(
                options.current.area.isEmpty ? '-' : options.current.area,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (latest != null && latest.isPending)
            _Banner(
              color: AppTheme.warning,
              icon: Icons.hourglass_top_rounded,
              title: l10n.locPendingTitle,
              lines: [
                l10n.locPendingBody,
                '${l10n.locNew}: ${latest.newArea}',
                '${l10n.locYourReason}: ${latest.reason}',
              ],
            ),
          if (latest != null && latest.isRejected)
            _Banner(
              color: AppTheme.error,
              icon: Icons.cancel_outlined,
              title: l10n.locRejectedTitle,
              lines: [
                '${l10n.locNew}: ${latest.newArea}',
                if ((latest.rejectionReason ?? '').isNotEmpty)
                  '${l10n.locRejectionReason}: ${latest.rejectionReason}',
                l10n.locBlockedNote,
              ],
            ),
          if (!provider.hasPending) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _areaC,
              focusNode: _areaFocus,
              enabled: !busy,
              maxLength: 255,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _searchPlaces(),
              // Typing drops old coordinates and old results.
              onChanged: (_) {
                _searchId++;
                setState(() {
                  _lat = null;
                  _lng = null;
                  _suggestions = [];
                  _searching = false;
                });
              },
              decoration: InputDecoration(
                labelText: l10n.locNew,
                hintText: l10n.typeAreaOrPickOnMap,
                border: const OutlineInputBorder(),
                suffixIcon: _searching
                    ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
                    : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_areaC.text.trim().length >= 2)
                      IconButton(
                        tooltip: l10n.searchAreaHint,
                        icon: const Icon(Icons.search),
                        onPressed: busy ? null : _searchPlaces,
                      ),
                    IconButton(
                      tooltip: l10n.pickOnMap,
                      icon: const Icon(Icons.map_outlined),
                      onPressed: busy ? null : _pickOnMap,
                    ),
                  ],
                ),
              ),
            ),
            if (_suggestions.isNotEmpty) ...[
              Card(
                margin: const EdgeInsets.only(top: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < _suggestions.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.location_on_outlined),
                        title: Text(
                          _suggestions[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                          const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          _suggestions[i].full,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _selectSuggestion(_suggestions[i]),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 4),
              const OsmAttribution(),
            ],
            if (_lat != null && _lng != null)
              Text(
                l10n.locationSetOnMap,
                style: TextStyle(color: AppTheme.success),
              ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: busy || _searching || _areaC.text.trim().isEmpty
                  ? null
                  : _reviewAndSubmit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
              ),
              child: busy
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
                  : Text(l10n.locReview),
            ),
          ],
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final List<String> lines;

  const _Banner({
    required this.color,
    required this.icon,
    required this.title,
    required this.lines,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(line),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── CONFIRMATION MODAL WITH REQUIRED REASON ───────────────
class _ReasonDialog extends StatefulWidget {
  final AppLocalizations l10n;
  final String currentArea;
  final String newArea;
  final String initialReason;
  final ValueChanged<String> onChanged;

  const _ReasonDialog({
    required this.l10n,
    required this.currentArea,
    required this.newArea,
    required this.initialReason,
    required this.onChanged,
  });

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  late final TextEditingController _controller =
  TextEditingController(text: widget.initialReason);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _valid => _controller.text.trim().length >= _kReasonMin;

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;

    return AlertDialog(
      title: Text(l10n.locConfirmTitle),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.locConfirmBody),
              const SizedBox(height: 12),
              Text(
                '${l10n.locCurrent}: '
                    '${widget.currentArea.isEmpty ? '-' : widget.currentArea}',
              ),
              const SizedBox(height: 4),
              Text(
                '${l10n.locNew}: ${widget.newArea}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                minLines: 3,
                maxLines: 5,
                maxLength: _kReasonMax,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (v) {
                  widget.onChanged(v);
                  setState(() {});
                },
                decoration: InputDecoration(
                  labelText: l10n.locReasonLabel,
                  hintText: l10n.locReasonHint,
                  helperText: l10n.locReasonMin,
                  helperMaxLines: 2,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.svcCancel),
        ),
        ElevatedButton(
          onPressed: _valid
              ? () => Navigator.pop(context, _controller.text.trim())
              : null,
          child: Text(l10n.locSubmit),
        ),
      ],
    );
  }
}