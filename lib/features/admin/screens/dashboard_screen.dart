import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:presensi_face/core/constants/app_theme.dart';
import 'package:presensi_face/features/admin/providers/admin_provider.dart';

/// Admin dashboard with attendance summary, quick actions, and navigation.
class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(dailyAttendanceSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Admin'),
        actions: [
          IconButton(
            icon: const Icon(Icons.home, color: AppTheme.accentCyan),
            onPressed: () => context.go('/home'),
            tooltip: 'Kembali ke Beranda',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Summary cards
          summaryAsync.when(
            data: (summary) => _buildSummaryGrid(summary),
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(color: AppTheme.accentCyan),
              ),
            ),
            error: (e, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Error: $e',
                    style: const TextStyle(color: AppTheme.error)),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Quick Actions
          const Text(
            'Menu',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),

          _buildMenuItem(
            context,
            icon: Icons.people,
            title: 'Kelola Karyawan',
            subtitle: 'Tambah, edit, dan hapus data karyawan',
            onTap: () => context.push('/admin/employees'),
          ),
          _buildMenuItem(
            context,
            icon: Icons.assessment,
            title: 'Laporan Presensi',
            subtitle: 'Lihat rekap dan export CSV',
            onTap: () => context.push('/admin/reports'),
          ),
          _buildMenuItem(
            context,
            icon: Icons.location_on,
            title: 'Lokasi Kerja',
            subtitle: 'Kelola geofence area kerja',
            onTap: () => context.push('/admin/locations'),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryGrid(Map<String, int> summary) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: [
        _buildStatCard(
          'Total Karyawan',
          '${summary['total'] ?? 0}',
          Icons.groups,
          AppTheme.accentCyan,
        ),
        _buildStatCard(
          'Hadir',
          '${summary['present'] ?? 0}',
          Icons.check_circle,
          AppTheme.success,
        ),
        _buildStatCard(
          'Terlambat',
          '${summary['late'] ?? 0}',
          Icons.schedule,
          AppTheme.late_,
        ),
        _buildStatCard(
          'Absen',
          '${summary['absent'] ?? 0}',
          Icons.cancel,
          AppTheme.error,
        ),
      ],
    );
  }

  Widget _buildStatCard(
      String label, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color, size: 24),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.accentCyan.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppTheme.accentCyan),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
        trailing: const Icon(
          Icons.chevron_right,
          color: AppTheme.textSecondary,
        ),
        onTap: onTap,
      ),
    );
  }
}
