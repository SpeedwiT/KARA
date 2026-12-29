import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_dest_card_box.dart';
import '../../widgets/kara_kit.dart';
import '../../widgets/kara_saved_card_picker.dart';
import '../vpn/vpn_screen.dart';

/// Unified, luxury "سرویس‌ها و سفارش‌های من" hub displaying ALL user items:
/// VPN services, Kara Pay marketplace orders, Stay bookings, and Classified ads.
class MyServicesScreen extends StatefulWidget {
  const MyServicesScreen({super.key});

  @override
  State<MyServicesScreen> createState() => _MyServicesScreenState();
}

class _MyServicesScreenState extends State<MyServicesScreen> {
  bool _loading = true;
  String _filter = 'all'; // all | vpn | shop | stay | ad

  List<Map<String, dynamic>> _vpnServices = [];
  List<Map<String, dynamic>> _shopOrders = [];
  List<Map<String, dynamic>> _stayBookings = [];
  List<Map<String, dynamic>> _myAds = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final api = context.read<AppProvider>().api;
    final vpnList = <Map<String, dynamic>>[];
    final shopList = <Map<String, dynamic>>[];
    final stayList = <Map<String, dynamic>>[];
    final adList = <Map<String, dynamic>>[];

    await Future.wait([
      // 1. VPN services
      (() async {
        try {
          final res = await api.get('/api/vpn/subscription');
          final raw = (res['items'] as List?) ?? (res['services'] as List?) ?? const [];
          for (final e in raw) {
            if (e is Map) {
              final m = Map<String, dynamic>.from(e);
              if ('${m['status'] ?? ''}'.toLowerCase() != 'cancelled') {
                vpnList.add(m);
              }
            }
          }
        } catch (_) {}
      })(),
      // 2. Kara Pay orders + legacy shop orders
      (() async {
        final seen = <String>{};
        for (final ep in ['/api/shop/karapay-orders', '/api/shop/my-orders']) {
          try {
            final res = await api.get(ep);
            final raw = (res['items'] as List?) ?? (res['orders'] as List?) ?? const [];
            for (final e in raw) {
              if (e is Map) {
                final m = Map<String, dynamic>.from(e);
                final key = '${m['code'] ?? m['id'] ?? ''}';
                if (key.isEmpty || seen.add(key)) {
                  shopList.add(m);
                }
              }
            }
          } catch (_) {}
        }
      })(),
      // 3. Stay bookings
      (() async {
        try {
          final res = await api.get('/api/hotels/bookings');
          final raw = (res['items'] as List?) ?? (res['bookings'] as List?) ?? const [];
          for (final e in raw) {
            if (e is Map) stayList.add(Map<String, dynamic>.from(e));
          }
        } catch (_) {}
      })(),
      // 4. Classified ads
      (() async {
        try {
          final res = await api.get('/api/classifieds?mine=true');
          final raw = (res['items'] as List?) ?? const [];
          for (final e in raw) {
            if (e is Map) adList.add(Map<String, dynamic>.from(e));
          }
        } catch (_) {}
      })(),
    ]);

