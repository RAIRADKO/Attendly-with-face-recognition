/// Model representing an attendance record from the `attendances` table.
class AttendanceModel {
  final String id;
  final String userId;
  final DateTime date;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String? checkInPhotoUrl;
  final String? checkOutPhotoUrl;
  final Map<String, dynamic>? checkInLocation;
  final Map<String, dynamic>? checkOutLocation;
  final String status; // 'present' | 'late' | 'absent'
  final String? notes;
  final DateTime? createdAt;

  AttendanceModel({
    required this.id,
    required this.userId,
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    this.checkInPhotoUrl,
    this.checkOutPhotoUrl,
    this.checkInLocation,
    this.checkOutLocation,
    this.status = 'present',
    this.notes,
    this.createdAt,
  });

  bool get hasCheckedIn => checkInTime != null;
  bool get hasCheckedOut => checkOutTime != null;
  bool get isComplete => hasCheckedIn && hasCheckedOut;

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    return AttendanceModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      date: DateTime.parse(json['date'] as String),
      checkInTime: json['check_in_time'] != null
          ? DateTime.parse(json['check_in_time'] as String)
          : null,
      checkOutTime: json['check_out_time'] != null
          ? DateTime.parse(json['check_out_time'] as String)
          : null,
      checkInPhotoUrl: json['check_in_photo_url'] as String?,
      checkOutPhotoUrl: json['check_out_photo_url'] as String?,
      checkInLocation: json['check_in_location'] as Map<String, dynamic>?,
      checkOutLocation: json['check_out_location'] as Map<String, dynamic>?,
      status: json['status'] as String? ?? 'present',
      notes: json['notes'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJsonCheckIn() {
    return {
      'user_id': userId,
      'date': date.toIso8601String().split('T')[0],
      'check_in_time': checkInTime?.toIso8601String(),
      'check_in_photo_url': checkInPhotoUrl,
      'check_in_location': checkInLocation,
      'status': status,
    };
  }

  Map<String, dynamic> toJsonCheckOut() {
    return {
      'check_out_time': checkOutTime?.toIso8601String(),
      'check_out_photo_url': checkOutPhotoUrl,
      'check_out_location': checkOutLocation,
    };
  }
}
