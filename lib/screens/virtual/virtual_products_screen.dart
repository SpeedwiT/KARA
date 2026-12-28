import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

const kVirtualCategories = <({String key, String label, IconData icon, List<Color> grad})>[
  (key: 'all', label: 'همه', icon: Icons.apps_rounded, grad: [Color(0xFF4F46E5), Color(0xFF7C3AED)]),
  (key: 'ai', label: 'هوش مصنوعی', icon: Icons.auto_awesome_rounded, grad: [Color(0xFF7C3AED), Color(0xFFEC4899)]),
  (key: 'telegram', label: 'خدمات تلگرام', icon: Icons.send_rounded, grad: [Color(0xFF0284C7), Color(0xFF38BDF8)]),
  (key: 'gaming', label: 'گیمینگ', icon: Icons.sports_esports_rounded, grad: [Color(0xFFEA580C), Color(0xFFFACC15)]),
  (key: 'software', label: 'نرم‌افزار', icon: Icons.laptop_mac_rounded, grad: [Color(0xFF0F766E), Color(0xFF14B8A6)]),
  (key: 'giftcard', label: 'گیفت‌کارت', icon: Icons.card_giftcard_rounded, grad: [Color(0xFFBE123C), Color(0xFFFB7185)]),
  (key: 'other', label: 'سایر موارد', icon: Icons.widgets_rounded, grad: [Color(0xFF334155), Color(0xFF64748B)]),
];

/// Sleek user-facing Virtual Products Storefront (AI, Telegram, Gaming, Software, Gift Cards).
class VirtualProductsScreen extends StatefulWidget {
  const VirtualProductsScreen({super.key});

  @override
  State<VirtualProductsScreen> createState() => _VirtualProductsScreenState();
}

