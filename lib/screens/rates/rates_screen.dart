import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

/// نرخ‌های زنده صرافی کارا:
/// - نوار هدر زنده با نرخ پایه دلار
/// - ماشین‌حساب هوشمند دوطرفه تبدیل ارز ↔ تومان (با دکمه جابه‌جایی و انتخاب ارز)
/// - لوگوهای واقعی ارزها (پرچم کشورهای فیات + آیکون رسمی رمزارزها + نشان طلا/نقره)
/// - تب‌های فیلتر و جستجوی سریع
class RatesScreen extends StatefulWidget {
  const RatesScreen({super.key});

  @override
  State<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends State<RatesScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  Timer? _liveTimer;

  String _segment = 'all'; // all | forex | gold | coins | crypto
  final _searchCtrl = TextEditingController();
  final _calcCtrl = TextEditingController(text: '100');
  final _scrollCtrl = ScrollController();

  bool _tomanToAsset = false; // false: asset -> toman, true: toman -> asset
  String _selectedCode = 'USD';

  late final AnimationController _refreshCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _load();
    _liveTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && !_loading) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    _refreshCtrl.dispose();
    _searchCtrl.dispose();
    _calcCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.getExchangeRates();
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
      if (!silent) _refreshCtrl.forward(from: 0);
    } catch (_) {
      if (!mounted || silent) return;
      setState(() {
        _error = 'دریافت نرخ‌ها ممکن نشد. اتصال اینترنت را بررسی کنید.';
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _list(dynamic raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    final s = '$v'
        .replaceAll('۰', '0').replaceAll('۱', '1').replaceAll('۲', '2').replaceAll('۳', '3').replaceAll('۴', '4')
        .replaceAll('۵', '5').replaceAll('۶', '6').replaceAll('۷', '7').replaceAll('۸', '8').replaceAll('۹', '9')
        .replaceAll(',', '')
        .replaceAll('،', '')
        .trim();
    return double.tryParse(s) ?? 0;
  }

  double _priceTomanOf(Map<String, dynamic> item) {
    for (final k in const ['price_toman', 'toman', 'price', 'rate']) {
      final d = _toDouble(item[k]);
      if (d > 0) return d;
    }
    return 0;
  }

  List<Map<String, dynamic>> _allAssets() {
    final d = _data ?? const {};
    final list = <Map<String, dynamic>>[];
    final usd = _toDouble(d['usd_rate']);
    if (usd > 0) {
      list.add({
        'code': 'USD',
        'symbol': 'USD',
        'name': 'دلار آمریکا',
        'price_toman': usd,
        'change_24h': 0.0,
        '_group': 'forex',
      });
    }
    for (final m in _list(d['forex'])) {
      final code = '${m['code'] ?? m['symbol'] ?? ''}'.toUpperCase();
      if (code == 'USD' && usd > 0) continue;
      list.add({...m, 'code': code, '_group': 'forex'});
    }
    for (final m in _list(d['gold'])) {
      list.add({...m, 'code': '${m['code'] ?? m['symbol'] ?? m['name'] ?? 'GOLD'}'.toUpperCase(), '_group': 'gold'});
    }
    for (final m in _list(d['coins'])) {
      list.add({...m, 'code': '${m['code'] ?? m['symbol'] ?? m['name'] ?? 'COIN'}'.toUpperCase(), '_group': 'coins'});
    }
    for (final m in _list(d['crypto'])) {
      list.add({...m, 'code': '${m['symbol'] ?? m['code'] ?? ''}'.toUpperCase(), '_group': 'crypto'});
    }
    return list;
  }

  Future<void> _openAssetPicker(List<Map<String, dynamic>> assets) async {
    final c = KaraColors.of(context);
    final qCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final q = qCtrl.text.trim().toLowerCase();
          final filtered = q.isEmpty
              ? assets
              : assets.where((a) {
                  final name = '${a['name'] ?? a['title'] ?? ''}'.toLowerCase();
                  final code = '${a['code'] ?? a['symbol'] ?? ''}'.toLowerCase();
                  return name.contains(q) || code.contains(q);
                }).toList();
          return Container(
            height: MediaQuery.of(ctx).size.height * 0.72,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(color: c.cardBorder),
            ),
            child: Column(
              children: [
                Container(width: 44, height: 4.5, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
                const SizedBox(height: 12),
                Text('انتخاب ارز برای محاسبه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
                const SizedBox(height: 10),
                TextField(
                  controller: qCtrl,
                  onChanged: (_) => setS(() {}),
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, color: c.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'جستجو نام یا نماد (مثلاً USD, BTC, TRX, سکه)...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: c.card,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final a = filtered[i];
                      final code = '${a['code'] ?? a['symbol'] ?? ''}';
                      final name = '${a['name'] ?? a['title'] ?? code}';
                      final group = '${a['_group'] ?? 'forex'}';
                      final price = _priceTomanOf(a);
                      final sel = code == _selectedCode;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedCode = code);
                          Navigator.pop(ctx);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: sel ? const Color(0xFFFF6B00).withValues(alpha: 0.1) : c.card,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: sel ? const Color(0xFFFF6B00) : c.cardBorder),
                          ),
                          child: Row(
                            children: [
                              _CurrencyLogo(code: code, group: group, name: name, size: 38),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                    Text(code, style: TextStyle(fontFamily: 'Poppins', fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
                                  ],
                                ),
                              ),
                              Text('${faFormatInt(price.round())} ت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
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
      ),
    );
    qCtrl.dispose();
  }

  String _formatCalcOutput(double val) {
    if (val <= 0) return '۰';
    if (_tomanToAsset) {
      if (val >= 100) return faFormatInt(val.round());
      final s = val >= 1 ? val.toStringAsFixed(4) : val.toStringAsFixed(6);
      return faDigits(s.replaceFirst(RegExp(r'\.?0+$'), ''));
    }
    return '${faFormatInt(val.round())} تومان';
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final assets = _allAssets();
    final selected = assets.firstWhere(
      (a) => '${a['code']}' == _selectedCode,
      orElse: () => assets.isNotEmpty ? assets.first : {'code': 'USD', 'name': 'دلار آمریکا', 'price_toman': 0, '_group': 'forex'},
    );
    final unitPrice = _priceTomanOf(selected);
    final inputVal = _toDouble(_calcCtrl.text);
    final resultVal = unitPrice <= 0
        ? 0.0
        : (_tomanToAsset ? (inputVal / unitPrice) : (inputVal * unitPrice));

    final q = _searchCtrl.text.trim().toLowerCase();
    final visible = assets.where((a) {
      if (_segment != 'all' && a['_group'] != _segment) return false;
      if (q.isEmpty) return true;
      return '${a['name'] ?? ''}'.toLowerCase().contains(q) || '${a['code'] ?? ''}'.toLowerCase().contains(q);
    }).toList();

    final usdRate = _toDouble(_data?['usd_rate']);
    final updated = '${_data?['updated_jalali'] ?? ''}';

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text('صرافی و نرخ زنده ارز', style: TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900)),
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی',
            onPressed: _loading ? null : _load,
            icon: RotationTransition(turns: _refreshCtrl, child: const Icon(Icons.refresh_rounded, color: Color(0xFFFF6B00))),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFFF6B00)))
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: KaraErrorBanner(message: _error!, onRetry: _load),
                  ),
                )
              : RefreshIndicator(
                  color: const Color(0xFFFF6B00),
                  onRefresh: _load,
                  child: ListView(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 34),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      // Dark luxury Exchange Header + Live USD Hero
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 20, offset: const Offset(0, 8))],
                        ),
                        child: Row(
                          children: [
                            const _CurrencyLogo(code: 'USD', group: 'forex', name: 'دلار آمریکا', size: 50),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle),
                                      ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).fade(begin: 0.4, end: 1, duration: 900.ms),
                                      const SizedBox(width: 5),
                                      const Text('زنده · دلار آمریکا (نرخ پایه)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6EE7B7))),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${faFormatInt(usdRate.round())} تومان',
                                    style: const TextStyle(fontFamily: 'Shabnam', fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white),
                                  ),
                                  if (updated.isNotEmpty)
                                    Text('آخرین بروزرسانی: ${faDigits(updated)}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: Colors.white.withValues(alpha: 0.65))),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.06, end: 0),

                      const SizedBox(height: 14),

                      // Smart Two-Way Exchange Calculator
                      Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.35), width: 1.3),
                          boxShadow: [BoxShadow(color: const Color(0xFFFF6B00).withValues(alpha: 0.08), blurRadius: 16, offset: const Offset(0, 6))],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.calculate_rounded, color: Color(0xFFFF6B00), size: 20),
                                const SizedBox(width: 6),
                                Text('ماشین‌حساب تبدیل لحظه‌ای', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                const Spacer(),
                                InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _tomanToAsset = !_tomanToAsset);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFF6B00).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.swap_vert_rounded, size: 16, color: Color(0xFFFF6B00)),
                                        SizedBox(width: 3),
                                        Text('معکوس', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFFFF6B00))),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Selected asset picker + amount input
                            Row(
                              children: [
                                if (_tomanToAsset)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                    decoration: BoxDecoration(
                                      color: c.surface,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: c.cardBorder),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const _CurrencyLogo(code: 'IRR', group: 'forex', name: 'تومان', size: 28),
                                        const SizedBox(width: 6),
                                        Text('تومان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                      ],
                                    ),
                                  )
                                else
                                  GestureDetector(
                                    onTap: () => _openAssetPicker(assets),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                      decoration: BoxDecoration(
                                        color: c.surface,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: c.cardBorder),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _CurrencyLogo(code: '${selected['code']}', group: '${selected['_group']}', name: '${selected['name']}', size: 28),
                                          const SizedBox(width: 6),
                                          Text('${selected['code']}', style: TextStyle(fontFamily: 'Poppins', fontSize: 12.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                          Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: c.textSecondary),
                                        ],
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _calcCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    textDirection: TextDirection.ltr,
                                    inputFormatters: [_RateAmountFormatter()],
                                    onChanged: (_) => setState(() {}),
                                    style: TextStyle(fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary),
                                    decoration: InputDecoration(
                                      hintText: _tomanToAsset ? 'مبلغ به تومان' : 'مقدار ${selected['code']}',
                                      hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, color: c.textSecondary),
                                      filled: true,
                                      fillColor: c.surface,
                                      isDense: true,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Converted live result box
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  if (_tomanToAsset) ...[
                                    GestureDetector(
                                      onTap: () => _openAssetPicker(assets),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(11),
                                          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _CurrencyLogo(code: '${selected['code']}', group: '${selected['_group']}', name: '${selected['name']}', size: 22),
                                            const SizedBox(width: 5),
                                            Text('${selected['code']}', style: const TextStyle(fontFamily: 'Poppins', fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                                            const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Colors.white70),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _tomanToAsset ? 'معادل به ${selected['name']}' : 'معادل به تومان',
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: Colors.white.withValues(alpha: 0.7)),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _tomanToAsset ? '${_formatCalcOutput(resultVal)} ${selected['code']}' : _formatCalcOutput(resultVal),
                                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFFACC15)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () {
                                      Clipboard.setData(ClipboardData(text: _formatCalcOutput(resultVal)));
                                      karaToast(context, 'مبلغ تبدیل‌شده کپی شد.');
                                    },
                                    icon: const Icon(Icons.copy_rounded, color: Colors.white70, size: 20),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ).animate(delay: 60.ms).fadeIn(duration: 240.ms).slideY(begin: 0.06, end: 0),

                      const SizedBox(height: 14),

                      // Search + Category filter pills
                      TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, color: c.textPrimary),
                        decoration: InputDecoration(
                          hintText: 'جستجوی سریع ارز، طلا، سکه یا رمزارز...',
                          prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFFFF6B00), size: 20),
                          filled: true,
                          fillColor: c.card,
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _segChip('all', 'همه بازارها'),
                            _segChip('forex', 'ارزهای خارجی'),
                            _segChip('gold', 'طلا و نقره'),
                            _segChip('coins', 'سکه'),
                            _segChip('crypto', 'رمزارزها'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Exchange list rows with REAL currency logos
                      ...visible.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final item = entry.value;
                        final code = '${item['code'] ?? ''}';
                        final name = '${item['name'] ?? item['title'] ?? code}';
                        final group = '${item['_group'] ?? 'forex'}';
                        final price = _priceTomanOf(item);
                        final chg = _toDouble(item['change_24h'] ?? item['change'] ?? 0);
                        final isPos = chg >= 0;
                        final isSel = code == _selectedCode;
                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedCode = code);
                            _scrollCtrl.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                            decoration: BoxDecoration(
                              color: isSel ? const Color(0xFFFF6B00).withValues(alpha: 0.08) : c.card,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: isSel ? const Color(0xFFFF6B00) : c.cardBorder, width: isSel ? 1.4 : 1),
                            ),
                            child: Row(
                              children: [
                                _CurrencyLogo(code: code, group: group, name: name, size: 42),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(name, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                      Text(code, style: TextStyle(fontFamily: 'Poppins', fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text('${faFormatInt(price.round())} تومان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                    const SizedBox(height: 2),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: (isPos ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        '${isPos ? '▲' : '▼'} ${faDigits(chg.abs().toStringAsFixed(2))}٪',
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: isPos ? const Color(0xFF059669) : const Color(0xFFDC2626)),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ).animate(delay: Duration(milliseconds: (idx * 22).clamp(0, 220))).fadeIn(duration: 200.ms);
                      }),
                    ],
                  ),
                ),
    );
  }

  Widget _segChip(String id, String label) {
    final c = KaraColors.of(context);
    final sel = _segment == id;
    return Padding(
      padding: const EdgeInsets.only(left: 7),
      child: ChoiceChip(
        selected: sel,
        selectedColor: const Color(0xFF0F172A),
        backgroundColor: c.card,
        side: BorderSide(color: sel ? const Color(0xFF0F172A) : c.cardBorder),
        label: Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textSecondary)),
        onSelected: (_) => setState(() => _segment = id),
      ),
    );
  }
}

