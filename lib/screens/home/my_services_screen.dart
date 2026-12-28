import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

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
        (id: 'vpn', label: 'قندشکن', icon: Icons.shield_rounded, color: const Color(0xFF3B82F6), count: _vpnServices.length),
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
                    // Full-width "همه" top pill
                    Builder(builder: (context) {
                      final allTab = tabs.first;
                      final isSel = _filter == allTab.id;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (_filter == allTab.id) return;
                          HapticFeedback.selectionClick();
                          setState(() => _filter = allTab.id);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            gradient: isSel
                                ? LinearGradient(colors: [allTab.color, const Color(0xFFF43F5E)])
                                : null,
                            color: isSel ? null : c.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSel ? allTab.color.withValues(alpha: 0.6) : c.cardBorder,
                            ),
                            boxShadow: isSel
                                ? [BoxShadow(color: allTab.color.withValues(alpha: 0.30), blurRadius: 10, offset: const Offset(0, 3))]
                                : const [],
                          ),
                          child: Row(
                            children: [
                              Icon(allTab.icon, size: 18, color: isSel ? Colors.white : allTab.color),
                              const SizedBox(width: 8),
                              Text(
                                'نمایش همه سرویس‌ها و سفارش‌ها',
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: isSel ? Colors.white : c.textPrimary,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isSel ? Colors.white.withValues(alpha: 0.24) : allTab.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  faFormatInt(allTab.count),
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: isSel ? Colors.white : allTab.color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    // 2x2 Category cards (never clipped!)
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 2.75,
                      children: tabs.skip(1).map((t) {
                        final isSel = _filter == t.id;
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (_filter == t.id) return;
                            HapticFeedback.selectionClick();
                            setState(() => _filter = t.id);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: isSel
                                  ? LinearGradient(colors: [t.color, t.color.withValues(alpha: 0.78)])
                                  : null,
                              color: isSel ? null : c.surface,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: isSel ? t.color.withValues(alpha: 0.65) : c.cardBorder,
                                width: isSel ? 1.3 : 1,
                              ),
                              boxShadow: isSel
                                  ? [BoxShadow(color: t.color.withValues(alpha: 0.30), blurRadius: 10, offset: const Offset(0, 3))]
                                  : const [],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: isSel ? Colors.white.withValues(alpha: 0.22) : t.color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Icon(t.icon, size: 16, color: isSel ? Colors.white : t.color),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    t.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: isSel ? Colors.white : c.textPrimary,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isSel ? Colors.white.withValues(alpha: 0.26) : t.color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    faFormatInt(t.count),
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      color: isSel ? Colors.white : t.color,
                                    ),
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
                Navigator.of(context).pop();
                context.read<AppProvider>().goTab(1);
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

  Widget _buildStayCard(KaraColors c, Map<String, dynamic> b) {
    final st = '${b['status'] ?? 'pending'}'.toLowerCase();
    final stColor = (st == 'confirmed' || st == 'approved' || st == 'paid')
        ? const Color(0xFF10B981)
        : (st == 'rejected' || st == 'cancelled' ? const Color(0xFFEF4444) : const Color(0xFFF59E0B));
    final stLabel = switch (st) {
      'confirmed' || 'approved' => 'تأییدشده',
      'paid' => 'پرداخت‌شده',
      'awaiting_host' => 'در انتظار تأیید میزبان',
      'rejected' => 'ردشده',
      'cancelled' => 'لغوشده',
      _ => 'در حال بررسی',
    };
    final title = '${b['stay_title'] ?? b['hotel_title'] ?? b['title'] ?? 'رزرو اقامتگاه'}';
    final city = '${b['city'] ?? ''}'.trim();
    final checkIn = '${b['check_in_jalali'] ?? b['check_in'] ?? ''}'.trim();
    final checkOut = '${b['check_out_jalali'] ?? b['check_out'] ?? ''}'.trim();
    final total = num.tryParse('${b['total_price'] ?? b['amount'] ?? 0}') ?? 0;

    return _itemCardShell(
      c: c,
      accent: const Color(0xFF8B5CF6),
      icon: Icons.villa_rounded,
      category: 'رزرو اقامتگاه',
      title: title,
      statusLabel: stLabel,
      statusColor: stColor,
      details: [
        if (city.isNotEmpty) _kv(c, 'شهر', city),
        if (checkIn.isNotEmpty) _kv(c, 'تاریخ ورود', faDigits(checkIn)),
        if (checkOut.isNotEmpty) _kv(c, 'تاریخ خروج', faDigits(checkOut)),
        if (total > 0) _kv(c, 'مبلغ کل', '${faFormatInt(total)} تومان', valueColor: const Color(0xFF10B981)),
      ],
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
