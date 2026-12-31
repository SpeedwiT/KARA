import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/any_file_picker.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';
import '../../widgets/kara_pay_logo.dart';
import 'karapay_data.dart';
import 'karapay_shipping_admin_sheet.dart';

/// Digikala-inspired Smart Store Management Hub:
/// Products, Categories, Promotional Banners/Ads, and Customer Orders.
class MyShopScreen extends StatefulWidget {
  final bool embedded;
  const MyShopScreen({super.key, this.embedded = false});

  @override
  State<MyShopScreen> createState() => _MyShopScreenState();
}

class _MyShopScreenState extends State<MyShopScreen> {
  static const _digiRed = Color(0xFFEF4056);
  static const _digiOrange = Color(0xFFF97316);

  int _tab = 0; // 0: products, 1: categories, 2: banners, 3: orders
  bool _loading = true;
  String? _error;
  final Set<String> _expandedCats = {};

  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _banners = [];
  List<Map<String, dynamic>> _orders = [];

  int _selectedCatId = 0; // 0 = all
  String _search = '';
  String _orderFilter = 'all';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int _parseDigits(String raw) {
    final norm = raw
        .replaceAll('۰', '0').replaceAll('۱', '1').replaceAll('۲', '2').replaceAll('۳', '3').replaceAll('۴', '4')
        .replaceAll('۵', '5').replaceAll('۶', '6').replaceAll('۷', '7').replaceAll('۸', '8').replaceAll('۹', '9')
        .replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(norm) ?? 0;
  }

