import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';
import 'kara_email_admin.dart';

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
  bool _showGoogleGuide = false;
  bool _showTelegramGuide = false;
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
              const SizedBox(height: 10),
              // Collapsible Step-by-Step Google Setup Guide
              GestureDetector(
                onTap: () => setState(() => _showGoogleGuide = !_showGoogleGuide),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEA4335).withValues(alpha: isDark ? 0.14 : 0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEA4335).withValues(alpha: 0.30)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.menu_book_rounded, size: 17, color: Color(0xFFEA4335)),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'راهنمای کامل مرحله‌به‌مرحله فعال‌سازی ورود با گوگل',
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900, color: ink),
                        ),
                      ),
                      Icon(
                        _showGoogleGuide ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                        color: const Color(0xFFEA4335),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              if (_showGoogleGuide) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Quick Copy Active Origin & Redirect URI Pills (auto-generated from active domain)
                      Builder(builder: (_) {
                        final origin = context.read<AppProvider>().api.baseUrl.replaceAll(RegExp(r'/+$'), '');
                        Widget copyPill(String label, String value, String toastMsg, Color accent) => GestureDetector(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: value));
                                karaToast(context, toastMsg);
                              },
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: accent.withValues(alpha: 0.30)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Text(
                                        label,
                                        style: TextStyle(fontFamily: 'Poppins', fontSize: 9.2, fontWeight: FontWeight.w700, color: accent.withValues(alpha: 0.85)),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Icon(Icons.link_rounded, size: 15, color: accent),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Directionality(
                                            textDirection: TextDirection.ltr,
                                            child: Text(
                                              value,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontFamily: 'Poppins', fontSize: 10.6, fontWeight: FontWeight.w800, color: accent),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Icon(Icons.copy_rounded, size: 14, color: accent),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            copyPill('Authorized JavaScript origins', origin, 'آدرس Origin کپی شد.', const Color(0xFF4F46E5)),
                            copyPill('Authorized redirect URIs', '$origin/api/auth/google/callback', 'آدرس Redirect URI کپی شد.', const Color(0xFF0EA5E9)),
                          ],
                        );
                      }),
                      for (final st in [
                        (
                          icon: Icons.cloud_rounded,
                          color: const Color(0xFF0EA5E9),
                          title: '۱. ورود به Google Cloud Console',
                          desc: 'وارد console.cloud.google.com شوید و یک پروژه جدید بسازید یا پروژه فعلی را انتخاب کنید.',
                        ),
                        (
                          icon: Icons.public_rounded,
                          color: const Color(0xFF10B981),
                          title: '۲. تنظیم Audience روی External و Publish',
                          desc: 'در منوی Google Auth Platform → Audience گزینه MAKE EXTERNAL را بزنید و سپس روی PUBLISH APP کلیک کنید تا همه جیمیل‌ها بدون ارور org_internal وارد شوند.',
                        ),
                        (
                          icon: Icons.key_rounded,
                          color: const Color(0xFFEA4335),
                          title: '۳. ساخت Web Client ID و ثبت دامنه',
                          desc: 'در بخش Clients گزینه + Create Client → نوع Web application بسازید و دامنه بالا (بدون / آخر) را در Authorized JavaScript origins و آدرس دوم (با پسوند /api/auth/google/callback) را در Authorized redirect URIs ثبت کنید.',
                        ),
                        (
                          icon: Icons.contacts_rounded,
                          color: const Color(0xFFF59E0B),
                          title: '۴. فعال‌سازی People API (ضروری!)',
                          desc: 'در نوار جستجوی بالای کنسول عبارت People API را جستجو و Enable کنید؛ در غیر این صورت ورود گوگل روی نسخه وب با خطا متوقف می‌شود.',
                        ),
                        (
                          icon: Icons.verified_rounded,
                          color: const Color(0xFF7C3AED),
                          title: '۵. جایگذاری شناسه و ذخیره نهایی',
                          desc: 'کد ساخته‌شده (xxxx.apps.googleusercontent.com) را در کادر بالا وارد کنید، سوئیچ گوگل را روشن کنید و دکمه ذخیره را بزنید.',
                        ),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: st.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Icon(st.icon, size: 16, color: st.color),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(st.title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900, color: ink)),
                                    const SizedBox(height: 1),
                                    Text(st.desc, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.1, height: 1.5, color: subInk)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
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
              const SizedBox(height: 10),
              // Collapsible Step-by-Step Telegram OAuth Setup Guide
              GestureDetector(
                onTap: () => setState(() => _showTelegramGuide = !_showTelegramGuide),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2AABEE).withValues(alpha: isDark ? 0.14 : 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF2AABEE).withValues(alpha: 0.34)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.menu_book_rounded, size: 17, color: Color(0xFF2AABEE)),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'راهنمای کامل مرحله‌به‌مرحله فعال‌سازی ورود با تلگرام',
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900, color: ink),
                        ),
                      ),
                      Icon(
                        _showTelegramGuide ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                        color: const Color(0xFF2AABEE),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              if (_showTelegramGuide) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Quick-copy domain host & /setdomain pills
                      Builder(builder: (_) {
                        final rawBase = context.read<AppProvider>().api.baseUrl.replaceAll(RegExp(r'/+$'), '');
                        final host = Uri.tryParse(rawBase)?.host ?? rawBase.replaceFirst(RegExp(r'^https?://'), '');
                        return Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: GestureDetector(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: host));
                                  karaToast(context, 'دامنه برای BotFather کپی شد.');
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2AABEE).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFF2AABEE).withValues(alpha: 0.32)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.language_rounded, size: 15, color: Color(0xFF2AABEE)),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(host, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Poppins', fontSize: 10.2, fontWeight: FontWeight.w800, color: Color(0xFF0284C7))),
                                        ),
                                      ),
                                      const Icon(Icons.copy_rounded, size: 13, color: Color(0xFF2AABEE)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              flex: 2,
                              child: GestureDetector(
                                onTap: () {
                                  Clipboard.setData(const ClipboardData(text: '/setdomain'));
                                  karaToast(context, 'دستور /setdomain کپی شد.');
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF4F46E5).withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFF4F46E5).withValues(alpha: 0.30)),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text('/setdomain', style: TextStyle(fontFamily: 'Poppins', fontSize: 10.2, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5))),
                                      ),
                                      SizedBox(width: 4),
                                      Icon(Icons.copy_rounded, size: 13, color: Color(0xFF4F46E5)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                      for (final st in [
                        (
                          icon: Icons.smart_toy_rounded,
                          color: const Color(0xFF2AABEE),
                          title: '۱. ورود به @BotFather در تلگرام',
                          desc: 'ربات رسمی @BotFather را باز کنید و دستور /setdomain را ارسال کنید.',
                        ),
                        (
                          icon: Icons.touch_app_rounded,
                          color: const Color(0xFF4F46E5),
                          title: '۲. انتخاب ربات متصل به سرور',
                          desc: 'از لیست ربات‌ها، همان رباتی که توکن آن روی سرور کارا ثبت شده (مثلاً @${_tgBotCtrl.text.trim().isEmpty ? 'SpeedVipBot' : _tgBotCtrl.text.trim().replaceFirst('@', '')}) را انتخاب کنید.',
                        ),
                        (
                          icon: Icons.dns_rounded,
                          color: const Color(0xFF10B981),
                          title: '۳. ارسال دامنه HTTPS اپ (بدون https://)',
                          desc: 'دامنه نمایش‌داده‌شده در کپسول آبی بالا را کپی و برای BotFather ارسال کنید تا پیام Success دریافت کنید.',
                        ),
                        (
                          icon: Icons.verified_user_rounded,
                          color: const Color(0xFF7C3AED),
                          title: '۴. فعال‌سازی و ورود مستقیم با یک لمس',
                          desc: 'پس از ذخیره این بخش، کاربر با زدن دکمه «ورود با تلگرام» مستقیم به صفحه رسمی oauth.telegram.org منتقل می‌شود و نام، یوزرنیم و عکس پروفایل او خودکار ذخیره می‌گردد.',
                        ),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: st.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Icon(st.icon, size: 16, color: st.color),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(st.title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900, color: ink)),
                                    const SizedBox(height: 1),
                                    Text(st.desc, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.1, height: 1.5, color: subInk)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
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
        const KaraEmailAdminSection(),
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
