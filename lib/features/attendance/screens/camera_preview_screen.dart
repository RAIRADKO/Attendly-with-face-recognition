import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:presensi_face/core/constants/app_theme.dart';
import 'package:presensi_face/core/services/camera_service.dart';
import 'package:presensi_face/core/services/face_recognition_service.dart';
import 'package:presensi_face/core/services/location_service.dart';
import 'package:presensi_face/core/services/supabase_service.dart';
import 'package:presensi_face/core/utils/image_utils.dart';
import 'package:presensi_face/features/attendance/providers/attendance_provider.dart';
import 'package:presensi_face/shared/widgets/face_overlay_widget.dart';

/// Camera screen for face verification during check-in/check-out.
class CameraPreviewScreen extends ConsumerStatefulWidget {
  final String mode; // 'check_in' or 'check_out'

  const CameraPreviewScreen({super.key, required this.mode});

  @override
  ConsumerState<CameraPreviewScreen> createState() =>
      _CameraPreviewScreenState();
}

class _CameraPreviewScreenState extends ConsumerState<CameraPreviewScreen> {
  final CameraService _cameraService = CameraService();
  final FaceRecognitionService _faceService = FaceRecognitionService();
  final LocationService _locationService = LocationService();
  late FaceDetector _faceDetector;

  String _status = 'idle'; // 'idle' | 'scanning' | 'matched' | 'failed'
  bool _faceDetected = false;
  bool _isProcessing = false;
  bool _isDone = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true,
        enableLandmarks: true,
        performanceMode: FaceDetectorMode.fast,
      ),
    );
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      // FIX #5: Check geofence first + mock location detection
      final geofence = await _locationService.checkCurrentGeofence();
      if (!geofence.isWithin) {
        if (mounted) {
          setState(() {
            _errorMessage = geofence.isMocked
                ? 'Terdeteksi lokasi palsu (mock location). Nonaktifkan aplikasi fake GPS.'
                : 'Anda berada di luar area kerja (${geofence.distanceMeters.round()} m dari ${geofence.nearestLocationName ?? "lokasi terdekat"})';
          });
        }
        return;
      }

      await _faceService.loadModel();
      await _cameraService.initialize();

      if (mounted) {
        setState(() {});
        _startDetection();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Gagal inisialisasi kamera. Silakan coba lagi.');
        debugPrint('Camera init error: $e');
      }
    }
  }

  void _startDetection() {
    if (!_cameraService.isInitialized) return;

    _cameraService.startImageStream((cameraImage) {
      if (_isProcessing || _isDone) return;
      _processCameraFrame(cameraImage);
    });
  }

  Future<void> _processCameraFrame(CameraImage cameraImage) async {
    _isProcessing = true;

    try {
      // Get camera description for rotation
      final cameras = await availableCameras();
      final frontCamera = cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      // Create InputImage for ML Kit
      final inputImage =
          ImageUtils.createInputImageFromCamera(cameraImage, frontCamera);
      if (inputImage == null) {
        _isProcessing = false;
        return;
      }

      // Detect faces
      final faces = await _faceDetector.processImage(inputImage);

      if (faces.isEmpty) {
        if (mounted) {
          setState(() {
            _faceDetected = false;
            _status = 'idle';
          });
        }
        _isProcessing = false;
        return;
      }

      if (mounted) {
        setState(() {
          _faceDetected = true;
          _status = 'scanning';
        });
      }

      // Convert camera image and crop face
      final convertedImage = ImageUtils.convertCameraImage(cameraImage);
      if (convertedImage == null) {
        _isProcessing = false;
        return;
      }

      final face = faces.first;
      final croppedFace = ImageUtils.cropFace(convertedImage, face.boundingBox);

      // Get face embedding (on-device)
      final embedding = _faceService.getEmbedding(croppedFace);

      // FIX #2: Use server-side face matching via Supabase RPC
      // Embedding tidak pernah diekspos ke client lain — server membandingkan langsung
      final matchResult = await SupabaseService.rpc('match_face', params: {
        'query_embedding': embedding,
        'similarity_threshold': FaceRecognitionService.matchThreshold,
      });

      final currentUserId = SupabaseService.currentUser?.id;
      String? matchedUserId;

      if (matchResult != null && (matchResult as List).isNotEmpty) {
        // Cari match yang sesuai dengan user saat ini
        for (final match in matchResult) {
          if (match['user_id'] == currentUserId) {
            matchedUserId = match['user_id'];
            break;
          }
        }
      }

      if (matchedUserId != null && matchedUserId == currentUserId) {
        // Match successful!
        await _cameraService.stopImageStream();

        if (mounted) {
          setState(() {
            _status = 'matched';
            _isDone = true;
          });
        }

        // Capture photo and save attendance
        await _saveAttendance();
      } else {
        if (mounted) {
          setState(() => _status = 'failed');
        }
        // Wait a bit before continuing scanning
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) setState(() => _status = 'idle');
      }
    } catch (e) {
      // FIX #11: Generic error message to user
      debugPrint('Face processing error: $e');
    } finally {
      _isProcessing = false;
    }
  }

  Future<void> _saveAttendance() async {
    try {
      // Capture photo
      final photo = await _cameraService.capturePhoto();
      final photoBytes = await File(photo.path).readAsBytes();

      // Get location
      final location = await _locationService.getCurrentLocationMap();

      // Upload photo
      final userId = SupabaseService.currentUser!.id;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final photoPath = '$userId/${widget.mode}_$timestamp.jpg';
      final photoUrl = await SupabaseService.uploadFile(
        bucket: 'attendance-photos',
        path: photoPath,
        fileBytes: photoBytes,
      );

      if (widget.mode == 'check_in') {
        // FIX #4: Status ditentukan server-side via trigger determine_attendance_status()
        // Client hanya kirim data, server yang menentukan 'present' atau 'late'
        await performCheckIn(
          photoUrl: photoUrl,
          location: location,
          status: 'present', // Placeholder — server override via trigger
        );
      } else {
        // Check-out: update existing record
        final todayRecord = ref.read(todayAttendanceProvider).valueOrNull;
        if (todayRecord != null) {
          await performCheckOut(
            attendanceId: todayRecord.id,
            photoUrl: photoUrl,
            location: location,
          );
        }
      }

      ref.invalidate(todayAttendanceProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.mode == 'check_in'
                  ? '✅ Check-in berhasil!'
                  : '✅ Check-out berhasil!',
            ),
            backgroundColor: AppTheme.success,
          ),
        );

        await Future.delayed(const Duration(seconds: 1));
        if (mounted) context.pop();
      }
    } catch (e) {
      if (mounted) {
        // FIX #11: Generic error message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menyimpan presensi. Silakan coba lagi.'),
            backgroundColor: AppTheme.error,
          ),
        );
        debugPrint('Save attendance error: $e');
        setState(() {
          _status = 'idle';
          _isDone = false;
        });
        _startDetection();
      }
    }
  }

  @override
  void dispose() {
    _cameraService.dispose();
    _faceDetector.close();
    _faceService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: Text(
          widget.mode == 'check_in' ? 'Verifikasi Check-In' : 'Verifikasi Check-Out',
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
      ),
      body: _errorMessage != null
          ? _buildErrorView()
          : _cameraService.isInitialized
              ? _buildCameraView()
              : const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: AppTheme.accentCyan),
                      SizedBox(height: 16),
                      Text(
                        'Mempersiapkan kamera...',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildCameraView() {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          child: CameraPreview(_cameraService.controller!),
        ),
        FaceOverlayWidget(
          faceDetected: _faceDetected,
          status: _status,
        ),
      ],
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.error.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.location_off,
                size: 60,
                color: AppTheme.error,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Tidak Dapat Melakukan Presensi',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Kembali'),
            ),
          ],
        ),
      ),
    );
  }
}
