
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presensi_face/core/services/supabase_service.dart';
import 'package:presensi_face/features/attendance/models/attendance_model.dart';
import 'package:presensi_face/shared/models/profile_model.dart';
import 'package:presensi_face/shared/models/work_location_model.dart';

/// All employees (profiles).
final allEmployeesProvider = FutureProvider<List<ProfileModel>>((ref) async {
  final response = await SupabaseService.from('profiles')
      .select()
      .order('full_name', ascending: true);
  return (response as List).map((j) => ProfileModel.fromJson(j)).toList();
});

/// Daily attendance summary stats.
final dailyAttendanceSummaryProvider =
    FutureProvider<Map<String, int>>((ref) async {
  final today = DateTime.now().toIso8601String().split('T')[0];
  final response = await SupabaseService.from('attendances')
      .select()
      .eq('date', today);

  final records =
      (response as List).map((j) => AttendanceModel.fromJson(j)).toList();

  final totalEmployees = (await SupabaseService.from('profiles')
          .select('id')
          .eq('role', 'employee')
          .eq('is_active', true)) as List;

  return {
    'total': totalEmployees.length,
    'present': records.where((r) => r.status == 'present').length,
    'late': records.where((r) => r.status == 'late').length,
    'absent': totalEmployees.length - records.length,
  };
});

/// All work locations.
final workLocationsProvider =
    FutureProvider<List<WorkLocationModel>>((ref) async {
  final response = await SupabaseService.from('work_locations')
      .select()
      .order('name', ascending: true);
  return (response as List)
      .map((j) => WorkLocationModel.fromJson(j))
      .toList();
});

/// CRUD operations for employees.
Future<void> createEmployee({
  required String email,
  required String password,
  required String fullName,
  required String employeeId,
  String? department,
  String role = 'employee',
}) async {
  // Create auth user — in production, use a Supabase Edge Function for this
  // For now, insert directly into profiles (assuming auth user created separately)
  await SupabaseService.from('profiles').insert({
    'full_name': fullName,
    'employee_id': employeeId,
    'role': role,
    'department': department,
    'is_active': true,
  });
}

Future<void> updateEmployee(String id, Map<String, dynamic> data) async {
  await SupabaseService.from('profiles').update(data).eq('id', id);
}

Future<void> deleteEmployee(String id) async {
  await SupabaseService.from('profiles')
      .update({'is_active': false}).eq('id', id);
}

/// CRUD for work locations.
Future<void> createWorkLocation(Map<String, dynamic> data) async {
  await SupabaseService.from('work_locations').insert(data);
}

Future<void> updateWorkLocation(String id, Map<String, dynamic> data) async {
  await SupabaseService.from('work_locations').update(data).eq('id', id);
}

Future<void> deleteWorkLocation(String id) async {
  await SupabaseService.from('work_locations').delete().eq('id', id);
}

/// Attendance report for a date range.
final attendanceReportProvider = FutureProvider.family<
    List<AttendanceModel>,
    ({String startDate, String endDate, String? department})>(
  (ref, params) async {
    var query = SupabaseService.from('attendances')
        .select('*, profiles!inner(full_name, department, employee_id)')
        .gte('date', params.startDate)
        .lte('date', params.endDate);

    final response = await query.order('date', ascending: false);
    return (response as List)
        .map((j) => AttendanceModel.fromJson(j))
        .toList();
  },
);

/// FIX #13: Escape CSV field to prevent injection and handle special characters.
String _escapeCsv(String field) {
  // Remove potential CSV injection characters at start
  if (field.startsWith('=') || field.startsWith('+') ||
      field.startsWith('-') || field.startsWith('@')) {
    field = "'$field";
  }
  // If field contains comma, quote, or newline → wrap in double quotes
  if (field.contains(',') || field.contains('"') || field.contains('\n')) {
    return '"${field.replaceAll('"', '""')}"';
  }
  return field;
}

/// Generate CSV string from attendance records.
String generateAttendanceCsv(
    List<AttendanceModel> records, List<ProfileModel> profiles) {
  final buffer = StringBuffer();
  buffer.writeln('Tanggal,ID Karyawan,Nama,Jam Masuk,Jam Keluar,Status');

  for (final record in records) {
    final profile = profiles.firstWhere(
      (p) => p.id == record.userId,
      orElse: () => ProfileModel(
          id: '', fullName: 'Unknown', employeeId: '-'),
    );

    final date = record.date.toIso8601String().split('T')[0];
    final checkIn = record.checkInTime?.toIso8601String() ?? '-';
    final checkOut = record.checkOutTime?.toIso8601String() ?? '-';

    buffer.writeln(
        '${_escapeCsv(date)},${_escapeCsv(profile.employeeId)},${_escapeCsv(profile.fullName)},${_escapeCsv(checkIn)},${_escapeCsv(checkOut)},${_escapeCsv(record.status)}');
  }

  return buffer.toString();
}