  Future<void> _load() async {
    final api = context.read<AppProvider>().api;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        api.get('/api/admin/shop/products'),
        api.get('/api/admin/shop/orders'),
      ]);
      List<Map<String, dynamic>> kpOrders = [];
      try {
        final kpRes = await api.get('/api/admin/shop/karapay-orders');
        kpOrders = ((kpRes['items'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => {...Map<String, dynamic>.from(e), '_is_kp': true})
            .toList();
      } catch (_) {}
      if (!mounted) return;
      final prodRes = results[0];
      final ordRes = results[1];
      final legacyOrders = ((ordRes['items'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      setState(() {
        _products = ((prodRes['items'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _categories = ((prodRes['categories'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _banners = ((prodRes['banners'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _orders = [...kpOrders, ...legacyOrders];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is KaraApiException ? e.message : 'خطا در دریافت اطلاعات فروشگاه.';
      });
    }
  }

  List<Map<String, dynamic>> get _filteredProducts {
    final q = _search.trim().toLowerCase();
    return _products.where((p) {
      if (_selectedCatId > 0 && (int.tryParse('${p['category_id'] ?? 0}') ?? 0) != _selectedCatId) {
        return false;
      }
      if (q.isNotEmpty) {
        final t = '${p['title'] ?? ''} ${p['description'] ?? ''} ${(p['specs'] is Map ? p['specs']['brand'] ?? '' : '')}'.toLowerCase();
        if (!t.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  List<Map<String, dynamic>> get _filteredOrders {
    if (_orderFilter == 'all') return _orders;
    return _orders.where((o) => '${o['status'] ?? ''}' == _orderFilter).toList();
  }

  String _catName(int id) {
    for (final cat in _categories) {
      if ((int.tryParse('${cat['id'] ?? 0}') ?? 0) == id) return '${cat['title'] ?? ''}';
    }
    return 'بدون دسته';
  }

  Future<void> _deleteProduct(int id) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/shop/products/$id/delete', const {});
      if (mounted) karaToast(context, 'محصول حذف شد.');
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف محصول ناموفق بود.', error: true);
    }
  }

  Future<void> _toggleProduct(Map<String, dynamic> p) async {
    final active = p['is_active'] != false;
    try {
      await context.read<AppProvider>().api.post('/api/admin/shop/products', {
        'id': p['id'],
        'title': p['title'],
        'price': p['price'],
        'category_id': p['category_id'],
        'description': p['description'],
        'stock': p['stock'],
        'days': p['days'],
        'specs': p['specs'] ?? {},
        'is_active': !active,
      });
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'تغییر وضعیت محصول ناموفق بود.', error: true);
    }
  }

  Future<void> _deleteCategory(int id) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/shop/categories/$id/delete', const {});
      if (mounted) karaToast(context, 'دسته‌بندی حذف شد.');
      if (_selectedCatId == id) _selectedCatId = 0;
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف دسته‌بندی ناموفق بود.', error: true);
    }
  }

  Future<void> _deleteBanner(int id) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/shop/banners/$id/delete', const {});
      if (mounted) karaToast(context, 'بنر تبلیغاتی حذف شد.');
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف بنر ناموفق بود.', error: true);
    }
  }

  Color _hexColor(String hex, Color fallback) {
    final clean = hex.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final v = int.tryParse('FF$clean', radix: 16);
      if (v != null) return Color(v);
    }
    return fallback;
  }

  void _openProductSheet([Map<String, dynamic>? existing]) {
    final specs = existing?['specs'] is Map ? Map<String, dynamic>.from(existing!['specs']) : <String, dynamic>{};
    final titleCtrl = TextEditingController(text: '${existing?['title'] ?? ''}');
    final brandCtrl = TextEditingController(text: '${specs['brand'] ?? ''}');
    String fmtComma(int v) {
      if (v <= 0) return '';
      final s = v.toString();
      final buf = StringBuffer();
      for (var i = 0; i < s.length; i++) {
        if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
        buf.write(s[i]);
      }
      return buf.toString();
    }
    final priceCtrl = TextEditingController(text: fmtComma(int.tryParse('${existing?['price'] ?? 0}') ?? 0));
    final oldPriceCtrl = TextEditingController(text: fmtComma(int.tryParse('${specs['old_price'] ?? 0}') ?? 0));
    final stockCtrl = TextEditingController(text: existing?['stock'] == null ? '' : '${existing?['stock']}');
    final daysCtrl = TextEditingController(text: (int.tryParse('${existing?['days'] ?? 0}') ?? 0) > 0 ? '${existing?['days']}' : '');
    final warrantyCtrl = TextEditingController(text: '${specs['warranty'] ?? ''}');
    final skuCtrl = TextEditingController(text: '${specs['sku'] ?? ''}');
    final modelCtrl = TextEditingController(text: '${specs['model'] ?? ''}');
    final originCtrl = TextEditingController(text: '${specs['origin'] ?? ''}');
    final shippingCtrl = TextEditingController(text: '${specs['shipping_time'] ?? 'ارسال ۱ تا ۲ روز کاری'}');
    final customSpecRows = <Map<String, TextEditingController>>[];
    if (specs['custom_specs'] is List && (specs['custom_specs'] as List).isNotEmpty) {
      for (final item in (specs['custom_specs'] as List)) {
        if (item is Map) {
          final k = '${item['label'] ?? item['key'] ?? item['name'] ?? ''}'.trim();
          final v = '${item['value'] ?? ''}'.trim();
          customSpecRows.add({
            'label': TextEditingController(text: k),
            'value': TextEditingController(text: v),
          });
        }
      }
    } else if ('${specs['highlights'] ?? ''}'.trim().isNotEmpty) {
      for (final rawLine in '${specs['highlights']}'.split(RegExp(r'[\n\r]+'))) {
        final line = rawLine.trim();
        if (line.isEmpty) continue;
        final colonIdx = line.indexOf(':');
        if (colonIdx > 0) {
          customSpecRows.add({
            'label': TextEditingController(text: line.substring(0, colonIdx).trim()),
            'value': TextEditingController(text: line.substring(colonIdx + 1).trim()),
          });
        } else {
          customSpecRows.add({
            'label': TextEditingController(text: line),
            'value': TextEditingController(text: ''),
          });
        }
      }
    }
    if (customSpecRows.isEmpty) {
      customSpecRows.add({
        'label': TextEditingController(),
        'value': TextEditingController(),
      });
    }
    final inBoxCtrl = TextEditingController(text: '${specs['in_box'] ?? ''}');
    String condition = '${specs['condition'] ?? 'نو / آکبند'}';
    final selectedColors = <String>{
      ...((specs['colors'] is List) ? (specs['colors'] as List).map((e) => '$e'.trim()).where((e) => e.isNotEmpty) : const <String>[]),
    };
    const colorOptions = <String>[
      'مشکی',
      'سفید',
      'نقره‌ای',
      'طلایی',
      'آبی',
      'سرمه‌ای',
      'سبز',
      'قرمز',
      'بنفش',
      'صورتی',
      'خاکستری',
    ];
    final galleryImages = <String>[];
    if (specs['images'] is List) {
      for (final im in (specs['images'] as List)) {
        final u = '$im'.trim();
        if (u.isNotEmpty && !galleryImages.contains(u)) galleryImages.add(u);
      }
    }
    final legacyImg = '${specs['image_url'] ?? ''}'.trim();
    if (legacyImg.isNotEmpty && !galleryImages.contains(legacyImg)) {
      galleryImages.insert(0, legacyImg);
    }
    final imageCtrl = TextEditingController(text: '');
    final videoCtrl = TextEditingController(text: '${specs['video_url'] ?? ''}');
    final descCtrl = TextEditingController(text: '${existing?['description'] ?? ''}');
    final promptCtrl = TextEditingController(text: '${existing?['input_prompt'] ?? specs['input_prompt'] ?? ''}');
    int catId = int.tryParse('${existing?['category_id'] ?? 0}') ?? 0;
    bool amazing = specs['amazing_offer'] == true;
    bool isActive = existing == null ? true : existing['is_active'] != false;
    bool saving = false;
    bool uploadingImg = false;
    bool uploadingVid = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final c = KaraColors.of(ctx);
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.92),
            padding: EdgeInsets.fromLTRB(18, 12, 18, 22 + MediaQuery.of(ctx).viewInsets.bottom),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border.all(color: c.cardBorder),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [_digiRed, _digiOrange]),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.inventory_2_rounded, color: Colors.white, size: 21),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          existing == null ? 'ثبت محصول جدید فروشگاهی' : 'ویرایش محصول',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary),
                        ),
                      ),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: Icon(Icons.close_rounded, color: c.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _sheetField(c, 'عنوان محصول *', titleCtrl, hint: 'مثلاً گوشی سامسونگ S24 Ultra یا اشتراک اختصاصی'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _sheetField(c, 'برند / سازنده', brandCtrl, hint: 'Apple / Samsung / ...')),
                      const SizedBox(width: 8),
                      Expanded(child: _sheetField(c, 'گارانتی / پشتیبانی', warrantyCtrl, hint: '۱۸ ماهه / آنی')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('دسته‌بندی محصول', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textSecondary)),
                  const SizedBox(height: 6),
                  Builder(builder: (_) {
                    // Remove legacy Telegram Bot / virtual-only categories and deduplicate by title
                    bool isLegacyBotCat(String raw) {
                      final s = raw.toLowerCase();
                      const banned = [
                        'تلگرام',
                        'telegram',
                        'کلاد',
                        'claude',
                        'chatgpt',
                        'gpt',
                        'جمنای',
                        'جمنی',
                        'gemini',
                        'استارز',
                        'ویزا کارت',
                        'گوگل ویس',
                        'google voice',
                        'نرم‌افزار ویندوز',
                        'مالتی مدیا',
                        'اینترنت و شبکه',
                        'اپلیکیشن‌های پریمیوم',
                        'پریمیوم',
                        'تست دسته',
                      ];
                      return banned.any((k) => s.contains(k));
                    }

                    final seenTitles = <String>{};
                    final cleanCats = <Map<String, dynamic>>[];
                    for (final cat in _categories) {
                      final id = int.tryParse('${cat['id'] ?? 0}') ?? 0;
                      final title = '${cat['title'] ?? ''}'.trim();
                      if (id <= 0 || title.isEmpty) continue;
                      if (isLegacyBotCat(title) && id != catId) continue;
                      final key = title.replaceAll('‌', '').replaceAll(' ', '').toLowerCase();
                      if (seenTitles.contains(key)) continue;
                      seenTitles.add(key);
                      cleanCats.add(cat);
                    }
                    final validIds = cleanCats.map((e) => int.tryParse('${e['id'] ?? 0}') ?? 0).toSet();
                    final selectedVal = validIds.contains(catId) ? catId : 0;

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.cardBorder, width: 1.2),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: selectedVal,
                          isExpanded: true,
                          dropdownColor: c.isDark ? const Color(0xFF0F172A) : Colors.white,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _digiRed, size: 22),
                          borderRadius: BorderRadius.circular(16),
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                          items: [
                            DropdownMenuItem<int>(
                              value: 0,
                              child: Row(
                                children: [
                                  Icon(Icons.category_outlined, size: 17, color: c.textSecondary),
                                  const SizedBox(width: 8),
                                  Text('بدون دسته', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textSecondary)),
                                ],
                              ),
                            ),
                            ...cleanCats.map((cat) {
                              final id = int.tryParse('${cat['id'] ?? 0}') ?? 0;
                              final title = '${cat['title'] ?? ''}'.trim();
                              return DropdownMenuItem<int>(
                                value: id,
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: selectedVal == id ? _digiRed : const Color(0xFFFF6B00),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Shabnam',
                                          fontSize: 12.4,
                                          fontWeight: selectedVal == id ? FontWeight.w900 : FontWeight.w700,
                                          color: selectedVal == id ? _digiRed : c.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                          onChanged: (v) => setS(() => catId = v ?? 0),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  // Smart Pricing Frame with live comma formatting & discount badge
                  Builder(builder: (_) {
                    final curPrice = _parseDigits(priceCtrl.text);
                    final curOld = _parseDigits(oldPriceCtrl.text);
                    final discPct = (curOld > curPrice && curPrice > 0)
                        ? (((curOld - curPrice) * 100) / curOld).round().clamp(1, 95)
                        : 0;
                    void onCommaChanged(TextEditingController ctrl, String raw) {
                      final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
                      final formatted = digits.isEmpty ? '' : fmtComma(int.tryParse(digits) ?? 0);
                      if (ctrl.text != formatted) {
                        ctrl.value = TextEditingValue(
                          text: formatted,
                          selection: TextSelection.collapsed(offset: formatted.length),
                        );
                      }
                      setS(() {});
                    }
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.payments_rounded, size: 17, color: Color(0xFF10B981)),
                              const SizedBox(width: 6),
                              Text('قیمت‌گذاری و موجودی (ویرگول‌گذاری خودکار)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.textPrimary)),
                              const Spacer(),
                              if (discPct > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                  decoration: BoxDecoration(color: _digiRed, borderRadius: BorderRadius.circular(99)),
                                  child: Text('${faFormatInt(discPct)}٪ تخفیف', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: Colors.white, fontWeight: FontWeight.w900)),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: priceCtrl,
                                  keyboardType: TextInputType.number,
                                  textDirection: TextDirection.ltr,
                                  onChanged: (v) => onCommaChanged(priceCtrl, v),
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary),
                                  decoration: InputDecoration(
                                    labelText: 'قیمت فروش (تومان) *',
                                    labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary),
                                    filled: true,
                                    fillColor: c.surface,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: c.cardBorder)),
                                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: c.cardBorder)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: oldPriceCtrl,
                                  keyboardType: TextInputType.number,
                                  textDirection: TextDirection.ltr,
                                  onChanged: (v) => onCommaChanged(oldPriceCtrl, v),
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 13, fontWeight: FontWeight.w700, color: c.textSecondary),
                                  decoration: InputDecoration(
                                    labelText: 'قیمت قبل تخفیف',
                                    labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary),
                                    filled: true,
                                    fillColor: c.surface,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: c.cardBorder)),
                                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: c.cardBorder)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (discPct > 0) ...[
                            const SizedBox(height: 6),
                            Text(
                              'مبلغ تخفیف مشتری: ${faFormatInt(curOld - curPrice)} تومان',
                              style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: Color(0xFF10B981)),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: _sheetField(c, 'موجودی (خالی=نامحدود)', stockCtrl, keyboard: TextInputType.number, ltr: true)),
                              const SizedBox(width: 8),
                              Expanded(child: _sheetField(c, 'مدت اعتبار (روز)', daysCtrl, keyboard: TextInputType.number, ltr: true)),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  // Media Upload Frame (Gallery Photo + Video + Live Preview)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.perm_media_rounded, size: 17, color: Color(0xFF0EA5E9)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text('گالری تصاویر و ویدیوی محصول', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.textPrimary)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0EA5E9).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '${faFormatInt(galleryImages.length)} / ۱۰',
                                style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF0EA5E9)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF0EA5E9),
                                  side: const BorderSide(color: Color(0xFF0EA5E9)),
                                  minimumSize: const Size.fromHeight(42),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                ),
                                onPressed: uploadingImg || galleryImages.length >= 10
                                    ? null
                                    : () async {
                                        final picked = await ImagePicker().pickMultiImage(maxWidth: 1600, imageQuality: 88);
                                        if (picked.isEmpty) return;
                                        setS(() => uploadingImg = true);
                                        try {
                                          int added = 0;
                                          for (final x in picked) {
                                            if (galleryImages.length >= 10) break;
                                            final bytes = await x.readAsBytes();
                                            if (bytes.isEmpty || !ctx.mounted) continue;
                                            final res = await context.read<AppProvider>().api.uploadBytes(
                                              '/api/admin/virtual/upload-file',
                                              'file',
                                              bytes,
                                              filename: x.name.isNotEmpty ? x.name : 'product.jpg',
                                            );
                                            final url = '${res['url'] ?? ''}'.trim();
                                            if (url.isNotEmpty && !galleryImages.contains(url)) {
                                              galleryImages.add(url);
                                              added++;
                                            }
                                          }
                                          if (ctx.mounted) {
                                            setS(() {});
                                            if (added > 0) {
                                              karaToast(ctx, '${faFormatInt(added)} تصویر به گالری محصول اضافه شد ✓');
                                            }
                                          }
                                        } catch (_) {
                                          if (ctx.mounted) karaToast(ctx, 'آپلود تصویر ناموفق بود.', error: true);
                                        } finally {
                                          if (ctx.mounted) setS(() => uploadingImg = false);
                                        }
                                      },
                                icon: uploadingImg
                                    ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.add_photo_alternate_rounded, size: 17),
                                label: const Text('افزودن عکس (چندتایی)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _digiRed,
                                  side: const BorderSide(color: _digiRed),
                                  minimumSize: const Size.fromHeight(42),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                ),
                                onPressed: uploadingVid
                                    ? null
                                    : () async {
                                        final picked = await pickAnyFile();
                                        if (picked == null) return;
                                        final lower = picked.name.toLowerCase();
                                        if (!(lower.endsWith('.mp4') || lower.endsWith('.mov') || lower.endsWith('.webm') || lower.endsWith('.m4v'))) {
                                          if (ctx.mounted) karaToast(ctx, 'لطفاً فایل ویدیو (MP4/MOV/WebM) انتخاب کنید.', error: true);
                                          return;
                                        }
                                        setS(() => uploadingVid = true);
                                        try {
                                          final res = await context.read<AppProvider>().api.uploadBytes(
                                            '/api/admin/virtual/upload-file',
                                            'file',
                                            picked.bytes,
                                            filename: picked.name,
                                          );
                                          final url = '${res['url'] ?? ''}'.trim();
                                          if (url.isNotEmpty) {
                                            setS(() => videoCtrl.text = url);
                                            if (ctx.mounted) karaToast(ctx, 'ویدیو محصول آپلود شد ✓');
                                          }
                                        } catch (_) {
                                          if (ctx.mounted) karaToast(ctx, 'آپلود ویدیو ناموفق بود.', error: true);
                                        } finally {
                                          if (ctx.mounted) setS(() => uploadingVid = false);
                                        }
                                      },
                                icon: uploadingVid
                                    ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.video_library_rounded, size: 17),
                                label: const Text('آپلود ویدیو', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800)),
                              ),
                            ),
                          ],
                        ),
                        if (galleryImages.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 106,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: galleryImages.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 8),
                              itemBuilder: (_, idx) {
                                final imgU = galleryImages[idx];
                                final isCover = idx == 0;
                                return GestureDetector(
                                  onTap: () {
                                    if (!isCover) {
                                      setS(() {
                                        galleryImages.removeAt(idx);
                                        galleryImages.insert(0, imgU);
                                      });
                                      karaToast(ctx, 'تصویر انتخاب‌شده به‌عنوان کاور اصلی تنظیم شد.');
                                    }
                                  },
                                  child: Container(
                                    width: 106,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isCover ? const Color(0xFFFF6B00) : c.cardBorder,
                                        width: isCover ? 2 : 1,
                                      ),
                                      color: c.card,
                                    ),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(11),
                                          child: Image.network(
                                            context.read<AppProvider>().resolveMediaUrl(imgU),
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, size: 22)),
                                          ),
                                        ),
                                        Positioned(
                                          top: 4,
                                          left: 4,
                                          child: GestureDetector(
                                            onTap: () => setS(() => galleryImages.removeAt(idx)),
                                            child: Container(
                                              width: 22,
                                              height: 22,
                                              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                              child: const Icon(Icons.close_rounded, color: Colors.white, size: 14),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          bottom: 4,
                                          right: 4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: isCover ? const Color(0xFFFF6B00) : Colors.black54,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              isCover ? 'اصلی' : '${faFormatInt(idx + 1)}',
                                              style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'برای تعیین تصویر اصلی، روی هر عکس بزنید.',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: c.textSecondary),
                          ),
                        ],
                        if (videoCtrl.text.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(color: _digiRed.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                            child: Row(
                              children: [
                                const Icon(Icons.videocam_rounded, size: 16, color: _digiRed),
                                const SizedBox(width: 6),
                                const Expanded(child: Text('ویدیوی معرفی محصول پیوست شد ✓', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: _digiRed))),
                                IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => setS(() => videoCtrl.clear()),
                                  icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Color(0xFFEF4444)),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        _sheetField(c, 'یا لینک مستقیم تصویر (اختیاری)', imageCtrl, hint: 'https://...', ltr: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Framed Technical Specs, Condition & Colors Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.tune_rounded, size: 17, color: Color(0xFF8B5CF6)),
                            const SizedBox(width: 6),
                            Text('مشخصات تکمیلی، وضعیت و رنگ‌بندی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: _sheetField(c, 'کد کالا (SKU)', skuCtrl, hint: 'KR-1004', ltr: true)),
                            const SizedBox(width: 8),
                            Expanded(child: _sheetField(c, 'مدل / سری', modelCtrl, hint: 'مثلاً S24 Ultra')),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: _sheetField(c, 'کشور سازنده / اصالت', originCtrl, hint: 'اصل / ویتنام / ایران')),
                            const SizedBox(width: 8),
                            Expanded(child: _sheetField(c, 'زمان آماده‌سازی و ارسال', shippingCtrl, hint: 'فوری / ۱ تا ۲ روزه')),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text('وضعیت کالا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w700, color: c.textSecondary)),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: ['نو / آکبند', 'در حد نو', 'استوک / کارکرده', 'گارانتی‌دار شرکتی'].map((st) {
                            final sel = condition == st;
                            return ChoiceChip(
                              label: Text(st, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: sel ? Colors.white : c.textPrimary)),
                              selected: sel,
                              selectedColor: const Color(0xFF8B5CF6),
                              backgroundColor: c.surface,
                              onSelected: (_) => setS(() => condition = st),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        Text('رنگ‌های موجود (انتخاب چندگانه)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w700, color: c.textSecondary)),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: colorOptions.map((col) {
                            final sel = selectedColors.contains(col);
                            return FilterChip(
                              label: Text(col, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w700, color: sel ? Colors.white : c.textPrimary)),
                              selected: sel,
                              selectedColor: _digiRed,
                              checkmarkColor: Colors.white,
                              backgroundColor: c.surface,
                              onSelected: (v) => setS(() {
                                if (v) {
                                  selectedColors.add(col);
                                } else {
                                  selectedColors.remove(col);
                                }
                              }),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Framed Description, Key Highlights & In-Box Items
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.description_rounded, size: 17, color: Color(0xFFFF6B00)),
                            const SizedBox(width: 6),
                            Text('توضیحات کامل، ویژگی‌ها و اقلام همراه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _sheetField(c, 'توضیحات کامل محصول', descCtrl, hint: 'معرفی کامل، کاربرد و جزئیات محصول...', maxLines: 3),
                        const SizedBox(height: 12),
                        // Smart Two-Column Key-Value Specifications Builder
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.tune_rounded, size: 16, color: Color(0xFFFF6B00)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'مشخصات و ویژگی‌های فنی (کلید / مقدار)',
                                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800, color: c.textPrimary),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFF6B00).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      '${faFormatInt(customSpecRows.length)} ردیف',
                                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: Color(0xFFFF6B00)),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'نام متغیر',
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: c.textSecondary),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'مقدار متغیر',
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: c.textSecondary),
                                      ),
                                    ),
                                    const SizedBox(width: 30),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              ...List.generate(customSpecRows.length, (idx) {
                                final row = customSpecRows[idx];
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 7),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: row['label'],
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, color: c.textPrimary),
                                          decoration: InputDecoration(
                                            hintText: idx == 0 ? 'مثلاً رم گوشی' : 'نام ویژگی',
                                            hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary.withValues(alpha: 0.7)),
                                            isDense: true,
                                            filled: true,
                                            fillColor: c.card,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.cardBorder)),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.cardBorder)),
                                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFFF6B00), width: 1.4)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          controller: row['value'],
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, color: c.textPrimary),
                                          decoration: InputDecoration(
                                            hintText: idx == 0 ? 'مثلاً ۸ گیگابایت' : 'مقدار ویژگی',
                                            hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary.withValues(alpha: 0.7)),
                                            isDense: true,
                                            filled: true,
                                            fillColor: c.card,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.cardBorder)),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.cardBorder)),
                                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFFF6B00), width: 1.4)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      SizedBox(
                                        width: 26,
                                        height: 26,
                                        child: IconButton(
                                          padding: EdgeInsets.zero,
                                          tooltip: 'حذف ردیف',
                                          icon: Icon(Icons.close_rounded, size: 17, color: customSpecRows.length > 1 ? const Color(0xFFEF4444) : c.textSecondary.withValues(alpha: 0.45)),
                                          onPressed: () {
                                            setS(() {
                                              if (customSpecRows.length > 1) {
                                                customSpecRows.removeAt(idx);
                                              } else {
                                                row['label']!.clear();
                                                row['value']!.clear();
                                              }
                                            });
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              const SizedBox(height: 4),
                              OutlinedButton.icon(
                                onPressed: customSpecRows.length >= 40
                                    ? null
                                    : () => setS(() {
                                          customSpecRows.add({
                                            'label': TextEditingController(),
                                            'value': TextEditingController(),
                                          });
                                        }),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text(
                                  'افزودن ویژگی جدید',
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFFF6B00),
                                  side: const BorderSide(color: Color(0xFFFF6B00)),
                                  minimumSize: const Size.fromHeight(38),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        _sheetField(c, 'اقلام داخل جعبه', inBoxCtrl, hint: 'مثلاً کابل شارژ، دفترچه راهنما، قاب ژله‌ای'),
                        const SizedBox(height: 8),
                        _sheetField(c, 'درخواست اطلاعات از خریدار (اختیاری)', promptCtrl, hint: 'مثلاً رنگ دلخواه یا یادداشت سفارش'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text('نمایش در پیشنهاد شگفت‌انگیز', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: _digiRed)),
                    value: amazing,
                    activeColor: _digiRed,
                    onChanged: (v) => setS(() => amazing = v),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text('محصول فعال و آماده فروش باشد', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
                    value: isActive,
                    activeColor: c.success,
                    onChanged: (v) => setS(() => isActive = v),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _digiRed,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            final title = titleCtrl.text.trim();
                            if (title.isEmpty) {
                              karaToast(ctx, 'عنوان محصول را وارد کنید.', error: true);
                              return;
                            }
                            final price = _parseDigits(priceCtrl.text);
                            final oldPrice = _parseDigits(oldPriceCtrl.text);
                            final discount = (oldPrice > price && oldPrice > 0) ? (((oldPrice - price) * 100) / oldPrice).round().clamp(1, 95) : 0;
                            setS(() => saving = true);
                            try {
                              await context.read<AppProvider>().api.post('/api/admin/shop/products', {
                                if (existing != null) 'id': existing['id'],
                                'title': title,
                                'category_id': catId > 0 ? catId : null,
                                'price': price,
                                'old_price': oldPrice,
                                'discount_percent': discount,
                                'brand': brandCtrl.text.trim(),
                                'warranty': warrantyCtrl.text.trim(),
                                'sku': skuCtrl.text.trim(),
                                'model': modelCtrl.text.trim(),
                                'origin': originCtrl.text.trim(),
                                'shipping_time': shippingCtrl.text.trim(),
                                'condition': condition,
                                'colors': selectedColors.toList(),
                                'custom_specs': customSpecRows
                                    .map((r) => {
                                          'label': r['label']!.text.trim(),
                                          'value': r['value']!.text.trim(),
                                        })
                                    .where((m) => m['label']!.isNotEmpty || m['value']!.isNotEmpty)
                                    .toList(),
                                'highlights': customSpecRows
                                    .map((r) {
                                      final k = r['label']!.text.trim();
                                      final v = r['value']!.text.trim();
                                      if (k.isEmpty && v.isEmpty) return '';
                                      if (v.isEmpty) return k;
                                      if (k.isEmpty) return v;
                                      return '$k: $v';
                                    })
                                    .where((s) => s.isNotEmpty)
                                    .join('\n'),
                                'in_box': inBoxCtrl.text.trim(),
                                'image_url': galleryImages.isNotEmpty ? galleryImages.first : imageCtrl.text.trim(),
                                'images': () {
                                  final typed = imageCtrl.text.trim();
                                  final out = <String>[...galleryImages];
                                  if (typed.isNotEmpty && !out.contains(typed)) out.add(typed);
                                  return out.take(10).toList();
                                }(),
                                'video_url': videoCtrl.text.trim(),
                                'amazing_offer': amazing,
                                'stock': stockCtrl.text.trim().isEmpty ? null : _parseDigits(stockCtrl.text),
                                'days': _parseDigits(daysCtrl.text),
                                'description': descCtrl.text.trim(),
                                'input_prompt': promptCtrl.text.trim(),
                                'is_active': isActive,
                              });
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              karaToast(context, existing == null ? 'محصول با موفقیت ثبت شد.' : 'تغییرات محصول ذخیره شد.');
                              await _load();
                            } catch (e) {
                              setS(() => saving = false);
                              if (ctx.mounted) karaToast(ctx, e is KaraApiException ? e.message : 'ذخیره محصول ناموفق بود.', error: true);
                            }
                          },
                    icon: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_rounded),
                    label: Text(saving ? 'در حال ذخیره...' : (existing == null ? 'ثبت و انتشار محصول' : 'ذخیره تغییرات'), style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openCategorySheet() {
    final titleCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) {
        final c = KaraColors.of(ctx);
        return AlertDialog(
          backgroundColor: c.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('افزودن دسته‌بندی فروشگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
          content: _sheetField(c, 'نام دسته‌بندی', titleCtrl, hint: 'مثلاً کالای دیجیتال، اکانت، لوازم جانبی'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _digiRed, foregroundColor: Colors.white),
              onPressed: () async {
                final t = titleCtrl.text.trim();
                if (t.isEmpty) return;
                Navigator.pop(ctx);
                try {
                  await context.read<AppProvider>().api.post('/api/admin/shop/categories', {'title': t, 'is_active': true});
                  if (mounted) karaToast(context, 'دسته‌بندی «$t» اضافه شد.');
                  await _load();
                } catch (_) {
                  if (mounted) karaToast(context, 'ثبت دسته‌بندی ناموفق بود.', error: true);
                }
              },
              child: const Text('افزودن', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
            ),
          ],
        );
      },
    );
  }

  void _openBannerSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _KaraPayBannerStudioSheet(
        products: _products,
        categories: _categories,
        onSaved: _load,
      ),
    );
  }

  void _openDeliverDialog(Map<String, dynamic> order, {bool reject = false}) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) {
        final c = KaraColors.of(ctx);
        return AlertDialog(
          backgroundColor: c.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(reject ? 'رد و لغو سفارش' : 'تحویل سفارش', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
          content: _sheetField(c, reject ? 'دلیل رد سفارش' : 'اطلاعات تحویل (کد، لینک یا توضیح)', ctrl, maxLines: 3),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: reject ? c.danger : c.success, foregroundColor: Colors.white),
              onPressed: () async {
                final text = ctrl.text.trim();
                Navigator.pop(ctx);
                final id = int.tryParse('${order['id']}') ?? 0;
                try {
                  final url = reject ? '/api/admin/shop/orders/$id/reject' : '/api/admin/shop/orders/$id/deliver';
                  await context.read<AppProvider>().api.post(url, reject ? {'reason': text} : {'delivery': text});
                  if (mounted) karaToast(context, reject ? 'سفارش لغو شد.' : 'سفارش با موفقیت تحویل داده شد.');
                  await _load();
                } catch (_) {
                  if (mounted) karaToast(context, 'عملیات ناموفق بود.', error: true);
                }
              },
              child: Text(reject ? 'تأیید رد' : 'تحویل فوری', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
            ),
          ],
        );
      },
    );
  }

  Widget _sheetField(KaraColors c, String label, TextEditingController ctrl, {String? hint, int maxLines = 1, TextInputType? keyboard, bool ltr = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          maxLines: maxLines,
          keyboardType: keyboard,
          textDirection: ltr ? TextDirection.ltr : null,
          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            filled: true,
            fillColor: c.card,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _digiRed, width: 1.4)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final tabs = <({String label, IconData icon})>[
      (label: 'محصولات', icon: Icons.grid_view_rounded),
      (label: 'دسته‌ها', icon: Icons.category_rounded),
      (label: 'تبلیغات', icon: Icons.campaign_rounded),
      (label: 'سفارش‌ها', icon: Icons.shopping_bag_rounded),
    ];

    final body = Column(
      children: [
        // Luxurious Dark Command-Center Header Banner
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6)),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const KaraPayLogo(size: 46, showBorderGlow: true),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مرکز مدیریت کارا پی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                          SizedBox(height: 2),
                          Text('مدیریت هوشمند محصولات، سفارش‌ها و ارسال', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: Colors.white70)),
                        ],
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFFF7A1A), Color(0xFFE11D48)]),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          if (_tab == 1) {
                            _openCategorySheet();
                          } else if (_tab == 2) {
                            _openBannerSheet();
                          } else {
                            _openProductSheet();
                          }
                        },
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: Text(
                          _tab == 1 ? 'دسته' : (_tab == 2 ? 'بنر' : 'محصول'),
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _kpStatPill('محصول', _products.length, const Color(0xFF38BDF8)),
                    const SizedBox(width: 6),
                    _kpStatPill('دسته', _categories.length, const Color(0xFFA78BFA)),
                    const SizedBox(width: 6),
                    _kpStatPill('بنر', _banners.length, const Color(0xFFFACC15)),
                    const SizedBox(width: 6),
                    _kpStatPill('سفارش', _orders.length, const Color(0xFF34D399)),
                    const SizedBox(width: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const KaraPayShippingAdminSheet(),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.local_shipping_rounded, size: 15, color: Colors.white),
                            SizedBox(width: 4),
                            Text('ارسال', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.06, end: 0),
        ),
        // Sliding 4-tab bar
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(15), border: Border.all(color: c.cardBorder)),
            child: Row(
              children: List.generate(tabs.length, (idx) {
                final sel = _tab == idx;
                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: () => setState(() => _tab = idx),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: sel ? _digiRed : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(tabs[idx].icon, size: 13.5, color: sel ? Colors.white : c.textSecondary),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              tabs[idx].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: sel ? Colors.white : c.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: _digiRed))
              : _error != null
                  ? KaraEmpty(icon: Icons.error_outline_rounded, title: 'خطا', message: _error!)
                  : AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _tab == 0
                          ? _buildProductsTab(c)
                          : (_tab == 1 ? _buildCategoriesTab(c) : (_tab == 2 ? _buildBannersTab(c) : _buildOrdersTab(c))),
                    ),
        ),
      ],
    );

    if (widget.embedded) return body;
    return Scaffold(
      backgroundColor: c.surface,
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            KaraPayLogo(size: 28, showBorderGlow: false),
            SizedBox(width: 8),
            Text('مدیریت کارا پی', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
          ],
        ),
      ),
      body: body,
    );
  }

  Widget _buildProductsTab(KaraColors c) {
    final items = _filteredProducts;
    return RefreshIndicator(
      key: const ValueKey('shop_products'),
      onRefresh: _load,
      color: _digiRed,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          // Framed Search + Category Filter Bar
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _search = v),
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, color: c.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'جستجو در نام یا دسته محصولات...',
                    hintStyle: TextStyle(color: c.textSecondary, fontSize: 11.8, fontFamily: 'Shabnam'),
                    prefixIcon: const Icon(Icons.search_rounded, color: _digiRed, size: 20),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.close_rounded, color: c.textSecondary, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _search = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: c.surface,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: _digiRed, width: 1.3)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _catFilterPill(c, 'همه (${faFormatInt(_products.length)})', _selectedCatId == 0, () => setState(() => _selectedCatId = 0)),
                      ..._categories.map((cat) {
                        final id = int.tryParse('${cat['id'] ?? 0}') ?? 0;
                        final sel = _selectedCatId == id;
                        return _catFilterPill(c, '${cat['title'] ?? ''}', sel, () => setState(() => _selectedCatId = id));
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: KaraEmpty(
                icon: Icons.store_mall_directory_outlined,
                title: 'محصولی در این بخش یافت نشد',
                message: 'فیلتر دیگری انتخاب کنید یا با دکمه «+ محصول» کالای جدید ثبت نمایید.',
              ),
            )
          else
            ...List.generate(items.length, (idx) {
              final p = items[idx];
              final specs = p['specs'] is Map ? Map<String, dynamic>.from(p['specs']) : <String, dynamic>{};
              final img = '${specs['image_url'] ?? ''}'.trim();
              final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
              final oldPrice = int.tryParse('${specs['old_price'] ?? 0}') ?? 0;
              final disc = int.tryParse('${specs['discount_percent'] ?? 0}') ?? 0;
              final amazing = specs['amazing_offer'] == true;
              final active = p['is_active'] != false;
              final catLabel = _catName(int.tryParse('${p['category_id'] ?? 0}') ?? 0);

              return AnimatedOpacity(
                opacity: active ? 1.0 : 0.65,
                duration: const Duration(milliseconds: 220),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: amazing ? _digiRed.withValues(alpha: 0.55) : c.cardBorder,
                      width: amazing ? 1.4 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: amazing
                            ? _digiRed.withValues(alpha: 0.10)
                            : Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            // Image Thumbnail
                            SizedBox(
                              width: 84,
                              height: 84,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      color: c.surface,
                                      child: img.isNotEmpty
                                          ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.shopping_bag_rounded, color: _digiRed, size: 32))
                                          : Icon(Icons.shopping_bag_rounded, color: _digiRed.withValues(alpha: 0.7), size: 32),
                                    ),
                                  ),
                                  if (disc > 0)
                                    Positioned(
                                      top: 4,
                                      right: 4,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(color: _digiRed, borderRadius: BorderRadius.circular(99)),
                                        child: Text('${faFormatInt(disc)}%', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, fontWeight: FontWeight.w900, color: Colors.white)),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Rich Product Details
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (amazing) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(colors: [_digiRed, _digiOrange]),
                                            borderRadius: BorderRadius.circular(99),
                                          ),
                                          child: const Text('شگفت‌انگیز', style: TextStyle(fontFamily: 'Shabnam', fontSize: 8.8, fontWeight: FontWeight.w900, color: Colors.white)),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: (active ? c.success : c.textSecondary).withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(99),
                                        ),
                                        child: Text(
                                          active ? 'فعال' : 'مخفی',
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 9, fontWeight: FontWeight.w800, color: active ? c.success : c.textSecondary),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${p['title'] ?? ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    catLabel.isEmpty ? 'بدون دسته' : catLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Text(
                                        '${faFormatInt(price)} تومان',
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: active ? _digiRed : c.textSecondary),
                                      ),
                                      if (oldPrice > price) ...[
                                        const SizedBox(width: 8),
                                        Text(
                                          faFormatInt(oldPrice),
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary, decoration: TextDecoration.lineThrough),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, indent: 12, endIndent: 12, color: c.cardBorder.withValues(alpha: 0.7)),
                      // Labeled Action Bar
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: _prodActionBtn(
                                icon: Icons.edit_rounded,
                                label: 'ویرایش',
                                color: c.primary,
                                onTap: () => _openProductSheet(p),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _prodActionBtn(
                                icon: active ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                                label: active ? 'نمایش فعال' : 'مخفی‌شده',
                                color: active ? c.success : c.textSecondary,
                                onTap: () => _toggleProduct(p),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _prodActionBtn(
                                icon: Icons.delete_outline_rounded,
                                label: 'حذف',
                                color: c.danger,
                                onTap: () => _deleteProduct(int.tryParse('${p['id']}') ?? 0),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ).animate().fadeIn(delay: (idx.clamp(0, 6) * 35).ms, duration: 220.ms);
            }),
        ],
      ),
    );
  }

  Widget _catFilterPill(KaraColors c, String label, bool sel, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(left: 7),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          gradient: sel ? const LinearGradient(colors: [_digiRed, _digiOrange]) : null,
          color: sel ? null : c.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: sel ? _digiRed : c.cardBorder),
          boxShadow: sel ? [BoxShadow(color: _digiRed.withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 2))] : const [],
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textPrimary),
          ),
        ),
      ),
    );
  }

  Widget _prodActionBtn({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14.5, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: color)),
          ],
        ),
      ),
    );
  }

  Future<void> _syncKaraPayCategories() async {
    final existingTitles = _categories.map((e) => '${e['title'] ?? ''}'.trim()).toSet();
    final api = context.read<AppProvider>().api;
    int added = 0;
    for (final node in kKaraPayCategoryTree) {
      if (!existingTitles.contains(node.label)) {
        try {
          await api.post('/api/admin/shop/categories', {'title': node.label});
          added++;
        } catch (_) {}
      }
    }
    if (!mounted) return;
    karaToast(context, added > 0 ? '${faFormatInt(added)} دسته کارا پی اضافه شد.' : 'همه ۹ دسته کارا پی از قبل ثبت شده‌اند.');
    await _load();
  }

  Widget _buildCategoriesTab(KaraColors c) {
    final kpTitles = kKaraPayCategoryTree.map((e) => e.label).toSet();
    final dbByTitle = <String, Map<String, dynamic>>{
      for (final cat in _categories) '${cat['title'] ?? ''}'.trim(): cat,
    };
    final legacyCats = _categories.where((cat) => !kpTitles.contains('${cat['title'] ?? ''}'.trim())).toList();
    final missingCount = kKaraPayCategoryTree.where((n) => !dbByTitle.containsKey(n.label)).length;

    return ListView(
      key: const ValueKey('shop_cats'),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
      children: [
        // Sync Banner when any Kara Pay category is missing in DB
        if (missingCount > 0)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
                  child: const Icon(Icons.sync_rounded, color: Color(0xFF38BDF8), size: 21),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('همگام‌سازی دسته‌های کارا پی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w900)),
                      Text('${faFormatInt(missingCount)} دسته اصلی هنوز در دیتابیس ثبت نشده است', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.72), fontSize: 10)),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: _syncKaraPayCategories,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF38BDF8),
                    foregroundColor: const Color(0xFF0F172A),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('ثبت همه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ),

        // All 9 Real Kara Pay Categories (expandable sleek accordion cards)
        ...kKaraPayCategoryTree.map((node) {
          final isOpen = _expandedCats.contains(node.key);
          final dbCat = dbByTitle[node.label];
          final isSynced = dbCat != null;
          final dbId = int.tryParse('${dbCat?['id'] ?? 0}') ?? 0;
          final prodCount = isSynced
              ? _products.where((p) => (int.tryParse('${p['category_id'] ?? 0}') ?? 0) == dbId).length
              : 0;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isOpen ? node.color.withValues(alpha: 0.55) : c.cardBorder,
                width: isOpen ? 1.3 : 1,
              ),
              boxShadow: isOpen
                  ? [BoxShadow(color: node.color.withValues(alpha: 0.14), blurRadius: 12, offset: const Offset(0, 4))]
                  : const [],
            ),
            child: Column(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    setState(() {
                      if (isOpen) {
                        _expandedCats.remove(node.key);
                      } else {
                        _expandedCats.add(node.key);
                      }
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [node.color, node.color.withValues(alpha: 0.72)]),
                            borderRadius: BorderRadius.circular(13),
                            boxShadow: [BoxShadow(color: node.color.withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 3))],
                          ),
                          child: Icon(node.icon, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(node.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                              const SizedBox(height: 2),
                              Text(
                                '${faFormatInt(node.groups.length)} زیرگروه • ${faFormatInt(prodCount)} محصول',
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (isSynced ? c.success : const Color(0xFFF59E0B)).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            isSynced ? 'فعال ✓' : 'نیاز به ثبت',
                            style: TextStyle(
                              fontFamily: 'Shabnam',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: isSynced ? c.success : const Color(0xFFD97706),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        AnimatedRotation(
                          turns: isOpen ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 220),
                          child: Icon(Icons.keyboard_arrow_down_rounded, color: isOpen ? node.color : c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: !isOpen
                      ? const SizedBox.shrink()
                      : Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                          decoration: BoxDecoration(
                            border: Border(top: BorderSide(color: node.color.withValues(alpha: 0.14))),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: node.groups.map((g) {
                              final items = (g['items'] as List).map((e) => '$e').toList();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${g['title']}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: node.color)),
                                    const SizedBox(height: 5),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: items
                                          .map((it) => Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: c.surface,
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: c.cardBorder),
                                                ),
                                                child: Text(it, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w600, color: c.textPrimary)),
                                              ))
                                          .toList(),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                ),
              ],
            ),
          );
        }),

        // Legacy / Old Bot Categories cleanup section
        if (legacyCats.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.cleaning_services_rounded, color: Color(0xFFEF4444), size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'دسته‌های قدیمی ثبت‌شده (${faFormatInt(legacyCats.length)})',
                        style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFFDC2626)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...legacyCats.map((cat) {
                  final id = int.tryParse('${cat['id'] ?? 0}') ?? 0;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('${cat['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w700, color: c.textSecondary)),
                        ),
                        InkWell(
                          onTap: () => _deleteCategory(id),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: c.danger.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text('حذف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: c.danger)),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBannersTab(KaraColors c) {
    return ListView(
      key: const ValueKey('shop_banners'),
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      children: [
        if (_banners.isEmpty)
          const KaraEmpty(icon: Icons.campaign_outlined, title: 'بنر تبلیغاتی ثبت نشده', message: 'با دکمه «+ بنر» اسلایدر تبلیغاتی فروشگاه را مشابه دیجی‌کالا بسازید.')
        else
          ..._banners.map((b) {
            final col = _hexColor('${b['color'] ?? '#EF4056'}', _digiRed);
            final id = int.tryParse('${b['id'] ?? 0}') ?? 0;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [col, col.withValues(alpha: 0.72)], begin: Alignment.topRight, end: Alignment.bottomLeft),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [BoxShadow(color: col.withValues(alpha: 0.28), blurRadius: 12, offset: const Offset(0, 4))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(99)),
                        child: Text('${b['badge'] ?? 'پیشنهاد ویژه'}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () => _deleteBanner(id),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.delete_outline_rounded, size: 16, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('${b['title'] ?? ''}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800, color: Colors.white)),
                  if ('${b['subtitle'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('${b['subtitle']}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, color: Colors.white70)),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                    child: Text('${b['cta_text'] ?? 'مشاهده'}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: col)),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildOrdersTab(KaraColors c) {
    final items = _filteredOrders;
    final filters = <({String id, String label})>[
      (id: 'all', label: 'همه (${faFormatInt(_orders.length)})'),
      (id: 'pending', label: 'در انتظار'),
      (id: 'active', label: 'تحویل‌شده'),
      (id: 'cancelled', label: 'لغو‌شده'),
    ];
    return Column(
      key: const ValueKey('shop_orders'),
      children: [
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, idx) {
              final f = filters[idx];
              final sel = _orderFilter == f.id;
              return ChoiceChip(
                label: Text(f.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: sel ? Colors.white : c.textSecondary)),
                selected: sel,
                selectedColor: _digiRed,
                backgroundColor: c.card,
                onSelected: (_) => setState(() => _orderFilter = f.id),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: items.isEmpty
              ? const KaraEmpty(icon: Icons.shopping_bag_outlined, title: 'سفارشی ثبت نشده', message: 'سفارش‌های فروشگاه مستقل کارا در این بخش نمایش داده می‌شوند.')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                  itemCount: items.length,
                  itemBuilder: (_, idx) {
                    final o = items[idx];
                    final isKp = o['_is_kp'] == true;
                    final st = '${o['status'] ?? ''}';
                    final badgeColor = (st == 'active' || st == 'delivered')
                        ? c.success
                        : (st == 'shipped'
                            ? const Color(0xFF0EA5E9)
                            : ((st == 'cancelled' || st == 'rejected' || st == 'returned') ? c.danger : c.warning));
                    final badgeLabel = st == 'active' || st == 'delivered'
                        ? 'تحویل‌شده'
                        : (st == 'shipped'
                            ? 'ارسال‌شده'
                            : (st == 'preparing'
                                ? 'در حال آماده‌سازی'
                                : ((st == 'cancelled' || st == 'rejected') ? 'رد / لغو' : (st == 'returned' ? 'مرجوعی' : 'در انتظار بررسی'))));
                    final addr = (o['address'] is Map) ? Map<String, dynamic>.from(o['address'] as Map) : const <String, dynamic>{};
                    final orderItems = (o['items'] is List) ? (o['items'] as List).whereType<Map>().toList() : const <Map>[];
                    final receiptUrl = '${o['receipt_url'] ?? ''}'.trim();
                    final cleanBadgeLabel = st == 'pending_review' ? 'در انتظار تأیید رسید' : badgeLabel;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: badgeColor.withValues(alpha: 0.38), width: 1.2),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
                      ),
                      child: Theme(
                        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          initiallyExpanded: st == 'pending_review',
                          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isKp ? '${o['code'] ?? '#${o['id']}'} — ${o['shipping_label'] ?? 'پست/تیپاکس'}' : '${o['title'] ?? ''}',
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.2, fontWeight: FontWeight.w900, color: c.textPrimary),
                                ),
                              ),
                              KaraChip(label: cleanBadgeLabel, color: badgeColor, filled: true),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'خریدار: ${o['user_name'] ?? o['buyer'] ?? '—'} • ${faFormatInt(int.tryParse('${o['total'] ?? o['price'] ?? 0}') ?? 0)} تومان',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, color: c.textSecondary, fontWeight: FontWeight.w600),
                            ),
                          ),
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (orderItems.isNotEmpty) ...[
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    margin: const EdgeInsets.only(bottom: 8),
                                    decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.cardBorder)),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: orderItems.map((it) => Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 2),
                                        child: Text(
                                          '• ${faFormatInt(int.tryParse('${it['qty'] ?? 1}') ?? 1)}× ${it['title'] ?? 'محصول'}',
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w700, color: c.textPrimary),
                                        ),
                                      )).toList(),
                                    ),
                                  ),
                                ],
                                if (addr.isNotEmpty) ...[
                                  Text(
                                    'نشانی: ${addr['province'] ?? ''}، ${addr['city'] ?? ''}، ${addr['street'] ?? ''}  (کدپستی: ${addr['postal_code'] ?? '—'})',
                                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary, height: 1.5),
                                  ),
                                  if ('${addr['phone'] ?? o['user_phone'] ?? ''}'.isNotEmpty)
                                    Text('تلفن تماس: ${addr['phone'] ?? o['user_phone']}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                  const SizedBox(height: 6),
                                ],
                                if (receiptUrl.isNotEmpty) ...[
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      context.read<AppProvider>().resolveMediaUrl(receiptUrl),
                                      height: 150,
                                      width: double.infinity,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                if ('${o['tracking_code'] ?? ''}'.isNotEmpty) ...[
                                  Text('کد رهگیری: ${o['tracking_code']}', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF0EA5E9))),
                                  const SizedBox(height: 4),
                                ],
                                if ('${o['input'] ?? ''}'.isNotEmpty) ...[
                                  Text('توضیح خریدار: ${o['input']}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, color: c.primary)),
                                  const SizedBox(height: 4),
                                ],
                                if (isKp && st != 'delivered' && st != 'cancelled') ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      if (st == 'pending_review')
                                        _adminOrderBtn('تأیید رسید و ثبت سفارش', const Color(0xFF10B981), Icons.verified_rounded, () => _updateKpOrder(o, 'preparing')),
                                      if (st == 'preparing')
                                        _adminOrderBtn('ارسال + کد رهگیری', const Color(0xFF0EA5E9), Icons.local_shipping_rounded, () => _openTrackingDialog(o)),
                                      if (st == 'shipped')
                                        _adminOrderBtn('تحویل شد', const Color(0xFF10B981), Icons.done_all_rounded, () => _updateKpOrder(o, 'delivered')),
                                      _adminOrderBtn(st == 'pending_review' ? 'رد رسید' : 'لغو سفارش', c.danger, Icons.cancel_rounded, () => _updateKpOrder(o, 'cancelled')),
                                    ],
                                  ),
                                ] else if (!isKp && st != 'active' && st != 'cancelled') ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(backgroundColor: c.success, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(38), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                                          onPressed: () => _openDeliverDialog(o),
                                          icon: const Icon(Icons.check_rounded, size: 16),
                                          label: const Text('تحویل', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800)),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(foregroundColor: c.danger, side: BorderSide(color: c.danger.withValues(alpha: 0.4)), minimumSize: const Size.fromHeight(38), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                                          onPressed: () => _openDeliverDialog(o, reject: true),
                                          icon: const Icon(Icons.close_rounded, size: 16),
                                          label: const Text('رد / اعلام مشکل', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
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
    );
  }

  Widget _kpStatPill(String label, int count, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              Text(faFormatInt(count), style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: color)),
              Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: Colors.white.withValues(alpha: 0.78), fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );

  Widget _adminOrderBtn(String label, Color color, IconData icon, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: color)),
            ],
          ),
        ),
      );

  Future<void> _updateKpOrder(Map<String, dynamic> o, String status, {String? trackingCode}) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/shop/karapay-orders/${o['id']}/status', {
        'status': status,
        if (trackingCode != null) 'tracking_code': trackingCode,
      });
      if (!mounted) return;
      karaToast(context, 'وضعیت سفارش به‌روزرسانی شد و به خریدار اطلاع داده شد.');
      _load();
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در به‌روزرسانی وضعیت سفارش.', error: true);
    }
  }

  Future<void> _openTrackingDialog(Map<String, dynamic> o) async {
    final ctrl = TextEditingController(text: '${o['tracking_code'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ثبت کد رهگیری پست / تیپاکس', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900)),
        content: TextField(
          controller: ctrl,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(hintText: 'کد رهگیری مرسوله'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت و ارسال اعلان')),
        ],
      ),
    );
    final code = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true) {
      await _updateKpOrder(o, 'shipped', trackingCode: code);
    }
  }
}


