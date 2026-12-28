import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Shared catalog of 12 luxury live-animated banner effects.
const kKaraBannerStyles = <({String key, String label, String desc, IconData icon})>[
  (key: 'aurora', label: 'شفق قطبی', desc: 'موج‌های نوری سیال و رنگارنگ', icon: Icons.blur_on_rounded),
  (key: 'glass', label: 'شیشه‌ای لوکس', desc: 'بازتاب بلوری و حاشیه درخشان', icon: Icons.layers_rounded),
  (key: 'spotlight', label: 'نورپردازی صحنه', desc: 'پرتو نور شعاعی متحرک', icon: Icons.flare_rounded),
  (key: 'diagonal', label: 'شاین مورب', desc: 'عبور دوگانه نوار نور براق', icon: Icons.gradient_rounded),
  (key: 'orbs', label: 'گوی‌های بوکه', desc: 'حباب‌های نوری چندلایه شناور', icon: Icons.bubble_chart_rounded),
  (key: 'particles', label: 'ذرات ستاره‌ای', desc: 'ستاره‌ها و جرقه‌های چشمک‌زن', icon: Icons.auto_awesome_rounded),
  (key: 'waves', label: 'موج اقیانوس', desc: 'موج‌های منحنی لایه‌لایه متحرک', icon: Icons.waves_rounded),
  (key: 'neon', label: 'پالس نئون', desc: 'قاب درخشان نئونی با موج انرژی', icon: Icons.bolt_rounded),
  (key: 'radar', label: 'رادار هوشمند', desc: 'حلقه‌های انرژی در حال گسترش', icon: Icons.radar_rounded),
  (key: 'matrix', label: 'شبکه سایبری', desc: 'توری مدرن با نورگذر نرم', icon: Icons.grid_4x4_rounded),
  (key: 'meteor', label: 'شهاب‌باران', desc: 'خطوط نورانی مورب در حال حرکت', icon: Icons.ssid_chart_rounded),
  (key: 'classic', label: 'کلاسیک لوکس', desc: 'مینیمال با درخشش بسیار لطیف', icon: Icons.crop_landscape_rounded),
];

/// GPU-smooth CustomPainter overlay for all 12 KARA live banner effects.
class KaraBannerFxLayer extends StatelessWidget {
  final String style;
  final double progress; // 0.0 -> 1.0 repeating
  final Color c1;
  final Color c2;

