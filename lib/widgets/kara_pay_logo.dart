import 'package:flutter/material.dart';
import '../theme/kara/kara_logo.dart';

/// Unified brand-family logo inspired directly by the main **KARA** squircle logo:
/// - Same `0.28` squircle radius & top specular highlight
/// - Same exact 3-shard geometric **K** (`KaraLogoPainter`)
/// - Signature module gradient + crisp corner micro-badge
class KaraModuleLogo extends StatelessWidget {
  final double size;
  final List<Color> gradientColors;
  final IconData badgeIcon;
  final Color badgeColor;
  final Color markInk;
  final bool showBorderGlow;

  const KaraModuleLogo({
    super.key,
    this.size = 44,
    required this.gradientColors,
    required this.badgeIcon,
    required this.badgeColor,
    this.markInk = const Color(0xFF0B0E14),
    this.showBorderGlow = true,
  });

  factory KaraModuleLogo.pay({Key? key, double size = 44, bool showBorderGlow = true}) => KaraModuleLogo(
        key: key,
        size: size,
        gradientColors: const [Color(0xFFFFA04D), Color(0xFFFF6B00), Color(0xFFD94E04)],
        badgeIcon: Icons.shopping_bag_rounded,
        badgeColor: const Color(0xFF0B0E14),
        showBorderGlow: showBorderGlow,
      );

  factory KaraModuleLogo.ads({Key? key, double size = 44, bool showBorderGlow = true}) => KaraModuleLogo(
        key: key,
        size: size,
        gradientColors: const [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFFD97706)],
        badgeIcon: Icons.storefront_rounded,
        badgeColor: const Color(0xFF0B0E14),
        showBorderGlow: showBorderGlow,
      );

  factory KaraModuleLogo.stay({Key? key, double size = 44, bool showBorderGlow = true}) => KaraModuleLogo(
        key: key,
        size: size,
        gradientColors: const [Color(0xFFC4B5FD), Color(0xFF8B5CF6), Color(0xFF5B21B6)],
        badgeIcon: Icons.villa_rounded,
        badgeColor: const Color(0xFF0B0E14),
        markInk: Colors.white,
        showBorderGlow: showBorderGlow,
      );

  factory KaraModuleLogo.vpn({Key? key, double size = 44, bool showBorderGlow = true}) => KaraModuleLogo(
        key: key,
        size: size,
        gradientColors: const [Color(0xFF38BDF8), Color(0xFF2563EB), Color(0xFF1D4ED8)],
        badgeIcon: Icons.shield_rounded,
        badgeColor: const Color(0xFF0B0E14),
        markInk: Colors.white,
        showBorderGlow: showBorderGlow,
      );

  factory KaraModuleLogo.rates({Key? key, double size = 44, bool showBorderGlow = true}) => KaraModuleLogo(
        key: key,
        size: size,
        gradientColors: const [Color(0xFFFEF08A), Color(0xFFFACC15), Color(0xFFCA8A04)],
        badgeIcon: Icons.currency_exchange_rounded,
        badgeColor: const Color(0xFF0B0E14),
        showBorderGlow: showBorderGlow,
      );

  factory KaraModuleLogo.media({Key? key, double size = 44, bool showBorderGlow = true}) => KaraModuleLogo(
        key: key,
        size: size,
        gradientColors: const [Color(0xFFFB7185), Color(0xFFE11D48), Color(0xFF9F1239)],
        badgeIcon: Icons.play_arrow_rounded,
        badgeColor: const Color(0xFF0B0E14),
        markInk: Colors.white,
        showBorderGlow: showBorderGlow,
      );

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.28;
    final badgeSize = (size * 0.42).clamp(13.0, 26.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: gradientColors,
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(radius),
              boxShadow: showBorderGlow
                  ? [
                      BoxShadow(
                        color: gradientColors[1].withValues(alpha: 0.36),
                        blurRadius: size * 0.28,
                        offset: Offset(0, size * 0.09),
                      ),
                    ]
                  : const [],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: Stack(
                children: [
                  // Soft top specular highlight (matches KaraLogoPainter)
                  Positioned(
                    top: -size * 0.35,
                    left: -size * 0.15,
                    right: -size * 0.15,
                    height: size * 0.72,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.30),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                  // Exact KARA 3-shard geometric K mark
                  Center(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: size * 0.05, left: size * 0.04),
                      child: KaraLogo(
                        size: size * 0.56,
                        variant: KaraLogoVariant.mark,
                        glass: markInk == Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Crisp corner module micro-badge
          Positioned(
            bottom: -size * 0.07,
            right: -size * 0.07,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              decoration: BoxDecoration(
                color: badgeColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: size > 36 ? 1.8 : 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(badgeIcon, color: Colors.white, size: badgeSize * 0.58),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kept as a dedicated named alias so existing `KaraPayLogo(...)` calls automatically render
/// the new unified KARA-inspired brand logo.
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
    return KaraModuleLogo.pay(size: size, showBorderGlow: showBorderGlow);
  }
}