// =============================================================================
// استودیو هوشمند و لایو طراحی بنر کارا پی (هماهنگ با ۱۲ افکت انیمیشنی صفحه اصلی)
// =============================================================================

Color _kpParseHex(String raw, Color fallback) {
  final s = raw.replaceAll('#', '').trim();
  if (s.length == 6) {
    final v = int.tryParse('FF$s', radix: 16);
    if (v != null) return Color(v);
  }
  return fallback;
}

class _KaraPayBannerStudioSheet extends StatefulWidget {
  final List<Map<String, dynamic>> products;
  final List<Map<String, dynamic>> categories;
  final Future<void> Function() onSaved;

  const _KaraPayBannerStudioSheet({
    required this.products,
    required this.categories,
    required this.onSaved,
  });

  @override
  State<_KaraPayBannerStudioSheet> createState() => _KaraPayBannerStudioSheetState();
}

class _KaraPayBannerStudioSheetState extends State<_KaraPayBannerStudioSheet> with SingleTickerProviderStateMixin {
  final _titleCtrl = TextEditingController();
  final _subCtrl = TextEditingController();
  final _badgeCtrl = TextEditingController(text: 'پیشنهاد شگفت‌انگیز');
  final _ctaCtrl = TextEditingController(text: 'مشاهده و خرید');
  late final AnimationController _anim;

