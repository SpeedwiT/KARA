import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

/// نرخ‌های زنده بازار: دلار، طلا، ارز و رمزارز.
///
/// All quotes come from the server (`/api/rates`), which pulls live data from
/// CoinGecko, a gold price API and an open FX API, then converts everything to
/// Toman using the bot's own USD rate. That way the app and the Telegram bot
/// always show the same numbers.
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

  late final AnimationController _refreshCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _load();
    _liveTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted && !_loading) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    _refreshCtrl.dispose();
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
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _error = 'دریافت نرخ‌ها ممکن نشد. اتصال اینترنت را بررسی کنید.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text('نرخ‌های ارز', style: TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'], fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی',
            onPressed: _loading ? null : _load,
            icon: RotationTransition(
              turns: _refreshCtrl,
              child: Icon(Icons.refresh_rounded, color: c.primary),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? _LoadingView()
          : _error != null
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    KaraErrorBanner(message: _error!, onRetry: _load),
                    const SizedBox(height: 16),
                    KaraEmpty(
                      icon: Icons.wifi_off_rounded,
                      title: 'نرخ‌ها در دسترس نیست',
                      message: 'پس از برقراری ارتباط با سرور، نرخ‌های زنده نمایش داده می‌شوند.',
                      action: KaraGhostButton(label: 'تلاش دوباره', icon: Icons.refresh_rounded, onPressed: _load),
                    ),
                  ],
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  color: c.primary,
                  backgroundColor: c.card,
                  child: _RatesBody(data: _data ?? const {}),
                ),
    );
  }
}

class _RatesBody extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RatesBody({required this.data});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final usdRate = data['usd_rate'];
    final crypto = _list(data['crypto']);
    final gold = _list(data['gold']);
    final forex = _list(data['forex']);
    final updated = (data['updated_jalali'] ?? '').toString();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        if (usdRate != null && '$usdRate'.isNotEmpty && '$usdRate' != '0')
          _UsdHero(
            rate: usdRate,
            updated: updated,
          ).animate().fadeIn(duration: 420.ms).slideY(begin: 0.08, end: 0),
        if (forex.isNotEmpty) ...[
          const SizedBox(height: 22),
          KaraSectionTitle(
            title: 'ارزهای خارجی',
            subtitle: 'نرخ خرید ارز در بازار ایران',
            icon: Icons.currency_exchange_rounded,
          ),
          _RateGrid(items: forex, accent: const Color(0xFF3B82F6), delay: 0),
        ],
        if (gold.isNotEmpty) ...[
          const SizedBox(height: 22),
          KaraSectionTitle(
            title: 'طلا و نقره',
            subtitle: 'قیمت هر گرم طلای ۱۸ عیار و هر اونس نقره',
            icon: Icons.workspace_premium_rounded,
          ),
          _RateGrid(items: gold, accent: const Color(0xFFFFB800), delay: 60),
        ],
        if (crypto.isNotEmpty) ...[
          const SizedBox(height: 22),
          KaraSectionTitle(
            title: 'رمزارزها',
            subtitle: 'قیمت لحظه‌ای بر پایه دلار آزاد',
            icon: Icons.currency_bitcoin_rounded,
          ),
          _RateGrid(items: crypto, accent: const Color(0xFF8B5CF6), delay: 120),
        ],
        if (crypto.isEmpty && gold.isEmpty && forex.isEmpty)
          const KaraEmpty(
            icon: Icons.cloud_off_rounded,
            title: 'نرخی در دسترس نیست',
            message: 'در حال حاضر سرویس‌های نرخ‌دهی پاسخ نمی‌دهند. لطفاً کمی بعد دوباره تلاش کنید.',
          ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            'منبع داده: سرور کارا — نرخ‌ها هر بار با بازار به‌روز می‌شوند.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
          ),
        ),
      ],
    );
  }
}

class _UsdHero extends StatelessWidget {
  final Object? rate;
  final String updated;
  const _UsdHero({required this.rate, required this.updated});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final usdVal = num.tryParse('$rate') ?? 0;
    return KaraCard(
      glowing: true,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(99),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 7, color: Color(0xFF10B981)),
                SizedBox(width: 5),
                Text('زنده · به‌روزرسانی خودکار', style: TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'], fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF10B981), Color(0xFF059669)],
              ),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.65), width: 1.8),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: 0.35),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: const Icon(Icons.attach_money_rounded, size: 30, color: Colors.white),
          ),
          const SizedBox(height: 10),
          Text(
            'دلار آمریکا',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'نرخ پایه محاسبه همه ارزها',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  faFormatInt(usdVal),
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'],
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'تومان',
                  style: TextStyle(color: c.textSecondary, fontSize: 14, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
                ),
              ],
            ),
          ),
          if (updated.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.schedule_rounded, size: 13, color: c.textSecondary),
                const SizedBox(width: 5),
                Text(
                  'آخرین به‌روزرسانی: ${faDigits(updated)}',
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RateGrid extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final Color accent;
  final int delay;
  const _RateGrid({required this.items, required this.accent, this.delay = 0});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.62,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) => _RateTile(
        item: items[i],
        accent: accent,
      )
          .animate(delay: (delay + i * 45).ms)
          .fadeIn(duration: 380.ms)
          .slideY(begin: 0.10, end: 0, curve: Curves.easeOutCubic),
    );
  }
}

