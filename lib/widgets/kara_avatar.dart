import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';

/// Curated preset avatar entry for KARA user profiles.
class KaraAvatarPreset {
  final String key; // e.g. 'preset:nova'
  final String label;
  final IconData icon;
  final List<Color> colors;

  const KaraAvatarPreset({
    required this.key,
    required this.label,
    required this.icon,
    required this.colors,
  });
}

const kKaraAvatarPresets = <KaraAvatarPreset>[
  KaraAvatarPreset(
    key: 'preset:nova',
    label: 'فضانورد',
    icon: Icons.rocket_launch_rounded,
    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
  ),
  KaraAvatarPreset(
    key: 'preset:cyber',
    label: 'سایبر',
    icon: Icons.memory_rounded,
    colors: [Color(0xFF0284C7), Color(0xFF06B6D4)],
  ),
  KaraAvatarPreset(
    key: 'preset:royal',
    label: 'رویال',
    icon: Icons.workspace_premium_rounded,
    colors: [Color(0xFFB45309), Color(0xFFF59E0B)],
  ),
  KaraAvatarPreset(
    key: 'preset:emerald',
    label: 'زمردی',
    icon: Icons.eco_rounded,
    colors: [Color(0xFF047857), Color(0xFF10B981)],
  ),
  KaraAvatarPreset(
    key: 'preset:sunset',
    label: 'انرژی',
    icon: Icons.local_fire_department_rounded,
    colors: [Color(0xFFEA580C), Color(0xFFFB7185)],
  ),
  KaraAvatarPreset(
    key: 'preset:gamer',
    label: 'گیمر',
    icon: Icons.sports_esports_rounded,
    colors: [Color(0xFF6D28D9), Color(0xFFEC4899)],
  ),
  KaraAvatarPreset(
    key: 'preset:diamond',
    label: 'الماس',
    icon: Icons.diamond_rounded,
    colors: [Color(0xFF0F766E), Color(0xFF2DD4BF)],
  ),
  KaraAvatarPreset(
    key: 'preset:music',
    label: 'موزیک',
    icon: Icons.headphones_rounded,
    colors: [Color(0xFFBE123C), Color(0xFFF43F5E)],
  ),
  KaraAvatarPreset(
    key: 'preset:shield',
    label: 'محافظ',
    icon: Icons.shield_rounded,
    colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
  ),
  KaraAvatarPreset(
    key: 'preset:art',
    label: 'هنرمند',
    icon: Icons.palette_rounded,
    colors: [Color(0xFF9333EA), Color(0xFF6366F1)],
  ),
  KaraAvatarPreset(
    key: 'preset:travel',
    label: 'سفر',
    icon: Icons.explore_rounded,
    colors: [Color(0xFF0369A1), Color(0xFF38BDF8)],
  ),
  KaraAvatarPreset(
    key: 'preset:obsidian',
    label: 'کلاسیک',
    icon: Icons.bolt_rounded,
    colors: [Color(0xFF1E293B), Color(0xFF475569)],
  ),
];

KaraAvatarPreset? karaPresetByKey(String? raw) {
  final k = (raw ?? '').trim();
  if (!k.startsWith('preset:')) return null;
  for (final p in kKaraAvatarPresets) {
    if (p.key == k) return p;
  }
  return kKaraAvatarPresets.first;
}

/// Smart reusable avatar view supporting:
/// 1) Curated preset avatars (`preset:*`)
/// 2) Uploaded/network images (`/static/...`, `https://...`)
/// 3) Stylish gradient monogram or icon fallback
class KaraAvatarView extends StatelessWidget {
  final String? avatarUrl;
  final String? fallbackText;
  final double size;
  final double? radius; // null => circle
  final Color? accentColor;
  final Color? borderColor;
  final double borderWidth;

  const KaraAvatarView({
    super.key,
    this.avatarUrl,
    this.fallbackText,
    this.size = 56,
    this.radius,
    this.accentColor,
    this.borderColor,
    this.borderWidth = 0,
  });

  @override
  Widget build(BuildContext context) {
    final raw = (avatarUrl ?? '').trim();
    final preset = karaPresetByKey(raw);
    final accent = accentColor ?? const Color(0xFF4F46E5);
    final isCircle = radius == null;
    final br = isCircle ? null : BorderRadius.circular(radius!);

    Widget fallback() {
      final t = (fallbackText ?? '').trim();
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [accent, Color.lerp(accent, const Color(0xFF0F172A), 0.28) ?? accent],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Center(
          child: t.isNotEmpty
              ? Text(
                  t.characters.first,
                  style: TextStyle(
                    fontFamily: 'Shabnam',
                    color: Colors.white,
                    fontSize: size * 0.40,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                )
              : Icon(Icons.person_rounded, color: Colors.white, size: size * 0.54),
        ),
      );
    }

    Widget content;
    if (preset != null) {
      content = Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: preset.colors,
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: -size * 0.25,
              right: -size * 0.2,
              child: Container(
                width: size * 0.72,
                height: size * 0.72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
            ),
            Icon(preset.icon, color: Colors.white, size: size * 0.50),
          ],
        ),
      );
    } else if (raw.isNotEmpty) {
      final resolved = context.read<AppProvider>().resolveMediaUrl(raw);
      content = Image.network(
        resolved,
        fit: BoxFit.cover,
        width: size,
        height: size,
        errorBuilder: (_, __, ___) => fallback(),
      );
    } else {
      content = fallback();
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: br,
        border: (borderWidth > 0 && borderColor != null)
            ? Border.all(color: borderColor!, width: borderWidth)
            : null,
      ),
      child: isCircle
          ? ClipOval(child: SizedBox(width: size, height: size, child: content))
          : ClipRRect(borderRadius: br!, child: SizedBox(width: size, height: size, child: content)),
    );
  }
}
