import 'dart:math';
import 'package:geolocator/geolocator.dart';
import 'package:presensi_face/core/services/supabase_service.dart';
import 'package:presensi_face/shared/models/work_location_model.dart';

/// Service for GPS location and geofence checking.
class LocationService {
  /// Check & request location permissions, then get current position.
  Future<Position> getCurrentPosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Layanan lokasi tidak aktif. Silakan aktifkan GPS.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Izin lokasi ditolak.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Izin lokasi ditolak secara permanen. '
        'Silakan buka pengaturan untuk mengaktifkan.',
      );
    }

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  /// Get current location as a JSON-compatible map.
  Future<Map<String, double>> getCurrentLocationMap() async {
    final pos = await getCurrentPosition();
    return {'lat': pos.latitude, 'lng': pos.longitude};
  }

  /// Fetch all active work locations from Supabase.
  Future<List<WorkLocationModel>> getWorkLocations() async {
    final response = await SupabaseService.from('work_locations')
        .select()
        .eq('is_active', true);
    return (response as List)
        .map((json) => WorkLocationModel.fromJson(json))
        .toList();
  }

  /// Check if the given coordinates are within any active work location.
  ///
  /// Returns a [GeofenceResult] with the match status and nearest location info.
  /// FIX #5: Also checks for mock/spoofed GPS.
  Future<GeofenceResult> checkGeofence(double lat, double lng, {bool isMocked = false}) async {
    // FIX #5: Reject mock locations immediately
    if (isMocked) {
      return GeofenceResult(
        isWithin: false,
        nearestLocationName: null,
        distanceMeters: 0,
        isMocked: true,
      );
    }

    final locations = await getWorkLocations();

    if (locations.isEmpty) {
      // If no work locations configured, allow attendance (no restrictions)
      return GeofenceResult(
        isWithin: true,
        nearestLocationName: null,
        distanceMeters: 0,
      );
    }

    String? nearestName;
    double nearestDistance = double.infinity;

    for (final loc in locations) {
      final distance = _haversineDistance(lat, lng, loc.latitude, loc.longitude);
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestName = loc.name;
      }
      if (distance <= loc.radiusMeters) {
        return GeofenceResult(
          isWithin: true,
          nearestLocationName: loc.name,
          distanceMeters: distance,
        );
      }
    }

    return GeofenceResult(
      isWithin: false,
      nearestLocationName: nearestName,
      distanceMeters: nearestDistance,
    );
  }

  /// Convenience method: check geofence using current GPS position.
  /// FIX #5: Includes mock location detection via Position.isMocked.
  Future<GeofenceResult> checkCurrentGeofence() async {
    final pos = await getCurrentPosition();
    return checkGeofence(pos.latitude, pos.longitude, isMocked: pos.isMocked);
  }

  /// Haversine formula to calculate distance between two coordinates in meters.
  double _haversineDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadius = 6371000.0; // meters
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  double _toRadians(double degrees) => degrees * pi / 180;
}

/// Result of a geofence check.
class GeofenceResult {
  final bool isWithin;
  final String? nearestLocationName;
  final double distanceMeters;
  final bool isMocked; // FIX #5: Flag for mock/spoofed location

  GeofenceResult({
    required this.isWithin,
    this.nearestLocationName,
    required this.distanceMeters,
    this.isMocked = false,
  });
}
