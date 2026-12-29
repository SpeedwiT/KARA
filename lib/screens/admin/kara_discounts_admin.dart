import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

const _kDiscScopes = <({String key, String label, IconData icon})>[
  (key: 'all', label: 'همه بخش‌ها', icon: Icons.apps_rounded),
  (key: 'shop', label: 'کارا پی', icon: Icons.shopping_bag_rounded),
  (key: 'virtual', label: 'محصولات مجازی', icon: Icons.view_in_ar_rounded),
  (key: 'stay', label: 'اقامتگاه‌ها', icon: Icons.villa_rounded),
  (key: 'banner_ads', label: 'تبلیغات بنری', icon: Icons.campaign_rounded),
  (key: 'vpn', label: 'قندشکن', icon: Icons.shield_rounded),
];

class KaraDiscountsAdminTab extends StatefulWidget {
  const KaraDiscountsAdminTab({super.key});

  @override
  State<KaraDiscountsAdminTab> createState() => _KaraDiscountsAdminTabState();
}

class _KaraDiscountsAdminTabState extends State<KaraDiscountsAdminTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/discounts');
      if (!mounted) return;
      final raw = (res['items'] as List?) ?? const [];
      setState(() => _items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList());
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در دریافت کدهای تخفیف: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle(Map<String, dynamic> item, bool v) async {
    final copy = Map<String, dynamic>.from(item);
    copy['active'] = v;
    try {
      await context.read<AppProvider>().api.post('/api/admin/discounts', copy);
      await _load();
    } catch (e) {
      if (mounted) karaToast(context, 'خطا: $e', error: true);
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: const Color(0xFF0F172A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('حذف کد تخفیف', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
          content: Text('آیا از حذف کد «${item['code']}» مطمئن هستید؟', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 12.2)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white60))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.post('/api/admin/discounts/${item['id']}/delete', {});
      await _load();
      if (mounted) karaToast(context, 'کد تخفیف حذف شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در حذف: $e', error: true);
    }
  }

  String _randomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = math.Random();
    return 'KARA-${List.generate(5, (_) => chars[r.nextInt(chars.length)]).join()}';
  }

  Future<void> _openEditor([Map<String, dynamic>? initial]) async {
    final codeCtrl = TextEditingController(text: '${initial?['code'] ?? ''}');
    final titleCtrl = TextEditingController(text: '${initial?['title'] ?? ''}');
    final valCtrl = TextEditingController(text: initial != null ? '${initial['value'] ?? ''}' : '');
    final maxCapCtrl = TextEditingController(text: (initial != null && (int.tryParse('${initial['max_discount'] ?? 0}') ?? 0) > 0) ? '${initial['max_discount']}' : '');
    final minOrderCtrl = TextEditingController(text: (initial != null && (int.tryParse('${initial['min_amount'] ?? 0}') ?? 0) > 0) ? '${initial['min_amount']}' : '');
    final maxUsesCtrl = TextEditingController(text: (initial != null && (int.tryParse('${initial['max_uses'] ?? 0}') ?? 0) > 0) ? '${initial['max_uses']}' : '');
    final daysCtrl = TextEditingController(text: (initial != null && (int.tryParse('${initial['valid_days'] ?? 0}') ?? 0) > 0) ? '${initial['valid_days']}' : '');
    String kind = '${initial?['kind'] ?? 'percent'}';
    String scope = '${initial?['scope'] ?? 'all'}';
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
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.90),
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
            decoration: const BoxDecoration(
              color: Color(0xFF0F172A),
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFEC4899)]),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.local_offer_rounded, color: Colors.white, size: 21),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          initial == null ? 'ثبت کد تخفیف هوشمند' : 'ویرایش کد تخفیف ${initial['code']}',
                          style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900),
                        ),
                      ),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, color: Colors.white60)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: codeCtrl,
                          textDirection: TextDirection.ltr,
                          textCapitalization: TextCapitalization.characters,
                          style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                          decoration: _dec('کد تخفیف (مثلاً KARA20)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFC4B5FD),
                            side: const BorderSide(color: Color(0xFF8B5CF6)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => setS(() => codeCtrl.text = _randomCode()),
                          icon: const Icon(Icons.auto_fix_high_rounded, size: 17),
                          label: const Text('تصادفی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: titleCtrl,
                    style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
                    decoration: _dec('عنوان / توضیح کوتاه (اختیاری)'),
                  ),
                  const SizedBox(height: 12),
                  // Percent vs Fixed
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(13)),
                    child: Row(
                      children: [
                        for (final m in [
                          (k: 'percent', l: 'درصدی (٪)', ic: Icons.percent_rounded),
                          (k: 'fixed', l: 'مبلغ ثابت (تومان)', ic: Icons.payments_rounded),
                        ])
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setS(() => kind = m.k),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(vertical: 9),
                                decoration: BoxDecoration(
                                  gradient: kind == m.k ? const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFEC4899)]) : null,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(m.ic, size: 15, color: kind == m.k ? Colors.white : Colors.white60),
                                    const SizedBox(width: 5),
                                    Text(m.l, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800, color: kind == m.k ? Colors.white : Colors.white70)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: valCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800),
                          decoration: _dec(kind == 'percent' ? 'درصد تخفیف (۱ تا ۱۰۰)' : 'مبلغ تخفیف (تومان)'),
                        ),
                      ),
                      if (kind == 'percent') ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: maxCapCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
                            decoration: _dec('سقف تخفیف تومان (اختیاری)'),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: maxUsesCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
                          decoration: _dec('تعداد استفاده (خالی=نامحدود)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: daysCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
                          decoration: _dec('اعتبار به روز (خالی=نامحدود)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: minOrderCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
                    decoration: _dec('حداقل مبلغ سفارش به تومان (اختیاری)'),
                  ),
                  const SizedBox(height: 12),
                  const Text('قابل استفاده در بخش:', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _kDiscScopes.map((sc) {
                      final sel = scope == sc.key;
                      return ChoiceChip(
                        avatar: Icon(sc.icon, size: 14, color: sel ? Colors.white : Colors.white70),
                        label: Text(sc.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: sel ? Colors.white : Colors.white70)),
                        selected: sel,
                        selectedColor: const Color(0xFF7C3AED),
                        backgroundColor: const Color(0xFF1E293B),
                        onSelected: (_) => setS(() => scope = sc.key),
                      );
                    }).toList(),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('کد تخفیف فعال و قابل استفاده', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12)),
                    value: active,
                    onChanged: (v) => setS(() => active = v),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: saving
                          ? null
                          : () async {
                              final cText = codeCtrl.text.trim().toUpperCase();
                              final vNum = int.tryParse(valCtrl.text.replaceAll(',', '').trim()) ?? 0;
                              if (cText.isEmpty || vNum <= 0) {
                                karaToast(context, 'کد و مقدار تخفیف الزامی است.', error: true);
                                return;
                              }
                              setS(() => saving = true);
                              try {
                                await context.read<AppProvider>().api.post('/api/admin/discounts', {
                                  if (initial?['id'] != null) 'id': initial!['id'],
                                  'code': cText,
                                  'title': titleCtrl.text.trim(),
                                  'kind': kind,
                                  'value': vNum,
                                  'max_discount': int.tryParse(maxCapCtrl.text.replaceAll(',', '').trim()) ?? 0,
                                  'min_amount': int.tryParse(minOrderCtrl.text.replaceAll(',', '').trim()) ?? 0,
                                  'max_uses': int.tryParse(maxUsesCtrl.text.replaceAll(',', '').trim()) ?? 0,
                                  'valid_days': int.tryParse(daysCtrl.text.replaceAll(',', '').trim()) ?? 0,
                                  'scope': scope,
                                  'active': active,
                                });
                                if (ctx.mounted) Navigator.pop(ctx);
                                await _load();
                                if (mounted) karaToast(context, 'کد تخفیف ذخیره شد ✓');
                              } catch (e) {
                                if (mounted) karaToast(context, 'خطا در ذخیره: $e', error: true);
                              } finally {
                                if (ctx.mounted) setS(() => saving = false);
                              }
                            },
                      icon: saving
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.verified_rounded, size: 19),
                      label: const Text('ذخیره و فعال‌سازی کد تخفیف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900)),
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

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 10.8),
        filled: true,
        fillColor: const Color(0xFF1E293B),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      );

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final activeCnt = _items.where((e) => e['active'] != false && e['expired'] != true).length;
    final totalUses = _items.fold<int>(0, (s, e) => s + (int.tryParse('${e['used_count'] ?? 0}') ?? 0));
    final totalSaved = _items.fold<int>(0, (s, e) => s + (int.tryParse('${e['total_saved'] ?? 0}') ?? 0));
    final filtered = _filter == 'all'
        ? _items
        : (_filter == 'active'
            ? _items.where((e) => e['active'] != false && e['expired'] != true).toList()
            : _items.where((e) => e['active'] == false || e['expired'] == true).toList());

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        children: [
          // Hero KPI Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF4C1D95), Color(0xFFEC4899)], begin: Alignment.topRight, end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: const Color(0xFFEC4899).withValues(alpha: 0.30), blurRadius: 18, offset: const Offset(0, 7))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.local_offer_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مدیریت کدهای تخفیف', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                          Text('درصدی یا مبلغ ثابت • سقف استفاده • اعتبار زمانی هوشمند', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10.2)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _kpi('کل کدها', faFormatInt(_items.length), Colors.white),
                    const SizedBox(width: 6),
                    _kpi('فعال', faFormatInt(activeCnt), const Color(0xFF86EFAC)),
                    const SizedBox(width: 6),
                    _kpi('استفاده‌شده', faFormatInt(totalUses), const Color(0xFFFDE68A)),
                    const SizedBox(width: 6),
                    _kpi('تخفیف (ت)', faFormatInt(totalSaved), Colors.white),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B00),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add_circle_rounded, size: 20),
              label: const Text('ساخت کد تخفیف جدید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.2, fontWeight: FontWeight.w900)),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: [
              for (final f in [('all', 'همه'), ('active', 'فعال'), ('inactive', 'غیرفعال / منقضی')])
                ChoiceChip(
                  label: Text(f.$2, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w700)),
                  selected: _filter == f.$1,
                  onSelected: (_) => setState(() => _filter = f.$1),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
              child: Center(child: Text('کد تخفیفی در این بخش ثبت نشده است.', style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary))),
            )
          else
            ...filtered.map((item) {
              final isPct = item['kind'] == 'percent';
              final val = int.tryParse('${item['value'] ?? 0}') ?? 0;
              final used = int.tryParse('${item['used_count'] ?? 0}') ?? 0;
              final maxUses = int.tryParse('${item['max_uses'] ?? 0}') ?? 0;
              final isActive = item['active'] != false && item['expired'] != true;
              final scopeMeta = _kDiscScopes.firstWhere((s) => s.key == '${item['scope'] ?? 'all'}', orElse: () => _kDiscScopes.first);
              final ratio = maxUses > 0 ? (used / maxUses).clamp(0.0, 1.0) : 0.0;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF131C31) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: (isActive ? const Color(0xFF8B5CF6) : Colors.grey).withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF7C3AED).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.45)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${item['code']}', style: const TextStyle(fontFamily: 'Poppins', fontSize: 12.5, fontWeight: FontWeight.w900, color: Color(0xFF8B5CF6))),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: '${item['code']}'));
                                  karaToast(context, 'کد کپی شد.');
                                },
                                child: const Icon(Icons.copy_rounded, size: 14, color: Color(0xFF8B5CF6)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFF43F5E)]),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            isPct ? '${faFormatInt(val)}٪' : '${faFormatInt(val)} ت',
                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10.2, fontWeight: FontWeight.w900),
                          ),
                        ),
                        const Spacer(),
                        Switch(value: isActive, activeColor: const Color(0xFF10B981), onChanged: (v) => _toggle(item, v)),
                      ],
                    ),
                    if ('${item['title'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('${item['title']}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _chip(scopeMeta.icon, scopeMeta.label, const Color(0xFF0EA5E9), isDark),
                        _chip(Icons.confirmation_number_rounded, maxUses > 0 ? '${faFormatInt(used)} از ${faFormatInt(maxUses)}' : '${faFormatInt(used)} (نامحدود)', const Color(0xFF10B981), isDark),
                        if ((int.tryParse('${item['min_amount'] ?? 0}') ?? 0) > 0)
                          _chip(Icons.shopping_cart_rounded, 'حداقل ${faFormatInt(int.tryParse('${item['min_amount']}') ?? 0)} ت', const Color(0xFFF59E0B), isDark),
                        if (item['expired'] == true)
                          _chip(Icons.timer_off_rounded, 'منقضی شده', const Color(0xFFEF4444), isDark),
                      ],
                    ),
                    if (maxUses > 0) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 5,
                          backgroundColor: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                          color: ratio >= 1.0 ? const Color(0xFFEF4444) : const Color(0xFF8B5CF6),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(onPressed: () => _openEditor(item), icon: const Icon(Icons.edit_rounded, size: 16), label: const Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800))),
                        TextButton.icon(onPressed: () => _delete(item), icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Color(0xFFEF4444)), label: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: Color(0xFFEF4444), fontWeight: FontWeight.w800))),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _kpi(String label, String val, Color col) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(11)),
          child: Column(
            children: [
              Text(val, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', color: col, fontSize: 12.5, fontWeight: FontWeight.w900)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 9.2)),
            ],
          ),
        ),
      );

  Widget _chip(IconData ic, String l, Color col, bool isDark) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
        decoration: BoxDecoration(color: col.withValues(alpha: isDark ? 0.16 : 0.10), borderRadius: BorderRadius.circular(8), border: Border.all(color: col.withValues(alpha: 0.3))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ic, size: 12, color: col),
          const SizedBox(width: 4),
          Text(l, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF0F172A))),
        ]),
      );
}
