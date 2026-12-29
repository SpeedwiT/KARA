import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

/// پنل اختصاصی، شیک و مرتب تنظیمات عمومی و برند کارا (بدون پیامک و آدرس API).
class KaraGeneralSettingsPanel extends StatefulWidget {
  const KaraGeneralSettingsPanel({super.key});

  @override
  State<KaraGeneralSettingsPanel> createState() => _KaraGeneralSettingsPanelState();
}

class _KaraGeneralSettingsPanelState extends State<KaraGeneralSettingsPanel> {
  final _brandEnCtrl = TextEditingController(text: 'KARA');
  final _brandFaCtrl = TextEditingController(text: 'کارا');
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _telegramCtrl = TextEditingController();
  final _instagramCtrl = TextEditingController();
  final _appVerCtrl = TextEditingController(text: '1.0.0');
  final _serverVerCtrl = TextEditingController(text: '1.0.0');

  bool _pushEnabled = true;
  bool _maintenance = false;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _brandEnCtrl.dispose();
    _brandFaCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _telegramCtrl.dispose();
    _instagramCtrl.dispose();
    _appVerCtrl.dispose();
    _serverVerCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.adminSettings();
      final s = (res['settings'] as Map?)?.cast<String, dynamic>() ?? res;
      if (!mounted) return;
      setState(() {
        _brandEnCtrl.text = '${s['kara_brand'] ?? 'KARA'}';
        _brandFaCtrl.text = '${s['kara_brand_fa'] ?? 'کارا'}';
        _phoneCtrl.text = '${s['kara_support_phone'] ?? ''}';
        _emailCtrl.text = '${s['kara_support_email'] ?? ''}';
        _telegramCtrl.text = '${s['kara_telegram'] ?? ''}';
        _instagramCtrl.text = '${s['kara_instagram'] ?? ''}';
        _appVerCtrl.text = '${s['kara_app_version'] ?? '1.0.0'}';
        _serverVerCtrl.text = '${s['kara_server_version'] ?? '1.0.0'}';
        _pushEnabled = s['kara_push_enabled'] != false;
        _maintenance = s['kara_maintenance'] == true;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.adminSaveSettings({
        'kara_brand': _brandEnCtrl.text.trim().isEmpty ? 'KARA' : _brandEnCtrl.text.trim(),
        'kara_brand_fa': _brandFaCtrl.text.trim().isEmpty ? 'کارا' : _brandFaCtrl.text.trim(),
        'kara_support_phone': _phoneCtrl.text.trim(),
        'kara_support_email': _emailCtrl.text.trim(),
        'kara_telegram': _telegramCtrl.text.trim(),
        'kara_instagram': _instagramCtrl.text.trim(),
        'kara_push_enabled': _pushEnabled,
        'kara_maintenance': _maintenance,
        'kara_app_version': _appVerCtrl.text.trim(),
        'kara_server_version': _serverVerCtrl.text.trim(),
      });
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      karaToast(context, 'تنظیمات عمومی و برند ذخیره و اعمال شد ✅');
    } catch (_) {
      if (mounted) karaToast(context, 'ذخیره تنظیمات ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(28),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1) Brand Identity
        _card(
          c,
          title: 'هویت و نام برند',
          icon: Icons.badge_rounded,
          color: const Color(0xFFFF6B00),
          child: Row(
            children: [
              Expanded(child: _field(c, isDark, 'نام فارسی برند', _brandFaCtrl, 'کارا', Icons.title_rounded, const Color(0xFFFF6B00))),
              const SizedBox(width: 10),
              Expanded(child: _field(c, isDark, 'نام انگلیسی برند', _brandEnCtrl, 'KARA', Icons.translate_rounded, const Color(0xFF0EA5E9), ltr: true)),
            ],
          ),
        ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        // 2) Support & Social
        _card(
          c,
          title: 'پشتیبانی و شبکه‌های اجتماعی',
          icon: Icons.support_agent_rounded,
          color: const Color(0xFF06B6D4),
          child: Column(
            children: [
              _field(c, isDark, 'شماره تلفن پشتیبانی', _phoneCtrl, '09120000000', Icons.phone_rounded, const Color(0xFF10B981), ltr: true, keyboard: TextInputType.phone),
              const SizedBox(height: 10),
              _field(c, isDark, 'ایمیل پشتیبانی', _emailCtrl, 'support@example.com', Icons.alternate_email_rounded, const Color(0xFF0EA5E9), ltr: true, keyboard: TextInputType.emailAddress),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _field(c, isDark, 'کانال تلگرام', _telegramCtrl, '@kara_app', Icons.send_rounded, const Color(0xFF2AABEE), ltr: true)),
                  const SizedBox(width: 10),
                  Expanded(child: _field(c, isDark, 'اینستاگرام', _instagramCtrl, '@kara_app', Icons.camera_alt_rounded, const Color(0xFFE1306C), ltr: true)),
                ],
              ),
            ],
          ),
        ).animate(delay: 50.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        // 3) System & Versions
        _card(
          c,
          title: 'اعلان‌ها، تعمیرات و نسخه',
          icon: Icons.system_update_rounded,
          color: const Color(0xFF8B5CF6),
          child: Column(
            children: [
              _switchRow(c, 'اعلان‌های درون‌برنامه‌ای', 'نمایش نوتیفیکیشن‌های لحظه‌ای داخل اپلیکیشن', _pushEnabled, const Color(0xFF10B981), (v) => setState(() => _pushEnabled = v)),
              Divider(color: c.cardBorder.withValues(alpha: 0.7), height: 14),
              _switchRow(c, 'حالت تعمیرات موقت', 'در صورت فعال بودن، دسترسی کاربران موقتاً محدود می‌شود', _maintenance, const Color(0xFFEF4444), (v) => setState(() => _maintenance = v)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _field(c, isDark, 'نسخه اپلیکیشن', _appVerCtrl, '1.0.0', Icons.smartphone_rounded, const Color(0xFF6366F1), ltr: true)),
                  const SizedBox(width: 10),
                  Expanded(child: _field(c, isDark, 'نسخه سرور', _serverVerCtrl, '1.0.0', Icons.dns_rounded, const Color(0xFF8B5CF6), ltr: true)),
                ],
              ),
            ],
          ),
        ).animate(delay: 90.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        const SizedBox(height: 6),
        KaraGlowPayButton(
          loading: _saving,
          icon: Icons.verified_rounded,
          colors: const [Color(0xFF06B6D4), Color(0xFF0EA5E9)],
          label: _saving ? 'در حال ذخیره...' : 'ذخیره و اعمال فوری تنظیمات عمومی',
          onTap: _saving ? null : _save,
        ),
      ],
    );
  }

  Widget _card(KaraColors c, {required String title, required IconData icon, required Color color, required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.cardBorder),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.20 : 0.035), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 17, color: color),
                ),
                const SizedBox(width: 9),
                Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      );

  Widget _switchRow(KaraColors c, String title, String sub, bool value, Color accent, ValueChanged<bool> onChanged) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800, color: c.textPrimary)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(activeTrackColor: accent, value: value, onChanged: onChanged),
        ],
      );

  Widget _field(KaraColors c, bool isDark, String label, TextEditingController ctrl, String hint, IconData icon, Color accent, {bool ltr = false, TextInputType? keyboard}) => TextField(
        controller: ctrl,
        keyboardType: keyboard,
        textDirection: ltr ? TextDirection.ltr : null,
        style: TextStyle(fontFamily: ltr ? 'Poppins' : 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w700, color: c.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary),
          hintText: hint,
          hintStyle: TextStyle(fontFamily: ltr ? 'Poppins' : 'Shabnam', fontSize: 10.8, color: c.textSecondary.withValues(alpha: 0.65)),
          filled: true,
          fillColor: isDark ? c.surface : const Color(0xFFF8FAFC),
          prefixIcon: Icon(icon, size: 17, color: accent),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: accent, width: 1.4)),
        ),
      );
}