  String _c1 = '#E11D48';
  String _c2 = '#F97316';
  String _style = 'aurora';
  String _font = 'Shabnam';
  String _linkType = 'none'; // none | product | category
  String _linkTarget = '';
  bool _aiBusy = false;
  bool _saving = false;
  int _presetIdx = 0;

  static const _themes = <({String name, String c1, String c2})>[
    (name: 'دیجی‌کالایی', c1: '#E11D48', c2: '#F97316'),
    (name: 'مشکی طلایی', c1: '#0F172A', c2: '#D97706'),
    (name: 'اقیانوسی', c1: '#1E3A8A', c2: '#0EA5E9'),
    (name: 'زمردی لوکس', c1: '#065F46', c2: '#10B981'),
    (name: 'بنفش کارا', c1: '#4C1D95', c2: '#7C3AED'),
    (name: 'سایبرپانک', c1: '#3B0764', c2: '#06B6D4'),
    (name: 'رزگلد پرمیوم', c1: '#4C0519', c2: '#FB7185'),
    (name: 'غروب آفتاب', c1: '#9A3412', c2: '#F43F5E'),
    (name: 'نیلی سایبری', c1: '#312E81', c2: '#6366F1'),
    (name: 'کهربایی', c1: '#78350F', c2: '#F59E0B'),
    (name: 'فیروزه‌ای', c1: '#164E63', c2: '#06B6D4'),
    (name: 'گرافیت نقره', c1: '#111827', c2: '#475569'),
    (name: 'ارغوانی نئون', c1: '#581C87', c2: '#D946EF'),
    (name: 'مریخی آتشین', c1: '#7C2D12', c2: '#DC2626'),
  ];

