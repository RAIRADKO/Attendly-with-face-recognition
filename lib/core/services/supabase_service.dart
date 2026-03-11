import 'package:supabase_flutter/supabase_flutter.dart';

/// Singleton access to the Supabase client and common helpers.
class SupabaseService {
  SupabaseService._();

  /// The global Supabase client instance.
  static SupabaseClient get client => Supabase.instance.client;

  /// Shortcut for auth operations.
  static GoTrueClient get auth => client.auth;

  /// Shortcut for the current session.
  static Session? get currentSession => auth.currentSession;

  /// Current authenticated user.
  static User? get currentUser => auth.currentUser;

  /// Shortcut for database queries.
  static SupabaseQueryBuilder from(String table) => client.from(table);

  /// Shortcut for storage operations.
  static SupabaseStorageClient get storage => client.storage;

  /// Shortcut for RPC (Remote Procedure Call / server-side functions).
  static Future<dynamic> rpc(String fn, {Map<String, dynamic>? params}) =>
      client.rpc(fn, params: params);

  /// Upload a file to a storage bucket and return a signed URL.
  ///
  /// FIX #8: Menggunakan signed URL (bukan public URL) untuk private bucket.
  /// Juga memvalidasi ukuran file.
  static Future<String> uploadFile({
    required String bucket,
    required String path,
    required List<int> fileBytes,
    String contentType = 'image/jpeg',
    int maxSizeBytes = 5 * 1024 * 1024, // 5MB default
  }) async {
    // Validasi ukuran file
    if (fileBytes.length > maxSizeBytes) {
      throw Exception(
        'Ukuran file terlalu besar (${(fileBytes.length / 1024 / 1024).toStringAsFixed(1)} MB). '
        'Maksimal ${(maxSizeBytes / 1024 / 1024).toStringAsFixed(0)} MB.',
      );
    }

    // Validasi tipe file (header bytes JPEG: FF D8 FF)
    if (fileBytes.length >= 3 &&
        !(fileBytes[0] == 0xFF && fileBytes[1] == 0xD8 && fileBytes[2] == 0xFF)) {
      throw Exception('Format file tidak valid. Hanya file JPEG yang diizinkan.');
    }

    await storage.from(bucket).uploadBinary(
          path,
          fileBytes as dynamic,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );

    // Gunakan signed URL (60 menit) untuk private bucket
    final signedUrl = await storage.from(bucket).createSignedUrl(path, 3600);
    return signedUrl;
  }
}
