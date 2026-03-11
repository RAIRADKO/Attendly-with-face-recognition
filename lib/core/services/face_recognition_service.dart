import 'dart:math';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:presensi_face/core/constants/supabase_constants.dart';

/// Service for face recognition using FaceNet TFLite model.
///
/// - Produces 128-dimensional face embeddings.
/// - Compares embeddings via cosine similarity (threshold ≥ 0.75).
class FaceRecognitionService {
  Interpreter? _interpreter;
  bool _isLoaded = false;

  bool get isModelLoaded => _isLoaded;

  /// Load the FaceNet model from assets.
  Future<void> loadModel() async {
    if (_isLoaded) return;
    try {
      _interpreter = await Interpreter.fromAsset('models/facenet.tflite');
      _isLoaded = true;
    } catch (e) {
      throw Exception('Failed to load FaceNet model: $e');
    }
  }

  /// Generate a 128-dimensional embedding from a face image.
  ///
  /// [faceImage] should be a cropped, aligned face image.
  List<double> getEmbedding(img.Image faceImage) {
    if (!_isLoaded || _interpreter == null) {
      throw Exception('Model not loaded. Call loadModel() first.');
    }

    // Resize to 160x160 (FaceNet input size)
    final resized = img.copyResize(faceImage, width: 160, height: 160);

    // Normalize pixel values to [-1, 1]
    final input = Float32List(1 * 160 * 160 * 3);
    int pixelIndex = 0;
    for (int y = 0; y < 160; y++) {
      for (int x = 0; x < 160; x++) {
        final pixel = resized.getPixel(x, y);
        input[pixelIndex++] = (pixel.r.toDouble() - 127.5) / 127.5;
        input[pixelIndex++] = (pixel.g.toDouble() - 127.5) / 127.5;
        input[pixelIndex++] = (pixel.b.toDouble() - 127.5) / 127.5;
      }
    }

    // Reshape to [1, 160, 160, 3]
    final inputTensor = input.reshape([1, 160, 160, 3]);
    final output = List.filled(1 * 128, 0.0).reshape([1, 128]);

    _interpreter!.run(inputTensor, output);

    return List<double>.from(output[0]);
  }

  /// Compute cosine similarity between two embedding vectors.
  static double cosineSimilarity(List<double> a, List<double> b) {
    if (a.length != b.length) {
      throw ArgumentError('Vectors must have the same length');
    }

    double dotProduct = 0;
    double normA = 0;
    double normB = 0;

    for (int i = 0; i < a.length; i++) {
      dotProduct += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }

    if (normA == 0 || normB == 0) return 0;
    return dotProduct / (sqrt(normA) * sqrt(normB));
  }

  /// Average multiple embeddings into one (for enrollment with multiple photos).
  static List<double> averageEmbeddings(List<List<double>> embeddings) {
    if (embeddings.isEmpty) return [];
    final length = embeddings[0].length;
    final averaged = List<double>.filled(length, 0);

    for (final emb in embeddings) {
      for (int i = 0; i < length; i++) {
        averaged[i] += emb[i];
      }
    }

    for (int i = 0; i < length; i++) {
      averaged[i] /= embeddings.length;
    }

    return averaged;
  }

  /// Find the best match from a map of {userId: embedding}.
  ///
  /// Returns the matched userId or null if no match above threshold.
  static double matchThreshold = SupabaseConstants.faceMatchThreshold;

  String? findMatch(
    List<double> queryEmbedding,
    Map<String, List<double>> storedEmbeddings,
  ) {
    String? bestMatchId;
    double bestSimilarity = 0;

    for (final entry in storedEmbeddings.entries) {
      final similarity = cosineSimilarity(queryEmbedding, entry.value);
      if (similarity > bestSimilarity) {
        bestSimilarity = similarity;
        bestMatchId = entry.key;
      }
    }

    if (bestSimilarity >= matchThreshold) {
      return bestMatchId;
    }
    return null;
  }

  /// Dispose the interpreter to free resources.
  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _isLoaded = false;
  }
}
