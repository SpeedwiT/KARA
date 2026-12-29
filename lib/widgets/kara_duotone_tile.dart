import 'package:flutter/material.dart';

/// Large, bold, clean duotone squircle icon artwork matching the modern
/// matte-dark / pure-white elevated tile aesthetic (zero inner box-in-box!).
class KaraDuotoneIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final bool isDark;

  const KaraDuotoneIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
    this.isDark = false,
  });

  Color _brighten(Color c, [double amount = 0.22]) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 0.92)).toColor();
  }

  Color _deepen(Color c, [double amount = 0.14]) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness - amount).clamp(0.12, 1.0)).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final topCol = isDark ? _brighten(color, 0.16) : _brighten(color, 0.08);
    final botCol = isDark ? color : _deepen(color, 0.10);

    return SizedBox(
      width: size + 10,
      height: size + 10,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft duotone ambient backing disc (gives depth like the reference flat-3D icons)
          Container(
            width: size * 0.92,
            height: size * 0.92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: isDark ? 0.14 : 0.09),
            ),
          ),
          // Offset subtle secondary echo for crisp layered duotone feel
          Transform.translate(
            offset: const Offset(-2.0, 2.5),
            child: Icon(
              icon,
              size: size,
              color: color.withValues(alpha: isDark ? 0.28 : 0.18),
            ),
          ),
          // Primary big bold gradient-masked glyph
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [topCol, botCol],
            ).createShader(bounds),
            child: Icon(
              icon,
              size: size,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared squircle tile container (78x78, radius 24) matching the clean Light/Dark reference.
class KaraSquircleCover extends StatelessWidget {
  final bool isDark;
  final Widget child;
  final Color? borderColor;
  final double size;

  const KaraSquircleCover({
    super.key,
    required this.isDark,
    required this.child,
    this.borderColor,
    this.size = 78,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF1C1E22) : Colors.white;
    final bCol = borderColor ??
        (isDark ? Colors.white.withValues(alpha: 0.065) : const Color(0xFFF1F5F9));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: bCol, width: borderColor != null ? 1.4 : 1.0),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.055),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.025),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: Center(child: child),
    );
  }
}

/// Smart bespoke icon for **محصولات مجازی** (Digital / Virtual Products with Instant Delivery).
/// Layers a 3D holographic digital cube in an indigo→violet→cyan gradient with an ambient
/// backing disc and a crisp instant-delivery lightning badge — zero generic sparkles, zero KARA stamp.
class KaraVirtualProductsIcon extends StatelessWidget {
  final double size;
  final bool isDark;

  const KaraVirtualProductsIcon({
    super.key,
    this.size = 44,
    this.isDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final primary = const Color(0xFF6366F1);
    final mid = const Color(0xFF8B5CF6);
    final cyan = const Color(0xFF06B6D4);
    final badgeSz = (size * 0.42).clamp(14.0, 22.0);

    return SizedBox(
      width: size + 10,
      height: size + 10,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Soft ambient digital glow halo
          Container(
            width: size * 0.94,
            height: size * 0.94,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  primary.withValues(alpha: isDark ? 0.24 : 0.14),
                  cyan.withValues(alpha: isDark ? 0.08 : 0.04),
                ],
              ),
            ),
          ),
          // Subtle offset echo for flat-3D depth
          Transform.translate(
            offset: const Offset(-1.8, 2.2),
            child: Icon(
              Icons.view_in_ar_rounded,
              size: size * 0.96,
              color: mid.withValues(alpha: isDark ? 0.28 : 0.18),
            ),
          ),
          // Primary 3D digital cube glyph with vibrant indigo→violet→cyan gradient
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark
                  ? [const Color(0xFF38BDF8), const Color(0xFFA78BFA), const Color(0xFF6366F1)]
                  : [cyan, mid, primary],
            ).createShader(bounds),
            child: Icon(
              Icons.view_in_ar_rounded,
              size: size * 0.96,
              color: Colors.white,
            ),
          ),
          // Instant digital delivery lightning pill badge
          Positioned(
            top: 0,
            left: 0,
            child: Container(
              width: badgeSz,
              height: badgeSz,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF06B6D4), Color(0xFF10B981)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                border: Border.all(
                  color: isDark ? const Color(0xFF1C1E22) : Colors.white,
                  width: 1.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF06B6D4).withValues(alpha: 0.45),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.bolt_rounded,
                size: badgeSz * 0.68,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
