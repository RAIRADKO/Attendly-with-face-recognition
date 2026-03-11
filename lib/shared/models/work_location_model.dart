/// Model representing a work location for geofence checking.
class WorkLocationModel {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final int radiusMeters;
  final String? department;
  final bool isActive;
  final DateTime? createdAt;

  WorkLocationModel({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.radiusMeters = 100,
    this.department,
    this.isActive = true,
    this.createdAt,
  });

  factory WorkLocationModel.fromJson(Map<String, dynamic> json) {
    return WorkLocationModel(
      id: json['id'] as String,
      name: json['name'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      radiusMeters: json['radius_meters'] as int? ?? 100,
      department: json['department'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'radius_meters': radiusMeters,
      'department': department,
      'is_active': isActive,
    };
  }
}
