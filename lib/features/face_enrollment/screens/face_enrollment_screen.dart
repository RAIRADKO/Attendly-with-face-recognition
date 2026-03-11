import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:presensi_face/core/constants/app_theme.dart';
import 'package:presensi_face/core/services/camera_service.dart';
import 'package:presensi_face/features/face_enrollment/providers/enrollment_provider.dart';
import 'dart:io';

/// Screen for admin to enroll a new face for an employee.
/// Captures 5 photos, processes embeddings, and saves to Supabase.
class FaceEnrollmentScreen extends ConsumerStatefulWidget {
  final String userId;

  const FaceEnrollmentScreen({super.key, required this.userId});

  @override
  ConsumerState<FaceEnrollmentScreen> createState() =>
      _FaceEnrollmentScreenState();
}

class _FaceEnrollmentScreenState extends ConsumerState<FaceEnrollmentScreen> {
  final CameraService _cameraService = CameraService();
  bool _cameraReady = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _cameraService.initialize(resolution: ResolutionPreset.high);
      await ref.read(enrollmentProvider.notifier).initialize();
      if (mounted) setState(() => _cameraReady = true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal inisialisasi: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  Future<void> _capturePhoto() async {
    if (!_cameraReady) return;

    try {
      final photo = await _cameraService.capturePhoto();
      final success =
          await ref.read(enrollmentProvider.notifier).addPhoto(photo);

      if (!success && mounted) {
        final error = ref.read(enrollmentProvider).error;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error ?? 'Gagal menambahkan foto'),
            backgroundColor: AppTheme.warning,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  Future<void> _saveEnrollment() async {
    await ref.read(enrollmentProvider.notifier).saveEnrollment(widget.userId);

    final state = ref.read(enrollmentProvider);
    if (state.isComplete && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Wajah berhasil didaftarkan!'),
          backgroundColor: AppTheme.success,
        ),
      );
      context.pop();
    } else if (state.error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(state.error!),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  @override
  void dispose() {
    _cameraService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(enrollmentProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftarkan Wajah'),
        actions: [
          if (state.hasEnoughPhotos)
            TextButton.icon(
              onPressed: state.isProcessing ? null : _saveEnrollment,
              icon: const Icon(Icons.save, color: AppTheme.accentCyan),
              label: const Text(
                'Simpan',
                style: TextStyle(color: AppTheme.accentCyan),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Camera preview
          Expanded(
            flex: 3,
            child: _cameraReady
                ? ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(24),
                    ),
                    child: CameraPreview(_cameraService.controller!),
                  )
                : const Center(
                    child:
                        CircularProgressIndicator(color: AppTheme.accentCyan),
                  ),
          ),

          // Controls
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // Progress indicator
                  Text(
                    'Foto ${state.photoCount} / 5',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: state.photoCount / 5,
                    backgroundColor: AppTheme.primaryLight,
                    valueColor: const AlwaysStoppedAnimation(AppTheme.accentCyan),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Ambil foto dari berbagai sudut wajah',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Thumbnails
                  SizedBox(
                    height: 60,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: state.capturedPhotos.length,
                      itemBuilder: (context, index) {
                        return Container(
                          width: 60,
                          height: 60,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppTheme.accentCyan.withOpacity(0.5),
                              width: 2,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(state.capturedPhotos[index].path),
                              fit: BoxFit.cover,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const Spacer(),

                  // Capture button
                  if (!state.hasEnoughPhotos)
                    GestureDetector(
                      onTap: state.isProcessing ? null : _capturePhoto,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.accentCyan,
                            width: 3,
                          ),
                        ),
                        child: Center(
                          child: Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: state.isProcessing
                                  ? AppTheme.textSecondary
                                  : AppTheme.accentCyan,
                            ),
                            child: state.isProcessing
                                ? const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt,
                                    color: AppTheme.primaryDark,
                                    size: 28,
                                  ),
                          ),
                        ),
                      ),
                    ),

                  // Save button when all photos captured
                  if (state.hasEnoughPhotos && !state.isComplete)
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: state.isProcessing ? null : _saveEnrollment,
                        icon: state.isProcessing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.primaryDark,
                                ),
                              )
                            : const Icon(Icons.save),
                        label: Text(state.isProcessing
                            ? 'Menyimpan...'
                            : 'Proses & Simpan'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
