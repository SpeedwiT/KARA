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
  Map<String, dynamic> _data = {};
  String? _error;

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
        'virtual' => (Icons.auto_awesome_rounded, const Color(0xFF7C3AED)),
        'vpn' => (Icons.shield_rounded, const Color(0xFF0EA5E9)),
        'shop' => (Icons.shopping_bag_rounded, const Color(0xFFF43F5E)),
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
          // Range Filter Bar
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.cardBorder),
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
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          gradient: _days == r.days
                              ? const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFEA580C)])
                              : null,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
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

            // Recent Paid Transactions
            const SizedBox(height: 14),
            KaraSectionTitle(title: 'آخرین پرداخت‌های موفق (${faFormatInt(recent.length)})', icon: Icons.receipt_long_rounded),
            const SizedBox(height: 6),
            if (recent.isEmpty)
              KaraCard(child: Text('در این بازه زمانی هنوز پرداخت موفقی ثبت نشده است.', style: TextStyle(fontFamily: 'Shabnam', color: subInk)))
            else
              for (int i = 0; i < recent.length; i++)
                _buildTxCard(recent[i], i, c, isDark),
          ],
        ],
      ),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: c.cardBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: sMeta.$2.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
              child: Icon(sMeta.$1, color: sMeta.$2, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${tx['description'] ?? tx['section_fa']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary),
                        ),
                      ),
                      Text(
                        '+${faFormatInt(tx['amount'] ?? 0)} ت',
                        style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF10B981)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 3,
                    children: [
                      Text('${tx['user_name'] ?? 'کاربر'}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                      Text('•', style: TextStyle(color: c.textSecondary)),
                      Text('${tx['method_fa']}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w700, color: mCol)),
                      if ('${tx['code'] ?? ''}'.isNotEmpty)
                        Text('${tx['code']}', textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'Poppins', fontSize: 9.4, color: c.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(faDigits('${tx['paid_jalali'] ?? ''}'), style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: c.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate(delay: (i < 10 ? i * 25 : 0).ms).fadeIn(duration: 200.ms);
  }
}
