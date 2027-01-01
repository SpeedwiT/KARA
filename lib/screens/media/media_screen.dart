import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../main.dart' show karaFullscreenVideo;
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_dest_card_box.dart';
import '../../widgets/kara_kit.dart';
import '../../widgets/kara_saved_card_picker.dart';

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
  bool _expiredNoticeShown = false;
  Timer? _subTimer;
  final ValueNotifier<int> _subTick = ValueNotifier<int>(0);
  String? _activeVideoId;
  int _walletBalance = 0;
  List<String> _methods = [];
  List<Map<String, dynamic>> _cards = [];
  int _monthlyPrice = 0;
  String _selectedCat = 'all';
  String _selectedSubCat = 'all';
  String _selectedSeason = 'all';
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<String> _liked = {};
  final Set<String> _saved = {};

  List<Map<String, dynamic>> _cats = [];
  List<Map<String, dynamic>> _seasons = [];
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _plans = [];

  @override
  void initState() {
    super.initState();
    _load();
    _subTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_hasSub || _globalFree || _globalExpiresAt <= 0) return;
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (_globalExpiresAt <= nowSec) {
        setState(() => _hasSub = false);
        _showExpiredDialog();
      } else {
        // Update ONLY the VIP banner countdown — never rebuild the whole MediaScreen / video player!
        final rem = _globalExpiresAt - nowSec;
        if (rem < 86400 || nowSec % 30 == 0) {
          _subTick.value = nowSec;
        }
      }
    });
  }

  @override
  void dispose() {
    _subTimer?.cancel();
    _subTick.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String _resolveUrl(String raw) {
    return context.read<AppProvider>().resolveMediaUrl(raw);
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
      final rawSeasons = (cRes['seasons'] as List?) ?? const [];
      final rawItems = (iRes['items'] as List?) ?? const [];
      final rawPlans = (cRes['plans'] as List?) ?? const [];
      setState(() {
        _cats = rawCats.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _seasons = rawSeasons.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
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
      if (_plans.isNotEmpty) _openPlansSheet();
      return;
    }
    final url = _resolveUrl('${it['url'] ?? ''}');
    if (url.isEmpty) {
      karaToast(context, 'آدرس ویدیو یافت نشد.', error: true);
      return;
    }
    final id = '${it['id'] ?? url}';
    setState(() => _activeVideoId = (_activeVideoId == id) ? null : id);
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
    return diff ~/ 86400;
  }

  String _remainingLabel() {
    if (_globalExpiresAt <= 0) return 'دسترسی نامحدود فعال';
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final diff = _globalExpiresAt - nowSec;
    if (diff <= 0) return 'منقضی شده';
    final d = diff ~/ 86400;
    final h = (diff % 86400) ~/ 3600;
    final m = (diff % 3600) ~/ 60;
    final s = diff % 60;
    if (d > 0) {
      return 'اعتبار: ${faFormatInt(d)} روز و ${faFormatInt(h)} ساعت و ${faFormatInt(m)} دقیقه';
    }
    return 'اعتبار: ${faDigits('${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}')} باقی‌مانده';
  }

  void _showExpiredDialog() {
    if (_expiredNoticeShown || !mounted) return;
    _expiredNoticeShown = true;
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final c = KaraColors.of(ctx);
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.40), width: 1.3),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.22),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFEF4444), Color(0xFFF97316)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: const Color(0xFFEF4444).withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 5)),
                    ],
                  ),
                  child: const Icon(Icons.timer_off_rounded, color: Colors.white, size: 30),
                ),
                const SizedBox(height: 14),
                Text(
                  'اشتراک ویژه شما به پایان رسید',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  'اعتبار اشتراک مولتی‌مدیا کارا به اتمام رسیده است. برای ادامه دسترسی بدون وقفه به تمامی ویدیوها و دوره‌ها، اشتراک خود را تمدید کنید.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, height: 1.6, color: c.textSecondary),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        child: Text('فعلاً نه', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w700, color: c.textSecondary)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          if (_plans.isNotEmpty) _openPlansSheet();
                        },
                        icon: const Icon(Icons.autorenew_rounded, size: 18),
                        label: const Text('تمدید فوری اشتراک', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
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
    bool uploadingReceipt = false;
    Uint8List? receiptBytes;
    String receiptUrl = '';
    final payerCardCtrl = TextEditingController();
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
        if (i > 0 && i % 4 == 0) out.write('-');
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
          final c = KaraColors.of(ctx);
          final isDark = c.isDark;
          final sheetBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
          final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
          final innerBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9);
          final ink = isDark ? Colors.white : const Color(0xFF0F172A);
          final subInk = isDark ? Colors.white.withValues(alpha: 0.65) : const Color(0xFF64748B);
          final lineCol = isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0);
          final isFree = price <= 0;
          final deduct = (useWallet && !isFree) ? (_walletBalance < price ? _walletBalance : price) : 0;
          final payable = isFree ? 0 : (price - deduct).clamp(0, price);
          final needGateway = !isFree && (!useWallet || payable > 0);
          final selMeta = gwMeta(selGateway);
          final card = _cards.isNotEmpty ? _cards.first : null;

          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
            padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
              border: Border(top: BorderSide(color: lineCol)),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(99)))),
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

                  // Smart Wallet Toggle Card (matches Virtual Products gold standard)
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
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: useWallet ? const Color(0xFF10B981).withValues(alpha: 0.75) : lineCol,
                          width: useWallet ? 1.45 : 1,
                        ),
                        boxShadow: useWallet
                            ? [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.14), blurRadius: 12, offset: const Offset(0, 4))]
                            : const [],
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                width: 46,
                                height: 26,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: useWallet ? const Color(0xFF10B981) : (isDark ? Colors.white.withValues(alpha: 0.18) : const Color(0xFFCBD5E1)),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: AnimatedAlign(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutBack,
                                  alignment: useWallet ? Alignment.centerLeft : Alignment.centerRight,
                                  child: Container(width: 20, height: 20, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text('کسر از کیف‌پول کارا', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.6, fontWeight: FontWeight.w900)),
                                    Text('موجودی فعلی: ${faFormatInt(_walletBalance)} تومان', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.2)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: (useWallet ? const Color(0xFF10B981) : subInk).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(Icons.account_balance_wallet_rounded, color: useWallet ? const Color(0xFF10B981) : subInk, size: 20),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                            decoration: BoxDecoration(color: innerBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: lineCol)),
                            child: Column(
                              children: [
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  Text('مبلغ اشتراک:', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.5)),
                                  Text('${faFormatInt(price)} تومان', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11, fontWeight: FontWeight.w800)),
                                ]),
                                const SizedBox(height: 4),
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  Text('کسر از کیف‌پول:', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.5)),
                                  Text(deduct > 0 ? '- ${faFormatInt(deduct)} تومان' : '۰ تومان', style: TextStyle(fontFamily: 'Shabnam', color: deduct > 0 ? const Color(0xFF059669) : subInk, fontSize: 11, fontWeight: FontWeight.w800)),
                                ]),
                                Divider(color: lineCol, height: 12),
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  Text('مبلغ قابل پرداخت:', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.4, fontWeight: FontWeight.w900)),
                                  Text(
                                    isFree
                                        ? 'رایگان ✓'
                                        : (needGateway
                                            ? '${faFormatInt(payable)} تومان'
                                            : 'پرداخت کامل از کیف‌پول ✓'),
                                    style: TextStyle(fontFamily: 'Shabnam', color: (isFree || !needGateway) ? const Color(0xFF059669) : const Color(0xFFD97706), fontSize: 12, fontWeight: FontWeight.w900),
                                  ),
                                ]),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Auto-expanding Payment Gateways Panel (identical to Virtual Products)
                  AnimatedSize(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    child: !needGateway
                        ? const SizedBox.shrink()
                        : Container(
                            margin: const EdgeInsets.only(top: 12),
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: selMeta.color.withValues(alpha: 0.45)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.payments_rounded, color: Color(0xFFF59E0B), size: 17),
                                    const SizedBox(width: 6),
                                    Text('انتخاب درگاه پرداخت باقیمانده', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.8, fontWeight: FontWeight.w900)),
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
                                          color: isSel ? gm.color.withValues(alpha: isDark ? 0.22 : 0.14) : innerBg,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: isSel ? gm.color : lineCol, width: isSel ? 1.4 : 1),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(gm.icon, size: 15, color: isSel ? gm.color : subInk),
                                            const SizedBox(width: 5),
                                            Text(gm.label, style: TextStyle(fontFamily: 'Shabnam', color: isSel ? (isDark ? Colors.white : gm.color) : subInk, fontSize: 10.8, fontWeight: FontWeight.w800)),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                if (selGateway == 'card' && card != null) ...[
                                  const SizedBox(height: 12),
                                  KaraDestCardBox.fromMap(card),
                                  const SizedBox(height: 10),
                                  KaraSavedCardPicker(
                                    controller: payerCardCtrl,
                                    dark: isDark,
                                    onSelected: () => setS(() {}),
                                  ),
                                  TextField(
                                    controller: payerCardCtrl,
                                    keyboardType: TextInputType.number,
                                    textDirection: TextDirection.ltr,
                                    textAlign: TextAlign.center,
                                    inputFormatters: [_MediaCardDashFormatter()],
                                    style: TextStyle(fontFamily: 'Poppins', color: ink, fontSize: 12.8, fontWeight: FontWeight.w700, letterSpacing: 0.6),
                                    decoration: InputDecoration(
                                      labelText: 'شماره کارت واریزکننده',
                                      hintText: '6037-0000-0000-0000',
                                      labelStyle: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 11),
                                      hintStyle: TextStyle(fontFamily: 'Poppins', color: subInk, fontSize: 11),
                                      prefixIcon: const Icon(Icons.credit_card_rounded, color: Color(0xFF38BDF8), size: 18),
                                      filled: true,
                                      fillColor: innerBg,
                                      isDense: true,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  GestureDetector(
                                    onTap: uploadingReceipt
                                        ? null
                                        : () async {
                                            final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 84);
                                            if (x == null) return;
                                            final bytes = await x.readAsBytes();
                                            setS(() {
                                              receiptBytes = bytes;
                                              uploadingReceipt = true;
                                            });
                                            try {
                                              final up = await context.read<AppProvider>().api.uploadBytes(
                                                    '/api/forms/upload',
                                                    'file',
                                                    bytes,
                                                    filename: x.name.isNotEmpty ? x.name : 'receipt.jpg',
                                                  );
                                              final u = '${up['url'] ?? ''}'.trim();
                                              if (u.isNotEmpty) setS(() => receiptUrl = u);
                                            } catch (_) {
                                              if (mounted) karaToast(context, 'آپلود رسید ناموفق بود', error: true);
                                            } finally {
                                              setS(() => uploadingReceipt = false);
                                            }
                                          },
                                    child: Container(
                                      height: receiptBytes != null ? 132 : 58,
                                      decoration: BoxDecoration(
                                        color: innerBg,
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                          color: receiptUrl.isNotEmpty ? const Color(0xFF10B981) : const Color(0xFF38BDF8).withValues(alpha: 0.45),
                                          width: 1.2,
                                        ),
                                      ),
                                      child: receiptBytes != null
                                          ? ClipRRect(
                                              borderRadius: BorderRadius.circular(12),
                                              child: Stack(
                                                fit: StackFit.expand,
                                                children: [
                                                  Image.memory(receiptBytes!, fit: BoxFit.cover),
                                                  Positioned(
                                                    bottom: 6,
                                                    right: 6,
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: uploadingReceipt ? const Color(0xFF7C3AED) : const Color(0xFF10B981),
                                                        borderRadius: BorderRadius.circular(99),
                                                      ),
                                                      child: Text(
                                                        uploadingReceipt ? 'در حال ارسال...' : 'رسید آماده ثبت ✓',
                                                        style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.8, fontWeight: FontWeight.w900),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            )
                                          : Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                const Icon(Icons.upload_file_rounded, color: Color(0xFF38BDF8), size: 20),
                                                const SizedBox(width: 7),
                                                Text('آپلود تصویر رسید واریز', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.8, fontWeight: FontWeight.w800)),
                                              ],
                                            ),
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
                    icon: isFree
                        ? Icons.card_giftcard_rounded
                        : (needGateway
                            ? (selGateway == 'card' && receiptUrl.isEmpty
                                ? Icons.upload_file_rounded
                                : Icons.payments_rounded)
                            : Icons.account_balance_wallet_rounded),
                    colors: isFree
                        ? const [Color(0xFF059669), Color(0xFF10B981)]
                        : (needGateway
                            ? (selGateway == 'card' && receiptUrl.isEmpty
                                ? const [Color(0xFF64748B), Color(0xFF475569)]
                                : (selGateway == 'card'
                                    ? const [Color(0xFF059669), Color(0xFF0284C7)]
                                    : [selMeta.color, Color.lerp(selMeta.color, const Color(0xFF1E1B4B), 0.35)!]))
                            : const [Color(0xFF059669), Color(0xFF0D9488)]),
                    label: buying
                        ? 'در حال ثبت...'
                        : (isFree
                            ? 'فعال‌سازی رایگان اشتراک'
                            : (needGateway
                                ? (selGateway == 'card'
                                    ? (receiptUrl.isEmpty
                                        ? 'ابتدا تصویر رسید را آپلود کنید'
                                        : 'پرداخت ${faFormatInt(payable)} تومان')
                                    : 'پرداخت ${faFormatInt(payable)} تومان با ${selMeta.label}')
                                : 'فعال‌سازی آنی با کیف‌پول کارا')),
                    onTap: buying
                        ? null
                        : () async {
                            if (needGateway) {
                              if (selGateway == 'card') {
                                if (uploadingReceipt) {
                                  karaToast(context, 'لطفاً صبر کنید تا آپلود رسید کامل شود.', error: true);
                                  return;
                                }
                                if (receiptUrl.isEmpty) {
                                  karaToast(context, 'لطفاً تصویر رسید واریز را آپلود کنید.', error: true);
                                  return;
                                }
                                setS(() => buying = true);
                                try {
                                  final rRes = await context.read<AppProvider>().api.post('/api/media/subscribe-card', {
                                    'plan_id': '${p['id']}',
                                    'payer_card': payerCardCtrl.text.trim(),
                                    'receipt_url': receiptUrl,
                                    'amount': payable,
                                  });
                                  if (!mounted) return;
                                  HapticFeedback.heavyImpact();
                                  Navigator.pop(ctx);
                                  karaToast(context, 'رسید (${rRes['invoice_code'] ?? ''}) ارسال شد؛ پس از تأیید ادمین، اشتراک خودکار فعال می‌شود ✓');
                                  await _load();
                                } catch (_) {
                                  setS(() => buying = false);
                                  if (mounted) karaToast(context, 'ثبت رسید ناموفق بود. دوباره تلاش کنید.', error: true);
                                }
                                return;
                              }
                              setS(() => buying = true);
                              try {
                                final cRes = await context.read<AppProvider>().api.post('/api/wallet/charge', {
                                  'gateway': selGateway,
                                  'amount': payable,
                                });
                                final url = '${cRes['pay_url'] ?? cRes['redirect_url'] ?? cRes['url'] ?? ''}'.trim();
                                if (url.isNotEmpty) {
                                  final uri = Uri.tryParse(url);
                                  if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
                                  if (mounted) Navigator.pop(ctx);
                                } else {
                                  setS(() => buying = false);
                                  if (mounted) karaToast(context, 'لینک درگاه آماده نشد.', error: true);
                                }
                              } catch (_) {
                                setS(() => buying = false);
                                if (mounted) karaToast(context, 'ارتباط با درگاه برقرار نشد.', error: true);
                              }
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
    final walletBal = _walletBalance;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = KaraColors.of(ctx);
        final isDark = c.isDark;
        final sheetBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
        final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
        final ink = isDark ? Colors.white : const Color(0xFF0F172A);
        final subInk = isDark ? Colors.white.withValues(alpha: 0.68) : const Color(0xFF475569);
        final lineCol = isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0);
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(top: BorderSide(color: lineCol)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFEC4899)]),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [BoxShadow(color: const Color(0xFFEC4899).withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
                    ),
                    child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('انتخاب اشتراک مولتی‌مدیا کارا', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 15, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 2),
                        Text('پرداخت آنی با کیف‌پول یا درگاه بانکی و فعال‌سازی لحظه‌ای', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.4, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: lineCol),
                      ),
                      child: Icon(Icons.close_rounded, color: subInk, size: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Sleek Framed Wallet Balance Card
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF131C31), Color(0xFF0F172A)]
                        : const [Colors.white, Color(0xFFF8FAFC)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.35 : 0.28), width: 1.15),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.14 : 0.08),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF059669), Color(0xFF10B981)],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [
                          BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.32), blurRadius: 8, offset: const Offset(0, 3)),
                        ],
                      ),
                      child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 21),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('موجودی فعلی کیف‌پول', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                faFormatInt(walletBal),
                                style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 15, fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(width: 4),
                              Text('تومان', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.2, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isDark
                              ? [const Color(0xFF7C3AED).withValues(alpha: 0.28), const Color(0xFFEC4899).withValues(alpha: 0.22)]
                              : [const Color(0xFFF3E8FF), const Color(0xFFFCE7F3)],
                        ),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(color: Color(0xFF7C3AED), shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${faFormatInt(_plans.length)} پلن فعال',
                            style: TextStyle(
                              fontFamily: 'Shabnam',
                              color: isDark ? const Color(0xFFDDD6FE) : const Color(0xFF6D28D9),
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_hasSub && !_globalFree && _daysLeft() > 0) ...[
                const SizedBox(height: 9),
                // Sleek Active Subscription Status Strip with separate days badge & progress bar
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? [const Color(0xFF064E3B).withValues(alpha: 0.65), const Color(0xFF065F46).withValues(alpha: 0.35)]
                          : const [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45), width: 1.15),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              borderRadius: BorderRadius.circular(9),
                              boxShadow: [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.3), blurRadius: 6)],
                            ),
                            child: const Icon(Icons.verified_rounded, color: Colors.white, size: 16),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'اشتراک ویژه شما فعال است',
                              style: TextStyle(
                                fontFamily: 'Shabnam',
                                color: isDark ? const Color(0xFFA7F3D0) : const Color(0xFF065F46),
                                fontSize: 11.4,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.black.withValues(alpha: 0.25) : Colors.white,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
                            ),
                            child: Text(
                              '${faFormatInt(_daysLeft())} روز باقی‌مانده',
                              style: TextStyle(
                                fontFamily: 'Shabnam',
                                color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
                                fontSize: 9.8,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (_daysLeft() / 30).clamp(0.05, 1.0),
                          minHeight: 5,
                          backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.18),
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              // Framed 3-Column Smart Benefit Cards
              Row(
                children: [
                  for (final item in const [
                    (Icons.bolt_rounded, 'فعال‌سازی آنی', 'تحویل لحظه‌ای', Color(0xFFF59E0B)),
                    (Icons.hd_rounded, 'کیفیت کامل', 'پخش روان HD', Color(0xFF0EA5E9)),
                    (Icons.shield_rounded, 'پرداخت امن', 'درگاه مطمئن', Color(0xFF10B981)),
                  ])
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: item.$4.withValues(alpha: isDark ? 0.30 : 0.22)),
                          boxShadow: [
                            BoxShadow(color: item.$4.withValues(alpha: isDark ? 0.08 : 0.06), blurRadius: 8, offset: const Offset(0, 3)),
                          ],
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: item.$4.withValues(alpha: isDark ? 0.18 : 0.13),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(item.$1, color: item.$4, size: 15.5),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              item.$2,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 9.8, fontWeight: FontWeight.w900),
                            ),
                            Text(
                              item.$3,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 8.6, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: _plans.length,
                  itemBuilder: (_, i) {
                    final p = _plans[i];
                    final col1 = _hex('${p['color'] ?? '#833AB4'}', const Color(0xFF833AB4));
                    final col2 = _hex('${p['color2'] ?? '#E1306C'}', _igPink);
                    final rawFeats = (p['features'] is List) ? (p['features'] as List).map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList() : <String>[];
                    final feats = rawFeats.isNotEmpty
                        ? rawFeats
                        : const [
                            'دسترسی نامحدود به تمام ویدیوهای ویژه و اختصاصی',
                            'تماشا بدون محدودیت در تمام دسته‌بندی‌ها',
                            'فعال‌سازی خودکار و آنی پس از پرداخت',
                          ];
                    final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
                    final days = (int.tryParse('${p['duration_days'] ?? 30}') ?? 30).clamp(1, 3650);
                    final dailyCost = price > 0 ? (price / days).round() : 0;
                    final badgeTxt = '${p['badge'] ?? ''}'.trim();
                    final descTxt = '${p['description'] ?? ''}'.trim();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [col1, col2], begin: Alignment.topRight, end: Alignment.bottomLeft),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.2),
                        boxShadow: [BoxShadow(color: col2.withValues(alpha: isDark ? 0.34 : 0.26), blurRadius: 18, offset: const Offset(0, 7))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(23),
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
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              children: [
                                                if (badgeTxt.isNotEmpty)
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: Colors.black.withValues(alpha: 0.22),
                                                      borderRadius: BorderRadius.circular(99),
                                                      border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        const Icon(Icons.local_fire_department_rounded, color: Color(0xFFFDE047), size: 12),
                                                        const SizedBox(width: 3),
                                                        Text(badgeTxt, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                                                      ],
                                                    ),
                                                  ),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white.withValues(alpha: 0.18),
                                                    borderRadius: BorderRadius.circular(99),
                                                  ),
                                                  child: Text('${faFormatInt(days)} روز اعتبار', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 7),
                                            Text('${p['title']}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                                            if (descTxt.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(top: 2),
                                                child: Text(descTxt, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.9), fontSize: 10.6)),
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              price == 0 ? 'رایگان' : faFormatInt(price),
                                              style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w900),
                                            ),
                                            if (price > 0)
                                              Text(
                                                'تومان',
                                                style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.85), fontSize: 9.8, fontWeight: FontWeight.w700),
                                              ),
                                            if (dailyCost > 0)
                                              Padding(
                                                padding: const EdgeInsets.only(top: 2),
                                                child: Text(
                                                  'روزی ~${faFormatInt(dailyCost)} ت',
                                                  style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFFFDE047), fontSize: 9.2, fontWeight: FontWeight.w800),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                                    ),
                                    child: Column(
                                      children: feats
                                          .map((f) => Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 2.5),
                                                child: Row(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    const Padding(
                                                      padding: EdgeInsets.only(top: 2),
                                                      child: Icon(Icons.check_circle_rounded, color: Color(0xFF6EE7B7), size: 14.5),
                                                    ),
                                                    const SizedBox(width: 7),
                                                    Expanded(
                                                      child: Text(
                                                        f,
                                                        style: TextStyle(
                                                          fontFamily: 'Shabnam',
                                                          color: Colors.white.withValues(alpha: 0.96),
                                                          fontSize: 11.2,
                                                          height: 1.38,
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ))
                                          .toList(),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Material(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        Navigator.pop(ctx);
                                        _openPlanCheckoutSheet(p);
                                      },
                                      child: Container(
                                        height: 45,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(14),
                                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 8, offset: const Offset(0, 3))],
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.rocket_launch_rounded, color: col1, size: 17),
                                            const SizedBox(width: 7),
                                            Text(
                                              price == 0 ? 'فعال‌سازی رایگان اشتراک' : 'انتخاب و پرداخت اشتراک',
                                              style: TextStyle(fontFamily: 'Shabnam', color: col1, fontSize: 12.6, fontWeight: FontWeight.w900),
                                            ),
                                            const SizedBox(width: 6),
                                            Icon(Icons.arrow_back_ios_new_rounded, color: col1.withValues(alpha: 0.75), size: 12.5),
                                          ],
                                        ),
                                      ),
                                    ),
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
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final rootCats = _cats.where((cat) => '${cat['parent_id'] ?? ''}'.trim().isEmpty).toList();
    final subCats = _selectedCat == 'all'
        ? const <Map<String, dynamic>>[]
        : _cats.where((cat) => '${cat['parent_id'] ?? ''}'.trim() == _selectedCat).toList();
    final allowedCatIds = _selectedSubCat != 'all'
        ? {_selectedSubCat}
        : (_selectedCat == 'all'
            ? null
            : {_selectedCat, ...subCats.map((s) => '${s['id']}')});
    final visibleSeasons = _seasons.where((s) {
      if (allowedCatIds == null) return true;
      return allowedCatIds.contains('${s['category_id'] ?? ''}');
    }).toList();

    final filtered = _items.where((it) {
      final catOk = allowedCatIds == null || allowedCatIds.contains('${it['category_id']}');
      final seasonOk = _selectedSeason == 'all' || '${it['season_id'] ?? ''}' == _selectedSeason;
      final q = _query.trim();
      final qOk = q.isEmpty || '${it['title'] ?? ''}'.contains(q) || '${it['desc'] ?? ''}'.contains(q);
      return catOk && seasonOk && qOk;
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
              // Instagram Story-Style Root Category Bar (with cover photos!)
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
                      _storyCircle(
                        c,
                        'همه',
                        Icons.grid_view_rounded,
                        _selectedCat == 'all',
                        () => setState(() {
                          _selectedCat = 'all';
                          _selectedSubCat = 'all';
                          _selectedSeason = 'all';
                        }),
                      ),
                      ...rootCats.map((cat) {
                        final id = '${cat['id']}';
                        final cover = _resolveUrl('${cat['cover_url'] ?? ''}');
                        return _storyCircle(
                          c,
                          '${cat['title']}',
                          Icons.video_collection_rounded,
                          _selectedCat == id,
                          () => setState(() {
                            _selectedCat = id;
                            _selectedSubCat = 'all';
                            _selectedSeason = 'all';
                          }),
                          coverUrl: cover,
                        );
                      }),
                    ],
                  ),
                ),
              ),
              if (subCats.isNotEmpty)
                Container(
                  color: c.card,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _subPill(c, 'همه زیردسته‌ها', _selectedSubCat == 'all', () => setState(() {
                          _selectedSubCat = 'all';
                          _selectedSeason = 'all';
                        })),
                        ...subCats.map((sub) {
                          final sid = '${sub['id']}';
                          return _subPill(c, '${sub['title']}', _selectedSubCat == sid, () => setState(() {
                            _selectedSubCat = sid;
                            _selectedSeason = 'all';
                          }));
                        }),
                      ],
                    ),
                  ),
                ),
              if (visibleSeasons.isNotEmpty)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.layers_rounded, size: 15, color: Color(0xFF7C3AED)),
                          const SizedBox(width: 5),
                          Text('فصل‌های سریال / مجموعه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w900, color: c.textPrimary)),
                        ],
                      ),
                      const SizedBox(height: 7),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            _subPill(c, 'همه فصل‌ها', _selectedSeason == 'all', () => setState(() => _selectedSeason = 'all'), accent: const Color(0xFF7C3AED)),
                            ...visibleSeasons.map((s) {
                              final sid = '${s['id']}';
                              final epCnt = int.tryParse('${s['episodes_count'] ?? 0}') ?? 0;
                              return _subPill(
                                c,
                                '${s['title']} (${faFormatInt(epCnt)})',
                                _selectedSeason == sid,
                                () => setState(() => _selectedSeason = sid),
                                accent: const Color(0xFF7C3AED),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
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
                ValueListenableBuilder<int>(
                  valueListenable: _subTick,
                  builder: (_, __, ___) {
                    final dLeft = _daysLeft();
                    return _VipMediaBanner(
                      active: true,
                      pauseFx: _activeVideoId != null,
                      title: dLeft == 0 && _globalExpiresAt > 0
                          ? 'کمتر از یک روز تا پایان اشتراک!'
                          : (dLeft <= 7 && _globalExpiresAt > 0
                              ? 'اشتراک ویژه رو به پایان است'
                              : 'اشتراک ویژه مولتی‌مدیا فعال است'),
                      subtitle: _remainingLabel(),
                      buttonLabel: _plans.isNotEmpty ? 'مدیریت و تمدید اشتراک' : '',
                      daysLeft: dLeft,
                      expiresAt: _globalExpiresAt,
                      onTap: _plans.isNotEmpty ? _openPlansSheet : null,
                    );
                  },
                )
              else if (!_hasSub && (_plans.isNotEmpty || _monthlyPrice > 0))
                _VipMediaBanner(
                  active: false,
                  pauseFx: _activeVideoId != null,
                  title: 'اشتراک ویژه مولتی‌مدیا',
                  subtitle: _plans.isNotEmpty
                      ? '${faFormatInt(_plans.length)} پلن متنوع • دسترسی کامل و فعال‌سازی آنی'
                      : '${faFormatInt(_monthlyPrice)} تومان / ماهانه • فعال‌سازی آنی',
                  buttonLabel: _plans.isNotEmpty ? 'مشاهده و انتخاب پلن‌ها' : 'فعال‌سازی اشتراک ویژه',
                  daysLeft: 0,
                  onTap: _plans.isNotEmpty ? _openPlansSheet : () => _subscribe(),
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

  Widget _subPill(KaraColors c, String label, bool sel, VoidCallback onTap, {Color accent = _igPink}) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(left: 7),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
        decoration: BoxDecoration(
          color: sel ? accent : c.surface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: sel ? accent : c.cardBorder),
          boxShadow: sel ? [BoxShadow(color: accent.withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 2))] : const [],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Shabnam',
            fontSize: 10.6,
            fontWeight: sel ? FontWeight.w900 : FontWeight.w700,
            color: sel ? Colors.white : c.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _storyCircle(KaraColors c, String label, IconData icon, bool sel, VoidCallback onTap, {String coverUrl = ''}) {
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
                  child: ClipOval(
                    child: coverUrl.isNotEmpty
                        ? Image.network(coverUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(icon, color: sel ? _igPink : c.textSecondary, size: 25))
                        : Icon(icon, color: sel ? _igPink : c.textSecondary, size: 25),
                  ),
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
    final seasonId = '${it['season_id'] ?? ''}'.trim();
    final epNum = int.tryParse('${it['episode_number'] ?? 0}') ?? 0;
    final seasonHit = seasonId.isEmpty ? null : _seasons.where((s) => '${s['id']}' == seasonId).firstOrNull;
    final subHeader = seasonHit != null
        ? '${seasonHit['title']}${epNum > 0 ? ' • قسمت ${faFormatInt(epNum)}' : ''}'
        : _catTitle('${it['category_id']}');

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _activeVideoId == id ? _igPink.withValues(alpha: 0.45) : c.cardBorder,
          width: _activeVideoId == id ? 1.35 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (_activeVideoId == id ? _igPink : Colors.black)
                .withValues(alpha: _activeVideoId == id ? 0.14 : (c.isDark ? 0.24 : 0.05)),
            blurRadius: _activeVideoId == id ? 18 : 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Post header (Framed & crisp)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: _igGrad, begin: Alignment.topRight, end: Alignment.bottomLeft),
                    boxShadow: [BoxShadow(color: _igPink.withValues(alpha: 0.26), blurRadius: 8, offset: const Offset(0, 2))],
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.card,
                    ),
                    child: Container(
                      margin: const EdgeInsets.all(1.5),
                      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: _igGrad)),
                      child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 19),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${it['title'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.4, fontWeight: FontWeight.w900, color: c.textPrimary),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: (seasonHit != null ? const Color(0xFF7C3AED) : c.textSecondary).withValues(alpha: c.isDark ? 0.16 : 0.09),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: (seasonHit != null ? const Color(0xFF7C3AED) : c.cardBorder).withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          subHeader,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 9.8,
                            color: seasonHit != null ? const Color(0xFF7C3AED) : c.textSecondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: (free ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: c.isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: (free ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        free ? Icons.check_circle_rounded : Icons.workspace_premium_rounded,
                        size: 12.5,
                        color: free ? const Color(0xFF10B981) : const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 3.5),
                      Text(
                        free ? 'رایگان' : 'VIP',
                        style: TextStyle(
                          fontFamily: 'Shabnam',
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: free ? const Color(0xFF059669) : const Color(0xFFD97706),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Inline In-App Video Player Area
          if (_activeVideoId == id && (free || _hasSub))
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: _InlineMediaVideoPlayer(
                    key: ValueKey('inline_video_$id'),
                    url: _resolveUrl('${it['url'] ?? ''}'),
                    title: '${it['title'] ?? ''}',
                    thumbUrl: thumb,
                    onClose: () => setState(() => _activeVideoId = null),
                  ),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: GestureDetector(
                  onTap: () => _openVideo(it),
                  child: Container(
                    height: 216,
                    color: const Color(0xFF0B1120),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (thumb.isNotEmpty)
                          Image.network(thumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.14),
                                Colors.black.withValues(alpha: 0.34),
                                Colors.black.withValues(alpha: 0.56),
                              ],
                            ),
                          ),
                        ),
                        Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(colors: _igGrad, begin: Alignment.topRight, end: Alignment.bottomLeft),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.65), width: 2),
                              boxShadow: [
                                BoxShadow(color: _igPink.withValues(alpha: 0.4), blurRadius: 18, offset: const Offset(0, 5)),
                                BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 10),
                              ],
                            ),
                            child: Icon(
                              (!free && !_hasSub) ? Icons.lock_rounded : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 34,
                            ),
                          ),
                        ),
                        if (!free && !_hasSub)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.68),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.6)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock_rounded, color: Color(0xFFFBBF24), size: 12),
                                  SizedBox(width: 4),
                                  Text('نیازمند اشتراک ویژه', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.6, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                          ),
                        if (duration.isNotEmpty)
                          Positioned(
                            bottom: 10,
                            left: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.schedule_rounded, color: Colors.white70, size: 11.5),
                                  const SizedBox(width: 4),
                                  Text(
                                    duration,
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 10.2, fontWeight: FontWeight.w700),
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
            ),

          // Action Bar (Framed icon pills)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                _actionChip(
                  c,
                  icon: liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  label: liked ? 'پسندیدید' : 'پسندیدن',
                  active: liked,
                  activeColor: const Color(0xFFEF4444),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => liked ? _liked.remove(id) : _liked.add(id));
                  },
                ),
                const SizedBox(width: 8),
                _actionChip(
                  c,
                  icon: Icons.share_outlined,
                  label: 'اشتراک',
                  active: false,
                  activeColor: _igPink,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: _resolveUrl('${it['url'] ?? ''}')));
                    karaToast(context, 'لینک ویدیو کپی شد.');
                  },
                ),
                const Spacer(),
                _actionChip(
                  c,
                  icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  label: saved ? 'ذخیره شد' : 'ذخیره',
                  active: saved,
                  activeColor: _igPink,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => saved ? _saved.remove(id) : _saved.add(id));
                  },
                ),
              ],
            ),
          ),

          // Framed Caption
          if (caption.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: c.cardBorder),
              ),
              child: Text(
                caption,
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, height: 1.6, color: c.textPrimary),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actionChip(
    KaraColors c, {
    required IconData icon,
    required String label,
    required bool active,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? activeColor.withValues(alpha: c.isDark ? 0.18 : 0.10) : c.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: active ? activeColor.withValues(alpha: 0.45) : c.cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: active ? activeColor : c.textSecondary),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Shabnam',
                fontSize: 10.2,
                fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                color: active ? activeColor : c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineMediaVideoPlayer extends StatefulWidget {
  final String url;
  final String title;
  final String thumbUrl;
  final VoidCallback? onClose;

  const _InlineMediaVideoPlayer({
    super.key,
    required this.url,
    required this.title,
    this.thumbUrl = '',
    this.onClose,
  });

  @override
  State<_InlineMediaVideoPlayer> createState() => _InlineMediaVideoPlayerState();
}

class _InlineMediaVideoPlayerState extends State<_InlineMediaVideoPlayer> {
  VideoPlayerController? _ctrl;
  bool _ready = false;
  bool _error = false;
  bool _showControls = true;
  bool _muted = false;
  bool _usedFallback = false;
  double _speed = 1.0;
  double? _scrubMs;
  Duration _lastPos = Duration.zero;
  Timer? _hideTimer;
  String? _skipBadge;
  Timer? _skipTimer;

  static const _speeds = <double>[1.0, 1.25, 1.5, 2.0];

  String _streamUrl(String raw) {
    final m = RegExp(r'^(https?://[^/]+)?/static/uploads/virtual/([a-zA-Z0-9._-]+\.(mp4|mov|m4v|webm))$', caseSensitive: false).firstMatch(raw.trim());
    if (m == null) return raw;
    final origin = m.group(1) ?? '';
    final fname = m.group(2)!;
    return '$origin/api/media/stream/$fname';
  }

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  void _scheduleAutoHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 3200), () {
      final ctrl = _ctrl;
      if (!mounted || ctrl == null || _scrubMs != null) return;
      if (ctrl.value.isPlaying && !ctrl.value.isBuffering && _showControls) {
        setState(() => _showControls = false);
      }
    });
  }

  void _revealControls({bool autoHide = true}) {
    if (!_showControls && mounted) {
      setState(() => _showControls = true);
    }
    if (autoHide) _scheduleAutoHide();
  }

  void _showSkip(String label) {
    _skipTimer?.cancel();
    setState(() => _skipBadge = label);
    _skipTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _skipBadge = null);
    });
  }

  Future<void> _seekBy(int deltaSeconds) async {
    final ctrl = _ctrl;
    if (ctrl == null || !_ready) return;
    final cur = ctrl.value.position;
    final dur = ctrl.value.duration;
    var next = cur + Duration(seconds: deltaSeconds);
    if (next < Duration.zero) next = Duration.zero;
    if (dur > Duration.zero && next > dur) next = dur;
    await ctrl.seekTo(next);
    _showSkip(deltaSeconds > 0 ? '+${deltaSeconds}s' : '${deltaSeconds}s');
    _scheduleAutoHide();
  }

  Future<void> _cycleSpeed() async {
    final ctrl = _ctrl;
    if (ctrl == null || !_ready) return;
    final idx = _speeds.indexOf(_speed);
    final next = _speeds[(idx + 1) % _speeds.length];
    _speed = next;
    await ctrl.setPlaybackSpeed(next);
    if (mounted) setState(() {});
    _scheduleAutoHide();
  }

  Future<void> _initPlayer({bool fallback = false}) async {
    _hideTimer?.cancel();
    if (_ctrl != null && _ctrl!.value.isInitialized) {
      _lastPos = _ctrl!.value.position;
    }
    setState(() {
      _ready = false;
      _error = false;
      _showControls = true;
    });
    final targetStr = fallback ? widget.url : _streamUrl(widget.url);
    final uri = Uri.tryParse(targetStr);
    if (uri == null) {
      if (mounted) setState(() => _error = true);
      return;
    }
    try {
      final old = _ctrl;
      final ctrl = VideoPlayerController.networkUrl(
        uri,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false),
      );
      _ctrl = ctrl;
      await old?.dispose();
      await ctrl.initialize();
      if (_lastPos > Duration.zero && (ctrl.value.duration == Duration.zero || _lastPos < ctrl.value.duration)) {
        await ctrl.seekTo(_lastPos);
      }
      if (_muted) await ctrl.setVolume(0);
      if (_speed != 1.0) await ctrl.setPlaybackSpeed(_speed);
      ctrl.addListener(_syncWakelock);
      await ctrl.play();
      _syncWakelock();
      if (mounted) {
        setState(() => _ready = true);
        _scheduleAutoHide();
      }
    } catch (_) {
      if (!fallback && !_usedFallback && targetStr != widget.url) {
        _usedFallback = true;
        await _initPlayer(fallback: true);
        return;
      }
      if (mounted) setState(() => _error = true);
    }
  }

  bool _wakelockOn = false;

  void _syncWakelock() {
    final playing = _ctrl?.value.isPlaying == true && _ctrl?.value.isCompleted != true;
    if (playing == _wakelockOn) return;
    _wakelockOn = playing;
    if (playing) {
      WakelockPlus.enable().catchError((_) {});
    } else {
      WakelockPlus.disable().catchError((_) {});
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _skipTimer?.cancel();
    karaFullscreenVideo.value = false;
    _ctrl?.removeListener(_syncWakelock);
    _ctrl?.dispose();
    if (_wakelockOn) {
      _wakelockOn = false;
      WakelockPlus.disable().catchError((_) {});
    }
    if (!kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    }
    super.dispose();
  }

  String _fmt(Duration d) {
    final total = d.inSeconds.clamp(0, 86400 * 9);
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  double _bufferedFraction(VideoPlayerValue val, double durMs) {
    if (durMs <= 0 || val.buffered.isEmpty) return 0;
    final maxEnd = val.buffered.fold<int>(0, (prev, r) => r.end.inMilliseconds > prev ? r.end.inMilliseconds : prev);
    return (maxEnd / durMs).clamp(0.0, 1.0);
  }

  void _openFullscreen() {
    final ctrl = _ctrl;
    if (ctrl == null || !_ready) return;
    _hideTimer?.cancel();
    if (!kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
    WakelockPlus.enable().catchError((_) {});
    _wakelockOn = true;

    double? fsScrub;
    bool showFsControls = true;
    bool isLandscape = true;
    bool fillScreen = false;
    karaFullscreenVideo.value = true;
    showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      barrierLabel: 'video_fullscreen',
      barrierColor: Colors.black,
      pageBuilder: (ctx, _, __) => Scaffold(
        backgroundColor: Colors.black,
        body: ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: ctrl,
          builder: (ctx, val, _) {
            final durMs = (val.duration.inMilliseconds > 0 ? val.duration.inMilliseconds : 1).toDouble();
            final posMs = (fsScrub ?? val.position.inMilliseconds.toDouble()).clamp(0.0, durMs);
            final bufFrac = _bufferedFraction(val, durMs);
            return StatefulBuilder(
              builder: (ctx, setFs) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setFs(() => showFsControls = !showFsControls),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: FittedBox(
                        fit: fillScreen ? BoxFit.cover : BoxFit.contain,
                        clipBehavior: Clip.hardEdge,
                        child: SizedBox(
                          width: (val.size.width > 0 ? val.size.width : 1280),
                          height: (val.size.height > 0 ? val.size.height : 720),
                          child: RepaintBoundary(child: VideoPlayer(ctrl)),
                        ),
                      ),
                    ),
                    if (val.isBuffering && !val.isCompleted)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 16)],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.3, color: Color(0xFFE1306C))),
                              SizedBox(width: 10),
                              Text('در حال بارگذاری ادامه ویدیو...', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.4, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                      ),
                    if (showFsControls)
                      Positioned(
                        top: 12,
                        right: 16,
                        left: 16,
                        child: SafeArea(
                          bottom: false,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.8, fontWeight: FontWeight.w900),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (!kIsWeb)
                                  GestureDetector(
                                    onTap: () {
                                      setFs(() => isLandscape = !isLandscape);
                                      SystemChrome.setPreferredOrientations(
                                        isLandscape
                                            ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
                                            : [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown],
                                      );
                                    },
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      margin: const EdgeInsets.only(left: 6),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white.withValues(alpha: 0.14),
                                        border: Border.all(color: Colors.white24),
                                      ),
                                      child: const Icon(Icons.screen_rotation_rounded, color: Colors.white, size: 17),
                                    ),
                                  ),
                                GestureDetector(
                                  onTap: () => setFs(() => fillScreen = !fillScreen),
                                  child: Container(
                                    height: 32,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    margin: const EdgeInsets.only(left: 6),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(99),
                                      color: fillScreen
                                          ? const Color(0xFF10B981).withValues(alpha: 0.28)
                                          : Colors.white.withValues(alpha: 0.14),
                                      border: Border.all(
                                        color: fillScreen ? const Color(0xFF10B981) : Colors.white24,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          fillScreen ? Icons.fit_screen_rounded : Icons.aspect_ratio_rounded,
                                          color: Colors.white,
                                          size: 15,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          fillScreen ? 'پرشده' : 'کامل',
                                          style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () => Navigator.pop(ctx),
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(alpha: 0.14),
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    child: const Icon(Icons.fullscreen_exit_rounded, color: Colors.white, size: 20),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (showFsControls)
                      Positioned(
                        bottom: 14,
                        left: 16,
                        right: 16,
                        child: SafeArea(
                          top: false,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Stack(
                                  alignment: Alignment.centerLeft,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(99),
                                        child: LinearProgressIndicator(
                                          value: bufFrac,
                                          minHeight: 3.5,
                                          backgroundColor: Colors.white12,
                                          valueColor: const AlwaysStoppedAnimation<Color>(Colors.white38),
                                        ),
                                      ),
                                    ),
                                    SliderTheme(
                                      data: SliderTheme.of(ctx).copyWith(
                                        trackHeight: 3.5,
                                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
                                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                                        activeTrackColor: const Color(0xFFE1306C),
                                        inactiveTrackColor: Colors.transparent,
                                      ),
                                      child: Slider(
                                        value: posMs,
                                        max: durMs,
                                        activeColor: const Color(0xFFE1306C),
                                        inactiveColor: Colors.transparent,
                                        onChanged: (v) => setFs(() => fsScrub = v),
                                        onChangeEnd: (v) {
                                          fsScrub = null;
                                          ctrl.seekTo(Duration(milliseconds: v.round()));
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () => val.isPlaying ? ctrl.pause() : ctrl.play(),
                                      child: Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE1306C),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Icon(val.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 22),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () => _seekBy(-10),
                                      child: const Icon(Icons.replay_10_rounded, color: Colors.white, size: 21),
                                    ),
                                    const SizedBox(width: 6),
                                    GestureDetector(
                                      onTap: () => _seekBy(10),
                                      child: const Icon(Icons.forward_10_rounded, color: Colors.white, size: 21),
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${_fmt(Duration(milliseconds: posMs.round()))} / ${_fmt(val.duration)}',
                                        textDirection: TextDirection.ltr,
                                        style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 10.2, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: _cycleSpeed,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                        decoration: BoxDecoration(
                                          color: _speed == 1.0 ? Colors.white12 : const Color(0xFFE1306C),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: Colors.white24),
                                        ),
                                        child: Text(
                                          '${_speed == _speed.roundToDouble() ? _speed.toInt() : _speed}x',
                                          textDirection: TextDirection.ltr,
                                          style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 9.8, fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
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
    ).then((_) {
      karaFullscreenVideo.value = false;
      if (!kIsWeb) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      }
      _syncWakelock();
      if (mounted) _scheduleAutoHide();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl;
    final ratio = (ctrl != null && _ready && ctrl.value.aspectRatio > 0)
        ? ctrl.value.aspectRatio.clamp(0.56, 2.2)
        : 16 / 9;

    return Container(
      color: const Color(0xFF090D16),
      child: AspectRatio(
        aspectRatio: ratio,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (!_ready) return;
            if (_showControls) {
              _hideTimer?.cancel();
              setState(() => _showControls = false);
            } else {
              _revealControls();
            }
          },
          onDoubleTapDown: (d) {
            if (!_ready) return;
            final w = context.size?.width ?? 360;
            if (d.localPosition.dx < w / 2) {
              _seekBy(-10);
            } else {
              _seekBy(10);
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Ambient blurred backdrop (eliminates harsh pure-black pillarbox bars!)
              if (widget.thumbUrl.isNotEmpty)
                Positioned.fill(
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Opacity(
                      opacity: 0.42,
                      child: Image.network(widget.thumbUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                    ),
                  ),
                )
              else
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF090D16)],
                      ),
                    ),
                  ),
                ),

              // Isolated VideoPlayer surface — never rebuilt by position ticks!
              if (_ready && ctrl != null)
                RepaintBoundary(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: ctrl.value.aspectRatio > 0 ? ctrl.value.aspectRatio : 16 / 9,
                      child: VideoPlayer(ctrl),
                    ),
                  ),
                )
              else if (widget.thumbUrl.isNotEmpty)
                Image.network(widget.thumbUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),

              if (!_ready && !_error)
                Container(
                  color: Colors.black.withValues(alpha: 0.38),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 16)],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFFE1306C))),
                          SizedBox(width: 11),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('در حال آماده‌سازی پخش', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.6, fontWeight: FontWeight.w900)),
                              SizedBox(height: 1),
                              Text('کیفیت اصلی بدون افت', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 9.8, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              if (_error)
                Container(
                  color: const Color(0xFF0B1120).withValues(alpha: 0.92),
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131C31),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.wifi_off_rounded, color: Color(0xFFF87171), size: 22),
                          ),
                          const SizedBox(height: 8),
                          const Text('ارتباط پخش ویدیو قطع شد', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 3),
                          const Text('با تلاش مجدد از ادامه ویدیو پخش می‌شود', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 10.2)),
                          const SizedBox(height: 11),
                          FilledButton.icon(
                            onPressed: () => _initPlayer(fallback: _usedFallback),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFE1306C),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                            ),
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('ادامه پخش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Double-tap seek feedback badge
              if (_skipBadge != null)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _skipBadge!.startsWith('+') ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _skipBadge!,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ),

              // ValueListenableBuilder isolates ALL high-frequency updates from VideoPlayer surface
              if (_ready && ctrl != null)
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: ctrl,
                  builder: (context, val, _) {
                    final durMs = (val.duration.inMilliseconds > 0 ? val.duration.inMilliseconds : 1).toDouble();
                    final posMs = (_scrubMs ?? val.position.inMilliseconds.toDouble()).clamp(0.0, durMs);
                    final bufFrac = _bufferedFraction(val, durMs);
                    final showOverlay = _showControls || !val.isPlaying || val.isCompleted;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // Smart buffering indicator (framed pill card)
                        if (val.isBuffering && !val.isCompleted)
                          IgnorePointer(
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.78),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 12)],
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFFE1306C))),
                                    SizedBox(width: 8),
                                    Text('در حال بارگذاری...', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10.8, fontWeight: FontWeight.w800)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        // Auto-hiding cinema controls overlay
                        IgnorePointer(
                          ignoring: !showOverlay,
                          child: AnimatedOpacity(
                            opacity: showOverlay ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 200),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.black.withValues(alpha: 0.45),
                                        Colors.black.withValues(alpha: 0.14),
                                        Colors.black.withValues(alpha: 0.58),
                                      ],
                                    ),
                                  ),
                                ),
                                // Top bar: framed title pill + HD badge + close
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  left: 8,
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.62),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 6,
                                                height: 6,
                                                decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle),
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  widget.title,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10.6, fontWeight: FontWeight.w800),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      if (widget.onClose != null)
                                        GestureDetector(
                                          onTap: widget.onClose,
                                          child: Container(
                                            width: 30,
                                            height: 30,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Colors.black.withValues(alpha: 0.68),
                                              border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                                            ),
                                            child: const Icon(Icons.close_rounded, color: Colors.white, size: 17),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                // Center controls (-10s | Play/Pause | +10s)
                                if (!(val.isBuffering && !val.isCompleted))
                                  Center(
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        GestureDetector(
                                          onTap: () => _seekBy(-10),
                                          child: Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Colors.black.withValues(alpha: 0.56),
                                              border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                                            ),
                                            child: const Icon(Icons.replay_10_rounded, color: Colors.white, size: 22),
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        GestureDetector(
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            if (val.isPlaying) {
                                              ctrl.pause();
                                              _hideTimer?.cancel();
                                            } else {
                                              ctrl.play();
                                              _scheduleAutoHide();
                                            }
                                          },
                                          child: Container(
                                            width: 56,
                                            height: 56,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: const LinearGradient(colors: [Color(0xFF833AB4), Color(0xFFE1306C)]),
                                              border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.6),
                                              boxShadow: [BoxShadow(color: const Color(0xFFE1306C).withValues(alpha: 0.42), blurRadius: 16)],
                                            ),
                                            child: Icon(
                                              val.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                              color: Colors.white,
                                              size: 32,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        GestureDetector(
                                          onTap: () => _seekBy(10),
                                          child: Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Colors.black.withValues(alpha: 0.56),
                                              border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                                            ),
                                            child: const Icon(Icons.forward_10_rounded, color: Colors.white, size: 22),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                // Bottom 2-Row Cinema Controls Bar (uncluttered on narrow phones!)
                                Positioned(
                                  left: 8,
                                  right: 8,
                                  bottom: 8,
                                  child: Container(
                                    padding: const EdgeInsets.fromLTRB(9, 2, 9, 6),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.78),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          height: 22,
                                          child: Stack(
                                            alignment: Alignment.centerLeft,
                                            children: [
                                              Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                                child: ClipRRect(
                                                  borderRadius: BorderRadius.circular(99),
                                                  child: LinearProgressIndicator(
                                                    value: bufFrac,
                                                    minHeight: 3,
                                                    backgroundColor: Colors.white12,
                                                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white38),
                                                  ),
                                                ),
                                              ),
                                              SliderTheme(
                                                data: SliderTheme.of(context).copyWith(
                                                  trackHeight: 3,
                                                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.8),
                                                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
                                                  activeTrackColor: const Color(0xFFE1306C),
                                                  inactiveTrackColor: Colors.transparent,
                                                ),
                                                child: Slider(
                                                  value: posMs,
                                                  max: durMs,
                                                  activeColor: const Color(0xFFE1306C),
                                                  inactiveColor: Colors.transparent,
                                                  onChangeStart: (_) => _hideTimer?.cancel(),
                                                  onChanged: (v) => setState(() => _scrubMs = v),
                                                  onChangeEnd: (v) {
                                                    _scrubMs = null;
                                                    ctrl.seekTo(Duration(milliseconds: v.round()));
                                                    _scheduleAutoHide();
                                                  },
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Row(
                                          children: [
                                            GestureDetector(
                                              onTap: () {
                                                _muted = !_muted;
                                                ctrl.setVolume(_muted ? 0 : 1);
                                                setState(() {});
                                                _scheduleAutoHide();
                                              },
                                              child: Container(
                                                width: 26,
                                                height: 26,
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Icon(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white, size: 16),
                                              ),
                                            ),
                                            const SizedBox(width: 7),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(alpha: 0.10),
                                                borderRadius: BorderRadius.circular(7),
                                              ),
                                              child: Text(
                                                '${_fmt(Duration(milliseconds: posMs.round()))} / ${_fmt(val.duration)}',
                                                textDirection: TextDirection.ltr,
                                                style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 9.4, fontWeight: FontWeight.w600),
                                              ),
                                            ),
                                            const Spacer(),
                                            GestureDetector(
                                              onTap: _cycleSpeed,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: _speed == 1.0 ? Colors.white12 : const Color(0xFFE1306C),
                                                  borderRadius: BorderRadius.circular(7),
                                                  border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                                                ),
                                                child: Text(
                                                  '${_speed == _speed.roundToDouble() ? _speed.toInt() : _speed}x',
                                                  textDirection: TextDirection.ltr,
                                                  style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w800),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            GestureDetector(
                                              onTap: _openFullscreen,
                                              child: Container(
                                                width: 26,
                                                height: 26,
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: const Icon(Icons.fullscreen_rounded, color: Colors.white, size: 18),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MediaCardDashFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final clipped = digits.length > 16 ? digits.substring(0, 16) : digits;
    final buf = StringBuffer();
    for (var i = 0; i < clipped.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write('-');
      buf.write(clipped[i]);
    }
    final s = buf.toString();
    return TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));
  }
}

class _VipMediaBanner extends StatefulWidget {
  final bool active;
  final bool pauseFx;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final int daysLeft;
  final int expiresAt;
  final VoidCallback? onTap;

  const _VipMediaBanner({
    required this.active,
    this.pauseFx = false,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.daysLeft,
    this.expiresAt = 0,
    this.onTap,
  });

  @override
  State<_VipMediaBanner> createState() => _VipMediaBannerState();
}

class _VipMediaBannerState extends State<_VipMediaBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
    if (!widget.pauseFx) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant _VipMediaBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pauseFx != oldWidget.pauseFx) {
      if (widget.pauseFx) {
        _ctrl.stop();
      } else {
        _ctrl.repeat();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isUrgent = widget.active && widget.expiresAt > 0 && widget.daysLeft <= 1;
    final isWarn = widget.active && widget.expiresAt > 0 && widget.daysLeft > 1 && widget.daysLeft <= 7;
    final gradColors = widget.active
        ? (isUrgent
            ? const [Color(0xFFB91C1C), Color(0xFFEF4444), Color(0xFFF97316)]
            : (isWarn
                ? const [Color(0xFFB45309), Color(0xFFF59E0B), Color(0xFFFB923C)]
                : const [Color(0xFF047857), Color(0xFF059669), Color(0xFF10B981)]))
        : const [Color(0xFF6D28D9), Color(0xFFDB2777), Color(0xFFF97316)];
    final accentShadow = gradColors.last;
    final btnTextColor = widget.active
        ? (isUrgent ? const Color(0xFF991B1B) : (isWarn ? const Color(0xFF92400E) : const Color(0xFF065F46)))
        : const Color(0xFF7E22CE);

    return RepaintBoundary(
      child: AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value;
        final pulse = 0.5 + 0.5 * (t < 0.5 ? t * 2 : (1 - t) * 2);
        return Container(
          margin: const EdgeInsets.fromLTRB(14, 4, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              colors: gradColors,
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1.25),
            boxShadow: [
              BoxShadow(
                color: accentShadow.withValues(alpha: 0.28 + 0.16 * pulse),
                blurRadius: 18 + 8 * pulse,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(23),
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: FractionallySizedBox(
                      alignment: Alignment(2.6 * t - 1.3, 0),
                      widthFactor: 0.36,
                      child: Transform.rotate(
                        angle: -0.35,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0),
                                Colors.white.withValues(alpha: 0.16),
                                Colors.white.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.38)),
                              boxShadow: [
                                BoxShadow(color: Colors.white.withValues(alpha: 0.18 * pulse), blurRadius: 10),
                              ],
                            ),
                            child: Icon(
                              widget.active ? Icons.verified_rounded : Icons.workspace_premium_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(bottom: 4),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        widget.active ? Icons.check_circle_rounded : Icons.auto_awesome_rounded,
                                        color: const Color(0xFFFDE047),
                                        size: 11.5,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        widget.active ? 'اشتراک فعال' : 'دسترسی ویژه VIP',
                                        style: const TextStyle(
                                          fontFamily: 'Shabnam',
                                          color: Colors.white,
                                          fontSize: 9.2,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  widget.title,
                                  style: const TextStyle(
                                    fontFamily: 'Shabnam',
                                    color: Colors.white,
                                    fontSize: 13.8,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.subtitle,
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 10.6,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (widget.active && widget.expiresAt > 0) ...[
                        const SizedBox(height: 11),
                        Builder(builder: (_) {
                          final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
                          final remSec = (widget.expiresAt - nowSec).clamp(0, 365 * 86400);
                          final remDays = remSec / 86400.0;
                          final totalScale = remDays > 180
                              ? 365.0
                              : (remDays > 90
                                  ? 180.0
                                  : (remDays > 60 ? 90.0 : (remDays > 30 ? 60.0 : 30.0)));
                          final ratio = (remDays / totalScale).clamp(0.03, 1.0);
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 7,
                              backgroundColor: Colors.white.withValues(alpha: 0.24),
                              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          );
                        }),
                      ],
                      if (widget.buttonLabel.isNotEmpty && widget.onTap != null) ...[
                        const SizedBox(height: 12),
                        Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          elevation: 0,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              widget.onTap!();
                            },
                            child: Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.white, width: 1),
                                boxShadow: [
                                  BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 10, offset: const Offset(0, 4)),
                                ],
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    widget.active ? Icons.autorenew_rounded : Icons.rocket_launch_rounded,
                                    color: btnTextColor,
                                    size: 17.5,
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    widget.buttonLabel,
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      color: btnTextColor,
                                      fontSize: 12.2,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    color: btnTextColor.withValues(alpha: 0.8),
                                    size: 12.5,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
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
}