/// Real authentic logos for Fiat currencies (country flags), Crypto (official CoinCap icons), and Gold/Silver!
class _RateAmountFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final bufIn = StringBuffer();
    for (var i = 0; i < newValue.text.length; i++) {
      final ch = newValue.text[i];
      final fi = fa.indexOf(ch);
      final ai = ar.indexOf(ch);
      if (fi >= 0) {
        bufIn.write(fi);
      } else if (ai >= 0) {
        bufIn.write(ai);
      } else if (ch == '.' || ch == '٫') {
        bufIn.write('.');
      } else if (RegExp(r'[0-9]').hasMatch(ch)) {
        bufIn.write(ch);
      }
    }
    final cleaned = bufIn.toString();
    if (cleaned.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    final parts = cleaned.split('.');
    final intRaw = parts[0].replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final out = StringBuffer();
    for (var i = 0; i < intRaw.length; i++) {
      if (i > 0 && (intRaw.length - i) % 3 == 0) out.write(',');
      out.write(intRaw[i]);
    }
    if (parts.length > 1) {
      out.write('.');
      out.write(parts.sublist(1).join('').substring(0, parts.sublist(1).join('').length.clamp(0, 6)));
    }
    final formatted = out.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _CurrencyLogo extends StatelessWidget {
  final String code;
  final String group;
  final String name;
  final double size;

  const _CurrencyLogo({
    required this.code,
    required this.group,
    required this.name,
    this.size = 40,
  });

  static const _fiatFlags = <String, String>{
    'USD': 'us',
    'EUR': 'eu',
    'IRR': 'ir',
    'IRT': 'ir',
    'GBP': 'gb',
    'TRY': 'tr',
    'AED': 'ae',
    'CNY': 'cn',
    'CAD': 'ca',
    'CHF': 'ch',
    'JPY': 'jp',
    'AUD': 'au',
    'SAR': 'sa',
    'IQD': 'iq',
    'INR': 'in',
    'RUB': 'ru',
    'QAR': 'qa',
    'KWD': 'kw',
    'OMR': 'om',
    'AZN': 'az',
    'GEL': 'ge',
    'AMD': 'am',
  };

  static const _trustWalletChains = <String, String>{
    'TON': 'ton',
    'BTC': 'bitcoin',
    'ETH': 'ethereum',
    'USDT': 'ethereum',
    'BNB': 'binance',
    'SOL': 'solana',
    'XRP': 'ripple',
    'DOGE': 'doge',
    'ADA': 'cardano',
    'TRX': 'tron',
    'LTC': 'litecoin',
    'XMR': 'monero',
    'DOT': 'polkadot',
    'AVAX': 'avalanchec',
    'MATIC': 'polygon',
    'BCH': 'bitcoincash',
    'NEAR': 'near',
    'ATOM': 'cosmos',
  };

  @override
  Widget build(BuildContext context) {
    final upper = code.toUpperCase().trim();

    String? url;
    String? fallbackUrl;

    // 1. Iranian Coins (royal gold coin emblem with distinct label + outer rim)
    if (group == 'coins' ||
        upper == 'SEKEE' ||
        upper == 'SEKEB' ||
        upper == 'NIM' ||
        upper == 'ROB' ||
        upper == 'GERAMI' ||
        name.contains('سکه')) {
      final (String shortLbl, List<Color> grad, Color rim) = switch (upper) {
        'SEKEE' => ('امامی', const [Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFFB45309)], const Color(0xFFFFD166)),
        'SEKEB' => ('بهار', const [Color(0xFFFef08A), Color(0xFFEAB308), Color(0xFFA16207)], const Color(0xFFFDE047)),
        'NIM' => ('نیم', const [Color(0xFFFED7AA), Color(0xFFEA580C), Color(0xFF9A3412)], const Color(0xFFFDBA74)),
        'ROB' => ('ربع', const [Color(0xFFFDE68A), Color(0xFFD97706), Color(0xFF92400E)], const Color(0xFFFCD34D)),
        'GERAMI' => ('گرمی', const [Color(0xFFFEF3C7), Color(0xFFCA8A04), Color(0xFF854D0E)], const Color(0xFFFDE68A)),
        _ => ('سکه', const [Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFFB45309)], const Color(0xFFFFD166)),
      };
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.3, -0.35),
            radius: 0.95,
            colors: grad,
          ),
          border: Border.all(color: rim, width: size >= 34 ? 2.0 : 1.3),
          boxShadow: [
            BoxShadow(color: grad[1].withValues(alpha: 0.42), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Container(
          margin: EdgeInsets.all(size * 0.1),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 0.9),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                shortLbl,
                style: TextStyle(
                  fontFamily: 'Shabnam',
                  fontSize: size * 0.27,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF451A03),
                  height: 1.0,
                ),
              ),
            ),
          ),
        ),
      );
    }
    // 2. Silver (checked before gold since backend groups silver under `gold`)
    if (upper.contains('SILVER') || upper.contains('XAG') || name.contains('نقره')) {
      url = 'https://img.icons8.com/fluency/96/silver-bars.png';
    }
    // 3. Gold bars
    else if (group == 'gold' ||
        upper.contains('GOLD') ||
        upper.contains('XAU') ||
        name.contains('طلا')) {
      url = 'https://img.icons8.com/fluency/96/gold-bars.png';
    }
    // 4. Crypto (official brand logo with styled fallback badge)
    else if (group == 'crypto') {
      if (upper == 'TON') {
        url = 'https://cdn.jsdelivr.net/gh/trustwallet/assets@master/blockchains/ton/info/logo.png';
      } else if (upper == 'TRX') {
        url = 'https://cdn.jsdelivr.net/gh/spothq/cryptocurrency-icons@master/128/color/trx.png';
        fallbackUrl = 'https://cdn.jsdelivr.net/gh/trustwallet/assets@master/blockchains/tron/info/logo.png';
      } else if (upper == 'LTC') {
        url = 'https://cdn.jsdelivr.net/gh/spothq/cryptocurrency-icons@master/128/color/ltc.png';
        fallbackUrl = 'https://cdn.jsdelivr.net/gh/trustwallet/assets@master/blockchains/litecoin/info/logo.png';
      } else {
        url = 'https://cdn.jsdelivr.net/gh/spothq/cryptocurrency-icons@master/128/color/${upper.toLowerCase()}.png';
        final tw = _trustWalletChains[upper];
        if (tw != null) {
          fallbackUrl = 'https://cdn.jsdelivr.net/gh/trustwallet/assets@master/blockchains/$tw/info/logo.png';
        }
      }
    }
    // 5. Fiat flags
    else if (_fiatFlags.containsKey(upper)) {
      final iso = _fiatFlags[upper]!;
      url = upper == 'EUR'
          ? 'https://img.icons8.com/color/96/flag-of-europe.png'
          : 'https://flagcdn.com/w80/$iso.png';
      fallbackUrl = 'https://flagcdn.com/w160/$iso.png';
    }

    if (url == null) {
      return SizedBox(width: size, height: size);
    }

    final isMetal = url.contains('icons8.com');
    Widget brandFallback() {
      if (upper == 'TRX') {
        return Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFEF0027)),
          alignment: Alignment.center,
          child: Text('TRX', style: TextStyle(fontFamily: 'Poppins', fontSize: size * 0.27, fontWeight: FontWeight.w900, color: Colors.white)),
        );
      }
      if (upper == 'LTC') {
        return Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF345D9D)),
          alignment: Alignment.center,
          child: Text('Ł', style: TextStyle(fontFamily: 'Poppins', fontSize: size * 0.52, fontWeight: FontWeight.w900, color: Colors.white)),
        );
      }
      return SizedBox(width: size, height: size);
    }

    Widget buildImg(String src, {String? next}) {
      return Image.network(
        src,
        width: size,
        height: size,
        fit: isMetal ? BoxFit.contain : BoxFit.cover,
        errorBuilder: (_, __, ___) {
          if (next != null) {
            return buildImg(next);
          }
          return brandFallback();
        },
      );
    }

    return ClipOval(
      child: Container(
        width: size,
        height: size,
        padding: isMetal ? EdgeInsets.all(size * 0.08) : EdgeInsets.zero,
        color: group == 'crypto' || isMetal ? Colors.transparent : Colors.white,
        child: buildImg(url, next: fallbackUrl),
      ),
    );
  }
}
