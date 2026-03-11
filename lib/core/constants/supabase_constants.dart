/// Supabase configuration constants.
///
/// SECURITY: Gunakan --dart-define saat build untuk production:
/// flutter build apk --dart-define=SUPABASE_URL=xxx --dart-define=SUPABASE_ANON_KEY=xxx
class SupabaseConstants {
  SupabaseConstants._();

  // FIX #1: Gunakan environment variable, fallback ke hardcoded hanya untuk development
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://hdiblrynoaymxvfhvywv.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImhkaWJscnlub2F5bXh2Zmh2eXd2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzMyNDc2MjMsImV4cCI6MjA4ODgyMzYyM30.oOAM8VZGoyBxU97fWr2h_URA3aOmujoNZTXnfWh9dKQ',
  );

  // Storage bucket names
  static const String facePhotosBucket = 'face-photos';
  static const String attendancePhotosBucket = 'attendance-photos';

  // FIX #9: Face recognition threshold (dinaikkan dari 0.75 ke 0.82)
  static const double faceMatchThreshold = 0.82;

  // FIX #7: Login rate limiting
  static const int maxLoginAttempts = 5;
  static const int loginLockoutSeconds = 60;
}
