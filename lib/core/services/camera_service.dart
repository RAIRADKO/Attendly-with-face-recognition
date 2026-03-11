import 'package:camera/camera.dart';

/// Service to manage the device camera.
///
/// Initializes the front camera for face scanning and provides
/// methods to stream frames and capture photos.
class CameraService {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];

  CameraController? get controller => _controller;
  bool get isInitialized => _controller?.value.isInitialized ?? false;

  /// Initialize the front-facing camera.
  Future<void> initialize({
    ResolutionPreset resolution = ResolutionPreset.medium,
  }) async {
    _cameras = await availableCameras();
    if (_cameras.isEmpty) {
      throw Exception('No cameras available on this device');
    }

    // Use front camera for face recognition
    final frontCamera = _cameras.firstWhere(
      (cam) => cam.lensDirection == CameraLensDirection.front,
      orElse: () => _cameras.first,
    );

    _controller = CameraController(
      frontCamera,
      resolution,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.nv21,
    );

    await _controller!.initialize();
  }

  /// Start streaming camera frames for real-time face detection.
  Future<void> startImageStream(
    void Function(CameraImage image) onImage,
  ) async {
    if (_controller == null || !isInitialized) {
      throw Exception('Camera not initialized');
    }
    if (_controller!.value.isStreamingImages) return;
    await _controller!.startImageStream(onImage);
  }

  /// Stop streaming camera frames.
  Future<void> stopImageStream() async {
    if (_controller == null || !_controller!.value.isStreamingImages) return;
    await _controller!.stopImageStream();
  }

  /// Capture a photo and return the file path.
  Future<XFile> capturePhoto() async {
    if (_controller == null || !isInitialized) {
      throw Exception('Camera not initialized');
    }
    return await _controller!.takePicture();
  }

  /// Dispose camera resources.
  Future<void> dispose() async {
    await _controller?.dispose();
    _controller = null;
  }
}
