import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

/// پنل اختصاصی و مرتب تنظیمات رزرو اقامتگاه (مستقل داخل بخش اقامتگاه‌ها).
class KaraStaySettingsPanel extends StatefulWidget {
  const KaraStaySettingsPanel({super.key});

  @override
  State<KaraStaySettingsPanel> createState() => _KaraStaySettingsPanelState();
}

class _KaraStaySettingsPanelState extends State<KaraStaySettingsPanel> {
  final _feeCtrl = TextEditingController(text: '10');
  final _minNightsCtrl = TextEditingController(text: '1');
  final _checkInCtrl = TextEditingController(text: '14:00');
  final _checkOutCtrl = TextEditingController(text: '12:00');
  final _policyCtrl = TextEditingController();

  bool _enabled = true;
  bool _instant = false;
  bool _cancelAllowed = true;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _feeCtrl.dispose();
    _minNightsCtrl.dispose();
    _checkInCtrl.dispose();
    _checkOutCtrl.dispose();
    _policyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.adminSettings();
      final s = (res['settings'] as Map?)?.cast<String, dynamic>() ?? res;
      if (!mounted) return;
      setState(() {
        _enabled = s['kara_stay_enabled'] != false;
        _instant = s['kara_stay_instant_booking'] == true;
        _cancelAllowed = s['kara_stay_cancel_allowed'] != false;
        _feeCtrl.text = '${s['kara_stay_service_fee'] ?? 10}';
        _minNightsCtrl.text = '${s['kara_stay_min_nights'] ?? 1}';
        _checkInCtrl.text = '${s['kara_stay_checkin_time'] ?? '14:00'}';
        _checkOutCtrl.text = '${s['kara_stay_checkout_time'] ?? '12:00'}';
        _policyCtrl.text = '${s['kara_stay_cancel_policy'] ?? ''}';
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final fee = num.tryParse(_feeCtrl.text.trim()) ?? 10;
      final minN = int.tryParse(_minNightsCtrl.text.trim()) ?? 1;
      await context.read<AppProvider>().api.adminSaveSettings({
        'kara_stay_enabled': _enabled,
        'kara_stay_instant_booking': _instant,
        'kara_stay_cancel_allowed': _cancelAllowed,
        'kara_stay_service_fee': fee,
        'kara_stay_min_nights': minN < 1 ? 1 : minN,
        'kara_stay_checkin_time': _checkInCtrl.text.trim().isEmpty ? '14:00' : _checkInCtrl.text.trim(),
        'kara_stay_checkout_time': _checkOutCtrl.text.trim().isEmpty ? '12:00' : _checkOutCtrl.text.trim(),
        'kara_stay_cancel_policy': _policyCtrl.text.trim(),
      });
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      karaToast(context, 'تنظیمات رزرو اقامتگاه ذخیره و اعمال شد ✅');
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
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));

    return ListView(
      key: const ValueKey('stay_settings_panel'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      physics: const BouncingScrollPhysics(),
      children: [
        // 1) Booking Mode & Toggles
        _card(
          c,
          title: 'وضعیت و نحوه رزرو',
          icon: Icons.villa_rounded,
          color: const Color(0xFFEC4899),
          child: Column(
            children: [
              _switchRow(c, 'فعال بودن بخش رزرو اقامتگاه', 'نمایش اقامتگاه‌ها و امکان ثبت رزرو برای کاربران', _enabled, const Color(0xFF10B981), (v) => setState(() => _enabled = v)),
              Divider(color: c.cardBorder.withValues(alpha: 0.7), height: 14),
              _switchRow(c, 'تأیید آنی رزرو', 'در صورت خاموش بودن، رزرو پس از تأیید میزبان وارد مرحله پرداخت می‌شود', _instant, const Color(0xFF0EA5E9), (v) => setState(() => _instant = v)),
              Divider(color: c.cardBorder.withValues(alpha: 0.7), height: 14),
              _switchRow(c, 'امکان لغو توسط مهمان', 'اجازه درخواست لغو رزرو از بخش سرویس‌ها و سفارش‌های من', _cancelAllowed, const Color(0xFFF59E0B), (v) => setState(() => _cancelAllowed = v)),
            ],
          ),
        ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        // 2) Financial & Min Nights
        _card(
          c,
          title: 'کارمزد و حداقل اقامت',
          icon: Icons.percent_rounded,
          color: const Color(0xFF0EA5E9),
          child: Row(
            children: [
              Expanded(child: _numField(c, isDark, 'کارمزد پلتفرم (٪)', _feeCtrl, '۱۰', Icons.percent_rounded, const Color(0xFF0EA5E9))),
              const SizedBox(width: 10),
              Expanded(child: _numField(c, isDark, 'حداقل شب اقامت', _minNightsCtrl, '۱', Icons.nights_stay_rounded, const Color(0xFF8B5CF6))),
            ],
          ),
        ).animate(delay: 50.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        // 3) Check-in / Check-out
        _card(
          c,
          title: 'ساعت تحویل و تخلیه',
          icon: Icons.schedule_rounded,
          color: const Color(0xFFFF6B00),
          child: Row(
            children: [
              Expanded(child: _numField(c, isDark, 'ساعت تحویل (ورود)', _checkInCtrl, '14:00', Icons.login_rounded, const Color(0xFF10B981))),
              const SizedBox(width: 10),
              Expanded(child: _numField(c, isDark, 'ساعت تخلیه (خروج)', _checkOutCtrl, '12:00', Icons.logout_rounded, const Color(0xFFEF4444))),
            ],
          ),
        ).animate(delay: 90.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        // 4) Policy
        _card(
          c,
          title: 'قوانین لغو و استرداد (اختیاری)',
          icon: Icons.gavel_rounded,
          color: const Color(0xFF6366F1),
          child: TextField(
            controller: _policyCtrl,
            maxLines: 3,
            style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary, height: 1.55),
            decoration: InputDecoration(
              hintText: 'مثلاً: لغو تا ۲۴ ساعت قبل از ورود شامل استرداد کامل وجه خواهد بود...',
              hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary.withValues(alpha: 0.7)),
              filled: true,
              fillColor: isDark ? c.surface : const Color(0xFFF8FAFC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFF6366F1), width: 1.4)),
            ),
          ),
        ).animate(delay: 130.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        const SizedBox(height: 6),
        KaraGlowPayButton(
          loading: _saving,
          icon: Icons.verified_rounded,
          colors: const [Color(0xFFEC4899), Color(0xFFFF6B00)],
          label: _saving ? 'در حال ذخیره...' : 'ذخیره و اعمال فوری تنظیمات اقامتگاه',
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

  Widget _numField(KaraColors c, bool isDark, String label, TextEditingController ctrl, String hint, IconData icon, Color accent) => TextField(
        controller: ctrl,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        style: TextStyle(fontFamily: 'Poppins', fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary),
          hintText: hint,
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
