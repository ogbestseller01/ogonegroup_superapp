// lib/utils/technician_groups.dart
//
// Fundis that share one map position (common when many registered with the
// same area, so the geocoder gave them identical coordinates) are drawn as ONE
// marker with a count badge instead of piling up invisibly.

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../models/technician.dart';

class TechnicianGroup {
  final LatLng point;

  /// Members in the order given (best ranked first).
  final List<Technician> members;

  const TechnicianGroup(this.point, this.members);

  Technician get lead => members.first;
  int get count => members.length;
  bool get isSingle => members.length == 1;

  bool contains(int? technicianId) =>
      technicianId != null && members.any((t) => t.id == technicianId);
}

/// [ranked] should be sorted best-first. Technicians without coordinates are
/// skipped. [precision] 4 = about 11 m.
List<TechnicianGroup> groupByLocation(
    Iterable<Technician> ranked, {
      int precision = 4,
    }) {
  final buckets = <String, List<Technician>>{};

  for (final t in ranked) {
    final lat = t.latitude;
    final lng = t.longitude;
    if (lat == null || lng == null) continue;
    final key =
        '${lat.toStringAsFixed(precision)},${lng.toStringAsFixed(precision)}';
    buckets.putIfAbsent(key, () => <Technician>[]).add(t);
  }

  return [
    for (final members in buckets.values)
      TechnicianGroup(
        LatLng(members.first.latitude!, members.first.longitude!),
        members,
      ),
  ];
}

/// Id of the lead of the group that holds [technicianId] (null if none).
int? leadIdFor(Iterable<TechnicianGroup> groups, int? technicianId) {
  if (technicianId == null) return null;
  for (final g in groups) {
    if (g.contains(technicianId)) return g.lead.id;
  }
  return null;
}

/// Red count badge shown on a grouped marker.
class CountBadge extends StatelessWidget {
  final int count;

  const CountBadge({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    final wide = count > 9;
    return Container(
      constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFE53935),
        shape: wide ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: wide ? BorderRadius.circular(12) : null,
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          height: 1.1,
        ),
      ),
    );
  }
}

/// Puts a [CountBadge] on the top-right corner of [child] when count > 1.
Widget withCountBadge(Widget child, int count) {
  if (count <= 1) return child;
  return Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      Positioned(top: -6, right: -8, child: CountBadge(count: count)),
    ],
  );
}