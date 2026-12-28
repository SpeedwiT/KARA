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
import '../../widgets/kara_saved_card_picker.dart';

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
  final customLabel = (tx['status_label'] ?? '').toString().trim();
  if (raw.contains('fail') || raw.contains('error') || raw.contains('reject') || raw.contains('ناموفق') || raw.contains('رد')) {
    return (label: customLabel.isNotEmpty ? customLabel : 'ناموفق', color: c.danger);
  }
  if (raw.contains('review') || raw.contains('pend') || raw.contains('wait') || raw.contains('progress') || raw.contains('انتظار')) {
    return (
      label: customLabel.isNotEmpty ? customLabel : (raw.contains('review') ? 'در انتظار تأیید' : 'در انتظار'),
      color: raw.contains('review') ? const Color(0xFF8B5CF6) : c.warning,
    );
  }
  return (label: customLabel.isNotEmpty ? customLabel : 'موفق', color: c.success);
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
      _QuickActionItem(
        icon: Icons.add_card_rounded,
        label: 'شارژ کیف‌پول',
        grad: const [Color(0xFFFF8A00), Color(0xFFFF4D00)],
        onTap: onCharge,
      ),
      _QuickActionItem(
        icon: Icons.history_rounded,
        label: 'تاریخچه',
        grad: const [Color(0xFF22D3EE), Color(0xFF0284C7)],
        onTap: onHistory,
      ),
      _QuickActionItem(
        icon: Icons.receipt_long_rounded,
        label: 'رسیدها',
        grad: const [Color(0xFF34D399), Color(0xFF059669)],
        onTap: onReceipts,
      ),
      _QuickActionItem(
        icon: Icons.credit_card_rounded,
        label: 'کارت من',
        grad: const [Color(0xFFA78BFA), Color(0xFF6D28D9)],
        onTap: onMyCard,
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.cardBorder.withValues(alpha: 0.9)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.28 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: items.asMap().entries.map((e) {
          return Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: e.key == items.length - 1 ? 0 : 8),
              child: _QuickActionTile(c: c, item: e.value, delayMs: e.key * 65),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _QuickActionItem {
  final IconData icon;
  final String label;
  final List<Color> grad;
  final VoidCallback onTap;

  const _QuickActionItem({
    required this.icon,
    required this.label,
    required this.grad,
    required this.onTap,
  });
}

class _QuickActionTile extends StatefulWidget {
  final KaraColors c;
  final _QuickActionItem item;
  final int delayMs;

  const _QuickActionTile({required this.c, required this.item, this.delayMs = 0});

  @override
  State<_QuickActionTile> createState() => _QuickActionTileState();
}

class _QuickActionTileState extends State<_QuickActionTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final item = widget.item;
    final primary = item.grad.last;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.selectionClick();
        item.onTap();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.91 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _pressed ? primary.withValues(alpha: 0.55) : primary.withValues(alpha: 0.16),
              width: _pressed ? 1.4 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: item.grad,
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withValues(alpha: _pressed ? 0.52 : 0.32),
                      blurRadius: _pressed ? 14 : 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: 3,
                      left: 5,
                      right: 5,
                      height: 12,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.white.withValues(alpha: 0.34), Colors.transparent],
                          ),
                        ),
                      ),
                    ),
                    Icon(item.icon, size: 22, color: Colors.white),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                item.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 10.6,
                  height: 1.25,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Shabnam',
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 14,
                height: 2.5,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ],
          ),
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: widget.delayMs))
        .fadeIn(duration: 300.ms)
        .slideY(begin: 0.14, end: 0, curve: Curves.easeOutCubic)
        .scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1), curve: Curves.easeOutBack);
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
    final rawSubtitle = '${tx['subtitle'] ?? ''}'.trim();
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
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: status.label.contains('انتظار')
              ? status.color.withValues(alpha: 0.45)
              : c.cardBorder,
          width: status.label.contains('انتظار') ? 1.3 : 1.0,
        ),
        boxShadow: c.shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: accent.withValues(alpha: 0.24)),
                ),
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _prettyTitle(rawTitle, bucket),
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 13.2,
                        height: 1.4,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'Shabnam',
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.schedule_rounded, size: 12, color: c.textSecondary),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            dateLabel,
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 10.3,
                              fontFamily: 'Shabnam',
                            ),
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
                      fontSize: 13.2,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'Shabnam',
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text('تومان', style: TextStyle(color: c.textSecondary, fontSize: 9.8, fontFamily: 'Shabnam')),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: status.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: status.color.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      status.label,
                      style: TextStyle(
                        color: status.color,
                        fontSize: 9.4,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Shabnam',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (rawSubtitle.isNotEmpty) ...[
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7.5),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: c.cardBorder),
              ),
              child: Text(
                rawSubtitle,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 11.4,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Shabnam',
                ),
              ),
            ),
          ],
          if ('${tx['product_label'] ?? ''}'.isNotEmpty || refCode.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if ('${tx['product_label'] ?? ''}'.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: accent.withValues(alpha: 0.25)),
                    ),
                    child: Text(
                      '${tx['product_label']}',
                      style: TextStyle(color: accent, fontSize: 9.8, fontWeight: FontWeight.w800, fontFamily: 'Shabnam'),
                    ),
                  ),
                if (refCode.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '#$refCode',
                        style: TextStyle(color: c.textSecondary, fontSize: 9.6, fontWeight: FontWeight.w700, fontFamily: 'Poppins'),
                      ),
                    ),
                  ),
              ],
            ),
          ],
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
  String _purpose = 'سایر موارد';
  bool _busy = false;
  String? _error;

  static const List<({String label, IconData icon, Color color})> _purposes = [
    (label: 'قندشکن / VPN', icon: Icons.shield_rounded, color: Color(0xFFFF6B00)),
    (label: 'محصولات مجازی', icon: Icons.auto_awesome_rounded, color: Color(0xFF7C3AED)),
    (label: 'مولتی‌مدیا', icon: Icons.play_circle_filled_rounded, color: Color(0xFFE1306C)),
    (label: 'دانلودر', icon: Icons.download_for_offline_rounded, color: Color(0xFF0EA5E9)),
    (label: 'کارا پی / فروشگاه', icon: Icons.storefront_rounded, color: Color(0xFF10B981)),
    (label: 'اقامتگاه‌ها', icon: Icons.villa_rounded, color: Color(0xFFF59E0B)),
    (label: 'آگهی‌ها', icon: Icons.campaign_rounded, color: Color(0xFF6366F1)),
    (label: 'سفارش شخصی', icon: Icons.tune_rounded, color: Color(0xFFEC4899)),
    (label: 'سایر موارد', icon: Icons.more_horiz_rounded, color: Color(0xFF64748B)),
  ];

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
      final userNote = _noteCtrl.text.trim();
      final res = await app.api.createPaymentIntent(
        _method,
        amount,
        purpose: _purpose,
        note: userNote.isNotEmpty ? userNote : null,
      );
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
        note: note.isEmpty ? 'شارژ کیف‌پول ($_purpose)' : note,
        purpose: _purpose,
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
              const SizedBox(height: 16),

              // Purpose / section selector for this top-up
              Row(
                children: [
                  Icon(Icons.category_rounded, size: 16, color: c.primary),
                  const SizedBox(width: 6),
                  Text(
                    'این شارژ برای کدام بخش است؟',
                    style: TextStyle(color: c.textPrimary, fontSize: 12.2, fontWeight: FontWeight.w800, fontFamily: 'Shabnam'),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: _purposes.map((item) {
                  final active = _purpose == item.label;
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _purpose = item.label);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7.5),
                      decoration: BoxDecoration(
                        color: active ? item.color.withValues(alpha: c.isDark ? 0.24 : 0.14) : c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active ? item.color : c.cardBorder,
                          width: active ? 1.4 : 1,
                        ),
                        boxShadow: active
                            ? [BoxShadow(color: item.color.withValues(alpha: 0.2), blurRadius: 8, offset: const Offset(0, 2))]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(item.icon, size: 14.5, color: active ? item.color : c.textSecondary),
                          const SizedBox(width: 5),
                          Text(
                            item.label,
                            style: TextStyle(
                              fontFamily: 'Shabnam',
                              fontSize: 10.6,
                              fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                              color: active ? (c.isDark ? Colors.white : item.color) : c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              // Optional user note / description
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.cardBorder),
                ),
                child: TextField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontSize: 11.8),
                  decoration: InputDecoration(
                    labelText: 'توضیحات احتمالی (اختیاری)',
                    hintText: 'مثلاً: جهت خرید اشتراک مولتی‌مدیا، دانلودر یا توضیح سفارش شخصی...',
                    labelStyle: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontSize: 10.8),
                    hintStyle: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary.withValues(alpha: 0.7), fontSize: 10.4),
                    prefixIcon: Icon(Icons.edit_note_rounded, color: c.primary, size: 20),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(height: 18),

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
              KaraSavedCardPicker(
                controller: _payerCardCtrl,
                dark: c.isDark,
                onSelected: () => setState(() {}),
              ),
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

class _ReceiptsSheet extends StatefulWidget {
  final List<Map<String, dynamic>> transactions;

  const _ReceiptsSheet({required this.transactions});

  @override
  State<_ReceiptsSheet> createState() => _ReceiptsSheetState();
}

class _ReceiptsSheetState extends State<_ReceiptsSheet> {
  bool _loading = true;
  String _filter = 'all'; // all | paid | pending | rejected
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _resolveUrl(String raw) {
    final u = raw.trim();
    if (u.isEmpty) return '';
    if (u.startsWith('http://') || u.startsWith('https://')) return u;
    final base = context.read<AppProvider>().api.baseUrl.replaceAll(RegExp(r'/+$'), '');
    return u.startsWith('/') ? '$base$u' : '$base/$u';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/wallet/receipts');
      final raw = (res['items'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      });
    } catch (_) {
      // Fallback to transactions if endpoint temporarily unreachable
      if (mounted) {
        setState(() {
          _items = widget.transactions.where((tx) {
            final raw = '${tx['type'] ?? tx['gateway'] ?? tx['method'] ?? ''}'.toLowerCase();
            return raw.contains('card') || raw.contains('receipt') || raw.contains('topup');
          }).toList();
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _normStatus(Map<String, dynamic> r) {
    final st = '${r['status'] ?? 'pending'}'.toLowerCase();
    if (st == 'paid' || st == 'approved' || st == 'success' || st == 'completed' || st == 'confirmed') return 'paid';
    if (st == 'rejected' || st == 'cancelled' || st == 'failed' || st == 'declined') return 'rejected';
    return 'pending';
  }

  void _openFullReceipt(Map<String, dynamic> r) {
    final c = KaraColors.of(context);
    final norm = _normStatus(r);
    final stampColor = norm == 'paid'
        ? const Color(0xFF10B981)
        : (norm == 'rejected' ? const Color(0xFFEF4444) : const Color(0xFFF59E0B));
    final stampTitle = norm == 'paid'
        ? 'تأیید شده'
        : (norm == 'rejected' ? 'رد شده' : 'در انتظار بررسی');
    final stampSub = norm == 'paid'
        ? 'KARA • APPROVED ✓'
        : (norm == 'rejected' ? 'KARA • REJECTED ✕' : 'KARA • PENDING');
    final imgUrl = _resolveUrl('${r['receipt_url'] ?? ''}');
    final amount = (num.tryParse('${r['amount'] ?? 0}') ?? 0).round();
    final code = '${r['code'] ?? ''}'.trim();
    final cardNum = '${r['card_number'] ?? ''}'.trim();
    final desc = '${r['product_title'] ?? r['description'] ?? r['title'] ?? 'رسید پرداخت'}'.trim();
    final secLabel = '${r['section_label'] ?? ''}'.trim();
    final date = '${r['created_jalali'] ?? ''}'.trim();
    final adminNote = '${r['admin_note'] ?? ''}'.trim();

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.78),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.86),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: stampColor.withValues(alpha: 0.55), width: 1.5),
            boxShadow: [
              BoxShadow(color: stampColor.withValues(alpha: 0.28), blurRadius: 30, offset: const Offset(0, 10)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(25),
            child: Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: stampColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.receipt_long_rounded, color: stampColor, size: 22),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('رسید رسمی کارا', style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontSize: 15, fontWeight: FontWeight.w900)),
                                Text(desc, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontSize: 10.5)),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: Icon(Icons.close_rounded, color: c.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (imgUrl.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            constraints: const BoxConstraints(maxHeight: 240),
                            color: c.surface,
                            child: Image.network(
                              imgUrl,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Padding(
                                padding: const EdgeInsets.all(24),
                                child: Center(child: Icon(Icons.broken_image_rounded, color: c.textSecondary, size: 36)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Column(
                          children: [
                            if (secLabel.isNotEmpty) _rcptRow(c, 'بخش', secLabel, valueColor: c.primary),
                            if (code.isNotEmpty) _rcptRow(c, 'کد پیگیری', code, ltr: true, copyable: true),
                            _rcptRow(c, 'مبلغ', _toman(amount), valueColor: stampColor),
                            _rcptRow(c, 'وضعیت', stampTitle, valueColor: stampColor),
                            if (cardNum.isNotEmpty) _rcptRow(c, 'کارت واریزکننده', cardNum, ltr: true),
                            if (date.isNotEmpty) _rcptRow(c, 'تاریخ و ساعت', _fa(date), ltr: true),
                            if (adminNote.isNotEmpty) _rcptRow(c, 'یادداشت مدیریت', adminNote),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: stampColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        child: const Text('بستن رسید', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ),
                ),

                // Official KARA Full-Receipt Rubber Stamp Overlay!
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: Transform.rotate(
                        angle: -0.26,
                        child: Opacity(
                          opacity: norm == 'pending' ? 0.22 : 0.30,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: stampColor, width: 4.5),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: stampColor, width: 1.8),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    stampTitle,
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      color: stampColor,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  Text(
                                    stampSub,
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      color: stampColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 2.0,
                                    ),
                                  ),
                                ],
                              ),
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
        ),
      ),
    );
  }

  Widget _rcptRow(KaraColors c, String label, String value, {bool ltr = false, Color? valueColor, bool copyable = false}) {
    final v = Text(
      value,
      textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
      style: TextStyle(
        fontFamily: ltr ? 'Poppins' : 'Shabnam',
        fontSize: 11.8,
        fontWeight: FontWeight.w800,
        color: valueColor ?? c.textPrimary,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary)),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: copyable
                  ? GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: value));
                        karaToast(context, 'کد پیگیری کپی شد.');
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          v,
                          const SizedBox(width: 4),
                          Icon(Icons.copy_rounded, size: 13, color: c.primary),
                        ],
                      ),
                    )
                  : v,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final paidCount = _items.where((e) => _normStatus(e) == 'paid').length;
    final pendingCount = _items.where((e) => _normStatus(e) == 'pending').length;
    final rejectedCount = _items.where((e) => _normStatus(e) == 'rejected').length;

    final filtered = _filter == 'all'
        ? _items
        : _items.where((e) => _normStatus(e) == _filter).toList();

    final tabs = [
      (id: 'all', label: 'همه', count: _items.length, color: c.primary),
      (id: 'paid', label: 'تأییدشده', count: paidCount, color: const Color(0xFF10B981)),
      (id: 'pending', label: 'در انتظار', count: pendingCount, color: const Color(0xFFF59E0B)),
      (id: 'rejected', label: 'ردشده', count: rejectedCount, color: const Color(0xFFEF4444)),
    ];

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(context).viewInsets.bottom + 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('رسیدهای ارسالی من', style: TextStyle(color: c.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w900, fontFamily: 'Shabnam')),
                    Text('برای مشاهده مهر رسمی و جزئیات، روی هر رسید بزنید', style: TextStyle(color: c.textSecondary, fontSize: 10, fontFamily: 'Shabnam')),
                  ],
                ),
              ),
              IconButton(
                onPressed: _load,
                icon: Icon(Icons.refresh_rounded, color: c.primary, size: 21),
              ),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Filter pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: tabs.map((t) {
                final sel = _filter == t.id;
                return GestureDetector(
                  onTap: () => setState(() => _filter = t.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsetsDirectional.only(end: 7),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
                    decoration: BoxDecoration(
                      color: sel ? t.color : c.surface,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: sel ? t.color : c.cardBorder),
                    ),
                    child: Text(
                      '${t.label} (${_fa('${t.count}')})',
                      style: TextStyle(
                        fontFamily: 'Shabnam',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: sel ? Colors.white : c.textPrimary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 42),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Column(
                children: [
                  Icon(Icons.receipt_long_rounded, size: 46, color: c.textSecondary.withValues(alpha: 0.55)),
                  const SizedBox(height: 10),
                  Text('هنوز رسیدی ثبت نشده است', style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w800, fontFamily: 'Shabnam')),
                  const SizedBox(height: 4),
                  Text(
                    'تمام رسیدهای کارت‌به‌کارت و پرداخت‌های شما با مهر وضعیت اینجا نمایش داده می‌شوند.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Shabnam'),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: filtered.length,
                itemBuilder: (_, i) {
                  final r = filtered[i];
                  final norm = _normStatus(r);
                  final stColor = norm == 'paid'
                      ? const Color(0xFF10B981)
                      : (norm == 'rejected' ? const Color(0xFFEF4444) : const Color(0xFFF59E0B));
                  final stLabel = norm == 'paid'
                      ? 'تأیید شده ✓'
                      : (norm == 'rejected' ? 'رد شده ✕' : 'در انتظار');
                  final amount = (num.tryParse('${r['amount'] ?? 0}') ?? 0).round();
                  final code = '${r['code'] ?? ''}'.trim();
                  final date = '${r['created_jalali'] ?? ''}'.trim();
                  final desc = '${r['product_title'] ?? r['description'] ?? r['title'] ?? 'رسید پرداخت'}'.trim();
                  final secLabel = '${r['section_label'] ?? ''}'.trim();
                  final cardNum = '${r['card_number'] ?? ''}'.trim();
                  final imgUrl = _resolveUrl('${r['receipt_url'] ?? ''}');

                  return GestureDetector(
                    onTap: () => _openFullReceipt(r),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: stColor.withValues(alpha: 0.42), width: 1.2),
                      ),
                      child: Stack(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(13),
                            child: Row(
                              children: [
                                if (imgUrl.isNotEmpty)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(11),
                                    child: Image.network(
                                      imgUrl,
                                      width: 50,
                                      height: 50,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        width: 50,
                                        height: 50,
                                        color: stColor.withValues(alpha: 0.12),
                                        child: Icon(Icons.receipt_rounded, color: stColor),
                                      ),
                                    ),
                                  )
                                else
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: stColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(Icons.receipt_rounded, size: 23, color: stColor),
                                  ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (secLabel.isNotEmpty) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: c.primary.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                          child: Text(secLabel, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9, fontWeight: FontWeight.w800, color: c.primary)),
                                        ),
                                        const SizedBox(height: 3),
                                      ],
                                      Text(desc, style: TextStyle(color: c.textPrimary, fontSize: 12.4, height: 1.4, fontWeight: FontWeight.w800, fontFamily: 'Shabnam')),
                                      if ('${p['user_note'] ?? p['note'] ?? ''}'.trim().isNotEmpty && '${p['user_note'] ?? p['note'] ?? ''}'.trim() != desc) ...[
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                                          decoration: BoxDecoration(
                                            color: c.surface,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: c.cardBorder),
                                          ),
                                          child: Text(
                                            'توضیحات: ${p['user_note'] ?? p['note']}',
                                            style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontSize: 10.4, height: 1.4),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          if (code.isNotEmpty)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                              decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                                              child: Text(code, textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'Poppins', fontSize: 9.5, fontWeight: FontWeight.w800, color: c.primary)),
                                            ),
                                          if (date.isNotEmpty) ...[
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(_fa(date), maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: TextStyle(color: c.textSecondary, fontSize: 9.8, fontFamily: 'Shabnam')),
                                            ),
                                          ],
                                        ],
                                      ),
                                      if (cardNum.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text('کارت: $cardNum', textDirection: TextDirection.ltr, style: TextStyle(color: c.textSecondary, fontSize: 10, fontFamily: 'Poppins')),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(_toman(amount), style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w900, fontFamily: 'Shabnam')),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(color: stColor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(99)),
                                      child: Text(stLabel, style: TextStyle(color: stColor, fontSize: 9.5, fontWeight: FontWeight.w800, fontFamily: 'Shabnam')),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          // Diagonal mini stamp watermark on card
                          if (norm == 'paid' || norm == 'rejected')
                            Positioned(
                              left: 10,
                              top: 6,
                              child: IgnorePointer(
                                child: Transform.rotate(
                                  angle: -0.22,
                                  child: Opacity(
                                    opacity: 0.18,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: stColor, width: 2),
                                      ),
                                      child: Text(
                                        norm == 'paid' ? 'تأیید شده' : 'رد شده',
                                        style: TextStyle(fontFamily: 'Shabnam', color: stColor, fontSize: 11, fontWeight: FontWeight.w900),
                                      ),
                                    ),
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
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// my card sheet
// ---------------------------------------------------------------------------

class _MyCardSheet extends StatefulWidget {
  final String holder;

  const _MyCardSheet({required this.holder});

  @override
  State<_MyCardSheet> createState() => _MyCardSheetState();
}

class _MyCardSheetState extends State<_MyCardSheet> {
  final _numCtrl = TextEditingController();
  final _holderCtrl = TextEditingController();
  final _bankCtrl = TextEditingController();
  final _shebaCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _bankManuallyEdited = false;
  bool _hasSavedCard = false;
  bool _editing = true;

  static const _binBanks = <String, ({String name, List<Color> grad})>{
    // 8-digit specific BINs (checked first)
    '62198619': (name: 'بلوبانک', grad: [Color(0xFF1D4ED8), Color(0xFF38BDF8)]),
    '62198618': (name: 'بلوبانک', grad: [Color(0xFF1D4ED8), Color(0xFF38BDF8)]),
    // 6-digit Iranian bank BINs
    '603799': (name: 'بانک ملی', grad: [Color(0xFF0C4A6E), Color(0xFF0284C7)]),
    '589210': (name: 'بانک سپه', grad: [Color(0xFF7C2D12), Color(0xFFEA580C)]),
    '610433': (name: 'بانک ملت', grad: [Color(0xFF7F1D1D), Color(0xFFDC2626)]),
    '991975': (name: 'بانک ملت', grad: [Color(0xFF7F1D1D), Color(0xFFDC2626)]),
    '603769': (name: 'بانک صادرات', grad: [Color(0xFF1E3A8A), Color(0xFF2563EB)]),
    '621986': (name: 'بانک سامان', grad: [Color(0xFF0E7490), Color(0xFF06B6D4)]),
    '502229': (name: 'بانک پاسارگاد', grad: [Color(0xFF0F172A), Color(0xFFD97706)]),
    '639347': (name: 'بانک پاسارگاد', grad: [Color(0xFF0F172A), Color(0xFFD97706)]),
    '622106': (name: 'بانک پارسیان', grad: [Color(0xFF78350F), Color(0xFFB45309)]),
    '639194': (name: 'بانک پارسیان', grad: [Color(0xFF78350F), Color(0xFFB45309)]),
    '627884': (name: 'بانک پارسیان', grad: [Color(0xFF78350F), Color(0xFFB45309)]),
    '603770': (name: 'بانک کشاورزی', grad: [Color(0xFF14532D), Color(0xFF16A34A)]),
    '628023': (name: 'بانک مسکن', grad: [Color(0xFF9A3412), Color(0xFFF97316)]),
    '589463': (name: 'بانک رفاه', grad: [Color(0xFF312E81), Color(0xFF4F46E5)]),
    '627353': (name: 'بانک تجارت', grad: [Color(0xFF1E1B4B), Color(0xFF4338CA)]),
    '585983': (name: 'بانک تجارت', grad: [Color(0xFF1E1B4B), Color(0xFF4338CA)]),
    '627412': (name: 'اقتصاد نوین', grad: [Color(0xFF4C1D95), Color(0xFF7C3AED)]),
    '636214': (name: 'بانک آینده', grad: [Color(0xFF451A03), Color(0xFF92400E)]),
    '504172': (name: 'بانک رسالت', grad: [Color(0xFF164E63), Color(0xFF0891B2)]),
    '606373': (name: 'قرض‌الحسنه مهر ایران', grad: [Color(0xFF064E3B), Color(0xFF10B981)]),
    '639346': (name: 'بانک سینا', grad: [Color(0xFF172554), Color(0xFF1D4ED8)]),
    '502806': (name: 'بانک شهر', grad: [Color(0xFF831843), Color(0xFFDB2777)]),
    '504706': (name: 'بانک شهر', grad: [Color(0xFF831843), Color(0xFFDB2777)]),
    '505416': (name: 'بانک گردشگری', grad: [Color(0xFF134E4A), Color(0xFF0D9488)]),
    '627760': (name: 'پست بانک', grad: [Color(0xFF065F46), Color(0xFF059669)]),
    '627488': (name: 'بانک کارآفرین', grad: [Color(0xFF14532D), Color(0xFF15803D)]),
    '502910': (name: 'بانک کارآفرین', grad: [Color(0xFF14532D), Color(0xFF15803D)]),
    '502908': (name: 'توسعه تعاون', grad: [Color(0xFF1E3A8A), Color(0xFF0EA5E9)]),
    '505785': (name: 'بانک ایران‌زمین', grad: [Color(0xFF581C87), Color(0xFF9333EA)]),
    '502938': (name: 'بانک دی', grad: [Color(0xFF164E63), Color(0xFF06B6D4)]),
    '585947': (name: 'بانک خاورمیانه', grad: [Color(0xFF78350F), Color(0xFFD97706)]),
    '505809': (name: 'بانک خاورمیانه', grad: [Color(0xFF78350F), Color(0xFFD97706)]),
    '639607': (name: 'بانک سرمایه', grad: [Color(0xFF334155), Color(0xFF64748B)]),
    '627648': (name: 'توسعه صادرات', grad: [Color(0xFF0F766E), Color(0xFF14B8A6)]),
    '627961': (name: 'صنعت و معدن', grad: [Color(0xFF1E293B), Color(0xFF475569)]),
    '627381': (name: 'بانک انصار (سپه)', grad: [Color(0xFF7C2D12), Color(0xFFEA580C)]),
    '639599': (name: 'بانک قوامین (سپه)', grad: [Color(0xFF7C2D12), Color(0xFFEA580C)]),
    '636949': (name: 'بانک حکمت (سپه)', grad: [Color(0xFF7C2D12), Color(0xFFEA580C)]),
    '639370': (name: 'مهر اقتصاد (سپه)', grad: [Color(0xFF7C2D12), Color(0xFFEA580C)]),
    '505801': (name: 'بانک کوثر (سپه)', grad: [Color(0xFF7C2D12), Color(0xFFEA580C)]),
    '606256': (name: 'موسسه ملل', grad: [Color(0xFF1E3A8A), Color(0xFF3B82F6)]),
    '628157': (name: 'موسسه توسعه', grad: [Color(0xFF312E81), Color(0xFF6366F1)]),
    '507677': (name: 'موسسه نور', grad: [Color(0xFF4C1D95), Color(0xFF8B5CF6)]),
    '636795': (name: 'بانک مرکزی', grad: [Color(0xFF0F172A), Color(0xFF334155)]),
  };

  @override
  void initState() {
    super.initState();
    _holderCtrl.text = widget.holder.contains('@') ? '' : widget.holder;
    _load();
  }

  @override
  void dispose() {
    _numCtrl.dispose();
    _holderCtrl.dispose();
    _bankCtrl.dispose();
    _shebaCtrl.dispose();
    super.dispose();
  }

  String get _digits => _numCtrl.text.replaceAll(RegExp(r'\D'), '');

  ({String name, List<Color> grad})? get _detectedBank {
    if (_digits.length >= 8) {
      final b8 = _binBanks[_digits.substring(0, 8)];
      if (b8 != null) return b8;
    }
    if (_digits.length >= 6) {
      return _binBanks[_digits.substring(0, 6)];
    }
    return null;
  }

  String get _displayCardNum {
    final d = _digits.padRight(16, '•');
    return '${d.substring(0, 4)} - ${d.substring(4, 8)} - ${d.substring(8, 12)} - ${d.substring(12, 16)}';
  }

  String _formatDashes(String raw) {
    final d = raw.replaceAll(RegExp(r'\D'), '');
    final clipped = d.length > 16 ? d.substring(0, 16) : d;
    final parts = <String>[];
    for (int i = 0; i < clipped.length; i += 4) {
      final end = (i + 4 < clipped.length) ? i + 4 : clipped.length;
      parts.add(clipped.substring(i, end));
    }
    return parts.join('-');
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/wallet/my-card');
      final card = res['card'];
      if (card is Map && mounted) {
        final rawNum = '${card['card_number'] ?? ''}';
        _numCtrl.text = _formatDashes(rawNum);
        _holderCtrl.text = '${card['holder_name'] ?? _holderCtrl.text}';
        _bankCtrl.text = '${card['bank_name'] ?? ''}';
        _shebaCtrl.text = '${card['sheba'] ?? ''}';
        if (rawNum.replaceAll(RegExp(r'\D'), '').length == 16) {
          _hasSavedCard = true;
          _editing = false;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final d = _digits;
    if (d.length != 16) {
      karaToast(context, 'شماره کارت بانکی باید دقیقاً ۱۶ رقم باشد.', error: true);
      return;
    }
    final holder = _holderCtrl.text.trim();
    if (holder.length < 3) {
      karaToast(context, 'نام و نام خانوادگی صاحب حساب الزامی است.', error: true);
      return;
    }
    final bank = _bankCtrl.text.trim().isNotEmpty
        ? _bankCtrl.text.trim()
        : (_detectedBank?.name ?? '');
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.post('/api/wallet/my-card', {
        'card_number': d,
        'holder_name': holder,
        'bank_name': bank,
        'sheba': _shebaCtrl.text.trim(),
      });
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      karaToast(context, 'مشخصات کارت بانکی شما با موفقیت ثبت شد.');
      setState(() {
        _hasSavedCard = true;
        _editing = false;
        _bankCtrl.text = bank;
      });
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در ذخیره: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final bankGrad = _detectedBank?.grad ?? const [Color(0xFF0F172A), Color(0xFF334155)];
    final bankLabel = _bankCtrl.text.trim().isNotEmpty
        ? _bankCtrl.text.trim()
        : (_detectedBank?.name ?? 'کارت بانکی من');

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
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('ثبت و مدیریت کارت من', style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.w900, fontFamily: 'Shabnam')),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Live Animated Bank Card Preview
              AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: bankGrad,
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                  boxShadow: [
                    BoxShadow(color: bankGrad.last.withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 8)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
                          child: Text(bankLabel, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800, fontFamily: 'Shabnam')),
                        ),
                        Icon(Icons.contactless_rounded, color: Colors.white.withValues(alpha: 0.9), size: 24),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Center(
                      child: Text(
                        _displayCardNum,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'Poppins',
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('صاحب حساب', style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 9.5, fontFamily: 'Shabnam')),
                              const SizedBox(height: 2),
                              Text(
                                _holderCtrl.text.trim().isEmpty ? 'نام و نام خانوادگی' : _holderCtrl.text.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800, fontFamily: 'Shabnam'),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(9)),
                          child: const Text('KARA', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, fontFamily: 'Poppins', letterSpacing: 1.5)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (!_editing && _hasSavedCard) ...[
                // Sleek View-Only Mode (card details + framed Edit button)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.verified_rounded, size: 17, color: const Color(0xFF10B981)),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'کارت بانکی تأیید و ثبت‌شده',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: _digits));
                              karaToast(context, 'شماره کارت کپی شد.');
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: c.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.copy_rounded, size: 12.5, color: c.primary),
                                  const SizedBox(width: 4),
                                  Text('کپی شماره', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: c.primary)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_shebaCtrl.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.7)),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Text('شماره شبا:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _shebaCtrl.text.trim(),
                                textDirection: TextDirection.ltr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Poppins', fontSize: 11.2, fontWeight: FontWeight.w700, color: c.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _editing = true),
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.primary.withValues(alpha: 0.42), width: 1.3),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.edit_rounded, size: 18, color: c.primary),
                        const SizedBox(width: 8),
                        Text(
                          'ویرایش اطلاعات کارت',
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.primary),
                        ),
                      ],
                    ),
                  ),
                ),
              ]
              else ...[
                // Card number input
                _cardField(
                  c,
                  ctrl: _numCtrl,
                  label: 'شماره کارت بانکی (۱۶ رقم) *',
                  hint: '6037-9912-3456-7890',
                  icon: Icons.credit_card_rounded,
                  ltr: true,
                  keyboard: TextInputType.number,
                  formatters: [_BankCardDashFormatter()],
                  onChanged: (_) {
                    final det = _detectedBank;
                    if (det != null) {
                      _bankCtrl.text = det.name;
                      _bankManuallyEdited = false;
                    } else if (!_bankManuallyEdited && _digits.length < 6) {
                      _bankCtrl.clear();
                    }
                    setState(() {});
                  },
                ),
                const SizedBox(height: 10),
                _cardField(
                  c,
                  ctrl: _holderCtrl,
                  label: 'نام و نام خانوادگی صاحب حساب *',
                  hint: 'مثال: علی محمدی',
                  icon: Icons.person_outline_rounded,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _cardField(
                        c,
                        ctrl: _bankCtrl,
                        label: 'نام بانک',
                        hint: 'تشخیص خودکار',
                        icon: Icons.account_balance_rounded,
                        onChanged: (_) {
                          _bankManuallyEdited = _bankCtrl.text.trim().isNotEmpty;
                          setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _cardField(
                        c,
                        ctrl: _shebaCtrl,
                        label: 'شماره شبا (اختیاری)',
                        hint: 'IR...',
                        icon: Icons.tag_rounded,
                        ltr: true,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (_hasSavedCard) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _saving ? null : () => setState(() => _editing = false),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.textSecondary,
                            side: BorderSide(color: c.cardBorder),
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _saving ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: c.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: _saving
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.verified_rounded, size: 19),
                        label: Text(
                          _saving ? 'در حال ذخیره...' : (_hasSavedCard ? 'ذخیره تغییرات' : 'ثبت و ذخیره مشخصات کارت'),
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardField(
    KaraColors c, {
    required TextEditingController ctrl,
    required String label,
    required String hint,
    required IconData icon,
    bool ltr = false,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 5),
          child: Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w700, color: c.textSecondary)),
        ),
        TextField(
          controller: ctrl,
          keyboardType: keyboard,
          inputFormatters: formatters,
          textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
          onChanged: onChanged,
          style: TextStyle(
            fontFamily: ltr ? 'Poppins' : 'Shabnam',
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: c.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(fontFamily: ltr ? 'Poppins' : 'Shabnam', fontSize: 11.5, color: c.textSecondary.withValues(alpha: 0.6)),
            prefixIcon: Icon(icon, size: 18, color: c.primary),
            filled: true,
            fillColor: c.surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.primary, width: 1.4)),
          ),
        ),
      ],
    );
  }
}

class _BankCardDashFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final clipped = digits.length > 16 ? digits.substring(0, 16) : digits;
    final parts = <String>[];
    for (int i = 0; i < clipped.length; i += 4) {
      final end = (i + 4 < clipped.length) ? i + 4 : clipped.length;
      parts.add(clipped.substring(i, end));
    }
    final formatted = parts.join('-');
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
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
