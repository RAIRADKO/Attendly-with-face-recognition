import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:presensi_face/core/constants/app_theme.dart';
import 'package:presensi_face/features/admin/providers/admin_provider.dart';
import 'package:presensi_face/features/attendance/models/attendance_model.dart';

/// Admin report screen with date range picker, attendance table, and CSV export.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key});

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  DateTimeRange _dateRange = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 30)),
    end: DateTime.now(),
  );

  @override
  Widget build(BuildContext context) {
    final startStr = _dateRange.start.toIso8601String().split('T')[0];
    final endStr = _dateRange.end.toIso8601String().split('T')[0];

    final reportAsync = ref.watch(
      attendanceReportProvider(
        (startDate: startStr, endDate: endStr, department: null),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Presensi'),
      ),
      body: Column(
        children: [
          // Date range picker
          Padding(
            padding: const EdgeInsets.all(16),
            child: InkWell(
              onTap: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2024),
                  lastDate: DateTime.now(),
                  initialDateRange: _dateRange,
                  builder: (context, child) {
                    return Theme(
                      data: AppTheme.darkTheme.copyWith(
                        colorScheme: const ColorScheme.dark(
                          primary: AppTheme.accentCyan,
                          surface: AppTheme.cardDark,
                        ),
                      ),
                      child: child!,
                    );
                  },
                );
                if (picked != null) setState(() => _dateRange = picked);
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.cardDark,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.primaryLight),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.date_range, color: AppTheme.accentCyan),
                    const SizedBox(width: 12),
                    Text(
                      '${DateFormat('dd MMM yyyy').format(_dateRange.start)} — ${DateFormat('dd MMM yyyy').format(_dateRange.end)}',
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.edit, color: AppTheme.textSecondary, size: 18),
                  ],
                ),
              ),
            ),
          ),

          // Summary
          reportAsync.when(
            data: (records) {
              final present =
                  records.where((r) => r.status == 'present').length;
              final late = records.where((r) => r.status == 'late').length;

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _buildMiniStat('Total', '${records.length}', AppTheme.accentCyan),
                    const SizedBox(width: 8),
                    _buildMiniStat('Hadir', '$present', AppTheme.success),
                    const SizedBox(width: 8),
                    _buildMiniStat('Terlambat', '$late', AppTheme.late_),
                  ],
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 12),

          // Records list
          Expanded(
            child: reportAsync.when(
              data: (records) {
                if (records.isEmpty) {
                  return const Center(
                    child: Text(
                      'Tidak ada data untuk rentang waktu ini',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 80),
                  itemCount: records.length,
                  itemBuilder: (context, index) {
                    return _buildReportItem(records[index]);
                  },
                );
              },
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppTheme.accentCyan),
              ),
              error: (e, _) => Center(
                child: Text('Error: $e',
                    style: const TextStyle(color: AppTheme.error)),
              ),
            ),
          ),
        ],
      ),

      // Export FAB
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final records = ref
              .read(attendanceReportProvider(
                (startDate: startStr, endDate: endStr, department: null),
              ))
              .valueOrNull;
          final profiles = ref.read(allEmployeesProvider).valueOrNull;

          if (records != null && profiles != null) {
            final csv = generateAttendanceCsv(records, profiles);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('📄 CSV berhasil dibuat! (Implementasi download tergantung platform)'),
                backgroundColor: AppTheme.success,
              ),
            );
          }
        },
        icon: const Icon(Icons.download),
        label: const Text('Export CSV'),
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: color.withOpacity(0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportItem(AttendanceModel record) {
    Color statusColor;
    switch (record.status) {
      case 'late':
        statusColor = AppTheme.late_;
        break;
      case 'absent':
        statusColor = AppTheme.error;
        break;
      default:
        statusColor = AppTheme.success;
    }

    final date = DateFormat('dd/MM/yyyy').format(record.date);
    final checkIn = record.checkInTime != null
        ? DateFormat('HH:mm').format(record.checkInTime!)
        : '--:--';
    final checkOut = record.checkOutTime != null
        ? DateFormat('HH:mm').format(record.checkOutTime!)
        : '--:--';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: ListTile(
        dense: true,
        leading: Container(
          width: 4,
          height: 40,
          decoration: BoxDecoration(
            color: statusColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        title: Text(
          date,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: AppTheme.textPrimary,
          ),
        ),
        subtitle: Text(
          'Masuk: $checkIn  •  Keluar: $checkOut',
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            record.status.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: statusColor,
            ),
          ),
        ),
      ),
    );
  }
}
