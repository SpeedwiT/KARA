import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import '../stay/iran_locations.dart';

/// Full-featured Address Book sheet for KaraPay.
/// Usable both from "کارا پی من" (manage addresses) and from Checkout (1-tap select).
class KaraPayAddressesSheet extends StatefulWidget {
  final ValueChanged<Map<String, dynamic>>? onPick;
  const KaraPayAddressesSheet({super.key, this.onPick});

  @override
  State<KaraPayAddressesSheet> createState() => _KaraPayAddressesSheetState();
}

class _KaraPayAddressesSheetState extends State<KaraPayAddressesSheet> {
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/shop/addresses');
      if (!mounted) return;
      final raw = (res['items'] as List?) ?? const [];
      setState(() => _items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList());
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در دریافت آدرس‌ها: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setDefault(Map<String, dynamic> a) async {
    try {
      await context.read<AppProvider>().api.post('/api/shop/addresses/${a['id']}/default', {});
      await _load();
      if (mounted) karaToast(context, 'آدرس پیش‌فرض تنظیم شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'خطا: $e', error: true);
    }
  }

  Future<void> _delete(Map<String, dynamic> a) async {
    try {
      await context.read<AppProvider>().api.post('/api/shop/addresses/${a['id']}/delete', {});
      await _load();
      if (mounted) karaToast(context, 'آدرس حذف شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در حذف: $e', error: true);
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? initial]) async {
    final labelCtrl = TextEditingController(text: '${initial?['label'] ?? 'منزل'}');
    final nameCtrl = TextEditingController(text: '${initial?['receiver_name'] ?? ''}');
    final phoneCtrl = TextEditingController(text: '${initial?['phone'] ?? ''}');
    final streetCtrl = TextEditingController(text: '${initial?['address'] ?? ''}');
    final plaqueCtrl = TextEditingController(text: '${initial?['plaque'] ?? ''}');
    final unitCtrl = TextEditingController(text: '${initial?['unit'] ?? ''}');
    final postalCtrl = TextEditingController(text: '${initial?['postal_code'] ?? ''}');
    String prov = '${initial?['province'] ?? 'تهران'}';
    if (!kIranProvinces.contains(prov)) prov = 'تهران';
    String city = '${initial?['city'] ?? 'تهران'}';
    bool isDefault = initial?['is_default'] == true;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final isDark = KaraColors.of(ctx).isDark;
          final cities = iranCitiesFor(prov);
          if (cities.isNotEmpty && !cities.contains(city)) city = cities.first;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.90),
              padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(99)))),
                    const SizedBox(height: 12),
                    Text(
                      initial == null ? 'ثبت آدرس تحویل جدید' : 'ویرایش آدرس تحویل',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      children: ['منزل', 'محل کار', 'فروشگاه', 'سایر'].map((l) => ChoiceChip(
                        label: Text(l, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w700)),
                        selected: labelCtrl.text == l,
                        onSelected: (_) => setS(() => labelCtrl.text = l),
                      )).toList(),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _inp(nameCtrl, 'نام و نام خانوادگی تحویل‌گیرنده *', isDark)),
                        const SizedBox(width: 8),
                        Expanded(child: _inp(phoneCtrl, 'شماره موبایل *', isDark, num: true)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: prov,
                            decoration: _dec('استان', isDark),
                            items: kIranProvinces.map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5)))).toList(),
                            onChanged: (v) {
                              if (v == null) return;
                              final cs = iranCitiesFor(v);
                              setS(() {
                                prov = v;
                                city = cs.isNotEmpty ? cs.first : v;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: cities.contains(city) ? city : null,
                            decoration: _dec('شهر', isDark),
                            items: cities.map((ci) => DropdownMenuItem(value: ci, child: Text(ci, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5)))).toList(),
                            onChanged: (v) {
                              if (v != null) setS(() => city = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _inp(streetCtrl, 'آدرس کامل (خیابان، کوچه، جزئیات) *', isDark, maxLines: 2),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _inp(plaqueCtrl, 'پلاک', isDark)),
                        const SizedBox(width: 8),
                        Expanded(child: _inp(unitCtrl, 'واحد', isDark)),
                        const SizedBox(width: 8),
                        Expanded(flex: 2, child: _inp(postalCtrl, 'کد پستی ۱۰ رقمی', isDark, num: true)),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('تنظیم به‌عنوان آدرس پیش‌فرض', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                      value: isDefault,
                      onChanged: (v) => setS(() => isDefault = v),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF6B00),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: saving
                            ? null
                            : () async {
                                if (nameCtrl.text.trim().isEmpty || streetCtrl.text.trim().isEmpty) {
                                  karaToast(context, 'نام تحویل‌گیرنده و آدرس کامل الزامی است.', error: true);
                                  return;
                                }
                                setS(() => saving = true);
                                try {
                                  await context.read<AppProvider>().api.post('/api/shop/addresses', {
                                    if (initial?['id'] != null) 'id': initial!['id'],
                                    'label': labelCtrl.text.trim().isEmpty ? 'منزل' : labelCtrl.text.trim(),
                                    'receiver_name': nameCtrl.text.trim(),
                                    'phone': phoneCtrl.text.trim(),
                                    'province': prov,
                                    'city': city,
                                    'address': streetCtrl.text.trim(),
                                    'plaque': plaqueCtrl.text.trim(),
                                    'unit': unitCtrl.text.trim(),
                                    'postal_code': postalCtrl.text.trim(),
                                    'is_default': isDefault,
                                  });
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  await _load();
                                  if (mounted) karaToast(context, 'آدرس با موفقیت ذخیره شد ✓');
                                } catch (e) {
                                  if (mounted) karaToast(context, 'خطا در ذخیره: $e', error: true);
                                } finally {
                                  if (ctx.mounted) setS(() => saving = false);
                                }
                              },
                        icon: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.verified_rounded, size: 19),
                        label: const Text('ذخیره آدرس', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _inp(TextEditingController c, String label, bool isDark, {bool num = false, int maxLines = 1}) => TextField(
        controller: c,
        maxLines: maxLines,
        keyboardType: num ? TextInputType.number : TextInputType.text,
        style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, color: isDark ? Colors.white : const Color(0xFF0F172A)),
        decoration: _dec(label, isDark),
      );

  InputDecoration _dec(String label, bool isDark) => InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFFF6B00), width: 1.4)),
      );

  @override
  Widget build(BuildContext context) {
    final isDark = KaraColors.of(context).isDark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on_rounded, color: Color(0xFFFF6B00), size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.onPick != null ? 'انتخاب آدرس تحویل' : 'دفترچه آدرس‌های من',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6B00), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)), padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8)),
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('آدرس جدید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: _loading
                  ? const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
                  : _items.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_location_alt_outlined, size: 46, color: isDark ? Colors.white38 : Colors.grey),
                              const SizedBox(height: 8),
                              Text('هنوز آدرسی ثبت نکرده‌اید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                              const SizedBox(height: 4),
                              Text('آدرس تحویل خود را ثبت کنید تا در خریدهای بعدی با یک لمس پر شود.', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, color: isDark ? Colors.white60 : const Color(0xFF64748B))),
                            ],
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: _items.length,
                          itemBuilder: (_, i) {
                            final a = _items[i];
                            final isDef = a['is_default'] == true;
                            return InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: widget.onPick != null
                                  ? () {
                                      widget.onPick!(a);
                                      Navigator.pop(context);
                                    }
                                  : null,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(13),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF131C31) : Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: isDef ? const Color(0xFFFF6B00) : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)), width: isDef ? 1.4 : 1),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(color: const Color(0xFFFF6B00).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                                          child: Text('${a['label'] ?? 'منزل'}', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFFF6B00))),
                                        ),
                                        if (isDef) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                                            child: const Text('پیش‌فرض', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
                                          ),
                                        ],
                                        const Spacer(),
                                        if (widget.onPick != null)
                                          const Text('انتخاب', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF10B981))),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text('${a['province'] ?? ''}، ${a['city'] ?? ''} — ${a['address'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                                    const SizedBox(height: 4),
                                    Text(
                                      'گیرنده: ${a['receiver_name'] ?? '-'} • ${faDigits('${a['phone'] ?? ''}')}${('${a['postal_code'] ?? ''}'.isNotEmpty) ? ' • کدپستی: ${faDigits('${a['postal_code']}')}' : ''}',
                                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        if (!isDef)
                                          TextButton(onPressed: () => _setDefault(a), child: const Text('پیش‌فرض شود', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2))),
                                        TextButton.icon(onPressed: () => _openEditor(a), icon: const Icon(Icons.edit_rounded, size: 15), label: const Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2))),
                                        TextButton.icon(onPressed: () => _delete(a), icon: const Icon(Icons.delete_outline_rounded, size: 15, color: Color(0xFFEF4444)), label: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: Color(0xFFEF4444)))),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
