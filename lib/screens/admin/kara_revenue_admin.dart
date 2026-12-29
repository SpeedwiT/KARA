import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

/// پنل اختصاصی تحلیل و گزارش دقیق درآمد کارا (داخل بخش مالی).
class KaraRevenueAdminPanel extends StatefulWidget {
  const KaraRevenueAdminPanel({super.key});

  @override
  State<KaraRevenueAdminPanel> createState() => _KaraRevenueAdminPanelState();
}

class _KaraRevenueAdminPanelState extends State<KaraRevenueAdminPanel> {
  static const _ranges = <({int days, String label})>[
    (days: 1, label: 'امروز'),
    (days: 7, label: '۷ روز'),
    (days: 30, label: '۳۰ روز'),
    (days: 90, label: '۹۰ روز'),
    (days: 0, label: 'کل'),
  ];

  int _days = 30;
  bool _loading = true;
  int? _selectedBarIdx;
  String _txFilter = 'all';
  String _txQuery = '';
  final _txSearchCtrl = TextEditingController();
  Map<String, dynamic> _data = {};
  String? _error;

  @override
  void dispose() {
    _txSearchCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/revenue/summary?days=$_days');
      if (!mounted) return;
      setState(() {
        _data = res;
        _selectedBarIdx = null;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'دریافت گزارش درآمد ناموفق بود.';
      });
    }
  }

  Color _methodColor(String key) => switch (key) {
        'card' => const Color(0xFF10B981),
        'zarinpal' => const Color(0xFFF59E0B),
        'cubepay' => const Color(0xFF0EA5E9),
        'nowpayments' => const Color(0xFF8B5CF6),
        'wallet' => const Color(0xFF6366F1),
        _ => const Color(0xFF64748B),
      };

  (IconData icon, Color color) _sectionMeta(String key) => switch (key) {
        'media' => (Icons.play_circle_fill_rounded, const Color(0xFFE1306C)),
        'stay' => (Icons.villa_rounded, const Color(0xFFEC4899)),
        'virtual' => (Icons.view_in_ar_rounded, const Color(0xFF6366F1)),
        'vpn' => (Icons.shield_rounded, const Color(0xFF0EA5E9)),
        'shop' => (Icons.shopping_bag_rounded, const Color(0xFFF43F5E)),
        'classifieds' => (Icons.campaign_rounded, const Color(0xFFF59E0B)),
        'wallet_topup' => (Icons.account_balance_wallet_rounded, const Color(0xFF10B981)),
        _ => (Icons.receipt_long_rounded, const Color(0xFF64748B)),
      };

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final ink = c.textPrimary;
    final subInk = c.textSecondary;

    final periodTotal = int.tryParse('${_data['period_total'] ?? 0}') ?? 0;
    final periodCount = int.tryParse('${_data['period_count'] ?? 0}') ?? 0;
    final avgOrder = int.tryParse('${_data['avg_order'] ?? 0}') ?? 0;
    final todaySum = int.tryParse('${_data['today'] ?? 0}') ?? 0;
    final weekSum = int.tryParse('${_data['week'] ?? 0}') ?? 0;
    final monthSum = int.tryParse('${_data['month'] ?? 0}') ?? 0;
    final reviewSum = int.tryParse('${_data['pending_review_amount'] ?? 0}') ?? 0;
    final reviewCnt = int.tryParse('${_data['pending_review_count'] ?? 0}') ?? 0;

    final byMethod = ((_data['by_method'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final bySection = ((_data['by_section'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final series = ((_data['daily_series'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final recent = ((_data['recent_paid'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          // Range Filter Bar (Matched Emerald Precision Dock)
          Container(
            padding: const EdgeInsets.all(4.5),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: c.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.035),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                for (final r in _ranges)
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        if (_days == r.days) return;
                        HapticFeedback.selectionClick();
                        setState(() => _days = r.days);
                        _load();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(vertical: 8.5),
                        decoration: BoxDecoration(
                          gradient: _days == r.days
                              ? const LinearGradient(
                                  colors: [Color(0xFF10B981), Color(0xFF059669)],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                )
                              : null,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: _days == r.days
                              ? [
                                  BoxShadow(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.30),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : const [],
                        ),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              r.label,
                              style: TextStyle(
                                fontFamily: 'Shabnam',
                                fontSize: 10.8,
                                fontWeight: _days == r.days ? FontWeight.w900 : FontWeight.w700,
                                color: _days == r.days ? Colors.white : subInk,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          if (_loading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            KaraErrorBanner(message: _error!, onRetry: _load)
          else ...[
            // Hero Revenue Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: isDark
                      ? [const Color(0xFF065F46), const Color(0xFF0F172A)]
                      : [const Color(0xFF10B981), const Color(0xFF059669)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.30),
                    blurRadius: 18,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.trending_up_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'مجموع درآمد ${_ranges.firstWhere((e) => e.days == _days).label}',
                          style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.20),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${faFormatInt(periodCount)} تراکنش',
                          style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${faFormatInt(periodTotal)} تومان',
                      style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.only(top: 10),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.20))),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'میانگین هر سفارش: ${faFormatInt(avgOrder)} ت',
                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10.6, fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (reviewCnt > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'در انتظار: ${faFormatInt(reviewCnt)}',
                              style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.8, fontWeight: FontWeight.w800),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 280.ms).slideY(begin: -0.04, end: 0),

            const SizedBox(height: 12),

            // 4 KPI Mini Grid
            Row(
              children: [
                _kpiCard('امروز', todaySum, const Color(0xFFFF6B00), Icons.today_rounded, c, isDark),
                const SizedBox(width: 8),
                _kpiCard('۷ روز اخیر', weekSum, const Color(0xFF0EA5E9), Icons.date_range_rounded, c, isDark),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _kpiCard('۳۰ روز اخیر', monthSum, const Color(0xFF8B5CF6), Icons.calendar_month_rounded, c, isDark),
                const SizedBox(width: 8),
                _kpiCard('در انتظار بررسی', reviewSum, const Color(0xFFF59E0B), Icons.hourglass_top_rounded, c, isDark, extra: '${faFormatInt(reviewCnt)} رسید'),
              ],
            ),

            // 7-Day Animated Bar Chart
            if (series.isNotEmpty) ...[
              const SizedBox(height: 14),
              KaraCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const KaraSectionTitle(title: 'نمودار روند ۷ روز اخیر', icon: Icons.bar_chart_rounded),
                    const SizedBox(height: 12),
                    Builder(builder: (_) {
                      final maxAmt = series.fold<int>(1, (prev, e) {
                        final a = int.tryParse('${e['amount'] ?? 0}') ?? 0;
                        return a > prev ? a : prev;
                      });
                      final sel = (_selectedBarIdx != null && _selectedBarIdx! < series.length) ? series[_selectedBarIdx!] : null;
                      return Column(
                        children: [
                          if (sel != null)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF6B00).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${faDigits('${sel['date_jalali']}')} :  ${faFormatInt(sel['amount'] ?? 0)} تومان (${faFormatInt(sel['count'] ?? 0)} پرداخت)',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: ink),
                              ),
                            ),
                          SizedBox(
                            height: 126,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (int i = 0; i < series.length; i++)
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => setState(() => _selectedBarIdx = i),
                                      child: Builder(builder: (_) {
                                        final amt = int.tryParse('${series[i]['amount'] ?? 0}') ?? 0;
                                        final frac = (amt / maxAmt).clamp(0.06, 1.0);
                                        final isSel = _selectedBarIdx == i;
                                        return Column(
                                          mainAxisAlignment: MainAxisAlignment.end,
                                          children: [
                                            AnimatedContainer(
                                              duration: const Duration(milliseconds: 350),
                                              curve: Curves.easeOutCubic,
                                              height: 92 * frac,
                                              margin: const EdgeInsets.symmetric(horizontal: 5),
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(8),
                                                gradient: LinearGradient(
                                                  begin: Alignment.topCenter,
                                                  end: Alignment.bottomCenter,
                                                  colors: isSel
                                                      ? [const Color(0xFFFF6B00), const Color(0xFFEA580C)]
                                                      : [const Color(0xFF10B981), const Color(0xFF059669).withValues(alpha: 0.72)],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              faDigits('${series[i]['label'] ?? ''}'),
                                              style: TextStyle(
                                                fontFamily: 'Shabnam',
                                                fontSize: 9.2,
                                                fontWeight: isSel ? FontWeight.w900 : FontWeight.w600,
                                                color: isSel ? const Color(0xFFFF6B00) : subInk,
                                              ),
                                            ),
                                          ],
                                        );
                                      }),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ],

            // Breakdown by Section
            if (bySection.isNotEmpty) ...[
              const SizedBox(height: 12),
              KaraCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const KaraSectionTitle(title: 'تفکیک درآمد هر بخش', icon: Icons.pie_chart_rounded),
                    const SizedBox(height: 10),
                    for (final s in bySection)
                      Builder(builder: (_) {
                        final meta = _sectionMeta('${s['key'] ?? ''}');
                        final pct = double.tryParse('${s['percent'] ?? 0}') ?? 0;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(meta.$1, size: 17, color: meta.$2),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text('${s['label']}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: ink)),
                                  ),
                                  Text('${faFormatInt(s['amount'] ?? 0)} ت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: ink)),
                                  const SizedBox(width: 6),
                                  Text('(${faDigits(pct.toStringAsFixed(0))}٪)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: meta.$2, fontWeight: FontWeight.w800)),
                                ],
                              ),
                              const SizedBox(height: 5),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: (pct / 100).clamp(0.0, 1.0),
                                  minHeight: 6,
                                  backgroundColor: c.surface,
                                  valueColor: AlwaysStoppedAnimation<Color>(meta.$2),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],

            // Breakdown by Method
            if (byMethod.isNotEmpty) ...[
              const SizedBox(height: 12),
              KaraCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const KaraSectionTitle(title: 'تفکیک روش پرداخت', icon: Icons.credit_score_rounded),
                    const SizedBox(height: 10),
                    for (final m in byMethod)
                      Builder(builder: (_) {
                        final col = _methodColor('${m['key'] ?? ''}');
                        final pct = double.tryParse('${m['percent'] ?? 0}') ?? 0;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: col)),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text('${m['label']} (${faFormatInt(m['count'] ?? 0)})', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w700, color: ink)),
                                  ),
                                  Text('${faFormatInt(m['amount'] ?? 0)} ت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: col)),
                                ],
                              ),
                              const SizedBox(height: 5),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: (pct / 100).clamp(0.0, 1.0),
                                  minHeight: 5.5,
                                  backgroundColor: c.surface,
                                  valueColor: AlwaysStoppedAnimation<Color>(col),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],

            // Recent Paid Transactions (Engineered Smart Ledger)
            const SizedBox(height: 16),
            _buildRecentLedger(recent, c, isDark, ink, subInk),
          ],
        ],
      ),
    );
  }

  Widget _buildRecentLedger(
    List<Map<String, dynamic>> recent,
    KaraColors c,
    bool isDark,
    Color ink,
    Color subInk,
  ) {
    final q = _txQuery.trim().toLowerCase();
    final secCounts = <String, int>{};
    final secLabels = <String, String>{};
    for (final tx in recent) {
      final k = '${tx['section'] ?? 'other'}';
      secCounts[k] = (secCounts[k] ?? 0) + 1;
      secLabels.putIfAbsent(k, () => '${tx['section_fa'] ?? k}');
    }

    final filtered = recent.where((tx) {
      final sec = '${tx['section'] ?? 'other'}';
      if (_txFilter != 'all' && sec != _txFilter) return false;
      if (q.isEmpty) return true;
      final hay = [
        tx['description'],
        tx['section_fa'],
        tx['user_name'],
        tx['method_fa'],
        tx['code'],
        tx['paid_jalali'],
      ].map((e) => '${e ?? ''}'.toLowerCase()).join(' ');
      return hay.contains(q);
    }).toList();

    int filteredSum = 0;
    for (final tx in filtered) {
      filteredSum += int.tryParse('${tx['amount'] ?? 0}') ?? 0;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header Summary Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.cardBorder),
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
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF10B981), Color(0xFF059669)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'آخرین پرداخت‌های موفق',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.2, fontWeight: FontWeight.w900, color: ink),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                faFormatInt(filtered.length),
                                style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w900, color: Color(0xFF10B981)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'جمع مبالغ نمایشی: ${faFormatInt(filteredSum)} تومان',
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: subInk, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              // Quick Search Bar
              TextField(
                controller: _txSearchCtrl,
                onChanged: (v) => setState(() => _txQuery = v),
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, color: ink),
                decoration: InputDecoration(
                  hintText: 'جستجو در نام کاربر، شرح، کد رهگیری یا روش...',
                  hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: subInk),
                  prefixIcon: Icon(Icons.search_rounded, size: 19, color: subInk),
                  suffixIcon: _txQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded, size: 17, color: subInk),
                          onPressed: () {
                            _txSearchCtrl.clear();
                            setState(() => _txQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: c.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: c.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: c.cardBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.3),
                  ),
                ),
              ),
              if (secCounts.length > 1) ...[
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _txFilterChip('all', 'همه (${faFormatInt(recent.length)})', const Color(0xFF10B981), c, isDark),
                      for (final e in secCounts.entries)
                        _txFilterChip(
                          e.key,
                          '${secLabels[e.key]} (${faFormatInt(e.value)})',
                          _sectionMeta(e.key).$2,
                          c,
                          isDark,
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          KaraCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                children: [
                  Icon(Icons.receipt_long_outlined, size: 32, color: subInk),
                  const SizedBox(height: 6),
                  Text(
                    recent.isEmpty
                        ? 'در این بازه زمانی هنوز پرداخت موفقی ثبت نشده است.'
                        : 'موردی مطابق فیلتر یا جستجوی فعلی یافت نشد.',
                    style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 11.8),
                  ),
                ],
              ),
            ),
          )
        else
          for (int i = 0; i < filtered.length; i++)
            _buildTxCard(filtered[i], i, c, isDark),
      ],
    );
  }

  Widget _txFilterChip(String key, String label, Color color, KaraColors c, bool isDark) {
    final active = _txFilter == key;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _txFilter = key);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
          decoration: BoxDecoration(
            color: active ? color : c.surface,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: active ? color : c.cardBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6.5,
                height: 6.5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active ? Colors.white : color,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Shabnam',
                  fontSize: 10.4,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _copyCode(String code) {
    if (code.trim().isEmpty) return;
    Clipboard.setData(ClipboardData(text: code.trim()));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('کد رهگیری کپی شد: $code', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12)),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        backgroundColor: const Color(0xFF0F172A),
      ),
    );
  }

  void _openTxDetailSheet(Map<String, dynamic> tx, KaraColors c, bool isDark) {
    final sMeta = _sectionMeta('${tx['section'] ?? ''}');
    final mCol = _methodColor('${tx['method'] ?? ''}');
    final amount = int.tryParse('${tx['amount'] ?? 0}') ?? 0;
    final code = '${tx['code'] ?? ''}'.trim();
    final desc = '${tx['description'] ?? tx['section_fa'] ?? 'پرداخت موفق'}';
    final userName = '${tx['user_name'] ?? 'کاربر'}'.trim();
    final userId = '${tx['user_id'] ?? ''}'.trim();
    final jalali = faDigits('${tx['paid_jalali'] ?? 'نامشخص'}');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(ctx).padding.bottom + 20),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: sMeta.$2.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: sMeta.$2.withValues(alpha: 0.3)),
                  ),
                  child: Icon(sMeta.$1, color: sMeta.$2, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('جزئیات کامل تراکنش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                      const SizedBox(height: 2),
                      Text(
                        '${tx['section_fa'] ?? 'پرداخت'}',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, color: sMeta.$2, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded, size: 13.5, color: Color(0xFF10B981)),
                      SizedBox(width: 4),
                      Text('تأیید شده', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: amount > 0
                    ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.14 : 0.08)
                    : c.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: amount > 0
                      ? const Color(0xFF10B981).withValues(alpha: 0.35)
                      : c.cardBorder,
                ),
              ),
              child: Row(
                children: [
                  Text('مبلغ پرداختی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w700, color: c.textSecondary)),
                  const Spacer(),
                  Text(
                    amount > 0 ? '+${faFormatInt(amount)} تومان' : 'رایگان',
                    style: TextStyle(
                      fontFamily: 'Shabnam',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: amount > 0 ? const Color(0xFF10B981) : c.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _detailRow('شرح تراکنش', desc, c),
                  Divider(height: 16, color: c.cardBorder),
                  _detailRow('کاربر', userId.isNotEmpty ? '$userName (شناسه: $userId)' : userName, c),
                  Divider(height: 16, color: c.cardBorder),
                  _detailRow('روش پرداخت', '${tx['method_fa'] ?? 'نامشخص'}', c, valueColor: mCol),
                  Divider(height: 16, color: c.cardBorder),
                  _detailRow('زمان دقیق ثبت', jalali, c),
                  if (code.isNotEmpty) ...[
                    Divider(height: 16, color: c.cardBorder),
                    Row(
                      children: [
                        Text('کد رهگیری', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, color: c.textSecondary, fontWeight: FontWeight.w700)),
                        const Spacer(),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _copyCode(code),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: c.card,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(code, textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'Poppins', fontSize: 10.6, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                const SizedBox(width: 5),
                                Icon(Icons.copy_rounded, size: 13.5, color: c.primary),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop(),
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('بستن', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800)),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value, KaraColors c, {Color? valueColor}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, color: c.textSecondary, fontWeight: FontWeight.w700)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.left,
            style: TextStyle(
              fontFamily: 'Shabnam',
              fontSize: 11.8,
              fontWeight: FontWeight.w800,
              color: valueColor ?? c.textPrimary,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _kpiCard(String label, int val, Color color, IconData icon, KaraColors c, bool isDark, {String? extra}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.28)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.03), blurRadius: 8, offset: const Offset(0, 3)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, size: 15, color: color),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${faFormatInt(val)} ت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary)),
            ),
            if (extra != null) ...[
              const SizedBox(height: 2),
              Text(extra, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w700, color: color)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTxCard(Map<String, dynamic> tx, int i, KaraColors c, bool isDark) {
    final sMeta = _sectionMeta('${tx['section'] ?? ''}');
    final mCol = _methodColor('${tx['method'] ?? ''}');
    final amount = int.tryParse('${tx['amount'] ?? 0}') ?? 0;
    final code = '${tx['code'] ?? ''}'.trim();
    final desc = '${tx['description'] ?? tx['section_fa'] ?? 'پرداخت موفق'}';
    final secLabel = '${tx['section_fa'] ?? ''}'.trim();
    final userName = '${tx['user_name'] ?? 'کاربر'}'.trim();
    final methodFa = '${tx['method_fa'] ?? ''}'.trim();
    final jalali = faDigits('${tx['paid_jalali'] ?? ''}');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: () => _openTxDetailSheet(tx, c, isDark),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: c.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.032),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Color-coded section accent stripe
                  Container(width: 4, color: sMeta.$2),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Top Row: Section icon + Full 2-line title + Amount pill
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: sMeta.$2.withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: sMeta.$2.withValues(alpha: 0.25)),
                                ),
                                child: Icon(sMeta.$1, color: sMeta.$2, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      desc,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Shabnam',
                                        fontSize: 12.2,
                                        height: 1.4,
                                        fontWeight: FontWeight.w800,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    if (secLabel.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        secLabel,
                                        style: TextStyle(
                                          fontFamily: 'Shabnam',
                                          fontSize: 9.8,
                                          fontWeight: FontWeight.w700,
                                          color: sMeta.$2,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4.5),
                                decoration: BoxDecoration(
                                  color: amount > 0
                                      ? const Color(0xFF10B981).withValues(alpha: 0.13)
                                      : c.surface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: amount > 0
                                        ? const Color(0xFF10B981).withValues(alpha: 0.32)
                                        : c.cardBorder,
                                  ),
                                ),
                                child: Text(
                                  amount > 0 ? '+${faFormatInt(amount)} ت' : 'رایگان',
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    fontSize: 11.4,
                                    fontWeight: FontWeight.w900,
                                    color: amount > 0 ? const Color(0xFF10B981) : c.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          Divider(height: 1, color: c.cardBorder),
                          const SizedBox(height: 8),
                          // Bottom Meta Row 1: User + Payment Method Pill
                          Wrap(
                            spacing: 6,
                            runSpacing: 5,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(color: c.cardBorder),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.person_outline_rounded, size: 12.5, color: c.textSecondary),
                                    const SizedBox(width: 4),
                                    Text(
                                      userName,
                                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: c.textPrimary),
                                    ),
                                  ],
                                ),
                              ),
                              if (methodFa.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: mCol.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: Text(
                                    methodFa,
                                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: mCol),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          // Bottom Meta Row 2: Copyable Tracking Code + Jalali Date/Time
                          Row(
                            children: [
                              if (code.isNotEmpty)
                                InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () => _copyCode(code),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: c.surface,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: c.cardBorder),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          code,
                                          textDirection: TextDirection.ltr,
                                          style: TextStyle(fontFamily: 'Poppins', fontSize: 9.2, fontWeight: FontWeight.w600, color: c.textSecondary),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(Icons.copy_rounded, size: 11, color: c.textSecondary),
                                      ],
                                    ),
                                  ),
                                ),
                              const Spacer(),
                              Icon(Icons.schedule_rounded, size: 11.5, color: c.textSecondary),
                              const SizedBox(width: 3.5),
                              Text(
                                jalali,
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w600, color: c.textSecondary),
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
        ),
      ),
    ).animate(delay: (i < 10 ? i * 25 : 0).ms).fadeIn(duration: 200.ms);
  }
}
