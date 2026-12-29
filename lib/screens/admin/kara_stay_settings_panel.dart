import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';
import '../stay/stay_data.dart';

/// پنل اختصاصی تنظیمات رزرو اقامتگاه + مدیریت هوشمند نوار دسته‌بندی‌ها و مقاصد پرطرفدار.
class KaraStaySettingsPanel extends StatefulWidget {
  const KaraStaySettingsPanel({super.key});

  @override
  State<KaraStaySettingsPanel> createState() => _KaraStaySettingsPanelState();
}

class _KaraStaySettingsPanelState extends State<KaraStaySettingsPanel> {
  static const _colorPresets = <Color>[
    Color(0xFFF59E0B),
    Color(0xFF0EA5E9),
    Color(0xFFEC4899),
    Color(0xFF10B981),
    Color(0xFF06B6D4),
    Color(0xFFFF6B00),
    Color(0xFF8B5CF6),
    Color(0xFFEF4444),
  ];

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
  bool _savingShowcase = false;
  bool _showCatsEditor = false;
  bool _showDestsEditor = false;

  List<Map<String, dynamic>> _cats = [];
  List<Map<String, dynamic>> _dests = [];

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

  List<Map<String, dynamic>> _defaultCats() => [
        for (final cat in kStayCategories)
          {
            'key': cat.key,
            'label': cat.label,
            'icon': kStayIconOptions.firstWhere((o) => o.icon == cat.icon, orElse: () => kStayIconOptions.first).key,
            'color': stayColorToHex(cat.color),
            'is_tag': cat.isTag,
          },
      ];

  List<Map<String, dynamic>> _defaultDests() => [
        for (final d in kStayDestinations)
          {
            'city': d.city,
            'subtitle': d.subtitle,
            'asset_path': d.assetPath,
            'image_url': '',
            'icon': kStayIconOptions.firstWhere((o) => o.icon == d.icon, orElse: () => kStayIconOptions.first).key,
            'color': stayColorToHex(d.start),
          },
      ];

