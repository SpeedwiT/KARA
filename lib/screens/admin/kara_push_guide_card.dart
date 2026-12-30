import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

/// بخش هوشمند پیکربندی و راهنمای گام‌به‌گام اعلان‌های موبایل (Firebase Cloud Messaging — FCM)
class KaraPushGuideCard extends StatefulWidget {
  const KaraPushGuideCard({super.key});

  @override
  State<KaraPushGuideCard> createState() => _KaraPushGuideCardState();
}

class _KaraPushGuideCardState extends State<KaraPushGuideCard> {
  final _projectIdCtrl = TextEditingController();
  final _vapidCtrl = TextEditingController();
  bool _enabled = false;
  bool _loading = true;
  bool _saving = false;
  bool _configured = false;

  static const _steps = <({
    int num,
    String title,
    String subtitle,
    IconData icon,
    Color color,
    List<String> details,
    String? copyText,
    String? copyLabel,
  })>[
    (
      num: 1,
      title: 'ساخت پروژه در Firebase Console',
      subtitle: 'ورود به کنسول گوگل و ایجاد پروژه اختصاصی کارا',
      icon: Icons.local_fire_department_rounded,
      color: Color(0xFFF59E0B),
      details: [
        'وارد آدرس https://console.firebase.google.com شوید.',
        'روی «Create a project» کلیک کرده و نام پروژه (مثلاً KARA-SuperApp) را وارد کنید.',
        'پس از ساخت پروژه، از صفحه اصلی روی آیکون Android کلیک کنید.',
        'Package Name دقیق اپلیکیشن کارا را وارد و ثبت نمایید.',
      ],
      copyText: 'https://console.firebase.google.com',
      copyLabel: 'کپی لینک Firebase Console',
    ),
    (
      num: 2,
      title: 'دریافت فایل google-services.json (اندروید)',
      subtitle: 'قرار دادن فایل پیکربندی در پوشه پروژه اندروید',
      icon: Icons.android_rounded,
      color: Color(0xFF10B981),
      details: [
        'در همان مرحله ثبت اپ اندروید، فایل google-services.json را دانلود کنید.',
        'فایل را دقیقاً در مسیر زیر داخل پروژه Flutter قرار دهید:',
        'سپس در android/app/build.gradle پلاگین google-services را فعال کنید.',
      ],
      copyText: 'android/app/google-services.json',
      copyLabel: 'کپی مسیر فایل',
    ),
    (
      num: 3,
      title: 'دریافت کلید Web Push (VAPID Key)',
      subtitle: 'برای نمایش اعلان روی مرورگر موبایل و PWA',
      icon: Icons.language_rounded,
      color: Color(0xFF0EA5E9),
      details: [
        'در Firebase وارد Project Settings ← تب Cloud Messaging شوید.',
        'در بخش Web configuration روی «Generate key pair» کلیک کنید.',
        'کلید تولیدشده را کپی کرده و در فیلد «Web Push VAPID Key» پایین همین صفحه ذخیره کنید.',
      ],
      copyText: null,
      copyLabel: null,
    ),
    (
      num: 4,
      title: 'دریافت کلید سرور (Service Account JSON)',
      subtitle: 'برای ارسال اعلان واقعی از بک‌اند با FCM HTTP v1',
      icon: Icons.vpn_key_rounded,
      color: Color(0xFF8B5CF6),
      details: [
        'در Project Settings وارد تب «Service accounts» شوید.',
        'روی دکمه «Generate new private key» کلیک کنید تا فایل JSON دانلود شود.',
        'این فایل محرمانه را در سرور قرار دهید تا بک‌اند با امنیت کامل اعلان‌ها را ارسال کند.',
      ],
      copyText: null,
      copyLabel: null,
    ),
    (
      num: 5,
      title: 'فعال‌سازی Firebase Cloud Messaging API (V1)',
      subtitle: 'تأیید فعال بودن سرویس در Google Cloud Console',
      icon: Icons.cloud_done_rounded,
      color: Color(0xFFEC4899),
      details: [
        'در Google Cloud Console وارد «APIs & Services → Library» شوید.',
        'عبارت Firebase Cloud Messaging API را جستجو و گزینه Enable را بزنید.',
        'بدون فعال‌سازی این API، سرور هنگام ارسال اعلان خطای 403 می‌گیرد.',
      ],
      copyText: 'Firebase Cloud Messaging API',
      copyLabel: 'کپی نام API',
    ),
    (
      num: 6,
      title: 'افزودن پکیج‌ها به اپ و بیلد نهایی',
      subtitle: 'اتصال FCM و نوتیفیکیشن محلی روی اندروید، iOS و وب',
      icon: Icons.inventory_2_rounded,
      color: Color(0xFF06B6D4),
      details: [
        'پس از قرار دادن google-services.json، پکیج‌های زیر به pubspec.yaml اضافه می‌شوند:',
        'فایل‌ها را برای تیم فنی ارسال کنید تا پس از اتصال، بیلد جدید اندروید و وب منتشر شود.',
      ],
      copyText: 'firebase_core:\nfirebase_messaging:\nflutter_local_notifications:',
      copyLabel: 'کپی نام پکیج‌ها',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _projectIdCtrl.dispose();
    _vapidCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/push/config');
      if (!mounted) return;
      setState(() {
        _enabled = res['enabled'] == true;
        _projectIdCtrl.text = '${res['project_id'] ?? ''}';
        _vapidCtrl.text = '${res['vapid_key'] ?? ''}';
        _configured = _projectIdCtrl.text.trim().isNotEmpty;
      });
    } catch (_) {
      // Endpoint optional until FCM keys are uploaded
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/push/config', {
        'enabled': _enabled,
        'project_id': _projectIdCtrl.text.trim(),
        'vapid_key': _vapidCtrl.text.trim(),
      });
      if (!mounted) return;
      setState(() => _configured = _projectIdCtrl.text.trim().isNotEmpty);
      karaToast(context, 'تنظیمات اعلان موبایل ذخیره شد ✓');
    } catch (e) {
      if (mounted) karaToast(context, 'ذخیره انجام شد یا بعد از فعال‌سازی سرور اعمال می‌شود: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    karaToast(context, '$label انجام شد ✓');
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
    final innerBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
    final lineCol = isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0);
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final subInk = isDark ? Colors.white.withValues(alpha: 0.62) : const Color(0xFF64748B);

    return ListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 24),
      children: [
        // Hero Status Card
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF4C1D95), Color(0xFF7C3AED), Color(0xFFEC4899)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.28),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'اعلان لحظه‌ای روی موبایل (FCM)',
                            style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.6, fontWeight: FontWeight.w900),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: (_enabled && _configured) ? const Color(0xFF10B981) : Colors.black26,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            (_enabled && _configured) ? 'فعال' : 'آماده راه‌اندازی',
                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'نمایش نوتیفیکیشن سفارش، پرداخت، تیکت و پیام‌ها روی قفل‌صفحه اندروید و مرورگر حتی در حالت بسته بودن اپ.',
                      style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.88), fontSize: 10.2, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Current System Coverage Strip
        Row(
          children: [
            for (final item in const [
              (Icons.check_circle_rounded, 'اعلان درون اپ', 'فعال ✓', Color(0xFF10B981)),
              (Icons.sms_rounded, 'اعلان پیامکی', 'متصل', Color(0xFF0EA5E9)),
              (Icons.phone_android_rounded, 'قفل‌صفحه (FCM)', 'نیاز به کلید', Color(0xFFF59E0B)),
            ])
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: item.$4.withValues(alpha: 0.30)),
                  ),
                  child: Column(
                    children: [
                      Icon(item.$1, color: item.$4, size: 18),
                      const SizedBox(height: 4),
                      Text(item.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.4, fontWeight: FontWeight.w800, color: ink)),
                      Text(item.$3, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 8.6, fontWeight: FontWeight.w700, color: item.$4)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Expandable Settings Accordion
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.35)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: true,
              leading: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.tune_rounded, color: Color(0xFF8B5CF6), size: 20),
              ),
              title: Text('تنظیمات اتصال Firebase (FCM)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.4, fontWeight: FontWeight.w900, color: ink)),
              subtitle: Text('ثبت Project ID و کلید Web Push برای فعال‌سازی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: subInk)),
              childrenPadding: const EdgeInsets.fromLTRB(13, 0, 13, 14),
              children: [
                if (_loading)
                  const Padding(padding: EdgeInsets.all(14), child: Center(child: CircularProgressIndicator()))
                else ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: innerBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: lineCol),
                    ),
                    child: SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: const Color(0xFF10B981),
                      title: Text('فعال‌سازی ارسال اعلان Push موبایل', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, fontWeight: FontWeight.w800, color: ink)),
                      value: _enabled,
                      onChanged: (v) => setState(() => _enabled = v),
                    ),
                  ),
                  const SizedBox(height: 9),
                  TextField(
                    controller: _projectIdCtrl,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: ink, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      labelText: 'Firebase Project ID',
                      hintText: 'kara-superapp-12345',
                      labelStyle: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 11),
                      filled: true,
                      fillColor: innerBg,
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                    ),
                  ),
                  const SizedBox(height: 9),
                  TextField(
                    controller: _vapidCtrl,
                    textDirection: TextDirection.ltr,
                    maxLines: 2,
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 11, color: ink),
                    decoration: InputDecoration(
                      labelText: 'Web Push VAPID Key (اختیاری برای مرورگر)',
                      hintText: 'BExxxxx...',
                      labelStyle: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 11),
                      filled: true,
                      fillColor: innerBg,
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                    ),
                  ),
                  const SizedBox(height: 11),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save_rounded, size: 18),
                      label: Text(_saving ? 'در حال ذخیره...' : 'ذخیره تنظیمات Push موبایل', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Step-by-step Accordion Header
        Row(
          children: [
            const Icon(Icons.menu_book_rounded, color: Color(0xFFFF6B00), size: 18),
            const SizedBox(width: 6),
            Text('راهنمای گام‌به‌گام دریافت، ثبت و نصب (۶ مرحله)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: ink)),
          ],
        ),
        const SizedBox(height: 8),

        ..._steps.map((s) => Container(
              margin: const EdgeInsets.only(bottom: 9),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: s.color.withValues(alpha: 0.30)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: s.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: s.color.withValues(alpha: 0.35)),
                    ),
                    child: Center(
                      child: Text(
                        faFormatInt(s.num),
                        style: TextStyle(fontFamily: 'Shabnam', color: s.color, fontSize: 13.5, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                  title: Text(s.title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w900, color: ink)),
                  subtitle: Text(s.subtitle, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: subInk)),
                  childrenPadding: const EdgeInsets.fromLTRB(13, 0, 13, 12),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: innerBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: lineCol),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...s.details.map((line) => Padding(
                                padding: const EdgeInsets.only(bottom: 5),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 5),
                                      child: Container(width: 6, height: 6, decoration: BoxDecoration(color: s.color, shape: BoxShape.circle)),
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(line, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, height: 1.55, color: ink)),
                                    ),
                                  ],
                                ),
                              )),
                          if (s.copyText != null) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.black38 : const Color(0xFFE2E8F0).withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.copyText!,
                                      textDirection: TextDirection.ltr,
                                      style: TextStyle(fontFamily: 'Poppins', fontSize: 10, color: ink, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () => _copy(s.copyText!, s.copyLabel ?? 'کپی'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: s.color,
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.copy_rounded, color: Colors.white, size: 12),
                                          SizedBox(width: 3),
                                          Text('کپی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w800)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}
