// lib/screens/fundi/journey/customer_place_row.dart
//
// "Customer place: Sinza Road, Sinza, Dar es Salaam" for job and request cards.

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/api_service.dart';

class CustomerPlaceRow extends StatefulWidget {
  final int? jobId;
  final int? requestId;
  final Color ink;
  final Color labelColor;

  const CustomerPlaceRow({
    super.key,
    this.jobId,
    this.requestId,
    required this.ink,
    required this.labelColor,
  }) : assert(jobId != null || requestId != null);

  @override
  State<CustomerPlaceRow> createState() => _CustomerPlaceRowState();
}

class _CustomerPlaceRowState extends State<CustomerPlaceRow> {
  static final Map<String, Future<Map<String, dynamic>?>> _cache = {};

  late Future<Map<String, dynamic>?> _future;

  String get _key =>
      widget.jobId != null ? 'job:${widget.jobId}' : 'req:${widget.requestId}';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(CustomerPlaceRow old) {
    super.didUpdateWidget(old);
    if (old.jobId != widget.jobId || old.requestId != widget.requestId) {
      _future = _load();
    }
  }

  Future<Map<String, dynamic>?> _load() =>
      _cache.putIfAbsent(_key, () => _fetch(_key, widget.jobId, widget.requestId));

  static Future<Map<String, dynamic>?> _fetch(
      String key, int? jobId, int? requestId) async {
    final api = ApiService();
    final res = jobId != null
        ? await api.getJobPlace(jobId)
        : await api.getRequestPlace(requestId!);

    final data = res.success && res.data is Map
        ? Map<String, dynamic>.from(res.data as Map)
        : null;

    if (data == null || data['place'] == null) _cache.remove(key);
    return data;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return FutureBuilder<Map<String, dynamic>?>(
      future: _future,
      builder: (context, snap) {
        String text;
        final d = snap.data;

        if (snap.connectionState != ConnectionState.done) {
          text = l10n.journeyPlaceFinding;
        } else if (d == null) {
          text = '—';
        } else if (d['has_location'] != true) {
          text = l10n.journeyPlaceNotShared;
        } else {
          final lat = (d['lat'] as num).toDouble();
          final lng = (d['lng'] as num).toDouble();
          text = d['place']?.toString() ??
              '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.place_outlined,
                    size: 14, color: widget.labelColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: l10n.journeyPlaceLabel,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: widget.labelColor,
                      ),
                    ),
                    TextSpan(text: text),
                  ]),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: widget.ink),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}