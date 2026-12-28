import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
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

class _VirtualProductsScreenState extends State<VirtualProductsScreen> {
  bool _loading = true;
  String _cat = 'all';
  String _query = '';
  int _walletBalance = 0;
  List<Map<String, dynamic>> _items = [];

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
                  const SizedBox(height: 12),
                  TextField(
                    controller: accCtrl,
                    style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2),
                    decoration: InputDecoration(
                      labelText: 'آیدی / ایمیل / توضیحات سفارش (اختیاری)',
                      hintText: 'مثلاً @username یا email@gmail.com',
                      labelStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 11),
                      hintStyle: const TextStyle(fontFamily: 'Poppins', color: Colors.white30, fontSize: 11),
                      prefixIcon: const Icon(Icons.alternate_email_rounded, color: Colors.white54, size: 18),
                      filled: true,
                      fillColor: const Color(0xFF131C31),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Colors.white12)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Colors.white12)),
                    ),
                  ),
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
              // Hero Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF1E1B4B), Color(0xFF4F46E5), Color(0xFF9333EA)], begin: Alignment.topRight, end: Alignment.bottomLeft),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withValues(alpha: 0.34), blurRadius: 18, offset: const Offset(0, 6))],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(15)),
                      child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('دنیای محصولات دیجیتال', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                          Text('هوش مصنوعی • خدمات تلگرام • گیمینگ • لایسنس', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.85), fontSize: 10.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Search
              TextField(
                onChanged: (v) => setState(() => _query = v),
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, color: c.textPrimary),
                decoration: InputDecoration(
                  hintText: 'جستجو در محصولات مجازی...',
                  hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 12, color: c.textSecondary),
                  prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF7C3AED), size: 20),
                  filled: true,
                  fillColor: c.card,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                ),
              ),
              const SizedBox(height: 10),

              // Smart Category Pills
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  children: kVirtualCategories.map((cat) {
                    final sel = _cat == cat.key;
                    return GestureDetector(
                      onTap: () => setState(() => _cat = cat.key),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(left: 7),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          gradient: sel ? LinearGradient(colors: cat.grad) : null,
                          color: sel ? null : c.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: sel ? Colors.transparent : c.cardBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(cat.icon, size: 15, color: sel ? Colors.white : cat.grad.last),
                            const SizedBox(width: 5),
                            Text(cat.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textPrimary)),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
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
