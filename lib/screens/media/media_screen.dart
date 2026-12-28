import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

/// Instagram-inspired Multimedia Feed for KARA users:
/// - Story-ring horizontal category filter bar
/// - Feed-style video cards with cover thumbnail, play badge, duration,
///   Like / Bookmark / Share actions, and full formatted caption
class MediaScreen extends StatefulWidget {
  const MediaScreen({super.key});

  @override
  State<MediaScreen> createState() => _MediaScreenState();
}

class _MediaScreenState extends State<MediaScreen> {
  static const _igGrad = [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCB045)];
  static const _igPink = Color(0xFFE1306C);

  bool _loading = true;
  bool _hasSub = false;
  bool _globalFree = false;
  int _globalExpiresAt = 0;
  int _walletBalance = 0;
  List<String> _methods = [];
  List<Map<String, dynamic>> _cards = [];
  int _monthlyPrice = 0;
  String _selectedCat = 'all';
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<String> _liked = {};
  final Set<String> _saved = {};

  List<Map<String, dynamic>> _cats = [];
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _plans = [];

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

  String _resolveUrl(String raw) {
    final u = raw.trim();
    if (u.isEmpty) return '';
    if (u.startsWith('http://') || u.startsWith('https://')) return u;
    final base = context.read<AppProvider>().api.baseUrl.replaceAll(RegExp(r'/+$'), '');
    return u.startsWith('/') ? '$base$u' : '$base/$u';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final api = context.read<AppProvider>().api;
      final cRes = await api.get('/api/media/categories');
      final iRes = await api.get('/api/media/items');
      int bal = _walletBalance;
      List<String> methods = _methods;
      List<Map<String, dynamic>> cards = _cards;
      try {
        final w = await api.get('/api/wallet');
        bal = int.tryParse('${w['balance'] ?? 0}') ?? 0;
        methods = ((w['methods'] as List?) ?? const []).map((e) => '$e'.toLowerCase()).toList();
        cards = ((w['cards'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}
      if (!mounted) return;
      final rawCats = (cRes['items'] as List?) ?? (cRes['categories'] as List?) ?? const [];
      final rawItems = (iRes['items'] as List?) ?? const [];
      final rawPlans = (cRes['plans'] as List?) ?? const [];
      setState(() {
        _cats = rawCats.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _items = rawItems.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _plans = rawPlans.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _globalFree = cRes['global_free'] == true;
        _globalExpiresAt = int.tryParse('${cRes['global_expires_at'] ?? 0}') ?? 0;
        _hasSub = _globalFree || cRes['global_subscribed'] == true || cRes['subscribed'] == true || iRes['subscribed'] == true;
        _monthlyPrice = int.tryParse('${cRes['monthly_price'] ?? 0}') ?? 0;
        _walletBalance = bal;
        _methods = methods;
        _cards = cards;
      });
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در بارگذاری مولتی‌مدیا', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _catTitle(String id) {
    final hit = _cats.where((c) => '${c['id']}' == id);
    return hit.isNotEmpty ? '${hit.first['title'] ?? 'مولتی‌مدیا'}' : 'مولتی‌مدیا';
  }

  Future<void> _openVideo(Map<String, dynamic> it) async {
    final free = it['is_free'] == true;
    if (!free && !_hasSub) {
      karaToast(context, 'برای مشاهده این ویدیو اشتراک مولتی‌مدیا لازم است.', error: true);
      return;
    }
    final url = _resolveUrl('${it['url'] ?? ''}');
    if (url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Color _hex(String raw, Color fallback) {
    final s = raw.replaceAll('#', '').trim();
    if (s.length == 6) {
      final v = int.tryParse('FF$s', radix: 16);
      if (v != null) return Color(v);
    }
    return fallback;
  }

  int _daysLeft() {
    if (_globalExpiresAt <= 0) return 0;
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final diff = _globalExpiresAt - nowSec;
    if (diff <= 0) return 0;
    return (diff / 86400).ceil();
  }

  Future<void> _openPlanCheckoutSheet(Map<String, dynamic> p) async {
    final col1 = _hex('${p['color'] ?? '#833AB4'}', const Color(0xFF833AB4));
    final col2 = _hex('${p['color2'] ?? '#E1306C'}', _igPink);
    final fx = '${p['style'] ?? 'aurora'}';
    final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
    final days = int.tryParse('${p['duration_days'] ?? 30}') ?? 30;
    final feats = (p['features'] is List) ? (p['features'] as List).map((e) => '$e').where((e) => e.trim().isNotEmpty).toList() : <String>[];

    bool useWallet = _walletBalance > 0;
    bool buying = false;
    final activeMethods = _methods.isNotEmpty
        ? _methods
        : (_cards.isNotEmpty ? ['card'] : ['card']);
    String selGateway = activeMethods.first;

    ({String label, IconData icon, Color color}) gwMeta(String k) {
      switch (k) {
        case 'card':
          return (label: 'کارت به کارت', icon: Icons.credit_card_rounded, color: const Color(0xFF0EA5E9));
        case 'zarinpal':
          return (label: 'زرین‌پال', icon: Icons.verified_user_rounded, color: const Color(0xFFF59E0B));
        case 'cubepay':
          return (label: 'کیوبی‌پی', icon: Icons.account_balance_rounded, color: const Color(0xFF8B5CF6));
        case 'nowpayments':
          return (label: 'ارز دیجیتال', icon: Icons.currency_bitcoin_rounded, color: const Color(0xFFF97316));
        case 'cafebazaar':
          return (label: 'کافه‌بازار', icon: Icons.storefront_rounded, color: const Color(0xFF10B981));
        case 'myket':
          return (label: 'مایکت', icon: Icons.shopping_bag_rounded, color: const Color(0xFF06B6D4));
        default:
          return (label: k, icon: Icons.payments_rounded, color: const Color(0xFF64748B));
      }
    }

    String fmtCard(String raw) {
      final d = raw.replaceAll(RegExp(r'[^0-9]'), '');
      final out = StringBuffer();
      for (var i = 0; i < d.length; i++) {
        if (i > 0 && i % 4 == 0) out.write('  ');
        out.write(d[i]);
      }
      return out.toString();
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final isFree = price <= 0;
          final deduct = (useWallet && !isFree) ? (_walletBalance < price ? _walletBalance : price) : 0;
          final payable = isFree ? 0 : (price - deduct).clamp(0, price);
          final needGateway = !isFree && (!useWallet || payable > 0);
          final selMeta = gwMeta(selGateway);
          final card = _cards.isNotEmpty ? _cards.first : null;

          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
            padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
            decoration: const BoxDecoration(
              color: Color(0xFF0B1120),
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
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

                  // Plan Hero with Live FX
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [col1, col2], begin: Alignment.topRight, end: Alignment.bottomLeft),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: col2.withValues(alpha: 0.34), blurRadius: 16, offset: const Offset(0, 6))],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        children: [
                          Positioned.fill(child: KaraBannerFxLayer(style: fx, progress: 0.35, c1: col1, c2: col2)),
                          Padding(
                            padding: const EdgeInsets.all(15),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          if ('${p['badge'] ?? ''}'.trim().isNotEmpty)
                                            Container(
                                              margin: const EdgeInsets.only(bottom: 4),
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)),
                                              child: Text('${p['badge']}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                                            ),
                                          Text('${p['title']}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              const Icon(Icons.calendar_today_rounded, color: Colors.white70, size: 12.5),
                                              const SizedBox(width: 4),
                                              Text('مدت اشتراک: ${faFormatInt(days)} روز دسترسی کامل', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.9), fontSize: 10.8, fontWeight: FontWeight.w700)),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text('${faFormatInt(price)} ت', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                                  ],
                                ),
                                if (feats.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  ...feats.map((f) => Padding(
                                        padding: const EdgeInsets.only(bottom: 3),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 13.5),
                                            const SizedBox(width: 6),
                                            Expanded(child: Text(f, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.94), fontSize: 11))),
                                          ],
                                        ),
                                      )),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Smart Wallet Toggle Card
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setS(() => useWallet = !useWallet);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        gradient: useWallet
                            ? const LinearGradient(colors: [Color(0xFF064E3B), Color(0xFF0F172A)], begin: Alignment.topRight, end: Alignment.bottomLeft)
                            : const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF0F172A)]),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: useWallet ? const Color(0xFF10B981).withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.12),
                          width: useWallet ? 1.35 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: (useWallet ? const Color(0xFF10B981) : Colors.white).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(Icons.account_balance_wallet_rounded, color: useWallet ? const Color(0xFF34D399) : Colors.white54, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('کسر از کیف‌پول کارا', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.6, fontWeight: FontWeight.w900)),
                                    Text('موجودی فعلی: ${faFormatInt(_walletBalance)} تومان', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.68), fontSize: 10.2)),
                                  ],
                                ),
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                width: 46,
                                height: 26,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: useWallet ? const Color(0xFF10B981) : Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: AnimatedAlign(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutBack,
                                  alignment: useWallet ? Alignment.centerLeft : Alignment.centerRight,
                                  child: Container(width: 20, height: 20, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(12)),
                            child: Column(
                              children: [
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  const Text('مبلغ اشتراک:', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 10.5)),
                                  Text('${faFormatInt(price)} تومان', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                                ]),
                                const SizedBox(height: 4),
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  const Text('کسر از کیف‌پول:', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 10.5)),
                                  Text(deduct > 0 ? '- ${faFormatInt(deduct)} تومان' : '۰ تومان', style: TextStyle(fontFamily: 'Shabnam', color: deduct > 0 ? const Color(0xFF34D399) : Colors.white54, fontSize: 11, fontWeight: FontWeight.w800)),
                                ]),
                                const Divider(color: Colors.white12, height: 12),
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  const Text('مبلغ قابل پرداخت:', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.4, fontWeight: FontWeight.w900)),
                                  Text(
                                    isFree
                                        ? 'رایگان ✓'
                                        : (needGateway
                                            ? '${faFormatInt(payable)} تومان'
                                            : 'پرداخت کامل از کیف‌پول ✓'),
                                    style: TextStyle(fontFamily: 'Shabnam', color: (isFree || !needGateway) ? const Color(0xFF34D399) : const Color(0xFFFBBF24), fontSize: 12, fontWeight: FontWeight.w900),
                                  ),
                                ]),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Auto-expanding Payment Gateways Panel
                  AnimatedSize(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    child: !needGateway
                        ? const SizedBox.shrink()
                        : Container(
                            margin: const EdgeInsets.only(top: 12),
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: const Color(0xFF131C31),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: selMeta.color.withValues(alpha: 0.45)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.payments_rounded, color: Color(0xFFFBBF24), size: 17),
                                    SizedBox(width: 6),
                                    Text('انتخاب درگاه پرداخت باقیمانده', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.8, fontWeight: FontWeight.w900)),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: activeMethods.map((m) {
                                    final gm = gwMeta(m);
                                    final isSel = m == selGateway;
                                    return GestureDetector(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setS(() => selGateway = m);
                                      },
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 200),
                                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: isSel ? gm.color.withValues(alpha: 0.22) : const Color(0xFF0B1120),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: isSel ? gm.color : Colors.white12, width: isSel ? 1.4 : 1),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(gm.icon, size: 15, color: isSel ? gm.color : Colors.white60),
                                            const SizedBox(width: 5),
                                            Text(gm.label, style: TextStyle(fontFamily: 'Shabnam', color: isSel ? Colors.white : Colors.white70, fontSize: 10.8, fontWeight: FontWeight.w800)),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                if (selGateway == 'card' && card != null) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.all(11),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(colors: [Color(0xFF0C4A6E), Color(0xFF0B1120)], begin: Alignment.topRight, end: Alignment.bottomLeft),
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.35)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Text('${card['bank_name'] ?? 'کارت بانکی'}', style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFF7DD3FC), fontSize: 10.8, fontWeight: FontWeight.w900)),
                                            const Spacer(),
                                            Text('${card['holder_name'] ?? card['holder'] ?? ''}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10.8, fontWeight: FontWeight.w800)),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(child: Text(fmtCard('${card['card_number'] ?? ''}'), textDirection: TextDirection.ltr, style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800, letterSpacing: 1))),
                                            GestureDetector(
                                              onTap: () {
                                                Clipboard.setData(ClipboardData(text: '${card['card_number'] ?? ''}'));
                                                karaToast(context, 'شماره کارت کپی شد');
                                              },
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                                                child: const Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(Icons.copy_rounded, color: Colors.white, size: 12.5),
                                                    SizedBox(width: 4),
                                                    Text('کپی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.8, fontWeight: FontWeight.w800)),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                  ),

                  const SizedBox(height: 14),
                  KaraGlowPayButton(
                    loading: buying,
                    icon: isFree ? Icons.card_giftcard_rounded : (needGateway ? Icons.payments_rounded : Icons.workspace_premium_rounded),
                    colors: isFree
                        ? const [Color(0xFF059669), Color(0xFF10B981)]
                        : (needGateway
                            ? [selMeta.color, Color.lerp(selMeta.color, const Color(0xFF1E1B4B), 0.35)!]
                            : const [Color(0xFF059669), Color(0xFF0D9488)]),
                    label: buying
                        ? 'در حال فعال‌سازی...'
                        : (isFree
                            ? 'فعال‌سازی رایگان اشتراک'
                            : (needGateway
                                ? 'پرداخت ${faFormatInt(payable)} تومان با ${selMeta.label}'
                                : 'فعال‌سازی آنی با کیف‌پول کارا')),
                    onTap: buying
                        ? null
                        : () async {
                            if (needGateway) {
                              Clipboard.setData(ClipboardData(text: '$payable'));
                              Navigator.pop(ctx);
                              karaToast(context, 'مبلغ ${faFormatInt(payable)} تومان کپی شد؛ از بخش کیف‌پول با درگاه ${selMeta.label} پرداخت کنید.');
                              context.read<AppProvider>().goTab(2);
                              return;
                            }
                            setS(() => buying = true);
                            await _subscribe(planId: '${p['id']}');
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _subscribe({String? planId}) async {
    try {
      await context.read<AppProvider>().api.post('/api/media/subscribe', {
        if (planId != null && planId.isNotEmpty) 'plan_id': planId,
      });
      if (mounted) {
        HapticFeedback.heavyImpact();
        karaToast(context, 'اشتراک ویژه مولتی‌مدیا با موفقیت فعال شد!');
      }
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'موجودی کیف‌پول کافی نیست یا خطا رخ داد. ابتدا کیف‌پول را شارژ کنید.', error: true);
    }
  }

  void _openPlansSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.82),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        decoration: const BoxDecoration(
          color: Color(0xFF0B1120),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 14),
            const Text('انتخاب اشتراک مولتی‌مدیا کارا', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text('پرداخت آنی از کیف‌پول کارا و فعال‌سازی لحظه‌ای', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.65), fontSize: 11)),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _plans.length,
                itemBuilder: (_, i) {
                  final p = _plans[i];
                  final col1 = _hex('${p['color'] ?? '#833AB4'}', const Color(0xFF833AB4));
                  final col2 = _hex('${p['color2'] ?? '#E1306C'}', _igPink);
                  final feats = (p['features'] is List) ? (p['features'] as List).map((e) => '$e').toList() : <String>[];
                  final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
                  final days = int.tryParse('${p['duration_days'] ?? 30}') ?? 30;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [col1, col2], begin: Alignment.topRight, end: Alignment.bottomLeft),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: col2.withValues(alpha: 0.32), blurRadius: 16, offset: const Offset(0, 6))],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: KaraBannerFxLayer(
                              style: '${p['style'] ?? 'aurora'}',
                              progress: 0.35,
                              c1: col1,
                              c2: col2,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if ('${p['badge'] ?? ''}'.trim().isNotEmpty)
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)),
                                      child: Text('${p['badge']}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                                    ),
                                  Text('${p['title']}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                                  Text('${faFormatInt(days)} روز دسترسی نامحدود', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.85), fontSize: 10.8)),
                                ],
                              ),
                            ),
                            Text('${faFormatInt(price)} تومان', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                          ],
                        ),
                        if (feats.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          ...feats.map((f) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: [
                                    const Icon(Icons.check_circle_rounded, color: Colors.white, size: 14),
                                    const SizedBox(width: 6),
                                    Expanded(child: Text(f, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.94), fontSize: 11.2))),
                                  ],
                                ),
                              )),
                        ],
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openPlanCheckoutSheet(p);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: col1,
                            elevation: 0,
                            minimumSize: const Size.fromHeight(44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                          ),
                          child: const Text('انتخاب و پرداخت اشتراک', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ),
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

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final filtered = _items.where((it) {
      final catOk = _selectedCat == 'all' || '${it['category_id']}' == _selectedCat;
      final q = _query.trim();
      final qOk = q.isEmpty || '${it['title'] ?? ''}'.contains(q) || '${it['desc'] ?? ''}'.contains(q);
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
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.play_circle_fill_rounded, color: _igPink, size: 22),
              SizedBox(width: 6),
              Text('مولتی‌مدیا کارا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900)),
            ],
          ),
          actions: [
            IconButton(onPressed: _load, icon: Icon(Icons.refresh_rounded, color: c.primary)),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          color: _igPink,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 36),
            children: [
              // Instagram Story-Style Category Bar
              Container(
                color: c.card,
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
                child: SizedBox(
                  height: 108,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    children: [
                      _storyCircle(c, 'همه', Icons.grid_view_rounded, _selectedCat == 'all', () => setState(() => _selectedCat = 'all')),
                      ..._cats.map((cat) {
                        final id = '${cat['id']}';
                        return _storyCircle(c, '${cat['title']}', Icons.video_collection_rounded, _selectedCat == id, () => setState(() => _selectedCat = id));
                      }),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: c.cardBorder),

              // Sleek Animated Smart Search Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _query.trim().isNotEmpty
                          ? _igPink.withValues(alpha: 0.65)
                          : c.cardBorder,
                      width: _query.trim().isNotEmpty ? 1.4 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (_query.trim().isNotEmpty ? _igPink : Colors.black)
                            .withValues(alpha: _query.trim().isNotEmpty ? 0.16 : (c.isDark ? 0.22 : 0.04)),
                        blurRadius: _query.trim().isNotEmpty ? 16 : 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: _igGrad,
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: _igPink.withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.search_rounded, color: Colors.white, size: 19),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _query = v),
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 12.6,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'جستجو در ویدیوها، آموزش‌ها و کپشن‌ها...',
                            hintStyle: TextStyle(
                              fontFamily: 'Shabnam',
                              fontSize: 11.8,
                              color: c.textSecondary,
                            ),
                            filled: true,
                            fillColor: Colors.transparent,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                        child: _query.trim().isNotEmpty
                            ? Row(
                                key: const ValueKey('active'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: _igPink.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      '${faFormatInt(filtered.length)} نتیجه',
                                      style: const TextStyle(
                                        fontFamily: 'Shabnam',
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                        color: _igPink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      _searchCtrl.clear();
                                      setState(() => _query = '');
                                    },
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: c.surface,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: c.cardBorder),
                                      ),
                                      child: Icon(Icons.close_rounded, size: 15, color: c.textSecondary),
                                    ),
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(key: ValueKey('empty')),
                      ),
                    ],
                  ),
                ),
              ),

              if (_hasSub && !_globalFree)
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF065F46), Color(0xFF10B981)], begin: Alignment.topRight, end: Alignment.bottomLeft),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 5))],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
                            child: const Icon(Icons.verified_rounded, color: Colors.white, size: 22),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('اشتراک ویژه مولتی‌مدیا فعال است', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
                                Text(
                                  _daysLeft() > 0 ? 'اعتبار باقی‌مانده: ${faFormatInt(_daysLeft())} روز' : 'دسترسی نامحدود فعال',
                                  style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.9), fontSize: 10.8, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          if (_plans.isNotEmpty)
                            TextButton(
                              onPressed: _openPlansSheet,
                              style: TextButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF065F46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6)),
                              child: const Text('تمدید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900)),
                            ),
                        ],
                      ),
                      if (_daysLeft() > 0) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: (_daysLeft() / 30).clamp(0.05, 1.0),
                            minHeight: 6,
                            backgroundColor: Colors.white.withValues(alpha: 0.24),
                            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              else if (!_hasSub && (_plans.isNotEmpty || _monthlyPrice > 0))
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: _igGrad),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('اشتراک ویژه مولتی‌مدیا', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
                            Text(
                              _plans.isNotEmpty ? '${faFormatInt(_plans.length)} پلن متنوع با فعال‌سازی آنی' : '${faFormatInt(_monthlyPrice)} تومان / ماهانه',
                              style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.9), fontSize: 10.5),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: _plans.isNotEmpty ? _openPlansSheet : () => _subscribe(),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF833AB4), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
                        child: Text(_plans.isNotEmpty ? 'مشاهده پلن‌ها' : 'فعال‌سازی', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ),
                ),

              if (_loading)
                const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator(color: _igPink)))
              else if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: KaraEmpty(icon: Icons.play_circle_outline_rounded, title: 'ویدیویی موجود نیست', message: 'به‌زودی ویدیوهای جدید در این دسته‌بندی منتشر می‌شود.'),
                )
              else
                ...filtered.map((it) => _feedCard(c, it)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _storyCircle(KaraColors c, String label, IconData icon, bool sel, VoidCallback onTap) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedScale(
        duration: const Duration(milliseconds: 180),
        scale: sel ? 1.03 : 0.98,
        child: Container(
          constraints: const BoxConstraints(minWidth: 76, maxWidth: 108),
          margin: const EdgeInsets.symmetric(horizontal: 5),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.all(2.8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: sel
                      ? const LinearGradient(colors: _igGrad, begin: Alignment.topRight, end: Alignment.bottomLeft)
                      : LinearGradient(colors: [c.cardBorder, c.cardBorder]),
                  boxShadow: sel
                      ? [BoxShadow(color: _igPink.withValues(alpha: 0.34), blurRadius: 10, offset: const Offset(0, 3))]
                      : const [],
                ),
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.surface,
                    border: Border.all(color: c.card, width: 2.2),
                  ),
                  child: Icon(icon, color: sel ? _igPink : c.textSecondary, size: 25),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Shabnam',
                  fontSize: 10.2,
                  height: 1.22,
                  fontWeight: sel ? FontWeight.w900 : FontWeight.w700,
                  color: sel ? c.textPrimary : c.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _feedCard(KaraColors c, Map<String, dynamic> it) {
    final id = '${it['id']}';
    final liked = _liked.contains(id);
    final saved = _saved.contains(id);
    final free = it['is_free'] == true;
    final thumb = _resolveUrl('${it['thumb_url'] ?? ''}');
    final duration = '${it['duration'] ?? ''}'.trim();
    final caption = '${it['desc'] ?? ''}'.trim();

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Post header (Instagram style)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: _igGrad)),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${it['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                      Text(_catTitle('${it['category_id']}'), style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (free ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    free ? 'رایگان' : 'VIP',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: free ? const Color(0xFF10B981) : const Color(0xFFD97706)),
                  ),
                ),
              ],
            ),
          ),

          // Video Preview Area
          GestureDetector(
            onTap: () => _openVideo(it),
            child: Container(
              height: 215,
              color: const Color(0xFF0F172A),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (thumb.isNotEmpty)
                    Image.network(thumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                  Container(color: Colors.black.withValues(alpha: 0.25)),
                  Center(
                    child: Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(colors: _igGrad),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 16)],
                      ),
                      child: Icon(
                        (!free && !_hasSub) ? Icons.lock_rounded : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                  ),
                  if (duration.isNotEmpty)
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(7)),
                        child: Text(duration, style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Action Bar (Like / Share / Bookmark)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                IconButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    setState(() => liked ? _liked.remove(id) : _liked.add(id));
                  },
                  icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: liked ? const Color(0xFFEF4444) : c.textPrimary),
                ),
                IconButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _resolveUrl('${it['url'] ?? ''}')));
                    karaToast(context, 'لینک ویدیو کپی شد.');
                  },
                  icon: Icon(Icons.share_outlined, color: c.textPrimary),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    setState(() => saved ? _saved.remove(id) : _saved.add(id));
                  },
                  icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: saved ? _igPink : c.textPrimary),
                ),
              ],
            ),
          ),

          // Caption
          if (caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Text(
                caption,
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, height: 1.55, color: c.textPrimary),
              ),
            ),
        ],
      ),
    );
  }
}
