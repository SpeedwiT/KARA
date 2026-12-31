import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_dest_card_box.dart';
import '../../widgets/kara_duotone_tile.dart';
import '../../widgets/kara_kit.dart';
import '../../widgets/kara_saved_card_picker.dart';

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
  List<String> _methods = [];
  List<Map<String, dynamic>> _cards = [];
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _remoteCats = [];
  List<Map<String, dynamic>> _myOrders = [];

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
    return context.read<AppProvider>().resolveMediaUrl(raw);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = context.read<AppProvider>().api;
    try {
      final res = await api.get('/api/virtual/products');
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
      List<Map<String, dynamic>> myOrders = _myOrders;
      try {
        final mo = await api.get('/api/virtual/my-orders');
        myOrders = ((mo['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}
      List<Map<String, dynamic>> remoteCats = _remoteCats;
      try {
        final cr = await api.get('/api/virtual/categories');
        remoteCats = ((cr['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}
      if (!mounted) return;
      final raw = (res['items'] as List?) ?? const [];
      setState(() {
        _items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _remoteCats = remoteCats;
        _walletBalance = bal;
        _methods = methods;
        _cards = cards;
        _myOrders = myOrders;
      });
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در دریافت محصولات مجازی', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  IconData _remoteIcon(String key) {
    switch (key) {
      case 'auto_awesome': return Icons.auto_awesome_rounded;
      case 'send': return Icons.send_rounded;
      case 'sports_esports': return Icons.sports_esports_rounded;
      case 'laptop_mac': return Icons.laptop_mac_rounded;
      case 'card_giftcard': return Icons.card_giftcard_rounded;
      case 'smart_toy': return Icons.smart_toy_rounded;
      case 'diamond': return Icons.diamond_rounded;
      case 'bolt': return Icons.bolt_rounded;
      case 'shield': return Icons.shield_rounded;
      case 'music_note': return Icons.music_note_rounded;
      case 'movie': return Icons.movie_rounded;
      case 'school': return Icons.school_rounded;
      case 'palette': return Icons.palette_rounded;
      case 'cloud': return Icons.cloud_rounded;
      case 'code': return Icons.code_rounded;
      case 'verified': return Icons.verified_rounded;
      case 'widgets': return Icons.widgets_rounded;
      default: return Icons.view_in_ar_rounded;
    }
  }

  Color _remoteColor(String hex) {
    final h = hex.replaceAll('#', '').trim();
    if (h.length == 6) {
      final v = int.tryParse('FF$h', radix: 16);
      if (v != null) return Color(v);
    }
    return const Color(0xFF6366F1);
  }

  List<({String key, String label, IconData icon, List<Color> grad, String imageUrl})> _displayCategories() {
    final out = <({String key, String label, IconData icon, List<Color> grad, String imageUrl})>[];
    final seen = <String>{};
    for (final rc in _remoteCats) {
      if ((int.tryParse('${rc['parent_id'] ?? 0}') ?? 0) != 0) continue;
      final k = '${rc['key'] ?? ''}'.trim();
      if (k.isEmpty || seen.contains(k)) continue;
      seen.add(k);
      final col = _remoteColor('${rc['color'] ?? '#6366F1'}');
      out.add((
        key: k,
        label: '${rc['title'] ?? k}',
        icon: _remoteIcon('${rc['icon'] ?? 'view_in_ar'}'),
        grad: [col, Color.lerp(col, const Color(0xFF0F172A), 0.25) ?? col],
        imageUrl: '${rc['image_url'] ?? ''}'.trim(),
      ));
    }
    for (final d in kVirtualCategories) {
      if (d.key == 'all' || seen.contains(d.key)) continue;
      seen.add(d.key);
      out.add((key: d.key, label: d.label, icon: d.icon, grad: d.grad, imageUrl: ''));
    }
    return out;
  }

  ({String key, String label, IconData icon, List<Color> grad}) _catMeta(String key) {
    for (final rc in _remoteCats) {
      if ('${rc['key'] ?? ''}'.trim() == key) {
        final col = _remoteColor('${rc['color'] ?? '#6366F1'}');
        return (
          key: key,
          label: '${rc['title'] ?? key}',
          icon: _remoteIcon('${rc['icon'] ?? 'view_in_ar'}'),
          grad: [col, Color.lerp(col, const Color(0xFF0F172A), 0.25) ?? col],
        );
      }
    }
    return kVirtualCategories.firstWhere((c) => c.key == key, orElse: () => kVirtualCategories.last);
  }

  Future<void> _openBuySheet(Map<String, dynamic> p) async {
    final accCtrl = TextEditingController();
    final meta = _catMeta('${p['category'] ?? 'other'}');
    final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
    final oldPrice = int.tryParse('${p['old_price'] ?? 0}') ?? 0;
    final discountPct = (oldPrice > price && oldPrice > 0)
        ? (((oldPrice - price) * 100) / oldPrice).round()
        : 0;
    final feats = (p['features'] is List) ? (p['features'] as List).map((e) => '$e').where((e) => e.trim().isNotEmpty).toList() : <String>[];
    final img = _resolveUrl('${p['image_url'] ?? ''}');
    final badge = '${p['badge'] ?? ''}'.trim();
    final delivery = '${p['delivery_time'] ?? 'تحویل آنی'}'.trim();
    final custLabel = '${p['customer_field_label'] ?? ''}'.trim();
    final custReq = p['customer_field_required'] == true;
    final List<({String label, bool required, TextEditingController ctrl})> extraCustFields = [];
    final rawCf = p['customer_fields'];
    if (rawCf is List && rawCf.isNotEmpty) {
      for (final item in rawCf) {
        if (item is Map) {
          final lbl = '${item['label'] ?? ''}'.trim();
          if (lbl.isNotEmpty) {
            extraCustFields.add((label: lbl, required: item['required'] == true, ctrl: TextEditingController()));
          }
        }
      }
    }
    // First field uses existing `accCtrl` so all existing UI/focus/paste stays untouched
    final additionalFields = extraCustFields.length > 1 ? extraCustFields.sublist(1) : <({String label, bool required, TextEditingController ctrl})>[];
    String buildCombinedAccountInfo() {
      if (extraCustFields.isEmpty) return accCtrl.text.trim();
      if (extraCustFields.length == 1) return accCtrl.text.trim();
      final parts = <String>[];
      final v0 = accCtrl.text.trim();
      if (v0.isNotEmpty) parts.add('${extraCustFields.first.label}: $v0');
      for (final ef in additionalFields) {
        final v = ef.ctrl.text.trim();
        if (v.isNotEmpty) parts.add('${ef.label}: $v');
      }
      return parts.join(' | ');
    }

    bool useWallet = _walletBalance > 0;
    bool buying = false;
    final payerCardCtrl = TextEditingController();
    Uint8List? receiptBytes;
    String receiptUrl = '';
    bool uploadingReceipt = false;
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
          final lineCol = isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0);
          final isFree = price <= 0;
          final deduct = (useWallet && !isFree) ? (_walletBalance < price ? _walletBalance : price) : 0;
          final payable = isFree ? 0 : (price - deduct).clamp(0, price);
          final needGateway = !isFree && (!useWallet || payable > 0);
          final selMeta = gwMeta(selGateway);
          final card = _cards.isNotEmpty ? _cards.first : null;

          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.92),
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

                  // 1. Luxury Product Hero Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: meta.grad, begin: Alignment.topRight, end: Alignment.bottomLeft),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [BoxShadow(color: meta.grad.first.withValues(alpha: 0.36), blurRadius: 18, offset: const Offset(0, 8))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 74,
                                  height: 74,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(15),
                                    child: img.isNotEmpty
                                        ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(meta.icon, color: Colors.white, size: 32))
                                        : Icon(meta.icon, color: Colors.white, size: 32),
                                  ),
                                ),
                                if (discountPct > 0)
                                  Positioned(
                                    top: -6,
                                    right: -6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(8)),
                                      child: Text('${faFormatInt(discountPct)}٪', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w900)),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 5,
                                    runSpacing: 4,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(6)),
                                        child: Text(meta.label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w800)),
                                      ),
                                      if (badge.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.26), borderRadius: BorderRadius.circular(6)),
                                          child: Text(badge, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w800)),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text('${p['title'] ?? ''}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.2, fontWeight: FontWeight.w900)),
                                  if ('${p['subtitle'] ?? ''}'.trim().isNotEmpty)
                                    Text('${p['subtitle']}', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.85), fontSize: 10.6)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.bolt_rounded, color: Color(0xFF6EE7B7), size: 15),
                              const SizedBox(width: 4),
                              Text(delivery, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10.6, fontWeight: FontWeight.w800)),
                              const Spacer(),
                              if (oldPrice > price) ...[
                                Text(faFormatInt(oldPrice), style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.65), fontSize: 10.5, decoration: TextDecoration.lineThrough)),
                                const SizedBox(width: 6),
                              ],
                              Text('${faFormatInt(price)} تومان', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.8, fontWeight: FontWeight.w900)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2. Luxury Animated Description & Features Card
                  if ('${p['desc'] ?? ''}'.trim().isNotEmpty || feats.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            meta.grad.first.withValues(alpha: 0.10),
                            cardBg,
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: meta.grad.first.withValues(alpha: 0.28), width: 1.15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: meta.grad, begin: Alignment.topRight, end: Alignment.bottomLeft),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 16.5),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  'توضیحات و ویژگی‌های کلیدی',
                                  style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.6, fontWeight: FontWeight.w900),
                                ),
                              ),
                              if (feats.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.45)),
                                  ),
                                  child: Text(
                                    '${faFormatInt(feats.length)} ویژگی',
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                                      fontSize: 9.6,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if ('${p['desc'] ?? ''}'.trim().isNotEmpty) ...[
                            const SizedBox(height: 11),
                            Container(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                              decoration: BoxDecoration(
                                color: innerBg,
                                borderRadius: BorderRadius.circular(13),
                                border: Border(
                                  right: BorderSide(color: meta.grad.last, width: 3),
                                ),
                              ),
                              child: Text(
                                '${p['desc']}',
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  color: isDark ? Colors.white.withValues(alpha: 0.90) : const Color(0xFF334155),
                                  fontSize: 11.6,
                                  height: 1.7,
                                ),
                              ),
                            ),
                          ],
                          if (feats.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            for (var fi = 0; fi < feats.length; fi++)
                              TweenAnimationBuilder<double>(
                                duration: Duration(milliseconds: 280 + fi * 65),
                                curve: Curves.easeOutCubic,
                                tween: Tween(begin: 0.0, end: 1.0),
                                builder: (_, v, child) => Opacity(
                                  opacity: v,
                                  child: Transform.translate(
                                    offset: Offset((1 - v) * 14, 0),
                                    child: child,
                                  ),
                                ),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 7),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF0B1120).withValues(alpha: 0.72) : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
                                    ),
                                    boxShadow: isDark
                                        ? const []
                                        : [
                                            BoxShadow(
                                              color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                                              blurRadius: 6,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.2 : 0.14),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.check_rounded,
                                          color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                                          size: 14.5,
                                        ),
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Text(
                                          feats[fi],
                                          style: TextStyle(
                                            fontFamily: 'Shabnam',
                                            color: ink,
                                            fontSize: 11.4,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],

                  // 3. Smart Context-Aware Customer Info Card (hidden when admin selects «بدون نیاز به دریافت اطلاعات»)
                  if (custLabel.trim().isNotEmpty || custReq) ...[
                  const SizedBox(height: 12),
                  Builder(builder: (_) {
                    final lower = custLabel.toLowerCase();
                    final IconData fieldIcon;
                    final String smartHint;
                    final Color accent;
                    final bool isLtr;
                    if (lower.contains('ایمیل') || lower.contains('email')) {
                      fieldIcon = Icons.alternate_email_rounded;
                      smartHint = 'example@gmail.com';
                      accent = const Color(0xFF8B5CF6);
                      isLtr = true;
                    } else if (lower.contains('تلگرام') || lower.contains('telegram') || lower.contains('username')) {
                      fieldIcon = Icons.send_rounded;
                      smartHint = '@username';
                      accent = const Color(0xFF0EA5E9);
                      isLtr = true;
                    } else if (lower.contains('بازی') || lower.contains('player') || lower.contains('id')) {
                      fieldIcon = Icons.sports_esports_rounded;
                      smartHint = '1234567890';
                      accent = const Color(0xFFF97316);
                      isLtr = true;
                    } else if (lower.contains('موبایل') || lower.contains('شماره') || lower.contains('phone')) {
                      fieldIcon = Icons.phone_iphone_rounded;
                      smartHint = '09123456789';
                      accent = const Color(0xFF10B981);
                      isLtr = true;
                    } else if (lower.contains('لینک') || lower.contains('link') || lower.contains('پیج')) {
                      fieldIcon = Icons.link_rounded;
                      smartHint = 'https://...';
                      accent = const Color(0xFFEC4899);
                      isLtr = true;
                    } else {
                      fieldIcon = Icons.assignment_ind_rounded;
                      smartHint = 'اطلاعات مورد نیاز جهت فعال‌سازی را وارد کنید...';
                      accent = const Color(0xFF38BDF8);
                      isLtr = false;
                    }
                    final hasVal = accCtrl.text.trim().isNotEmpty;
                    final borderCol = hasVal
                        ? const Color(0xFF10B981).withValues(alpha: 0.7)
                        : (custReq ? accent.withValues(alpha: 0.55) : lineCol);

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            accent.withValues(alpha: hasVal ? 0.12 : 0.08),
                            cardBg,
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderCol, width: hasVal ? 1.3 : 1.1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(fieldIcon, color: accent, size: 18),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      custLabel.isNotEmpty ? custLabel : 'اطلاعات تحویل سفارش',
                                      style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.4, fontWeight: FontWeight.w900),
                                    ),
                                    Text(
                                      'فعال‌سازی دقیق روی همین مشخصات انجام می‌شود',
                                      style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.5),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: hasVal
                                      ? const Color(0xFF10B981).withValues(alpha: 0.2)
                                      : (custReq ? const Color(0xFFF59E0B).withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.08)),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: hasVal
                                        ? const Color(0xFF34D399).withValues(alpha: 0.6)
                                        : (custReq ? const Color(0xFFFBBF24).withValues(alpha: 0.6) : lineCol),
                                  ),
                                ),
                                child: Text(
                                  hasVal ? 'تکمیل شد ✓' : (custReq ? 'الزامی' : 'اختیاری'),
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    color: hasVal ? const Color(0xFF34D399) : (custReq ? const Color(0xFFFBBF24) : Colors.white60),
                                    fontSize: 9.4,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: innerBg,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: hasVal
                                    ? const Color(0xFF10B981).withValues(alpha: 0.5)
                                    : lineCol,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Directionality(
                                    textDirection: isLtr ? TextDirection.ltr : TextDirection.rtl,
                                    child: TextField(
                                      controller: accCtrl,
                                      textDirection: isLtr ? TextDirection.ltr : TextDirection.rtl,
                                      textAlign: isLtr ? TextAlign.left : TextAlign.right,
                                      cursorColor: accent,
                                      onChanged: (_) => setS(() {}),
                                      style: TextStyle(
                                        fontFamily: isLtr ? 'Poppins' : 'Shabnam',
                                        color: ink,
                                        fontSize: 12.6,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: smartHint,
                                        hintStyle: TextStyle(
                                          fontFamily: isLtr ? 'Poppins' : 'Shabnam',
                                          color: isDark ? Colors.white.withValues(alpha: 0.36) : const Color(0xFF94A3B8),
                                          fontSize: 11.6,
                                        ),
                                        filled: true,
                                        fillColor: Colors.transparent,
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        disabledBorder: InputBorder.none,
                                        errorBorder: InputBorder.none,
                                        focusedErrorBorder: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(left: 2),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(9),
                                    onTap: () async {
                                      HapticFeedback.selectionClick();
                                      try {
                                        final data = await Clipboard.getData(Clipboard.kTextPlain);
                                        final txt = data?.text?.trim() ?? '';
                                        if (txt.isNotEmpty) {
                                          accCtrl.value = TextEditingValue(
                                            text: txt,
                                            selection: TextSelection.collapsed(offset: txt.length),
                                          );
                                          setS(() {});
                                          if (mounted) karaToast(context, 'متن با موفقیت جایگذاری شد ✓');
                                        } else {
                                          if (mounted) karaToast(context, 'کلیپ‌بورد خالی است یا مرورگر اجازه خواندن نداد؛ از Ctrl+V / Cmd+V استفاده کنید.', error: true);
                                        }
                                      } catch (_) {
                                        if (mounted) karaToast(context, 'دسترسی به کلیپ‌بورد در نسخه HTTP مرورگر محدود است؛ داخل کادر با Ctrl+V / Cmd+V پیست کنید.', error: true);
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(color: accent.withValues(alpha: 0.35)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.content_paste_rounded, color: accent, size: 13.5),
                                          const SizedBox(width: 4),
                                          Text('چسباندن', style: TextStyle(fontFamily: 'Shabnam', color: accent, fontSize: 9.8, fontWeight: FontWeight.w800)),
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
                    );
                  }),
                  ],

                  // Additional customer input fields (2nd, 3rd, ...)
                  ...additionalFields.map((ef) {
                    final hasVal = ef.ctrl.text.trim().isNotEmpty;
                    final efAccent = const Color(0xFF38BDF8);
                    return Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: hasVal
                              ? const Color(0xFF10B981).withValues(alpha: 0.65)
                              : (ef.required ? efAccent.withValues(alpha: 0.5) : lineCol),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ef.label,
                                  style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12, fontWeight: FontWeight.w900),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: (hasVal ? const Color(0xFF10B981) : (ef.required ? const Color(0xFFF59E0B) : const Color(0xFF64748B))).withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  hasVal ? 'تکمیل شد ✓' : (ef.required ? 'الزامی' : 'اختیاری'),
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    fontSize: 9.4,
                                    fontWeight: FontWeight.w900,
                                    color: hasVal ? const Color(0xFF10B981) : (ef.required ? const Color(0xFFF59E0B) : subInk),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: ef.ctrl,
                            onChanged: (_) => setS(() {}),
                            style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.6, fontWeight: FontWeight.w700),
                            decoration: InputDecoration(
                              hintText: '${ef.label} را وارد کنید...',
                              hintStyle: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 11.4),
                              filled: true,
                              fillColor: innerBg,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                  // 4. Smart Wallet Deduction Toggle Card (VPN-style)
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
                            ? (isDark
                                ? const LinearGradient(colors: [Color(0xFF064E3B), Color(0xFF0F172A)], begin: Alignment.topRight, end: Alignment.bottomLeft)
                                : const LinearGradient(colors: [Color(0xFFECFDF5), Color(0xFFFFFFFF)], begin: Alignment.topRight, end: Alignment.bottomLeft))
                            : (isDark
                                ? const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF0F172A)])
                                : const LinearGradient(colors: [Color(0xFFF8FAFC), Color(0xFFFFFFFF)])),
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
                                    Text('کسر از کیف‌پول کارا', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.6, fontWeight: FontWeight.w900)),
                                    Text('موجودی فعلی: ${faFormatInt(_walletBalance)} تومان', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.2)),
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
                            decoration: BoxDecoration(
                              color: innerBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('قیمت محصول:', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.5)),
                                    Text('${faFormatInt(price)} تومان', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('کسر از کیف‌پول:', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.5)),
                                    Text(deduct > 0 ? '- ${faFormatInt(deduct)} تومان' : '۰ تومان', style: TextStyle(fontFamily: 'Shabnam', color: deduct > 0 ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669)) : subInk, fontSize: 11, fontWeight: FontWeight.w800)),
                                  ],
                                ),
                                Divider(color: lineCol, height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('مبلغ قابل پرداخت:', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.4, fontWeight: FontWeight.w900)),
                                    Text(
                                      isFree
                                          ? 'رایگان ✓'
                                          : (needGateway
                                              ? '${faFormatInt(payable)} تومان'
                                              : 'پرداخت کامل از کیف‌پول ✓'),
                                      style: TextStyle(fontFamily: 'Shabnam', color: (isFree || !needGateway) ? const Color(0xFF34D399) : const Color(0xFFFBBF24), fontSize: 12, fontWeight: FontWeight.w900),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 5. Auto-expanding Payment Gateways Panel (when payable > 0)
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
                                    Icon(Icons.payments_rounded, color: Color(0xFFFBBF24), size: 17),
                                    SizedBox(width: 6),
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
                                          color: isSel ? gm.color.withValues(alpha: 0.22) : innerBg,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: isSel ? gm.color : lineCol, width: isSel ? 1.4 : 1),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(gm.icon, size: 15, color: isSel ? gm.color : Colors.white60),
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
                                  // Payer card input
                                  TextField(
                                    controller: payerCardCtrl,
                                    keyboardType: TextInputType.number,
                                    textDirection: TextDirection.ltr,
                                    textAlign: TextAlign.center,
                                    inputFormatters: [_VirtualCardDashFormatter()],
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
                                  // Receipt Upload Box with instant preview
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
                                                        style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.8, fontWeight: FontWeight.w900),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            )
                                          : Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Icon(Icons.upload_file_rounded, color: Color(0xFF38BDF8), size: 20),
                                                SizedBox(width: 7),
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

                  // 6. Luxury Animated Action Button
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
                        ? 'در حال ثبت سفارش...'
                        : (isFree
                            ? 'ثبت و دریافت رایگان محصول'
                            : (needGateway
                                ? (selGateway == 'card'
                                    ? (receiptUrl.isEmpty
                                        ? 'ابتدا تصویر رسید را آپلود کنید'
                                        : 'پرداخت ${faFormatInt(payable)} تومان')
                                    : 'پرداخت ${faFormatInt(payable)} تومان با ${selMeta.label}')
                                : 'پرداخت آنی با کیف‌پول کارا')),
                    onTap: buying
                        ? null
                        : () async {
                            if (custReq && accCtrl.text.trim().isEmpty) {
                              karaToast(context, 'لطفاً «${custLabel.isNotEmpty ? custLabel : 'اطلاعات مورد نیاز'}» را وارد کنید.', error: true);
                              return;
                            }
                            for (final ef in additionalFields) {
                              if (ef.required && ef.ctrl.text.trim().isEmpty) {
                                karaToast(context, 'لطفاً «${ef.label}» را وارد کنید.', error: true);
                                return;
                              }
                            }
                            final combinedAccInfo = buildCombinedAccountInfo();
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
                                  final rRes = await context.read<AppProvider>().api.post('/api/virtual/buy-card', {
                                    'product_id': p['id'],
                                    'account_info': combinedAccInfo,
                                    'payer_card': payerCardCtrl.text.trim(),
                                    'receipt_url': receiptUrl,
                                    'amount': payable,
                                  });
                                  if (!mounted) return;
                                  HapticFeedback.heavyImpact();
                                  Navigator.pop(ctx);
                                  karaToast(context, 'رسید (${rRes['invoice_code'] ?? ''}) ارسال شد؛ پس از تایید ادمین، سفارش شما خودکار ثبت می‌شود ✓');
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
                            try {
                              final res = await context.read<AppProvider>().api.post('/api/virtual/buy', {
                                'product_id': p['id'],
                                'account_info': combinedAccInfo,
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
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openMyOrdersSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _VirtualOrdersTrackingSheet(initialOrders: _myOrders),
    );
    if (mounted) _load();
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
                                  child: const Icon(Icons.view_in_ar_rounded, color: Colors.white, size: 26),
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
                            Row(
                              children: [
                                // Wallet Balance Pill
                                Expanded(
                                  flex: 6,
                                  child: Container(
                                    height: 44,
                                    padding: const EdgeInsets.symmetric(horizontal: 11),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.28),
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF6EE7B7), size: 17),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'موجودی کیف‌پول',
                                                style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.68), fontSize: 8.8),
                                              ),
                                              Text(
                                                '${faFormatInt(_walletBalance)} تومان',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFF6EE7B7), fontSize: 11.2, fontWeight: FontWeight.w900),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Sleek Orders Tracking Button
                                Expanded(
                                  flex: 5,
                                  child: GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      _openMyOrdersSheet();
                                    },
                                    child: Container(
                                      height: 44,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(color: Colors.white.withValues(alpha: 0.30)),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 16.5),
                                          const SizedBox(width: 5),
                                          const Flexible(
                                            child: Text(
                                              'سفارش‌های من',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10.6, fontWeight: FontWeight.w900),
                                            ),
                                          ),
                                          if (_myOrders.isNotEmpty) ...[
                                            const SizedBox(width: 5),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFBBF24),
                                                borderRadius: BorderRadius.circular(99),
                                              ),
                                              child: Text(
                                                faFormatInt(_myOrders.length),
                                                style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFF0F172A), fontSize: 9.2, fontWeight: FontWeight.w900, height: 1.1),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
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
                    const SizedBox(height: 12),
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.90,
                      children: _displayCategories().map((cat) {
                        final sel = _cat == cat.key;
                        final cnt = _items.where((it) => '${it['category'] ?? ''}' == cat.key).length;
                        final accent = cat.grad.first;
                        final resolvedImg = cat.imageUrl.isNotEmpty ? _resolveUrl(cat.imageUrl) : '';
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _cat = cat.key);
                          },
                          child: AnimatedScale(
                            scale: sel ? 1.03 : 0.99,
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
                              decoration: BoxDecoration(
                                color: sel
                                    ? accent.withValues(alpha: c.isDark ? 0.16 : 0.08)
                                    : (c.isDark ? const Color(0xFF141B29) : const Color(0xFFF8FAFC)),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: sel ? accent : accent.withValues(alpha: c.isDark ? 0.22 : 0.14),
                                  width: sel ? 1.6 : 1,
                                ),
                                boxShadow: sel
                                    ? [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.24),
                                          blurRadius: 14,
                                          offset: const Offset(0, 5),
                                        ),
                                      ]
                                    : const [],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      KaraSquircleCover(
                                        isDark: c.isDark,
                                        size: 62,
                                        borderColor: sel
                                            ? accent.withValues(alpha: 0.65)
                                            : accent.withValues(alpha: 0.18),
                                        child: resolvedImg.isNotEmpty
                                            ? ClipRRect(
                                                borderRadius: BorderRadius.circular(18),
                                                child: Image.network(
                                                  resolvedImg,
                                                  width: 56,
                                                  height: 56,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) => KaraDuotoneIcon(
                                                    icon: cat.icon,
                                                    color: accent,
                                                    size: 32,
                                                    isDark: c.isDark,
                                                  ),
                                                ),
                                              )
                                            : KaraDuotoneIcon(
                                                icon: cat.icon,
                                                color: accent,
                                                size: 32,
                                                isDark: c.isDark,
                                              ),
                                      ),
                                      if (cnt > 0)
                                        Positioned(
                                          top: -4,
                                          left: -4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(colors: cat.grad),
                                              borderRadius: BorderRadius.circular(99),
                                              border: Border.all(
                                                color: c.isDark ? const Color(0xFF0F172A) : Colors.white,
                                                width: 1.6,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: accent.withValues(alpha: 0.35),
                                                  blurRadius: 6,
                                                ),
                                              ],
                                            ),
                                            child: Text(
                                              faFormatInt(cnt),
                                              style: const TextStyle(
                                                fontFamily: 'Shabnam',
                                                fontSize: 8.8,
                                                height: 1.05,
                                                fontWeight: FontWeight.w900,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    cat.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      fontSize: 10.6,
                                      fontWeight: FontWeight.w900,
                                      color: sel ? accent : c.textPrimary,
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
              else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10, right: 2, left: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 18,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFFEC4899)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _cat == 'all' ? 'همه محصولات دیجیتال' : _catMeta(_cat).label,
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.22)),
                        ),
                        child: Text(
                          '${faFormatInt(filtered.length)} محصول',
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w800, color: Color(0xFF7C3AED)),
                        ),
                      ),
                    ],
                  ),
                ),
                ...filtered.map((p) {
                  final meta = _catMeta('${p['category'] ?? 'other'}');
                  final img = _resolveUrl('${p['image_url'] ?? ''}');
                  final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
                  final oldPrice = int.tryParse('${p['old_price'] ?? 0}') ?? 0;
                  final discountPct = (oldPrice > price && oldPrice > 0)
                      ? (((oldPrice - price) * 100) / oldPrice).round()
                      : 0;
                  final badge = '${p['badge'] ?? ''}'.trim();
                  final delivery = '${p['delivery_time'] ?? 'تحویل آنی'}'.trim();
                  final subtitle = '${p['subtitle'] ?? ''}'.trim();
                  final rawFeats = p['features'];
                  final feats = rawFeats is List
                      ? rawFeats.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).take(2).toList()
                      : <String>[];

                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _openBuySheet(p);
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 13),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: meta.grad.first.withValues(alpha: 0.26), width: 1.15),
                        boxShadow: [
                          BoxShadow(
                            color: meta.grad.first.withValues(alpha: c.isDark ? 0.16 : 0.09),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Framed Product Image + Discount Badge
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 86,
                                      height: 86,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(colors: meta.grad, begin: Alignment.topRight, end: Alignment.bottomLeft),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                                        boxShadow: [
                                          BoxShadow(
                                            color: meta.grad.first.withValues(alpha: 0.28),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(15),
                                        child: img.isNotEmpty
                                            ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(meta.icon, color: Colors.white, size: 34))
                                            : Icon(meta.icon, color: Colors.white, size: 34),
                                      ),
                                    ),
                                    if (discountPct > 0)
                                      Positioned(
                                        top: -6,
                                        right: -6,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFF97316)]),
                                            borderRadius: BorderRadius.circular(8),
                                            boxShadow: [BoxShadow(color: const Color(0xFFEF4444).withValues(alpha: 0.4), blurRadius: 6)],
                                          ),
                                          child: Text(
                                            '${faFormatInt(discountPct)}٪',
                                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w900),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 12),
                                // Product Details
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 5,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                            decoration: BoxDecoration(
                                              color: meta.grad.first.withValues(alpha: c.isDark ? 0.18 : 0.10),
                                              borderRadius: BorderRadius.circular(99),
                                              border: Border.all(
                                                color: meta.grad.first.withValues(alpha: 0.34),
                                                width: 0.9,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(meta.icon, size: 11.5, color: meta.grad.first),
                                                const SizedBox(width: 4),
                                                Text(
                                                  meta.label,
                                                  style: TextStyle(
                                                    fontFamily: 'Shabnam',
                                                    fontSize: 9.2,
                                                    fontWeight: FontWeight.w900,
                                                    color: meta.grad.first,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (badge.isNotEmpty)
                                            AnimatedBuilder(
                                              animation: _heroAnim,
                                              builder: (_, __) {
                                                final pulse = 0.5 + 0.5 * ((_heroAnim.value * 2 - 1).abs());
                                                return Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
                                                  decoration: BoxDecoration(
                                                    gradient: const LinearGradient(
                                                      colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
                                                      begin: Alignment.topRight,
                                                      end: Alignment.bottomLeft,
                                                    ),
                                                    borderRadius: BorderRadius.circular(99),
                                                    border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 0.8),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: const Color(0xFFEF4444).withValues(alpha: 0.22 + pulse * 0.24),
                                                        blurRadius: 6 + pulse * 6,
                                                        offset: const Offset(0, 2),
                                                      ),
                                                    ],
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      const Icon(Icons.local_fire_department_rounded, size: 11.5, color: Colors.white),
                                                      const SizedBox(width: 3),
                                                      Text(
                                                        badge,
                                                        style: const TextStyle(
                                                          fontFamily: 'Shabnam',
                                                          fontSize: 9.1,
                                                          fontWeight: FontWeight.w900,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              },
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${p['title'] ?? ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.8, fontWeight: FontWeight.w900, color: c.textPrimary),
                                      ),
                                      if (subtitle.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary),
                                        ),
                                      ],
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          const Icon(Icons.bolt_rounded, size: 13.5, color: Color(0xFF10B981)),
                                          const SizedBox(width: 2),
                                          Flexible(
                                            child: Text(
                                              delivery,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: Color(0xFF059669)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (feats.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 5,
                                children: feats
                                    .map(
                                      (f) => Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: c.surface,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: c.cardBorder),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.check_circle_rounded, size: 11.5, color: meta.grad.first),
                                            const SizedBox(width: 4),
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(maxWidth: 145),
                                              child: Text(
                                                f,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.4, fontWeight: FontWeight.w700, color: c.textSecondary),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          // Framed Bottom Price & Buy Bar
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: c.isDark
                                  ? Colors.white.withValues(alpha: 0.04)
                                  : meta.grad.first.withValues(alpha: 0.045),
                              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(21)),
                              border: Border(top: BorderSide(color: c.cardBorder.withValues(alpha: 0.8))),
                            ),
                            child: Row(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (oldPrice > price)
                                      Text(
                                        '${faFormatInt(oldPrice)} تومان',
                                        style: TextStyle(
                                          fontFamily: 'Shabnam',
                                          fontSize: 9.8,
                                          color: c.textSecondary.withValues(alpha: 0.8),
                                          decoration: TextDecoration.lineThrough,
                                        ),
                                      ),
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          faFormatInt(price),
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: c.success),
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          'تومان',
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: c.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: meta.grad, begin: Alignment.topRight, end: Alignment.bottomLeft),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: meta.grad.first.withValues(alpha: 0.34),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text('مشاهده و خرید', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.2, fontWeight: FontWeight.w900)),
                                      SizedBox(width: 4),
                                      Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 11.5),
                                    ],
                                  ),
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
            ],
          ),
        ),
      ),
    );
  }
}

