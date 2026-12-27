import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' as intl;
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

final _nf = intl.NumberFormat('#,###');

const List<String> _faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

/// Converts ASCII digits inside [input] into Persian digits.
String _fa(String input) {
  return input.replaceAllMapped(RegExp(r'[0-9]'), (m) => _faDigits[int.parse(m.group(0)!)]);
}

/// Formats a Toman amount with thousands separators and Persian digits.
String _toman(num value) => _fa(_nf.format(value.round()));

/// Parses a user typed amount (may contain Persian/Arabic digits or commas).
int? _parseAmount(String raw) {
  var s = raw.replaceAll(',', '').replaceAll('،', '').trim();
  if (s.isEmpty) return null;
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final fi = fa.indexOf(ch);
    final ai = ar.indexOf(ch);
    if (fi >= 0) {
      buf.write(fi);
    } else if (ai >= 0) {
      buf.write(ai);
    } else if ('0123456789'.contains(ch)) {
      buf.write(ch);
    } else {
      return null;
    }
  }
  final v = int.tryParse(buf.toString());
  if (v == null || v <= 0) return null;
  return v;
}

/// Converts a Gregorian date into a readable Jalali label, e.g. «۱۳ آذر ۱۴۰۳».
String _jalaliLabel(DateTime dt) {
  try {
    final jalali = Jalali.fromDateTime(dt);
    final f = JalaliFormatter(jalali);
    return _fa('${f.d} ${f.mN} ${f.yyyy}');
  } catch (_) {
    return _fa('${dt.year}/${dt.month}/${dt.day}');
  }
}

/// Same as [_jalaliLabel] but grouped friendly (short form).
String _jalaliShort(DateTime dt) {
  try {
    final jalali = Jalali.fromDateTime(dt);
    final f = JalaliFormatter(jalali);
    return _fa('${f.yyyy}/${f.mm}/${f.dd}');
  } catch (_) {
    return _fa('${dt.year}/${dt.month}/${dt.day}');
  }
}

DateTime? _txDate(Map<String, dynamic> tx) {
  final raw = tx['created_at'] ?? tx['createdAt'] ?? tx['date'] ?? tx['datetime'];
  if (raw is String && raw.trim().isNotEmpty) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed != null) return parsed;
  }
  if (raw is int) {
    return DateTime.fromMillisecondsSinceEpoch(raw < 100000000000 ? raw * 1000 : raw);
  }
  return null;
}

/// Maps the raw transaction type/reason/title to one of the filter buckets.
String _txBucket(Map<String, dynamic> tx) {
  final raw = [
    tx['type'],
    tx['category'],
    tx['kind'],
    tx['reason'],
    tx['product_label'],
    tx['title'],
    tx['description'],
  ].where((e) => e != null).join(' ').toLowerCase();
  final amount = num.tryParse('${tx['amount'] ?? 0}') ?? 0;

  if (raw.contains('withdraw') || raw.contains('برداشت')) return 'withdraw';
  if (raw.contains('purchase') ||
      raw.contains('vpn') ||
      raw.contains('renew') ||
      raw.contains('buy') ||
      raw.contains('plan') ||
      raw.contains('خرید') ||
      raw.contains('تمدید') ||
      raw.contains('قندشکن')) {
    return 'purchase';
  }
  if (raw.contains('charge') ||
      raw.contains('deposit') ||
      raw.contains('topup') ||
      raw.contains('admin_add') ||
      raw.contains('refund') ||
      raw.contains('شارژ') ||
      raw.contains('افزایش موجودی') ||
      raw.contains('بازگشت وجه')) {
    return 'charge';
  }
  if (raw.contains('receipt') || raw.contains('card') || raw.contains('pay') || raw.contains('پرداخت')) {
    return 'payment';
  }
  if (raw.contains('admin_adjust') || raw.contains('admin_sub')) {
    return amount >= 0 ? 'charge' : 'withdraw';
  }
  if (amount > 0) return 'charge';
  if (amount < 0) return 'purchase';
  return 'other';
}

String _txBucketLabel(String bucket) {
  switch (bucket) {
    case 'charge':
      return 'شارژ';
    case 'purchase':
      return 'خرید';
    case 'payment':
      return 'پرداخت';
    case 'withdraw':
      return 'برداشت';
    default:
      return 'سایر';
  }
}

/// Returns the status chip label + color for a transaction.
({String label, Color color}) _txStatus(Map<String, dynamic> tx, KaraColors c) {
  final raw = (tx['status'] ?? tx['state'] ?? 'success').toString().toLowerCase();
  if (raw.contains('fail') || raw.contains('error') || raw.contains('reject') || raw.contains('ناموفق')) {
    return (label: 'ناموفق', color: c.danger);
  }
  if (raw.contains('pend') || raw.contains('wait') || raw.contains('progress') || raw.contains('انتظار')) {
    return (label: 'در انتظار', color: c.warning);
  }
  return (label: 'موفق', color: c.success);
}

// ---------------------------------------------------------------------------
// gateways
// ---------------------------------------------------------------------------

class _Gateway {
  final String id;
  final String name;
  final String caption;
  final Color color;
  final IconData icon;

  const _Gateway({
    required this.id,
    required this.name,
    required this.caption,
    required this.color,
    required this.icon,
  });
}

const List<_Gateway> _gateways = [
  _Gateway(
    id: 'zarinpal',
    name: 'زرین‌پال',
    caption: 'پرداخت آنلاین و امن',
    color: Color(0xFFDDAA33),
    icon: Icons.account_balance_wallet_rounded,
  ),
  _Gateway(
    id: 'cubipal',
    name: 'کیوبی‌پال',
    caption: 'کارت‌های عضو شتاب',
    color: Color(0xFF06B6D4),
    icon: Icons.credit_card_rounded,
  ),
  _Gateway(
    id: 'card',
    name: 'کارت به کارت',
    caption: 'واریز و ارسال رسید',
    color: Color(0xFF10B981),
    icon: Icons.payments_rounded,
  ),
  _Gateway(
    id: 'crypto',
    name: 'ارز دیجیتال',
    caption: 'پرداخت خودکار کریپتو',
    color: Color(0xFFF59E0B),
    icon: Icons.currency_bitcoin_rounded,
  ),
  _Gateway(
    id: 'cafebazaar',
    name: 'کافه بازار',
    caption: 'پرداخت درون‌برنامه‌ای',
    color: Color(0xFF16A34A),
    icon: Icons.storefront_rounded,
  ),
  _Gateway(
    id: 'myket',
    name: 'مایکت',
    caption: 'پرداخت درون‌برنامه‌ای',
    color: Color(0xFF2563EB),
    icon: Icons.shopping_bag_rounded,
  ),
];

_Gateway _gatewayById(String id) => _gateways.firstWhere((g) => g.id == id, orElse: () => _gateways.first);

const String _destinationCard = '6037-9975-1234-5678';
const String _destinationBank = 'بانک ملت — حساب شرکتی کارا';
const String _demoCryptoAddress = 'bc1qkara9x5demo0wallet9address7kara8demo';

