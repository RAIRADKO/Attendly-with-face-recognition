import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presensi_face/core/services/supabase_service.dart';
import 'package:presensi_face/features/attendance/models/attendance_model.dart';

/// Today's attendance record for the current user.
final todayAttendanceProvider = FutureProvider<AttendanceModel?>((ref) async {
  final user = SupabaseService.currentUser;
  if (user == null) return null;

  final today = DateTime.now().toIso8601String().split('T')[0];

  final response = await SupabaseService.from('attendances')
      .select()
      .eq('user_id', user.id)
      .eq('date', today)
      .maybeSingle();

  if (response == null) return null;
  return AttendanceModel.fromJson(response);
});

/// Monthly attendance history for the current user.
final attendanceHistoryProvider =
    FutureProvider.family<List<AttendanceModel>, ({int year, int month})>(
  (ref, params) async {
    final user = SupabaseService.currentUser;
    if (user == null) return [];

    final startDate = DateTime(params.year, params.month, 1);
    final endDate = DateTime(params.year, params.month + 1, 0);

    final response = await SupabaseService.from('attendances')
        .select()
        .eq('user_id', user.id)
        .gte('date', startDate.toIso8601String().split('T')[0])
        .lte('date', endDate.toIso8601String().split('T')[0])
        .order('date', ascending: false);

    return (response as List)
        .map((json) => AttendanceModel.fromJson(json))
        .toList();
  },
);

/// Perform check-in: create attendance record.
Future<void> performCheckIn({
  required String photoUrl,
  required Map<String, double> location,
  required String status,
}) async {
  final user = SupabaseService.currentUser;
  if (user == null) throw Exception('User not authenticated');

  final now = DateTime.now();
  final today = now.toIso8601String().split('T')[0];

  await SupabaseService.from('attendances').insert({
    'user_id': user.id,
    'date': today,
    'check_in_time': now.toIso8601String(),
    'check_in_photo_url': photoUrl,
    'check_in_location': location,
    'status': status,
  });
}

/// Perform check-out: update existing attendance record.
Future<void> performCheckOut({
  required String attendanceId,
  required String photoUrl,
  required Map<String, double> location,
}) async {
  final now = DateTime.now();

  await SupabaseService.from('attendances').update({
    'check_out_time': now.toIso8601String(),
    'check_out_photo_url': photoUrl,
    'check_out_location': location,
  }).eq('id', attendanceId);
}

/// Fetch work schedule for a department.
final workScheduleProvider =
    FutureProvider.family<Map<String, dynamic>?, String>(
  (ref, department) async {
    final response = await SupabaseService.from('work_schedules')
        .select()
        .eq('department', department)
        .maybeSingle();
    return response;
  },
);

/// Determine attendance status based on check-in time and late threshold.
String determineStatus(DateTime checkInTime, String? lateThreshold) {
  if (lateThreshold == null) return 'present';

  final parts = lateThreshold.split(':');
  final threshold = DateTime(
    checkInTime.year,
    checkInTime.month,
    checkInTime.day,
    int.parse(parts[0]),
    int.parse(parts[1]),
  );

  return checkInTime.isAfter(threshold) ? 'late' : 'present';
}
