import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import '../virtual/virtual_products_screen.dart';

/// Admin Manager for Virtual Products (AI, Telegram, Gaming, Software, Gift Cards).
class KaraVirtualAdminPanel extends StatefulWidget {
  const KaraVirtualAdminPanel({super.key});

  @override
  State<KaraVirtualAdminPanel> createState() => _KaraVirtualAdminPanelState();
}

class _KaraVirtualAdminPanelState extends State<KaraVirtualAdminPanel> {
  bool _loading = true;
  int _tab = 0; // 0: Products, 1: Orders
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _resolveUrl(String raw) {
    final u = raw.trim();
    if (u.isEmpty) return '';
    if (u.startsWith('http://') || u.startsWith('https://')) return u;
    final base = context.read<AppProvider>().api.baseUrl.replaceAll(RegExp(r'/+$'), '');
    return u.startsWith('/') ? '$base$u' : '$base/$u';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = context.read<AppProvider>().api;
    try {
      final pRes = await api.get('/api/admin/virtual/products');
      final oRes = await api.get('/api/admin/virtual/orders');
      if (!mounted) return;
      setState(() {
        _products = ((pRes['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _orders = ((oRes['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      });
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در دریافت محصولات مجازی', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? existing]) async {
    final titleCtrl = TextEditingController(text: '${existing?['title'] ?? ''}');
    final subCtrl = TextEditingController(text: '${existing?['subtitle'] ?? ''}');
    final descCtrl = TextEditingController(text: '${existing?['desc'] ?? ''}');
    final priceCtrl = TextEditingController(text: '${existing?['price'] ?? ''}');
    final oldCtrl = TextEditingController(text: '${existing?['old_price'] ?? ''}');
    final badgeCtrl = TextEditingController(text: '${existing?['badge'] ?? ''}');
    final imgCtrl = TextEditingController(text: '${existing?['image_url'] ?? ''}');
    final featsCtrl = TextEditingController(
      text: existing?['features'] is List ? (existing!['features'] as List).join('\n') : '',
    );
    String cat = '${existing?['category'] ?? 'ai'}';
    bool active = existing?['active'] != false;
    bool uploading = false;
    bool saving = false;

    final editableCats = kVirtualCategories.where((e) => e.key != 'all').toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.92),
          padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
          decoration: const BoxDecoration(color: Color(0xFF0B1120), borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 12),
                Text(existing == null ? 'افزودن محصول مجازی جدید' : 'ویرایش محصول مجازی', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: uploading
                      ? null
                      : () async {
                          final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1080, imageQuality: 82);
                          if (x == null) return;
                          setS(() => uploading = true);
                          try {
                            final bytes = await x.readAsBytes();
                            final res = await context.read<AppProvider>().api.uploadBytes('/api/forms/upload', 'file', bytes, filename: x.name.isNotEmpty ? x.name : 'product.jpg');
                            final u = '${res['url'] ?? ''}'.trim();
                            if (u.isNotEmpty) setS(() => imgCtrl.text = u);
                          } finally {
                            setS(() => uploading = false);
                          }
                        },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131C31),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: imgCtrl.text.isNotEmpty ? const Color(0xFF10B981) : Colors.white24),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (uploading) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) else Icon(imgCtrl.text.isNotEmpty ? Icons.check_circle_rounded : Icons.add_photo_alternate_rounded, color: imgCtrl.text.isNotEmpty ? const Color(0xFF34D399) : const Color(0xFFA78BFA)),
                        const SizedBox(width: 8),
                        Text(uploading ? 'در حال آپلود...' : (imgCtrl.text.isNotEmpty ? 'تصویر محصول آپلود شد ✓' : 'انتخاب عکس محصول از گالری'), style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _inp(titleCtrl, 'عنوان محصول * (مثلاً: ChatGPT Plus یک‌ماهه)'),
                const SizedBox(height: 9),
                _inp(subCtrl, 'زیرعنوان کوتاه'),
                const SizedBox(height: 9),
                DropdownButtonFormField<String>(
                  value: editableCats.any((e) => e.key == cat) ? cat : 'ai',
                  dropdownColor: const Color(0xFF1E293B),
                  style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
                  decoration: InputDecoration(
                    labelText: 'دسته‌بندی',
                    labelStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 11),
                    filled: true,
                    fillColor: const Color(0xFF131C31),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Colors.white12)),
                  ),
                  items: editableCats.map((e) => DropdownMenuItem(value: e.key, child: Text(e.label, style: const TextStyle(fontFamily: 'Shabnam')))).toList(),
                  onChanged: (v) {
                    if (v != null) setS(() => cat = v);
                  },
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(child: _inp(priceCtrl, 'قیمت (تومان)')),
                    const SizedBox(width: 9),
                    Expanded(child: _inp(oldCtrl, 'قیمت قبلی (اختیاری)')),
                  ],
                ),
                const SizedBox(height: 9),
                _inp(badgeCtrl, 'برچسب (مثلاً: تحویل آنی، پرفروش)'),
                const SizedBox(height: 9),
                _inp(descCtrl, 'توضیحات کامل محصول', maxLines: 2),
                const SizedBox(height: 9),
                _inp(featsCtrl, 'ویژگی‌ها (هر ویژگی در یک خط)', maxLines: 3),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('فعال و قابل خرید', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
                  value: active,
                  activeColor: const Color(0xFF10B981),
                  onChanged: (v) => setS(() => active = v),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().isEmpty) {
                            karaToast(context, 'عنوان محصول الزامی است.', error: true);
                            return;
                          }
                          setS(() => saving = true);
                          try {
                            await context.read<AppProvider>().api.post('/api/admin/virtual/products', {
                              if (existing?['id'] != null) 'id': existing!['id'],
                              'title': titleCtrl.text.trim(),
                              'subtitle': subCtrl.text.trim(),
                              'desc': descCtrl.text.trim(),
                              'category': cat,
                              'price': int.tryParse(priceCtrl.text.trim()) ?? 0,
                              'old_price': int.tryParse(oldCtrl.text.trim()) ?? 0,
                              'badge': badgeCtrl.text.trim(),
                              'image_url': imgCtrl.text.trim(),
                              'features': featsCtrl.text.trim(),
                              'active': active,
                            });
                            if (!mounted) return;
                            Navigator.pop(ctx);
                            karaToast(context, 'محصول مجازی ذخیره شد.');
                            await _load();
                          } catch (_) {
                            setS(() => saving = false);
                            if (mounted) karaToast(context, 'ذخیره ناموفق بود.', error: true);
                          }
                        },
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7C3AED), foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  child: Text(saving ? 'در حال ذخیره...' : 'ثبت محصول مجازی', style: const TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _inp(TextEditingController c, String label, {int maxLines = 1}) => TextField(
        controller: c,
        maxLines: maxLines,
        style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 11),
          filled: true,
          fillColor: const Color(0xFF131C31),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Colors.white12)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Colors.white12)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final activeCount = _products.where((e) => e['active'] != false).length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1E1B4B), Color(0xFF7C3AED)]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 28),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مدیریت محصولات مجازی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                          Text('هوش مصنوعی • تلگرام • گیمینگ • لایسنس', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10)),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openEditor(),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF4F46E5), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('محصول', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _kpi('کل محصولات', faFormatInt(_products.length)),
                    const SizedBox(width: 8),
                    _kpi('فعال', faFormatInt(activeCount)),
                    const SizedBox(width: 8),
                    _kpi('سفارش‌ها', faFormatInt(_orders.length)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(15), border: Border.all(color: c.cardBorder)),
            child: Row(
              children: [
                _tabBtn(c, 0, 'محصولات'),
                _tabBtn(c, 1, 'سفارش‌ها (${faFormatInt(_orders.length)})'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (_tab == 0) ...[
            if (_products.isEmpty)
              const KaraEmpty(icon: Icons.auto_awesome_outlined, title: 'محصول مجازی ثبت نشده', message: 'با دکمه «+ محصول» اولین محصول خود را اضافه کنید.')
            else
              ..._products.map((p) {
                final img = _resolveUrl('${p['image_url'] ?? ''}');
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: Container(
                          width: 56,
                          height: 56,
                          color: const Color(0xFF4F46E5).withValues(alpha: 0.14),
                          child: img.isNotEmpty
                              ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7C3AED)))
                              : const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7C3AED)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${p['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            Text('${faFormatInt(int.tryParse('${p['price'] ?? 0}') ?? 0)} تومان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w700, color: c.success)),
                          ],
                        ),
                      ),
                      IconButton(icon: const Icon(Icons.edit_rounded, color: Color(0xFF0EA5E9), size: 20), onPressed: () => _openEditor(p)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
                        onPressed: () async {
                          await context.read<AppProvider>().api.delete('/api/admin/virtual/products/${p['id']}');
                          await _load();
                        },
                      ),
                    ],
                  ),
                );
              }),
          ] else ...[
            if (_orders.isEmpty)
              const KaraEmpty(icon: Icons.inventory_2_outlined, title: 'سفارشی ثبت نشده', message: 'سفارش‌های کاربران در اینجا نمایش داده می‌شوند.')
            else
              ..._orders.map((o) {
                final st = '${o['status'] ?? 'pending'}';
                final isDone = st == 'delivered';
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('${o['code'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', color: c.primary, fontWeight: FontWeight.w800, fontSize: 11)),
                          const Spacer(),
                          KaraChip(label: isDone ? 'تحویل‌شده' : 'در انتظار تحویل', color: isDone ? c.success : const Color(0xFFF59E0B), filled: true),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('${o['product_title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                      Text('${o['user_name'] ?? ''} (${o['user_kara_id'] ?? ''}) • ${faFormatInt(int.tryParse('${o['price'] ?? 0}') ?? 0)} ت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary)),
                      if ('${o['account_info'] ?? ''}'.isNotEmpty)
                        Text('اطلاعات ارسالی کاربر: ${o['account_info']}', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: Color(0xFF0EA5E9), fontWeight: FontWeight.w700)),
                      if (!isDone) ...[
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          onPressed: () async {
                            await context.read<AppProvider>().api.post('/api/admin/virtual/orders/${o['id']}/status', {'status': 'delivered'});
                            await _load();
                          },
                          style: ElevatedButton.styleFrom(backgroundColor: c.success, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(38), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                          icon: const Icon(Icons.check_circle_rounded, size: 16),
                          label: const Text('ثبت به‌عنوان تحویل‌شده', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ],
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }

  Widget _kpi(String label, String val) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(val, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
            Text(label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 9.8)),
          ]),
        ),
      );

  Widget _tabBtn(KaraColors c, int idx, String label) {
    final sel = _tab == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = idx),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: sel ? const Color(0xFF7C3AED) : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(child: Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textSecondary))),
        ),
      ),
    );
  }
}
