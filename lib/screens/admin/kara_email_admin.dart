import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

/// Smart Email / SMTP settings section with two full modes:
/// 1) Gmail (App Password — fast, free, zero DNS required)
/// 2) Custom Branded Domain SMTP (Brevo / Resend / cPanel — noreply@domain.com)
/// Includes collapsible step-by-step setup guides and live Test Email verification.
class KaraEmailAdminSection extends StatefulWidget {
  const KaraEmailAdminSection({super.key});

  @override
  State<KaraEmailAdminSection> createState() => _KaraEmailAdminSectionState();
}

class _KaraEmailAdminSectionState extends State<KaraEmailAdminSection> {
  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  bool _enabled = false;
  String _mode = 'gmail'; // 'gmail' | 'custom'
  bool _hasPassword = false;
  bool _useSsl = true;
  bool _showGuide = false;

  final _hostCtrl = TextEditingController(text: 'smtp.gmail.com');
  final _portCtrl = TextEditingController(text: '465');
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _fromEmailCtrl = TextEditingController();
  final _fromNameCtrl = TextEditingController(text: 'سوپر اپلیکیشن کارا');
  final _testToCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    _fromEmailCtrl.dispose();
    _fromNameCtrl.dispose();
    _testToCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/email/config');
      if (!mounted) return;
      setState(() {
        _enabled = res['enabled'] == true;
        _mode = '${res['mode'] ?? 'gmail'}' == 'custom' ? 'custom' : 'gmail';
        _hostCtrl.text = '${res['host'] ?? 'smtp.gmail.com'}';
        _portCtrl.text = '${res['port'] ?? 465}';
        _useSsl = res['use_ssl'] != false;
        _userCtrl.text = '${res['username'] ?? ''}';
        _hasPassword = res['has_password'] == true;
        _fromEmailCtrl.text = '${res['from_email'] ?? ''}';
        _fromNameCtrl.text = '${res['from_name'] ?? 'سوپر اپلیکیشن کارا'}';
      });
    } catch (_) {} finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/email/config', {
        'enabled': _enabled,
        'mode': _mode,
        'host': _mode == 'gmail' ? 'smtp.gmail.com' : _hostCtrl.text.trim(),
        'port': int.tryParse(_portCtrl.text.trim()) ?? (_mode == 'gmail' ? 465 : 587),
        'use_ssl': _useSsl,
        'username': _userCtrl.text.trim(),
        'password': _passCtrl.text.trim(),
        'from_email': _fromEmailCtrl.text.trim(),
        'from_name': _fromNameCtrl.text.trim(),
      });
      if (!mounted) return;
      setState(() {
        _hasPassword = res['has_password'] == true;
        _passCtrl.clear();
      });
      karaToast(context, '${res['message'] ?? 'تنظیمات ایمیل ذخیره شد ✓'}');
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در ذخیره: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _sendTest() async {
    final to = _testToCtrl.text.trim();
    if (to.isEmpty || !to.contains('@')) {
      karaToast(context, 'آدرس ایمیل مقصد تست را وارد کنید.', error: true);
      return;
    }
    setState(() => _testing = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/email/test', {'to': to});
      if (!mounted) return;
      karaToast(context, '${res['message'] ?? 'ایمیل تستی ارسال شد ✓'}');
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در ارسال ایمیل تست: $e', error: true);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  void _copy(String txt, String label) {
    Clipboard.setData(ClipboardData(text: txt));
    karaToast(context, '$label کپی شد.');
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    const accent = Color(0xFF4F46E5);

    if (_loading) {
      return const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator()));
    }

    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131C31) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _enabled ? accent.withValues(alpha: 0.55) : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
          width: _enabled ? 1.3 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.mark_email_read_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'سرویس ایمیل و فراموشی رمز عبور (SMTP)',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.2, fontWeight: FontWeight.w900, color: c.textPrimary),
                    ),
                    Text(
                      _enabled ? 'فعال — ارسال آنی کد ۶ رقمی بازیابی رمز عبور' : 'غیرفعال — برای بازیابی رمز عبور ایمیلی روشن کنید',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _enabled,
                activeColor: accent,
                onChanged: (v) => setState(() => _enabled = v),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Mode Switcher: Gmail vs Branded Custom Domain
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                for (final m in [
                  (k: 'gmail', l: 'جیمیل (سریع و رایگان)', ic: Icons.mail_rounded),
                  (k: 'custom', l: 'برندسازی / دامنه اختصاصی', ic: Icons.domain_verification_rounded),
                ])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _mode = m.k;
                        if (m.k == 'gmail') {
                          _hostCtrl.text = 'smtp.gmail.com';
                          _portCtrl.text = '465';
                          _useSsl = true;
                        } else if (_hostCtrl.text == 'smtp.gmail.com') {
                          _hostCtrl.text = 'smtp-relay.brevo.com';
                          _portCtrl.text = '587';
                          _useSsl = false;
                        }
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          gradient: _mode == m.k ? const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]) : null,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(m.ic, size: 14.5, color: _mode == m.k ? Colors.white : c.textSecondary),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                m.l,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: _mode == m.k ? Colors.white : c.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Collapsible Step-by-step Setup Guide
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _showGuide = !_showGuide),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.menu_book_rounded, size: 17, color: accent),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _mode == 'gmail'
                          ? 'راهنمای کامل ۵ مرحله‌ای اتصال جیمیل (App Password)'
                          : 'راهنمای کامل ۵ مرحله‌ای ایمیل برندسازی با دامنه اختصاصی',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: isDark ? const Color(0xFFC7D2FE) : accent),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _showGuide ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.keyboard_arrow_down_rounded, color: accent),
                  ),
                ],
              ),
            ),
          ),
          if (_showGuide) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
              ),
              child: _mode == 'gmail'
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _guideStep(c, '۱', 'ورود به حساب Google', 'وارد myaccount.google.com → بخش Security شوید.'),
                        _guideStep(c, '۲', 'فعال‌سازی ۲ مرحله‌ای', 'گزینه 2-Step Verification را روشن کنید (الزامی برای App Password).'),
                        _guideStep(c, '۳', 'ساخت App Password', 'در نوار جستجوی حساب گوگل عبارت App passwords را بزنید و یک رمز ۱۶ کاراکتری بسازید.'),
                        _guideStep(c, '۴', 'وارد کردن در کارا', 'ایمیل جیمیل خود و رمز ۱۶ کاراکتری (بدون فاصله) را در کادرهای پایین وارد و ذخیره کنید.'),
                        _guideStep(c, '۵', 'تست آنی', 'با کادر «ارسال ایمیل تستی» پایین مطمئن شوید کد با موفقیت به اینباکس می‌رسد.'),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _guideStep(c, '۱', 'ثبت‌نام در Brevo یا Resend (یا ایمیل هاست)', 'سرویس Brevo رایگان تا ۳۰۰ ایمیل/روز دارد؛ دامنه kara.hyperamlak.com را در آن اضافه کنید.'),
                        _guideStep(c, '۲', 'ثبت رکوردهای DNS (SPF / DKIM)', 'رکوردهای TXT / CNAME داده‌شده توسط پنل ایمیل را در DNS دامنه ثبت کنید تا ایمیل به اسپم نرود.'),
                        _guideStep(c, '۳', 'تنظیم Host و Port', 'Host را مثل smtp-relay.brevo.com و Port را روی 587 (TLS) یا 465 (SSL) قرار دهید.'),
                        _guideStep(c, '۴', 'ایمیل برندسازی فرستنده', 'آدرس فرستنده را مثل noreply@kara.hyperamlak.com وارد کنید تا با نام کارا ارسال شود.'),
                        _guideStep(c, '۵', 'تست ارسال و تأیید اینباکس', 'ذخیره کنید و با دکمه «ارسال ایمیل تستی» تحویل به اینباکس را بررسی نمایید.'),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: [
                            ActionChip(
                              avatar: const Icon(Icons.copy_rounded, size: 13),
                              label: const Text('کپی smtp-relay.brevo.com', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8)),
                              onPressed: () => _copy('smtp-relay.brevo.com', 'آدرس SMTP'),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.copy_rounded, size: 13),
                              label: const Text('کپی noreply@kara.hyperamlak.com', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8)),
                              onPressed: () => _copy('noreply@kara.hyperamlak.com', 'ایمیل فرستنده'),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
          const SizedBox(height: 12),

          if (_mode == 'custom') ...[
            Row(
              children: [
                Expanded(flex: 2, child: _field(c, isDark, _hostCtrl, 'آدرس سرور SMTP (Host)', Icons.dns_rounded, ltr: true)),
                const SizedBox(width: 8),
                Expanded(child: _field(c, isDark, _portCtrl, 'پورت', Icons.numbers_rounded, ltr: true, num: true)),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('استفاده از SSL مستقیم (مناسب پورت 465)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w700, color: c.textPrimary)),
              value: _useSsl,
              onChanged: (v) => setState(() {
                _useSsl = v;
                _portCtrl.text = v ? '465' : '587';
              }),
            ),
          ],
          _field(c, isDark, _userCtrl, _mode == 'gmail' ? 'آدرس جیمیل فرستنده' : 'نام کاربری SMTP (Username)', Icons.alternate_email_rounded, ltr: true),
          const SizedBox(height: 8),
          _field(
            c,
            isDark,
            _passCtrl,
            _mode == 'gmail'
                ? (_hasPassword ? 'App Password (ذخیره شده — برای تغییر وارد کنید)' : 'App Password ۱۶ کاراکتری گوگل')
                : (_hasPassword ? 'رمز SMTP (ذخیره شده — برای تغییر وارد کنید)' : 'رمز عبور یا کلید API سرویس SMTP'),
            Icons.key_rounded,
            ltr: true,
            obscure: true,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _field(c, isDark, _fromNameCtrl, 'نام نمایشی فرستنده', Icons.badge_rounded)),
              if (_mode == 'custom') ...[
                const SizedBox(width: 8),
                Expanded(child: _field(c, isDark, _fromEmailCtrl, 'ایمیل برند (From)', Icons.outgoing_mail, ltr: true)),
              ],
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
              ),
              onPressed: _saving ? null : _save,
              icon: _saving ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_rounded, size: 18),
              label: Text(_saving ? 'در حال ذخیره...' : 'ذخیره تنظیمات ایمیل و SMTP', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900)),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          // Live Test Email Box
          Row(
            children: [
              Expanded(child: _field(c, isDark, _testToCtrl, 'ایمیل مقصد برای تست ارسال', Icons.send_rounded, ltr: true)),
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF10B981),
                    side: const BorderSide(color: Color(0xFF10B981)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _testing ? null : _sendTest,
                  icon: _testing ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.outgoing_mail, size: 17),
                  label: const Text('ارسال تست', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _guideStep(KaraColors c, String num, String title, String desc) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFF4F46E5), borderRadius: BorderRadius.circular(6)),
              child: Text(num, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  Text(desc, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: c.textSecondary, height: 1.45)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _field(KaraColors c, bool isDark, TextEditingController ctrl, String label, IconData icon, {bool ltr = false, bool num = false, bool obscure = false}) => TextField(
        controller: ctrl,
        obscureText: obscure,
        textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
        keyboardType: num ? TextInputType.number : TextInputType.text,
        style: TextStyle(fontFamily: ltr ? 'Poppins' : 'Shabnam', fontSize: 11.8, color: c.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary),
          prefixIcon: Icon(icon, size: 17, color: const Color(0xFF4F46E5)),
          filled: true,
          fillColor: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
          contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.4)),
        ),
      );
}