    if (!mounted) return;
    setState(() {
      _vpnServices = vpnList;
      _shopOrders = shopList;
      _stayBookings = stayList;
      _myAds = adList;
      _loading = false;
    });
  }

  int get _totalCount =>
      _vpnServices.length + _shopOrders.length + _stayBookings.length + _myAds.length;

  int get _activeCount {
    final vpnActive = _vpnServices.where((e) => '${e['status'] ?? ''}'.toLowerCase() == 'active').length;
    final shopActive = _shopOrders.where((e) {
      final st = '${e['status'] ?? ''}'.toLowerCase();
      return st != 'cancelled' && st != 'rejected' && st != 'failed';
    }).length;
    final stayActive = _stayBookings.where((e) {
      final st = '${e['status'] ?? ''}'.toLowerCase();
      return st == 'confirmed' || st == 'approved' || st == 'pending' || st == 'awaiting_host';
    }).length;
    final adActive = _myAds.where((e) => '${e['status'] ?? ''}'.toLowerCase() == 'approved' && e['is_expired'] != true).length;
    return vpnActive + shopActive + stayActive + adActive;
  }

  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    karaToast(context, '$label کپی شد.');
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final vpnEnabled = context.watch<AppProvider>().vpnEnabled;

    final tabs = <({String id, String label, IconData icon, Color color, int count})>[
      (id: 'all', label: 'همه', icon: Icons.dashboard_rounded, color: const Color(0xFFFF6B00), count: _totalCount),
      if (vpnEnabled || _vpnServices.isNotEmpty)
        (
          id: 'vpn',
          label: vpnEnabled ? 'قندشکن' : 'سرویس‌های فعال',
          icon: vpnEnabled ? Icons.shield_rounded : Icons.inventory_2_rounded,
          color: const Color(0xFF3B82F6),
          count: _vpnServices.length,
        ),
      (id: 'shop', label: 'کارا پی', icon: Icons.shopping_bag_rounded, color: const Color(0xFFF43F5E), count: _shopOrders.length),
      (id: 'stay', label: 'اقامتگاه‌ها', icon: Icons.villa_rounded, color: const Color(0xFF8B5CF6), count: _stayBookings.length),
      (id: 'ad', label: 'آگهی‌ها', icon: Icons.storefront_rounded, color: const Color(0xFF10B981), count: _myAds.length),
    ];

    final cards = <Widget>[];
    if (_filter == 'all' || _filter == 'vpn') {
      for (final s in _vpnServices) {
        cards.add(_buildVpnCard(c, s));
      }
    }
    if (_filter == 'all' || _filter == 'shop') {
      for (final o in _shopOrders) {
        cards.add(_buildShopOrderCard(c, o));
      }
    }
    if (_filter == 'all' || _filter == 'stay') {
      for (final b in _stayBookings) {
        cards.add(_buildStayCard(c, b));
      }
    }
    if (_filter == 'all' || _filter == 'ad') {
      for (final a in _myAds) {
        cards.add(_buildAdCard(c, a));
      }
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: AppBar(
          backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          centerTitle: true,
          leading: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.arrow_forward_rounded, color: c.textPrimary),
          ),
          title: Text(
            'سرویس‌ها و سفارش‌های من',
            style: TextStyle(fontFamily: 'Shabnam', fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary),
          ),
          actions: [
            IconButton(
              tooltip: 'بروزرسانی',
              onPressed: _loadAll,
              icon: Icon(Icons.refresh_rounded, color: c.primary),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _loadAll,
          color: c.primary,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
            children: [
              // Hero Summary Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF2563EB)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(color: const Color(0xFF1D4ED8).withValues(alpha: 0.34), blurRadius: 20, offset: const Offset(0, 8)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                          ),
                          child: const Icon(Icons.inventory_2_rounded, color: Colors.white, size: 25),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'مرکز هوشمند خدمات کارا',
                                style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'تمامی سرویس‌ها، خریدها، رزروها و آگهی‌های شما یک‌جا',
                                style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.8), fontSize: 10.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _heroKpi('کل موارد', faFormatInt(_totalCount), Colors.white),
                        const SizedBox(width: 8),
                        _heroKpi('فعال', faFormatInt(_activeCount), const Color(0xFF6EE7B7)),
                        const SizedBox(width: 8),
                        _heroKpi('کارا پی', faFormatInt(_shopOrders.length), const Color(0xFFFDA4AF)),
                        const SizedBox(width: 8),
                        _heroKpi('رزروها', faFormatInt(_stayBookings.length), const Color(0xFFC4B5FD)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Smart Animated Category Grid Dock (zero clipping, crisp & luxury)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.cardBorder),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05), blurRadius: 14, offset: const Offset(0, 4)),
                  ],
                ),
                child: Column(
                  children: [
                    // Compact sleek header with "همه" toggle pill
                    Builder(builder: (context) {
                      final allTab = tabs.first;
                      final isAll = _filter == allTab.id;
                      return Row(
                        children: [
                          Icon(Icons.filter_list_rounded, size: 17, color: c.primary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'فیلتر هوشمند سرویس‌ها',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900, color: c.textPrimary),
                            ),
                          ),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(99),
                              onTap: () {
                                if (_filter == allTab.id) return;
                                HapticFeedback.selectionClick();
                                setState(() => _filter = allTab.id);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  gradient: isAll
                                      ? const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFEA580C)])
                                      : null,
                                  color: isAll ? null : c.surface,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: isAll ? const Color(0xFFFF6B00) : c.cardBorder),
                                  boxShadow: isAll
                                      ? [BoxShadow(color: const Color(0xFFFF6B00).withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 2))]
                                      : const [],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'همه',
                                      style: TextStyle(
                                        fontFamily: 'Shabnam',
                                        fontSize: 10.6,
                                        fontWeight: FontWeight.w800,
                                        color: isAll ? Colors.white : c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: isAll ? Colors.white.withValues(alpha: 0.25) : const Color(0xFFFF6B00).withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        faFormatInt(allTab.count),
                                        style: TextStyle(
                                          fontFamily: 'Shabnam',
                                          fontSize: 9.6,
                                          fontWeight: FontWeight.w900,
                                          color: isAll ? Colors.white : const Color(0xFFFF6B00),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                    const SizedBox(height: 10),
                    // Balanced 4-column squircle dock (zero clipping, compact height!)
                    Row(
                      children: [
                        for (int i = 1; i < tabs.length; i++) ...[
                          if (i > 1) const SizedBox(width: 7),
                          Expanded(
                            child: Builder(builder: (context) {
                              final t = tabs[i];
                              final isSel = _filter == t.id;
                              final hasItems = t.count > 0;
                              return Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _filter = isSel ? 'all' : t.id);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutCubic,
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
                                    decoration: BoxDecoration(
                                      gradient: isSel
                                          ? LinearGradient(
                                              begin: Alignment.topRight,
                                              end: Alignment.bottomLeft,
                                              colors: [t.color, t.color.withValues(alpha: 0.78)],
                                            )
                                          : null,
                                      color: isSel ? null : c.surface,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isSel
                                            ? t.color
                                            : (hasItems ? t.color.withValues(alpha: 0.30) : c.cardBorder),
                                        width: isSel ? 1.25 : 0.95,
                                      ),
                                      boxShadow: isSel
                                          ? [BoxShadow(color: t.color.withValues(alpha: 0.32), blurRadius: 10, offset: const Offset(0, 3))]
                                          : const [],
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: isSel
                                                    ? Colors.white.withValues(alpha: 0.22)
                                                    : t.color.withValues(alpha: 0.13),
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Icon(t.icon, size: 18, color: isSel ? Colors.white : t.color),
                                            ),
                                            Positioned(
                                              top: -5,
                                              left: -7,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: isSel
                                                      ? Colors.white
                                                      : (hasItems ? t.color : c.cardBorder),
                                                  borderRadius: BorderRadius.circular(99),
                                                ),
                                                child: Text(
                                                  faFormatInt(t.count),
                                                  style: TextStyle(
                                                    fontFamily: 'Shabnam',
                                                    fontSize: 8.8,
                                                    fontWeight: FontWeight.w900,
                                                    color: isSel ? t.color : (hasItems ? Colors.white : c.textSecondary),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            t.label,
                                            maxLines: 1,
                                            style: TextStyle(
                                              fontFamily: 'Shabnam',
                                              fontSize: 10.2,
                                              fontWeight: FontWeight.w800,
                                              color: isSel ? Colors.white : c.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 56),
                  child: Center(child: CircularProgressIndicator(color: c.primary)),
                )
              else if (cards.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.inbox_rounded, size: 46, color: c.textSecondary.withValues(alpha: 0.5)),
                      const SizedBox(height: 10),
                      Text(
                        'موردی در این بخش ثبت نشده است',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'پس از خرید محصول، فعال‌سازی سرویس یا ثبت رزرو و آگهی، جزئیات آن اینجا نمایش داده می‌شود.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, color: c.textSecondary, height: 1.5),
                      ),
                    ],
                  ),
                )
              else
                ...cards,
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroKpi(String label, String value, Color valColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontFamily: 'Shabnam', color: valColor, fontSize: 15.5, fontWeight: FontWeight.w900)),
            const SizedBox(height: 1),
            Text(label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 9.8)),
          ],
        ),
      ),
    );
  }

  Widget _buildVpnCard(KaraColors c, Map<String, dynamic> s) {
    final st = '${s['status'] ?? ''}'.toLowerCase();
    final isActive = st == 'active';
    final stColor = isActive ? const Color(0xFF10B981) : (st == 'pending' ? const Color(0xFFF59E0B) : const Color(0xFFEF4444));
    final stLabel = isActive ? 'فعال' : (st == 'pending' ? 'در انتظار' : 'منقضی / غیرفعال');
    final title = '${s['title'] ?? s['plan_name'] ?? 'سرویس قندشکن'}';
    final username = '${s['username'] ?? s['code'] ?? ''}'.trim();
    final rawProtos = s['protocols'];
    final proto = rawProtos is List && rawProtos.isNotEmpty
        ? rawProtos.map((e) => '$e'.toUpperCase()).join(' • ')
        : '${s['protocol'] ?? 'VPN'}'.toUpperCase();
    final remDays = num.tryParse('${s['remaining_days'] ?? ''}')?.toInt();
    final usedGb = (num.tryParse('${s['used_gb'] ?? 0}') ?? 0).toDouble();
    final limitGb = (num.tryParse('${s['data_limit_gb'] ?? 0}') ?? 0).toDouble();
    final ratio = limitGb > 0 ? (usedGb / limitGb).clamp(0.0, 1.0) : 0.0;
    final expires = '${s['expires_jalali'] ?? ''}'.trim();

    return _itemCardShell(
      c: c,
      accent: const Color(0xFF3B82F6),
      icon: Icons.shield_rounded,
      category: 'سرویس قندشکن',
      title: title,
      statusLabel: stLabel,
      statusColor: stColor,
      details: [
        if (username.isNotEmpty) _kv(c, 'نام کاربری', username, ltr: true, onCopy: () => _copy(username, 'نام کاربری')),
        _kv(c, 'پروتکل', proto, ltr: true),
        if (limitGb > 0) _kv(c, 'مصرف ترافیک', '${faDigits(usedGb.toStringAsFixed(1))} از ${faDigits(limitGb.toStringAsFixed(0))} GB'),
        if (remDays != null && remDays >= 0) _kv(c, 'اعتبار باقی‌مانده', '${faFormatInt(remDays)} روز', valueColor: remDays <= 3 ? const Color(0xFFEF4444) : const Color(0xFF10B981)),
        if (expires.isNotEmpty) _kv(c, 'تاریخ انقضا', faDigits(expires)),
      ],
      footer: Column(
        children: [
          if (limitGb > 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                backgroundColor: const Color(0xFF3B82F6).withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation<Color>(ratio > 0.85 ? const Color(0xFFEF4444) : const Color(0xFF3B82F6)),
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                final targetId = '${s['id'] ?? s['service_id'] ?? s['username'] ?? s['code'] ?? ''}'.trim();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => VpnScreen(
                      initialServiceId: targetId.isNotEmpty ? targetId : null,
                      initialTab: 1,
                    ),
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF3B82F6),
                side: BorderSide(color: const Color(0xFF3B82F6).withValues(alpha: 0.4)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 9),
              ),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: const Text('مشاهده جزئیات و کانفیگ', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShopOrderCard(KaraColors c, Map<String, dynamic> o) {
    final st = '${o['status'] ?? 'pending'}'.toLowerCase();
    final stColor = (st == 'delivered' || st == 'completed' || st == 'approved' || st == 'paid')
        ? const Color(0xFF10B981)
        : (st == 'cancelled' || st == 'rejected' ? const Color(0xFFEF4444) : const Color(0xFFF59E0B));
    final stLabel = switch (st) {
      'delivered' || 'completed' => 'تحویل‌شده',
      'shipped' => 'ارسال‌شده',
      'processing' || 'preparing' => 'در حال آماده‌سازی',
      'approved' || 'paid' => 'تأییدشده',
      'cancelled' => 'لغوشده',
      'rejected' => 'ردشده',
      _ => 'در انتظار بررسی',
    };
    final code = '${o['code'] ?? o['order_code'] ?? o['id'] ?? ''}'.trim();
    final total = num.tryParse('${o['total'] ?? o['total_amount'] ?? o['amount'] ?? 0}') ?? 0;
    final items = (o['items'] is List) ? (o['items'] as List) : const [];
    final title = items.isNotEmpty && items.first is Map
        ? '${items.first['title'] ?? items.first['name'] ?? 'سفارش کارا پی'}'
        : '${o['title'] ?? o['product_title'] ?? 'سفارش فروشگاه کارا پی'}';
    final tracking = '${o['tracking_code'] ?? o['postal_code'] ?? ''}'.trim();
    final date = '${o['created_jalali'] ?? ''}'.trim();

    return _itemCardShell(
      c: c,
      accent: const Color(0xFFF43F5E),
      icon: Icons.shopping_bag_rounded,
      category: 'سفارش کارا پی',
      title: title,
      statusLabel: stLabel,
      statusColor: stColor,
      details: [
        if (code.isNotEmpty) _kv(c, 'شماره سفارش', code, ltr: true, onCopy: () => _copy(code, 'شماره سفارش')),
        if (items.isNotEmpty) _kv(c, 'تعداد اقلام', '${faFormatInt(items.length)} کالا'),
        if (total > 0) _kv(c, 'مبلغ کل', '${faFormatInt(total)} تومان', valueColor: const Color(0xFF10B981)),
        if (tracking.isNotEmpty) _kv(c, 'کد رهگیری مرسوله', tracking, ltr: true, onCopy: () => _copy(tracking, 'کد رهگیری')),
        if (date.isNotEmpty) _kv(c, 'تاریخ ثبت', faDigits(date)),
      ],
    );
  }

  Future<void> _openStayPaymentSheet(Map<String, dynamic> b) async {
    final bid = int.tryParse('${b['id'] ?? 0}') ?? 0;
    final total = (num.tryParse('${b['total'] ?? b['total_price'] ?? 0}') ?? 0).round();
    final title = '${b['title'] ?? 'اقامتگاه'}';
    final code = '${b['code'] ?? ''}';
    final api = context.read<AppProvider>().api;
    int walletBal = 0;
    List<Map<String, dynamic>> cards = [];
    try {
      final w = await api.get('/api/wallet');
      walletBal = int.tryParse('${w['balance'] ?? 0}') ?? 0;
      cards = ((w['cards'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {}
    if (!mounted) return;

    String method = walletBal >= total ? 'wallet' : (cards.isNotEmpty ? 'card' : 'wallet');
    bool busy = false;
    bool uploading = false;
    Uint8List? receiptBytes;
    String receiptUrl = '';
    final payerCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final c = KaraColors.of(ctx);
          final isDark = c.isDark;
          final lineCol = isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0);
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: lineCol)),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 12),
                  Text('پرداخت و نهایی‌سازی رزرو', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Shabnam', fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                  const SizedBox(height: 3),
                  Text('$title • کد $code', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary)),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                    decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: lineCol)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('مبلغ قابل پرداخت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, color: c.textSecondary)),
                        Text('${faFormatInt(total)} تومان', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF10B981))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setS(() => method = 'wallet'),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: method == 'wallet' ? const Color(0xFF10B981).withValues(alpha: 0.16) : c.surface,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: method == 'wallet' ? const Color(0xFF10B981) : lineCol, width: method == 'wallet' ? 1.4 : 1),
                            ),
                            child: Column(
                              children: [
                                Icon(Icons.account_balance_wallet_rounded, color: method == 'wallet' ? const Color(0xFF10B981) : c.textSecondary, size: 20),
                                const SizedBox(height: 3),
                                Text('کیف‌پول کارا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                Text('${faFormatInt(walletBal)} ت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: c.textSecondary)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (cards.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setS(() => method = 'card'),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: method == 'card' ? const Color(0xFF0EA5E9).withValues(alpha: 0.16) : c.surface,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: method == 'card' ? const Color(0xFF0EA5E9) : lineCol, width: method == 'card' ? 1.4 : 1),
                              ),
                              child: Column(
                                children: [
                                  Icon(Icons.credit_card_rounded, color: method == 'card' ? const Color(0xFF0EA5E9) : c.textSecondary, size: 20),
                                  const SizedBox(height: 3),
                                  Text('کارت به کارت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                  Text('ارسال رسید بانکی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: c.textSecondary)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (method == 'card' && cards.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    KaraDestCardBox.fromMap(cards.first, payableLabel: '${faFormatInt(total)} تومان'),
                    const SizedBox(height: 10),
                    KaraSavedCardPicker(controller: payerCtrl, dark: isDark, onSelected: () => setS(() {})),
                    TextField(
                      controller: payerCtrl,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'Poppins', color: c.textPrimary, fontWeight: FontWeight.w700),
                      decoration: InputDecoration(
                        labelText: 'شماره کارت واریزکننده',
                        filled: true,
                        fillColor: c.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: uploading
                          ? null
                          : () async {
                              final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 84);
                              if (x == null) return;
                              final bytes = await x.readAsBytes();
                              setS(() {
                                receiptBytes = bytes;
                                uploading = true;
                              });
                              try {
                                final up = await api.uploadBytes('/api/forms/upload', 'file', bytes, filename: x.name.isNotEmpty ? x.name : 'receipt.jpg');
                                final u = '${up['url'] ?? ''}'.trim();
                                if (u.isNotEmpty) setS(() => receiptUrl = u);
                              } catch (_) {
                                if (mounted) karaToast(context, 'آپلود رسید ناموفق بود.', error: true);
                              } finally {
                                if (ctx.mounted) setS(() => uploading = false);
                              }
                            },
                      child: Container(
                        height: receiptBytes != null ? 120 : 56,
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: receiptUrl.isNotEmpty ? const Color(0xFF10B981) : const Color(0xFF0EA5E9).withValues(alpha: 0.45)),
                        ),
                        child: receiptBytes != null
                            ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(receiptBytes!, fit: BoxFit.cover))
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.upload_file_rounded, color: Color(0xFF0EA5E9), size: 20),
                                  const SizedBox(width: 7),
                                  Text(uploading ? 'در حال آپلود...' : 'آپلود تصویر رسید واریز', style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontSize: 11.6, fontWeight: FontWeight.w800)),
                                ],
                              ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  KaraGlowPayButton(
                    loading: busy || uploading,
                    icon: method == 'card' ? Icons.upload_file_rounded : Icons.verified_rounded,
                    colors: method == 'card' && receiptUrl.isEmpty
                        ? const [Color(0xFF64748B), Color(0xFF475569)]
                        : const [Color(0xFF059669), Color(0xFF10B981)],
                    label: busy
                        ? 'در حال ثبت...'
                        : (method == 'card'
                            ? (receiptUrl.isEmpty ? 'ابتدا تصویر رسید را آپلود کنید' : 'پرداخت ${faFormatInt(total)} تومان')
                            : 'پرداخت آنی ${faFormatInt(total)} تومان از کیف‌پول'),
                    onTap: (busy || uploading)
                        ? null
                        : () async {
                            if (method == 'card' && receiptUrl.isEmpty) {
                              karaToast(context, 'ابتدا تصویر رسید واریز را آپلود کنید.', error: true);
                              return;
                            }
                            setS(() => busy = true);
                            try {
                              await api.post('/api/hotels/bookings/$bid/pay', {
                                'method': method,
                                'amount': total,
                                if (method == 'card') 'receipt_url': receiptUrl,
                                if (method == 'card') 'payer_card': payerCtrl.text.trim(),
                              });
                              if (!mounted) return;
                              Navigator.pop(ctx);
                              karaToast(
                                context,
                                method == 'card'
                                    ? 'رسید پرداخت رزرو ارسال شد؛ پس از تأیید مالی قطعی می‌شود ✓'
                                    : 'پرداخت انجام شد و رزرو شما قطعی است ✓',
                              );
                              await _loadAll();
                            } catch (_) {
                              setS(() => busy = false);
                              if (mounted) karaToast(context, 'پرداخت انجام نشد. موجودی یا رسید را بررسی کنید.', error: true);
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

  Widget _buildStayCard(KaraColors c, Map<String, dynamic> b) {
    final st = '${b['status'] ?? 'pending'}'.toLowerCase();
    final stColor = (st == 'confirmed' || st == 'approved' || st == 'paid' || st == 'completed')
        ? const Color(0xFF10B981)
        : (st == 'awaiting_payment'
            ? const Color(0xFF7C3AED)
            : (st == 'payment_review'
                ? const Color(0xFF0EA5E9)
                : (st == 'rejected' || st == 'cancelled' ? const Color(0xFFEF4444) : const Color(0xFFF59E0B))));
    final stLabel = switch (st) {
      'confirmed' || 'paid' => 'تأیید نهایی و قطعی ✓',
      'completed' => 'اقامت تکمیل شد',
      'awaiting_payment' || 'approved' => 'تأیید میزبان • آماده پرداخت',
      'payment_review' => 'در انتظار تأیید رسید پرداخت',
      'awaiting_host' || 'pending' => 'در انتظار تأیید میزبان',
      'rejected' => 'رد شده توسط میزبان',
      'cancelled' => 'لغوشده',
      _ => 'در حال بررسی',
    };
    final stepIdx = switch (st) {
      'awaiting_host' || 'pending' => 2,
      'awaiting_payment' || 'approved' || 'payment_review' => 3,
      'confirmed' || 'paid' || 'completed' => 4,
      _ => 0,
    };
    final title = '${b['stay_title'] ?? b['hotel_title'] ?? b['title'] ?? 'رزرو اقامتگاه'}';
    final code = '${b['code'] ?? ''}'.trim();
    final city = '${b['city'] ?? ''}'.trim();
    final checkIn = '${b['check_in_jalali'] ?? b['check_in'] ?? ''}'.trim();
    final checkOut = '${b['check_out_jalali'] ?? b['check_out'] ?? ''}'.trim();
    final adminNote = '${b['admin_note'] ?? ''}'.trim();
    final total = num.tryParse('${b['total'] ?? b['total_price'] ?? b['amount'] ?? 0}') ?? 0;

    return _itemCardShell(
      c: c,
      accent: const Color(0xFF8B5CF6),
      icon: Icons.villa_rounded,
      category: 'رزرو اقامتگاه',
      title: title,
      statusLabel: stLabel,
      statusColor: stColor,
      details: [
        if (code.isNotEmpty) _kv(c, 'کد پیگیری', code),
        if (city.isNotEmpty) _kv(c, 'شهر', city),
        if (checkIn.isNotEmpty) _kv(c, 'تاریخ ورود', faDigits(checkIn)),
        if (checkOut.isNotEmpty) _kv(c, 'تاریخ خروج', faDigits(checkOut)),
        if (total > 0) _kv(c, 'مبلغ کل', '${faFormatInt(total)} تومان', valueColor: const Color(0xFF10B981)),
      ],
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stepIdx > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                for (final s in const [
                  (1, 'ثبت', Icons.receipt_rounded),
                  (2, 'تأیید میزبان', Icons.verified_user_rounded),
                  (3, 'پرداخت', Icons.payments_rounded),
                  (4, 'قطعی', Icons.check_rounded),
                ]) ...[
                  Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: stepIdx >= s.$1 ? stColor : c.surface,
                          border: Border.all(color: stepIdx >= s.$1 ? Colors.white : c.cardBorder, width: 1.2),
                        ),
                        child: Icon(s.$3, size: 13.5, color: stepIdx >= s.$1 ? Colors.white : c.textSecondary),
                      ),
                      const SizedBox(height: 3),
                      Text(s.$2, style: TextStyle(fontFamily: 'Shabnam', fontSize: 8.6, fontWeight: stepIdx >= s.$1 ? FontWeight.w900 : FontWeight.w600, color: stepIdx >= s.$1 ? c.textPrimary : c.textSecondary)),
                    ],
                  ),
                  if (s.$1 < 4)
                    Expanded(
                      child: Container(
                        height: 3,
                        margin: const EdgeInsets.only(bottom: 14, left: 3, right: 3),
                        decoration: BoxDecoration(color: stepIdx > s.$1 ? stColor : c.cardBorder, borderRadius: BorderRadius.circular(99)),
                      ),
                    ),
                ],
              ],
            ),
          ],
          if (adminNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: stColor.withValues(alpha: 0.35))),
              child: Text('پیام مدیریت: $adminNote', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textPrimary)),
            ),
          ],
          if (st == 'awaiting_payment' || st == 'approved') ...[
            const SizedBox(height: 10),
            KaraGlowPayButton(
              icon: Icons.payments_rounded,
              colors: const [Color(0xFF7C3AED), Color(0xFF10B981)],
              label: 'پرداخت و نهایی‌سازی رزرو (${faFormatInt(total)} تومان)',
              onTap: () => _openStayPaymentSheet(b),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAdCard(KaraColors c, Map<String, dynamic> a) {
    final st = '${a['status'] ?? 'pending'}'.toLowerCase();
    final expired = a['is_expired'] == true;
    final stColor = expired
        ? const Color(0xFF94A3B8)
        : (st == 'approved' ? const Color(0xFF10B981) : (st == 'rejected' ? const Color(0xFFEF4444) : const Color(0xFFF59E0B)));
    final stLabel = expired
        ? 'منقضی‌شده'
        : (st == 'approved' ? 'منتشرشده' : (st == 'rejected' ? 'ردشده' : 'در انتظار تأیید'));
    final title = '${a['title'] ?? 'آگهی'}';
    final city = '${a['city'] ?? ''}'.trim();
    final price = num.tryParse('${a['price'] ?? 0}') ?? 0;
    final daysLeft = num.tryParse('${a['days_left'] ?? ''}')?.toInt();

    return _itemCardShell(
      c: c,
      accent: const Color(0xFF10B981),
      icon: Icons.storefront_rounded,
      category: 'آگهی من',
      title: title,
      statusLabel: stLabel,
      statusColor: stColor,
      details: [
        if (city.isNotEmpty) _kv(c, 'موقعیت', city),
        if (price > 0) _kv(c, 'قیمت', '${faFormatInt(price)} تومان', valueColor: const Color(0xFF10B981)),
        if (daysLeft != null && !expired) _kv(c, 'اعتبار باقی‌مانده', '${faFormatInt(daysLeft)} روز'),
      ],
    );
  }

  Widget _itemCardShell({
    required KaraColors c,
    required Color accent,
    required IconData icon,
    required String category,
    required String title,
    required String statusLabel,
    required Color statusColor,
    required List<Widget> details,
    Widget? footer,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.28), width: 1.2),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [accent, accent.withValues(alpha: 0.72)]),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(category, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w700, color: accent)),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: statusColor),
                ),
              ),
            ],
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: c.cardBorder.withValues(alpha: 0.75)),
              ),
              child: Column(
                children: [
                  for (int i = 0; i < details.length; i++) ...[
                    details[i],
                    if (i < details.length - 1) Divider(height: 10, color: c.cardBorder.withValues(alpha: 0.5)),
                  ],
                ],
              ),
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: 10),
            footer,
          ],
        ],
      ),
    );
  }

  Widget _kv(KaraColors c, String label, String value, {bool ltr = false, Color? valueColor, VoidCallback? onCopy}) {
    final txt = Text(
      value,
      textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: ltr ? 'Poppins' : 'Shabnam',
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        color: valueColor ?? c.textPrimary,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary)),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: onCopy == null
                  ? txt
                  : GestureDetector(
                      onTap: onCopy,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: txt),
                          const SizedBox(width: 4),
                          Icon(Icons.copy_rounded, size: 12.5, color: c.primary),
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
