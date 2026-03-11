import 'dart:typed_data';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

/// Utility functions for image preprocessing.
class ImageUtils {
  ImageUtils._();

  /// Convert a [CameraImage] (NV21/YUV420) to an [img.Image].
  static img.Image? convertCameraImage(CameraImage cameraImage) {
    try {
      final width = cameraImage.width;
      final height = cameraImage.height;

      // NV21 format
      final yPlane = cameraImage.planes[0];
      final uvPlane = cameraImage.planes[1];

      final image = img.Image(width: width, height: height);

      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final yIndex = y * yPlane.bytesPerRow + x;
          final uvIndex = (y ~/ 2) * uvPlane.bytesPerRow + (x ~/ 2) * 2;

          final yValue = yPlane.bytes[yIndex];
          final vValue = uvPlane.bytes[uvIndex];
          final uValue = uvPlane.bytes[uvIndex + 1];

          // YUV to RGB conversion
          int r = (yValue + 1.370705 * (vValue - 128)).round().clamp(0, 255);
          int g = (yValue - 0.337633 * (uValue - 128) - 0.698001 * (vValue - 128))
              .round()
              .clamp(0, 255);
          int b = (yValue + 1.732446 * (uValue - 128)).round().clamp(0, 255);

          image.setPixelRgb(x, y, r, g, b);
        }
      }

      return image;
    } catch (e) {
      return null;
    }
  }

  /// Crop a face region from the image based on ML Kit bounding box.
  static img.Image cropFace(img.Image sourceImage, Rect boundingBox) {
    // Clamp bounding box to image boundaries
    final x = boundingBox.left.round().clamp(0, sourceImage.width - 1);
    final y = boundingBox.top.round().clamp(0, sourceImage.height - 1);
    final w = boundingBox.width.round().clamp(1, sourceImage.width - x);
    final h = boundingBox.height.round().clamp(1, sourceImage.height - y);

    return img.copyCrop(sourceImage, x: x, y: y, width: w, height: h);
  }

  /// Resize and normalize a face image for FaceNet input (160×160, [-1, 1]).
  static Float32List preprocessForFaceNet(img.Image faceImage) {
    final resized = img.copyResize(faceImage, width: 160, height: 160);

    final input = Float32List(1 * 160 * 160 * 3);
    int index = 0;
    for (int y = 0; y < 160; y++) {
      for (int x = 0; x < 160; x++) {
        final pixel = resized.getPixel(x, y);
        input[index++] = (pixel.r.toDouble() - 127.5) / 127.5;
        input[index++] = (pixel.g.toDouble() - 127.5) / 127.5;
        input[index++] = (pixel.b.toDouble() - 127.5) / 127.5;
      }
    }

    return input;
  }

  /// Convert an [XFile] (captured photo) to [img.Image].
  static Future<img.Image?> xFileToImage(dynamic xFile) async {
    final bytes = await xFile.readAsBytes();
    return img.decodeImage(bytes);
  }

  /// Create an [InputImage] from a [CameraImage] for ML Kit processing.
  static InputImage? createInputImageFromCamera(
    CameraImage cameraImage,
    CameraDescription camera,
  ) {
    try {
      final sensorOrientation = camera.sensorOrientation;

      InputImageRotation rotation;
      switch (sensorOrientation) {
        case 0:
          rotation = InputImageRotation.rotation0deg;
          break;
        case 90:
          rotation = InputImageRotation.rotation90deg;
          break;
        case 180:
          rotation = InputImageRotation.rotation180deg;
          break;
        case 270:
          rotation = InputImageRotation.rotation270deg;
          break;
        default:
          rotation = InputImageRotation.rotation0deg;
      }

      final format = InputImageFormat.nv21;

      final plane = cameraImage.planes[0];
      final inputImage = InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(
            cameraImage.width.toDouble(),
            cameraImage.height.toDouble(),
          ),
          rotation: rotation,
          format: format,
          bytesPerRow: plane.bytesPerRow,
        ),
      );

      return inputImage;
    } catch (e) {
      return null;
    }
  }
}
