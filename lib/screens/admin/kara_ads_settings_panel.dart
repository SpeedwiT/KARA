import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

/// پنل اختصاصی و مرتب تنظیمات آگهی‌ها / دیوار + تعرفه هوشمند هر دسته و نردبان.
class KaraAdsSettingsPanel extends StatefulWidget {
  const KaraAdsSettingsPanel({super.key});

  @override
  State<KaraAdsSettingsPanel> createState() => _KaraAdsSettingsPanelState();
}

class _KaraAdsSettingsPanelState extends State<KaraAdsSettingsPanel> {
  final _feeCtrl = TextEditingController(text: '0');
  final _vipFeeCtrl = TextEditingController(text: '50000');
  final _bumpFeeCtrl = TextEditingController(text: '20000');
  final _expireDaysCtrl = TextEditingController(text: '30');
  final _minPhotosCtrl = TextEditingController(text: '1');
  final _maxPhotosCtrl = TextEditingController(text: '10');

  static const _catList = <({String key, String label, IconData icon, Color color})>[
    (key: 'real_estate', label: 'املاک', icon: Icons.home_work_rounded, color: Color(0xFF0EA5E9)),
    (key: 'vehicles', label: 'وسایل نقلیه', icon: Icons.directions_car_rounded, color: Color(0xFF6366F1)),
    (key: 'digital', label: 'کالای دیجیتال', icon: Icons.devices_rounded, color: Color(0xFF8B5CF6)),
    (key: 'home', label: 'خانه و آشپزخانه', icon: Icons.chair_rounded, color: Color(0xFF14B8A6)),
    (key: 'services', label: 'خدمات', icon: Icons.handyman_rounded, color: Color(0xFF10B981)),
    (key: 'jobs', label: 'استخدام', icon: Icons.work_rounded, color: Color(0xFFF59E0B)),
  ];
  final Map<String, TextEditingController> _catCtrls = {};

