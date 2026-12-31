import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';

class KaraPayProductDetailScreen extends StatefulWidget {
  final Map<String, dynamic> product;
  final String baseUrl;
  final void Function(String variant) onAddToCart;

  const KaraPayProductDetailScreen({
    super.key,
    required this.product,
    required this.baseUrl,
    required this.onAddToCart,
  });

  @override
  State<KaraPayProductDetailScreen> createState() => _KaraPayProductDetailScreenState();
}

class _KaraPayProductDetailScreenState extends State<KaraPayProductDetailScreen> {
  final PageController _imgPageCtrl = PageController();
  int _imgIdx = 0;
  String _selectedColor = '';
  bool _fav = false;
  bool _specsExpanded = false;
  bool _descExpanded = false;

  @override
  void dispose() {
    _imgPageCtrl.dispose();
    super.dispose();
  }

  void _openLightbox(List<String> urls, int startIdx) {
    if (urls.isEmpty) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.96),
      builder: (ctx) => Stack(
        children: [
          PageView.builder(
            controller: PageController(initialPage: startIdx),
            itemCount: urls.length,
            itemBuilder: (_, i) => Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.5,
                child: Image.network(urls[i], fit: BoxFit.contain),
              ),
            ),
          ),
          Positioned(
            top: 28,
            left: 16,
            child: IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
            ),
          ),
        ],
      ),
    );
  }

  static const _colorMap = <String, Color>{
    'مشکی': Color(0xFF1F2937),
    'سفید': Color(0xFFF8FAFC),
    'نقره‌ای': Color(0xFFCBD5E1),
    'طلایی': Color(0xFFD97706),
    'آبی': Color(0xFF2563EB),
    'قرمز': Color(0xFFDC2626),
    'سبز': Color(0xFF16A34A),
    'بنفش': Color(0xFF7C3AED),
    'صورتی': Color(0xFFEC4899),
    'خاکستری': Color(0xFF64748B),
    'نارنجی': Color(0xFFFF6B00),
    'قهوه‌ای': Color(0xFF78350F),
    'زرد': Color(0xFFEAB308),
    'سرمه‌ای': Color(0xFF1E3A8A),
  };

  @override
  void initState() {
    super.initState();
    final specs = (widget.product['specs'] is Map)
        ? Map<String, dynamic>.from(widget.product['specs'] as Map)
        : const <String, dynamic>{};
    final colors = (specs['colors'] is List)
        ? (specs['colors'] as List).map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    if (colors.isNotEmpty) {
      _selectedColor = colors.first;
    }
  }

  String _resolveUrl(String raw) {
    final r = raw.trim();
    if (r.isEmpty) return '';
    if (r.startsWith('http://') || r.startsWith('https://')) return r;
    return r.startsWith('/') ? '${widget.baseUrl}$r' : '${widget.baseUrl}/$r';
  }

  List<String> _splitLines(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return const [];
    return cleaned
        .split(RegExp(r'[\n\r]+|•|\|'))
        .map((e) => e.trim().replaceFirst(RegExp(r'^[-–—*]\s*'), ''))
        .where((e) => e.isNotEmpty)
        .toList();
  }

  List<String> _splitItems(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return const [];
    return cleaned
        .split(RegExp(r'[\n\r،,•|]+'))
        .map((e) => e.trim().replaceFirst(RegExp(r'^[-–—*]\s*'), ''))
        .where((e) => e.isNotEmpty)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final p = widget.product;
    final specs = (p['specs'] is Map) ? Map<String, dynamic>.from(p['specs'] as Map) : const <String, dynamic>{};

    final title = '${p['title'] ?? 'محصول'}'.trim();
    final desc = '${p['description'] ?? ''}'.trim();
    final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
    final oldPrice = int.tryParse('${specs['old_price'] ?? p['original_price'] ?? 0}') ?? 0;
    final discountPct = int.tryParse('${specs['discount_percent'] ?? 0}') ??
        ((oldPrice > price && oldPrice > 0) ? (((oldPrice - price) / oldPrice) * 100).round() : 0);

    final galleryUrls = <String>[];
    if (specs['images'] is List) {
      for (final im in (specs['images'] as List)) {
        final u = _resolveUrl('$im');
        if (u.isNotEmpty && !galleryUrls.contains(u)) galleryUrls.add(u);
      }
    }
    for (final rawCandidate in [specs['image_url'], specs['image'], p['image']]) {
      final u = _resolveUrl('${rawCandidate ?? ''}');
      if (u.isNotEmpty && !galleryUrls.contains(u)) galleryUrls.add(u);
    }
    final safeImgIdx = galleryUrls.isEmpty ? 0 : _imgIdx.clamp(0, galleryUrls.length - 1);

    final brand = '${specs['brand'] ?? ''}'.trim();
    final model = '${specs['model'] ?? ''}'.trim();
    final sku = '${specs['sku'] ?? ''}'.trim();
    final origin = '${specs['origin'] ?? ''}'.trim();
    final warranty = '${specs['warranty'] ?? ''}'.trim();
    final condition = '${specs['condition'] ?? ''}'.trim();
    final shippingTime = '${specs['shipping_time'] ?? ''}'.trim();
    final badge = '${specs['badge'] ?? ''}'.trim();
    final amazing = specs['amazing_offer'] == true;
    final highlightsRaw = '${specs['highlights'] ?? ''}'.trim();
    final inBoxRaw = '${specs['in_box'] ?? ''}'.trim();
    final days = int.tryParse('${p['days'] ?? 0}') ?? 0;
    final stockVal = p['stock'] == null ? null : int.tryParse('${p['stock']}');
    final outOfStock = stockVal != null && stockVal <= 0;

    final colors = (specs['colors'] is List)
        ? (specs['colors'] as List).map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    final highlightLines = _splitLines(highlightsRaw);
    final inBoxItems = _splitItems(inBoxRaw);

    // Selected variant string passed to cart
    final selectedVariantParts = <String>[
      if (_selectedColor.isNotEmpty) 'رنگ $_selectedColor',
      if (warranty.isNotEmpty) warranty else 'گارانتی اصالت کارا پی',
    ];
    final selectedVariant = selectedVariantParts.join(' · ');

    // Digikala-style quick highlight tiles (top grid)
    final quickTiles = <({String label, String value})>[
      if (brand.isNotEmpty) (label: 'برند', value: brand),
      if (model.isNotEmpty) (label: 'مدل', value: model),
      if (warranty.isNotEmpty) (label: 'گارانتی', value: warranty),
      if (condition.isNotEmpty) (label: 'وضعیت', value: condition),
      if (origin.isNotEmpty) (label: 'کشور سازنده', value: origin),
      if (colors.isNotEmpty) (label: 'رنگ‌بندی', value: '${faFormatInt(colors.length)} رنگ'),
    ].take(6).toList();

    // Complete Digikala-style Technical Specifications table
    final specRows = <({String label, String value})>[
      if (brand.isNotEmpty) (label: 'برند', value: brand),
      if (model.isNotEmpty) (label: 'مدل', value: model),
      if (sku.isNotEmpty) (label: 'کد کالا (SKU)', value: sku),
      if (condition.isNotEmpty) (label: 'وضعیت کالا', value: condition),
      if (origin.isNotEmpty) (label: 'کشور سازنده / مبدأ', value: origin),
      if (warranty.isNotEmpty) (label: 'گارانتی و خدمات', value: warranty),
      if (colors.isNotEmpty) (label: 'رنگ‌های موجود', value: colors.join('، ')),
      if (shippingTime.isNotEmpty) (label: 'زمان ارسال', value: shippingTime),
      if (days > 0) (label: 'مدت اعتبار / دوره', value: '${faFormatInt(days)} روز'),
      if (stockVal != null)
        (
          label: 'موجودی انبار',
          value: stockVal <= 0 ? 'ناموجود' : '${faFormatInt(stockVal)} عدد',
        ),
    ];

    // Append any custom extra specs stored inside product.specs (never drop user-defined attributes!)
    const skipKeys = <String>{
      'kara_shop',
      'image_url',
      'image',
      'video_url',
      'old_price',
      'discount_percent',
      'brand',
      'model',
      'sku',
      'origin',
      'warranty',
      'condition',
      'colors',
      'shipping_time',
      'highlights',
      'in_box',
      'amazing_offer',
      'badge',
      'input_prompt',
      'customer_fields',
      'customer_field_label',
      'customer_field_required',
      'stock',
      'days',
      'description',
    };
    final addedLabels = specRows.map((e) => e.label).toSet();
    final rawCustomList = specs['custom_specs'] ?? specs['attributes'] ?? specs['features'];
    if (rawCustomList is List) {
      for (final item in rawCustomList) {
        if (item is Map) {
          final k = '${item['label'] ?? item['key'] ?? item['name'] ?? ''}'.trim();
          final v = '${item['value'] ?? ''}'.trim();
          if (k.isNotEmpty && v.isNotEmpty && !addedLabels.contains(k)) {
            specRows.add((label: k, value: v));
            addedLabels.add(k);
          }
        }
      }
    } else if (rawCustomList is Map) {
      rawCustomList.forEach((k, v) {
        final ks = '$k'.trim();
        final vs = '$v'.trim();
        if (ks.isNotEmpty && vs.isNotEmpty && !addedLabels.contains(ks)) {
          specRows.add((label: ks, value: vs));
          addedLabels.add(ks);
        }
      });
    }
    for (final e in specs.entries) {
      if (skipKeys.contains(e.key) || e.key == 'custom_specs' || e.key == 'attributes' || e.key == 'features') {
        continue;
      }
      if (e.value == null || e.value is Map) continue;
      final valStr = e.value is List
          ? (e.value as List).map((x) => '$x'.trim()).where((x) => x.isNotEmpty).join('، ')
          : (e.value is bool ? (e.value == true ? 'دارد' : 'ندارد') : '${e.value}'.trim());
      if (valStr.isEmpty || addedLabels.contains(e.key)) continue;
      specRows.add((label: e.key, value: valStr));
      addedLabels.add(e.key);
    }

    final visibleSpecRows = _specsExpanded || specRows.length <= 6 ? specRows : specRows.take(6).toList();

    return Scaffold(
      backgroundColor: c.bg,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(
                expandedHeight: 320,
                pinned: true,
                backgroundColor: c.surface,
                surfaceTintColor: Colors.transparent,
                leading: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.4), shape: BoxShape.circle),
                    child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                  ),
                ),
                actions: [
                  IconButton(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: '$title — ${faFormatInt(price)} تومان'));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('نام و قیمت محصول کپی شد.')),
                      );
                    },
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.4), shape: BoxShape.circle),
                      child: const Icon(Icons.share_rounded, color: Colors.white, size: 19),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _fav = !_fav),
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.4), shape: BoxShape.circle),
                      child: Icon(
                        _fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: _fav ? const Color(0xFFEF4444) : Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    color: Colors.white,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (galleryUrls.isNotEmpty)
                          PageView.builder(
                            controller: _imgPageCtrl,
                            onPageChanged: (i) => setState(() => _imgIdx = i),
                            itemCount: galleryUrls.length,
                            itemBuilder: (_, i) => GestureDetector(
                              onTap: () => _openLightbox(galleryUrls, i),
                              child: Image.network(
                                galleryUrls[i],
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const Icon(Icons.shopping_bag_rounded, size: 84, color: Color(0xFFFF6B00)),
                              ),
                            ),
                          )
                        else
                          const Icon(Icons.shopping_bag_rounded, size: 90, color: Color(0xFFFF6B00)),
                        if (galleryUrls.length > 1) ...[
                          // Right / Previous arrow
                          Positioned(
                            right: 10,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: IconButton(
                                onPressed: safeImgIdx > 0
                                    ? () => _imgPageCtrl.previousPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic)
                                    : null,
                                icon: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: safeImgIdx > 0 ? 0.38 : 0.14), shape: BoxShape.circle),
                                  child: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 22),
                                ),
                              ),
                            ),
                          ),
                          // Left / Next arrow
                          Positioned(
                            left: 10,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: IconButton(
                                onPressed: safeImgIdx < galleryUrls.length - 1
                                    ? () => _imgPageCtrl.nextPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic)
                                    : null,
                                icon: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: safeImgIdx < galleryUrls.length - 1 ? 0.38 : 0.14), shape: BoxShape.circle),
                                  child: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 22),
                                ),
                              ),
                            ),
                          ),
                          // Counter pill
                          Positioned(
                            left: 14,
                            bottom: 14,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(99)),
                              child: Text(
                                '${faFormatInt(safeImgIdx + 1)} از ${faFormatInt(galleryUrls.length)}',
                                style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white),
                              ),
                            ),
                          ),
                          // Smooth dot indicator
                          Positioned(
                            bottom: 16,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(99)),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: List.generate(
                                    galleryUrls.length,
                                    (i) => AnimatedContainer(
                                      duration: const Duration(milliseconds: 220),
                                      margin: const EdgeInsets.symmetric(horizontal: 3),
                                      width: i == safeImgIdx ? 18 : 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: i == safeImgIdx ? const Color(0xFFFF6B00) : Colors.white70,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (amazing || badge.isNotEmpty)
                          Positioned(
                            right: 14,
                            bottom: 14,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFF97316)]),
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: [BoxShadow(color: const Color(0xFFEF4444).withValues(alpha: 0.35), blurRadius: 8)],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    amazing ? 'پیشنهاد شگفت‌انگیز' : badge,
                                    style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Clickable thumbnail strip (Digikala-style) when multiple photos exist
                      if (galleryUrls.length > 1) ...[
                        SizedBox(
                          height: 60,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: galleryUrls.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final sel = i == safeImgIdx;
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _imgIdx = i);
                                  _imgPageCtrl.animateToPage(
                                    i,
                                    duration: const Duration(milliseconds: 260),
                                    curve: Curves.easeOutCubic,
                                  );
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  width: 60,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: sel ? const Color(0xFFFF6B00) : c.cardBorder,
                                      width: sel ? 2 : 1,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(9),
                                    child: Image.network(galleryUrls[i], fit: BoxFit.cover),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      // Brand, Rating & Authenticity pills
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (brand.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: c.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: c.primary.withValues(alpha: 0.3)),
                              ),
                              child: Text(
                                brand,
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.primary),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.star_rounded, size: 14, color: Color(0xFFD97706)),
                                SizedBox(width: 3),
                                Text('۴.۸', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF92400E))),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                            child: const Text('ضمانت اصالت کارا پی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF059669))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Title & subtitle
                      Text(
                        title,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 17.5, fontWeight: FontWeight.w900, height: 1.45, color: c.textPrimary),
                      ),
                      if (model.isNotEmpty || sku.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          [if (model.isNotEmpty) model, if (sku.isNotEmpty) 'کد کالا: $sku'].join('  ·  '),
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary),
                        ),
                      ],
                      // Digikala-style quick feature tiles grid
                      if (quickTiles.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _cardHeader(c, Icons.auto_awesome_mosaic_outlined, 'ویژگی‌های اصلی محصول'),
                        const SizedBox(height: 8),
                        LayoutBuilder(
                          builder: (ctx, box) {
                            final tileW = (box.maxWidth - 16) / 3;
                            final w = box.maxWidth < 340 ? (box.maxWidth - 8) / 2 : tileW;
                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: quickTiles
                                  .map((qt) => SizedBox(
                                        width: w,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                          decoration: BoxDecoration(
                                            color: c.card,
                                            borderRadius: BorderRadius.circular(13),
                                            border: Border.all(color: c.cardBorder),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                qt.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, color: c.textSecondary),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                qt.value,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ))
                                  .toList(),
                            );
                          },
                        ),
                      ],
                      // Dynamic color selector (from product.specs.colors)
                      if (colors.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text('رنگ: ', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, color: c.textSecondary)),
                                  Text(_selectedColor, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: colors.map((colName) {
                                  final sel = _selectedColor == colName;
                                  final swatch = _colorMap[colName] ?? const Color(0xFF94A3B8);
                                  return GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _selectedColor = colName);
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: sel ? const Color(0xFFFF6B00).withValues(alpha: 0.12) : c.surface,
                                        borderRadius: BorderRadius.circular(99),
                                        border: Border.all(color: sel ? const Color(0xFFFF6B00) : c.cardBorder, width: sel ? 1.6 : 1),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 14,
                                            height: 14,
                                            decoration: BoxDecoration(
                                              color: swatch,
                                              shape: BoxShape.circle,
                                              border: Border.all(color: Colors.grey.withValues(alpha: 0.4)),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            colName,
                                            style: TextStyle(
                                              fontFamily: 'Poppins',
                                              fontFamilyFallback: const ['Shabnam'],
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: sel ? const Color(0xFFFF6B00) : c.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ).animate().fadeIn(duration: 220.ms),
                      ],
                      const SizedBox(height: 12),
                      // Digikala-style Seller, Warranty & Shipping Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(Icons.storefront_rounded, color: c.primary, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text('فروشنده: فروشگاه رسمی کارا پی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: (outOfStock ? const Color(0xFFEF4444) : const Color(0xFF10B981)).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: Text(
                                    outOfStock
                                        ? 'ناموجود'
                                        : (stockVal != null && stockVal <= 5
                                            ? 'فقط ${faFormatInt(stockVal)} عدد'
                                            : 'موجود در انبار'),
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontFamilyFallback: const ['Shabnam'],
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: outOfStock ? const Color(0xFFEF4444) : const Color(0xFF059669),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            Row(
                              children: [
                                const Icon(Icons.verified_user_outlined, color: Color(0xFF0EA5E9), size: 19),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    warranty.isNotEmpty ? warranty : 'گارانتی اصالت و سلامت فیزیکی کالا',
                                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: c.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(Icons.local_shipping_outlined, color: Color(0xFFFF6B00), size: 19),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    shippingTime.isNotEmpty ? shippingTime : 'ارسال سریع با پست پیشتاز و تیپاکس',
                                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: c.textSecondary),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Digikala-style Key Highlights bullets card
                      if (highlightLines.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _cardHeader(c, Icons.checklist_rtl_rounded, 'ویژگی‌ها و مزایای کلیدی'),
                              const SizedBox(height: 10),
                              ...highlightLines.map((line) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          margin: const EdgeInsets.only(top: 3),
                                          width: 18,
                                          height: 18,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF10B981).withValues(alpha: 0.14),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(Icons.check_rounded, size: 12, color: Color(0xFF059669)),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            line,
                                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.2, height: 1.55, color: c.textPrimary),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )),
                            ],
                          ),
                        ),
                      ],
                      // Digikala-style In-Box Items Card
                      if (inBoxItems.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _cardHeader(c, Icons.inventory_2_outlined, 'اقلام داخل جعبه'),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: inBoxItems
                                    .map((item) => Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                          decoration: BoxDecoration(
                                            color: c.surface,
                                            borderRadius: BorderRadius.circular(11),
                                            border: Border.all(color: c.cardBorder),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.check_box_outlined, size: 15, color: c.primary),
                                              const SizedBox(width: 6),
                                              Text(
                                                item,
                                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                                              ),
                                            ],
                                          ),
                                        ))
                                    .toList(),
                              ),
                            ],
                          ),
                        ),
                      ],
                      // Digikala-style Full Technical Specifications Table
                      if (specRows.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: _cardHeader(c, Icons.tune_rounded, 'مشخصات فنی')),
                                  Text(
                                    '${faFormatInt(specRows.length)} مورد',
                                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(13),
                                  border: Border.all(color: c.cardBorder),
                                  color: c.surface,
                                ),
                                child: Column(
                                  children: List.generate(visibleSpecRows.length, (i) {
                                    final row = visibleSpecRows[i];
                                    final isLast = i == visibleSpecRows.length - 1;
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                      decoration: BoxDecoration(
                                        color: i.isEven ? c.surface : c.card.withValues(alpha: 0.5),
                                        border: isLast ? null : Border(bottom: BorderSide(color: c.cardBorder)),
                                        borderRadius: isLast
                                            ? const BorderRadius.vertical(bottom: Radius.circular(12))
                                            : (i == 0 ? const BorderRadius.vertical(top: Radius.circular(12)) : null),
                                      ),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          SizedBox(
                                            width: 118,
                                            child: Text(
                                              row.label,
                                              style: TextStyle(
                                                fontFamily: 'Poppins',
                                                fontFamilyFallback: const ['Shabnam'],
                                                fontSize: 11.8,
                                                color: c.textSecondary,
                                                height: 1.45,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              row.value,
                                              style: TextStyle(
                                                fontFamily: 'Poppins',
                                                fontFamilyFallback: const ['Shabnam'],
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: c.textPrimary,
                                                height: 1.45,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ),
                              ),
                              if (specRows.length > 6)
                                Align(
                                  alignment: Alignment.center,
                                  child: TextButton.icon(
                                    onPressed: () => setState(() => _specsExpanded = !_specsExpanded),
                                    icon: Icon(_specsExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 18, color: c.primary),
                                    label: Text(
                                      _specsExpanded ? 'نمایش خلاصه مشخصات' : 'مشاهده همه مشخصات (${faFormatInt(specRows.length)})',
                                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.primary),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      // Product Introduction / Description
                      if (desc.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _cardHeader(c, Icons.description_outlined, 'معرفی و نقد محصول'),
                              const SizedBox(height: 8),
                              Text(
                                desc,
                                maxLines: _descExpanded ? 100 : 5,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, height: 1.8, color: c.textSecondary),
                              ),
                              if (desc.length > 220)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () => setState(() => _descExpanded = !_descExpanded),
                                    child: Text(
                                      _descExpanded ? 'نمایش کمتر' : 'ادامه مطلب',
                                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.primary),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          // Sticky bottom add-to-cart bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.cardBorder)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 18, offset: const Offset(0, -4))],
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: outOfStock
                            ? null
                            : () {
                                HapticFeedback.mediumImpact();
                                widget.onAddToCart(selectedVariant);
                                Navigator.pop(context);
                              },
                        icon: Icon(outOfStock ? Icons.block_rounded : Icons.add_shopping_cart_rounded, size: 19),
                        label: Text(
                          outOfStock ? 'ناموجود' : 'افزودن به سبد خرید',
                          style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFF6B00),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (discountPct > 0 && oldPrice > price)
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(99)),
                                child: Text('${faFormatInt(discountPct)}٪', style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w900)),
                              ),
                              const SizedBox(width: 5),
                              Text(faFormatInt(oldPrice), style: TextStyle(decoration: TextDecoration.lineThrough, fontSize: 11, color: c.textSecondary)),
                            ],
                          ),
                        Text('${faFormatInt(price)} تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardHeader(KaraColors c, IconData icon, String title) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: c.primary),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary),
          ),
        ],
      );
}
