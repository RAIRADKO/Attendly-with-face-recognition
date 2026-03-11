import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:presensi_face/core/constants/app_theme.dart';
import 'package:presensi_face/features/attendance/models/attendance_model.dart';

/// Card widget displaying a single attendance record with status badge.
class AttendanceCard extends StatelessWidget {
  final AttendanceModel attendance;
  final VoidCallback? onTap;

  const AttendanceCard({
    super.key,
    required this.attendance,
    this.onTap,
  });

  Color get _statusColor {
    switch (attendance.status) {
      case 'late':
        return AppTheme.late_;
      case 'absent':
        return AppTheme.error;
      case 'present':
      default:
        return AppTheme.success;
    }
  }

  String get _statusLabel {
    switch (attendance.status) {
      case 'late':
        return 'Terlambat';
      case 'absent':
        return 'Absen';
      case 'present':
      default:
        return 'Hadir';
    }
  }

  IconData get _statusIcon {
    switch (attendance.status) {
      case 'late':
        return Icons.schedule;
      case 'absent':
        return Icons.cancel_outlined;
      case 'present':
      default:
        return Icons.check_circle_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('EEEE, dd MMM yyyy', 'id').format(attendance.date);
    final checkIn = attendance.checkInTime != null
        ? DateFormat('HH:mm').format(attendance.checkInTime!)
        : '--:--';
    final checkOut = attendance.checkOutTime != null
        ? DateFormat('HH:mm').format(attendance.checkOutTime!)
        : '--:--';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Date + Status badge row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      dateStr,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  _buildStatusBadge(),
                ],
              ),
              const SizedBox(height: 14),

              // Check-in / Check-out row
              Row(
                children: [
                  _buildTimeBlock(
                    icon: Icons.login_rounded,
                    label: 'Masuk',
                    time: checkIn,
                    color: AppTheme.accentCyan,
                  ),
                  const SizedBox(width: 24),
                  _buildTimeBlock(
                    icon: Icons.logout_rounded,
                    label: 'Pulang',
                    time: checkOut,
                    color: AppTheme.accentCyanLight,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _statusColor.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _statusColor.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_statusIcon, size: 14, color: _statusColor),
          const SizedBox(width: 4),
          Text(
            _statusLabel,
            style: TextStyle(
              color: _statusColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeBlock({
    required IconData icon,
    required String label,
    required String time,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
            Text(
              time,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
