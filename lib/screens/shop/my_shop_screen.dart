import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import '../../widgets/kara_pay_logo.dart';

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
    final priceCtrl = TextEditingController(text: (int.tryParse('${existing?['price'] ?? 0}') ?? 0) > 0 ? '${existing?['price']}' : '');
    final oldPriceCtrl = TextEditingController(text: (int.tryParse('${specs['old_price'] ?? 0}') ?? 0) > 0 ? '${specs['old_price']}' : '');
    final stockCtrl = TextEditingController(text: existing?['stock'] == null ? '' : '${existing?['stock']}');
    final daysCtrl = TextEditingController(text: (int.tryParse('${existing?['days'] ?? 0}') ?? 0) > 0 ? '${existing?['days']}' : '');
    final warrantyCtrl = TextEditingController(text: '${specs['warranty'] ?? ''}');
    final imageCtrl = TextEditingController(text: '${specs['image_url'] ?? ''}');
    final descCtrl = TextEditingController(text: '${existing?['description'] ?? ''}');
    final promptCtrl = TextEditingController(text: '${existing?['input_prompt'] ?? specs['input_prompt'] ?? ''}');
    int catId = int.tryParse('${existing?['category_id'] ?? 0}') ?? 0;
    bool amazing = specs['amazing_offer'] == true;
    bool isActive = existing == null ? true : existing['is_active'] != false;
    bool saving = false;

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
                  Text('دسته‌بندی محصول', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: Text('بدون دسته', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: catId == 0 ? Colors.white : c.textPrimary)),
                        selected: catId == 0,
                        selectedColor: _digiRed,
                        backgroundColor: c.card,
                        onSelected: (_) => setS(() => catId = 0),
                      ),
                      ..._categories.map((cat) {
                        final id = int.tryParse('${cat['id'] ?? 0}') ?? 0;
                        final sel = catId == id;
                        return ChoiceChip(
                          label: Text('${cat['title'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: sel ? Colors.white : c.textPrimary)),
                          selected: sel,
                          selectedColor: _digiRed,
                          backgroundColor: c.card,
                          onSelected: (_) => setS(() => catId = id),
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _sheetField(c, 'قیمت فروش (تومان) *', priceCtrl, keyboard: TextInputType.number, ltr: true)),
                      const SizedBox(width: 8),
                      Expanded(child: _sheetField(c, 'قیمت قبل تخفیف', oldPriceCtrl, keyboard: TextInputType.number, ltr: true)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _sheetField(c, 'موجودی (خالی=نامحدود)', stockCtrl, keyboard: TextInputType.number, ltr: true)),
                      const SizedBox(width: 8),
                      Expanded(child: _sheetField(c, 'مدت اعتبار (روز)', daysCtrl, keyboard: TextInputType.number, ltr: true)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _sheetField(c, 'لینک تصویر محصول', imageCtrl, hint: 'https://...', ltr: true),
                  const SizedBox(height: 10),
                  _sheetField(c, 'توضیحات و ویژگی‌های محصول', descCtrl, hint: 'مشخصات فنی، اقلام همراه و توضیحات کامل...', maxLines: 3),
                  const SizedBox(height: 10),
                  _sheetField(c, 'درخواست اطلاعات از خریدار (اختیاری)', promptCtrl, hint: 'مثلاً آدرس ارسال، رنگ دلخواه یا ایمیل فعال‌سازی'),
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
                                'image_url': imageCtrl.text.trim(),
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
    final titleCtrl = TextEditingController();
    final subCtrl = TextEditingController();
    final badgeCtrl = TextEditingController(text: 'پیشنهاد شگفت‌انگیز');
    final ctaCtrl = TextEditingController(text: 'مشاهده و خرید');
    final imgCtrl = TextEditingController();
    String selectedColor = '#E11D48';
    String selectedColor2 = '#F97316';
    String selectedFont = 'Shabnam';
    String linkType = 'none'; // none | product | category
    String linkTarget = '';
    bool aiBusy = false;

    const themes = <Map<String, String>>[
      {'name': 'دیجی‌کالایی', 'c1': '#E11D48', 'c2': '#F97316'},
      {'name': 'مشکی طلایی', 'c1': '#0F172A', 'c2': '#B45309'},
      {'name': 'اقیانوسی', 'c1': '#0284C7', 'c2': '#06B6D4'},
      {'name': 'زمردی', 'c1': '#059669', 'c2': '#10B981'},
      {'name': 'بنفش لوکس', 'c1': '#6D28D9', 'c2': '#EC4899'},
      {'name': 'غروب', 'c1': '#EA580C', 'c2': '#EAB308'},
      {'name': 'زرشکی', 'c1': '#9F1239', 'c2': '#FB7185'},
      {'name': 'سرمه‌ای', 'c1': '#1E1B4B', 'c2': '#3B82F6'},
    ];
    const fonts = ['Shabnam', 'Estedad', 'Poppins'];
    const aiPresets = <Map<String, String>>[
      {
        'title': 'جشنواره بزرگ کارا پی تا ۵۰٪ تخفیف!',
        'sub': 'ارسال سریع با پست پیشتاز و تیپاکس به سراسر ایران',
        'badge': 'پیشنهاد ویژه امروز',
        'cta': 'شروع خرید',
        'c1': '#E11D48',
        'c2': '#F97316',
      },
      {
        'title': 'ارسال رایگان به سراسر کشور',
        'sub': 'برای خریدهای بالای ۲.۵ میلیون تومان با پست پیشتاز',
        'badge': 'ارسال اکسپرس',
        'cta': 'مشاهده محصولات',
        'c1': '#0284C7',
        'c2': '#06B6D4',
      },
      {
        'title': 'کالکشن ویژه و پرفروش هفته',
        'sub': 'ضمانت اصالت کالا و پشتیبانی ۲۴ ساعته کارا پی',
        'badge': 'پرفروش‌ترین‌ها',
        'cta': 'دیدن پیشنهادها',
        'c1': '#0F172A',
        'c2': '#B45309',
      },
    ];
    int presetIdx = 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final c = KaraColors.of(ctx);
          final c1 = _hexColor(selectedColor, _digiRed);
          final c2 = _hexColor(selectedColor2, _digiOrange);
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.90),
            padding: EdgeInsets.fromLTRB(18, 12, 18, 22 + MediaQuery.of(ctx).viewInsets.bottom),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(color: c.cardBorder),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text('استودیو هوشمند طراحی بنر', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15.5, fontWeight: FontWeight.w900)),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: aiBusy
                            ? null
                            : () async {
                                setS(() => aiBusy = true);
                                try {
                                  final pr = aiPresets[presetIdx % aiPresets.length];
                                  presetIdx++;
                                  await Future.delayed(const Duration(milliseconds: 350));
                                  setS(() {
                                    titleCtrl.text = pr['title']!;
                                    subCtrl.text = pr['sub']!;
                                    badgeCtrl.text = pr['badge']!;
                                    ctaCtrl.text = pr['cta']!;
                                    selectedColor = pr['c1']!;
                                    selectedColor2 = pr['c2']!;
                                  });
                                } finally {
                                  setS(() => aiBusy = false);
                                }
                              },
                        icon: aiBusy
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.auto_awesome_rounded, size: 16),
                        label: const Text('طراحی با AI', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // LIVE INTERACTIVE BANNER PREVIEW
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [c1, c2], begin: Alignment.topRight, end: Alignment.bottomLeft),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: c1.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (badgeCtrl.text.trim().isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(99)),
                            child: Text(badgeCtrl.text.trim(), style: TextStyle(fontFamily: selectedFont, fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          titleCtrl.text.trim().isEmpty ? 'عنوان تبلیغاتی شما اینجاست' : titleCtrl.text.trim(),
                          style: TextStyle(fontFamily: selectedFont, fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subCtrl.text.trim().isEmpty ? 'توضیح کوتاه یا مزیت ویژه فروشگاه کارا پی' : subCtrl.text.trim(),
                          style: TextStyle(fontFamily: selectedFont, fontFamilyFallback: const ['Shabnam'], fontSize: 11.2, color: Colors.white.withValues(alpha: 0.88)),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                          child: Text(
                            ctaCtrl.text.trim().isEmpty ? 'خرید کنید' : ctaCtrl.text.trim(),
                            style: TextStyle(fontFamily: selectedFont, fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w900, color: c1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: titleCtrl,
                    onChanged: (_) => setS(() {}),
                    decoration: InputDecoration(labelText: 'عنوان بنر *', hintText: 'مثلاً جشنواره تخفیف تا ۵۰٪!', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: subCtrl,
                    onChanged: (_) => setS(() {}),
                    decoration: InputDecoration(labelText: 'زیرعنوان', hintText: 'ارسال سریع با پست و تیپاکس', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: badgeCtrl,
                          onChanged: (_) => setS(() {}),
                          decoration: InputDecoration(labelText: 'برچسب بالا', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: ctaCtrl,
                          onChanged: (_) => setS(() {}),
                          decoration: InputDecoration(labelText: 'متن دکمه', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('انتخاب تم رنگی گرادیانی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textSecondary)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: themes.map((th) {
                      final sel = selectedColor == th['c1'] && selectedColor2 == th['c2'];
                      final tc1 = _hexColor(th['c1']!, _digiRed);
                      final tc2 = _hexColor(th['c2']!, _digiOrange);
                      return GestureDetector(
                        onTap: () => setS(() {
                          selectedColor = th['c1']!;
                          selectedColor2 = th['c2']!;
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [tc1, tc2]),
                            borderRadius: BorderRadius.circular(11),
                            border: sel ? Border.all(color: Colors.white, width: 2.2) : null,
                            boxShadow: sel ? [BoxShadow(color: tc1.withValues(alpha: 0.45), blurRadius: 8)] : const [],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (sel) const Icon(Icons.check_rounded, size: 13, color: Colors.white),
                              if (sel) const SizedBox(width: 3),
                              Text(th['name']!, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white)),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Text('فونت بنر', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textSecondary)),
                  const SizedBox(height: 6),
                  Row(
                    children: fonts.map((f) {
                      final sel = selectedFont == f;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: ChoiceChip(
                            label: Text(f == 'Shabnam' ? 'شبنم' : (f == 'Estedad' ? 'استعداد' : 'پاپینز'), style: TextStyle(fontFamily: f, fontSize: 11.5, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textPrimary)),
                            selected: sel,
                            selectedColor: c1,
                            backgroundColor: c.card,
                            onSelected: (_) => setS(() => selectedFont = f),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Text('لینک کلیک روی بنر (مقصد کاربر)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textSecondary)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      ChoiceChip(label: const Text('بدون لینک', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11)), selected: linkType == 'none', onSelected: (_) => setS(() { linkType = 'none'; linkTarget = ''; })),
                      const SizedBox(width: 6),
                      ChoiceChip(label: const Text('محصول', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11)), selected: linkType == 'product', onSelected: (_) => setS(() { linkType = 'product'; linkTarget = _products.isNotEmpty ? '${_products.first['id']}' : ''; })),
                      const SizedBox(width: 6),
                      ChoiceChip(label: const Text('دسته‌بندی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11)), selected: linkType == 'category', onSelected: (_) => setS(() { linkType = 'category'; linkTarget = _categories.isNotEmpty ? '${_categories.first['title']}' : ''; })),
                    ],
                  ),
                  if (linkType == 'product' && _products.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _products.any((p) => '${p['id']}' == linkTarget) ? linkTarget : '${_products.first['id']}',
                      decoration: InputDecoration(labelText: 'انتخاب محصول مقصد', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                      items: _products.map((p) => DropdownMenuItem(value: '${p['id']}', child: Text('${p['title']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12)))).toList(),
                      onChanged: (v) => setS(() => linkTarget = v ?? ''),
                    ),
                  ],
                  if (linkType == 'category' && _categories.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _categories.any((ct) => '${ct['title']}' == linkTarget) ? linkTarget : '${_categories.first['title']}',
                      decoration: InputDecoration(labelText: 'انتخاب دسته‌بندی مقصد', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                      items: _categories.map((ct) => DropdownMenuItem(value: '${ct['title']}', child: Text('${ct['title']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12)))).toList(),
                      onChanged: (v) => setS(() => linkTarget = v ?? ''),
                    ),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c1,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final t = titleCtrl.text.trim();
                      if (t.isEmpty) {
                        karaToast(context, 'عنوان بنر را وارد کنید یا از دکمه AI استفاده کنید.', error: true);
                        return;
                      }
                      Navigator.pop(ctx);
                      try {
                        await context.read<AppProvider>().api.post('/api/admin/shop/banners', {
                          'title': t,
                          'subtitle': subCtrl.text.trim(),
                          'badge': badgeCtrl.text.trim(),
                          'cta_text': ctaCtrl.text.trim(),
                          'image_url': imgCtrl.text.trim(),
                          'color': selectedColor,
                          'color2': selectedColor2,
                          'font': selectedFont,
                          'link_type': linkType,
                          'link_target': linkTarget,
                          'active': true,
                        });
                        if (mounted) karaToast(context, 'بنر هوشمند در کارا پی منتشر شد.');
                        await _load();
                      } catch (_) {
                        if (mounted) karaToast(context, 'ثبت بنر ناموفق بود.', error: true);
                      }
                    },
                    icon: const Icon(Icons.campaign_rounded),
                    label: const Text('انتشار بنر تبلیغاتی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
            ),
          );
        },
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
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          // Search box
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _search = v),
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
            decoration: InputDecoration(
              hintText: 'جستجو در محصولات فروشگاه...',
              hintStyle: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
              prefixIcon: Icon(Icons.search_rounded, color: c.textSecondary, size: 20),
              filled: true,
              fillColor: c.card,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
            ),
          ),
          const SizedBox(height: 8),
          // Category filter bar
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: Text('همه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: _selectedCatId == 0 ? Colors.white : c.textSecondary)),
                  selected: _selectedCatId == 0,
                  selectedColor: _digiRed,
                  backgroundColor: c.card,
                  onSelected: (_) => setState(() => _selectedCatId = 0),
                ),
                const SizedBox(width: 6),
                ..._categories.map((cat) {
                  final id = int.tryParse('${cat['id'] ?? 0}') ?? 0;
                  final sel = _selectedCatId == id;
                  return Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text('${cat['title'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: sel ? Colors.white : c.textSecondary)),
                      selected: sel,
                      selectedColor: _digiRed,
                      backgroundColor: c.card,
                      onSelected: (_) => setState(() => _selectedCatId = id),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: KaraEmpty(
                icon: Icons.store_mall_directory_outlined,
                title: 'کارا پی آماده ثبت محصول است',
                message: 'تمام محصولات قدیمی ربات پاک‌سازی شدند. با دکمه «+ محصول» اولین محصول فروشگاه را اضافه کنید.',
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.72,
              ),
              itemCount: items.length,
              itemBuilder: (_, idx) {
                final p = items[idx];
                final specs = p['specs'] is Map ? Map<String, dynamic>.from(p['specs']) : <String, dynamic>{};
                final img = '${specs['image_url'] ?? ''}'.trim();
                final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
                final oldPrice = int.tryParse('${specs['old_price'] ?? 0}') ?? 0;
                final disc = int.tryParse('${specs['discount_percent'] ?? 0}') ?? 0;
                final amazing = specs['amazing_offer'] == true;
                final active = p['is_active'] != false;
                return Container(
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: amazing ? _digiRed.withValues(alpha: 0.55) : c.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
                              child: Container(
                                width: double.infinity,
                                color: c.surface,
                                child: img.isNotEmpty
                                    ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.shopping_bag_rounded, color: _digiRed, size: 34))
                                    : Icon(Icons.shopping_bag_rounded, color: _digiRed.withValues(alpha: 0.7), size: 34),
                              ),
                            ),
                            if (disc > 0)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: _digiRed, borderRadius: BorderRadius.circular(99)),
                                  child: Text('${faFormatInt(disc)}%', style: const TextStyle(fontFamily: 'Poppins', fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                                ),
                              ),
                            if (amazing)
                              Positioned(
                                top: 6,
                                left: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: _digiOrange, borderRadius: BorderRadius.circular(99)),
                                  child: const Text('شگفت‌انگیز', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 8.5, fontWeight: FontWeight.w800, color: Colors.white)),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(9),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${p['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary)),
                            Text(_catName(int.tryParse('${p['category_id'] ?? 0}') ?? 0), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.5, color: c.textSecondary)),
                            const SizedBox(height: 4),
                            if (oldPrice > price)
                              Text('${faFormatInt(oldPrice)}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.5, color: c.textSecondary, decoration: TextDecoration.lineThrough)),
                            Text('${faFormatInt(price)} تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: active ? _digiRed : c.textSecondary)),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                InkWell(onTap: () => _openProductSheet(p), child: Icon(Icons.edit_rounded, size: 17, color: c.primary)),
                                InkWell(onTap: () => _toggleProduct(p), child: Icon(active ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 17, color: active ? c.success : c.textSecondary)),
                                InkWell(onTap: () => _deleteProduct(int.tryParse('${p['id']}') ?? 0), child: Icon(Icons.delete_outline_rounded, size: 17, color: c.danger)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ).animate().fadeIn(delay: (idx.clamp(0, 6) * 35).ms, duration: 220.ms);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildCategoriesTab(KaraColors c) {
    return ListView(
      key: const ValueKey('shop_cats'),
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      children: [
        if (_categories.isEmpty)
          const KaraEmpty(icon: Icons.category_outlined, title: 'دسته‌بندی ثبت نشده', message: 'با دکمه «+ دسته» دسته‌بندی‌های فروشگاه را بسازید.')
        else
          ..._categories.map((cat) {
            final id = int.tryParse('${cat['id'] ?? 0}') ?? 0;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: _digiRed.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.category_rounded, color: _digiRed, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${cat['title'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary))),
                  IconButton(
                    icon: Icon(Icons.delete_outline_rounded, color: c.danger, size: 20),
                    onPressed: () => _deleteCategory(id),
                  ),
                ],
              ),
            );
          }),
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
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: badgeColor.withValues(alpha: 0.35), width: 1.2),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isKp ? '${o['code'] ?? '#${o['id']}'} — ${o['shipping_label'] ?? 'پست/تیپاکس'}' : '${o['title'] ?? ''}',
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                                ),
                              ),
                              KaraChip(label: badgeLabel, color: badgeColor, filled: true),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'خریدار: ${o['user_name'] ?? o['buyer'] ?? '—'} • ${faFormatInt(int.tryParse('${o['total'] ?? o['price'] ?? 0}') ?? 0)} تومان',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, color: c.textSecondary, fontWeight: FontWeight.w600),
                          ),
                          if (addr.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'آدرس: ${addr['province'] ?? ''}، ${addr['city'] ?? ''}، ${addr['street'] ?? ''}  (کدپستی: ${addr['postal_code'] ?? '—'})',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary, height: 1.5),
                            ),
                          ],
                          if ('${o['tracking_code'] ?? ''}'.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text('کد رهگیری: ${o['tracking_code']}', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF0EA5E9))),
                          ],
                          if ('${o['input'] ?? ''}'.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text('توضیح خریدار: ${o['input']}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, color: c.primary)),
                          ],
                          if (isKp && st != 'delivered' && st != 'cancelled') ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (st == 'pending_review')
                                  _adminOrderBtn('تأیید و آماده‌سازی', const Color(0xFF10B981), Icons.check_circle_rounded, () => _updateKpOrder(o, 'preparing')),
                                if (st == 'preparing' || st == 'pending_review')
                                  _adminOrderBtn('ارسال + کد رهگیری', const Color(0xFF0EA5E9), Icons.local_shipping_rounded, () => _openTrackingDialog(o)),
                                if (st == 'shipped')
                                  _adminOrderBtn('تحویل شد', const Color(0xFF10B981), Icons.done_all_rounded, () => _updateKpOrder(o, 'delivered')),
                                _adminOrderBtn('رد / لغو', c.danger, Icons.cancel_rounded, () => _updateKpOrder(o, 'cancelled')),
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