Color _currencyColor(String symbol, Color fallback) {
  switch (symbol.toUpperCase()) {
    case 'BTC':
    case 'BCH':
      return const Color(0xFFF7931A);
    case 'ETH':
      return const Color(0xFF627EEA);
    case 'USDT':
    case 'USDC':
      return const Color(0xFF26A17B);
    case 'SOL':
      return const Color(0xFF9945FF);
    case 'DOGE':
      return const Color(0xFFC2A633);
    case 'XMR':
      return const Color(0xFFFF6600);
    case 'XRP':
      return const Color(0xFF00AAE4);
    case 'TRX':
      return const Color(0xFFEF0027);
    case 'TON':
      return const Color(0xFF0098EA);
    case 'BNB':
      return const Color(0xFFF3BA2F);
    case 'LTC':
      return const Color(0xFF345D9D);
    case 'XAU':
    case 'GOLD':
    case 'SEKKE':
    case 'EMAMI':
      return const Color(0xFFF59E0B);
    case 'XAG':
    case 'SILVER':
      return const Color(0xFF94A3B8);
    default:
      return fallback;
  }
}

String _currencyLogo(String symbol) {
  final s = symbol.toUpperCase();
  const map = <String, String>{
    'USD': 'USD',
    'EUR': 'EUR',
    'GBP': 'GBP',
    'AED': 'AED',
    'TRY': 'TRY',
    'CAD': 'CAD',
    'CHF': 'CHF',
    'JPY': 'JPY',
    'CNY': 'CNY',
    'RUB': 'RUB',
    'AUD': 'AUD',
    'SAR': 'SAR',
    'KWD': 'KWD',
    'QAR': 'QAR',
    'OMR': 'OMR',
    'IQD': 'IQD',
    'AFN': 'AFN',
    'INR': 'INR',
    'PKR': 'PKR',
    'GEL': 'GEL',
    'AZN': 'AZN',
    'AMD': 'AMD',
    'SEK': 'SEK',
    'NOK': 'NOK',
    'BTC': 'BTC',
    'ETH': 'ETH',
    'USDT': 'USDT',
    'USDC': 'USDC',
    'TRX': 'TRX',
    'TON': 'TON',
    'BNB': 'BNB',
    'SOL': 'SOL',
    'XMR': 'XMR',
    'XRP': 'XRP',
    'DOGE': 'DOGE',
    'ADA': 'ADA',
    'LTC': 'LTC',
    'BCH': 'BCH',
    'AVAX': 'AVAX',
    'LINK': 'LINK',
    'DOT': 'DOT',
    'MATIC': 'MATIC',
    'SHIB': 'SHIB',
    'XAU': '18K',
    'GOLD': '18K',
    'GERAM18': '18K',
    'SEKKE': 'COIN',
    'EMAMI': 'COIN',
    'BAHAR': 'COIN',
    'NIM': 'COIN',
    'ROB': 'COIN',
    'OUNCE': 'OZ',
    'XAG': 'AG',
    'SILVER': 'AG',
    'XPT': 'PT',
    'XPD': 'PD',
  };
  if (map.containsKey(s)) return map[s]!;
  return s.length >= 3 ? s.substring(0, 3) : (s.isNotEmpty ? s : 'FX');
}

IconData? _currencyIcon(String symbol) {
  switch (symbol.toUpperCase()) {
    case 'USD':
    case 'USDC':
      return Icons.attach_money_rounded;
    case 'EUR':
      return Icons.euro_rounded;
    case 'GBP':
      return Icons.currency_pound_rounded;
    case 'TRY':
      return Icons.currency_lira_rounded;
    case 'JPY':
    case 'CNY':
      return Icons.currency_yen_rounded;
    case 'RUB':
      return Icons.currency_ruble_rounded;
    case 'BTC':
    case 'BCH':
      return Icons.currency_bitcoin_rounded;
    case 'TON':
    case 'XAU':
    case 'GOLD':
      return Icons.diamond_rounded;
    default:
      return null;
  }
}

class _RateTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final Color accent;
  const _RateTile({required this.item, required this.accent});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final price = num.tryParse('${item['price'] ?? 0}') ?? 0;
    final change = (item['change'] as num?)?.toDouble() ?? 0;
    final up = change >= 0;
    final sym = '${item['symbol'] ?? ''}';
    final logo = _currencyLogo(sym);
    final badgeColor = _currencyColor(sym, accent);

    return KaraCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      badgeColor.withValues(alpha: 0.30),
                      badgeColor.withValues(alpha: 0.12),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.55), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: badgeColor.withValues(alpha: 0.22),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: _currencyIcon(sym) != null
                    ? Icon(_currencyIcon(sym), size: 20, color: badgeColor)
                    : Text(
                        logo,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: '',
                          fontSize: logo.length >= 4 ? 9 : 10.5,
                          color: badgeColor,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.2,
                        ),
                      ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sym,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'],
                      ),
                    ),
                    Text(
                      '${item['name'] ?? ''}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
                    ),
                  ],
                ),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              karaDigits(karaMoney(price)),
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.bold,
                fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'],
              ),
            ),
          ),
          Row(
            children: [
              Icon(
                up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                size: 14,
                color: up ? c.success : c.danger,
              ),
              const SizedBox(width: 4),
              Text(
                faDigits('${up ? '+' : ''}${change.toStringAsFixed(2)}٪'),
                style: TextStyle(
                  color: up ? c.success : c.danger,
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'],
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Text(
                'تومان',
                style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const KaraSkeleton(height: 130, radius: 20),
        const SizedBox(height: 22),
        for (var i = 0; i < 4; i++) ...[
          const KaraSkeleton(height: 96, radius: 20),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 8),
        Center(
          child: CircularProgressIndicator(color: c.primary),
        ),
      ],
    );
  }
}

List<Map<String, dynamic>> _list(Object? raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}
