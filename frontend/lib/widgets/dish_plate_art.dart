import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'hover_pop.dart';

/// Renders a circular porcelain ceramic plate showing either the user's real
/// uploaded food photograph (when [imageBytes] or [imageUrl] is provided) or a
/// stylized dish fallback matching the Dribbble/Behance mockup aesthetic.
class DishPlateArt extends StatelessWidget {
  const DishPlateArt({
    super.key,
    this.dishName = 'Chicken Karahi',
    this.size = 180,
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
    final innerDiameter = size * 0.82;
    final cleanFallback = Container(
      width: innerDiameter,
      height: innerDiameter,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            Color(0xFFF4F8EE),
            Color(0xFFE6EFE0),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.restaurant_rounded,
          size: size * 0.32,
          color: const Color(0xFF4A7C2C),
        ),
      ),
    );

    final Widget innerContent;
    if (_hasMemoryPhoto) {
      innerContent = Image.memory(
        imageBytes!,
        width: innerDiameter,
        height: innerDiameter,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => cleanFallback,
      );
    } else if (_hasNetworkPhoto) {
      innerContent = Image.network(
        imageUrl!,
        width: innerDiameter,
        height: innerDiameter,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return cleanFallback;
        },
        errorBuilder: (_, __, ___) => cleanFallback,
      );
    } else {
      innerContent = cleanFallback;
    }

    final content = Stack(
      alignment: Alignment.center,
      children: [
        // Porcelain plate rim
        Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                Color(0xFFFFFFFF),
                Color(0xFFF3F2ED),
                Color(0xFFDCDAD2),
              ],
              stops: [0.0, 0.84, 1.0],
            ),
          ),
        ),
        // Inner subtle rim ring + real uploaded food image (or clean emblem fallback)
        Container(
          width: innerDiameter + 4,
          height: innerDiameter + 4,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFFE5E3DB),
              width: 2,
            ),
          ),
          child: ClipOval(
            child: innerContent,
          ),
        ),
      ],
    );

    return HoverPop(
      scale: 1.08,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF282014).withValues(alpha: 0.18),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: content,
      ),
    );
  }
}

class _DishPlatePainter extends CustomPainter {
  _DishPlatePainter({required this.dishName});

