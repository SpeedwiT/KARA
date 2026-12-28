import 'package:flutter/material.dart';

/// Crisp vector-rendered logo badge for **کارا پی** (KARA Pay).
/// Zero asset overhead, instant load, ultra-sharp at every DPI.
class KaraPayLogo extends StatelessWidget {
  final double size;
  final bool showBorderGlow;

  const KaraPayLogo({
    super.key,
    this.size = 44,
    this.showBorderGlow = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.28;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: const Color(0xFFFF6B00).withValues(alpha: showBorderGlow ? 0.55 : 0.25),
          width: size > 36 ? 1.4 : 1.0,
        ),
        boxShadow: showBorderGlow
            ? [
                BoxShadow(
                  color: const Color(0xFFFF6B00).withValues(alpha: 0.28),
                  blurRadius: size * 0.28,
                  offset: Offset(0, size * 0.08),
                ),
              ]
            : const [],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: _KaraPayMarkPainter(),
        ),
      ),
    );
  }
}

class _KaraPayMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Subtle radial ambient glow behind emblem
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFF6B00).withValues(alpha: 0.34),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: Offset(w * 0.5, h * 0.52), radius: w * 0.48));
    canvas.drawCircle(Offset(w * 0.5, h * 0.52), w * 0.48, glowPaint);

    // Shopping bag / card arc handle
    final handlePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.068
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        colors: [Color(0xFFFACC15), Color(0xFFFF6B00)],
      ).createShader(Rect.fromLTWH(w * 0.3, h * 0.14, w * 0.4, h * 0.25));
    final handleRect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.30),
      width: w * 0.30,
      height: h * 0.24,
    );
    canvas.drawArc(handleRect, 3.14159, 3.14159, false, handlePaint);

    // Stylized geometric "K" / card body
    final bodyPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.088
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        colors: [Color(0xFFFF7A1A), Color(0xFFFACC15)],
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
      ).createShader(Rect.fromLTWH(w * 0.22, h * 0.28, w * 0.56, h * 0.50));

    // Left vertical stem of K
    canvas.drawLine(
      Offset(w * 0.32, h * 0.34),
      Offset(w * 0.32, h * 0.74),
      bodyPaint,
    );
    // Upper diagonal of K
    canvas.drawLine(
      Offset(w * 0.68, h * 0.35),
      Offset(w * 0.38, h * 0.54),
      bodyPaint,
    );
    // Lower diagonal of K
    canvas.drawLine(
      Offset(w * 0.38, h * 0.54),
      Offset(w * 0.68, h * 0.74),
      bodyPaint,
    );

    // Small crisp gold spark dot (pay accent)
    final dotPaint = Paint()..color = const Color(0xFFFEF08A);
    canvas.drawCircle(Offset(w * 0.70, h * 0.26), w * 0.048, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