// ---------------------------------------------------------------------------
// screen
// ---------------------------------------------------------------------------

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> with WidgetsBindingObserver {
  int _balance = 0;
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _serverCards = [];
  List<_Gateway> _activeGateways = [];
  bool _loading = true;
  String _filter = 'all';

  /// A light poll so a payment that the bot confirms reaches the app right
  /// away — the balance and the transaction list stay in sync with the server
  /// without the user pulling to refresh.
  Timer? _poll;
  static const _pollInterval = Duration(seconds: 6);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadWallet();
    _startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      _loadWallet(silent: true);
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _poll?.cancel();
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(_pollInterval, (_) {
      if (mounted && !_loading) _loadWallet(silent: true);
    });
  }

  Future<void> _loadWallet({bool silent = false}) async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      if (!mounted) return;
      setState(() {
        _transactions = [];
        _balance = 0;
        _loading = false;
      });
      return;
    }
    try {
      final data = await app.api.getWallet();
      var txs = List<Map<String, dynamic>>.from(data['transactions'] ?? const []);
      if (txs.isEmpty) {
        try {
          final txData = await app.api.getTransactions(page: 1, limit: 50);
          txs = List<Map<String, dynamic>>.from(txData['transactions'] ?? const []);
        } catch (_) {/* keep wallet transactions */}
      }
      if (!mounted) return;
      final balance = (data['balance'] as num?)?.round() ?? 0;
      final cards = List<Map<String, dynamic>>.from(
        (data['cards'] as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      );
      final coins = List<Map<String, dynamic>>.from(
        (data['coins'] as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      );
      final rawMethods = (data['methods'] as List? ?? const []);
      final synced = _buildSyncedGateways(rawMethods, cards, coins);
      final prevBalance = _balance;
      final shouldCelebrate = silent && !_loading && balance > prevBalance;
      setState(() {
        // A silent poll must not wipe the screen while the user is reading it.
        if (silent) {
          _balance = balance;
          if (txs.isNotEmpty) _transactions = txs;
          _serverCards = cards;
          _activeGateways = synced;
          return;
        }
        _balance = balance;
        _transactions = txs;
        _serverCards = cards;
        _activeGateways = synced;
        _loading = false;
      });
      if (shouldCelebrate) {
        _showChargeCelebration(balance - prevBalance, balance);
      }
    } catch (_) {
      if (!mounted) return;
      if (silent) return;
      setState(() {
        _balance = 0;
        _transactions = [];
        _activeGateways = [];
        _loading = false;
      });
    }
  }

  void _showChargeCelebration(int addedAmount, int newBalance) {
    if (!mounted) return;
    karaToast(
      context,
      'کیف پول شما +${_toman(addedAmount)} تومان شارژ شد! موجودی جدید: ${_toman(newBalance)} تومان',
    );
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'charge_ok',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 360),
      pageBuilder: (ctx, _, __) {
        Future.delayed(const Duration(milliseconds: 4200), () {
          if (ctx.mounted && Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
        });
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 300,
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.55), width: 1.4),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.30),
                    blurRadius: 32,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.6), width: 1.8),
                    ),
                    child: const Icon(Icons.check_rounded, color: Color(0xFF34D399), size: 38),
                  ).animate().scale(duration: 420.ms, curve: Curves.easeOutBack),
                  const SizedBox(height: 16),
                  const Text(
                    'کیف پول شما شارژ شد!',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '+${_toman(addedAmount)} تومان',
                    style: const TextStyle(color: Color(0xFF34D399), fontSize: 22, fontWeight: FontWeight.w900, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ).animate().fadeIn(delay: 120.ms).slideY(begin: 0.25, end: 0),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'موجودی جدید: ${_toman(newBalance)} تومان',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('عالیه!', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return ScaleTransition(scale: curved, child: FadeTransition(opacity: anim, child: child));
      },
    );
  }

  List<_Gateway> _buildSyncedGateways(
    List<dynamic> rawMethods,
    List<Map<String, dynamic>> cards,
    List<Map<String, dynamic>> coins,
  ) {
    final result = <_Gateway>[];
    final seen = <String>{};

    void addById(String id, {String? name, String? caption}) {
      final key = id.toLowerCase().trim();
      if (key.isEmpty || seen.contains(key)) return;
      seen.add(key);
      if (key == 'card' || key == 'card_to_card' || key == 'c2c') {
        final bank = cards.isNotEmpty ? (cards.first['bank_name']?.toString() ?? '') : '';
        result.add(_Gateway(
          id: 'card',
          name: name?.isNotEmpty == true ? name! : 'کارت به کارت',
          caption: caption?.isNotEmpty == true
              ? caption!
              : (bank.isNotEmpty ? bank : 'واریز و ارسال رسید'),
          color: const Color(0xFF10B981),
          icon: Icons.payments_rounded,
        ));
      } else if (key == 'zarinpal') {
        result.add(_Gateway(
          id: 'zarinpal',
          name: name?.isNotEmpty == true ? name! : 'زرین‌پال',
          caption: caption?.isNotEmpty == true ? caption! : 'پرداخت آنلاین و امن',
          color: const Color(0xFFDDAA33),
          icon: Icons.account_balance_wallet_rounded,
        ));
      } else if (key == 'cubipal' || key == 'aqayepardakht' || key == 'zibal') {
        result.add(_Gateway(
          id: key,
          name: name?.isNotEmpty == true ? name! : (key == 'cubipal' ? 'کیوبی‌پال' : key),
          caption: caption?.isNotEmpty == true ? caption! : 'کارت‌های عضو شتاب',
          color: const Color(0xFF06B6D4),
          icon: Icons.credit_card_rounded,
        ));
      } else if (key == 'crypto' || key == 'nowpayments' || key == 'oxapay' || key == 'usdt') {
        result.add(_Gateway(
          id: 'crypto',
          name: name?.isNotEmpty == true ? name! : 'ارز دیجیتال',
          caption: caption?.isNotEmpty == true ? caption! : 'پرداخت رمزارزی',
          color: const Color(0xFFF59E0B),
          icon: Icons.currency_bitcoin_rounded,
        ));
      } else {
        result.add(_Gateway(
          id: key,
          name: name?.isNotEmpty == true ? name! : key,
          caption: caption?.isNotEmpty == true ? caption! : 'درگاه پرداخت',
          color: const Color(0xFF6366F1),
          icon: Icons.account_balance_rounded,
        ));
      }
    }

    for (final m in rawMethods) {
      if (m is Map) {
        final id = (m['id'] ?? m['key'] ?? m['method'] ?? m['code'] ?? '').toString();
        final name = (m['title'] ?? m['name'] ?? '').toString();
        final caption = (m['caption'] ?? m['subtitle'] ?? m['description'] ?? '').toString();
        addById(id, name: name, caption: caption);
      } else if (m is String) {
        addById(m);
      }
    }

    if (cards.isNotEmpty) {
      addById('card');
    }
    if (coins.isNotEmpty) {
      addById('crypto');
    }

    return result;
  }

  List<Map<String, dynamic>> _demoTransactions() {
    final now = DateTime.now();
    Map<String, dynamic> t(String title, int amount, String type, String status, DateTime at) => {
          'title': title,
          'description': title,
          'amount': amount,
          'type': type,
          'status': status,
          'created_at': at.toIso8601String(),
        };

    return [
      t('شارژ کیف‌پول از طریق زرین‌پال', 1000000, 'charge', 'success', now.subtract(const Duration(hours: 3))),
      t('خرید پلن VPN طلایی', -220000, 'purchase', 'success', now.subtract(const Duration(days: 1, hours: 2))),
      t('پرداخت قبض برق', -85000, 'payment', 'pending', now.subtract(const Duration(days: 2, hours: 5))),
      t('شارژ کیف‌پول از طریق کارت به کارت', 500000, 'charge', 'success', now.subtract(const Duration(days: 4))),
      t('برداشت به کارت بانک ملت', -300000, 'withdraw', 'success', now.subtract(const Duration(days: 6))),
      t('خرید آگهی ویژه «فروش فوری خودرو»', -50000, 'purchase', 'success', now.subtract(const Duration(days: 8))),
      t('شارژ کیف‌پول با ارز دیجیتال', 750000, 'charge', 'failed', now.subtract(const Duration(days: 11))),
      t('پرداخت هزینه اشتراک کلاس', -120000, 'payment', 'success', now.subtract(const Duration(days: 14))),
      t('خرید پلن VPN نقره‌ای', -120000, 'purchase', 'success', now.subtract(const Duration(days: 21))),
      t('شارژ کیف‌پول از طریق کیوبی‌پال', 2000000, 'charge', 'success', now.subtract(const Duration(days: 30))),
    ];
  }

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'all') return _transactions;
    return _transactions.where((tx) => _txBucket(tx) == _filter).toList();
  }

  Map<String, dynamic>? get _lastChargeTx {
    for (final tx in _transactions) {
      final amount = (tx['amount'] as num?)?.round() ?? 0;
      if (amount > 0 && _txBucket(tx) == 'charge') return tx;
    }
    for (final tx in _transactions) {
      final amount = (tx['amount'] as num?)?.round() ?? 0;
      if (amount > 0) return tx;
    }
    return null;
  }

  int get _lastChargeAmount {
    final tx = _lastChargeTx;
    return tx == null ? 0 : ((tx['amount'] as num?)?.round() ?? 0);
  }

  String get _lastChargeLabel {
    final tx = _lastChargeTx;
    if (tx == null) return '—';
    final d = _txDate(tx);
    return d == null ? '—' : _jalaliShort(d);
  }

  void _openDeposit({String? method}) {
    final available = _activeGateways.isNotEmpty ? _activeGateways : _gateways;
    final initial = method ?? available.first.id;
    final card = _serverCards.isNotEmpty ? _serverCards.first : null;
    final cardNumber = card != null ? (card['card_number']?.toString() ?? '') : '';
    final bankName = card != null ? (card['bank_name']?.toString() ?? '') : '';
    final holderName = card != null ? (card['holder_name']?.toString() ?? '') : '';
    final bankLabel = [bankName, holderName].where((s) => s.isNotEmpty).join(' — ');
    showModalBottomSheet(
      context: context,
      backgroundColor: KaraColors.of(context).card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => _DepositSheet(
        initialMethod: initial,
        gateways: available,
        cardNumber: cardNumber.isNotEmpty ? cardNumber : _destinationCard,
        bankLabel: bankLabel.isNotEmpty ? bankLabel : _destinationBank,
      ),
    ).then((_) {
      if (mounted) _loadWallet();
    });
  }

  void _openWithdraw() {
    showModalBottomSheet(
      context: context,
      backgroundColor: KaraColors.of(context).card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => const _WithdrawSheet(),
    ).then((_) {
      if (mounted) _loadWallet();
    });
  }

  void _openReceipts() {
    showModalBottomSheet(
      context: context,
      backgroundColor: KaraColors.of(context).card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => _ReceiptsSheet(transactions: _transactions),
    );
  }

  void _openMyCard() {
    final app = context.read<AppProvider>();
    showModalBottomSheet(
      context: context,
      backgroundColor: KaraColors.of(context).card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => _MyCardSheet(holder: app.phone ?? 'کاربر کارا'),
    );
  }

  void _scrollToHistory() {
    final target = _historyKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    }
  }

  final _historyKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text('کیف‌پول', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
        centerTitle: true,
      ),
      body: (!context.watch<AppProvider>().isLoggedIn || context.watch<AppProvider>().isGuest)
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B00).withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.lock_outline_rounded, size: 32, color: Color(0xFFFF6B00)),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'ورود به کیف پول',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 17, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'برای مشاهده موجودی، تراکنش‌ها و استفاده از درگاه‌های پرداخت ابتدا وارد حساب کاربری خود شوید یا ثبت‌نام کنید.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, height: 1.7, color: c.textSecondary),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF6B00),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () => Navigator.of(context).pushNamed('/login'),
                          icon: const Icon(Icons.login_rounded),
                          label: const Text('ورود / ثبت‌نام', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : RefreshIndicator(
              onRefresh: _loadWallet,
              color: c.primary,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 116),
                children: [
                  _BalanceCard(
                    c: c,
                    balance: _balance,
                    txCount: _transactions.length,
                    lastChargeAmount: _lastChargeAmount,
                    lastChargeLabel: _lastChargeLabel,
                  ).animate().fadeIn(duration: 500.ms).scale(begin: const Offset(0.96, 0.96), curve: Curves.easeOutCubic),
                  const SizedBox(height: 14),
                  _WithdrawButton(c: c, onTap: _openWithdraw).animate().fadeIn(delay: 80.ms),
                  const SizedBox(height: 14),
                  _QuickActions(
                    c: c,
                    onCharge: _openDeposit,
                    onHistory: _scrollToHistory,
                    onReceipts: _openReceipts,
                    onMyCard: _openMyCard,
                  ).animate().fadeIn(delay: 120.ms, duration: 400.ms),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('درگاه‌های پرداخت', style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                      Text('${_fa(_activeGateways.length.toString())} روش پرداخت', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_activeGateways.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Text(
                        'در حال حاضر درگاه فعالی ثبت نشده است.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      ),
                    )
                  else if (_activeGateways.length == 1)
                    Builder(builder: (_) {
                      final gw = _activeGateways.first;
                      return Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          onTap: () => _openDeposit(method: gw.id),
                          borderRadius: BorderRadius.circular(20),
                          child: Ink(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  gw.color.withValues(alpha: c.isDark ? 0.20 : 0.12),
                                  c.card,
                                ],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: gw.color.withValues(alpha: 0.42), width: 1.3),
                              boxShadow: [
                                BoxShadow(
                                  color: gw.color.withValues(alpha: 0.14),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [gw.color, gw.color.withValues(alpha: 0.72)],
                                      begin: Alignment.topRight,
                                      end: Alignment.bottomLeft,
                                    ),
                                    borderRadius: BorderRadius.circular(15),
                                    boxShadow: [
                                      BoxShadow(
                                        color: gw.color.withValues(alpha: 0.30),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Icon(gw.icon, size: 25, color: Colors.white),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        gw.name,
                                        style: TextStyle(color: c.textPrimary, fontSize: 15, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        gw.caption,
                                        style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: gw.color.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: gw.color.withValues(alpha: 0.32)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'پرداخت',
                                        style: TextStyle(color: gw.color, fontSize: 11.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                      ),
                                      const SizedBox(width: 3),
                                      Icon(Icons.chevron_left_rounded, size: 16, color: gw.color),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ).animate().fadeIn(delay: 160.ms).slideY(begin: 0.08, end: 0);
                    })
                  else
                    GridView.count(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      childAspectRatio: 1.4,
                      children: _activeGateways.asMap().entries.map((e) {
                        return _GatewayTile(
                          c: c,
                          gateway: e.value,
                          onTap: () => _openDeposit(method: e.value.id),
                        ).animate().fadeIn(delay: (200 + e.key * 80).ms).scale(begin: const Offset(0.94, 0.94));
                      }).toList(),
                    ),
                  const SizedBox(height: 24),
                  KeyedSubtree(
                    key: _historyKey,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('تراکنش‌ها', style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                        Text('${_fa(_transactions.length.toString())} مورد', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _FilterChips(
                    c: c,
                    selected: _filter,
                    onSelect: (f) => setState(() => _filter = f),
                  ).animate().fadeIn(delay: 300.ms),
                  const SizedBox(height: 14),
                  ..._buildHistory(c),
                ],
              ),
            ),
    );
  }

  List<Widget> _buildHistory(KaraColors c) {
    final txs = _filtered;
    if (txs.isEmpty) {
      return [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            children: [
              Icon(Icons.receipt_long_rounded, size: 46, color: c.textSecondary.withValues(alpha: 0.6)),
              const SizedBox(height: 12),
              Text('تراکنشی در این بخش نیست', style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              const SizedBox(height: 6),
              Text('با انتخاب فیلترهای دیگر، تراکنش‌های بیشتری را ببینید', textAlign: TextAlign.center, style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
            ],
          ),
        ),
      ];
    }

    // group by day, preserving the original ordering
    final groups = <String, List<Map<String, dynamic>>>{};
    final groupMeta = <String, DateTime?>{};
    for (final tx in txs) {
      final d = _txDate(tx);
      final key = d == null ? 'نامشخص' : _jalaliShort(d);
      groups.putIfAbsent(key, () => <Map<String, dynamic>>[]).add(tx);
      groupMeta[key] = d;
    }

    final widgets = <Widget>[];
    var index = 0;
    for (final entry in groups.entries) {
      final d = groupMeta[entry.key];
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 4),
          child: Row(
            children: [
              Icon(Icons.today_rounded, size: 14, color: c.textSecondary),
              const SizedBox(width: 6),
              Text(
                d == null ? entry.key : _jalaliLabel(d),
                style: TextStyle(color: c.textSecondary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
              ),
              const SizedBox(width: 8),
              Expanded(child: Container(height: 1, color: c.cardBorder)),
            ],
          ),
        ),
      );
      for (final tx in entry.value) {
        widgets.add(
          _TxRow(c: c, tx: tx).animate().fadeIn(delay: (index * 60).ms).slideX(begin: 0.05, end: 0),
        );
        index++;
      }
      widgets.add(const SizedBox(height: 8));
    }
    return widgets;
  }
}

// ---------------------------------------------------------------------------
// balance card
// ---------------------------------------------------------------------------

class _BalanceCard extends StatefulWidget {
  final KaraColors c;
  final int balance;
  final int txCount;
  final int lastChargeAmount;
  final String lastChargeLabel;

  const _BalanceCard({
    required this.c,
    required this.balance,
    required this.txCount,
    required this.lastChargeAmount,
    required this.lastChargeLabel,
  });

  @override
  State<_BalanceCard> createState() => _BalanceCardState();
}

class _BalanceCardState extends State<_BalanceCard> with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF111827)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.35),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned(
              top: -70,
              left: -50,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFF6B00).withValues(alpha: 0.38),
                      const Color(0xFFFF6B00).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -60,
              right: -40,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF38BDF8).withValues(alpha: 0.16),
                      const Color(0xFF38BDF8).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B00).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.4)),
                        ),
                        child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFFFF8A33), size: 21),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'کیف پول کارا',
                              style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'قابل استفاده در تمام سرویس‌ها',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.nfc_rounded, color: Colors.white.withValues(alpha: 0.55), size: 22),
                    ],
                  ),
                  const SizedBox(height: 22),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _toman(widget.balance),
                      style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                    ),
                    const SizedBox(width: 6),
                    Text('تومان', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _MiniStat(
                        icon: Icons.receipt_long_rounded,
                        label: 'تعداد تراکنش',
                        value: _fa(widget.txCount.toString()),
                      ),
                    ),
                    Container(width: 1, height: 30, color: Colors.white.withValues(alpha: 0.2)),
                    Expanded(
                      child: _MiniStat(
                        icon: Icons.bolt_rounded,
                        label: 'آخرین شارژ',
                        value: widget.lastChargeAmount > 0 ? '${_toman(widget.lastChargeAmount)} • ${widget.lastChargeLabel}' : '—',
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
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MiniStat({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.7)),
            const SizedBox(width: 5),
            Flexible(
              child: Text(label, textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
            ),
          ],
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: Text(value, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// withdraw button
// ---------------------------------------------------------------------------

class _WithdrawButton extends StatelessWidget {
  final KaraColors c;
  final VoidCallback onTap;

  const _WithdrawButton({required this.c, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: c.glass,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.arrow_upward_rounded, size: 19, color: c.danger),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('برداشت از کیف‌پول', style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  const SizedBox(height: 2),
                  Text('درخواست واریز به کارت بانکی', style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded, color: c.textSecondary, size: 20),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// quick actions
// ---------------------------------------------------------------------------

class _QuickActions extends StatelessWidget {
  final KaraColors c;
  final VoidCallback onCharge;
  final VoidCallback onHistory;
  final VoidCallback onReceipts;
  final VoidCallback onMyCard;

  const _QuickActions({
    required this.c,
    required this.onCharge,
    required this.onHistory,
    required this.onReceipts,
    required this.onMyCard,
  });

  @override
  Widget build(BuildContext context) {
    final items = <_QuickActionItem>[
      _QuickActionItem(icon: Icons.add_circle_rounded, label: 'شارژ کیف‌پول', color: c.primary, onTap: onCharge),
      _QuickActionItem(icon: Icons.history_rounded, label: 'تاریخچه', color: const Color(0xFF06B6D4), onTap: onHistory),
      _QuickActionItem(icon: Icons.receipt_rounded, label: 'رسیدها', color: const Color(0xFF10B981), onTap: onReceipts),
      _QuickActionItem(icon: Icons.credit_card_rounded, label: 'کارت من', color: const Color(0xFF8B5CF6), onTap: onMyCard),
    ];

    return Row(
      children: items.asMap().entries.map((e) {
        return Expanded(
          child: Padding(
            padding: EdgeInsetsDirectional.only(end: e.key == items.length - 1 ? 0 : 8),
            child: _QuickActionTile(c: c, item: e.value),
          ),
        );
      }).toList(),
    );
  }
}

class _QuickActionItem {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionItem({required this.icon, required this.label, required this.color, required this.onTap});
}

class _QuickActionTile extends StatelessWidget {
  final KaraColors c;
  final _QuickActionItem item;

  const _QuickActionTile({required this.c, required this.item});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardBorder),
            boxShadow: c.shadow,
          ),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [item.color.withValues(alpha: 0.20), item.color.withValues(alpha: 0.08)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: item.color.withValues(alpha: 0.22)),
                ),
                child: Icon(item.icon, size: 20, color: item.color),
              ),
              const SizedBox(height: 8),
              Text(
                item.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.textPrimary, fontSize: 10.5, height: 1.25, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// gateway tile
// ---------------------------------------------------------------------------

class _GatewayTile extends StatelessWidget {
  final KaraColors c;
  final _Gateway gateway;
  final VoidCallback onTap;

  const _GatewayTile({required this.c, required this.gateway, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: gateway.color.withValues(alpha: 0.35), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: gateway.color.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [gateway.color.withValues(alpha: 0.22), gateway.color.withValues(alpha: 0.08)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: gateway.color.withValues(alpha: 0.25)),
                ),
                child: Icon(gateway.icon, size: 23, color: gateway.color),
              ),
              const SizedBox(height: 10),
              Text(
                gateway.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
              ),
            const SizedBox(height: 2),
            Text(
              gateway.caption,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

// ---------------------------------------------------------------------------
// filter chips
// ---------------------------------------------------------------------------

class _FilterChips extends StatelessWidget {
  final KaraColors c;
  final String selected;
  final ValueChanged<String> onSelect;

  const _FilterChips({required this.c, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    const filters = [
      ('all', 'همه'),
      ('charge', 'شارژ'),
      ('purchase', 'خرید'),
      ('payment', 'پرداخت'),
      ('withdraw', 'برداشت'),
    ];
    final idx = filters.indexWhere((f) => f.$1 == selected).clamp(0, filters.length - 1);
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.cardBorder),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final segW = box.maxWidth / filters.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                top: 0,
                bottom: 0,
                right: idx * segW,
                width: segW,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: c.primaryGradient,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(color: c.primary.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 2)),
                    ],
                  ),
                ),
              ),
              Row(
                children: filters.map((f) {
                  final isSelected = selected == f.$1;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(f.$1),
                      child: Center(
                        child: Text(
                          f.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isSelected ? Colors.white : c.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'Poppins',
                            fontFamilyFallback: const ['Shabnam'],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// transaction row
// ---------------------------------------------------------------------------

class _TxRow extends StatelessWidget {
  final KaraColors c;
  final Map<String, dynamic> tx;

  const _TxRow({required this.c, required this.tx});

  String _prettyTitle(String raw, String bucket) {
    final lower = raw.trim().toLowerCase();
    if (lower.isEmpty || lower == 'purchase') return 'خرید سرویس قندشکن';
    if (lower == 'renew') return 'تمدید سرویس';
    if (lower == 'topup' || lower == 'charge' || lower == 'deposit') return 'شارژ کیف پول';
    if (lower == 'withdraw') return 'برداشت از کیف پول';
    if (lower == 'refund') return 'بازگشت وجه';
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final amount = (tx['amount'] as num?)?.round() ?? 0;
    final isPositive = amount > 0;
    final status = _txStatus(tx, c);
    final bucket = _txBucket(tx);
    final rawTitle = (tx['title'] ?? tx['description'] ?? tx['name'] ?? '').toString();
    final refCode = (tx['ref_code'] ?? '').toString();
    final date = _txDate(tx);
    final dateJalali = (tx['date_jalali'] ?? '').toString().trim();
    final dateLabel = dateJalali.isNotEmpty
        ? _fa(dateJalali)
        : (date == null ? '—' : '${_jalaliShort(date)} • ${_fa('${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}')}');
    final accent = isPositive ? c.success : (bucket == 'purchase' ? c.primary : c.danger);
    final icon = isPositive
        ? Icons.arrow_downward_rounded
        : (bucket == 'purchase' ? Icons.shopping_bag_rounded : Icons.arrow_upward_rounded);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.cardBorder),
        boxShadow: c.shadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: accent.withValues(alpha: 0.22)),
            ),
            child: Icon(icon, color: accent, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _prettyTitle(rawTitle, bucket),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                ),
                if ('${tx['subtitle'] ?? ''}'.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${tx['subtitle']}'.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.textSecondary, fontSize: 11, height: 1.4, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                ],
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.schedule_rounded, size: 12, color: c.textSecondary),
                        const SizedBox(width: 3),
                        Text(
                          dateLabel,
                          style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ],
                    ),
                    if ('${tx['product_label'] ?? ''}'.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: accent.withValues(alpha: 0.25)),
                        ),
                        child: Text(
                          '${tx['product_label']}',
                          style: TextStyle(color: accent, fontSize: 9.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ),
                    if (refCode.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '#$refCode',
                            style: TextStyle(color: c.textSecondary, fontSize: 9.5, fontWeight: FontWeight.w600, fontFamily: 'Poppins'),
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: status.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        status.label,
                        style: TextStyle(color: status.color, fontSize: 9.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isPositive ? '+' : '-'}${_toman(amount.abs())}',
                style: TextStyle(
                  color: isPositive ? c.success : c.danger,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                ),
              ),
              const SizedBox(height: 2),
              Text('تومان', style: TextStyle(color: c.textSecondary, fontSize: 10, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// deposit sheet
// ---------------------------------------------------------------------------

class _DepositSheet extends StatefulWidget {
  final String initialMethod;
  final List<_Gateway> gateways;
  final String cardNumber;
  final String bankLabel;

  const _DepositSheet({
    required this.initialMethod,
    required this.gateways,
    required this.cardNumber,
    required this.bankLabel,
  });

  @override
  State<_DepositSheet> createState() => _DepositSheetState();
}

class _DepositSheetState extends State<_DepositSheet> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _payerCardCtrl = TextEditingController();

  late String _method = widget.initialMethod;
  bool _busy = false;
  String? _error;

  // card-to-card
  Uint8List? _receiptBytes;
  String? _receiptName;

  // crypto
  String? _cryptoAddress;
  double? _cryptoAmount;
  String? _cryptoNetwork;
  int? _expiryMinutes;
  int _secondsLeft = 0;
  Timer? _expiryTimer;
  bool _cryptoDemo = false;

  static const List<({String label, int amount})> _quickAmounts = [
    (label: '۱۰۰ هزار', amount: 100000),
    (label: '۵۰۰ هزار', amount: 500000),
    (label: '۱ میلیون', amount: 1000000),
    (label: '۵ میلیون', amount: 5000000),
  ];

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    _payerCardCtrl.dispose();
    _expiryTimer?.cancel();
    super.dispose();
  }

  int? get _amount => _parseAmount(_amountCtrl.text);

  _Gateway get _gateway => _gatewayById(_method);

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
        backgroundColor: error ? const Color(0xFFEF4444) : const Color(0xFFFF6B00),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _selectMethod(String id) {
    setState(() {
      _method = id;
      _error = null;
      if (id != 'crypto') {
        _expiryTimer?.cancel();
        _expiryTimer = null;
        _cryptoAddress = null;
        _cryptoAmount = null;
        _cryptoNetwork = null;
        _expiryMinutes = null;
        _secondsLeft = 0;
        _cryptoDemo = false;
      }
    });
  }

  void _setQuickAmount(int amount) {
    final formatted = _fa(_nf.format(amount));
    _amountCtrl.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
    setState(() => _error = null);
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    _snack('$label کپی شد');
  }

  // ------------------------------------------------------------ online gates

  Future<void> _payOnline() async {
    final amount = _amount;
    if (amount == null) {
      setState(() => _error = 'مبلغ شارژ را به درستی وارد کنید.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final app = context.read<AppProvider>();
      final res = await app.api.createPaymentIntent(_method, amount);
      final url = (res['redirect_url'] ?? res['payment_url'] ?? res['url'] ?? res['link'])?.toString();
      if (url == null || url.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = 'لینک پرداخت از سرور دریافت نشد. لطفاً دوباره تلاش کنید.';
        });
        return;
      }
      final launched = await launchUrl(Uri.parse(url.trim()), mode: LaunchMode.externalApplication);
      if (!mounted) return;
      setState(() => _busy = false);
      if (launched) {
        _snack('به درگاه پرداخت هدایت شدید.');
      } else {
        _snack('باز کردن لینک پرداخت ممکن نشد.', error: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'خطا در اتصال به درگاه پرداخت. اتصال اینترنت را بررسی کنید.';
      });
    }
  }

  // ------------------------------------------------------------ crypto

  Future<void> _createCrypto() async {
    final amount = _amount;
    if (amount == null) {
      setState(() => _error = 'مبلغ شارژ را به درستی وارد کنید.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final app = context.read<AppProvider>();
      final res = await app.api.createCryptoPayment(amount, 'BTC');
      final address = (res['pay_address'] ?? res['address'] ?? res['crypto_address'])?.toString();
      if (!mounted) return;
      if (address == null || address.trim().isEmpty) {
        _applyCrypto(
          address: _demoCryptoAddress,
          amount: amount.toDouble() / 1000000,
          network: 'Bitcoin (BTC)',
          expiryMinutes: 30,
          demo: true,
        );
        setState(() => _busy = false);
        _snack('آدرس نمایشی است؛ اتصال به سرور برقرار نشد.', error: true);
        return;
      }
      final cryptoAmount = (res['pay_amount'] ?? res['crypto_amount']) is num
          ? (res['pay_amount'] ?? res['crypto_amount']).toDouble()
          : amount.toDouble() / 1000000;
      final network = (res['network'] ?? res['currency'] ?? 'BTC').toString();
      final expiry = (res['expiry_minutes'] ?? res['expires_in_minutes']) is num
          ? (res['expiry_minutes'] ?? res['expires_in_minutes']).toInt()
          : null;
      _applyCrypto(
        address: address.trim(),
        amount: cryptoAmount,
        network: network,
        expiryMinutes: expiry,
        demo: false,
      );
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      _applyCrypto(
        address: _demoCryptoAddress,
        amount: amount.toDouble() / 1000000,
        network: 'Bitcoin (BTC)',
        expiryMinutes: 30,
        demo: true,
      );
      setState(() => _busy = false);
      _snack('آدرس نمایشی است؛ اتصال به سرور برقرار نشد.', error: true);
    }
  }

  void _applyCrypto({
    required String address,
    required double amount,
    required String network,
    int? expiryMinutes,
    bool demo = false,
  }) {
    _expiryTimer?.cancel();
    setState(() {
      _cryptoAddress = address;
      _cryptoAmount = amount;
      _cryptoNetwork = network;
      _expiryMinutes = expiryMinutes;
      _cryptoDemo = demo;
      if (expiryMinutes != null && expiryMinutes > 0) {
        _secondsLeft = expiryMinutes * 60;
        _expiryTimer = Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted) {
            t.cancel();
            return;
          }
          if (_secondsLeft <= 1) {
            t.cancel();
            setState(() => _secondsLeft = 0);
          } else {
            setState(() => _secondsLeft -= 1);
          }
        });
      } else {
        _secondsLeft = 0;
      }
    });
  }

  // ------------------------------------------------------------ card to card

  Future<void> _pickReceipt() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 1600);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _receiptBytes = bytes;
        _receiptName = picked.name.isNotEmpty ? picked.name : 'receipt.jpg';
        _error = null;
      });
      karaToast(context, 'عکس رسید شما آپلود شد.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'دسترسی به گالری امکان‌پذیر نشد.');
    }
  }

  Future<void> _submitReceipt() async {
    final amount = _amount;
    if (amount == null) {
      setState(() => _error = 'مبلغ شارژ را به درستی وارد کنید.');
      return;
    }
    final payerRaw = _payerCardCtrl.text.trim();
    final payerDigits = payerRaw.replaceAll(RegExp(r'[^0-9۰-۹]'), '');
    if (payerDigits.length < 12) {
      setState(() => _error = 'شماره کارت پرداخت‌کننده را کامل وارد کنید.');
      return;
    }
    final bytes = _receiptBytes;
    if (bytes == null) {
      setState(() => _error = 'ابتدا تصویر رسید را انتخاب کنید.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final app = context.read<AppProvider>();
      final note = _noteCtrl.text.trim();
      final res = await app.api.submitCardReceipt(
        amount: amount,
        receiptBytes: bytes,
        receiptFilename: _receiptName ?? 'receipt.jpg',
        note: note.isEmpty ? 'شارژ کارت به کارت' : note,
        cardNumber: payerDigits,
      );
      if (!mounted) return;
      final ok = res['success'] != false &&
          (res['status'] ?? '').toString().toLowerCase() != 'failed' &&
          (res['status'] ?? '').toString().toLowerCase() != 'rejected';
      setState(() => _busy = false);
      if (ok) {
        karaToast(context, 'رسید شما ثبت شد و برای تایید ادمین ارسال گردید.');
        Navigator.of(context).pop();
      } else {
        setState(() => _error = '${res['message'] ?? 'ثبت رسید ناموفق بود. لطفاً دوباره تلاش کنید.'}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'ارسال رسید ناموفق بود. لطفاً دوباره تلاش کنید.';
      });
    }
  }

  // ------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final gateway = _gateway;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('شارژ کیف‌پول', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // amount
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(
                  children: [
                    Icon(Icons.payments_rounded, color: c.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _amountCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [_WalletAmountCommaFormatter()],
                        style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        onChanged: (_) => setState(() => _error = null),
                        decoration: InputDecoration(
                          hintText: 'مبلغ شارژ',
                          hintStyle: TextStyle(color: c.textSecondary, fontSize: 14, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                          border: InputBorder.none,
                          isDense: true,
                          suffixText: 'تومان',
                          suffixStyle: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Column(
                children: [
                  for (int r = 0; r < _quickAmounts.length; r += 2) ...[
                    if (r > 0) const SizedBox(height: 8),
                    Row(
                      children: [
                        for (int col = 0; col < 2; col++) ...[
                          if (col > 0) const SizedBox(width: 8),
                          Expanded(
                            child: Builder(builder: (_) {
                              final q = _quickAmounts[r + col];
                              final active = _amount == q.amount;
                              return GestureDetector(
                                onTap: () => _setQuickAmount(q.amount),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                  decoration: BoxDecoration(
                                    gradient: active ? c.primaryGradient : null,
                                    color: active ? null : c.surface,
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(color: active ? Colors.transparent : c.cardBorder),
                                    boxShadow: active
                                        ? [BoxShadow(color: c.primary.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 3))]
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (active) ...[
                                        const Icon(Icons.check_circle_rounded, size: 14, color: Colors.white),
                                        const SizedBox(width: 4),
                                      ],
                                      Flexible(
                                        child: Text(
                                          '${q.label} تومان',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: active ? Colors.white : c.textPrimary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            fontFamily: 'Poppins',
                                            fontFamilyFallback: const ['Shabnam'],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 20),

              // methods
              Text('روش پرداخت', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: widget.gateways.map((g) {
                  final active = _method == g.id;
                  return GestureDetector(
                    onTap: () => _selectMethod(g.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        gradient: active
                            ? LinearGradient(colors: [g.color, g.color.withValues(alpha: 0.72)])
                            : null,
                        color: active ? null : c.glass,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: active ? Colors.transparent : c.cardBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(g.icon, size: 16, color: active ? Colors.white : g.color),
                          const SizedBox(width: 6),
                          Text(
                            g.name,
                            style: TextStyle(
                              color: active ? Colors.white : c.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),

              if (_method == 'zarinpal' || _method == 'cubipal') _buildOnline(c, gateway),
              if (_method == 'card') _buildCard(c),
              if (_method == 'crypto') _buildCrypto(c),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.danger.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline_rounded, color: c.danger, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(color: c.danger, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),
              GestureDetector(
                onTap: _busy || _ctaDisabled
                    ? null
                    : () {
                        switch (_method) {
                          case 'card':
                            _submitReceipt();
                            break;
                          case 'crypto':
                            if (_cryptoAddress == null) {
                              _createCrypto();
                            } else {
                              _snack('آدرس کیف پول را کپی کنید و پرداخت را انجام دهید.');
                            }
                            break;
                          default:
                            _payOnline();
                        }
                      },
                child: Opacity(
                  opacity: _ctaDisabled && !_busy ? 0.55 : 1,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [gateway.color, gateway.color.withValues(alpha: 0.78)],
                      ),
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [BoxShadow(color: gateway.color.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
                    ),
                    child: Center(
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4),
                            )
                          : Text(
                              _ctaLabel,
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _ctaLabel {
    switch (_method) {
      case 'card':
        return _receiptBytes == null ? 'ابتدا تصویر رسید را انتخاب کنید' : 'ثبت رسید';
      case 'crypto':
        return _cryptoAddress == null ? 'ساخت آدرس پرداخت' : 'آدرس آماده است';
      default:
        return 'پرداخت و شارژ';
    }
  }

  /// The primary CTA stays disabled until the card receipt image is picked.
  bool get _ctaDisabled => _method == 'card' && _receiptBytes == null;

  Widget _buildOnline(KaraColors c, _Gateway gateway) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gateway.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gateway.color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(gateway.icon, color: gateway.color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gateway.name,
                  style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                ),
                const SizedBox(height: 3),
                Text(
                  'پس از پرداخت، به درگاه ${gateway.name} هدایت می‌شوید.',
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(KaraColors c) {
    final amount = _amount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('شماره کارت مقصد', style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        _formatCardDash(widget.cardNumber),
                        textAlign: TextAlign.right,
                        style: TextStyle(color: c.textPrimary, fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 1.0, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _copy(widget.cardNumber.replaceAll(RegExp(r'[^0-9]'), ''), 'شماره کارت'),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: c.glass,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Icon(Icons.copy_rounded, size: 16, color: c.primary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(widget.bankLabel, style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('مبلغ قابل واریز', style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  Text(
                    amount == null ? '—' : '${_toman(amount)} تومان',
                    style: TextStyle(color: c.success, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('شماره کارت پرداخت‌کننده *', style: TextStyle(color: c.textPrimary, fontSize: 11.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              const SizedBox(height: 8),
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: _payerCardCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [_CardDashFormatter()],
                  textAlign: TextAlign.left,
                  style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w600, letterSpacing: 0.9, fontFamily: 'Poppins'),
                  decoration: InputDecoration(
                    hintText: '6037-0000-0000-0000',
                    hintStyle: TextStyle(color: c.textSecondary.withValues(alpha: 0.6), fontSize: 13, fontFamily: 'Poppins'),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text('یادداشت / شماره پیگیری (اختیاری)', style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              const SizedBox(height: 8),
              TextField(
                controller: _noteCtrl,
                style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                decoration: InputDecoration(
                  hintText: 'مثلاً ۱۲۳۴۵۶',
                  hintStyle: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text('تصویر رسید', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
        const SizedBox(height: 8),
        if (_receiptBytes == null)
          GestureDetector(
            onTap: _pickReceipt,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 22),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.primary.withValues(alpha: 0.35)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.cloud_upload_rounded, size: 24, color: c.primary),
                  ),
                  const SizedBox(height: 8),
                  Text('آپلود تصویر رسید', style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  const SizedBox(height: 3),
                  Text('انتخاب تصویر از گالری', style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                ],
              ),
            ),
          )
        else
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.success.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.success.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    _receiptBytes!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 64,
                      height: 64,
                      color: c.glass,
                      child: Icon(Icons.receipt_long_rounded, color: c.success),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('عکس رسید آپلود شد', style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() {
                    _receiptBytes = null;
                    _receiptName = null;
                  }),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: c.danger.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.delete_outline_rounded, size: 18, color: c.danger),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCrypto(KaraColors c) {
    final address = _cryptoAddress;
    if (address == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.currency_bitcoin_rounded, color: Color(0xFFF59E0B), size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'پس از ساخت آدرس، مبلغ دقیق و شبکه پرداخت نمایش داده می‌شود.',
                style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
              ),
            ),
          ],
        ),
      );
    }

    final mm = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final ss = (_secondsLeft % 60).toString().padLeft(2, '0');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('آدرس کیف پول', style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  if (_expiryMinutes != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (_secondsLeft > 0 ? c.warning : c.danger).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _secondsLeft > 0 ? 'انقضا: $mm:$ss' : 'منقضی شده',
                        style: TextStyle(
                          color: _secondsLeft > 0 ? c.warning : c.danger,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                address,
                style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _CryptoField(
                      c: c,
                      label: 'مبلغ پرداخت',
                      value: '${_cryptoAmount?.toStringAsFixed(6) ?? '-'} ${_cryptoNetwork ?? 'BTC'}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CryptoField(
                      c: c,
                      label: 'شبکه',
                      value: _cryptoNetwork ?? 'BTC',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => _copy(address, 'آدرس کیف پول'),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.copy_rounded, size: 16, color: Color(0xFFF59E0B)),
                        const SizedBox(width: 6),
                        Text(
                          'کپی آدرس',
                          style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_cryptoDemo) ...[
                const SizedBox(height: 10),
                Text(
                  'این آدرس نمایشی است؛ در صورت برقراری اتصال سرور، آدرس واقعی نمایش داده می‌شود.',
                  style: TextStyle(color: c.warning, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CryptoField extends StatelessWidget {
  final KaraColors c;
  final String label;
  final String value;

  const _CryptoField({required this.c, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: c.glass,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.textSecondary, fontSize: 10, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(color: c.textPrimary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// withdraw sheet
// ---------------------------------------------------------------------------

class _WithdrawSheet extends StatefulWidget {
  const _WithdrawSheet();

  @override
  State<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<_WithdrawSheet> {
  final _amountCtrl = TextEditingController();
  final _cardCtrl = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _cardCtrl.dispose();
    super.dispose();
  }

  int? get _amount => _parseAmount(_amountCtrl.text);

  Future<void> _submit() async {
    final amount = _amount;
    if (amount == null) {
      setState(() => _error = 'مبلغ برداشت را به درستی وارد کنید.');
      return;
    }
    final card = _cardCtrl.text.trim();
    if (card.replaceAll('-', '').length < 12) {
      setState(() => _error = 'شماره کارت مقصد را کامل وارد کنید.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final app = context.read<AppProvider>();
      final res = await app.api.chargeWallet('withdraw', amount);
      if (!mounted) return;
      final status = (res['status'] ?? '').toString().toLowerCase();
      final failed = res['success'] == false ||
          status == 'failed' ||
          status == 'rejected' ||
          status == 'error';
      setState(() => _busy = false);
      if (!failed) {
        setState(() => _success = 'درخواست برداشت ثبت شد و پس از تایید به کارت شما واریز می‌شود.');
      } else {
        setState(() => _error = (res['message'] ?? 'ثبت درخواست برداشت ناموفق بود.').toString());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'ثبت درخواست برداشت ناموفق بود. اتصال اینترنت را بررسی کنید.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('درخواست برداشت', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'مبلغ درخواستی پس از بررسی، به کارت بانکی شما واریز می‌شود.',
                style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
              ),
              const SizedBox(height: 18),
              _WithdrawField(
                c: c,
                label: 'مبلغ برداشت (تومان)',
                hint: 'مثلاً 250,000',
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 12),
              _WithdrawField(
                c: c,
                label: 'شماره کارت مقصد',
                hint: '6037-0000-0000-0000',
                controller: _cardCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [_CardDashFormatter()],
                ltr: true,
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.warning.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: c.warning, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'زمان بررسی و واریز: ۲۴ تا ۷۲ ساعت کاری.',
                        style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: c.danger, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                ),
              ],
              if (_success != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.success.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, color: c.success, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _success!,
                          style: TextStyle(color: c.success, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              GestureDetector(
                onTap: _busy ? null : _submit,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(
                    gradient: c.primaryGradient,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [BoxShadow(color: c.primary.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
                  ),
                  child: Center(
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4),
                          )
                        : const Text(
                            'ثبت درخواست برداشت',
                            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatCardDash(String raw) {
  final buf = StringBuffer();
  for (final ch in raw.split('')) {
    final code = ch.codeUnitAt(0);
    if (code >= 0x06F0 && code <= 0x06F9) {
      buf.writeCharCode(0x30 + (code - 0x06F0));
    } else if (code >= 0x0660 && code <= 0x0669) {
      buf.writeCharCode(0x30 + (code - 0x0660));
    } else if (code >= 0x30 && code <= 0x39) {
      buf.write(ch);
    }
  }
  var digits = buf.toString();
  if (digits.length > 16) digits = digits.substring(0, 16);
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && i % 4 == 0) out.write('-');
    out.write(digits[i]);
  }
  return out.toString();
}

class _CardDashFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final formatted = _formatCardDash(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _WithdrawField extends StatelessWidget {
  final KaraColors c;
  final String label;
  final String hint;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final ValueChanged<String> onChanged;
  final List<TextInputFormatter>? inputFormatters;
  final bool ltr;

  const _WithdrawField({
    required this.c,
    required this.label,
    required this.hint,
    required this.controller,
    required this.keyboardType,
    required this.onChanged,
    this.inputFormatters,
    this.ltr = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
          const SizedBox(height: 6),
          Directionality(
            textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              inputFormatters: inputFormatters,
              textAlign: ltr ? TextAlign.left : TextAlign.right,
              onChanged: onChanged,
              style: TextStyle(color: c.textPrimary, fontSize: 14, letterSpacing: ltr ? 0.9 : 0, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(color: c.textSecondary, fontSize: 14, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// receipts sheet
// ---------------------------------------------------------------------------

class _ReceiptsSheet extends StatelessWidget {
  final List<Map<String, dynamic>> transactions;

  const _ReceiptsSheet({required this.transactions});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final receipts = transactions
        .where((tx) {
          final bucket = _txBucket(tx);
          final raw = (tx['type'] ?? tx['gateway'] ?? tx['method'] ?? '').toString().toLowerCase();
          return bucket == 'payment' || raw.contains('card') || raw.contains('receipt');
        })
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('رسیدها', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (receipts.isEmpty)
                Column(
                  children: [
                    Icon(Icons.receipt_long_rounded, size: 44, color: c.textSecondary.withValues(alpha: 0.6)),
                    const SizedBox(height: 10),
                    Text('هنوز رسیدی ثبت نشده است', style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                    const SizedBox(height: 5),
                    Text(
                      'پس از شارژ کارت به کارت، رسید اینجا نمایش داده می‌شود.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                    ),
                  ],
                )
              else
                ...receipts.map((tx) {
                  final status = _txStatus(tx, c);
                  final amount = (tx['amount'] as num?)?.round() ?? 0;
                  final d = _txDate(tx);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: status.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.receipt_rounded, size: 18, color: status.color),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (tx['title'] ?? 'رسید شارژ').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                d == null ? '—' : _jalaliShort(d),
                                style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _toman(amount),
                              style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              status.label,
                              style: TextStyle(color: status.color, fontSize: 10, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// my card sheet
// ---------------------------------------------------------------------------

class _MyCardSheet extends StatelessWidget {
  final String holder;

  const _MyCardSheet({required this.holder});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('کارت من', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1F2937), Color(0xFF374151)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 20, offset: const Offset(0, 8))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('KARA', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 16, fontWeight: FontWeight.w900, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], letterSpacing: 2)),
                        Icon(Icons.contactless_rounded, color: Colors.white.withValues(alpha: 0.85), size: 24),
                      ],
                    ),
                    const SizedBox(height: 26),
                    Text(
                      _fa('6037-••••-••••-1234'),
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], letterSpacing: 1.5),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('صاحب کارت', style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 9.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                            const SizedBox(height: 3),
                            Text(holder, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text('کارا', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 10.5, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: c.glass,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 17, color: c.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'این کارت برای پرداخت‌های درون‌برنامه‌ای استفاده می‌شود و رمز دوم آن در اپ قابل مشاهده نیست.',
                        style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletAmountCommaFormatter extends TextInputFormatter {
  static const _faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final ascii = newValue.text.split('').map((ch) {
      final i = _faDigits.indexOf(ch);
      if (i >= 0) return '$i';
      return RegExp(r'[0-9]').hasMatch(ch) ? ch : '';
    }).join();
    if (ascii.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    final numVal = int.tryParse(ascii);
    if (numVal == null) return oldValue;
    final formatted = _nf.format(numVal).split('').map((ch) {
      final code = ch.codeUnitAt(0);
      return code >= 48 && code <= 57 ? _faDigits[code - 48] : ch;
    }).join();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