  const KaraBannerFxLayer({
    super.key,
    required this.style,
    required this.progress,
    required this.c1,
    required this.c2,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _KaraBannerFxPainter(
        style: style,
        t: progress,
        c1: c1,
        c2: c2,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _KaraBannerFxPainter extends CustomPainter {
  final String style;
  final double t;
  final Color c1;
  final Color c2;

  _KaraBannerFxPainter({
    required this.style,
    required this.t,
    required this.c1,
    required this.c2,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sine = math.sin(t * math.pi * 2);
    final cosv = math.cos(t * math.pi * 2);

    switch (style) {
      case 'aurora':
        _paintAurora(canvas, w, h, sine, cosv);
        break;
      case 'glass':
        _paintGlass(canvas, w, h, t, sine);
        break;
      case 'spotlight':
        _paintSpotlight(canvas, w, h, t);
        break;
      case 'diagonal':
        _paintDiagonal(canvas, w, h, t);
        break;
      case 'orbs':
        _paintOrbs(canvas, w, h, sine, cosv);
        break;
      case 'particles':
        _paintParticles(canvas, w, h, t);
        break;
      case 'waves':
        _paintWaves(canvas, w, h, t);
        break;
      case 'neon':
        _paintNeon(canvas, w, h, t, sine);
        break;
      case 'radar':
        _paintRadar(canvas, w, h, t);
        break;
      case 'matrix':
        _paintMatrix(canvas, w, h, t);
        break;
      case 'meteor':
        _paintMeteor(canvas, w, h, t);
        break;
      default:
        // classic subtle glow
        final p = Paint()
          ..shader = RadialGradient(
            colors: [Colors.white.withValues(alpha: 0.14), Colors.transparent],
          ).createShader(Rect.fromCircle(center: Offset(w * (0.2 + 0.1 * sine), h * 0.25), radius: h * 0.9));
        canvas.drawRect(Offset.zero & size, p);
    }
  }

  void _paintAurora(Canvas canvas, double w, double h, double sine, double cosv) {
    final p1 = Paint()
      ..shader = RadialGradient(
        colors: [Colors.white.withValues(alpha: 0.24), Colors.transparent],
      ).createShader(Rect.fromCircle(center: Offset(w * (0.2 + 0.25 * sine), h * (0.2 + 0.15 * cosv)), radius: h * 1.1));
    final p2 = Paint()
      ..shader = RadialGradient(
        colors: [c2.withValues(alpha: 0.55), Colors.transparent],
      ).createShader(Rect.fromCircle(center: Offset(w * (0.78 - 0.22 * sine), h * (0.8 - 0.2 * cosv)), radius: h * 1.0));
    final p3 = Paint()
      ..shader = RadialGradient(
        colors: [Colors.white.withValues(alpha: 0.18), Colors.transparent],
      ).createShader(Rect.fromCircle(center: Offset(w * (0.5 + 0.3 * cosv), h * (0.55 + 0.2 * sine)), radius: h * 0.8));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), p1);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), p2);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), p3);
  }

  void _paintGlass(Canvas canvas, double w, double h, double t, double sine) {
    final gloss = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.04),
          Colors.white.withValues(alpha: 0.14),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), gloss);
    final sweepX = -w * 0.3 + t * (w * 1.6);
    final bar = Paint()
      ..shader = LinearGradient(
        colors: [Colors.transparent, Colors.white.withValues(alpha: 0.26), Colors.transparent],
      ).createShader(Rect.fromLTWH(sweepX, 0, w * 0.28, h));
    canvas.save();
    canvas.skew(-0.32, 0);
    canvas.drawRect(Rect.fromLTWH(sweepX, 0, w * 0.28, h), bar);
    canvas.restore();
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.18 + 0.08 * sine);
    canvas.drawCircle(Offset(w * 0.14, h * 0.5), h * 0.55, ring);
  }

  void _paintSpotlight(Canvas canvas, double w, double h, double t) {
    final cx = w * (0.1 + 0.8 * (0.5 - 0.5 * math.cos(t * math.pi * 2)));
    final beam = Paint()
      ..shader = RadialGradient(
        colors: [Colors.white.withValues(alpha: 0.34), Colors.white.withValues(alpha: 0.06), Colors.transparent],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: Offset(cx, h * 0.45), radius: h * 1.15));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), beam);
  }

  void _paintDiagonal(Canvas canvas, double w, double h, double t) {
    for (int i = 0; i < 2; i++) {
      final p = ((t + i * 0.42) % 1.0);
      final x = -w * 0.4 + p * (w * 1.9);
      final bw = i == 0 ? 48.0 : 20.0;
      canvas.save();
      canvas.translate(x, -h * 0.5);
      canvas.rotate(0.45);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, bw, h * 2.4),
        Paint()..color = Colors.white.withValues(alpha: i == 0 ? 0.18 : 0.11),
      );
      canvas.restore();
    }
  }

  void _paintOrbs(Canvas canvas, double w, double h, double sine, double cosv) {
    final orbs = [
      (x: 0.12, y: 0.25, r: 0.42, dx: 0.06, dy: 0.10, a: 0.16),
      (x: 0.42, y: 0.82, r: 0.34, dx: -0.05, dy: 0.08, a: 0.12),
      (x: 0.72, y: 0.20, r: 0.28, dx: 0.07, dy: -0.06, a: 0.14),
      (x: 0.88, y: 0.72, r: 0.48, dx: -0.04, dy: -0.08, a: 0.11),
      (x: 0.55, y: 0.45, r: 0.18, dx: 0.08, dy: 0.05, a: 0.18),
    ];
    for (final o in orbs) {
      final cx = w * (o.x + o.dx * sine);
      final cy = h * (o.y + o.dy * cosv);
      final r = h * o.r;
      canvas.drawCircle(
        Offset(cx, cy),
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.white.withValues(alpha: o.a * 1.4), Colors.white.withValues(alpha: 0.0)],
          ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
      );
    }
  }

  void _paintParticles(Canvas canvas, double w, double h, double t) {
    final seeds = [
      (0.08, 0.22, 2.2, 0.0), (0.18, 0.74, 1.8, 0.2), (0.28, 0.35, 3.0, 0.4),
      (0.39, 0.80, 2.0, 0.6), (0.48, 0.18, 2.8, 0.1), (0.58, 0.58, 1.9, 0.5),
      (0.66, 0.28, 3.2, 0.75), (0.76, 0.72, 2.4, 0.3), (0.86, 0.24, 2.6, 0.85),
      (0.92, 0.62, 1.8, 0.15), (0.14, 0.50, 2.4, 0.55), (0.52, 0.85, 2.5, 0.9),
      (0.70, 0.48, 1.7, 0.35), (0.33, 0.14, 2.1, 0.65), (0.82, 0.42, 2.9, 0.45),
    ];
    for (final s in seeds) {
      final phase = (t + s.$4) % 1.0;
      final twinkle = 0.2 + 0.8 * math.sin(phase * math.pi);
      final x = w * s.$1;
      final y = h * s.$2 - math.sin(phase * math.pi) * 6;
      final r = s.$3 * (0.75 + 0.45 * twinkle);
      canvas.drawCircle(
        Offset(x, y),
        r * 2.2,
        Paint()..color = Colors.white.withValues(alpha: 0.12 * twinkle),
      );
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = Colors.white.withValues(alpha: 0.85 * twinkle),
      );
    }
  }

  void _paintWaves(Canvas canvas, double w, double h, double t) {
    for (int layer = 0; layer < 3; layer++) {
      final path = Path();
      final baseH = h * (0.62 + layer * 0.14);
      final amp = 7.0 + layer * 2.5;
      final phase = (t * math.pi * 2) + layer * 1.4;
      path.moveTo(0, h);
      for (double x = 0; x <= w; x += 6) {
        final y = baseH + math.sin((x / w) * math.pi * 2.4 + phase) * amp;
        path.lineTo(x, y);
      }
      path.lineTo(w, h);
      path.close();
      canvas.drawPath(
        path,
        Paint()..color = Colors.white.withValues(alpha: 0.08 + layer * 0.03),
      );
    }
  }

  void _paintNeon(Canvas canvas, double w, double h, double t, double sine) {
    final pulse = 0.5 + 0.5 * sine;
    final rr = RRect.fromRectAndRadius(Rect.fromLTWH(2, 2, w - 4, h - 4), const Radius.circular(20));
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 + pulse * 1.5
        ..color = Colors.white.withValues(alpha: 0.25 + pulse * 0.4),
    );
    final sweepX = t * w;
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [Colors.white.withValues(alpha: 0.26), Colors.transparent],
      ).createShader(Rect.fromCircle(center: Offset(sweepX, h * 0.5), radius: h * 0.75));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), glow);
  }

  void _paintRadar(Canvas canvas, double w, double h, double t) {
    final center = Offset(w * 0.14, h * 0.5);
    for (int i = 0; i < 3; i++) {
      final p = (t + i / 3.0) % 1.0;
      final r = 18.0 + p * (w * 0.72);
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: (1.0 - p) * 0.34),
      );
    }
  }

  void _paintMatrix(Canvas canvas, double w, double h, double t) {
    final step = 18.0;
    final dotPaint = Paint();
    final sweepX = t * (w + 80) - 40;
    for (double x = 8; x < w; x += step) {
      for (double y = 8; y < h; y += step) {
        final dist = (x - sweepX).abs();
        final boost = (1.0 - (dist / 70.0)).clamp(0.0, 1.0);
        dotPaint.color = Colors.white.withValues(alpha: 0.08 + boost * 0.32);
        canvas.drawCircle(Offset(x, y), 1.3 + boost * 1.4, dotPaint);
      }
    }
  }

  void _paintMeteor(Canvas canvas, double w, double h, double t) {
    final meteors = [
      (0.0, 0.2, 58.0, 0.0),
      (0.35, 0.55, 74.0, 0.33),
      (0.7, 0.1, 48.0, 0.66),
      (0.5, 0.8, 62.0, 0.5),
    ];
    for (final m in meteors) {
      final p = (t + m.$4) % 1.0;
      final sx = w * (m.$1 + 0.2) + p * (w * 0.9) - w * 0.4;
      final sy = h * m.$2 + p * (h * 0.8) - h * 0.2;
      final ex = sx - m.$3;
      final ey = sy - m.$3 * 0.55;
      final paint = Paint()
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [Colors.white.withValues(alpha: 0.78), Colors.transparent],
        ).createShader(Rect.fromPoints(Offset(sx, sy), Offset(ex, ey)));
      canvas.drawLine(Offset(sx, sy), Offset(ex, ey), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _KaraBannerFxPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.style != style || oldDelegate.c1 != c1 || oldDelegate.c2 != c2;
}

/// Luxury animated shimmer CTA button for KARA checkout flows.
class KaraGlowPayButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final List<Color> colors;
  final bool loading;
  final VoidCallback? onTap;

  const KaraGlowPayButton({
    super.key,
    required this.label,
    required this.icon,
    required this.colors,
    this.loading = false,
    this.onTap,
  });

  @override
  State<KaraGlowPayButton> createState() => _KaraGlowPayButtonState();
}

class _KaraGlowPayButtonState extends State<KaraGlowPayButton> with SingleTickerProviderStateMixin {
  late final AnimationController _ac;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..repeat();
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onTap == null || widget.loading;
    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
      onTapUp: disabled ? null : (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: disabled ? null : widget.onTap,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 140),
        scale: _pressed ? 0.97 : 1.0,
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: widget.colors,
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1.1),
            boxShadow: [
              BoxShadow(
                color: widget.colors.first.withValues(alpha: 0.42),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _ac,
                    builder: (_, __) {
                      final x = (_ac.value * 2.6) - 0.8;
                      return FractionallySizedBox(
                        alignment: Alignment(x, 0),
                        widthFactor: 0.36,
                        heightFactor: 1.0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0.0),
                                Colors.white.withValues(alpha: 0.22),
                                Colors.white.withValues(alpha: 0.0),
                              ],
                              begin: Alignment.centerRight,
                              end: Alignment.centerLeft,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                          ),
                          child: widget.loading
                              ? const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                                )
                              : Icon(widget.icon, color: Colors.white, size: 19),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.label,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontFamily: 'Shabnam',
                                  color: Colors.white,
                                  fontSize: 12.8,
                                  height: 1.2,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