  final String dishName;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Outer white ceramic plate rim
    final platePaint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFFF2F1EC), Color(0xFFDCDAD2)],
        stops: [0.0, 0.82, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, platePaint);

    // Inner rim line
    final innerRimPaint = Paint()
      ..color = const Color(0xFFE5E3DB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(center, radius * 0.84, innerRimPaint);

    final lower = dishName.toLowerCase();
    final isBiryani = lower.contains('biryani') || lower.contains('pulao');
    final isSalad = lower.contains('salad');
    final isFusilli = lower.contains('fusilli') || lower.contains('pasta');
    final isFlatbread = lower.contains('chapati') ||
        lower.contains('roti') ||
        lower.contains('naan') ||
        lower.contains('paratha') ||
        lower.contains('kulcha') ||
        lower.contains('poori');

    if (isFlatbread) {
      // Warm whole-wheat toasted chapati/roti flatbread
      final doughPaint = Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFF3DCAA), Color(0xFFDFB977), Color(0xFFC19450)],
          stops: [0.0, 0.72, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 0.76));
      canvas.drawCircle(center, radius * 0.76, doughPaint);

      // Subtle toasted blister spots
      final charPaint = Paint()..color = const Color(0x888F5A24);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(-18, -14), width: 16, height: 11), charPaint);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(20, -10), width: 14, height: 10), charPaint);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(-12, 18), width: 18, height: 12), charPaint);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(16, 16), width: 13, height: 9), charPaint);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(2, -2), width: 11, height: 8), charPaint);
    } else if (isFusilli) {
      // Warm roasted garlic tomato base
      final basePaint = Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFE45828), Color(0xFFC73D14), Color(0xFF7E1C07)],
          stops: [0.0, 0.7, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 0.76));
      canvas.drawCircle(center, radius * 0.76, basePaint);

      // Spiraled Fusilli pasta noodles
      final pastaPaint = Paint()
        ..color = const Color(0xFFF7C268)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round;

      final pastaOffsets = [
        [const Offset(-28, -20), const Offset(-10, -28)],
        [const Offset(-12, -26), const Offset(8, -22)],
        [const Offset(10, -22), const Offset(28, -14)],
        [const Offset(-32, -4), const Offset(-14, 0)],
        [const Offset(-10, 2), const Offset(12, -2)],
        [const Offset(14, 0), const Offset(32, 10)],
        [const Offset(-26, 16), const Offset(-6, 24)],
        [const Offset(-4, 22), const Offset(16, 20)],
        [const Offset(16, 20), const Offset(28, 28)],
        [const Offset(-16, -10), const Offset(4, 12)],
      ];

      for (final pair in pastaOffsets) {
        canvas.drawLine(center + pair[0], center + pair[1], pastaPaint);
      }

      // Cherry tomatoes (red roasted circles)
      final tomatoPaint = Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFF523B), Color(0xFFD62210), Color(0xFF8B0E02)],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 0.4));
      canvas.drawCircle(center + const Offset(-18, -14), 11, tomatoPaint);
      canvas.drawCircle(center + const Offset(20, -10), 12, tomatoPaint);
      canvas.drawCircle(center + const Offset(-6, 16), 11.5, tomatoPaint);
      canvas.drawCircle(center + const Offset(22, 16), 10.5, tomatoPaint);

      // Fresh green basil leaves
      final basilPaint = Paint()..color = const Color(0xFF45A632);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(0, -2), width: 18, height: 9), basilPaint);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(-10, 4), width: 14, height: 7), basilPaint);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(8, -8), width: 13, height: 6), basilPaint);
    } else if (isBiryani) {
      // Golden Basmati Rice Base
      final ricePaint = Paint()
        ..shader = RadialGradient(
          colors: const [Color(0xFFFFF9EB), Color(0xFFF6E5B9), Color(0xFFDFB868)],
          stops: const [0.0, 0.68, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 0.76));
      canvas.drawCircle(center, radius * 0.76, ricePaint);

      // Saffron rice highlights
      final saffronPaint = Paint()..color = const Color(0x75F2B830);
      canvas.drawCircle(center + const Offset(-18, -12), radius * 0.35, saffronPaint);
      canvas.drawCircle(center + const Offset(22, 18), radius * 0.38, saffronPaint);

      // Spiced Chicken chunks
      final meatPaint = Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFD97236), Color(0xFF9E3C16), Color(0xFF692108)],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 0.4));
      canvas.drawOval(
        Rect.fromCenter(center: center + const Offset(-20, -10), width: radius * 0.42, height: radius * 0.28),
        meatPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center + const Offset(24, -14), width: radius * 0.44, height: radius * 0.30),
        meatPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center + const Offset(12, 26), width: radius * 0.42, height: radius * 0.28),
        meatPaint,
      );

      // Fresh Mint & Coriander leaves
      final mintPaint = Paint()..color = const Color(0xFF3DA335);
      canvas.drawOval(
        Rect.fromCenter(center: center + const Offset(2, 2), width: 18, height: 9),
        mintPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center + const Offset(14, 8), width: 16, height: 8),
        mintPaint,
      );
    } else if (isSalad) {
      // Fresh Vegetable Salad
      final basePaint = Paint()..color = const Color(0xFFF3EEDF);
      canvas.drawCircle(center, radius * 0.76, basePaint);

      // Avocado slices & greens
      final greenPaint = Paint()..color = const Color(0xFF62A838);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(-22, -10), width: 44, height: 26), greenPaint);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(20, 18), width: 40, height: 24), greenPaint);

      // Red Tomatoes
      final tomatoPaint = Paint()..color = const Color(0xFFE24131);
      canvas.drawCircle(center + const Offset(14, -18), 16, tomatoPaint);
      canvas.drawCircle(center + const Offset(-12, 22), 15, tomatoPaint);
      canvas.drawCircle(center + const Offset(-2, -4), 13, tomatoPaint);
    } else {
      // Default: Rich Chicken Karahi
      final gravyPaint = Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFD94B1E), Color(0xFFB93312), Color(0xFF7F1D09)],
          stops: [0.0, 0.65, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 0.76));
      canvas.drawCircle(center, radius * 0.76, gravyPaint);

      // Oil sheen
      final oilPaint = Paint()..color = const Color(0x40E65D27);
      canvas.drawCircle(center + const Offset(-10, -10), radius * 0.5, oilPaint);

      // Roasted Chicken chunks
      final chickenPaint = Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFE89A58), Color(0xFFBE5E24), Color(0xFF7E3310)],
          stops: [0.0, 0.6, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 0.45));

      canvas.drawOval(
        Rect.fromCenter(center: center + const Offset(-22, -18), width: 40, height: 26),
        chickenPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center + const Offset(24, -16), width: 42, height: 28),
        chickenPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center + const Offset(4, 24), width: 44, height: 28),
        chickenPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center + const Offset(-24, 18), width: 32, height: 22),
        chickenPaint,
      );

      // Green chilies
      final chiliPaint = Paint()
        ..color = const Color(0xFF47B53E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(center + const Offset(-24, -6), center + const Offset(8, 2), chiliPaint);

      // Julienned ginger strips
      final gingerPaint = Paint()
        ..color = const Color(0xFFF8E2A6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(center + const Offset(-12, -26), center + const Offset(6, -14), gingerPaint);
      canvas.drawLine(center + const Offset(10, 10), center + const Offset(28, 4), gingerPaint);
      canvas.drawLine(center + const Offset(-14, 14), center + const Offset(2, 28), gingerPaint);

      // Fresh coriander garnish
      final garnishPaint = Paint()..color = const Color(0xFF45A836);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(2, -6), width: 14, height: 7), garnishPaint);
      canvas.drawOval(Rect.fromCenter(center: center + const Offset(12, -2), width: 12, height: 6), garnishPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DishPlatePainter oldDelegate) =>
      oldDelegate.dishName != dishName;
}
