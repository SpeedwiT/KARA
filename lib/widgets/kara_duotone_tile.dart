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
