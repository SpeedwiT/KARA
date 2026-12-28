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
  String _selectedVariant = 'پیش‌فرض (گارانتی شرکتی)';
  bool _fav = false;

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final p = widget.product;
    final title = '${p['title'] ?? 'محصول'}';
    final desc = '${p['description'] ?? ''}'.trim();
    final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
    final origPrice = int.tryParse('${p['original_price'] ?? 0}') ?? (price > 0 ? (price * 1.12).round() : 0);
    final discountPct = origPrice > price && origPrice > 0 ? (((origPrice - price) / origPrice) * 100).round() : 0;
    final specs = (p['specs'] is Map) ? Map<String, dynamic>.from(p['specs'] as Map) : const <String, dynamic>{};
    final rawImg = '${specs['image'] ?? p['image'] ?? ''}'.trim();
    final imgUrl = rawImg.isEmpty
        ? ''
        : (rawImg.startsWith('http') ? rawImg : (rawImg.startsWith('/') ? '${widget.baseUrl}$rawImg' : '${widget.baseUrl}/$rawImg'));
    const variants = ['پیش‌فرض (گارانتی شرکتی)', 'رنگ مشکی · گارانتی ۱۸ ماهه', 'رنگ سفید · گارانتی ۱۸ ماهه'];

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
                leading: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), shape: BoxShape.circle),
                    child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                  ),
                ),
                actions: [
                  IconButton(
                    onPressed: () => setState(() => _fav = !_fav),
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), shape: BoxShape.circle),
                      child: Icon(_fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: _fav ? const Color(0xFFEF4444) : Colors.white, size: 20),
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    color: Colors.white,
                    child: imgUrl.isNotEmpty
                        ? Image.network(imgUrl, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.shopping_bag_rounded, size: 80, color: Color(0xFFFF6B00)))
                        : const Icon(Icons.shopping_bag_rounded, size: 90, color: Color(0xFFFF6B00)),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Rating & authenticity pill
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.star_rounded, size: 15, color: Color(0xFFD97706)),
                                SizedBox(width: 3),
                                Text('۴.۸', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF92400E))),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                            child: const Text('ضمانت اصالت کارا پی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF059669))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 17, fontWeight: FontWeight.w900, height: 1.5, color: c.textPrimary)),
                      const SizedBox(height: 14),
                      // Variant selector
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('انتخاب تنوع و گارانتی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: variants.map((v) {
                                final sel = _selectedVariant == v;
                                return GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _selectedVariant = v);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: sel ? const Color(0xFFFF6B00).withValues(alpha: 0.12) : c.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: sel ? const Color(0xFFFF6B00) : c.cardBorder, width: sel ? 1.5 : 1),
                                    ),
                                    child: Text(v, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.2, fontWeight: FontWeight.w800, color: sel ? const Color(0xFFFF6B00) : c.textPrimary)),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 240.ms),
                      const SizedBox(height: 12),
                      // Shipping strip (Post & Tipax)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                        child: const Column(
                          children: [
                            Row(
                              children: [
                                Icon(Icons.local_post_office_rounded, color: Color(0xFF0EA5E9), size: 20),
                                SizedBox(width: 8),
                                Expanded(child: Text('ارسال با پست پیشتاز (رایگان بالای ۲.۵ میلیون تومان)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700))),
                              ],
                            ),
                            SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(Icons.local_shipping_rounded, color: Color(0xFFFF6B00), size: 20),
                                SizedBox(width: 8),
                                Expanded(child: Text('ارسال سریع با تیپاکس (پیش‌پرداخت یا پس‌کرایه)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700))),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (desc.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('معرفی محصول', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                              const SizedBox(height: 6),
                              Text(desc, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, height: 1.75, color: c.textSecondary)),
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
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          widget.onAddToCart(_selectedVariant);
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.add_shopping_cart_rounded, size: 19),
                        label: const Text('افزودن به سبد خرید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900)),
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
                        if (discountPct > 0)
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(99)),
                                child: Text('${faFormatInt(discountPct)}٪', style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w900)),
                              ),
                              const SizedBox(width: 5),
                              Text(faFormatInt(origPrice), style: TextStyle(decoration: TextDecoration.lineThrough, fontSize: 11, color: c.textSecondary)),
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
}
