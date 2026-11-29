import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'hover_pop.dart';

/// 6-Petal Flower Radial Nutrition Chart matching the third mockup screen.
/// Petals radiate around a center dish thumbnail with percentages and labels.
class FlowerNutrientChart extends StatelessWidget {
  const FlowerNutrientChart({
    super.key,
    this.dishName = 'Chicken Biryani',
    this.size = 280,
    this.imageBytes,
    this.imageUrl,
  });

  final String dishName;
  final double size;
  final Uint8List? imageBytes;
  final String? imageUrl;

  bool get _hasMemoryPhoto => imageBytes != null && imageBytes!.length > 100;
  bool get _hasNetworkPhoto => imageUrl != null && imageUrl!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final centerPhotoSize = size * 0.26;
    return HoverPop(
      scale: 1.04,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(size, size),
              painter: _FlowerChartPainter(),
            ),
            if (_hasMemoryPhoto || _hasNetworkPhoto)
              Container(
                width: centerPhotoSize + 6,
                height: centerPhotoSize + 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(3),
                child: ClipOval(
                  child: _hasMemoryPhoto
                      ? Image.memory(
                          imageBytes!,
                          width: centerPhotoSize,
                          height: centerPhotoSize,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        )
                      : Image.network(
                          imageUrl!,
                          width: centerPhotoSize,
                          height: centerPhotoSize,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FlowerChartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // 6 Petal items
    final petals = [
      _PetalData('44.5%', 'Rice', const Color(0xFFAEE858), const Color(0xFFE1F7BC), -math.pi / 2),
      _PetalData('28.2%', 'Chicken', const Color(0xFFF8B952), const Color(0xFFFCE5B8), -math.pi / 6),
      _PetalData('10.4%', 'Raita', const Color(0xFFAEE858), const Color(0xFFE1F7BC), math.pi / 6),
      _PetalData('7.8%', 'Spices', const Color(0xFFF8B952), const Color(0xFFFCE5B8), math.pi / 2),
      _PetalData('5.1%', 'Salad', const Color(0xFFAEE858), const Color(0xFFE1F7BC), 5 * math.pi / 6),
      _PetalData('4.0%', 'Onion', const Color(0xFFAEE858), const Color(0xFFE1F7BC), -5 * math.pi / 6),
    ];

    for (final p in petals) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(p.angle + math.pi / 2);

      // Draw soft rounded petal path
      final path = Path();
      const petalH = 100.0;
      const petalW = 44.0;
      path.moveTo(0, 0);
      path.cubicTo(-petalW * 0.7, -petalH * 0.3, -petalW, -petalH * 0.8, 0, -petalH);
      path.cubicTo(petalW, -petalH * 0.8, petalW * 0.7, -petalH * 0.3, 0, 0);
      path.close();

      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Colors.white.withValues(alpha: 0.95), p.endColor, p.startColor],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(const Rect.fromLTWH(-petalW, -petalH, petalW * 2, petalH));

      canvas.drawPath(path, paint);
      canvas.restore();
    }

    // Draw text labels
    for (final p in petals) {
      final labelDist = radius * 0.76;
      final labelX = center.dx + math.cos(p.angle) * labelDist;
      final labelY = center.dy + math.sin(p.angle) * labelDist;

      final textSpan = TextSpan(
        children: [
          TextSpan(
            text: '${p.percent}\n',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Color(0xFF1C1E1A),
              height: 1.1,
            ),
          ),
          TextSpan(
            text: p.label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF5D6058),
            ),
          ),
        ],
      );

      final textPainter = TextPainter(
        text: textSpan,
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(
        canvas,
        Offset(labelX - textPainter.width / 2, labelY - textPainter.height / 2),
      );
    }

    // Central dish thumbnail
    final centerThumbPaint = Paint()..color = Colors.white;
    canvas.drawCircle(center, radius * 0.28, centerThumbPaint);

    final innerDishPaint = Paint()..color = const Color(0xFFF8E7BD);
    canvas.drawCircle(center, radius * 0.24, innerDishPaint);

    final meatDot = Paint()..color = const Color(0xFFA94218);
    canvas.drawOval(Rect.fromCenter(center: center + const Offset(4, -4), width: 12, height: 8), meatDot);
    canvas.drawOval(Rect.fromCenter(center: center + const Offset(-4, 6), width: 10, height: 7), meatDot);

    final mintDot = Paint()..color = const Color(0xFF46A83A);
    canvas.drawCircle(center + const Offset(-4, -4), 4, mintDot);
    canvas.drawCircle(center + const Offset(5, 5), 3.5, mintDot);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PetalData {
  _PetalData(this.percent, this.label, this.startColor, this.endColor, this.angle);
  final String percent;
  final String label;
  final Color startColor;
  final Color endColor;
  final double angle;
}