  static const _aiPresets = <Map<String, String>>[
    {
      'title': 'جشنواره بزرگ کارا پی تا ۵۰٪ تخفیف!',
      'sub': 'ارسال سریع با پست پیشتاز و تیپاکس به سراسر ایران',
      'badge': 'پیشنهاد ویژه امروز',
      'cta': 'شروع خرید',
      'c1': '#E11D48',
      'c2': '#F97316',
      'style': 'diagonal',
    },
    {
      'title': 'ارسال رایگان به سراسر کشور',
      'sub': 'برای خریدهای بالای ۲.۵ میلیون تومان با پست پیشتاز',
      'badge': 'ارسال اکسپرس',
      'cta': 'مشاهده محصولات',
      'c1': '#1E3A8A',
      'c2': '#0EA5E9',
      'style': 'waves',
    },
    {
      'title': 'کالکشن ویژه و پرفروش هفته',
      'sub': 'ضمانت اصالت کالا و پشتیبانی ۲۴ ساعته کارا پی',
      'badge': 'پرفروش‌ترین‌ها',
      'cta': 'دیدن پیشنهادها',
      'c1': '#0F172A',
      'c2': '#D97706',
      'style': 'particles',
    },
  ];

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    _titleCtrl.dispose();
    _subCtrl.dispose();
    _badgeCtrl.dispose();
    _ctaCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickStyle() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.68),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99))),
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: Color(0xFFF43F5E), size: 20),
                  SizedBox(width: 8),
                  Text('انتخاب افکت انیمیشنی (۱۲ طرح لایو)', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.8, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Flexible(
              child: ListView.separated(
                padding: const EdgeInsets.all(14),
                shrinkWrap: true,
                itemCount: kKaraBannerStyles.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final st = kKaraBannerStyles[i];
                  final sel = _style == st.key;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() => _style = st.key);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFFF43F5E).withValues(alpha: 0.16) : const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sel ? const Color(0xFFF43F5E) : Colors.white10),
                      ),
                      child: Row(
                        children: [
                          Icon(st.icon, size: 19, color: Colors.white),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(st.label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
                                Text(st.desc, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.6), fontSize: 10)),
                              ],
                            ),
                          ),
                          if (sel) const Icon(Icons.check_circle_rounded, color: Color(0xFFFB7185), size: 20),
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

  Future<void> _pickTheme() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.68),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99))),
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                children: [
                  Icon(Icons.palette_rounded, color: Color(0xFFF43F5E), size: 20),
                  SizedBox(width: 8),
                  Text('انتخاب تم رنگی گرادیانت', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.8, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Flexible(
              child: GridView.builder(
                padding: const EdgeInsets.all(14),
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 2.35),
                itemCount: _themes.length,
                itemBuilder: (_, i) {
                  final th = _themes[i];
                  final sel = _c1 == th.c1 && _c2 == th.c2;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() {
                        _c1 = th.c1;
                        _c2 = th.c2;
                      });
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [_kpParseHex(th.c1, Colors.red), _kpParseHex(th.c2, Colors.orange)]),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sel ? Colors.white : Colors.white24, width: sel ? 2.2 : 1),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: Text(th.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900))),
                          if (sel) const Icon(Icons.check_circle_rounded, color: Colors.white, size: 17),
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

  Future<void> _save() async {
    final t = _titleCtrl.text.trim();
    if (t.isEmpty) {
      karaToast(context, 'عنوان بنر را وارد کنید یا از دکمه AI استفاده کنید.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/shop/banners', {
        'title': t,
        'subtitle': _subCtrl.text.trim(),
        'badge': _badgeCtrl.text.trim(),
        'cta_text': _ctaCtrl.text.trim(),
        'color': _c1,
        'color2': _c2,
        'style': _style,
        'font': _font,
        'link_type': _linkType,
        'link_target': _linkTarget,
        'active': true,
      });
      if (!mounted) return;
      karaToast(context, 'بنر هوشمند در کارا پی منتشر شد.');
      Navigator.pop(context);
      await widget.onSaved();
    } catch (_) {
      if (mounted) karaToast(context, 'ثبت بنر ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c1 = _kpParseHex(_c1, const Color(0xFFE11D48));
    final c2 = _kpParseHex(_c2, const Color(0xFFF97316));
    final selStyle = kKaraBannerStyles.firstWhere((s) => s.key == _style, orElse: () => kKaraBannerStyles.first);
    final selTheme = _themes.firstWhere((t) => t.c1 == _c1 && t.c2 == _c2, orElse: () => _themes.first);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      decoration: const BoxDecoration(
        color: Color(0xFF0B1120),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
            child: Column(
              children: [
                Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99))),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Expanded(
                      child: Text('استودیو هوشمند بنر کارا پی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _aiBusy
                          ? null
                          : () async {
                              setState(() => _aiBusy = true);
                              await Future.delayed(const Duration(milliseconds: 280));
                              final pr = _aiPresets[_presetIdx % _aiPresets.length];
                              _presetIdx++;
                              if (!mounted) return;
                              setState(() {
                                _titleCtrl.text = pr['title']!;
                                _subCtrl.text = pr['sub']!;
                                _badgeCtrl.text = pr['badge']!;
                                _ctaCtrl.text = pr['cta']!;
                                _c1 = pr['c1']!;
                                _c2 = pr['c2']!;
                                _style = pr['style']!;
                                _aiBusy = false;
                              });
                            },
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFACC15), foregroundColor: const Color(0xFF0F172A)),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                      label: const Text('طراحی با AI', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Live Animated Preview (uses shared 12 FX CustomPainter!)
                AnimatedBuilder(
                  animation: _anim,
                  builder: (_, __) => Container(
                    height: 128,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [c1, c2], begin: Alignment.topRight, end: Alignment.bottomLeft),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: c2.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
                    ),
                    child: Stack(
                      children: [
                        KaraBannerFxLayer(style: _style, progress: _anim.value, c1: c1, c2: c2),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_badgeCtrl.text.trim().isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(99)),
                                  child: Text(_badgeCtrl.text.trim(), style: TextStyle(fontFamily: _font, fontFamilyFallback: const ['Shabnam'], color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                                ),
                              const SizedBox(height: 5),
                              Text(
                                _titleCtrl.text.trim().isEmpty ? 'عنوان تبلیغاتی شما اینجاست' : _titleCtrl.text.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: _font, fontFamilyFallback: const ['Shabnam'], color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _subCtrl.text.trim().isEmpty ? 'توضیح کوتاه یا مزیت ویژه کارا پی' : _subCtrl.text.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: _font, fontFamilyFallback: const ['Shabnam'], color: Colors.white.withValues(alpha: 0.88), fontSize: 11),
                              ),
                              if (_ctaCtrl.text.trim().isNotEmpty) ...[
                                const SizedBox(height: 7),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3.5),
                                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                                  child: Text(_ctaCtrl.text.trim(), style: TextStyle(fontFamily: _font, fontFamilyFallback: const ['Shabnam'], color: c1, fontSize: 10, fontWeight: FontWeight.w900)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).viewInsets.bottom + 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _input(_titleCtrl, 'عنوان بنر *'),
                  const SizedBox(height: 9),
                  _input(_subCtrl, 'زیرعنوان'),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(child: _input(_badgeCtrl, 'برچسب بالا')),
                      const SizedBox(width: 9),
                      Expanded(child: _input(_ctaCtrl, 'متن دکمه')),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _pickerBtn('طرح انیمیشنی', selStyle.label, Icon(selStyle.icon, size: 16, color: const Color(0xFFFB7185)), _pickStyle),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: _pickerBtn(
                          'تم رنگی',
                          selTheme.name,
                          Container(width: 22, height: 15, decoration: BoxDecoration(gradient: LinearGradient(colors: [c1, c2]), borderRadius: BorderRadius.circular(5))),
                          _pickTheme,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('فونت بنر', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Row(
                    children: ['Shabnam', 'Estedad', 'Poppins'].map((f) {
                      final sel = _font == f;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _font = f),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: sel ? c1 : const Color(0xFF131C31),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: sel ? Colors.white : Colors.white12),
                            ),
                            child: Center(
                              child: Text(
                                f == 'Shabnam' ? 'شبنم' : (f == 'Estedad' ? 'استعداد' : 'پاپینز'),
                                style: TextStyle(fontFamily: f, color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  const Text('مقصد کلیک کاربر', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      ('none', 'بدون لینک'),
                      ('product', 'محصول'),
                      ('category', 'دسته‌بندی'),
                    ].map((opt) {
                      final sel = _linkType == opt.$1;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _linkType = opt.$1;
                            if (opt.$1 == 'none') _linkTarget = '';
                            if (opt.$1 == 'product' && widget.products.isNotEmpty) _linkTarget = '${widget.products.first['id']}';
                            if (opt.$1 == 'category' && widget.categories.isNotEmpty) _linkTarget = '${widget.categories.first['title']}';
                          }),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: sel ? const Color(0xFF10B981) : const Color(0xFF131C31),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: sel ? Colors.white : Colors.white12),
                            ),
                            child: Center(child: Text(opt.$2, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800))),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c1,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.campaign_rounded),
                    label: Text(_saving ? 'در حال انتشار...' : 'انتشار بنر تبلیغاتی', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _input(TextEditingController ctrl, String label) => TextField(
        controller: ctrl,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 11),
          filled: true,
          fillColor: const Color(0xFF131C31),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white12)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white12)),
        ),
      );

  Widget _pickerBtn(String label, String value, Widget leading, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF131C31),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white54, fontSize: 9.2)),
                    Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white54, size: 18),
            ],
          ),
        ),
      );
}
