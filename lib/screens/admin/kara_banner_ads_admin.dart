import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_media_layer.dart';
import '../../widgets/kara_kit.dart';

// =============================================================================
// پنل مدیریت پلن‌ها و درخواست‌های تبلیغات بنری کاربران (داخل بخش بنرهای صفحه اصلی)
// =============================================================================

Color _baaHex(String? raw, Color fallback) {
  final s = (raw ?? '').replaceAll('#', '').trim();
  if (s.length == 6) {
    final v = int.tryParse('FF$s', radix: 16);
    if (v != null) return Color(v);
  }
  return fallback;
}

class KaraBannerAdOrdersPanel extends StatefulWidget {
  final VoidCallback? onChanged;
  const KaraBannerAdOrdersPanel({super.key, this.onChanged});

  @override
  State<KaraBannerAdOrdersPanel> createState() => _KaraBannerAdOrdersPanelState();
}

class _KaraBannerAdOrdersPanelState extends State<KaraBannerAdOrdersPanel> {
  bool _loading = true;
  List<Map<String, dynamic>> _orders = [];
  String _filter = 'all';
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _load();
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && _orders.any((o) => o['status'] == 'active')) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/banner-ads/orders');
      if (!mounted) return;
      final raw = (res['items'] as List?) ?? const [];
      setState(() => _orders = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList());
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در دریافت درخواست‌ها: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _approve(Map<String, dynamic> o) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/banner-ads/orders/${o['id']}/approve', {});
      if (mounted) karaToast(context, 'تبلیغ تأیید و فوراً در صفحه اصلی منتشر شد ✓');
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در تأیید: $e', error: true);
    }
  }

  Future<void> _reject(Map<String, dynamic> o) async {
    final reasonCtrl = TextEditingController();
    bool refund = o['payment_method'] == 'wallet';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: const Color(0xFF0F172A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('رد درخواست تبلیغ بنری', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12),
                  decoration: InputDecoration(
                    hintText: 'دلیل رد را بنویسید (به کاربر نمایش داده می‌شود)...',
                    hintStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white38, fontSize: 11),
                    filled: true,
                    fillColor: const Color(0xFF1E293B),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                if (o['payment_method'] == 'wallet' && o['refunded'] != true) ...[
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: refund,
                    onChanged: (v) => setS(() => refund = v == true),
                    title: const Text('بازگشت خودکار مبلغ به کیف‌پول کاربر', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.2)),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white60))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('رد تبلیغ', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.post('/api/admin/banner-ads/orders/${o['id']}/reject', {
        'reason': reasonCtrl.text.trim().isEmpty ? 'مغایرت با قوانین تبلیغات کارا' : reasonCtrl.text.trim(),
        'refund': refund,
      });
      if (mounted) karaToast(context, 'درخواست رد شد.');
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در رد: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = KaraColors.of(context).isDark;
    final filtered = _filter == 'all' ? _orders : _orders.where((o) => o['status'] == _filter).toList();
    final pendingCnt = _orders.where((o) => o['status'] == 'pending_review').length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in [
                (k: 'all', l: 'همه (${faFormatInt(_orders.length)})'),
                (k: 'pending_review', l: 'در انتظار تأیید (${faFormatInt(pendingCnt)})'),
                (k: 'payment_review', l: 'بررسی فیش'),
                (k: 'active', l: 'فعال'),
                (k: 'expired', l: 'منقضی'),
                (k: 'rejected', l: 'رد شده'),
              ])
                ChoiceChip(
                  label: Text(f.l, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700)),
                  selected: _filter == f.k,
                  onSelected: (_) => setState(() => _filter = f.k),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF131C31) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
              ),
              child: Center(
                child: Text('درخواستی در این بخش وجود ندارد.', style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white60 : const Color(0xFF64748B), fontSize: 12.2)),
              ),
            )
          else
            ...filtered.map((o) {
              final b = (o['banner'] as Map?) ?? {};
              final st = '${o['status'] ?? ''}';
              final c1 = _baaHex(b['color']?.toString(), const Color(0xFF4C1D95));
              final c2 = _baaHex(b['color2']?.toString(), const Color(0xFF7C3AED));
              final (String stLabel, Color stColor) = switch (st) {
                'active' => ('فعال و لایو', const Color(0xFF10B981)),
                'pending_review' => ('در انتظار تأیید', const Color(0xFF0EA5E9)),
                'payment_review' => ('در انتظار تأیید فیش', const Color(0xFFF59E0B)),
                'expired' => ('منقضی شده', const Color(0xFFEF4444)),
                'rejected' => ('رد شده', const Color(0xFFEF4444)),
                _ => (st, Colors.grey),
              };
              final mediaUrl = '${b['media_url'] ?? ''}'.trim();
              final mediaType = '${b['media_type'] ?? 'none'}';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF131C31) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: stColor.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text('${o['code'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontSize: 11, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                        const SizedBox(width: 8),
                        Expanded(child: Text('${o['user_name'] ?? ''} • ${o['user_phone'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: isDark ? Colors.white60 : const Color(0xFF64748B)))),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: stColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
                          child: Text(stLabel, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: stColor)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 82,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(gradient: LinearGradient(colors: [c1, c2]), borderRadius: BorderRadius.circular(13)),
                      child: Stack(
                        children: [
                          if (mediaUrl.isNotEmpty && mediaType != 'none')
                            KaraBannerMediaLayer(
                              url: context.read<AppProvider>().resolveMediaUrl(mediaUrl),
                              mediaType: mediaType,
                              fitMode: '${b['media_fit'] ?? 'contain_blur'}',
                              animMode: 'none',
                              opacity: (num.tryParse('${b['media_opacity'] ?? 0.78}') ?? 0.78).toDouble(),
                              progress: 0,
                            ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('${b['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
                                if ('${b['subtitle'] ?? ''}'.isNotEmpty)
                                  Text('${b['subtitle']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10.2)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text('پلن: ${o['plan_title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                        Text('مبلغ: ${faFormatInt(int.tryParse('${o['price'] ?? 0}') ?? 0)} تومان', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF8B5CF6))),
                        Text('پرداخت: ${o['payment_method'] == 'card' ? 'کارت‌به‌کارت' : 'کیف پول'}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: isDark ? Colors.white60 : const Color(0xFF64748B))),
                      ],
                    ),
                    if (st == 'pending_review' || st == 'active') ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (st == 'pending_review')
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
                                onPressed: () => _approve(o),
                                icon: const Icon(Icons.verified_rounded, size: 17),
                                label: const Text('تأیید و انتشار', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900)),
                              ),
                            ),
                          if (st == 'pending_review') const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFEF4444), side: const BorderSide(color: Color(0xFFEF4444)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
                              onPressed: () => _reject(o),
                              icon: const Icon(Icons.gpp_bad_rounded, size: 17),
                              label: const Text('رد تبلیغ', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class KaraBannerAdPlansPanel extends StatefulWidget {
  const KaraBannerAdPlansPanel({super.key});

  @override
  State<KaraBannerAdPlansPanel> createState() => _KaraBannerAdPlansPanelState();
}

class _KaraBannerAdPlansPanelState extends State<KaraBannerAdPlansPanel> {
  bool _loading = true;
  bool _enabled = true;
  bool _autoApprove = false;
  List<Map<String, dynamic>> _plans = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/banner-ads/plans');
      if (!mounted) return;
      final raw = (res['items'] as List?) ?? const [];
      setState(() {
        _enabled = res['enabled'] != false;
        _autoApprove = res['auto_approve'] == true;
        _plans = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      });
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در دریافت پلن‌ها: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSettings({bool? enabled, bool? autoApprove}) async {
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/banner-ads/plans/settings', {
        if (enabled != null) 'enabled': enabled,
        if (autoApprove != null) 'auto_approve': autoApprove,
      });
      if (!mounted) return;
      setState(() {
        _enabled = res['enabled'] != false;
        _autoApprove = res['auto_approve'] == true;
      });
      karaToast(context, 'تنظیمات ذخیره شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'خطا: $e', error: true);
    }
  }

  Future<void> _deletePlan(Map<String, dynamic> p) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/banner-ads/plans/${p['id']}/delete', {});
      await _load();
      if (mounted) karaToast(context, 'پلن حذف شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در حذف: $e', error: true);
    }
  }

  Future<void> _openPlanEditor([Map<String, dynamic>? initial]) async {
    final titleCtrl = TextEditingController(text: '${initial?['title'] ?? ''}');
    final descCtrl = TextEditingController(text: '${initial?['description'] ?? ''}');
    final badgeCtrl = TextEditingController(text: '${initial?['badge'] ?? ''}');
    final valCtrl = TextEditingController(text: '${initial?['duration_value'] ?? 7}');
    final priceCtrl = TextEditingController(text: '${initial?['price'] ?? 0}');
    String unit = '${initial?['duration_unit'] ?? 'days'}';
    bool allowVideo = initial?['allow_video'] != false;
    bool active = initial?['active'] != false;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
            decoration: const BoxDecoration(
              color: Color(0xFF0F172A),
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(initial == null ? 'افزودن پلن تبلیغاتی جدید' : 'ویرایش پلن تبلیغاتی', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 12),
                  _inp(titleCtrl, 'عنوان پلن (مثلاً تبلیغ ۱ ماهه)'),
                  const SizedBox(height: 8),
                  _inp(descCtrl, 'توضیحات کوتاه'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _inp(badgeCtrl, 'برچسب (مثلاً محبوب)')),
                      const SizedBox(width: 8),
                      Expanded(child: _inp(priceCtrl, 'مبلغ (تومان)', num: true)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _inp(valCtrl, 'مدت (عدد)', num: true)),
                      const SizedBox(width: 8),
                      ChoiceChip(label: const Text('روزانه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11)), selected: unit == 'days', onSelected: (_) => setS(() => unit = 'days')),
                      const SizedBox(width: 6),
                      ChoiceChip(label: const Text('ماهه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11)), selected: unit == 'months', onSelected: (_) => setS(() => unit = 'months')),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('اجازه آپلود ویدیو در این پلن', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12)),
                    value: allowVideo,
                    onChanged: (v) => setS(() => allowVideo = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('پلن فعال و قابل خرید', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12)),
                    value: active,
                    onChanged: (v) => setS(() => active = v),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7C3AED), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                      onPressed: saving
                          ? null
                          : () async {
                              if (titleCtrl.text.trim().isEmpty) return;
                              setS(() => saving = true);
                              try {
                                await context.read<AppProvider>().api.post('/api/admin/banner-ads/plans', {
                                  if (initial?['id'] != null) 'id': initial!['id'],
                                  'title': titleCtrl.text.trim(),
                                  'description': descCtrl.text.trim(),
                                  'badge': badgeCtrl.text.trim(),
                                  'duration_unit': unit,
                                  'duration_value': int.tryParse(valCtrl.text.trim()) ?? 1,
                                  'price': int.tryParse(priceCtrl.text.replaceAll(',', '').trim()) ?? 0,
                                  'allow_video': allowVideo,
                                  'active': active,
                                  'sort_order': initial?['sort_order'] ?? _plans.length,
                                });
                                if (ctx.mounted) Navigator.pop(ctx);
                                await _load();
                                if (mounted) karaToast(context, 'پلن ذخیره شد ✓');
                              } catch (e) {
                                if (mounted) karaToast(context, 'خطا در ذخیره: $e', error: true);
                              } finally {
                                if (ctx.mounted) setS(() => saving = false);
                              }
                            },
                      child: saving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('ذخیره پلن', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _inp(TextEditingController c, String label, {bool num = false}) {
    return TextField(
      controller: c,
      keyboardType: num ? TextInputType.number : TextInputType.text,
      style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 11),
        filled: true,
        fillColor: const Color(0xFF1E293B),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = KaraColors.of(context).isDark;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF131C31) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('فعال بودن بخش تبلیغات کاربران', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                  value: _enabled,
                  onChanged: (v) => _saveSettings(enabled: v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('انتشار خودکار پس از پرداخت (بدون نیاز به تأیید)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                  value: _autoApprove,
                  onChanged: (v) => _saveSettings(autoApprove: v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6B00), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: () => _openPlanEditor(),
              icon: const Icon(Icons.add_circle_rounded, size: 19),
              label: const Text('افزودن پلن روزانه یا ماهه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, fontWeight: FontWeight.w900)),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
          else
            ..._plans.map((p) {
              final unit = '${p['duration_unit'] ?? 'days'}';
              final dval = int.tryParse('${p['duration_value'] ?? 1}') ?? 1;
              final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF131C31) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: (p['active'] != false ? const Color(0xFF8B5CF6) : Colors.grey).withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${p['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                          const SizedBox(height: 3),
                          Text('${faFormatInt(dval)} ${unit == 'months' ? 'ماه' : 'روز'} • ${faFormatInt(price)} تومان • ${p['allow_video'] != false ? 'عکس+ویدیو' : 'فقط عکس'}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: isDark ? Colors.white60 : const Color(0xFF64748B))),
                        ],
                      ),
                    ),
                    IconButton(onPressed: () => _openPlanEditor(p), icon: const Icon(Icons.edit_rounded, color: Color(0xFF0284C7), size: 20)),
                    IconButton(onPressed: () => _deletePlan(p), icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20)),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