/// Live-syncing, animated order tracking sheet for virtual products.
class _VirtualOrdersTrackingSheet extends StatefulWidget {
  final List<Map<String, dynamic>> initialOrders;
  const _VirtualOrdersTrackingSheet({required this.initialOrders});

  @override
  State<_VirtualOrdersTrackingSheet> createState() => _VirtualOrdersTrackingSheetState();
}

class _VirtualOrdersTrackingSheetState extends State<_VirtualOrdersTrackingSheet> {
  late List<Map<String, dynamic>> _orders;
  String _filter = 'all';
  bool _refreshing = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _orders = List<Map<String, dynamic>>.from(widget.initialOrders);
    _fetch();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _fetch(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetch({bool silent = false}) async {
    if (!silent && mounted) setState(() => _refreshing = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/virtual/my-orders');
      if (!mounted) return;
      final items = ((res['items'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      setState(() => _orders = items);
    } catch (_) {
    } finally {
      if (!silent && mounted) setState(() => _refreshing = false);
    }
  }

  ({String label, Color color, IconData icon, int step}) _meta(String st) {
    switch (st) {
      case 'review':
        return (label: 'در انتظار تأیید رسید', color: const Color(0xFF8B5CF6), icon: Icons.receipt_long_rounded, step: 1);
      case 'processing':
        return (label: 'در حال انجام', color: const Color(0xFF0EA5E9), icon: Icons.autorenew_rounded, step: 2);
      case 'delivered':
        return (label: 'انجام و تحویل شد', color: const Color(0xFF10B981), icon: Icons.verified_rounded, step: 3);
      case 'issue':
        return (label: 'نیازمند بررسی', color: const Color(0xFFF97316), icon: Icons.report_problem_rounded, step: 2);
      case 'cancelled':
        return (label: 'لغو شده', color: const Color(0xFFEF4444), icon: Icons.cancel_rounded, step: 0);
      default:
        return (label: 'در انتظار بررسی', color: const Color(0xFFF59E0B), icon: Icons.schedule_rounded, step: 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final sheetBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
    final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
    final innerBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9);
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final subInk = isDark ? Colors.white.withValues(alpha: 0.6) : const Color(0xFF64748B);
    final lineCol = isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0);
    final filters = [
      ('all', 'همه'),
      ('review', 'تأیید رسید'),
      ('pending', 'در انتظار'),
      ('processing', 'در حال انجام'),
      ('delivered', 'تحویل‌شده'),
      ('issue', 'مشکل'),
    ];
    final shown = _orders.where((o) => _filter == 'all' || '${o['status'] ?? 'pending'}' == _filter).toList();

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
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
          Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(99)))),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF9333EA)]),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.radar_rounded, color: Colors.white, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('پیگیری زنده سفارش‌ها', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 15, fontWeight: FontWeight.w900)),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF34D399),
                            boxShadow: [BoxShadow(color: const Color(0xFF34D399).withValues(alpha: 0.8), blurRadius: 6)],
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text('همگام‌سازی خودکار با پنل مدیریت', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.8)),
                      ],
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _refreshing ? null : () => _fetch(),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: innerBg, borderRadius: BorderRadius.circular(11), border: Border.all(color: lineCol)),
                  child: _refreshing
                      ? Padding(padding: const EdgeInsets.all(9), child: CircularProgressIndicator(strokeWidth: 2, color: c.primary))
                      : Icon(Icons.refresh_rounded, color: ink, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: filters.map((f) {
                final sel = _filter == f.$1;
                final cnt = f.$1 == 'all' ? _orders.length : _orders.where((o) => '${o['status'] ?? 'pending'}' == f.$1).length;
                final col = f.$1 == 'all' ? const Color(0xFF7C3AED) : _meta(f.$1).color;
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _filter = f.$1);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(left: 7, bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
                    decoration: BoxDecoration(
                      color: sel ? col : cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sel ? col : lineCol),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(f.$2, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: sel ? Colors.white : subInk)),
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1),
                          decoration: BoxDecoration(color: sel ? Colors.white24 : col.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(99)),
                          child: Text(faFormatInt(cnt), style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w900, color: sel ? Colors.white : col)),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 38),
              child: Column(
                children: [
                  Icon(Icons.inventory_2_outlined, color: subInk, size: 46),
                  const SizedBox(height: 8),
                  Text('سفارشی در این بخش یافت نشد', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.8, fontWeight: FontWeight.w800)),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                itemCount: shown.length,
                itemBuilder: (_, i) {
                  final o = shown[i];
                  final sm = _meta('${o['status'] ?? 'pending'}');
                  final note = '${o['delivery_note'] ?? ''}'.trim();
                  final acc = '${o['account_info'] ?? ''}'.trim();
                  final isLtrAcc = RegExp(r'[A-Za-z@]').hasMatch(acc);
                  final code = '${o['code'] ?? ''}';
                  final updated = '${o['updated_jalali'] ?? o['created_jalali'] ?? ''}';

                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: sm.color.withValues(alpha: 0.5), width: 1.25),
                      boxShadow: [BoxShadow(color: sm.color.withValues(alpha: 0.14), blurRadius: 14, offset: const Offset(0, 5))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Card Header
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                          decoration: BoxDecoration(
                            color: sm.color.withValues(alpha: 0.12),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
                          ),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: code));
                                  karaToast(context, 'کد پیگیری $code کپی شد');
                                },
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(code, style: TextStyle(fontFamily: 'Poppins', color: ink, fontSize: 11.4, fontWeight: FontWeight.w800)),
                                    const SizedBox(width: 4),
                                    Icon(Icons.copy_rounded, color: subInk, size: 12.5),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: sm.color,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(sm.icon, color: Colors.white, size: 12.5),
                                    const SizedBox(width: 4),
                                    Text(sm.label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.8, fontWeight: FontWeight.w900)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(13),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${o['product_title'] ?? ''}',
                                      style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 14, fontWeight: FontWeight.w900),
                                    ),
                                  ),
                                  Text(
                                    '${faFormatInt(int.tryParse('${o['price'] ?? 0}') ?? 0)} ت',
                                    style: TextStyle(fontFamily: 'Shabnam', color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669), fontSize: 12.6, fontWeight: FontWeight.w900),
                                  ),
                                ],
                              ),
                              if (updated.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text('آخرین بروزرسانی: $updated', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.6)),
                                ),
                              // 3-Step Animated Node Timeline
                              if (sm.step > 0) ...[
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    for (final s in [
                                      (1, 'ثبت شد', Icons.receipt_rounded),
                                      (2, 'در حال انجام', Icons.autorenew_rounded),
                                      (3, 'تحویل شد', Icons.check_rounded),
                                    ]) ...[
                                      Column(
                                        children: [
                                          AnimatedContainer(
                                            duration: const Duration(milliseconds: 260),
                                            width: 28,
                                            height: 28,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: sm.step >= s.$1 ? sm.color : innerBg,
                                              border: Border.all(
                                                color: sm.step >= s.$1 ? Colors.white : lineCol,
                                                width: 1.4,
                                              ),
                                              boxShadow: sm.step == s.$1
                                                  ? [BoxShadow(color: sm.color.withValues(alpha: 0.65), blurRadius: 10)]
                                                  : const [],
                                            ),
                                            child: Icon(s.$3, color: sm.step >= s.$1 ? Colors.white : subInk, size: 14.5),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            s.$2,
                                            style: TextStyle(
                                              fontFamily: 'Shabnam',
                                              fontSize: 9.2,
                                              fontWeight: sm.step >= s.$1 ? FontWeight.w900 : FontWeight.w600,
                                              color: sm.step >= s.$1 ? ink : subInk,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (s.$1 < 3)
                                        Expanded(
                                          child: Container(
                                            height: 3.5,
                                            margin: const EdgeInsets.only(bottom: 18, left: 4, right: 4),
                                            decoration: BoxDecoration(
                                              color: sm.step > s.$1 ? sm.color : lineCol,
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ],
                                ),
                              ],
                              if (acc.isNotEmpty) ...[
                                const SizedBox(height: 11),
                                Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: innerBg,
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: isDark ? 0.38 : 0.30)),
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
                                              color: const Color(0xFF0EA5E9).withValues(alpha: 0.16),
                                              borderRadius: BorderRadius.circular(9),
                                            ),
                                            child: Icon(
                                              acc.startsWith('@') ? Icons.alternate_email_rounded : Icons.assignment_ind_rounded,
                                              color: const Color(0xFF0EA5E9),
                                              size: 15.5,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  acc.startsWith('@') ? 'آیدی ثبت‌شده برای تحویل' : 'اطلاعات ثبت‌شده سفارش',
                                                  style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 10.6, fontWeight: FontWeight.w900),
                                                ),
                                                Text(
                                                  'سفارش روی همین مشخصات پردازش می‌شود',
                                                  style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.1),
                                                ),
                                              ],
                                            ),
                                          ),
                                          InkWell(
                                            borderRadius: BorderRadius.circular(9),
                                            onTap: () {
                                              HapticFeedback.selectionClick();
                                              Clipboard.setData(ClipboardData(text: acc));
                                              karaToast(context, 'اطلاعات سفارش کپی شد ✓');
                                            },
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF0EA5E9).withValues(alpha: 0.14),
                                                borderRadius: BorderRadius.circular(9),
                                                border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.35)),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.copy_rounded, size: 12.5, color: isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7)),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    'کپی',
                                                    style: TextStyle(
                                                      fontFamily: 'Shabnam',
                                                      color: isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7),
                                                      fontSize: 9.6,
                                                      fontWeight: FontWeight.w800,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: cardBg,
                                          borderRadius: BorderRadius.circular(11),
                                          border: Border.all(color: lineCol),
                                        ),
                                        child: SelectableText(
                                          acc,
                                          textDirection: isLtrAcc ? TextDirection.ltr : TextDirection.rtl,
                                          textAlign: isLtrAcc ? TextAlign.left : TextAlign.right,
                                          style: TextStyle(
                                            fontFamily: isLtrAcc ? 'Poppins' : 'Shabnam',
                                            color: isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
                                            fontSize: 12.4,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: isLtrAcc ? 0.4 : 0,
                                          ),
                                        ),
                                      ),
                                      if ('${o['invoice_code'] ?? ''}'.trim().isNotEmpty || '${o['payment_method'] ?? ''}'.trim().isNotEmpty) ...[
                                        const SizedBox(height: 7),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                              decoration: BoxDecoration(
                                                color: cardBg,
                                                borderRadius: BorderRadius.circular(7),
                                                border: Border.all(color: lineCol),
                                              ),
                                              child: Text(
                                                '${o['payment_method']}' == 'card' ? 'پرداخت: کارت به کارت' : 'پرداخت: کیف‌پول کارا',
                                                style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.2, fontWeight: FontWeight.w700),
                                              ),
                                            ),
                                            if ('${o['invoice_code'] ?? ''}'.trim().isNotEmpty)
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                                decoration: BoxDecoration(
                                                  color: cardBg,
                                                  borderRadius: BorderRadius.circular(7),
                                                  border: Border.all(color: lineCol),
                                                ),
                                                child: Directionality(
                                                  textDirection: TextDirection.ltr,
                                                  child: Text(
                                                    'رسید: #${o['invoice_code']}',
                                                    style: TextStyle(fontFamily: 'Poppins', color: subInk, fontSize: 9.1, fontWeight: FontWeight.w700),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                              if ('${o['delivery_file_url'] ?? ''}'.trim().isNotEmpty) ...[
                                Builder(builder: (_) {
                                  final rawF = '${o['delivery_file_url']}'.trim();
                                  final fullUrl = context.read<AppProvider>().resolveMediaUrl(rawF);
                                  final fName = '${o['delivery_file_name'] ?? ''}'.trim().isNotEmpty
                                      ? '${o['delivery_file_name']}'
                                      : rawF.split('/').last;
                                  final fSize = '${o['delivery_file_size'] ?? ''}'.trim();
                                  final dotIdx = fName.lastIndexOf('.');
                                  final ext = (dotIdx >= 0 && dotIdx < fName.length - 1)
                                      ? fName.substring(dotIdx + 1).toUpperCase().substring(0, (fName.length - dotIdx - 1).clamp(1, 5))
                                      : 'FILE';
                                  return Container(
                                    margin: const EdgeInsets.only(top: 10),
                                    padding: const EdgeInsets.all(11),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [Color(0xFF0E7490), Color(0xFF0F172A)],
                                        begin: Alignment.topRight,
                                        end: Alignment.bottomLeft,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: const Color(0xFF22D3EE).withValues(alpha: 0.55)),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF06B6D4).withValues(alpha: 0.25),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 38,
                                              height: 38,
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(alpha: 0.16),
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Center(
                                                child: Text(
                                                  ext,
                                                  style: const TextStyle(fontFamily: 'Poppins', color: Color(0xFF67E8F9), fontSize: 9.2, fontWeight: FontWeight.w900),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 9),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    fName,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    textDirection: TextDirection.ltr,
                                                    textAlign: TextAlign.left,
                                                    style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 11.4, fontWeight: FontWeight.w800),
                                                  ),
                                                  Text(
                                                    fSize.isNotEmpty ? 'آماده دانلود آنی • $fSize' : 'آماده دانلود آنی',
                                                    style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.78), fontSize: 9.6),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 9),
                                        GestureDetector(
                                          onTap: () async {
                                            final uri = Uri.tryParse(fullUrl);
                                            if (uri != null) {
                                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                                            }
                                          },
                                          child: Container(
                                            height: 38,
                                            decoration: BoxDecoration(
                                              gradient: const LinearGradient(colors: [Color(0xFF06B6D4), Color(0xFF10B981)]),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: const Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Icon(Icons.download_rounded, color: Colors.white, size: 17),
                                                SizedBox(width: 6),
                                                Text('دانلود فوری فایل', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.6, fontWeight: FontWeight.w900)),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                              if (note.isNotEmpty) ...[
                                const SizedBox(height: 9),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: sm.color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: sm.color.withValues(alpha: 0.45)),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.mark_chat_read_rounded, color: sm.color, size: 16),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('پیام پشتیبانی کارا', style: TextStyle(fontFamily: 'Shabnam', color: sm.color, fontSize: 9.8, fontWeight: FontWeight.w900)),
                                            const SizedBox(height: 2),
                                            Text(note, style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.2, height: 1.45)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _VirtualCardDashFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final clipped = digits.length > 16 ? digits.substring(0, 16) : digits;
    final buf = StringBuffer();
    for (var i = 0; i < clipped.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write('-');
      buf.write(clipped[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