class _VirtualProductsScreenState extends State<VirtualProductsScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _heroAnim;
  bool _loading = true;
  String _cat = 'all';
  String _query = '';
  int _walletBalance = 0;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _heroAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..repeat();
    _load();
  }

  @override
  void dispose() {
    _heroAnim.dispose();
    super.dispose();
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
      final res = await api.get('/api/virtual/products');
      int bal = _walletBalance;
      try {
        final w = await api.get('/api/wallet');
        bal = int.tryParse('${w['balance'] ?? 0}') ?? 0;
      } catch (_) {}
      if (!mounted) return;
      final raw = (res['items'] as List?) ?? const [];
      setState(() {
        _items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _walletBalance = bal;
      });
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در دریافت محصولات مجازی', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  ({String key, String label, IconData icon, List<Color> grad}) _catMeta(String key) =>
      kVirtualCategories.firstWhere((c) => c.key == key, orElse: () => kVirtualCategories.last);

  Future<void> _openBuySheet(Map<String, dynamic> p) async {
    final accCtrl = TextEditingController();
    final meta = _catMeta('${p['category'] ?? 'other'}');
    final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
    final oldPrice = int.tryParse('${p['old_price'] ?? 0}') ?? 0;
    final feats = (p['features'] is List) ? (p['features'] as List).map((e) => '$e').toList() : <String>[];
    final img = _resolveUrl('${p['image_url'] ?? ''}');
    bool buying = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final c = KaraColors.of(ctx);
          final enough = _walletBalance >= price;
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
            padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(ctx).viewInsets.bottom + 22),
            decoration: BoxDecoration(
              color: const Color(0xFF0B1120),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: const Border(top: BorderSide(color: Colors.white12)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 14),
                  // Product Hero
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: meta.grad, begin: Alignment.topRight, end: Alignment.bottomLeft),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 66,
                            height: 66,
                            color: Colors.white24,
                            child: img.isNotEmpty
                                ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(meta.icon, color: Colors.white, size: 32))
                                : Icon(meta.icon, color: Colors.white, size: 32),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(meta.label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700)),
                              Text('${p['title'] ?? ''}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Text('${faFormatInt(price)} تومان', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w900)),
                                  if (oldPrice > price) ...[
                                    const SizedBox(width: 6),
                                    Text(faFormatInt(oldPrice), style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.65), fontSize: 10.5, decoration: TextDecoration.lineThrough)),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if ('${p['desc'] ?? ''}'.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('${p['desc']}', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.85), fontSize: 12, height: 1.55)),
                  ],
                  if (feats.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: const Color(0xFF131C31), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
                      child: Column(
                        children: feats.map((f) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  const Icon(Icons.check_circle_rounded, color: Color(0xFF34D399), size: 15),
                                  const SizedBox(width: 7),
                                  Expanded(child: Text(f, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.5))),
                                ],
                              ),
                            )).toList(),
                      ),
                    ),
                  ],
                  if ('${p['customer_field_label'] ?? ''}'.trim().isNotEmpty || true) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: accCtrl,
                      style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
                      decoration: InputDecoration(
                        labelText: '${p['customer_field_label'] ?? ''}'.trim().isNotEmpty
                            ? '${p['customer_field_label']}${p['customer_field_required'] == true ? ' *' : ' (اختیاری)'}'
                            : 'آیدی / ایمیل / توضیحات سفارش (اختیاری)',
                        hintText: 'اطلاعات مورد نیاز جهت فعال‌سازی را وارد کنید...',
                        labelStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 11),
                        hintStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white30, fontSize: 10.5),
                        prefixIcon: const Icon(Icons.alternate_email_rounded, color: Color(0xFF38BDF8), size: 18),
                        filled: true,
                        fillColor: const Color(0xFF131C31),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Colors.white12)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: p['customer_field_required'] == true ? const Color(0xFFF59E0B).withValues(alpha: 0.5) : Colors.white12)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // Wallet Balance Status Card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: (enough ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: (enough ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.account_balance_wallet_rounded, color: enough ? const Color(0xFF34D399) : const Color(0xFFFBBF24), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            enough
                                ? 'موجودی کیف‌پول کافی است (${faFormatInt(_walletBalance)} تومان)'
                                : 'موجودی کیف‌پول کافی نیست (${faFormatInt(_walletBalance)} تومان)',
                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.2, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: buying
                        ? null
                        : () async {
                            if (!enough) {
                              Navigator.pop(ctx);
                              context.read<AppProvider>().goTab(2);
                              return;
                            }
                            if (p['customer_field_required'] == true && accCtrl.text.trim().isEmpty) {
                              karaToast(context, 'لطفاً «${'${p['customer_field_label'] ?? ''}'.trim().isNotEmpty ? p['customer_field_label'] : 'اطلاعات مورد نیاز'}» را وارد کنید.', error: true);
                              return;
                            }
                            setS(() => buying = true);
                            try {
                              final res = await context.read<AppProvider>().api.post('/api/virtual/buy', {
                                'product_id': p['id'],
                                'account_info': accCtrl.text.trim(),
                              });
                              if (!mounted) return;
                              HapticFeedback.heavyImpact();
                              Navigator.pop(ctx);
                              karaToast(context, 'سفارش شما ثبت شد (کد: ${res['order']?['code'] ?? ''}).');
                              await _load();
                            } catch (_) {
                              setS(() => buying = false);
                              if (mounted) karaToast(context, 'خرید انجام نشد. موجودی کیف‌پول را بررسی کنید.', error: true);
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: enough ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: Icon(enough ? Icons.shopping_bag_rounded : Icons.add_card_rounded, size: 19),
                    label: Text(
                      buying ? 'در حال ثبت سفارش...' : (enough ? 'پرداخت آنی با کیف‌پول کارا' : 'شارژ کیف‌پول'),
                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final filtered = _items.where((p) {
      final catOk = _cat == 'all' || '${p['category'] ?? ''}' == _cat;
      final q = _query.trim();
      final qOk = q.isEmpty || '${p['title'] ?? ''}'.contains(q) || '${p['subtitle'] ?? ''}'.contains(q);
      return catOk && qOk;
    }).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: AppBar(
          backgroundColor: c.card,
          elevation: 0,
          centerTitle: true,
          title: const Text('محصولات مجازی کارا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15.5, fontWeight: FontWeight.w900)),
          actions: [IconButton(onPressed: _load, icon: Icon(Icons.refresh_rounded, color: c.primary))],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          color: const Color(0xFF7C3AED),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 36),
            children: [
              // Live Animated Cyber-Luxury Hero Banner
              AnimatedBuilder(
                animation: _heroAnim,
                builder: (_, __) => Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F172A), Color(0xFF312E81), Color(0xFF7C3AED)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.36),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: KaraBannerFxLayer(
                          style: 'particles',
                          progress: _heroAnim.value,
                          c1: const Color(0xFF4F46E5),
                          c2: const Color(0xFF9333EA),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                                  ),
                                  child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 26),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'دنیای محصولات دیجیتال',
                                        style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900),
                                      ),
                                      Text(
                                        'تحویل سریع • پرداخت آنی با کیف‌پول کارا',
                                        style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.82), fontSize: 10.5),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF6EE7B7), size: 16),
                                  const SizedBox(width: 6),
                                  Text(
                                    'موجودی کیف‌پول:',
                                    style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.78), fontSize: 10.5),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${faFormatInt(_walletBalance)} تومان',
                                    style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFF6EE7B7), fontSize: 12, fontWeight: FontWeight.w900),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Search
              TextField(
                onChanged: (v) => setState(() => _query = v),
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, color: c.textPrimary),
                decoration: InputDecoration(
                  hintText: 'جستجو در محصولات هوش مصنوعی، تلگرام، گیمینگ...',
                  hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, color: c.textSecondary),
                  prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF7C3AED), size: 20),
                  filled: true,
                  fillColor: c.card,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: c.cardBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: c.cardBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Color(0xFF7C3AED), width: 1.4)),
                ),
              ),
              const SizedBox(height: 12),

              // Animated Smart 3x2 Category Dock (zero clipping!)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: c.cardBorder),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.25 : 0.05), blurRadius: 14, offset: const Offset(0, 5)),
                  ],
                ),
                child: Column(
                  children: [
                    // Full-width "همه محصولات" bar
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _cat = 'all');
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          gradient: _cat == 'all'
                              ? const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF9333EA)])
                              : null,
                          color: _cat == 'all' ? null : c.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _cat == 'all' ? const Color(0xFF7C3AED) : c.cardBorder),
                          boxShadow: _cat == 'all'
                              ? [BoxShadow(color: const Color(0xFF7C3AED).withValues(alpha: 0.34), blurRadius: 10, offset: const Offset(0, 3))]
                              : const [],
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.apps_rounded, size: 18, color: _cat == 'all' ? Colors.white : const Color(0xFF7C3AED)),
                            const SizedBox(width: 8),
                            Text(
                              'همه محصولات و خدمات مجازی',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900, color: _cat == 'all' ? Colors.white : c.textPrimary),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: _cat == 'all' ? Colors.white.withValues(alpha: 0.24) : const Color(0xFF7C3AED).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                faFormatInt(_items.length),
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w900, color: _cat == 'all' ? Colors.white : const Color(0xFF7C3AED)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 1.08,
                      children: kVirtualCategories.where((e) => e.key != 'all').map((cat) {
                        final sel = _cat == cat.key;
                        final cnt = _items.where((it) => '${it['category'] ?? ''}' == cat.key).length;
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _cat = cat.key);
                          },
                          child: AnimatedScale(
                            scale: sel ? 1.02 : 0.98,
                            duration: const Duration(milliseconds: 180),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                              decoration: BoxDecoration(
                                gradient: sel ? LinearGradient(colors: cat.grad, begin: Alignment.topRight, end: Alignment.bottomLeft) : null,
                                color: sel ? null : c.surface,
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: sel ? Colors.white.withValues(alpha: 0.5) : cat.grad.last.withValues(alpha: 0.20),
                                  width: sel ? 1.4 : 1,
                                ),
                                boxShadow: sel
                                    ? [BoxShadow(color: cat.grad.last.withValues(alpha: 0.36), blurRadius: 12, offset: const Offset(0, 4))]
                                    : const [],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          gradient: sel ? null : LinearGradient(colors: cat.grad),
                                          color: sel ? Colors.white.withValues(alpha: 0.22) : null,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Icon(cat.icon, size: 20, color: Colors.white),
                                      ),
                                      if (cnt > 0)
                                        Positioned(
                                          top: -5,
                                          left: -5,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: sel ? Colors.white : cat.grad.first,
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              faFormatInt(cnt),
                                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 8.5, fontWeight: FontWeight.w900, color: sel ? cat.grad.first : Colors.white),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    cat.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      fontSize: 10.2,
                                      fontWeight: FontWeight.w800,
                                      color: sel ? Colors.white : c.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              if (_loading)
                const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator(color: Color(0xFF7C3AED))))
              else if (filtered.isEmpty)
                const KaraEmpty(icon: Icons.auto_awesome_outlined, title: 'محصولی ثبت نشده است', message: 'به‌زودی محصولات هوش مصنوعی و خدمات مجازی اینجا قرار می‌گیرند.')
              else
                ...filtered.map((p) {
                  final meta = _catMeta('${p['category'] ?? 'other'}');
                  final img = _resolveUrl('${p['image_url'] ?? ''}');
                  final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
                  final oldPrice = int.tryParse('${p['old_price'] ?? 0}') ?? 0;
                  final badge = '${p['badge'] ?? ''}'.trim();
                  return GestureDetector(
                    onTap: () => _openBuySheet(p),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: meta.grad.last.withValues(alpha: 0.30)),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              width: 78,
                              height: 78,
                              decoration: BoxDecoration(gradient: LinearGradient(colors: meta.grad)),
                              child: img.isNotEmpty
                                  ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(meta.icon, color: Colors.white, size: 32))
                                  : Icon(meta.icon, color: Colors.white, size: 32),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(color: meta.grad.last.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
                                      child: Text(meta.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w800, color: meta.grad.last)),
                                    ),
                                    if (badge.isNotEmpty) ...[
                                      const SizedBox(width: 5),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(color: const Color(0xFFF59E0B).withValues(alpha: 0.16), borderRadius: BorderRadius.circular(6)),
                                        child: Text(badge, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFFD97706))),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text('${p['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                if ('${p['subtitle'] ?? ''}'.isNotEmpty)
                                  Text('${p['subtitle']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary)),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Text('${faFormatInt(price)} تومان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900, color: c.success)),
                                    if (oldPrice > price) ...[
                                      const SizedBox(width: 6),
                                      Text(faFormatInt(oldPrice), style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: c.textSecondary, decoration: TextDecoration.lineThrough)),
                                    ],
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(gradient: LinearGradient(colors: meta.grad), borderRadius: BorderRadius.circular(9)),
                                      child: const Text('خرید', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