  Future<void> _load() async {
    final api = context.read<AppProvider>().api;
    try {
      final res = await api.adminSettings();
      final s = (res['settings'] as Map?)?.cast<String, dynamic>() ?? res;
      Map<String, dynamic> sc = {};
      try {
        sc = await api.get('/api/stays/showcase');
      } catch (_) {}
      final rawCats = sc['categories'];
      final rawDests = sc['destinations'];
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
        _cats = (rawCats is List && rawCats.isNotEmpty)
            ? rawCats.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : _defaultCats();
        _dests = (rawDests is List && rawDests.isNotEmpty)
            ? rawDests.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : _defaultDests();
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

  Future<void> _saveShowcase() async {
    setState(() => _savingShowcase = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/stays/showcase', {
        'categories': _cats,
        'destinations': _dests,
      });
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      karaToast(context, 'نوار دسته‌بندی‌ها و مقاصد پرطرفدار ذخیره شد ✅');
    } catch (_) {
      if (mounted) karaToast(context, 'ذخیره ویترین اقامتگاه ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _savingShowcase = false);
    }
  }

  void _openCatEditor([int? index]) {
    final existing = index != null ? _cats[index] : null;
    final labelCtrl = TextEditingController(text: '${existing?['label'] ?? ''}');
    final keyCtrl = TextEditingController(text: '${existing?['key'] ?? ''}');
    String selIcon = '${existing?['icon'] ?? 'cabin'}';
    Color selColor = stayColorFromHex('${existing?['color'] ?? '#F59E0B'}', const Color(0xFFF59E0B));
    bool isTag = existing?['is_tag'] == true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final c = KaraColors.of(ctx);
          return Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 18),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: c.cardBorder),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 12),
                  Text(
                    index == null ? 'افزودن دسته‌بندی جدید' : 'ویرایش دسته‌بندی',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.2, fontWeight: FontWeight.w900, color: c.textPrimary),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: labelCtrl,
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, color: c.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'نام نمایشی (مثلاً: خوش‌منظره)',
                      labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary),
                      filled: true,
                      fillColor: c.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: keyCtrl,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 12.5, color: c.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'کلید انگلیسی فیلتر (اختیاری)',
                      labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary),
                      hintText: 'مثلاً: cottage یا special',
                      filled: true,
                      fillColor: c.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: isTag,
                    activeTrackColor: selColor,
                    onChanged: (v) => setS(() => isTag = v),
                    title: Text('فیلتر از نوع برچسب (Tag)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    subtitle: Text('برای مواردی مثل «رزرو فوری» یا «خوش‌منظره» فعال کنید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: c.textSecondary)),
                  ),
                  const SizedBox(height: 8),
                  Text('انتخاب رنگ آیکون:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final col in _colorPresets)
                        GestureDetector(
                          onTap: () => setS(() => selColor = col),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: col,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selColor.toARGB32() == col.toARGB32() ? c.textPrimary : Colors.transparent,
                                width: 2.4,
                              ),
                            ),
                            child: selColor.toARGB32() == col.toARGB32()
                                ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                                : null,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('انتخاب آیکون (۲۴ آیکون متنوع):', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: kStayIconOptions.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 6,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 6,
                    ),
                    itemBuilder: (_, i) {
                      final opt = kStayIconOptions[i];
                      final active = selIcon == opt.key;
                      return GestureDetector(
                        onTap: () => setS(() => selIcon = opt.key),
                        child: Container(
                          decoration: BoxDecoration(
                            color: active ? selColor.withValues(alpha: 0.18) : c.surface,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: active ? selColor : c.cardBorder, width: active ? 1.5 : 0.9),
                          ),
                          child: Icon(opt.icon, size: 20, color: active ? selColor : c.textSecondary),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () {
                      final lbl = labelCtrl.text.trim();
                      if (lbl.isEmpty) return;
                      final item = <String, dynamic>{
                        'key': keyCtrl.text.trim().isNotEmpty ? keyCtrl.text.trim() : lbl,
                        'label': lbl,
                        'icon': selIcon,
                        'color': stayColorToHex(selColor),
                        'is_tag': isTag,
                      };
                      setState(() {
                        if (index == null) {
                          _cats.add(item);
                        } else {
                          _cats[index] = item;
                        }
                      });
                      Navigator.of(ctx).pop();
                    },
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(index == null ? 'افزودن به نوار' : 'ذخیره تغییر', style: const TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800)),
                    style: FilledButton.styleFrom(
                      backgroundColor: selColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openDestEditor([int? index]) {
    final existing = index != null ? _dests[index] : null;
    final cityCtrl = TextEditingController(text: '${existing?['city'] ?? ''}');
    final subCtrl = TextEditingController(text: '${existing?['subtitle'] ?? 'اجاره ویلا در'}');
    String assetPath = '${existing?['asset_path'] ?? ''}';
    String imageUrl = '${existing?['image_url'] ?? ''}';
    Color selColor = stayColorFromHex('${existing?['color'] ?? '#0EA5E9'}');
    bool uploading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final c = KaraColors.of(ctx);
          final app = context.read<AppProvider>();
          return Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 18),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: c.cardBorder),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 12),
                  Text(
                    index == null ? 'افزودن شهر / مقصد پرطرفدار' : 'ویرایش مقصد گردشگری',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.2, fontWeight: FontWeight.w900, color: c.textPrimary),
                  ),
                  const SizedBox(height: 12),
                  // Live Preview Card
                  Container(
                    height: 132,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.cardBorder),
                      gradient: LinearGradient(colors: [selColor, selColor.withValues(alpha: 0.7)]),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (imageUrl.isNotEmpty)
                          Image.network(app.resolveMediaUrl(imageUrl), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())
                        else if (assetPath.isNotEmpty)
                          Image.asset(assetPath, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Color(0xBB0F172A)],
                            ),
                          ),
                        ),
                        Positioned(
                          right: 14,
                          bottom: 12,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(subCtrl.text.trim().isEmpty ? 'اجاره ویلا در' : subCtrl.text.trim(), style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: Colors.white70)),
                              Text(cityCtrl.text.trim().isEmpty ? 'نام شهر' : cityCtrl.text.trim(), style: const TextStyle(fontFamily: 'Shabnam', fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: uploading
                        ? null
                        : () async {
                            final picker = ImagePicker();
                            final x = await picker.pickImage(source: ImageSource.gallery, imageQuality: 86);
                            if (x == null) return;
                            setS(() => uploading = true);
                            try {
                              final bytes = await x.readAsBytes();
                              final res = await app.api.uploadBytes('/api/admin/virtual/upload-file', 'file', bytes, filename: x.name.isNotEmpty ? x.name : 'city.jpg');
                              final url = '${res['url'] ?? ''}'.trim();
                              if (url.isNotEmpty) {
                                setS(() {
                                  imageUrl = url;
                                  assetPath = '';
                                });
                              }
                            } catch (_) {
                              if (mounted) karaToast(context, 'آپلود عکس شهر ناموفق بود.', error: true);
                            } finally {
                              setS(() => uploading = false);
                            }
                          },
                    icon: uploading
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.add_photo_alternate_rounded, size: 19),
                    label: Text(uploading ? 'در حال آپلود عکس...' : 'انتخاب عکس گردشگری شهر از گالری', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: cityCtrl,
                    onChanged: (_) => setS(() {}),
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, color: c.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'نام شهر (مثلاً: اصفهان)',
                      labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary),
                      filled: true,
                      fillColor: c.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: subCtrl,
                    onChanged: (_) => setS(() {}),
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, color: c.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'متن کوتاه روی عکس (مثلاً: اجاره ویلا در)',
                      labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary),
                      filled: true,
                      fillColor: c.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () {
                      final city = cityCtrl.text.trim();
                      if (city.isEmpty) return;
                      final item = <String, dynamic>{
                        'city': city,
                        'subtitle': subCtrl.text.trim().isEmpty ? 'اجاره ویلا در' : subCtrl.text.trim(),
                        'image_url': imageUrl,
                        'asset_path': assetPath,
                        'icon': 'location_city',
                        'color': stayColorToHex(selColor),
                      };
                      setState(() {
                        if (index == null) {
                          _dests.add(item);
                        } else {
                          _dests[index] = item;
                        }
                      });
                      Navigator.of(ctx).pop();
                    },
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(index == null ? 'افزودن مقصد' : 'ذخیره تغییر', style: const TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800)),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0EA5E9),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final app = context.read<AppProvider>();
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
        ).animate(delay: 40.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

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
        ).animate(delay: 70.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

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
        ).animate(delay: 100.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        KaraGlowPayButton(
          loading: _saving,
          icon: Icons.verified_rounded,
          colors: const [Color(0xFFEC4899), Color(0xFFFF6B00)],
          label: _saving ? 'در حال ذخیره...' : 'ذخیره و اعمال فوری تنظیمات اقامتگاه',
          onTap: _saving ? null : _save,
        ),

        const SizedBox(height: 16),

        // 5) Editable Category Strip (خوش‌منظره، کلبه سوئیسی، ...)
        _card(
          c,
          title: 'نوار دسته‌بندی‌ها (${_cats.length})',
          icon: Icons.category_rounded,
          color: const Color(0xFF10B981),
          trailing: IconButton(
            icon: Icon(_showCatsEditor ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: c.textSecondary),
            onPressed: () => setState(() => _showCatsEditor = !_showCatsEditor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'افزودن، ویرایش، حذف و انتخاب آیکون (۲۴ آیکون) برای نوار بالای صفحه اقامتگاه‌ها',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary),
              ),
              if (_showCatsEditor) ...[
                const SizedBox(height: 10),
                for (int i = 0; i < _cats.length; i++)
                  Builder(builder: (_) {
                    final cat = _cats[i];
                    final col = stayColorFromHex('${cat['color'] ?? '#F59E0B'}', const Color(0xFFF59E0B));
                    return Container(
                      margin: const EdgeInsets.only(bottom: 7),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(color: col.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                            child: Icon(stayIconFromKey('${cat['icon'] ?? 'cabin'}'), color: col, size: 19),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text('${cat['label'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          ),
                          IconButton(icon: Icon(Icons.edit_rounded, size: 18, color: c.primary), onPressed: () => _openCatEditor(i)),
                          IconButton(
                            icon: Icon(Icons.delete_outline_rounded, size: 18, color: c.danger),
                            onPressed: () => setState(() => _cats.removeAt(i)),
                          ),
                        ],
                      ),
                    );
                  }),
                OutlinedButton.icon(
                  onPressed: () => _openCatEditor(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('افزودن دسته‌بندی جدید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w800)),
                ),
              ],
            ],
          ),
        ),

        // 6) Editable Popular Destinations (رامسر، رشت، تهران، ...)
        _card(
          c,
          title: 'مقاصد پرطرفدار (${_dests.length})',
          icon: Icons.location_city_rounded,
          color: const Color(0xFF0EA5E9),
          trailing: IconButton(
            icon: Icon(_showDestsEditor ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: c.textSecondary),
            onPressed: () => setState(() => _showDestsEditor = !_showDestsEditor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تعریف شهرهای گردشگری جدید به همراه عکس اختصاصی از گالری',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary),
              ),
              if (_showDestsEditor) ...[
                const SizedBox(height: 10),
                for (int i = 0; i < _dests.length; i++)
                  Builder(builder: (_) {
                    final d = _dests[i];
                    final imgUrl = '${d['image_url'] ?? ''}'.trim();
                    final asset = '${d['asset_path'] ?? ''}'.trim();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: imgUrl.isNotEmpty
                                  ? Image.network(app.resolveMediaUrl(imgUrl), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.location_city_rounded))
                                  : (asset.isNotEmpty
                                      ? Image.asset(asset, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.location_city_rounded))
                                      : const Icon(Icons.location_city_rounded)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${d['city'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                Text('${d['subtitle'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                              ],
                            ),
                          ),
                          IconButton(icon: Icon(Icons.edit_rounded, size: 18, color: c.primary), onPressed: () => _openDestEditor(i)),
                          IconButton(
                            icon: Icon(Icons.delete_outline_rounded, size: 18, color: c.danger),
                            onPressed: () => setState(() => _dests.removeAt(i)),
                          ),
                        ],
                      ),
                    );
                  }),
                OutlinedButton.icon(
                  onPressed: () => _openDestEditor(),
                  icon: const Icon(Icons.add_location_alt_rounded, size: 18),
                  label: const Text('افزودن شهر جدید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w800)),
                ),
              ],
            ],
          ),
        ),

        if (_showCatsEditor || _showDestsEditor) ...[
          const SizedBox(height: 4),
          KaraGlowPayButton(
            loading: _savingShowcase,
            icon: Icons.save_rounded,
            colors: const [Color(0xFF0EA5E9), Color(0xFF10B981)],
            label: _savingShowcase ? 'در حال ذخیره...' : 'ذخیره دسته‌بندی‌ها و مقاصد پرطرفدار',
            onTap: _savingShowcase ? null : _saveShowcase,
          ),
        ],
      ],
    );
  }

  Widget _card(KaraColors c, {required String title, required IconData icon, required Color color, required Widget child, Widget? trailing}) => Container(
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
                Expanded(child: Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary))),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 10),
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
