import 'package:flutter/material.dart';

/// Neon-lime corner brackets and laser scanning overlay matching the mockup scanner screen.
class ScannerReticleOverlay extends StatelessWidget {
  const ScannerReticleOverlay({
    super.key,
    required this.child,
    this.showLaser = true,
    this.badgeText = 'AI Match • 96%',
  });

  final Widget child;
  final bool showLaser;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        alignment: Alignment.center,
        children: [
          child,
          // Semi-transparent scan grid lines
          Positioned.fill(
            child: CustomPaint(
              painter: _ScannerReticlePainter(showLaser: showLaser),
            ),
          ),
          // AI Match Pill Badge
          if (badgeText != null)
            Positioned(
              top: 14,
              right: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xCC141612),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0x6688F73B),
                    width: 1,
                  ),
                ),
                child: Text(
                  badgeText!,
                  style: const TextStyle(
                    color: Color(0xFFA7FF6B),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScannerReticlePainter extends CustomPainter {
  _ScannerReticlePainter({required this.showLaser});

  final bool showLaser;

  @override
  void paint(Canvas canvas, Size size) {
    const bracketColor = Color(0xFF88F73B);
    final bracketPaint = Paint()
      ..color = bracketColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    const cornerLen = 32.0;
    const pad = 12.0;

    // Top-Left corner
    canvas.drawLine(const Offset(pad, pad), const Offset(pad + cornerLen, pad), bracketPaint);
    canvas.drawLine(const Offset(pad, pad), const Offset(pad, pad + cornerLen), bracketPaint);

    // Top-Right corner
    canvas.drawLine(Offset(size.width - pad, pad), Offset(size.width - pad - cornerLen, pad), bracketPaint);
    canvas.drawLine(Offset(size.width - pad, pad), Offset(size.width - pad, pad + cornerLen), bracketPaint);

    // Bottom-Left corner
    canvas.drawLine(Offset(pad, size.height - pad), Offset(pad + cornerLen, size.height - pad), bracketPaint);
    canvas.drawLine(Offset(pad, size.height - pad), Offset(pad, size.height - pad - cornerLen), bracketPaint);

    // Bottom-Right corner
    canvas.drawLine(Offset(size.width - pad, size.height - pad), Offset(size.width - pad - cornerLen, size.height - pad), bracketPaint);
    canvas.drawLine(Offset(size.width - pad, size.height - pad), Offset(size.width - pad, size.height - pad - cornerLen), bracketPaint);

    if (showLaser) {
      // Horizontal laser beam across middle
      final laserY = size.height * 0.48;
      final laserGlow = Paint()
        ..color = const Color(0x807CF032)
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawLine(Offset(pad, laserY), Offset(size.width - pad, laserY), laserGlow);

      final laserPaint = Paint()
        ..color = const Color(0xFF9BFF4E)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(pad, laserY), Offset(size.width - pad, laserY), laserPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScannerReticlePainter oldDelegate) =>
      oldDelegate.showLaser != showLaser;
}
