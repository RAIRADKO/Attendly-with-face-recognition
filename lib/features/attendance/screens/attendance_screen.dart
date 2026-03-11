import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:presensi_face/core/constants/app_theme.dart';
import 'package:presensi_face/core/services/location_service.dart';
import 'package:presensi_face/features/attendance/providers/attendance_provider.dart';
import 'package:presensi_face/features/auth/providers/auth_provider.dart';

/// Main employee home screen with attendance status and geofence check.
class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  int _currentNavIndex = 0;
  final LocationService _locationService = LocationService();
  GeofenceResult? _geofenceResult;
  bool _checkingLocation = true;

  @override
  void initState() {
    super.initState();
    _checkGeofence();
  }

  Future<void> _checkGeofence() async {
    setState(() => _checkingLocation = true);
    try {
      final result = await _locationService.checkCurrentGeofence();
      if (mounted) setState(() => _geofenceResult = result);
    } catch (e) {
      if (mounted) {
        setState(() {
          _geofenceResult = GeofenceResult(
            isWithin: false,
            nearestLocationName: null,
            distanceMeters: 0,
          );
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error lokasi: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _checkingLocation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _buildBody(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentNavIndex,
        onTap: (index) {
          if (index == 1) {
            context.push('/history');
          } else if (index == 2) {
            _showProfileSheet();
          } else {
            setState(() => _currentNavIndex = index);
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history_rounded),
            label: 'Riwayat',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final profileAsync = ref.watch(currentProfileProvider);
    final todayAsync = ref.watch(todayAttendanceProvider);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppTheme.primaryDark, Color(0xFF0D2137)],
        ),
      ),
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(todayAttendanceProvider);
            await _checkGeofence();
          },
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Greeting
              profileAsync.when(
                data: (profile) {
                  final isAdmin = profile?.isAdmin ?? false;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Halo, ${profile?.fullName ?? 'User'} 👋',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                DateFormat('EEEE, dd MMMM yyyy', 'id')
                                    .format(DateTime.now()),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          if (isAdmin)
                            IconButton(
                              onPressed: () => context.push('/admin'),
                              icon: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentCyan.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.admin_panel_settings,
                                  color: AppTheme.accentCyan,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
                loading: () => const SizedBox(height: 50),
                error: (_, __) => const Text('Error loading profile'),
              ),
              const SizedBox(height: 24),

              // Location Status Card
              _buildLocationCard(),
              const SizedBox(height: 16),

              // Today's Attendance Card
              todayAsync.when(
                data: (attendance) => _buildTodayCard(attendance),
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

              // Check-In / Check-Out Buttons
              todayAsync.when(
                data: (attendance) => _buildActionButtons(attendance),
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationCard() {
    if (_checkingLocation) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppTheme.accentCyan,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Memeriksa lokasi...',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    final isWithin = _geofenceResult?.isWithin ?? false;

    return Card(
      color: isWithin
          ? AppTheme.success.withOpacity(0.1)
          : AppTheme.error.withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isWithin
              ? AppTheme.success.withOpacity(0.3)
              : AppTheme.error.withOpacity(0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (isWithin ? AppTheme.success : AppTheme.error)
                    .withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isWithin ? Icons.location_on : Icons.location_off,
                color: isWithin ? AppTheme.success : AppTheme.error,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isWithin ? 'Di Area Kerja ✅' : 'Di Luar Area Kerja ❌',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: isWithin ? AppTheme.success : AppTheme.error,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (_geofenceResult?.nearestLocationName != null)
                    Text(
                      isWithin
                          ? _geofenceResult!.nearestLocationName!
                          : '${_geofenceResult!.nearestLocationName} — ${_geofenceResult!.distanceMeters.round()} m',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh, color: AppTheme.textSecondary),
              onPressed: _checkGeofence,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayCard(dynamic attendance) {
    final hasCheckedIn = attendance?.hasCheckedIn ?? false;
    final hasCheckedOut = attendance?.hasCheckedOut ?? false;
    final checkIn = attendance?.checkInTime != null
        ? DateFormat('HH:mm').format(attendance.checkInTime)
        : '--:--';
    final checkOut = attendance?.checkOutTime != null
        ? DateFormat('HH:mm').format(attendance.checkOutTime)
        : '--:--';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.today, color: AppTheme.accentCyan, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'Presensi Hari Ini',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const Spacer(),
                if (attendance != null) _buildStatusChip(attendance.status),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildTimeColumn(
                    'Masuk',
                    checkIn,
                    Icons.login_rounded,
                    hasCheckedIn ? AppTheme.success : AppTheme.textSecondary,
                  ),
                ),
                Container(
                  height: 50,
                  width: 1,
                  color: AppTheme.primaryLight,
                ),
                Expanded(
                  child: _buildTimeColumn(
                    'Pulang',
                    checkOut,
                    Icons.logout_rounded,
                    hasCheckedOut ? AppTheme.success : AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeColumn(
      String label, String time, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        Text(
          time,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusChip(String status) {
    Color color;
    String label;
    switch (status) {
      case 'late':
        color = AppTheme.late_;
        label = 'Terlambat';
        break;
      case 'absent':
        color = AppTheme.error;
        label = 'Absen';
        break;
      default:
        color = AppTheme.success;
        label = 'Hadir';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildActionButtons(dynamic attendance) {
    final hasCheckedIn = attendance?.hasCheckedIn ?? false;
    final hasCheckedOut = attendance?.hasCheckedOut ?? false;
    final isWithin = _geofenceResult?.isWithin ?? false;
    final canCheckIn = !hasCheckedIn && isWithin && !_checkingLocation;
    final canCheckOut =
        hasCheckedIn && !hasCheckedOut && isWithin && !_checkingLocation;

    return Column(
      children: [
        // Check-In Button
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton.icon(
            onPressed: canCheckIn
                ? () => context.push('/camera/check_in')
                : null,
            icon: const Icon(Icons.login_rounded, size: 22),
            label: Text(
              hasCheckedIn ? 'Sudah Check-In' : 'CHECK IN',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentCyan,
              foregroundColor: AppTheme.primaryDark,
              disabledBackgroundColor: AppTheme.primaryLight.withOpacity(0.3),
              disabledForegroundColor: AppTheme.textSecondary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Check-Out Button
        SizedBox(
          width: double.infinity,
          height: 56,
          child: OutlinedButton.icon(
            onPressed: canCheckOut
                ? () => context.push('/camera/check_out')
                : null,
            icon: const Icon(Icons.logout_rounded, size: 22),
            label: Text(
              hasCheckedOut ? 'Sudah Check-Out' : 'CHECK OUT',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.accentCyanLight,
              disabledForegroundColor: AppTheme.textSecondary.withOpacity(0.5),
              side: BorderSide(
                color: canCheckOut
                    ? AppTheme.accentCyanLight
                    : AppTheme.primaryLight.withOpacity(0.3),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),

        // Info when outside geofence
        if (!isWithin && !_checkingLocation) ...[
          const SizedBox(height: 12),
          Text(
            '⚠️ Anda harus berada di area kerja untuk melakukan presensi',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.warning.withOpacity(0.8),
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  void _showProfileSheet() {
    final profile = ref.read(currentProfileProvider).valueOrNull;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.textSecondary.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            CircleAvatar(
              radius: 40,
              backgroundColor: AppTheme.accentCyan.withOpacity(0.2),
              child: const Icon(
                Icons.person,
                size: 40,
                color: AppTheme.accentCyan,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              profile?.fullName ?? 'User',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              profile?.employeeId ?? '',
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
            ),
            if (profile?.department != null) ...[
              const SizedBox(height: 4),
              Text(
                profile!.department!,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  await signOut(ref as dynamic);
                  if (mounted) context.go('/login');
                },
                icon: const Icon(Icons.logout),
                label: const Text('Keluar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.error,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
