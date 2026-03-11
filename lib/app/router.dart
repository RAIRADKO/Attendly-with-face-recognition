import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:presensi_face/core/services/supabase_service.dart';
import 'package:presensi_face/features/admin/screens/dashboard_screen.dart';
import 'package:presensi_face/features/admin/screens/employee_list_screen.dart';
import 'package:presensi_face/features/admin/screens/report_screen.dart';
import 'package:presensi_face/features/admin/screens/work_location_screen.dart';
import 'package:presensi_face/features/attendance/screens/attendance_history_screen.dart';
import 'package:presensi_face/features/attendance/screens/attendance_screen.dart';
import 'package:presensi_face/features/attendance/screens/camera_preview_screen.dart';
import 'package:presensi_face/features/auth/screens/login_screen.dart';
import 'package:presensi_face/features/face_enrollment/screens/face_enrollment_screen.dart';

/// Cached user role (loaded after login).
/// FIX #3: Digunakan untuk mencegah akses admin route oleh non-admin.
final userRoleProvider = FutureProvider<String>((ref) async {
  final user = SupabaseService.currentUser;
  if (user == null) return 'employee';

  final response = await SupabaseService.from('profiles')
      .select('role')
      .eq('id', user.id)
      .single();
  return response['role'] as String? ?? 'employee';
});

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/login',
    redirect: (context, state) {
      final isLoggedIn = SupabaseService.currentUser != null;
      final isLoginRoute = state.matchedLocation == '/login';

      // Redirect unauthenticated users to login
      if (!isLoggedIn && !isLoginRoute) return '/login';
      if (isLoggedIn && isLoginRoute) return '/home';

      // FIX #3: Block non-admin access to admin routes (client-side guard)
      // Server-side RLS policies are the real protection — this is defense-in-depth
      if (isLoggedIn && state.matchedLocation.startsWith('/admin')) {
        final roleAsync = ref.read(userRoleProvider);
        final role = roleAsync.valueOrNull;
        if (role != null && role != 'admin') {
          return '/home';
        }
      }

      return null;
    },
    routes: [
      // Auth
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),

      // Employee routes
      GoRoute(
        path: '/home',
        builder: (context, state) => const AttendanceScreen(),
      ),
      GoRoute(
        path: '/camera/:mode',
        builder: (context, state) {
          final mode = state.pathParameters['mode'] ?? 'check_in';
          return CameraPreviewScreen(mode: mode);
        },
      ),
      GoRoute(
        path: '/history',
        builder: (context, state) => const AttendanceHistoryScreen(),
      ),

      // Admin routes (protected by redirect above + RLS)
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: '/admin/employees',
        builder: (context, state) => const EmployeeListScreen(),
      ),
      GoRoute(
        path: '/admin/reports',
        builder: (context, state) => const ReportScreen(),
      ),
      GoRoute(
        path: '/admin/locations',
        builder: (context, state) => const WorkLocationScreen(),
      ),
      GoRoute(
        path: '/admin/enroll/:userId',
        builder: (context, state) {
          final userId = state.pathParameters['userId']!;
          return FaceEnrollmentScreen(userId: userId);
        },
      ),
    ],
  );
});
