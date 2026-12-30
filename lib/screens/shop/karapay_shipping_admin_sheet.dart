import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

IconData karaShipIcon(String? key) {
  switch ((key ?? '').toLowerCase()) {
    case 'tipax':
      return Icons.local_shipping_rounded;
    case 'cod':
      return Icons.payments_rounded;
    case 'courier':
      return Icons.electric_moped_rounded;
    case 'plane':
      return Icons.flight_takeoff_rounded;
    case 'store':
      return Icons.storefront_rounded;
    default:
      return Icons.local_post_office_rounded;
  }
}

Color karaShipColor(String? raw) {
  final s = (raw ?? '').replaceAll('#', '').trim();
  if (s.length == 6) {
    final v = int.tryParse('FF$s', radix: 16);
    if (v != null) return Color(v);
  }
  return const Color(0xFF0EA5E9);
}

class KaraPayShippingAdminSheet extends StatefulWidget {
  const KaraPayShippingAdminSheet({super.key});

  @override
  State<KaraPayShippingAdminSheet> createState() => _KaraPayShippingAdminSheetState();
}

class _KaraPayShippingAdminSheetState extends State<KaraPayShippingAdminSheet> {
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
      final res = await context.read<AppProvider>().api.get('/api/admin/shop/shipping');
      if (!mounted) return;
      final raw = (res['items'] as List?) ?? const [];
      setState(() => _items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList());
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در دریافت روش‌های ارسال: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmtComma(int v) {
    if (v <= 0) return '';
    final s = v.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  int _parseComma(String s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  Future<void> _toggle(Map<String, dynamic> item, bool v) async {
    final copy = Map<String, dynamic>.from(item);
    copy['active'] = v;
    try {
      await context.read<AppProvider>().api.post('/api/admin/shop/shipping', copy);
      await _load();
    } catch (e) {
      if (mounted) karaToast(context, 'خطا: $e', error: true);
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/shop/shipping/${item['id']}/delete', {});
      await _load();
      if (mounted) karaToast(context, 'روش ارسال حذف شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در حذف: $e', error: true);
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? initial]) async {
    final titleCtrl = TextEditingController(text: '${initial?['title'] ?? ''}');
    final subCtrl = TextEditingController(text: '${initial?['subtitle'] ?? ''}');
    final etaCtrl = TextEditingController(text: '${initial?['eta'] ?? 'تحویل ۲ تا ۴ روز کاری'}');
    final badgeCtrl = TextEditingController(text: '${initial?['badge'] ?? ''}');
    final priceCtrl = TextEditingController(text: _fmtComma(int.tryParse('${initial?['price'] ?? 0}') ?? 0));
    final freeCtrl = TextEditingController(text: _fmtComma(int.tryParse('${initial?['free_over'] ?? 0}') ?? 0));
    bool cod = initial?['pay_on_delivery'] == true;
    bool active = initial?['active'] != false;
    String iconKey = '${initial?['icon'] ?? 'post'}';
    String colorHex = '${initial?['color'] ?? '#0EA5E9'}';
    bool saving = false;

    void fmtField(TextEditingController ctrl, String raw, StateSetter setS) {
      final f = _fmtComma(_parseComma(raw));
      if (ctrl.text != f) {
        ctrl.value = TextEditingValue(text: f, selection: TextSelection.collapsed(offset: f.length));
      }
      setS(() {});
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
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
                  Text(initial == null ? 'افزودن روش ارسال جدید' : 'ویرایش روش ارسال', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.8, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 12),
                  _inp(titleCtrl, 'عنوان روش ارسال (مثلاً پست پیشتاز)'),
                  const SizedBox(height: 8),
                  _inp(subCtrl, 'توضیح کوتاه'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _inp(etaCtrl, 'زمان تحویل (مثلاً ۱ تا ۲ روز)')),
                      const SizedBox(width: 8),
                      Expanded(child: _inp(badgeCtrl, 'برچسب (اختیاری)')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('پس‌کرایه (پرداخت هزینه هنگام تحویل)', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.8)),
                    value: cod,
                    onChanged: (v) => setS(() => cod = v),
                  ),
                  if (!cod) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: priceCtrl,
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.ltr,
                            onChanged: (v) => fmtField(priceCtrl, v, setS),
                            style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                            decoration: _dec('هزینه ارسال (تومان)'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: freeCtrl,
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.ltr,
                            onChanged: (v) => fmtField(freeCtrl, v, setS),
                            style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                            decoration: _dec('رایگان بالای (تومان)'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final ic in [
                        (k: 'post', l: 'پست'),
                        (k: 'tipax', l: 'تیپاکس'),
                        (k: 'cod', l: 'پس‌کرایه'),
                        (k: 'courier', l: 'پیک'),
                        (k: 'plane', l: 'هوایی'),
                        (k: 'store', l: 'حضوری'),
                      ])
                        ChoiceChip(
                          avatar: Icon(karaShipIcon(ic.k), size: 15, color: iconKey == ic.k ? Colors.white : Colors.white70),
                          label: Text(ic.l, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: iconKey == ic.k ? Colors.white : Colors.white70)),
                          selected: iconKey == ic.k,
                          selectedColor: const Color(0xFFFF6B00),
                          backgroundColor: const Color(0xFF1E293B),
                          onSelected: (_) => setS(() => iconKey = ic.k),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['#0EA5E9', '#FF6B00', '#8B5CF6', '#10B981', '#EF4444', '#F59E0B'].map((hx) {
                      final col = karaShipColor(hx);
                      final sel = colorHex.toUpperCase() == hx;
                      return GestureDetector(
                        onTap: () => setS(() => colorHex = hx),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: col,
                            shape: BoxShape.circle,
                            border: Border.all(color: sel ? Colors.white : Colors.transparent, width: 2.5),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('روش ارسال فعال باشد', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12)),
                    value: active,
                    onChanged: (v) => setS(() => active = v),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6B00), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                      onPressed: saving
                          ? null
                          : () async {
                              if (titleCtrl.text.trim().isEmpty) return;
                              setS(() => saving = true);
                              try {
                                await context.read<AppProvider>().api.post('/api/admin/shop/shipping', {
                                  if (initial?['id'] != null) 'id': initial!['id'],
                                  'title': titleCtrl.text.trim(),
                                  'subtitle': subCtrl.text.trim(),
                                  'eta': etaCtrl.text.trim(),
                                  'badge': badgeCtrl.text.trim(),
                                  'price': cod ? 0 : _parseComma(priceCtrl.text),
                                  'free_over': cod ? 0 : _parseComma(freeCtrl.text),
                                  'pay_on_delivery': cod,
                                  'icon': iconKey,
                                  'color': colorHex,
                                  'active': active,
                                  'sort_order': initial?['sort_order'] ?? _items.length,
                                });
                                if (ctx.mounted) Navigator.pop(ctx);
                                await _load();
                                if (mounted) karaToast(context, 'روش ارسال ذخیره شد ✓');
                              } catch (e) {
                                if (mounted) karaToast(context, 'خطا: $e', error: true);
                              } finally {
                                if (ctx.mounted) setS(() => saving = false);
                              }
                            },
                      icon: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_rounded, size: 18),
                      label: const Text('ذخیره روش ارسال', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900)),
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

  Widget _inp(TextEditingController c, String label) => TextField(
        controller: c,
        style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
        decoration: _dec(label),
      );

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 10.6),
        filled: true,
        fillColor: const Color(0xFF1E293B),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      );

  @override
  Widget build(BuildContext context) {
    final isDark = KaraColors.of(context).isDark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.86),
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
                const Icon(Icons.local_shipping_rounded, color: Color(0xFFFF6B00), size: 22),
                const SizedBox(width: 8),
                Expanded(child: Text('مدیریت روش‌های ارسال', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A)))),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6B00), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('جدید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: _loading
                  ? const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final m = _items[i];
                        final col = karaShipColor(m['color']?.toString());
                        final cod = m['pay_on_delivery'] == true;
                        final price = int.tryParse('${m['price'] ?? 0}') ?? 0;
                        final freeOver = int.tryParse('${m['free_over'] ?? 0}') ?? 0;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF131C31) : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: col.withValues(alpha: 0.38)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(color: col.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                                child: Icon(karaShipIcon(m['icon']?.toString()), color: col, size: 22),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${m['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                                    Text(
                                      cod
                                          ? 'پس‌کرایه • ${m['eta'] ?? ''}'
                                          : '${faFormatInt(price)} تومان${freeOver > 0 ? ' • رایگان بالای ${faFormatInt(freeOver)} ت' : ''}',
                                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(value: m['active'] != false, onChanged: (v) => _toggle(m, v)),
                              IconButton(onPressed: () => _openEditor(m), icon: const Icon(Icons.edit_rounded, color: Color(0xFF0284C7), size: 19)),
                              IconButton(onPressed: () => _delete(m), icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 19)),
                            ],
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