  bool _enabled = true;
  bool _autoApprove = false;
  bool _feeEnabled = false;
  bool _bumpEnabled = true;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final c in _catList) {
      _catCtrls[c.key] = TextEditingController(text: '');
    }
    _load();
  }

  @override
  void dispose() {
    _feeCtrl.dispose();
    _vipFeeCtrl.dispose();
    _bumpFeeCtrl.dispose();
    _expireDaysCtrl.dispose();
    _minPhotosCtrl.dispose();
    _maxPhotosCtrl.dispose();
    for (final ctrl in _catCtrls.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final api = context.read<AppProvider>().api;
    try {
      final res = await api.adminSettings();
      final s = (res['settings'] as Map?)?.cast<String, dynamic>() ?? res;
      Map<String, dynamic> pr = {};
      try {
        pr = await api.get('/api/classifieds/pricing');
      } catch (_) {}
      final catFees = (pr['category_fees'] as Map?)?.cast<String, dynamic>() ?? {};
      if (!mounted) return;
      setState(() {
        _enabled = s['kara_classifieds_enabled'] != false;
        _autoApprove = s['kara_classifieds_auto_approve'] == true;
        _bumpEnabled = pr['bump_enabled'] != null
            ? pr['bump_enabled'] == true
            : s['kara_classifieds_bump_enabled'] != false;
        _feeEnabled = pr['fee_enabled'] == true;
        _feeCtrl.text = '${pr['default_fee'] ?? s['kara_classified_fee'] ?? 0}';
        _vipFeeCtrl.text = '${pr['vip_fee'] ?? s['kara_classified_vip_fee'] ?? 50000}';
        _bumpFeeCtrl.text = '${pr['bump_fee'] ?? s['kara_classified_bump_fee'] ?? 20000}';
        _expireDaysCtrl.text = '${s['kara_classified_expire_days'] ?? 30}';
        _minPhotosCtrl.text = '${s['kara_classified_min_photos'] ?? 1}';
        _maxPhotosCtrl.text = '${s['kara_classified_max_photos'] ?? 10}';
        for (final cat in _catList) {
          final v = catFees[cat.key];
          _catCtrls[cat.key]!.text = (v != null && (int.tryParse('$v') ?? 0) > 0) ? '$v' : '';
        }
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final api = context.read<AppProvider>().api;
    try {
      int p(TextEditingController c, int def) => int.tryParse(c.text.replaceAll(',', '').trim()) ?? def;
      final minP = p(_minPhotosCtrl, 1).clamp(1, 20);
      final maxP = p(_maxPhotosCtrl, 10).clamp(minP, 20);
      final catFees = <String, int>{};
      for (final cat in _catList) {
        final raw = _catCtrls[cat.key]!.text.replaceAll(',', '').trim();
        if (raw.isNotEmpty) {
          catFees[cat.key] = int.tryParse(raw) ?? 0;
        }
      }
      await api.adminSaveSettings({
        'kara_classifieds_enabled': _enabled,
        'kara_classifieds_auto_approve': _autoApprove,
        'kara_classifieds_bump_enabled': _bumpEnabled,
        'kara_classified_fee': _feeEnabled ? p(_feeCtrl, 0) : 0,
        'kara_classified_vip_fee': p(_vipFeeCtrl, 50000),
        'kara_classified_bump_fee': p(_bumpFeeCtrl, 20000),
        'kara_classified_expire_days': p(_expireDaysCtrl, 30).clamp(1, 365),
        'kara_classified_min_photos': minP,
        'kara_classified_max_photos': maxP,
      });
      await api.post('/api/classifieds/pricing', {
        'fee_enabled': _feeEnabled,
        'default_fee': p(_feeCtrl, 0),
        'vip_fee': p(_vipFeeCtrl, 50000),
        'bump_enabled': _bumpEnabled,
        'bump_fee': p(_bumpFeeCtrl, 20000),
        'category_fees': catFees,
      });
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      karaToast(context, 'تنظیمات و تعرفه دسته‌های آگهی ذخیره و اعمال شد ✅');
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
      key: const ValueKey('ads_settings_panel'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      physics: const BouncingScrollPhysics(),
      children: [
        // 1) Status & Publishing
        _card(
          c,
          title: 'وضعیت و انتشار آگهی‌ها',
          icon: Icons.storefront_rounded,
          color: const Color(0xFFF59E0B),
          child: Column(
            children: [
              _switchRow(c, 'فعال بودن بازار آگهی‌ها', 'نمایش بخش آگهی‌ها و امکان ثبت آگهی جدید برای کاربران', _enabled, const Color(0xFF10B981), (v) => setState(() => _enabled = v)),
              Divider(color: c.cardBorder.withValues(alpha: 0.7), height: 14),
              _switchRow(c, 'تأیید خودکار آگهی‌ها', 'انتشار مستقیم آگهی بدون نیاز به بررسی دستی مدیر', _autoApprove, const Color(0xFF0EA5E9), (v) => setState(() => _autoApprove = v)),
              Divider(color: c.cardBorder.withValues(alpha: 0.7), height: 14),
              _switchRow(c, 'قابلیت نردبان کردن آگهی', 'امکان انتخاب نردبان هنگام ثبت آگهی توسط کاربر', _bumpEnabled, const Color(0xFFF59E0B), (v) => setState(() => _bumpEnabled = v)),
            ],
          ),
        ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        // 2) Per-Category Ad Registration Fees
        _card(
          c,
          title: 'هزینه ثبت آگهی (به تفکیک دسته)',
          icon: Icons.payments_rounded,
          color: const Color(0xFF10B981),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _switchRow(
                c,
                'فعال بودن هزینه ثبت آگهی',
                'در صورت خاموش بودن، ثبت آگهی برای همه دسته‌ها رایگان است',
                _feeEnabled,
                const Color(0xFF10B981),
                (v) => setState(() => _feeEnabled = v),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _numField(c, isDark, 'تعرفه پیش‌فرض (تومان)', _feeCtrl, '0', Icons.receipt_rounded, const Color(0xFF10B981))),
                  const SizedBox(width: 10),
                  Expanded(child: _numField(c, isDark, 'هزینه نردبان (تومان)', _bumpFeeCtrl, '20000', Icons.arrow_upward_rounded, const Color(0xFF0EA5E9))),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                child: !_feeEnabled
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 12),
                          Text(
                            'تعرفه اختصاصی هر دسته (خالی = همان تعرفه پیش‌فرض):',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w700, color: c.textSecondary),
                          ),
                          const SizedBox(height: 8),
                          for (int i = 0; i < _catList.length; i += 2) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: _numField(
                                    c,
                                    isDark,
                                    _catList[i].label,
                                    _catCtrls[_catList[i].key]!,
                                    'پیش‌فرض',
                                    _catList[i].icon,
                                    _catList[i].color,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: i + 1 < _catList.length
                                      ? _numField(
                                          c,
                                          isDark,
                                          _catList[i + 1].label,
                                          _catCtrls[_catList[i + 1].key]!,
                                          'پیش‌فرض',
                                          _catList[i + 1].icon,
                                          _catList[i + 1].color,
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
              ),
              const SizedBox(height: 6),
              _numField(c, isDark, 'هزینه آگهی ویژه VIP (تومان)', _vipFeeCtrl, '50000', Icons.workspace_premium_rounded, const Color(0xFFF59E0B)),
            ],
          ),
        ).animate(delay: 50.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        // 3) Expiration & Photos
        _card(
          c,
          title: 'مدت اعتبار و محدودیت تصاویر',
          icon: Icons.photo_library_rounded,
          color: const Color(0xFF8B5CF6),
          child: Column(
            children: [
              _numField(c, isDark, 'مدت اعتبار آگهی (روز)', _expireDaysCtrl, '30', Icons.calendar_today_rounded, const Color(0xFF8B5CF6)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _numField(c, isDark, 'حداقل تصویر', _minPhotosCtrl, '1', Icons.image_outlined, const Color(0xFF6366F1))),
                  const SizedBox(width: 10),
                  Expanded(child: _numField(c, isDark, 'حداکثر تصویر', _maxPhotosCtrl, '10', Icons.collections_rounded, const Color(0xFFEC4899))),
                ],
              ),
            ],
          ),
        ).animate(delay: 90.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        const SizedBox(height: 6),
        KaraGlowPayButton(
          loading: _saving,
          icon: Icons.verified_rounded,
          colors: const [Color(0xFFF59E0B), Color(0xFFFF6B00)],
          label: _saving ? 'در حال ذخیره...' : 'ذخیره و اعمال فوری تنظیمات آگهی‌ها',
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
        keyboardType: TextInputType.number,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        style: TextStyle(fontFamily: 'Poppins', fontSize: 12.8, fontWeight: FontWeight.w800, color: c.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary),
          hintText: hint,
          filled: true,
          fillColor: isDark ? c.surface : const Color(0xFFF8FAFC),
          prefixIcon: Icon(icon, size: 16, color: accent),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: accent, width: 1.4)),
        ),
      );
}
