import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:presensi_face/core/services/face_recognition_service.dart';
import 'package:presensi_face/core/services/supabase_service.dart';
import 'package:presensi_face/core/utils/image_utils.dart';

/// State for the face enrollment process.
class EnrollmentState {
  final List<XFile> capturedPhotos;
  final List<List<double>> embeddings;
  final bool isProcessing;
  final bool isComplete;
  final String? error;

  EnrollmentState({
    this.capturedPhotos = const [],
    this.embeddings = const [],
    this.isProcessing = false,
    this.isComplete = false,
    this.error,
  });

  int get photoCount => capturedPhotos.length;
  bool get hasEnoughPhotos => photoCount >= 5;
}

/// Notifier for managing face enrollment.
class EnrollmentNotifier extends StateNotifier<EnrollmentState> {
  final FaceRecognitionService _faceService = FaceRecognitionService();
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true,
      performanceMode: FaceDetectorMode.accurate,
    ),
  );

  EnrollmentNotifier() : super(EnrollmentState());

  Future<void> initialize() async {
    await _faceService.loadModel();
  }

  /// Add a captured photo and extract its embedding.
  Future<bool> addPhoto(XFile photo) async {
    state = EnrollmentState(
      capturedPhotos: state.capturedPhotos,
      embeddings: state.embeddings,
      isProcessing: true,
    );

    try {
      final bytes = await File(photo.path).readAsBytes();
      final image = img.decodeImage(bytes);
      if (image == null) throw Exception('Cannot decode image');

      // Detect face using ML Kit
      final inputImage = InputImage.fromFilePath(photo.path);
      final faces = await _faceDetector.processImage(inputImage);

      if (faces.isEmpty) {
        state = EnrollmentState(
          capturedPhotos: state.capturedPhotos,
          embeddings: state.embeddings,
          error: 'Wajah tidak terdeteksi. Coba lagi.',
        );
        return false;
      }

      // Crop and get embedding
      final face = faces.first;
      final cropped = ImageUtils.cropFace(image, face.boundingBox);
      final embedding = _faceService.getEmbedding(cropped);

      state = EnrollmentState(
        capturedPhotos: [...state.capturedPhotos, photo],
        embeddings: [...state.embeddings, embedding],
      );
      return true;
    } catch (e) {
      state = EnrollmentState(
        capturedPhotos: state.capturedPhotos,
        embeddings: state.embeddings,
        error: 'Gagal memproses foto: $e',
      );
      return false;
    }
  }

  /// Process all photos and save the averaged embedding to Supabase.
  Future<void> saveEnrollment(String userId) async {
    if (!state.hasEnoughPhotos) {
      state = EnrollmentState(
        capturedPhotos: state.capturedPhotos,
        embeddings: state.embeddings,
        error: 'Minimal 5 foto diperlukan',
      );
      return;
    }

    state = EnrollmentState(
      capturedPhotos: state.capturedPhotos,
      embeddings: state.embeddings,
      isProcessing: true,
    );

    try {
      // Average embeddings
      final averaged =
          FaceRecognitionService.averageEmbeddings(state.embeddings);

      // Upload photos to storage
      for (int i = 0; i < state.capturedPhotos.length; i++) {
        final photoBytes =
            await File(state.capturedPhotos[i].path).readAsBytes();
        await SupabaseService.uploadFile(
          bucket: 'face-photos',
          path: '$userId/enrollment_$i.jpg',
          fileBytes: photoBytes,
        );
      }

      // Save embedding to profile
      await SupabaseService.from('profiles')
          .update({'face_embedding': averaged}).eq('id', userId);

      state = EnrollmentState(
        capturedPhotos: state.capturedPhotos,
        embeddings: state.embeddings,
        isComplete: true,
      );
    } catch (e) {
      state = EnrollmentState(
        capturedPhotos: state.capturedPhotos,
        embeddings: state.embeddings,
        error: 'Gagal menyimpan: $e',
      );
    }
  }

  void reset() {
    state = EnrollmentState();
  }

  @override
  void dispose() {
    _faceDetector.close();
    _faceService.dispose();
    super.dispose();
  }
}

final enrollmentProvider =
    StateNotifierProvider<EnrollmentNotifier, EnrollmentState>((ref) {
  return EnrollmentNotifier();
});
