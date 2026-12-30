import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_media_layer.dart';
import '../../widgets/kara_kit.dart';

// =============================================================================
// پنل مدیریت پلن‌ها و درخواست‌های تبلیغات بنری کاربران (داخل بخش بنرهای صفحه اصلی)
// =============================================================================

Color _baaHex(String? raw, Color fallback) {
  final s = (raw ?? '').replaceAll('#', '').trim();
  if (s.length == 6) {
    final v = int.tryParse('FF$s', radix: 16);
    if (v != null) return Color(v);
  }
  return fallback;
}

class KaraBannerAdOrdersPanel extends StatefulWidget {
  final VoidCallback? onChanged;
  const KaraBannerAdOrdersPanel({super.key, this.onChanged});

  @override
  State<KaraBannerAdOrdersPanel> createState() => _KaraBannerAdOrdersPanelState();
}

class _KaraBannerAdOrdersPanelState extends State<KaraBannerAdOrdersPanel> {
  bool _loading = true;
  List<Map<String, dynamic>> _orders = [];
  String _filter = 'all';
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _load();
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && _orders.any((o) => o['status'] == 'active')) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/banner-ads/orders');
      if (!mounted) return;
      final raw = (res['items'] as List?) ?? const [];
      setState(() => _orders = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList());
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در دریافت درخواست‌ها: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _approve(Map<String, dynamic> o) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/banner-ads/orders/${o['id']}/approve', {});
      if (mounted) karaToast(context, 'تبلیغ تأیید و فوراً در صفحه اصلی منتشر شد ✓');
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در تأیید: $e', error: true);
    }
  }

  Future<void> _reject(Map<String, dynamic> o) async {
    final reasonCtrl = TextEditingController();
    bool refund = o['payment_method'] == 'wallet';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: const Color(0xFF0F172A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('رد درخواست تبلیغ بنری', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12),
                  decoration: InputDecoration(
                    hintText: 'دلیل رد را بنویسید (به کاربر نمایش داده می‌شود)...',
                    hintStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white38, fontSize: 11),
                    filled: true,
                    fillColor: const Color(0xFF1E293B),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                if (o['payment_method'] == 'wallet' && o['refunded'] != true) ...[
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: refund,
                    onChanged: (v) => setS(() => refund = v == true),
                    title: const Text('بازگشت خودکار مبلغ به کیف‌پول کاربر', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.2)),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white60))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('رد تبلیغ', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.post('/api/admin/banner-ads/orders/${o['id']}/reject', {
        'reason': reasonCtrl.text.trim().isEmpty ? 'مغایرت با قوانین تبلیغات کارا' : reasonCtrl.text.trim(),
        'refund': refund,
      });
      if (mounted) karaToast(context, 'درخواست رد شد.');
      await _load();
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در رد: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = KaraColors.of(context).isDark;
    final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
    final innerBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
    final lineCol = isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0);
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final subInk = isDark ? Colors.white.withValues(alpha: 0.62) : const Color(0xFF64748B);

    final filtered = _filter == 'all' ? _orders : _orders.where((o) => o['status'] == _filter).toList();
    final pendingCnt = _orders.where((o) => o['status'] == 'pending_review').length;
    final payReviewCnt = _orders.where((o) => o['status'] == 'payment_review').length;
    final activeCnt = _orders.where((o) => o['status'] == 'active').length;
    final expiredCnt = _orders.where((o) => o['status'] == 'expired').length;
    final rejectedCnt = _orders.where((o) => o['status'] == 'rejected').length;
    final revenue = _orders
        .where((o) => o['status'] == 'active' || o['status'] == 'pending_review' || o['status'] == 'expired')
        .fold<int>(0, (sum, o) => sum + (int.tryParse('${o['price'] ?? 0}') ?? 0));

    final tabs = [
      (k: 'all', l: 'همه', cnt: _orders.length, icon: Icons.grid_view_rounded, color: const Color(0xFF7C3AED)),
      (k: 'pending_review', l: 'در انتظار تأیید', cnt: pendingCnt, icon: Icons.hourglass_top_rounded, color: const Color(0xFF0EA5E9)),
      (k: 'payment_review', l: 'بررسی فیش', cnt: payReviewCnt, icon: Icons.receipt_long_rounded, color: const Color(0xFFF59E0B)),
      (k: 'active', l: 'فعال', cnt: activeCnt, icon: Icons.verified_rounded, color: const Color(0xFF10B981)),
      (k: 'expired', l: 'منقضی', cnt: expiredCnt, icon: Icons.timer_off_rounded, color: const Color(0xFF64748B)),
      (k: 'rejected', l: 'رد شده', cnt: rejectedCnt, icon: Icons.gpp_bad_rounded, color: const Color(0xFFEF4444)),
    ];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
        children: [
          // 1. Smart KPI Summary Strip
          Row(
            children: [
              _orderKpi(
                cardBg: cardBg,
                ink: ink,
                subInk: subInk,
                icon: Icons.pending_actions_rounded,
                accent: const Color(0xFF0EA5E9),
                label: 'در صف بررسی',
                value: faFormatInt(pendingCnt + payReviewCnt),
              ),
              const SizedBox(width: 8),
              _orderKpi(
                cardBg: cardBg,
                ink: ink,
                subInk: subInk,
                icon: Icons.campaign_rounded,
                accent: const Color(0xFF10B981),
                label: 'بنرهای فعال',
                value: faFormatInt(activeCnt),
              ),
              const SizedBox(width: 8),
              _orderKpi(
                cardBg: cardBg,
                ink: ink,
                subInk: subInk,
                icon: Icons.account_balance_wallet_rounded,
                accent: const Color(0xFF8B5CF6),
                label: 'درآمد تبلیغات',
                value: revenue > 0 ? '${faFormatInt(revenue)} ت' : '۰ ت',
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 2. Sleek Framed Status Filter Bar (Horizontal single-line pill rail)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: lineCol),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: tabs.map((t) {
                  final sel = _filter == t.k;
                  return Padding(
                    padding: const EdgeInsets.only(left: 7),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _filter = t.k);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            gradient: sel
                                ? LinearGradient(
                                    colors: [t.color, Color.lerp(t.color, const Color(0xFF0F172A), 0.20)!],
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                  )
                                : null,
                            color: sel ? null : innerBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: sel ? t.color : lineCol,
                              width: sel ? 1.2 : 1,
                            ),
                            boxShadow: sel
                                ? [BoxShadow(color: t.color.withValues(alpha: 0.30), blurRadius: 8, offset: const Offset(0, 3))]
                                : const [],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(t.icon, size: 14.5, color: sel ? Colors.white : t.color),
                              const SizedBox(width: 5),
                              Text(
                                t.l,
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  fontSize: 10.6,
                                  fontWeight: sel ? FontWeight.w900 : FontWeight.w700,
                                  color: sel ? Colors.white : ink,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: sel ? Colors.white.withValues(alpha: 0.25) : t.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  faFormatInt(t.cnt),
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    fontSize: 9.2,
                                    fontWeight: FontWeight.w900,
                                    color: sel ? Colors.white : t.color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(padding: EdgeInsets.all(42), child: Center(child: CircularProgressIndicator()))
          else if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: lineCol),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED).withValues(alpha: isDark ? 0.18 : 0.10),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.28)),
                    ),
                    child: const Icon(Icons.inbox_rounded, color: Color(0xFF7C3AED), size: 28),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _filter == 'all' ? 'هنوز درخواست تبلیغی ثبت نشده است' : 'درخواستی با این وضعیت یافت نشد',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _filter == 'all'
                        ? 'وقتی کاربران پلن تبلیغاتی انتخاب و بنر ارسال کنند، اینجا برای بررسی و انتشار نمایش داده می‌شود.'
                        : 'می‌توانید فیلتر وضعیت را روی «همه» بگذارید تا تمام درخواست‌ها نمایش داده شوند.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, height: 1.6, color: subInk),
                  ),
                  if (_filter != 'all') ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF7C3AED),
                        side: const BorderSide(color: Color(0xFF7C3AED)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: () => setState(() => _filter = 'all'),
                      icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                      label: const Text('نمایش همه درخواست‌ها', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ],
              ),
            )
          else
            ...filtered.map((o) {
              final b = (o['banner'] as Map?) ?? {};
              final st = '${o['status'] ?? ''}';
              final c1 = _baaHex(b['color']?.toString(), const Color(0xFF4C1D95));
              final c2 = _baaHex(b['color2']?.toString(), const Color(0xFF7C3AED));
              final (String stLabel, Color stColor, IconData stIcon) = switch (st) {
                'active' => ('فعال و لایو', const Color(0xFF10B981), Icons.verified_rounded),
                'pending_review' => ('در انتظار تأیید', const Color(0xFF0EA5E9), Icons.hourglass_top_rounded),
                'payment_review' => ('در انتظار تأیید فیش', const Color(0xFFF59E0B), Icons.receipt_long_rounded),
                'expired' => ('منقضی شده', const Color(0xFF64748B), Icons.timer_off_rounded),
                'rejected' => ('رد شده', const Color(0xFFEF4444), Icons.gpp_bad_rounded),
                _ => (st, Colors.grey, Icons.info_outline_rounded),
              };
              final mediaUrl = '${b['media_url'] ?? ''}'.trim();
              final mediaType = '${b['media_type'] ?? 'none'}';
              final price = int.tryParse('${o['price'] ?? 0}') ?? 0;
              final rejectReason = '${o['reject_reason'] ?? ''}'.trim();
              final receiptUrl = '${o['receipt_url'] ?? ''}'.trim();

              return Container(
                margin: const EdgeInsets.only(bottom: 13),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: stColor.withValues(alpha: 0.42), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: stColor.withValues(alpha: isDark ? 0.12 : 0.07),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 3.5,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [stColor, stColor.withValues(alpha: 0.3)]),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: innerBg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: lineCol),
                                ),
                                child: Text(
                                  '${o['code'] ?? '—'}',
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 10.2, fontWeight: FontWeight.w800, color: ink),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${o['user_name'] ?? 'کاربر'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w900, color: ink),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: stColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: stColor.withValues(alpha: 0.42)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(stIcon, size: 12.5, color: stColor),
                                    const SizedBox(width: 4),
                                    Text(stLabel, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w900, color: stColor)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          // Live Banner Preview
                          Container(
                            height: 92,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [c1, c2]),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                            ),
                            child: Stack(
                              children: [
                                if (mediaUrl.isNotEmpty && mediaType != 'none')
                                  KaraBannerMediaLayer(
                                    url: context.read<AppProvider>().resolveMediaUrl(mediaUrl),
                                    mediaType: mediaType,
                                    fitMode: '${b['media_fit'] ?? 'smart_cover'}',
                                    animMode: 'none',
                                    opacity: (num.tryParse('${b['media_opacity'] ?? 0.88}') ?? 0.88).toDouble(),
                                    progress: 0,
                                  ),
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if ('${b['badge'] ?? ''}'.trim().isNotEmpty)
                                        Container(
                                          margin: const EdgeInsets.only(bottom: 4),
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                                          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)),
                                          child: Text('${b['badge']}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 8.8, fontWeight: FontWeight.w800)),
                                        ),
                                      Text('${b['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w900)),
                                      if ('${b['subtitle'] ?? ''}'.isNotEmpty)
                                        Text('${b['subtitle']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10.2)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Framed Details Box
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: innerBg,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: lineCol),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('پلن انتخابی:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: subInk)),
                                    Text('${o['plan_title'] ?? '—'}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w900, color: ink)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('مبلغ پرداختی:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: subInk)),
                                    Text('${faFormatInt(price)} تومان', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w900, color: Color(0xFF8B5CF6))),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('روش پرداخت / تماس:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: subInk)),
                                    Text(
                                      '${o['payment_method'] == 'card' ? 'کارت‌به‌کارت' : 'کیف‌پول'}${('${o['user_phone'] ?? ''}'.trim().isNotEmpty) ? ' • ${o['user_phone']}' : ''}',
                                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: ink),
                                    ),
                                  ],
                                ),
                                if (receiptUrl.isNotEmpty) ...[
                                  Divider(height: 12, color: lineCol),
                                  Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          context.read<AppProvider>().resolveMediaUrl(receiptUrl),
                                          width: 44,
                                          height: 44,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => const Icon(Icons.receipt_long_rounded, size: 22),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text('تصویر فیش واریزی پیوست شده است', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w800, color: const Color(0xFFF59E0B))),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),

                          if (st == 'rejected' && rejectReason.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444).withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.info_outline_rounded, size: 15, color: Color(0xFFEF4444)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text('دلیل رد: $rejectReason', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: Color(0xFFEF4444), fontWeight: FontWeight.w700)),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          if (st == 'pending_review' || st == 'payment_review' || st == 'active') ...[
                            const SizedBox(height: 11),
                            Row(
                              children: [
                                if (st == 'pending_review' || st == 'payment_review')
                                  Expanded(
                                    flex: 2,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF10B981),
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                      onPressed: () => _approve(o),
                                      icon: const Icon(Icons.verified_rounded, size: 17),
                                      label: Text(
                                        st == 'payment_review' ? 'تأیید فیش و انتشار' : 'تأیید و انتشار فوری',
                                        style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900),
                                      ),
                                    ),
                                  ),
                                if (st == 'pending_review' || st == 'payment_review') const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFEF4444),
                                      side: const BorderSide(color: Color(0xFFEF4444)),
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    onPressed: () => _reject(o),
                                    icon: const Icon(Icons.gpp_bad_rounded, size: 17),
                                    label: const Text('رد تبلیغ', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _orderKpi({
    required Color cardBg,
    required Color ink,
    required Color subInk,
    required IconData icon,
    required Color accent,
    required String label,
    required String value,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Column(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: accent, size: 16),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w900, color: ink),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.0, color: subInk, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class KaraBannerAdPlansPanel extends StatefulWidget {
  const KaraBannerAdPlansPanel({super.key});

  @override
  State<KaraBannerAdPlansPanel> createState() => _KaraBannerAdPlansPanelState();
}

class _KaraBannerAdPlansPanelState extends State<KaraBannerAdPlansPanel> {
  bool _loading = true;
  bool _enabled = true;
  bool _autoApprove = false;
  List<Map<String, dynamic>> _plans = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/banner-ads/plans');
      if (!mounted) return;
      final raw = (res['items'] as List?) ?? const [];
      setState(() {
        _enabled = res['enabled'] != false;
        _autoApprove = res['auto_approve'] == true;
        _plans = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      });
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در دریافت پلن‌ها: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSettings({bool? enabled, bool? autoApprove}) async {
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/banner-ads/plans/settings', {
        if (enabled != null) 'enabled': enabled,
        if (autoApprove != null) 'auto_approve': autoApprove,
      });
      if (!mounted) return;
      setState(() {
        _enabled = res['enabled'] != false;
        _autoApprove = res['auto_approve'] == true;
      });
      karaToast(context, 'تنظیمات ذخیره شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'خطا: $e', error: true);
    }
  }

  Future<void> _deletePlan(Map<String, dynamic> p) async {
    final isDark = KaraColors.of(context).isDark;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'حذف پلن تبلیغاتی',
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.2, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                ),
              ),
            ],
          ),
          content: Text(
            'آیا از حذف پلن «${p['title'] ?? ''}» مطمئن هستید؟ این عمل قابل بازگشت نیست.',
            style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, height: 1.6, color: isDark ? Colors.white70 : const Color(0xFF475569)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('انصراف', style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white60 : const Color(0xFF64748B))),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('بله، حذف شود', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.post('/api/admin/banner-ads/plans/${p['id']}/delete', {});
      await _load();
      if (mounted) karaToast(context, 'پلن حذف شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در حذف: $e', error: true);
    }
  }

  Future<void> _togglePlanActive(Map<String, dynamic> p, bool nextActive) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/banner-ads/plans', {
        'id': p['id'],
        'title': '${p['title'] ?? ''}',
        'description': '${p['description'] ?? ''}',
        'badge': '${p['badge'] ?? ''}',
        'duration_unit': '${p['duration_unit'] ?? 'days'}',
        'duration_value': int.tryParse('${p['duration_value'] ?? 1}') ?? 1,
        'price': int.tryParse('${p['price'] ?? 0}') ?? 0,
        'allow_video': p['allow_video'] != false,
        'active': nextActive,
        'sort_order': p['sort_order'] ?? 0,
      });
      await _load();
      if (mounted) karaToast(context, nextActive ? 'پلن فعال شد ✓' : 'پلن غیرفعال شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در تغییر وضعیت: $e', error: true);
    }
  }

  Color _planAccent(String unit, int value) {
    final days = unit == 'months' ? value * 30 : value;
    if (days >= 90) return const Color(0xFF10B981);
    if (days >= 30) return const Color(0xFF7C3AED);
    if (days >= 7) return const Color(0xFFFF6B00);
    return const Color(0xFF0EA5E9);
  }

  int _totalDays(String unit, int value) => (unit == 'months' ? value * 30 : value).clamp(1, 3650);

  Future<void> _openPlanEditor([Map<String, dynamic>? initial]) async {
    final initPrice = int.tryParse('${initial?['price'] ?? 0}') ?? 0;
    final titleCtrl = TextEditingController(text: '${initial?['title'] ?? ''}');
    final descCtrl = TextEditingController(text: '${initial?['description'] ?? ''}');
    final badgeCtrl = TextEditingController(text: '${initial?['badge'] ?? ''}');
    final valCtrl = TextEditingController(text: '${initial?['duration_value'] ?? 7}');
    final priceCtrl = TextEditingController(text: initPrice > 0 ? _fmtComma(initPrice) : '');
    String unit = '${initial?['duration_unit'] ?? 'days'}';
    bool allowVideo = initial?['allow_video'] != false;
    bool active = initial?['active'] != false;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final isDark = KaraColors.of(ctx).isDark;
          final sheetBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
          final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
          final lineCol = isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0);
          final ink = isDark ? Colors.white : const Color(0xFF0F172A);
          final subInk = isDark ? Colors.white.withValues(alpha: 0.62) : const Color(0xFF64748B);

          final dVal = (int.tryParse(valCtrl.text.trim()) ?? 1).clamp(1, 365);
          final days = _totalDays(unit, dVal);
          final rawPrice = int.tryParse(priceCtrl.text.replaceAll(',', '').trim()) ?? 0;
          final dailyRate = rawPrice > 0 ? (rawPrice / days).round() : 0;
          final accent = _planAccent(unit, dVal);
          final presets = unit == 'months' ? const [1, 2, 3, 6] : const [1, 3, 7, 14];

          return Directionality(
            textDirection: TextDirection.rtl,
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.92),
              padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(top: BorderSide(color: lineCol)),
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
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
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [accent, Color.lerp(accent, const Color(0xFF1E1B4B), 0.3)!]),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(initial == null ? Icons.add_card_rounded : Icons.edit_note_rounded, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                initial == null ? 'افزودن پلن تبلیغاتی جدید' : 'ویرایش پلن تبلیغاتی',
                                style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 14.5, fontWeight: FontWeight.w900),
                              ),
                              Text(
                                'تنظیم مدت نمایش، تعرفه با ویرگول‌گذاری خودکار و مجوز رسانه',
                                style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.2),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(Icons.close_rounded, color: subInk, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Live Plan Card Preview
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [accent.withValues(alpha: isDark ? 0.24 : 0.14), cardBg],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(13),
                              boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 3))],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(faFormatInt(dVal), style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900, height: 1.0)),
                                Text(unit == 'months' ? 'ماه' : 'روز', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        titleCtrl.text.trim().isEmpty ? 'عنوان پلن تبلیغاتی' : titleCtrl.text.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.6, fontWeight: FontWeight.w900),
                                      ),
                                    ),
                                    if (badgeCtrl.text.trim().isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(99)),
                                        child: Text(badgeCtrl.text.trim(), style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 8.8, fontWeight: FontWeight.w800)),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${faFormatInt(rawPrice)} تومان • ${allowVideo ? 'عکس + ویدیو' : 'فقط عکس'}${dailyRate > 0 ? ' • روزی ~${faFormatInt(dailyRate)} ت' : ''}',
                                  style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.2, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Section 1: Identity
                    _editorSection(
                      cardBg: cardBg,
                      lineCol: lineCol,
                      title: 'اطلاعات و معرفی پلن',
                      icon: Icons.badge_rounded,
                      accent: accent,
                      child: Column(
                        children: [
                          _inp(titleCtrl, 'عنوان پلن (مثلاً تبلیغ ۱ ماهه)', isDark: isDark, onChanged: (_) => setS(() {})),
                          const SizedBox(height: 8),
                          _inp(descCtrl, 'توضیحات کوتاه نمایشی برای کاربر', isDark: isDark, maxLines: 2, onChanged: (_) => setS(() {})),
                          const SizedBox(height: 8),
                          _inp(badgeCtrl, 'برچسب ویژه (مثلاً پیشنهادی، محبوب، ویژه برند)', isDark: isDark, onChanged: (_) => setS(() {})),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Section 2: Duration & Pricing
                    _editorSection(
                      cardBg: cardBg,
                      lineCol: lineCol,
                      title: 'مدت نمایش و تعرفه (ویرگول‌گذاری خودکار)',
                      icon: Icons.payments_rounded,
                      accent: const Color(0xFF10B981),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _inp(
                                  valCtrl,
                                  'مدت (عدد)',
                                  isDark: isDark,
                                  num: true,
                                  onChanged: (_) => setS(() {}),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('روزانه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                                selected: unit == 'days',
                                selectedColor: accent.withValues(alpha: 0.22),
                                onSelected: (_) => setS(() => unit = 'days'),
                              ),
                              const SizedBox(width: 6),
                              ChoiceChip(
                                label: const Text('ماهه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                                selected: unit == 'months',
                                selectedColor: accent.withValues(alpha: 0.22),
                                onSelected: (_) => setS(() => unit = 'months'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: presets
                                .map((pv) => ActionChip(
                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                      label: Text(
                                        '${faFormatInt(pv)} ${unit == 'months' ? 'ماه' : 'روز'}',
                                        style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700),
                                      ),
                                      onPressed: () {
                                        valCtrl.text = '$pv';
                                        setS(() {});
                                      },
                                    ))
                                .toList(),
                          ),
                          const SizedBox(height: 10),
                          _inp(
                            priceCtrl,
                            'مبلغ پلن (تومان)',
                            isDark: isDark,
                            num: true,
                            comma: true,
                            onChanged: (_) => setS(() {}),
                          ),
                          if (dailyRate > 0) ...[
                            const SizedBox(height: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.14 : 0.09),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('هزینه هر روز نمایش:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: isDark ? const Color(0xFFA7F3D0) : const Color(0xFF065F46), fontWeight: FontWeight.w700)),
                                  Text('${faFormatInt(dailyRate)} تومان / روز (${faFormatInt(days)} روز)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857), fontWeight: FontWeight.w900)),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Section 3: Permissions
                    _editorSection(
                      cardBg: cardBg,
                      lineCol: lineCol,
                      title: 'مجوز رسانه و وضعیت نمایش',
                      icon: Icons.tune_rounded,
                      accent: const Color(0xFF7C3AED),
                      child: Column(
                        children: [
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            activeColor: const Color(0xFF7C3AED),
                            title: Text('اجازه آپلود ویدیو در این پلن', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
                            subtitle: Text('اگر خاموش باشد، کاربر فقط تصویر بنر می‌تواند آپلود کند', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.8)),
                            value: allowVideo,
                            onChanged: (v) => setS(() => allowVideo = v),
                          ),
                          Divider(height: 10, color: lineCol),
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            activeColor: const Color(0xFF10B981),
                            title: Text('پلن فعال و قابل خرید', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
                            subtitle: Text('نمایش این پلن در بخش ثبت تبلیغات کاربران', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.8)),
                            value: active,
                            onChanged: (v) => setS(() => active = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: saving
                            ? null
                            : () async {
                                if (titleCtrl.text.trim().isEmpty) {
                                  karaToast(ctx, 'عنوان پلن را وارد کنید.', error: true);
                                  return;
                                }
                                setS(() => saving = true);
                                try {
                                  await context.read<AppProvider>().api.post('/api/admin/banner-ads/plans', {
                                    if (initial?['id'] != null) 'id': initial!['id'],
                                    'title': titleCtrl.text.trim(),
                                    'description': descCtrl.text.trim(),
                                    'badge': badgeCtrl.text.trim(),
                                    'duration_unit': unit,
                                    'duration_value': int.tryParse(valCtrl.text.trim()) ?? 1,
                                    'price': int.tryParse(priceCtrl.text.replaceAll(',', '').trim()) ?? 0,
                                    'allow_video': allowVideo,
                                    'active': active,
                                    'sort_order': initial?['sort_order'] ?? _plans.length,
                                  });
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  await _load();
                                  if (mounted) karaToast(context, 'پلن با موفقیت ذخیره شد ✓');
                                } catch (e) {
                                  if (mounted) karaToast(context, 'خطا در ذخیره: $e', error: true);
                                } finally {
                                  if (ctx.mounted) setS(() => saving = false);
                                }
                              },
                        icon: saving
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.check_circle_rounded, size: 19),
                        label: Text(
                          saving ? 'در حال ذخیره...' : (initial == null ? 'ثبت و انتشار پلن' : 'ذخیره تغییرات پلن'),
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _editorSection({
    required Color cardBg,
    required Color lineCol,
    required String title,
    required IconData icon,
    required Color accent,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: lineCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 16),
              const SizedBox(width: 6),
              Text(title, style: TextStyle(fontFamily: 'Shabnam', color: accent, fontSize: 11.2, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 9),
          child,
        ],
      ),
    );
  }

  String _fmtComma(int v) {
    final s = v.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  Widget _inp(
    TextEditingController c,
    String label, {
    bool isDark = true,
    bool num = false,
    bool comma = false,
    int maxLines = 1,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: c,
      onChanged: onChanged,
      maxLines: maxLines,
      keyboardType: num ? TextInputType.number : TextInputType.text,
      inputFormatters: comma ? [_BaaCommaFormatter()] : null,
      textDirection: comma ? TextDirection.ltr : null,
      style: TextStyle(
        fontFamily: comma ? 'Poppins' : 'Shabnam',
        color: isDark ? Colors.white : const Color(0xFF0F172A),
        fontSize: 12.4,
        fontWeight: comma ? FontWeight.w700 : FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white60 : const Color(0xFF64748B), fontSize: 11),
        filled: true,
        fillColor: isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = KaraColors.of(context).isDark;
    final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
    final innerBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
    final lineCol = isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0);
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final subInk = isDark ? Colors.white.withValues(alpha: 0.62) : const Color(0xFF64748B);

    final activePlans = _plans.where((p) => p['active'] != false).toList();
    final avgDaily = activePlans.isEmpty
        ? 0
        : (activePlans.fold<double>(0, (sum, p) {
              final u = '${p['duration_unit'] ?? 'days'}';
              final dv = int.tryParse('${p['duration_value'] ?? 1}') ?? 1;
              final pr = int.tryParse('${p['price'] ?? 0}') ?? 0;
              return sum + (pr / _totalDays(u, dv));
            }) /
            activePlans.length)
            .round();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
        children: [
          // 1. Smart KPI Summary Strip
          Row(
            children: [
              _kpiBox(
                cardBg: cardBg,
                lineCol: lineCol,
                ink: ink,
                subInk: subInk,
                icon: Icons.layers_rounded,
                accent: const Color(0xFF7C3AED),
                label: 'پلن‌های فعال',
                value: '${faFormatInt(activePlans.length)} / ${faFormatInt(_plans.length)}',
              ),
              const SizedBox(width: 8),
              _kpiBox(
                cardBg: cardBg,
                lineCol: lineCol,
                ink: ink,
                subInk: subInk,
                icon: Icons.trending_up_rounded,
                accent: const Color(0xFF10B981),
                label: 'میانگین روزانه',
                value: avgDaily > 0 ? '${faFormatInt(avgDaily)} ت' : '—',
              ),
              const SizedBox(width: 8),
              _kpiBox(
                cardBg: cardBg,
                lineCol: lineCol,
                ink: ink,
                subInk: subInk,
                icon: _autoApprove ? Icons.bolt_rounded : Icons.verified_user_rounded,
                accent: _autoApprove ? const Color(0xFF0EA5E9) : const Color(0xFFF59E0B),
                label: 'نحوه انتشار',
                value: _autoApprove ? 'خودکار' : 'تأیید ادمین',
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 2. Smart Settings Card
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: lineCol),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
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
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B00).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(Icons.settings_suggest_rounded, color: Color(0xFFFF6B00), size: 17),
                    ),
                    const SizedBox(width: 8),
                    Text('تنظیمات کلیدی تبلیغات کاربران', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900, color: ink)),
                  ],
                ),
                const SizedBox(height: 10),
                _settingTile(
                  innerBg: innerBg,
                  lineCol: lineCol,
                  ink: ink,
                  subInk: subInk,
                  icon: Icons.campaign_rounded,
                  accent: const Color(0xFFFF6B00),
                  title: 'فعال بودن بخش تبلیغات کاربران',
                  subtitle: _enabled ? 'کاربران می‌توانند پلن انتخاب و بنر ثبت کنند' : 'موقتاً برای کاربران مخفی شده است',
                  value: _enabled,
                  onChanged: (v) => _saveSettings(enabled: v),
                ),
                const SizedBox(height: 8),
                _settingTile(
                  innerBg: innerBg,
                  lineCol: lineCol,
                  ink: ink,
                  subInk: subInk,
                  icon: Icons.auto_awesome_rounded,
                  accent: const Color(0xFF0EA5E9),
                  title: 'انتشار خودکار پس از پرداخت',
                  subtitle: _autoApprove ? 'بنر بلافاصله بدون صف تأیید منتشر می‌شود' : 'ابتدا در تب «درخواست کاربران» تأیید می‌کنید',
                  value: _autoApprove,
                  onChanged: (v) => _saveSettings(autoApprove: v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 3. Sleek Gradient Add Plan Button
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF6B00), Color(0xFFEC4899)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF6B00).withValues(alpha: 0.30),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _openPlanEditor(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.add_rounded, color: Colors.white, size: 19),
                      ),
                      const SizedBox(width: 9),
                      const Text(
                        'افزودن پلن روزانه یا ماهه جدید',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Plans List Header
          Row(
            children: [
              Text('فهرست پلن‌های تعریف‌شده', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.4, fontWeight: FontWeight.w900, color: ink)),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '${faFormatInt(_plans.length)} پلن',
                  style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w900, color: Color(0xFF7C3AED)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (_loading)
            const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
          else if (_plans.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: lineCol)),
              child: Column(
                children: [
                  Icon(Icons.inventory_2_outlined, size: 38, color: subInk),
                  const SizedBox(height: 8),
                  Text('هنوز پلن تبلیغاتی ثبت نشده است', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w800, color: ink)),
                  const SizedBox(height: 4),
                  Text('از دکمه بالا اولین پلن روزانه یا ماهه را اضافه کنید.', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: subInk)),
                ],
              ),
            )
          else
            ..._plans.map((p) {
              final unit = '${p['duration_unit'] ?? 'days'}';
              final dval = (int.tryParse('${p['duration_value'] ?? 1}') ?? 1).clamp(1, 365);
              final days = _totalDays(unit, dval);
              final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
              final daily = price > 0 ? (price / days).round() : 0;
              final isActive = p['active'] != false;
              final allowVideo = p['allow_video'] != false;
              final badgeTxt = '${p['badge'] ?? ''}'.trim();
              final descTxt = '${p['description'] ?? ''}'.trim();
              final accent = isActive ? _planAccent(unit, dval) : Colors.grey;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent.withValues(alpha: isActive ? 0.38 : 0.25), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: isActive ? (isDark ? 0.14 : 0.08) : 0.0),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Accent top bar
                    Container(
                      height: 3.5,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [accent, accent.withValues(alpha: 0.35)]),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(13, 12, 13, 11),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Duration tile
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [accent, Color.lerp(accent, const Color(0xFF0F172A), 0.22)!],
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 3))],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      faFormatInt(dval),
                                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white, height: 1.0),
                                    ),
                                    Text(
                                      unit == 'months' ? 'ماه' : 'روز',
                                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w700, color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          '${p['title'] ?? ''}',
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.4, fontWeight: FontWeight.w900, color: ink),
                                        ),
                                        if (badgeTxt.isNotEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: accent.withValues(alpha: 0.14),
                                              borderRadius: BorderRadius.circular(99),
                                              border: Border.all(color: accent.withValues(alpha: 0.35)),
                                            ),
                                            child: Text(badgeTxt, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w900, color: accent)),
                                          ),
                                      ],
                                    ),
                                    if (descTxt.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(descTxt, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: subInk)),
                                    ],
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 5,
                                      children: [
                                        _specChip(
                                          isDark: isDark,
                                          icon: Icons.schedule_rounded,
                                          color: const Color(0xFF0EA5E9),
                                          text: '${faFormatInt(days)} روز نمایش',
                                        ),
                                        _specChip(
                                          isDark: isDark,
                                          icon: allowVideo ? Icons.perm_media_rounded : Icons.image_rounded,
                                          color: allowVideo ? const Color(0xFF8B5CF6) : const Color(0xFF64748B),
                                          text: allowVideo ? 'عکس + ویدیو' : 'فقط عکس',
                                        ),
                                        if (daily > 0)
                                          _specChip(
                                            isDark: isDark,
                                            icon: Icons.calculate_rounded,
                                            color: const Color(0xFF10B981),
                                            text: 'روزی ~${faFormatInt(daily)} ت',
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: (isActive ? const Color(0xFF10B981) : Colors.grey).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: (isActive ? const Color(0xFF10B981) : Colors.grey).withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  isActive ? 'فعال' : 'غیرفعال',
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    fontSize: 9.2,
                                    fontWeight: FontWeight.w900,
                                    color: isActive ? const Color(0xFF059669) : Colors.grey,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 11),

                          // Price & Actions Bar
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: innerBg,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: lineCol),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('تعرفه پلن', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, color: subInk, fontWeight: FontWeight.w700)),
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Text(
                                            price == 0 ? 'رایگان' : faFormatInt(price),
                                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: ink),
                                          ),
                                          if (price > 0) ...[
                                            const SizedBox(width: 4),
                                            Text('تومان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: subInk, fontWeight: FontWeight.w700)),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => _togglePlanActive(p, !isActive),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6.5),
                                    decoration: BoxDecoration(
                                      color: (isActive ? const Color(0xFFF59E0B) : const Color(0xFF10B981)).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: (isActive ? const Color(0xFFF59E0B) : const Color(0xFF10B981)).withValues(alpha: 0.4)),
                                    ),
                                    child: Icon(
                                      isActive ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                      size: 16,
                                      color: isActive ? const Color(0xFFD97706) : const Color(0xFF059669),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => _openPlanEditor(p),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.35)),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.edit_rounded, color: Color(0xFF0284C7), size: 15),
                                        SizedBox(width: 4),
                                        Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w800, color: Color(0xFF0284C7))),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => _deletePlan(p),
                                  child: Container(
                                    padding: const EdgeInsets.all(6.5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
                                    ),
                                    child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 16),
                                  ),
                                ),
                              ],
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
      ),
    );
  }

  Widget _kpiBox({
    required Color cardBg,
    required Color lineCol,
    required Color ink,
    required Color subInk,
    required IconData icon,
    required Color accent,
    required String label,
    required String value,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Column(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: accent, size: 16),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w900, color: ink),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.0, color: subInk, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _settingTile({
    required Color innerBg,
    required Color lineCol,
    required Color ink,
    required Color subInk,
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: innerBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: value ? accent.withValues(alpha: 0.35) : lineCol),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: (value ? accent : subInk).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: value ? accent : subInk, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, fontWeight: FontWeight.w800, color: ink)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: subInk)),
              ],
            ),
          ),
          Switch(
            value: value,
            activeColor: accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _specChip({
    required bool isDark,
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.4, fontWeight: FontWeight.w800, color: isDark ? Colors.white : color),
          ),
        ],
      ),
    );
  }
}

class _BaaCommaFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(text: formatted, selection: TextSelection.collapsed(offset: formatted.length));
  }
}
