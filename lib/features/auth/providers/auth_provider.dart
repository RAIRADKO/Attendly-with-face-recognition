import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:presensi_face/core/services/supabase_service.dart';
import 'package:presensi_face/shared/models/profile_model.dart';

/// Stream of auth state changes.
final authStateProvider = StreamProvider<AuthState>((ref) {
  return SupabaseService.auth.onAuthStateChange;
});

/// Current user profile from the `profiles` table.
final currentProfileProvider = FutureProvider<ProfileModel?>((ref) async {
  final user = SupabaseService.currentUser;
  if (user == null) return null;

  final response =
      await SupabaseService.from('profiles').select().eq('id', user.id).single();

  return ProfileModel.fromJson(response);
});

/// Login with email and password.
final loginProvider =
    FutureProvider.family<void, ({String email, String password})>(
  (ref, credentials) async {
    await SupabaseService.auth.signInWithPassword(
      email: credentials.email,
      password: credentials.password,
    );
    // Invalidate profile so it refreshes after login
    ref.invalidate(currentProfileProvider);
  },
);

/// Sign out the current user.
Future<void> signOut(WidgetRef ref) async {
  await SupabaseService.auth.signOut();
  ref.invalidate(currentProfileProvider);
}
