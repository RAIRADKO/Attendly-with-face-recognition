import 'package:flutter/material.dart';
import 'package:presensi_face/core/constants/app_theme.dart';

/// Animated face detection overlay for the camera preview.
///
/// Shows a scanning frame that animates when a face is detected,
/// with status text (scanning / matched / failed).
class FaceOverlayWidget extends StatefulWidget {
  final bool faceDetected;
  final String status; // 'scanning' | 'matched' | 'failed' | 'idle'
  final Rect? faceBounds;

  const FaceOverlayWidget({
    super.key,
    this.faceDetected = false,
    this.status = 'idle',
    this.faceBounds,
  });

  @override
  State<FaceOverlayWidget> createState() => _FaceOverlayWidgetState();
}

class _FaceOverlayWidgetState extends State<FaceOverlayWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Color get _borderColor {
    switch (widget.status) {
      case 'matched':
        return AppTheme.success;
      case 'failed':
        return AppTheme.error;
      case 'scanning':
        return AppTheme.accentCyan;
      default:
        return Colors.white54;
    }
  }

  String get _statusText {
    switch (widget.status) {
      case 'matched':
        return '✅ Wajah Dikenali';
      case 'failed':
        return '❌ Wajah Tidak Dikenali';
      case 'scanning':
        return '🔍 Memindai Wajah...';
      default:
        return 'Posisikan wajah dalam bingkai';
    }
  }

  IconData get _statusIcon {
    switch (widget.status) {
      case 'matched':
        return Icons.check_circle;
      case 'failed':
        return Icons.cancel;
      case 'scanning':
        return Icons.face_retouching_natural;
      default:
        return Icons.face;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Semi-transparent overlay with cutout
        CustomPaint(
          size: Size.infinite,
          painter: _ScannerOverlayPainter(
            borderColor: _borderColor,
            animation: _pulseAnimation,
            faceDetected: widget.faceDetected,
          ),
        ),

        // Status text at the bottom
        Positioned(
          bottom: 120,
          left: 0,
          right: 0,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Container(
              key: ValueKey(widget.status),
              margin: const EdgeInsets.symmetric(horizontal: 40),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              decoration: BoxDecoration(
                color: _borderColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _borderColor.withOpacity(0.5)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_statusIcon, color: _borderColor, size: 22),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      _statusText,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Custom painter for the scanner overlay with animated corners.
class _ScannerOverlayPainter extends CustomPainter {
  final Color borderColor;
  final Animation<double> animation;
  final bool faceDetected;

  _ScannerOverlayPainter({
    required this.borderColor,
    required this.animation,
    required this.faceDetected,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 - 40);
    final ovalWidth = size.width * 0.65;
    final ovalHeight = ovalWidth * 1.3;

    final scale = faceDetected ? animation.value : 1.0;
    final scaledWidth = ovalWidth * scale;
    final scaledHeight = ovalHeight * scale;

    final ovalRect = Rect.fromCenter(
      center: center,
      width: scaledWidth,
      height: scaledHeight,
    );

    // Dark overlay with oval cutout
    final overlayPaint = Paint()..color = Colors.black54;
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(ovalRect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, overlayPaint);

    // Animated border
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawOval(ovalRect, borderPaint);

    // Corner accents
    _drawCornerAccents(canvas, ovalRect, borderColor);
  }

  void _drawCornerAccents(Canvas canvas, Rect rect, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    const length = 25.0;
    final corners = [
      [rect.topLeft, Offset(length, 0), Offset(0, length)],
      [rect.topRight, Offset(-length, 0), Offset(0, length)],
      [rect.bottomLeft, Offset(length, 0), Offset(0, -length)],
      [rect.bottomRight, Offset(-length, 0), Offset(0, -length)],
    ];

    for (final corner in corners) {
      final origin = corner[0] as Offset;
      canvas.drawLine(origin, origin + (corner[1] as Offset), paint);
      canvas.drawLine(origin, origin + (corner[2] as Offset), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter old) =>
      old.borderColor != borderColor || old.faceDetected != faceDetected;
}
