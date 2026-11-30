// lib/models/location_change.dart

double? _toDouble(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

class LocationPoint {
  final String area;
  final double? latitude;
  final double? longitude;

  const LocationPoint({required this.area, this.latitude, this.longitude});

  factory LocationPoint.fromJson(Map<String, dynamic> json) => LocationPoint(
    area: json['area']?.toString() ?? '',
    latitude: _toDouble(json['latitude']),
    longitude: _toDouble(json['longitude']),
  );
}

class LocationChangeRequest {
  final int id;
  final String status; // pending | approved | rejected
  final String newArea;
  final String reason;
  final String? rejectionReason;

  const LocationChangeRequest({
    required this.id,
    required this.status,
    required this.newArea,
    required this.reason,
    this.rejectionReason,
  });

  bool get isPending => status == 'pending';
  bool get isRejected => status == 'rejected';

  factory LocationChangeRequest.fromJson(Map<String, dynamic> json) =>
      LocationChangeRequest(
        id: int.tryParse('${json['id']}') ?? 0,
        status: json['status']?.toString() ?? '',
        newArea: json['new_area']?.toString() ?? '',
        reason: json['reason']?.toString() ?? '',
        rejectionReason: json['rejection_reason']?.toString(),
      );
}

class LocationChangeOptions {
  final LocationPoint current;
  final LocationChangeRequest? latest;

  const LocationChangeOptions({required this.current, this.latest});

  factory LocationChangeOptions.fromJson(Map<String, dynamic> json) {
    final current = json['current'];
    final latest = json['latest_request'];
    return LocationChangeOptions(
      current: LocationPoint.fromJson(
        current is Map ? Map<String, dynamic>.from(current) : {},
      ),
      latest: latest is Map
          ? LocationChangeRequest.fromJson(Map<String, dynamic>.from(latest))
          : null,
    );
  }
}
