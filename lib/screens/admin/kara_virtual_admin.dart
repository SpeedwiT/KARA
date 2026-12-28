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
    final deliveryCtrl = TextEditingController(text: '${existing?['delivery_time'] ?? 'تحویل آنی'}');
    final custLabelCtrl = TextEditingController(text: '${existing?['customer_field_label'] ?? ''}');
    final imgCtrl = TextEditingController(text: '${existing?['image_url'] ?? ''}');
    final featsCtrl = TextEditingController(
      text: existing?['features'] is List ? (existing!['features'] as List).join('\n') : '',
    );
    String cat = '${existing?['category'] ?? 'ai'}';
    bool custRequired = existing?['customer_field_required'] == true;
    bool active = existing?['active'] != false;
    bool uploading = false;
    bool saving = false;

    final editableCats = kVirtualCategories.where((e) => e.key != 'all').toList();
    const custPresets = [
      'آیدی تلگرام (@username)',
      'ایمیل اکانت',
      'آیدی بازی (Player ID)',
      'شماره موبایل',
    ];

    Widget sectionCard(String title, IconData icon, Color accent, List<Widget> children) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF131C31),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(color: accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
                    child: Icon(icon, size: 14.5, color: accent),
                  ),
                  const SizedBox(width: 8),
                  Text(title, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.92),
          padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
          decoration: const BoxDecoration(
            color: Color(0xFF0B1120),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: Colors.white12)),
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF9333EA)]),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        existing == null ? 'افزودن محصول مجازی جدید' : 'ویرایش محصول مجازی',
                        style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900),
                      ),
                    ),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, color: Colors.white60)),
                  ],
                ),
                const SizedBox(height: 12),

                // Section 1: Image & Main Info
                sectionCard('تصویر و مشخصات اصلی', Icons.inventory_2_rounded, const Color(0xFFA78BFA), [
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
                        color: const Color(0xFF0B1120),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: imgCtrl.text.isNotEmpty ? const Color(0xFF10B981) : Colors.white24),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (uploading)
                            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          else
                            Icon(imgCtrl.text.isNotEmpty ? Icons.check_circle_rounded : Icons.add_photo_alternate_rounded, color: imgCtrl.text.isNotEmpty ? const Color(0xFF34D399) : const Color(0xFFA78BFA)),
                          const SizedBox(width: 8),
                          Text(uploading ? 'در حال آپلود...' : (imgCtrl.text.isNotEmpty ? 'تصویر محصول آپلود شد ✓' : 'انتخاب عکس محصول از گالری'), style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _inp(titleCtrl, 'عنوان محصول * (مثلاً: تلگرام پریمیوم ۳ ماهه)'),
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
                      fillColor: const Color(0xFF0B1120),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Colors.white12)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Colors.white12)),
                    ),
                    items: editableCats.map((e) => DropdownMenuItem(value: e.key, child: Text(e.label, style: const TextStyle(fontFamily: 'Shabnam')))).toList(),
                    onChanged: (v) {
                      if (v != null) setS(() => cat = v);
                    },
                  ),
                ]),

                // Section 2: Pricing & Delivery
                sectionCard('قیمت‌گذاری و زمان تحویل', Icons.payments_rounded, const Color(0xFF10B981), [
                  Row(
                    children: [
                      Expanded(child: _inp(priceCtrl, 'قیمت (تومان)')),
                      const SizedBox(width: 9),
                      Expanded(child: _inp(oldCtrl, 'قیمت قبلی (اختیاری)')),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(child: _inp(deliveryCtrl, 'زمان تحویل (مثلاً آنی)')),
                      const SizedBox(width: 9),
                      Expanded(child: _inp(badgeCtrl, 'برچسب (مثلاً پرفروش)')),
                    ],
                  ),
                ]),

                // Section 3: Smart Customer Input Requirement
                sectionCard('اطلاعات دریافتی از مشتری هنگام خرید', Icons.assignment_ind_rounded, const Color(0xFF38BDF8), [
                  const Text('انتخاب سریع یا نوشتن عنوان دلخواه:', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 10.5)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: custPresets.map((pr) {
                      final sel = custLabelCtrl.text.trim() == pr;
                      return GestureDetector(
                        onTap: () => setS(() => custLabelCtrl.text = pr),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: sel ? const Color(0xFF0EA5E9) : const Color(0xFF0B1120),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: sel ? Colors.white : Colors.white12),
                          ),
                          child: Text(pr, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 9),
                  _inp(custLabelCtrl, 'عنوان فیلد مشتری (مثلاً آیدی تلگرام)'),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('تکمیل این فیلد توسط مشتری الزامی باشد', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    value: custRequired,
                    activeColor: const Color(0xFF38BDF8),
                    onChanged: (v) => setS(() => custRequired = v),
                  ),
                ]),

                // Section 4: Description & Features
                sectionCard('توضیحات و ویژگی‌ها', Icons.description_rounded, const Color(0xFFF59E0B), [
                  _inp(descCtrl, 'توضیحات کامل محصول', maxLines: 2),
                  const SizedBox(height: 9),
                  _inp(featsCtrl, 'ویژگی‌ها (هر ویژگی در یک خط)', maxLines: 3),
                ]),

                GestureDetector(
                  onTap: () => setS(() => active = !active),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: active
                          ? const LinearGradient(colors: [Color(0xFF064E3B), Color(0xFF0F172A)], begin: Alignment.topRight, end: Alignment.bottomLeft)
                          : const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF0F172A)]),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: active ? const Color(0xFF10B981).withValues(alpha: 0.65) : Colors.white.withValues(alpha: 0.12),
                        width: active ? 1.3 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: active ? const Color(0xFF34D399) : Colors.white38,
                            boxShadow: active ? [BoxShadow(color: const Color(0xFF34D399).withValues(alpha: 0.75), blurRadius: 8)] : const [],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('فعال و قابل خرید', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.8, fontWeight: FontWeight.w800)),
                              Text(
                                active ? 'بلافاصله برای کاربران قابل مشاهده و خرید است' : 'به‌صورت پیش‌نویس و مخفی ذخیره می‌شود',
                                style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.65), fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 46,
                          height: 26,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: active ? const Color(0xFF10B981) : Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: AnimatedAlign(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutBack,
                            alignment: active ? Alignment.centerLeft : Alignment.centerRight,
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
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
                              'delivery_time': deliveryCtrl.text.trim(),
                              'customer_field_label': custLabelCtrl.text.trim(),
                              'customer_field_required': custRequired,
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
                  icon: const Icon(Icons.check_circle_rounded, size: 19),
                  label: Text(saving ? 'در حال ذخیره...' : 'ثبت محصول مجازی', style: const TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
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
              gradient: const LinearGradient(colors: [Color(0xFF1E1B4B), Color(0xFF4F46E5), Color(0xFF7C3AED)], begin: Alignment.topRight, end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withValues(alpha: 0.34), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مدیریت محصولات مجازی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                          SizedBox(height: 2),
                          Text('هوش مصنوعی • تلگرام • گیمینگ • لایسنس', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10.2)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _kpi('کل محصولات', faFormatInt(_products.length)),
                    const SizedBox(width: 8),
                    _kpi('فعال', faFormatInt(activeCount)),
                    const SizedBox(width: 8),
                    _kpi('سفارش‌ها', faFormatInt(_orders.length)),
                  ],
                ),
                const SizedBox(height: 12),
                // Crisp full-width framed CTA button
                GestureDetector(
                  onTap: () => _openEditor(),
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 10, offset: const Offset(0, 4))],
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_circle_rounded, color: Color(0xFF4F46E5), size: 20),
                        SizedBox(width: 7),
                        Text('افزودن محصول مجازی جدید', style: TextStyle(fontFamily: 'Shabnam', color: Color(0xFF312E81), fontSize: 13, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Sleek Animated Sliding Segmented Bar (محصولات | سفارش‌ها)
          Container(
            height: 52,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.cardBorder),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.24 : 0.05), blurRadius: 12, offset: const Offset(0, 4))],
            ),
            child: LayoutBuilder(builder: (context, box) {
              final segW = box.maxWidth / 2;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    top: 0,
                    bottom: 0,
                    right: _tab * segW,
                    width: segW,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF9333EA)]),
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [BoxShadow(color: const Color(0xFF7C3AED).withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3))],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _tab = 0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.auto_awesome_rounded, size: 16, color: _tab == 0 ? Colors.white : c.textSecondary),
                              const SizedBox(width: 6),
                              Text('محصولات', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: _tab == 0 ? Colors.white : c.textPrimary)),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: _tab == 0 ? Colors.white.withValues(alpha: 0.24) : const Color(0xFF7C3AED).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(faFormatInt(_products.length), style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w900, color: _tab == 0 ? Colors.white : const Color(0xFF7C3AED))),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _tab = 1),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.inventory_2_rounded, size: 16, color: _tab == 1 ? Colors.white : c.textSecondary),
                              const SizedBox(width: 6),
                              Text('سفارش‌ها', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: _tab == 1 ? Colors.white : c.textPrimary)),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: _tab == 1 ? Colors.white.withValues(alpha: 0.24) : const Color(0xFF7C3AED).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(faFormatInt(_orders.length), style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w900, color: _tab == 1 ? Colors.white : const Color(0xFF7C3AED))),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            }),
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
