import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

/// پنل هوشمند و مهندسی تنظیمات احراز هویت (کد یک‌بار مصرف، گوگل، تلگرام و راهنمای قندشکن).
class KaraAuthAdminPanel extends StatefulWidget {
  const KaraAuthAdminPanel({super.key});

  @override
  State<KaraAuthAdminPanel> createState() => _KaraAuthAdminPanelState();
}

class _KaraAuthAdminPanelState extends State<KaraAuthAdminPanel> {
  final _googleCidCtrl = TextEditingController();
  final _tgBotCtrl = TextEditingController();
  final _vpnTextCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _otpEnabled = true;
  bool _googleEnabled = false;
  bool _googleConfigured = false;
  bool _tgEnabled = false;
  bool _vpnNoticeEnabled = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _googleCidCtrl.dispose();
    _tgBotCtrl.dispose();
    _vpnTextCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/auth/config');
      if (!mounted) return;
      setState(() {
        _otpEnabled = res['otp_enabled'] != false;
        _googleEnabled = res['google_enabled'] == true;
        _googleCidCtrl.text = '${res['google_client_id'] ?? ''}';
        _googleConfigured = res['google_configured'] == true || _googleCidCtrl.text.trim().isNotEmpty;
        _tgEnabled = res['telegram_enabled'] == true;
        _tgBotCtrl.text = '${res['telegram_bot_username'] ?? ''}';
        _vpnNoticeEnabled = res['vpn_notice_enabled'] != false;
        _vpnTextCtrl.text = '${res['vpn_notice_text'] ?? 'برای ورود سریع با حساب گوگل یا تلگرام، لطفاً قندشکن (VPN) خود را روشن کنید.'}';
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/auth/config', {
        'otp_enabled': _otpEnabled,
        'google_enabled': _googleEnabled,
        'google_client_id': _googleCidCtrl.text.trim(),
        'telegram_enabled': _tgEnabled,
        'telegram_bot_username': _tgBotCtrl.text.trim().replaceFirst('@', ''),
        'vpn_notice_enabled': _vpnNoticeEnabled,
        'vpn_notice_text': _vpnTextCtrl.text.trim(),
      });
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _googleConfigured = res['google_configured'] == true || _googleCidCtrl.text.trim().isNotEmpty;
      });
      karaToast(context, '${res['message'] ?? 'تنظیمات احراز هویت ذخیره شد ✅'}');
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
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
    final ink = c.textPrimary;
    final subInk = c.textSecondary;

    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Status Summary Strip
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.cardBorder),
          ),
          child: Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _statusPill('OTP', _otpEnabled, const Color(0xFF10B981)),
              _statusPill('گوگل', _googleEnabled && _googleConfigured, const Color(0xFFEA4335)),
              _statusPill('تلگرام', _tgEnabled && _tgBotCtrl.text.trim().isNotEmpty, const Color(0xFF2AABEE)),
              _statusPill('راهنمای قندشکن', _vpnNoticeEnabled, const Color(0xFFF59E0B)),
            ],
          ),
        ).animate().fadeIn(duration: 240.ms),

        const SizedBox(height: 12),

        // 1) OTP
        _providerCard(
          c: c,
          isDark: isDark,
          icon: Icons.sms_rounded,
          accent: const Color(0xFF10B981),
          title: 'ورود با کد یک‌بار مصرف (OTP)',
          subtitle: 'ارسال کد تأیید پیامکی به شماره موبایل کاربر',
          enabled: _otpEnabled,
          onToggle: (v) => setState(() => _otpEnabled = v),
        ),

        const SizedBox(height: 10),

        // 2) Google Sign-In
        _providerCard(
          c: c,
          isDark: isDark,
          icon: Icons.g_mobiledata_rounded,
          accent: const Color(0xFFEA4335),
          title: 'ورود با حساب گوگل (Google)',
          subtitle: _googleConfigured ? 'متصل و آماده ورود کاربران' : 'شناسه Web Client ID را وارد کنید',
          badge: _googleConfigured ? 'متصل ✓' : 'نیاز به تنظیم',
          badgeColor: _googleConfigured ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
          enabled: _googleEnabled,
          onToggle: (v) => setState(() => _googleEnabled = v),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: _googleCidCtrl,
                  onChanged: (_) => setState(() => _googleConfigured = _googleCidCtrl.text.trim().isNotEmpty),
                  style: TextStyle(fontFamily: 'Poppins', fontSize: 12.2, fontWeight: FontWeight.w600, color: ink),
                  decoration: _inp(c, 'Google Web Client ID', 'xxxx.apps.googleusercontent.com', Icons.key_rounded, const Color(0xFFEA4335)),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'نکته: در Google Cloud Console نوع OAuth 2.0 Web Client ID را ایجاد و دامنه وب‌پریویو را در Authorized JavaScript origins اضافه کنید.',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, height: 1.55, color: subInk),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // 3) Telegram Account Login
        _providerCard(
          c: c,
          isDark: isDark,
          icon: Icons.send_rounded,
          accent: const Color(0xFF2AABEE),
          title: 'ورود با حساب تلگرام',
          subtitle: 'اتصال سریع کاربر با اکانت تلگرام به پنل کارا',
          badge: _tgEnabled ? 'فعال ✓' : 'غیرفعال',
          badgeColor: _tgEnabled ? const Color(0xFF2AABEE) : const Color(0xFF64748B),
          enabled: _tgEnabled,
          onToggle: (v) => setState(() => _tgEnabled = v),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: _tgBotCtrl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(fontFamily: 'Poppins', fontSize: 12.8, fontWeight: FontWeight.w700, color: ink),
                  decoration: _inp(c, 'نام کاربری ربات (بدون @)', 'SpeedVipBot', Icons.smart_toy_rounded, const Color(0xFF2AABEE)),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'برای ورود مستقیم با یک لمس (OAuth رسمی تلگرام)، در @BotFather دستور /setdomain را برای ربات @${_tgBotCtrl.text.trim().isEmpty ? 'YourBot' : _tgBotCtrl.text.trim().replaceFirst('@', '')} بزنید و دامنه HTTPS اپ (مثلاً api.kara.hyperamlak.com) را ثبت کنید. نام، یوزرنیم و عکس پروفایل کاربر خودکار ذخیره می‌شود.',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, height: 1.55, color: subInk),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // 4) VPN Notice for Users on Login Screen
        _providerCard(
          c: c,
          isDark: isDark,
          icon: Icons.shield_rounded,
          accent: const Color(0xFFF59E0B),
          title: 'هشدار قندشکن در صفحه ورود',
          subtitle: 'یادآوری روشن کردن قندشکن برای ورود با گوگل یا تلگرام',
          enabled: _vpnNoticeEnabled,
          onToggle: (v) => setState(() => _vpnNoticeEnabled = v),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              TextField(
                controller: _vpnTextCtrl,
                maxLines: 2,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, color: ink, height: 1.5),
                decoration: _inp(c, 'متن پیام راهنمای کاربر', 'برای ورود با گوگل یا تلگرام قندشکن را روشن کنید...', Icons.info_outline_rounded, const Color(0xFFF59E0B)),
              ),
              if (_vpnNoticeEnabled && _vpnTextCtrl.text.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.vpn_lock_rounded, size: 17, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          _vpnTextCtrl.text.trim(),
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w700, color: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),
        KaraGlowPayButton(
          loading: _saving,
          icon: Icons.verified_user_rounded,
          colors: const [Color(0xFFFF6B00), Color(0xFFEA580C)],
          label: _saving ? 'در حال ذخیره و اعمال...' : 'ذخیره و اعمال فوری تنظیمات احراز هویت',
          onTap: _saving ? null : _save,
        ),
      ],
    );
  }

  Widget _providerCard({
    required KaraColors c,
    required bool isDark,
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required bool enabled,
    required ValueChanged<bool> onToggle,
    String? badge,
    Color? badgeColor,
    Widget? child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: enabled ? accent.withValues(alpha: 0.34) : c.cardBorder, width: enabled ? 1.15 : 1.0),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.035), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: accent, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w800, color: c.textPrimary),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: (badgeColor ?? accent).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(badge, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w800, color: badgeColor ?? accent)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: c.textSecondary)),
                  ],
                ),
              ),
              Switch(
                activeTrackColor: accent,
                value: enabled,
                onChanged: onToggle,
              ),
            ],
          ),
          if (child != null) child,
        ],
      ),
    );
  }

  Widget _statusPill(String label, bool active, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: (active ? color : const Color(0xFF94A3B8)).withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: (active ? color : const Color(0xFF94A3B8)).withValues(alpha: 0.30)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: active ? color : const Color(0xFF94A3B8)),
            ),
            const SizedBox(width: 5),
            Text(
              '$label: ${active ? 'فعال' : 'خاموش'}',
              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: active ? color : const Color(0xFF64748B)),
            ),
          ],
        ),
      );

  InputDecoration _inp(KaraColors c, String label, String hint, IconData icon, Color color) => InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, color: c.textSecondary),
        hintText: hint,
        hintStyle: TextStyle(fontFamily: 'Poppins', fontSize: 11.2, color: c.textSecondary.withValues(alpha: 0.6)),
        filled: true,
        fillColor: c.isDark ? c.surface : const Color(0xFFF8FAFC),
        prefixIcon: Icon(icon, size: 18, color: color),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: color, width: 1.4)),
      );
}
