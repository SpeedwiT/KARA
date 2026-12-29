import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The KARA mark: a sleek geometric monogram fusing Latin "K" and Persian "ک" (کارا).
///
/// Drawn with a [CustomPainter] so it stays razor-sharp at every size and adapts cleanly
/// to light, dark, and glass surfaces. Matches `branding/icon.svg` and the app launcher icon.
class KaraLogo extends StatelessWidget {
  /// The side of the badge (the square that holds the mark).
  final double size;

  /// `badge` — the app icon look: a matte obsidian rounded square with the gradient mark inside.
  /// `mark` — the bare K + ک monogram, for headers and list rows.
  final KaraLogoVariant variant;

  /// Draws the mark in white instead of the brand gradient, for a dark or glassy background.
  final bool glass;

  const KaraLogo({
    super.key,
    this.size = 96,
    this.variant = KaraLogoVariant.badge,
    this.glass = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: KaraLogoPainter(variant: variant, glass: glass, isDark: isDark),
      ),
    );
  }
}

enum KaraLogoVariant { badge, mark }

/// Paints the KARA "K + ک" monogram — clean geometric fusion representing speed & Kara (کارا).
class KaraLogoPainter extends CustomPainter {
  final KaraLogoVariant variant;

  /// When true the monogram is drawn in white, for a dark or glassy background.
  final bool glass;

  /// When true the badge uses a matte obsidian black surface; in light mode it uses crisp white.
  final bool isDark;

  KaraLogoPainter({required this.variant, this.glass = false, this.isDark = true});

  static const _gradColors = [
    Color(0xFFFF8C1A),
    Color(0xFFFF6A24),
    Color(0xFFFF3B64),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);

    if (variant == KaraLogoVariant.badge) {
      _paintBadge(canvas, s);
      final side = s * 0.62;
      canvas.save();
      canvas.translate((s - side) / 2, (s - side) / 2);
      _paintMark(canvas, side, useWhite: glass);
      canvas.restore();
      return;
    }

    _paintMark(canvas, s, useWhite: glass);
  }

  void _paintBadge(Canvas canvas, double s) {
    final rect = Offset.zero & Size(s, s);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.25));
    if (isDark) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF1F222B), Color(0xFF13151B), Color(0xFF0C0E12)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(rect),
      );
      canvas.drawRRect(
        rrect.deflate(s * 0.008),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.8, s * 0.016)
          ..shader = LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0.22),
              Colors.white.withValues(alpha: 0.05),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(rect),
      );
    } else {
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFFFFFFF), Color(0xFFF8FAFC)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(rect),
      );
      canvas.drawRRect(
        rrect.deflate(s * 0.012),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.9, s * 0.022)
          ..color = const Color(0xFFE2E8F0),
      );
    }
  }

  /// Draws the fused Latin "K" + Persian "ک" monogram inside a square of side [m].
  void _paintMark(Canvas canvas, double m, {required bool useWhite}) {
    double px(double v) => m * (v / 100.0);

    // 1. Latin "K" on the left side.
    final kPath = Path()
      ..moveTo(px(8), px(10))
      ..lineTo(px(23), px(10))
      ..lineTo(px(23), px(40))
      ..lineTo(px(54), px(10))
      ..lineTo(px(70), px(10))
      ..lineTo(px(35.5), px(44.5))
      ..lineTo(px(62), px(71))
      ..lineTo(px(46), px(71))
      ..lineTo(px(23.5), px(48.5))
      ..lineTo(px(8), px(71))
      ..close();

    // 2. Persian "ک" wrapping seamlessly around the right & bottom baseline.
    final kafPath = Path()
      ..moveTo(px(81), px(10))
      ..lineTo(px(93), px(10))
      ..lineTo(px(60.5), px(43))
      ..lineTo(px(79), px(62))
      ..quadraticBezierTo(px(90), px(73), px(85), px(82.5))
      ..quadraticBezierTo(px(80), px(90), px(67), px(90))
      ..lineTo(px(6), px(90))
      ..lineTo(px(17), px(78.5))
      ..lineTo(px(66), px(78.5))
      ..quadraticBezierTo(px(73.5), px(78.5), px(75), px(74))
      ..quadraticBezierTo(px(76.5), px(69.5), px(70), px(63))
      ..lineTo(px(49.5), px(42.5))
      ..quadraticBezierTo(px(45), px(38), px(50), px(33))
      ..close();

    final Paint paint;
    if (useWhite) {
      paint = Paint()..color = Colors.white;
    } else {
      paint = Paint()
        ..shader = const LinearGradient(
          colors: _gradColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromLTWH(0, 0, m, m));
    }

    canvas.drawPath(kPath, paint);
    canvas.drawPath(kafPath, paint);
  }

  @override
  bool shouldRepaint(covariant KaraLogoPainter old) =>
      old.variant != variant || old.glass != glass || old.isDark != isDark;
}

/// The logo with the wordmark next to it — used in the app bars and headers.
class KaraLogoWordmark extends StatelessWidget {
  final double size;
  final bool showTagline;

  const KaraLogoWordmark({super.key, this.size = 44, this.showTagline = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        KaraLogo(size: size),
        const SizedBox(width: 12),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'کارا',
              style: TextStyle(
                fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                fontSize: size * 0.44,
                fontWeight: FontWeight.w900,
                color: textColor,
                height: 1.1,
              ),
            ),
            if (showTagline)
              Text(
                'سوپر اپلیکیشن شما',
                style: TextStyle(
                  fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                  fontSize: size * 0.24,
                  color: muted,
                  height: 1.4,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
