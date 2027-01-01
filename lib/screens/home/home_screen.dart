import 'dart:async';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../theme/kara/kara_logo.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_pay_logo.dart';
import '../../widgets/kara_duotone_tile.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_banner_media_layer.dart';
import '../../widgets/kara_update_banner.dart';
import '../virtual/virtual_products_screen.dart';
import 'my_services_screen.dart';

/// صفحه اصلی کارا — طراحی مدرن و روان الهام‌گرفته از سبک «آپ» (Asan Pardakht)
/// با منوی کناری حرفه‌ای، دو کارت سریع، بنر اسلایدر، گرید ۳ ستونه آیکون‌محور و داک شناور.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _bannerCtrl = PageController();
  Timer? _bannerTimer;
  Timer? _balanceTimer;
  int _lastTabIndex = 0;
  int? _lastKnownBalance;
  bool _showingBalancePopup = false;
  int _unreadNotifs = 0;

  Map<String, dynamic>? _dashboard;
  Map<String, dynamic>? _license;
  bool _loading = true;
  bool _showMore = false;
  int _bannerIndex = 0;
  bool _homeBannersEnabled = true;
  bool _homeBannersLoaded = false;
  List<_PromoBanner> _remoteBanners = const [];

  static const _banners = [
    _PromoBanner(
      title: 'اشتراک ویژه سرویس هوشمند پرسرعت',
      subtitle: 'اتصال پایدار و بدون قطعی در تمام اپراتورها',
      cta: 'مشاهده پلن‌ها',
      colors: [Color(0xFF4C1D95), Color(0xFF7C3AED)],
      icon: Icons.rocket_launch_rounded,
      actionType: 'tab',
      actionTarget: '1',
    ),
    _PromoBanner(
      title: 'مولتی‌مدیا، فیلم و کلیپ',
      subtitle: 'آرشیو روزانه با اشتراک ماهانه و محتوای رایگان',
      cta: 'ورود به بخش',
      colors: [Color(0xFFB45309), Color(0xFFFF6B00)],
      icon: Icons.play_circle_fill_rounded,
      actionType: 'route',
      actionTarget: '/media',
    ),
    _PromoBanner(
      title: 'بازار آگهی‌ها و رزرو اقامتگاه',
      subtitle: 'خرید و فروش سریع با فرم‌های هوشمند و پیشرفته',
      cta: 'مشاهده آگهی‌ها',
      colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
      icon: Icons.storefront_rounded,
      actionType: 'tab',
      actionTarget: '3',
    ),
  ];

  static Color _parseHexColor(String? raw, Color fallback) {
    final s = (raw ?? '').replaceAll('#', '').trim();
    if (s.length == 6) {
      final v = int.tryParse('FF$s', radix: 16);
      if (v != null) return Color(v);
    } else if (s.length == 8) {
      final v = int.tryParse(s, radix: 16);
      if (v != null) return Color(v);
    }
    return fallback;
  }

  static IconData _iconFromKey(String? key) {
    switch ((key ?? '').toLowerCase()) {
      case 'play':
      case 'media':
        return Icons.play_circle_fill_rounded;
      case 'store':
      case 'ads':
        return Icons.storefront_rounded;
      case 'villa':
      case 'stay':
        return Icons.villa_rounded;
      case 'pay':
      case 'shop':
        return Icons.shopping_bag_rounded;
      case 'rates':
        return Icons.currency_exchange_rounded;
      case 'sparkles':
        return Icons.auto_awesome_rounded;
      case 'percent':
        return Icons.local_offer_rounded;
      case 'gift':
        return Icons.card_giftcard_rounded;
      case 'shield':
        return Icons.shield_rounded;
      case 'crown':
        return Icons.workspace_premium_rounded;
      case 'fire':
        return Icons.local_fire_department_rounded;
      case 'star':
        return Icons.star_rounded;
      case 'bolt':
        return Icons.bolt_rounded;
      case 'diamond':
        return Icons.diamond_rounded;
      case 'support':
        return Icons.support_agent_rounded;
      case 'bell':
        return Icons.notifications_active_rounded;
      case 'wallet':
        return Icons.account_balance_wallet_rounded;
      case 'megaphone':
        return Icons.campaign_rounded;
      case 'heart':
        return Icons.favorite_rounded;
      case 'check':
        return Icons.verified_rounded;
      case 'trending':
        return Icons.trending_up_rounded;
      case 'globe':
        return Icons.public_rounded;
      case 'lock':
        return Icons.lock_rounded;
      case 'camera':
        return Icons.camera_alt_rounded;
      case 'music':
        return Icons.music_note_rounded;
      case 'truck':
        return Icons.local_shipping_rounded;
      case 'tag':
        return Icons.sell_rounded;
      case 'trophy':
        return Icons.emoji_events_rounded;
      default:
        return Icons.rocket_launch_rounded;
    }
  }

  Future<void> _loadHomeBanners() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/home/banners');
      if (!mounted) return;
      final enabled = res['enabled'] != false;
      final raw = (res['items'] as List?) ?? const [];
      final parsed = <_PromoBanner>[];
      for (final item in raw) {
        if (item is Map) {
          final c1 = _parseHexColor(item['color']?.toString(), const Color(0xFF7C3AED));
          final c2 = _parseHexColor(item['color2']?.toString(), const Color(0xFF2563EB));
          final expRaw = '${item['expires_at'] ?? ''}'.trim();
          DateTime? expAt;
          if (expRaw.isNotEmpty) {
            expAt = DateTime.tryParse(expRaw)?.toUtc();
          }
          parsed.add(_PromoBanner(
            title: '${item['title'] ?? ''}',
            subtitle: '${item['subtitle'] ?? ''}',
            cta: '${item['cta'] ?? ''}',
            badge: '${item['badge'] ?? ''}',
            style: '${item['style'] ?? 'aurora'}',
            colors: [c1, c2],
            icon: _iconFromKey(item['icon']?.toString()),
            actionType: '${item['action_type'] ?? 'none'}',
            actionTarget: '${item['action_target'] ?? ''}',
            mediaUrl: '${item['media_url'] ?? ''}'.trim(),
            mediaType: '${item['media_type'] ?? 'none'}'.trim(),
            mediaFit: '${item['media_fit'] ?? 'smart_cover'}'.trim(),
            mediaAnim: '${item['media_anim'] ?? 'ken_burns'}'.trim(),
            mediaOpacity: (num.tryParse('${item['media_opacity'] ?? 0.78}') ?? 0.78).toDouble().clamp(0.15, 1.0),
            expiresAt: expAt,
          ));
        }
      }
      setState(() {
        _homeBannersEnabled = enabled;
        _remoteBanners = parsed;
        _homeBannersLoaded = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _homeBannersLoaded = true);
      }
    }
  }

  List<_PromoBanner> _visibleBanners(bool vpnEnabled) {
    // Wait for server response so old/default banners NEVER flash before real ones!
    if (!_homeBannersLoaded || !_homeBannersEnabled) return const [];
    final nowUtc = DateTime.now().toUtc();
    if (_remoteBanners.isNotEmpty) {
      return _remoteBanners
          .where((b) =>
              (b.expiresAt == null || nowUtc.isBefore(b.expiresAt!)) &&
              (vpnEnabled || !(b.actionType == 'tab' && b.actionTarget == '1')))
          .toList();
    }
    return _banners.where((b) => vpnEnabled || !(b.actionType == 'tab' && b.actionTarget == '1')).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _loadLicense();
    _loadHomeBanners();
    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      final nowUtc = DateTime.now().toUtc();
      final hadExpired = _remoteBanners.any((b) => b.expiresAt != null && !nowUtc.isBefore(b.expiresAt!));
      if (hadExpired) {
        setState(() {
          _remoteBanners = _remoteBanners.where((b) => b.expiresAt == null || nowUtc.isBefore(b.expiresAt!)).toList();
          if (_bannerIndex >= _remoteBanners.length) _bannerIndex = 0;
        });
        _loadHomeBanners();
      }
      if (!_bannerCtrl.hasClients) return;
      final list = _visibleBanners(context.read<AppProvider>().vpnEnabled);
      if (list.isEmpty) return;
      final next = (_bannerIndex + 1) % list.length;
      _bannerCtrl.animateToPage(
        next,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
    _balanceTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && context.read<AppProvider>().isLoggedIn) {
        _loadDashboard();
      }
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _balanceTimer?.cancel();
    _bannerCtrl.dispose();
    super.dispose();
  }

  Future<void> _showBalanceChangeModal({required int diff, required int newBalance}) async {
    _showingBalancePopup = true;
    final isCredit = diff > 0;
    final absDiff = diff.abs();
    String reasonText = '';
    try {
      final nRes = await context.read<AppProvider>().api.get('/api/account/notifications');
      final items = (nRes['items'] as List?) ?? [];
      for (final raw in items) {
        if (raw is Map) {
          final ev = '${raw['event'] ?? ''}'.toLowerCase();
          final body = '${raw['body'] ?? raw['text'] ?? ''}'.trim();
          if (body.isNotEmpty &&
              ((isCredit && (ev == 'deposit' || ev == 'topup' || ev == 'refund' || body.contains('اضافه') || body.contains('شارژ'))) ||
               (!isCredit && (ev == 'wallet_debit' || body.contains('کسر'))))) {
            reasonText = body;
            break;
          }
        }
      }
    } catch (_) {}
    if (reasonText.isEmpty) {
      try {
        final txRes = await context.read<AppProvider>().api.get('/api/wallet/transactions?page=1&limit=10');
        final txs = (txRes['items'] as List?) ?? [];
        String formatTxReason(Map raw) {
          final title = '${raw['title'] ?? ''}'.trim();
          final sub = '${raw['subtitle'] ?? ''}'.trim();
          final desc = '${raw['description'] ?? ''}'.trim();
          final ref = '${raw['ref_code'] ?? ''}'.trim();
          String base;
          if (title.isNotEmpty && sub.isNotEmpty && !title.contains(sub)) {
            base = '$title — $sub';
          } else {
            base = title.isNotEmpty ? title : (sub.isNotEmpty ? sub : desc);
          }
          if (ref.isNotEmpty && !base.contains(ref)) {
            base = '$base ($ref)';
          }
          return base.trim();
        }
        // Pass 1: exact sign + exact amount match, excluding unconfirmed review/rejected invoices
        for (final raw in txs) {
          if (raw is Map) {
            final st = '${raw['status'] ?? ''}'.toLowerCase();
            if (st == 'review' || st == 'rejected') continue;
            final amt = (num.tryParse('${raw['amount'] ?? 0}') ?? 0).round();
            if (amt == diff) {
              reasonText = formatTxReason(raw);
              if (reasonText.isNotEmpty) break;
            }
          }
        }
        // Pass 2 fallback: newest settled transaction with matching sign
        if (reasonText.isEmpty) {
          for (final raw in txs) {
            if (raw is Map) {
              final st = '${raw['status'] ?? ''}'.toLowerCase();
              if (st == 'review' || st == 'rejected') continue;
              final amt = (num.tryParse('${raw['amount'] ?? 0}') ?? 0).round();
              if ((isCredit && amt > 0) || (!isCredit && amt < 0)) {
                reasonText = formatTxReason(raw);
                if (reasonText.isNotEmpty) break;
              }
            }
          }
        }
      } catch (_) {}
    }
    if (!mounted) {
      _showingBalancePopup = false;
      return;
    }
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'balance_change',
      barrierColor: Colors.black.withValues(alpha: 0.62),
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (ctx, _, __) {
        final cc = KaraColors.of(ctx);
        final accent = isCredit ? cc.success : const Color(0xFFEF4444);
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 324,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: cc.card,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.5),
                boxShadow: [
                  BoxShadow(color: accent.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 8)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isCredit
                            ? [const Color(0xFF10B981), const Color(0xFF059669)]
                            : [const Color(0xFFEF4444), const Color(0xFF991B1B)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: accent.withValues(alpha: 0.4), blurRadius: 18, offset: const Offset(0, 5)),
                      ],
                    ),
                    child: Icon(
                      isCredit ? Icons.celebration_rounded : Icons.sentiment_dissatisfied_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ).animate()
                      .scaleXY(begin: 0.5, end: 1, duration: 420.ms, curve: Curves.elasticOut)
                      .then()
                      .shake(hz: isCredit ? 2 : 4, duration: 450.ms, offset: Offset(isCredit ? 0 : 4, isCredit ? -3 : 0)),
                  const SizedBox(height: 16),
                  Text(
                    isCredit ? 'کیف پول شما شارژ شد!' : 'کسر موجودی از کیف پول',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16.5, fontWeight: FontWeight.w800, color: cc.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${isCredit ? '+' : '−'}${faFormatInt(absDiff)}',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 17, fontWeight: FontWeight.w800, color: accent),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'تومان',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700, color: accent),
                        ),
                      ],
                    ),
                  ),
                  if (reasonText.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: cc.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: accent.withValues(alpha: 0.25)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.info_outline_rounded, size: 13.5, color: accent),
                              const SizedBox(width: 4),
                              Text(
                                'توضیحات / علت',
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w800, color: accent),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            faDigits(reasonText),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, height: 1.65, color: cc.textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: cc.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: cc.cardBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('موجودی جدید:', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: cc.textSecondary)),
                        Text('${faFormatInt(newBalance)} تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: cc.textPrimary)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        isCredit ? 'عالیه، متوجه شدم' : 'متوجه شدم',
                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800),
                      ),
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
    _showingBalancePopup = false;
  }

  Future<void> _loadLicense() async {
    final app = context.read<AppProvider>();
    if (!app.isAdmin) return;
    try {
      final data = await app.api.getLicense();
      if (mounted) {
        setState(() {
          _license = (data['license'] as Map?)?.cast<String, dynamic>() ?? data;
        });
      }
    } catch (_) {
      // License is admin-only and optional on home.
    }
  }

  Future<void> _loadDashboard() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final data = await app.api.getDashboard();
      if (data.containsKey('vpn_enabled')) {
        app.setVpnEnabled(data['vpn_enabled'] != false);
      }
      if (data['is_admin'] == true) {
        await app.setIsAdmin(true);
      } else if (data['is_admin'] == false && (app.api.adminToken == null || app.api.adminToken!.isEmpty)) {
        await app.setIsAdmin(false);
      }
      if (mounted) {
        final newBal = num.tryParse('${data['balance'] ?? ''}')?.round();
        final prevBal = _lastKnownBalance;
        final dashUnread = int.tryParse('${data['unread_notifications'] ?? data['notifications_unread'] ?? -1}') ?? -1;
        setState(() {
          _dashboard = data;
          if (dashUnread >= 0) _unreadNotifs = dashUnread;
          _loading = false;
        });
        // Also fetch unread notification count if dashboard didn't include it.
        if (dashUnread < 0) {
          try {
            final nRes = await app.api.get('/api/account/notifications');
            final list = (nRes['items'] as List?) ?? [];
            final unreadCnt = list.where((e) => e is Map && e['read'] != true).length;
            if (mounted && unreadCnt != _unreadNotifs) {
              setState(() => _unreadNotifs = unreadCnt);
            }
          } catch (_) {}
        }
        if (newBal != null) {
          _lastKnownBalance = newBal;
          if (prevBal != null && newBal != prevBal && !_showingBalancePopup) {
            final diff = newBal - prevBal;
            _showBalanceChangeModal(diff: diff, newBalance: newBal);
          }
        }
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goTab(int index) => context.read<AppProvider>().goTab(index);

  Future<void> _openRoute(String route) async {
    await Navigator.of(context).pushNamed(route);
  }

  void _openGlobalSearch() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _KaraGlobalSearchSheet(
        vpnEnabled: context.read<AppProvider>().vpnEnabled,
        onGoTab: _goTab,
        onOpenRoute: _openRoute,
      ),
    );
  }

  Future<void> _handleBanner(_PromoBanner b) async {
    final target = b.actionTarget.trim();
    if (b.actionType == 'none' || target.isEmpty) return;
    if (b.actionType == 'tab') {
      _goTab(int.tryParse(target) ?? 0);
      return;
    }
    final lower = target.toLowerCase();
    final looksExternal = b.actionType == 'url' ||
        b.actionType == 'link' ||
        b.actionType == 'external' ||
        lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('tg://') ||
        lower.startsWith('tel:') ||
        lower.startsWith('mailto:') ||
        lower.startsWith('t.me/') ||
        lower.startsWith('www.') ||
        lower.startsWith('@');
    if (looksExternal) {
      String normalized = target;
      if (normalized.startsWith('@')) {
        normalized = 'https://t.me/${normalized.substring(1).trim()}';
      } else if (!lower.startsWith('http://') &&
          !lower.startsWith('https://') &&
          !lower.startsWith('tg://') &&
          !lower.startsWith('tel:') &&
          !lower.startsWith('mailto:')) {
        normalized = 'https://$normalized';
      }
      final uri = Uri.tryParse(normalized);
      if (uri == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('آدرس لینک بنر نامعتبر است.')),
          );
        }
        return;
      }
      try {
        final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!ok) {
          await launchUrl(uri, mode: LaunchMode.platformDefault);
        }
      } catch (_) {
        try {
          await launchUrl(uri, mode: LaunchMode.platformDefault);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('امکان باز کردن این لینک وجود ندارد.')),
            );
          }
        }
      }
      return;
    }
    _openRoute(target);
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final app = context.watch<AppProvider>();
    final isDark = c.isDark;
    final tileBg = isDark ? const Color(0xFF1A1D23) : Colors.white;
    if (app.tabIndex == 0 && _lastTabIndex != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadDashboard();
          _loadHomeBanners();
        }
      });
    }
    _lastTabIndex = app.tabIndex;
    final rawBal = num.tryParse('${_dashboard?['balance'] ?? ''}')?.round();
    final balance = rawBal == null
        ? null
        : () {
            const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
            final s = rawBal.abs().toString();
            final buf = StringBuffer();
            for (var i = 0; i < s.length; i++) {
              if (i > 0 && (s.length - i) % 3 == 0) buf.write('٬');
              buf.write(fa[s.codeUnitAt(i) - 48]);
            }
            return '${rawBal < 0 ? '-' : ''}$buf';
          }();

    final tiles = <_ServiceTileData>[
      if (app.vpnEnabled)
        _ServiceTileData(
          label: 'سرویس ویژه',
          icon: Icons.shield_rounded,
          color: const Color(0xFF2563EB),
          onTap: () => _goTab(1),
        ),
      _ServiceTileData(
        label: 'مولتی‌مدیا',
        icon: Icons.play_circle_filled_rounded,
        color: const Color(0xFFE11D48),
        onTap: () => _openRoute('/media'),
      ),
      _ServiceTileData(
        label: 'نرخ ارز',
        icon: Icons.currency_exchange_rounded,
        color: const Color(0xFFF59E0B),
        onTap: () => _openRoute('/rates'),
      ),
      _ServiceTileData(
        label: 'محصولات مجازی',
        icon: Icons.view_in_ar_rounded,
        color: const Color(0xFF6366F1),
        customLogo: KaraVirtualProductsIcon(size: 42, isDark: isDark),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const VirtualProductsScreen()),
        ),
      ),
    ];

    final extraTiles = <_ServiceTileData>[];

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: isDark ? const Color(0xFF0F1115) : const Color(0xFFF3F5F9),
      drawer: _KaraDrawer(
        c: c,
        app: app,
        fullName: '${_dashboard?['full_name'] ?? (_dashboard?['user'] is Map ? _dashboard!['user']['full_name'] : '') ?? ''}'.trim(),
        karaId: '${_dashboard?['kara_id'] ?? (_dashboard?['user'] is Map ? _dashboard!['user']['kara_id'] : '') ?? ''}'.trim(),
        showMore: _showMore,
        onToggleMore: (v) => setState(() => _showMore = v),
        onGoTab: (i) {
          Navigator.pop(context);
          _goTab(i);
        },
        onOpenRoute: (r) {
          Navigator.pop(context);
          _openRoute(r);
        },
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: c.primary,
          onRefresh: () async {
            await _loadDashboard();
            await _loadLicense();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              // ---- Top Bar (آپ style) ----
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: Row(
                    children: [
                      // Framed Menu Button
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () => _scaffoldKey.currentState?.openDrawer(),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: tileBg,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Icon(Icons.menu_rounded, color: c.textPrimary, size: 22),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const KaraLogo(size: 32),
                          const SizedBox(width: 8),
                          Text(
                            'کارا',
                            style: TextStyle(
                              fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // Framed Notification Button
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () async {
                            setState(() => _unreadNotifs = 0);
                            await _openRoute('/notifications');
                            if (mounted) _loadDashboard();
                          },
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: _unreadNotifs > 0
                                  ? const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.18 : 0.10)
                                  : tileBg,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: _unreadNotifs > 0
                                    ? const Color(0xFFFF6B00).withValues(alpha: 0.45)
                                    : (isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0)),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (_unreadNotifs > 0 ? const Color(0xFFFF6B00) : Colors.black)
                                      .withValues(alpha: isDark ? 0.25 : 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  _unreadNotifs > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                                  color: _unreadNotifs > 0 ? const Color(0xFFFF6B00) : c.textPrimary,
                                  size: 21,
                                ),
                                if (_unreadNotifs > 0)
                                  Positioned(
                                    top: -4,
                                    left: -4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEF4444),
                                        borderRadius: BorderRadius.circular(99),
                                        border: Border.all(color: c.surface, width: 1.5),
                                      ),
                                      child: Text(
                                        _unreadNotifs > 9 ? '+۹' : faFormatInt(_unreadNotifs),
                                        style: const TextStyle(
                                          fontFamily: 'Poppins',
                                          fontFamilyFallback: ['Shabnam'],
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                          height: 1.1,
                                        ),
                                      ),
                                    ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).scaleXY(begin: 0.9, end: 1.12, duration: 700.ms),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Framed Search Button -> Smart Global In-App Search
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: _openGlobalSearch,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: tileBg,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Icon(Icons.search_rounded, color: c.textPrimary, size: 21),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ---- Two 3D Quick-Action Cards (Wallet & My Services) ----
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: _QuickPill(
                          title: 'کیف پول کارا',
                          label: balance != null ? '$balance تومان' : '۰ تومان',
                          icon: Icons.account_balance_wallet_rounded,
                          gradStart: const Color(0xFFFF8A3D),
                          gradEnd: const Color(0xFFEA580C),
                          onTap: () => _goTab(2),
                        ).animate().fadeIn(duration: 240.ms).slideX(begin: 0.08, end: 0, curve: Curves.easeOutCubic),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickPill(
                          title: 'مدیریت خدمات',
                          label: 'سرویس‌های من',
                          icon: Icons.inventory_2_rounded,
                          gradStart: const Color(0xFF0F172A),
                          gradEnd: const Color(0xFF1D4ED8),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const MyServicesScreen()),
                          ),
                        ).animate(delay: 70.ms).fadeIn(duration: 240.ms).slideX(begin: -0.08, end: 0, curve: Curves.easeOutCubic),
                      ),
                    ],
                  ),
                ),
              ),

              // ---- Update Banner ----
              const SliverToBoxAdapter(child: KaraUpdateBanner()),

              // ---- Admin-Only License Warning ----
              if (app.isAdmin && _license != null && _license!['active'] != true)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                    child: _LicenseBanner(license: _license!),
                  ),
                ),

              // ---- Home Promo Banner Carousel (controlled solely from Admin Panel) ----
              if (_homeBannersEnabled)
                SliverToBoxAdapter(
                  child: Builder(
                    builder: (context) {
                      final visBanners = _visibleBanners(context.watch<AppProvider>().vpnEnabled);
                      if (visBanners.isEmpty) return const SizedBox.shrink();
                      final safeIdx = _bannerIndex.clamp(0, visBanners.length - 1);
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                        child: SizedBox(
                          height: 142,
                          child: Stack(
                            alignment: Alignment.bottomCenter,
                            children: [
                              PageView.builder(
                                controller: _bannerCtrl,
                                itemCount: visBanners.length,
                                physics: const BouncingScrollPhysics(),
                                onPageChanged: (i) => setState(() => _bannerIndex = i),
                                itemBuilder: (context, i) {
                                  final isCurrent = i == safeIdx;
                                  return AnimatedScale(
                                    scale: isCurrent ? 1.0 : 0.94,
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeOutCubic,
                                    child: AnimatedOpacity(
                                      opacity: isCurrent ? 1.0 : 0.72,
                                      duration: const Duration(milliseconds: 280),
                                      child: _BannerCard(
                                        banner: visBanners[i],
                                        onTap: () => _handleBanner(visBanners[i]),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              if (visBanners.length > 1)
                                Positioned(
                                  bottom: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.24),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: List.generate(
                                        visBanners.length,
                                        (i) => AnimatedContainer(
                                          duration: const Duration(milliseconds: 280),
                                          curve: Curves.easeOutBack,
                                          margin: const EdgeInsets.symmetric(horizontal: 3),
                                          width: safeIdx == i ? 22 : 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: safeIdx == i
                                                ? Colors.white
                                                : Colors.white.withValues(alpha: 0.45),
                                            borderRadius: BorderRadius.circular(99),
                                            boxShadow: safeIdx == i
                                                ? [BoxShadow(color: Colors.white.withValues(alpha: 0.65), blurRadius: 6)]
                                                : const [],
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

              // ---- Smart Centered Squircle Grid (auto-centers & wraps neatly into lower rows) ----
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                sliver: SliverToBoxAdapter(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final all = _showMore ? [...tiles, ...extraTiles] : tiles;
                      const gap = 10.0;
                      const maxPerRow = 4;
                      final tileW = ((constraints.maxWidth - gap * (maxPerRow - 1)) / maxPerRow).clamp(72.0, 96.0);
                      return Center(
                        child: AnimatedSize(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            runAlignment: WrapAlignment.center,
                            spacing: gap,
                            runSpacing: 14,
                            children: [
                              for (int i = 0; i < all.length; i++)
                                SizedBox(
                                  width: tileW,
                                  child: _SquircleTile(
                                    data: all[i],
                                    tileBg: tileBg,
                                    isDark: isDark,
                                    textColor: c.textPrimary,
                                  ),
                                )
                                    .animate(delay: (45 * i).ms)
                                    .fadeIn(duration: 240.ms)
                                    .scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              // ---- Floating Quick Dock (anchored cleanly at bottom of viewport) ----
              SliverFillRemaining(
                hasScrollBody: false,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 92),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                      decoration: BoxDecoration(
                        gradient: isDark
                            ? const LinearGradient(
                                colors: [Color(0xFF171C26), Color(0xFF10131A)],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              )
                            : const LinearGradient(
                                colors: [Colors.white, Color(0xFFF8FAFC)],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isDark ? Colors.white.withValues(alpha: 0.1) : const Color(0xFFE2E8F0),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.08),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Centered animated title with sleek gradient accent lines
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Container(
                                  height: 1.5,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.transparent,
                                        const Color(0xFFFF6B00).withValues(alpha: 0.55),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.14 : 0.09),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.28)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF6B00),
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(color: const Color(0xFFFF6B00).withValues(alpha: 0.75), blurRadius: 7),
                                        ],
                                      ),
                                    )
                                        .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                                        .scale(begin: const Offset(0.75, 0.75), end: const Offset(1.3, 1.3), duration: 900.ms),
                                    const SizedBox(width: 7),
                                    Text(
                                      'بخش‌های ویژه کارا',
                                      style: TextStyle(
                                        fontFamily: 'Shabnam',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                                  .animate()
                                  .fadeIn(duration: 320.ms)
                                  .scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1))
                                  .animate(onPlay: (ctrl) => ctrl.repeat(period: 4200.ms))
                                  .shimmer(duration: 1400.ms, delay: 1400.ms, color: const Color(0xFFFF6B00).withValues(alpha: 0.25)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Container(
                                  height: 1.5,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        const Color(0xFFFF6B00).withValues(alpha: 0.55),
                                        Colors.transparent,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 13),
                          Row(
                            children: [
                              Expanded(
                                child: _showcaseTile(
                                  title: 'کارا پی',
                                  subtitle: 'فروشگاه',
                                  accent: const Color(0xFFFF6B00),
                                  customIcon: KaraDuotoneIcon(
                                    icon: Icons.shopping_bag_rounded,
                                    color: const Color(0xFFFF6B00),
                                    size: 36,
                                    isDark: isDark,
                                  ),
                                  isDark: isDark,
                                  onTap: () => _openRoute('/shop'),
                                ).animate(delay: 40.ms).fadeIn(duration: 240.ms).slideY(begin: 0.12, end: 0),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _showcaseTile(
                                  title: 'آگهی‌ها',
                                  subtitle: 'خرید و فروش',
                                  accent: const Color(0xFFF59E0B),
                                  customIcon: KaraDuotoneIcon(
                                    icon: Icons.campaign_rounded,
                                    color: const Color(0xFFF59E0B),
                                    size: 36,
                                    isDark: isDark,
                                  ),
                                  isDark: isDark,
                                  onTap: () => _goTab(3),
                                ).animate(delay: 100.ms).fadeIn(duration: 240.ms).slideY(begin: 0.12, end: 0),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _showcaseTile(
                                  title: 'اقامتگاه',
                                  subtitle: 'رزرو آنلاین',
                                  accent: const Color(0xFF8B5CF6),
                                  customIcon: KaraDuotoneIcon(
                                    icon: Icons.villa_rounded,
                                    color: const Color(0xFF8B5CF6),
                                    size: 36,
                                    isDark: isDark,
                                  ),
                                  isDark: isDark,
                                  onTap: () => _openRoute('/stay'),
                                ).animate(delay: 160.ms).fadeIn(duration: 240.ms).slideY(begin: 0.12, end: 0),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: _QuickShortcutsSection(
                    isDark: isDark,
                    onOpenRoute: _openRoute,
                    onGoTab: _goTab,
                  ),
                ),
              ),
              if (_loading)
                const SliverToBoxAdapter(child: SizedBox(height: 8)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _showcaseTile({
    required String title,
    required String subtitle,
    required Color accent,
    IconData? icon,
    Widget? customIcon,
    required bool isDark,
    String? badge,
    required VoidCallback onTap,
  }) =>
      Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: isDark ? 0.22 : 0.12),
                  isDark ? const Color(0xFF1A1F29) : Colors.white,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: accent.withValues(alpha: isDark ? 0.38 : 0.28),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: isDark ? 0.20 : 0.13),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Top glowing accent bar
                Positioned(
                  top: 0,
                  left: 16,
                  right: 16,
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accent.withValues(alpha: 0.0),
                          accent,
                          accent.withValues(alpha: 0.0),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 13, 6, 11),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Crisp elevated squircle icon badge
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF13161C) : Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: accent.withValues(alpha: isDark ? 0.30 : 0.20)),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: isDark ? 0.22 : 0.16),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: customIcon ?? Icon(icon, color: accent, size: 26),
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Shabnam',
                          fontSize: 12.2,
                          fontWeight: FontWeight.w900,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: isDark ? 0.20 : 0.12),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 9.2,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (badge != null)
                  Positioned(
                    top: -16,
                    left: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFE11D48), Color(0xFFFF6B00)]),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(badge, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 8.5, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _QuickPill extends StatelessWidget {
  final String title;
  final String label;
  final IconData icon;
  final Color gradStart;
  final Color gradEnd;
  final VoidCallback onTap;

  const _QuickPill({
    required this.title,
    required this.label,
    required this.icon,
    required this.gradStart,
    required this.gradEnd,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [gradStart, gradEnd],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.24),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: gradEnd.withValues(alpha: 0.38),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Subtle top-left 3D sheen highlight
              Positioned(
                top: -20,
                left: -14,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: Icon(icon, size: 21, color: Colors.white),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 9.8,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.80),
                          ),
                        ),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: const TextStyle(
                              fontFamily: 'Shabnam',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.chevron_left_rounded, size: 15, color: Colors.white),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PromoBanner {
  final String title;
  final String subtitle;
  final String cta;
  final List<Color> colors;
  final IconData icon;
  final String actionType;
  final String actionTarget;
  final String badge;
  final String style;
  final String mediaUrl;
  final String mediaType;
  final String mediaFit;
  final String mediaAnim;
  final double mediaOpacity;
  final DateTime? expiresAt;

  const _PromoBanner({
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.colors,
    required this.icon,
    required this.actionType,
    required this.actionTarget,
    this.badge = '',
    this.style = 'aurora',
    this.mediaUrl = '',
    this.mediaType = 'none',
    this.mediaFit = 'smart_cover',
    this.mediaAnim = 'ken_burns',
    this.mediaOpacity = 0.78,
    this.expiresAt,
  });
}

class _BannerCard extends StatefulWidget {
  final _PromoBanner banner;
  final VoidCallback onTap;

  const _BannerCard({required this.banner, required this.onTap});

  @override
  State<_BannerCard> createState() => _BannerCardState();
}

class _BannerCardState extends State<_BannerCard> with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banner = widget.banner;
    final hasAction = banner.actionType != 'none' && banner.actionTarget.trim().isNotEmpty;
    final showCta = banner.cta.trim().isNotEmpty;
    return RepaintBoundary(
      child: GestureDetector(
      onTap: hasAction ? widget.onTap : null,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, child) {
          final t = Curves.easeInOutSine.transform(_anim.value);
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: banner.colors,
                begin: banner.style == 'diagonal'
                    ? Alignment(-1.0 + t * 0.7, -1.0)
                    : Alignment(1.0 - t * 0.25, -1.0),
                end: banner.style == 'diagonal'
                    ? Alignment(1.0, 1.0 - t * 0.5)
                    : Alignment(-1.0, 1.0 - t * 0.2),
              ),
              borderRadius: BorderRadius.circular(22),
              border: banner.style == 'glass'
                  ? Border.all(
                      color: Colors.white.withValues(alpha: 0.26 + t * 0.22),
                      width: 1.3,
                    )
                  : null,
              boxShadow: [
                BoxShadow(
                  color: banner.colors.last.withValues(alpha: 0.28 + t * 0.14),
                  blurRadius: 16 + t * 6,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Stack(
              children: [
                if (banner.mediaUrl.isNotEmpty && banner.mediaType != 'none')
                  KaraBannerMediaLayer(
                    url: context.read<AppProvider>().resolveMediaUrl(banner.mediaUrl),
                    mediaType: banner.mediaType,
                    fitMode: banner.mediaFit,
                    animMode: banner.mediaAnim,
                    opacity: banner.mediaOpacity,
                    progress: _anim.value,
                  ),
                KaraBannerFxLayer(
                  style: banner.style,
                  progress: _anim.value,
                  c1: banner.colors.first,
                  c2: banner.colors.last,
                ),
                child!,
              ],
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (banner.badge.trim().isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          banner.badge.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                    ],
                    Text(
                      banner.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      banner.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                        fontSize: 11.5,
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                    if (showCta) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          banner.cta,
                          style: TextStyle(
                            fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: banner.colors.first,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AnimatedBuilder(
                animation: _anim,
                builder: (context, iconChild) {
                  final f = Curves.easeInOutSine.transform(_anim.value);
                  return Transform.translate(
                    offset: Offset(0, -3 + f * 6),
                    child: iconChild,
                  );
                },
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: banner.style == 'glass' ? 0.24 : 0.16),
                    borderRadius: BorderRadius.circular(18),
                    border: banner.style == 'glass'
                        ? Border.all(color: Colors.white.withValues(alpha: 0.35))
                        : null,
                  ),
                  child: Icon(banner.icon, color: Colors.white, size: 32),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _ServiceTileData {
  final String label;
  final IconData icon;
  final Color color;
  final String? badge;
  final bool isAccent;
  final Widget? customLogo;
  final VoidCallback onTap;

  const _ServiceTileData({
    required this.label,
    required this.icon,
    required this.color,
    this.badge,
    this.isAccent = false,
    this.customLogo,
    required this.onTap,
  });
}

class _SquircleTile extends StatelessWidget {
  final _ServiceTileData data;
  final Color tileBg;
  final bool isDark;
  final Color textColor;

  const _SquircleTile({
    required this.data,
    required this.tileBg,
    required this.isDark,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: data.onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              KaraSquircleCover(
                isDark: isDark,
                size: 78,
                child: data.customLogo ??
                    KaraDuotoneIcon(
                      icon: data.icon,
                      color: data.color,
                      size: 44,
                      isDark: isDark,
                    ),
              ),
              if (data.badge != null)
                Positioned(
                  top: -6,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      data.badge!,
                      style: const TextStyle(
                        fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            data.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: data.isAccent ? const Color(0xFFFF6B00) : textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _DockAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;

  const _DockAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _KaraDrawer extends StatelessWidget {
  final KaraColors c;
  final AppProvider app;
  final String fullName;
  final String karaId;
  final bool showMore;
  final ValueChanged<bool> onToggleMore;
  final ValueChanged<int> onGoTab;
  final ValueChanged<String> onOpenRoute;

  const _KaraDrawer({
    required this.c,
    required this.app,
    this.fullName = '',
    this.karaId = '',
    required this.showMore,
    required this.onToggleMore,
    required this.onGoTab,
    required this.onOpenRoute,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = c.isDark;
    final pad = MediaQuery.of(context).padding;
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: Padding(
        padding: EdgeInsets.only(
          top: pad.top + 10,
          bottom: pad.bottom + 10,
          right: 10,
          left: 10,
        ),
        child: Material(
          color: isDark ? const Color(0xFF171A1F) : Colors.white,
          elevation: 16,
          shadowColor: Colors.black.withValues(alpha: isDark ? 0.5 : 0.16),
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: Container(
            width: 292,
            height: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0),
                width: 1.1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              children: [
            // ---- Top Row: Framed User Info + Theme Toggle Pill ----
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark ? Colors.white.withValues(alpha: 0.09) : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onGoTab(4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    fullName.isNotEmpty
                                        ? fullName
                                        : (app.isGuest ? 'کاربر مهمان' : 'حساب کاربری'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontFamilyFallback: const ['Shabnam'],
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(Icons.chevron_left_rounded, size: 17, color: c.textSecondary),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              app.phone ?? (app.isGuest ? 'ورود / ثبت‌نام' : 'کاربر کارا'),
                              textDirection: TextDirection.ltr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontFamilyFallback: const ['Shabnam'],
                                fontSize: 11.5,
                                color: c.textSecondary,
                              ),
                            ),
                            if (karaId.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF6B00).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  karaId.toUpperCase(),
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFFF6B00),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Theme Toggle Pill (🌙 | ☀️)
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ThemePillIcon(
                          icon: Icons.dark_mode_rounded,
                          active: isDark,
                          onTap: () {
                            if (!isDark) app.toggleTheme();
                          },
                        ),
                        _ThemePillIcon(
                          icon: Icons.light_mode_rounded,
                          active: !isDark,
                          onTap: () {
                            if (isDark) app.toggleTheme();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              ),
            ),
            Divider(color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0), height: 1),
            // ---- Menu Items ----
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                  _DrawerTile(
                    icon: Icons.receipt_long_rounded,
                    label: 'فهرست تراکنش‌ها',
                    textColor: c.textPrimary,
                    onTap: () {
                      if (!app.isLoggedIn || app.isGuest) {
                        onOpenRoute('/login');
                      } else {
                        onGoTab(2);
                      }
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.notifications_active_rounded,
                    label: 'اعلان‌ها',
                    textColor: c.textPrimary,
                    onTap: () => onOpenRoute('/notifications'),
                  ),
                  _DrawerTile(
                    icon: Icons.smart_toy_rounded,
                    label: 'پشتیبانی AI',
                    textColor: c.textPrimary,
                    onTap: () => onOpenRoute('/ai-chat'),
                  ),
                  _DrawerTile(
                    icon: Icons.support_agent_rounded,
                    label: 'تیکت‌های پشتیبانی',
                    textColor: c.textPrimary,
                    onTap: () => onOpenRoute('/tickets'),
                  ),
                  _DrawerTile(
                    icon: Icons.settings_outlined,
                    label: 'تنظیمات',
                    textColor: c.textPrimary,
                    onTap: () => onGoTab(4),
                  ),
                  _DrawerTile(
                    icon: Icons.info_outline_rounded,
                    label: 'درباره کارا',
                    textColor: c.textPrimary,
                    onTap: () {
                      Navigator.pop(context);
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const _AboutKaraSheet(),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  const _KaraSmartUpdateTile(),
                  // ---- Admin-Only Section (completely hidden from normal users) ----
                  if (app.isAdmin) ...[
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(15),
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.of(context).pushReplacementNamed('/admin');
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.20 : 0.12),
                                  const Color(0xFFEC4899).withValues(alpha: isDark ? 0.14 : 0.08),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.42)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFEC4899)]),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: const Icon(Icons.admin_panel_settings_rounded, color: Colors.white, size: 21),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'ورود به بخش ادمین',
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900, color: c.textPrimary),
                                      ),
                                      Text(
                                        'بازگشت به پنل مدیریت کارا',
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF6B00),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text('ادمین', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  ],
                ),
              ),
            ),
            // ---- Footer: Version (tap = smart update check, long-press = admin) ----
            Divider(color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0), height: 1),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => showKaraSmartUpdateSheet(context),
              onLongPress: () => onOpenRoute('/admin'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Row(
                  children: [
                    Icon(Icons.smartphone_rounded, size: 18, color: c.textSecondary),
                    const SizedBox(width: 8),
                    Text(
                      'نسخه اپلیکیشن ۱.۰.۰',
                      style: TextStyle(
                        fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                        fontSize: 12,
                        color: c.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.check_circle_outline_rounded, size: 20, color: Color(0xFF10B981)),
                  ],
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
}

/// Shared smart update checker & modal sheet for KARA SuperApp.
Future<void> showKaraSmartUpdateSheet(BuildContext context, {Map<String, dynamic>? initialInfo, String? currentVersion}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _KaraSmartUpdateSheet(initialInfo: initialInfo, initialCurrent: currentVersion),
  );
}

class _KaraSmartUpdateTile extends StatefulWidget {
  const _KaraSmartUpdateTile();

  @override
  State<_KaraSmartUpdateTile> createState() => _KaraSmartUpdateTileState();
}

class _KaraSmartUpdateTileState extends State<_KaraSmartUpdateTile> {
  Map<String, dynamic>? _info;
  String _currentVersion = '1.0.0';
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final data = await context.read<AppProvider>().api.checkAppVersion();
      final cur = '${data['current_version'] ?? ''}'.trim();
      if (!mounted) return;
      setState(() {
        _info = data;
        if (cur.isNotEmpty) _currentVersion = cur;
        _checking = false;
      });
    } catch (_) {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final latest = '${_info?['latest_version'] ?? ''}'.trim();
    final hasUpdate = _info?['update_available'] == true || (latest.isNotEmpty && karaIsBehind(latest, _currentVersion));
    final accent = hasUpdate ? const Color(0xFFFF6B00) : const Color(0xFF10B981);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () {
            final navCtx = context;
            showKaraSmartUpdateSheet(navCtx, initialInfo: _info, currentVersion: _currentVersion);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              gradient: hasUpdate
                  ? LinearGradient(
                      colors: [
                        const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.22 : 0.12),
                        const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.14 : 0.08),
                      ],
                    )
                  : null,
              color: hasUpdate ? null : (isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC)),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: hasUpdate
                    ? const Color(0xFFFF6B00).withValues(alpha: 0.55)
                    : (isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0)),
              ),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: hasUpdate
                              ? const [Color(0xFFFF6B00), Color(0xFFF59E0B)]
                              : const [Color(0xFF059669), Color(0xFF10B981)],
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: _checking
                          ? const Padding(
                              padding: EdgeInsets.all(9),
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(
                              hasUpdate ? Icons.system_update_rounded : Icons.verified_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                    ),
                    if (hasUpdate)
                      Positioned(
                        top: -3,
                        right: -3,
                        child: Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            shape: BoxShape.circle,
                            border: Border.all(color: isDark ? const Color(0xFF0F172A) : Colors.white, width: 1.8),
                          ),
                        ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).scale(begin: const Offset(0.85, 0.85), end: const Offset(1.2, 1.2), duration: 700.ms),
                      ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'بروزرسانی هوشمند',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900, color: c.textPrimary),
                      ),
                      Text(
                        _checking
                            ? 'در حال بررسی آخرین نسخه...'
                            : (hasUpdate
                                ? 'نسخه جدید ${faDigits(latest)} آماده دریافت است'
                                : 'اپلیکیشن شما به‌روز است'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: hasUpdate ? const Color(0xFFF59E0B) : c.textSecondary, fontWeight: hasUpdate ? FontWeight.w700 : FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: hasUpdate ? 1 : 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _checking ? '...' : (hasUpdate ? 'جدید' : 'به‌روز'),
                    style: TextStyle(
                      fontFamily: 'Shabnam',
                      fontSize: 9.8,
                      fontWeight: FontWeight.w800,
                      color: hasUpdate ? Colors.white : accent,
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
}

class _KaraSmartUpdateSheet extends StatefulWidget {
  final Map<String, dynamic>? initialInfo;
  final String? initialCurrent;
  const _KaraSmartUpdateSheet({this.initialInfo, this.initialCurrent});

  @override
  State<_KaraSmartUpdateSheet> createState() => _KaraSmartUpdateSheetState();
}

class _KaraSmartUpdateSheetState extends State<_KaraSmartUpdateSheet> {
  Map<String, dynamic>? _info;
  String _current = '1.0.0';
  bool _checking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _info = widget.initialInfo;
    if ((widget.initialCurrent ?? '').trim().isNotEmpty) {
      _current = widget.initialCurrent!.trim();
    }
    if (_info == null) {
      _check();
    }
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      String installed = _current;
      try {
        final pkg = await PackageInfo.fromPlatform();
        if (pkg.version.trim().isNotEmpty) {
          installed = pkg.version.trim();
        }
      } catch (_) {}
      final data = await context.read<AppProvider>().api.checkAppVersion();
      if (!mounted) return;
      setState(() {
        _info = data;
        _current = installed;
        _checking = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = 'بررسی نسخه از سرور ناموفق بود. اتصال اینترنت را بررسی کنید.';
      });
    }
  }

  Future<void> _download(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return;
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      try {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('امکان باز کردن لینک دانلود وجود ندارد.')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final rawLatest = '${_info?['latest_version'] ?? ''}'.trim();
    final latest = rawLatest.isNotEmpty ? rawLatest : _current;
    final notes = '${_info?['notes'] ?? ''}'.trim();
    final url = '${_info?['url'] ?? ''}'.trim();
    final hasUpdate = _info?['update_available'] == true || (latest.isNotEmpty && karaIsBehind(latest, _current));

    Widget versionCard(String title, String val, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Column(
              children: [
                Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  faDigits(val.isEmpty ? '1.0.0' : val),
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 17, fontWeight: FontWeight.w900, color: color),
                ),
              ],
            ),
          ),
        );

    return Container(
      padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(context).padding.bottom + 18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: c.cardBorder)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
          const SizedBox(height: 16),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: hasUpdate
                    ? const [Color(0xFFFF6B00), Color(0xFFF59E0B)]
                    : const [Color(0xFF059669), Color(0xFF10B981)],
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: (hasUpdate ? const Color(0xFFFF6B00) : const Color(0xFF10B981)).withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(hasUpdate ? Icons.system_update_rounded : Icons.verified_rounded, color: Colors.white, size: 30),
          ),
          const SizedBox(height: 12),
          Text(
            hasUpdate ? 'نسخه جدید کارا آماده دریافت است' : 'بروزرسانی هوشمند کارا',
            style: TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900, color: c.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            hasUpdate
                ? 'با یک کلیک آخرین نسخه را مستقیم از سامانه کارا دریافت کنید.'
                : 'در حال حاضر آخرین نسخه رسمی اپلیکیشن روی دستگاه شما نصب است.',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, color: c.textSecondary),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              versionCard('نسخه نصب‌شده', _current, const Color(0xFF64748B)),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Icon(Icons.arrow_back_rounded, size: 20, color: Color(0xFF94A3B8)),
              ),
              versionCard('آخرین نسخه', latest, hasUpdate ? const Color(0xFFFF6B00) : const Color(0xFF10B981)),
            ],
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('تغییرات این نسخه:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  const SizedBox(height: 4),
                  Text(notes, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, height: 1.6, color: c.textSecondary)),
                ],
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, color: Color(0xFFEF4444))),
          ],
          const SizedBox(height: 16),
          if (hasUpdate && url.isNotEmpty)
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B00),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => _download(url),
                icon: const Icon(Icons.download_rounded, size: 20),
                label: const Text('دریافت نسخه جدید از کارا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900)),
              ),
            ),
          if (hasUpdate && url.isNotEmpty) const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: c.cardBorder),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _checking ? null : _check,
              icon: _checking
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.refresh_rounded, size: 19, color: c.textPrimary),
              label: Text(
                _checking ? 'در حال بررسی...' : 'بررسی مجدد نسخه',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickShortcutDef {
  final String key;
  final String label;
  final IconData icon;
  final Color color;
  final String route;
  final int? tab;
  const _QuickShortcutDef({
    required this.key,
    required this.label,
    required this.icon,
    required this.color,
    this.route = '',
    this.tab,
  });
}

const _kAllQuickShortcuts = <_QuickShortcutDef>[
  _QuickShortcutDef(key: 'tickets', label: 'تیکت‌ها', icon: Icons.support_agent_rounded, color: Color(0xFF0EA5E9), route: '/tickets'),
  _QuickShortcutDef(key: 'ai', label: 'پشتیبانی AI', icon: Icons.smart_toy_rounded, color: Color(0xFF8B5CF6), route: '/ai-chat'),
  _QuickShortcutDef(key: 'tx', label: 'تراکنش‌ها', icon: Icons.receipt_long_rounded, color: Color(0xFF10B981), route: '/transactions'),
  _QuickShortcutDef(key: 'notifs', label: 'اعلان‌ها', icon: Icons.notifications_active_rounded, color: Color(0xFFF59E0B), route: '/notifications'),
  _QuickShortcutDef(key: 'rates', label: 'نرخ ارز', icon: Icons.currency_exchange_rounded, color: Color(0xFFEAB308), route: '/rates'),
  _QuickShortcutDef(key: 'media', label: 'مولتی‌مدیا', icon: Icons.play_circle_fill_rounded, color: Color(0xFFF43F5E), route: '/media'),
  _QuickShortcutDef(key: 'services', label: 'سرویس‌های من', icon: Icons.dns_rounded, color: Color(0xFF3B82F6), route: '/my-services'),
  _QuickShortcutDef(key: 'settings', label: 'تنظیمات', icon: Icons.settings_rounded, color: Color(0xFF64748B), tab: 4),
];

const _kDefaultShortcuts = <String>['tickets', 'ai', 'tx', 'notifs'];
const _kShortcutsPrefKey = 'kara_home_quick_shortcuts_v1';

class _QuickShortcutsSection extends StatefulWidget {
  final bool isDark;
  final void Function(String route) onOpenRoute;
  final void Function(int tab) onGoTab;
  const _QuickShortcutsSection({
    required this.isDark,
    required this.onOpenRoute,
    required this.onGoTab,
  });

  @override
  State<_QuickShortcutsSection> createState() => _QuickShortcutsSectionState();
}

class _QuickShortcutsSectionState extends State<_QuickShortcutsSection> {
  List<String> _selected = List<String>.from(_kDefaultShortcuts);

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_kShortcutsPrefKey);
      if (saved != null && saved.isNotEmpty && mounted) {
        final valid = saved.where((k) => _kAllQuickShortcuts.any((s) => s.key == k)).take(4).toList();
        if (valid.isNotEmpty) setState(() => _selected = valid);
      }
    } catch (_) {}
  }

  Future<void> _savePrefs(List<String> keys) async {
    setState(() => _selected = keys);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kShortcutsPrefKey, keys);
    } catch (_) {}
  }

  void _openCustomizer() {
    final c = KaraColors.of(context);
    final isDark = widget.isDark;
    final temp = List<String>.from(_selected);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Container(
          padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).padding.bottom + 16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(top: BorderSide(color: c.cardBorder)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: const Color(0xFFFF6B00).withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.dashboard_customize_rounded, color: Color(0xFFFF6B00), size: 19),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('تنظیم میانبرهای سریع', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary)),
                        Text('حداکثر ۴ میانبر دلخواه انتخاب کنید (${faDigits(temp.length)}/۴)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => setS(() {
                      temp
                        ..clear()
                        ..addAll(_kDefaultShortcuts);
                    }),
                    child: const Text('پیش‌فرض', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFFFF6B00))),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _kAllQuickShortcuts.map((item) {
                  final sel = temp.contains(item.key);
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setS(() {
                        if (sel) {
                          if (temp.length > 1) temp.remove(item.key);
                        } else if (temp.length < 4) {
                          temp.add(item.key);
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: sel ? item.color.withValues(alpha: 0.16) : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC)),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sel ? item.color : c.cardBorder, width: sel ? 1.4 : 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(item.icon, size: 17, color: sel ? item.color : c.textSecondary),
                          const SizedBox(width: 6),
                          Text(
                            item.label,
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: sel ? FontWeight.w900 : FontWeight.w600, color: sel ? c.textPrimary : c.textSecondary),
                          ),
                          if (sel) ...[
                            const SizedBox(width: 5),
                            Icon(Icons.check_circle_rounded, size: 15, color: item.color),
                          ],
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B00),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    _savePrefs(List<String>.from(temp));
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.check_rounded, size: 19),
                  label: const Text('ذخیره میانبرها', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = widget.isDark;
    final items = _selected
        .map((k) => _kAllQuickShortcuts.firstWhere((s) => s.key == k, orElse: () => _kAllQuickShortcuts.first))
        .toList();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.09) : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, size: 15, color: Color(0xFFFF6B00)),
              const SizedBox(width: 5),
              Text(
                'میانبرهای سریع',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900, color: c.textPrimary),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: _openCustomizer,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B00).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.28)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.tune_rounded, size: 12, color: Color(0xFFFF6B00)),
                      SizedBox(width: 3),
                      Text('تنظیم', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFFF6B00))),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: items.map((it) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (it.tab != null) {
                          widget.onGoTab(it.tab!);
                        } else if (it.route.isNotEmpty) {
                          widget.onOpenRoute(it.route);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: it.color.withValues(alpha: 0.22)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: it.color.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(it.icon, size: 17, color: it.color),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              it.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w700, color: c.textPrimary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    ).animate(delay: 180.ms).fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0);
  }
}

class _ThemePillIcon extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _ThemePillIcon({required this.icon, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFFF6B00) : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 16,
          color: active ? Colors.white : Colors.grey,
        ),
      ),
    );
  }
}

class _AboutKaraSheet extends StatefulWidget {
  const _AboutKaraSheet();

  @override
  State<_AboutKaraSheet> createState() => _AboutKaraSheetState();
}

class _AboutKaraSheetState extends State<_AboutKaraSheet> {
  bool _loading = true;
  Map<String, dynamic> _info = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/app/about');
      if (!mounted) return;
      setState(() {
        _info = Map<String, dynamic>.from((res['about'] as Map?) ?? res);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _row(KaraColors c, IconData icon, String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: c.primary),
          const SizedBox(width: 10),
          Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textDirection: TextDirection.ltr,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final appName = '${_info['app_name'] ?? 'سوپراپ کارا'}';
    final desc = '${_info['description'] ?? 'پلتفرم جامع خدمات هوشمند، آگهی، اقامتگاه، مولتی‌مدیا و کیف‌پول.'}';
    final creator = '${_info['creator_name'] ?? 'تیم کارا'}';
    final telegram = '${_info['telegram'] ?? ''}';
    final instagram = '${_info['instagram'] ?? ''}';
    final phone = '${_info['phone'] ?? ''}';
    final website = '${_info['website'] ?? ''}';
    final version = '${_info['version'] ?? '۱.۰.۰'}';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 42, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(4))),
          const SizedBox(height: 18),
          const KaraLogo(size: 56),
          const SizedBox(height: 10),
          Text(appName, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 17, fontWeight: FontWeight.w900, color: c.textPrimary)),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text('نسخه $version', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: c.primary)),
          ),
          const SizedBox(height: 14),
          if (_loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: CircularProgressIndicator(color: c.primary, strokeWidth: 2),
            )
          else ...[
            Text(
              desc,
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, height: 1.7, color: c.textSecondary),
            ),
            const SizedBox(height: 16),
            _row(c, Icons.manage_accounts_rounded, 'مدیر پروژه', 'علیرضا اولیایی'),
            _row(c, Icons.code_rounded, 'تیم برنامه‌نویسی', 'تیم اسپید آی‌تی (SpeediT)'),
            _row(c, Icons.badge_rounded, 'سازنده', creator),
            _row(c, Icons.send_rounded, 'تلگرام', telegram),
            _row(c, Icons.camera_alt_rounded, 'اینستاگرام', instagram),
            _row(c, Icons.phone_rounded, 'شماره تماس', phone),
            _row(c, Icons.language_rounded, 'وب‌سایت', website),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('بستن', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700, color: c.primary)),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color textColor;
  final Color? iconColor;
  final VoidCallback onTap;

  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.textColor,
    this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: iconColor ?? textColor.withValues(alpha: 0.72), size: 22),
      title: Text(
        label,
        style: TextStyle(
          fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
      onTap: onTap,
    );
  }
}

class _LicenseBanner extends StatelessWidget {
  final Map<String, dynamic> license;

  const _LicenseBanner({required this.license});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              license['message']?.toString() ?? 'لایسنس ربات فعال نیست.',
              style: const TextStyle(
                fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                fontSize: 12.5,
                color: Color(0xFFEF4444),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}


// =============================================================================
// جستجوی هوشمند سراسری در کل اپلیکیشن کارا
// =============================================================================

class _KaraGlobalSearchSheet extends StatefulWidget {
  final bool vpnEnabled;
  final ValueChanged<int> onGoTab;
  final Future<void> Function(String) onOpenRoute;

  const _KaraGlobalSearchSheet({
    required this.vpnEnabled,
    required this.onGoTab,
    required this.onOpenRoute,
  });

  @override
  State<_KaraGlobalSearchSheet> createState() => _KaraGlobalSearchSheetState();
}

class _KaraGlobalSearchSheetState extends State<_KaraGlobalSearchSheet> {
  final _ctrl = TextEditingController();
  bool _loadingRemote = true;
  List<Map<String, dynamic>> _virtualProducts = [];
  List<Map<String, dynamic>> _shopProducts = [];

  @override
  void initState() {
    super.initState();
    _loadCatalogs();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _loadCatalogs() async {
    final api = context.read<AppProvider>().api;
    final vp = <Map<String, dynamic>>[];
    final sp = <Map<String, dynamic>>[];
    await Future.wait([
      (() async {
        try {
          final r = await api.get('/api/virtual/products');
          for (final e in (r['items'] as List? ?? const [])) {
            if (e is Map) vp.add(Map<String, dynamic>.from(e));
          }
        } catch (_) {}
      })(),
      (() async {
        try {
          final r = await api.get('/api/shop/products');
          for (final e in (r['items'] as List? ?? const [])) {
            if (e is Map) sp.add(Map<String, dynamic>.from(e));
          }
        } catch (_) {}
      })(),
    ]);
    if (!mounted) return;
    setState(() {
      _virtualProducts = vp;
      _shopProducts = sp;
      _loadingRemote = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final q = _ctrl.text.trim().toLowerCase();

    final modules = <({String title, String sub, IconData icon, Color color, String keywords, VoidCallback onTap})>[
      if (widget.vpnEnabled)
        (
          title: 'سرویس هوشمند پرسرعت کارا',
          sub: 'خرید پلن، مدیریت سرویس و کانفیگ‌ها',
          icon: Icons.shield_rounded,
          color: const Color(0xFF3B82F6),
          keywords: 'vpn قندشکن وی پی ان کانفیگ وایرگارد اوپن',
          onTap: () {
            Navigator.pop(context);
            widget.onGoTab(1);
          },
        ),
      (
        title: 'سرویس‌ها و سفارش‌های من',
        sub: 'مشاهده همه سرویس‌ها، خریدها و رزروها',
        icon: Icons.inventory_2_rounded,
        color: const Color(0xFF1D4ED8),
        keywords: 'سرویس سفارش خرید رزرو من',
        onTap: () {
          Navigator.pop(context);
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyServicesScreen()));
        },
      ),
      (
        title: 'محصولات مجازی',
        sub: 'هوش مصنوعی، تلگرام پریمیوم، گیمینگ، لایسنس',
        icon: Icons.view_in_ar_rounded,
        color: const Color(0xFF7C3AED),
        keywords: 'هوش مصنوعی chatgpt کلاد تلگرام پریمیوم مجازی گیمینگ گیفت کارت',
        onTap: () {
          Navigator.pop(context);
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VirtualProductsScreen()));
        },
      ),
      (
        title: 'فروشگاه کارا پی',
        sub: 'خرید آنلاین با پست پیشتاز و تیپاکس',
        icon: Icons.shopping_bag_rounded,
        color: const Color(0xFFEF4056),
        keywords: 'کارا پی فروشگاه خرید محصول موبایل لپ تاپ دیجی',
        onTap: () {
          Navigator.pop(context);
          widget.onOpenRoute('/shop');
        },
      ),
      (
        title: 'بازار آگهی‌ها',
        sub: 'خرید و فروش و ثبت آگهی رایگان',
        icon: Icons.storefront_rounded,
        color: const Color(0xFF10B981),
        keywords: 'آگهی خرید فروش دیوار',
        onTap: () {
          Navigator.pop(context);
          widget.onGoTab(3);
        },
      ),
      (
        title: 'رزرو اقامتگاه',
        sub: 'ویلا، سوئیت و اقامتگاه در سراسر ایران',
        icon: Icons.villa_rounded,
        color: const Color(0xFF8B5CF6),
        keywords: 'اقامتگاه ویلا رزرو سفر رامسر کیش شیراز شمال',
        onTap: () {
          Navigator.pop(context);
          widget.onOpenRoute('/stays');
        },
      ),
      (
        title: 'مولتی‌مدیا کارا',
        sub: 'ویدیوها، آموزش‌ها و اشتراک ویژه',
        icon: Icons.play_circle_fill_rounded,
        color: const Color(0xFFE1306C),
        keywords: 'مولتی مدیا ویدیو فیلم کلیپ آموزش',
        onTap: () {
          Navigator.pop(context);
          widget.onOpenRoute('/media');
        },
      ),
      (
        title: 'صرافی و نرخ زنده ارز',
        sub: 'دلار، یورو، طلا، نقره، تتر و رمزارزها',
        icon: Icons.currency_exchange_rounded,
        color: const Color(0xFFF59E0B),
        keywords: 'نرخ ارز دلار یورو طلا سکه نقره بیت کوین تتر صرافی',
        onTap: () {
          Navigator.pop(context);
          widget.onOpenRoute('/rates');
        },
      ),
      (
        title: 'کیف پول کارا',
        sub: 'شارژ، رسیدها، تاریخچه و کارت من',
        icon: Icons.account_balance_wallet_rounded,
        color: const Color(0xFFFF6B00),
        keywords: 'کیف پول شارژ رسید کارت تاریخچه پرداخت',
        onTap: () {
          Navigator.pop(context);
          widget.onGoTab(2);
        },
      ),
      (
        title: 'پشتیبانی و تیکت‌ها',
        sub: 'گفت‌وگو با تیم پشتیبانی کارا',
        icon: Icons.support_agent_rounded,
        color: const Color(0xFF0EA5E9),
        keywords: 'پشتیبانی تیکت پیام راهنما کمک',
        onTap: () {
          Navigator.pop(context);
          widget.onOpenRoute('/tickets');
        },
      ),
    ];

    final matchedMods = q.isEmpty
        ? modules
        : modules
            .where((m) =>
                m.title.toLowerCase().contains(q) ||
                m.sub.toLowerCase().contains(q) ||
                m.keywords.toLowerCase().contains(q))
            .toList();

    final matchedVirtual = q.isEmpty
        ? const <Map<String, dynamic>>[]
        : _virtualProducts
            .where((p) =>
                '${p['title'] ?? ''}'.toLowerCase().contains(q) ||
                '${p['subtitle'] ?? ''}'.toLowerCase().contains(q))
            .toList();

    final matchedShop = q.isEmpty
        ? const <Map<String, dynamic>>[]
        : _shopProducts
            .where((p) =>
                '${p['title'] ?? ''}'.toLowerCase().contains(q) ||
                '${p['description'] ?? ''}'.toLowerCase().contains(q))
            .toList();

    final quickTags = <(String label, IconData icon, Color color)>[
      ('هوش مصنوعی', Icons.auto_awesome_rounded, const Color(0xFF7C3AED)),
      ('دلار', Icons.currency_exchange_rounded, const Color(0xFFD97706)),
      ('اقامتگاه', Icons.villa_rounded, const Color(0xFF0D9488)),
      if (widget.vpnEnabled) ('سرویس ویژه', Icons.shield_rounded, const Color(0xFF4F46E5)),
      ('کارا پی', Icons.shopping_bag_rounded, const Color(0xFFE11D48)),
      ('مولتی‌مدیا', Icons.play_circle_rounded, const Color(0xFFDB2777)),
    ];
    final isDark = c.isDark;
    final tagSelectedAny = quickTags.any((t) => t.$1.toLowerCase() == q);
    final showSuggestions = q.isEmpty || tagSelectedAny;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: c.cardBorder)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, color: c.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'جستجو در کل اپلیکیشن کارا...',
                      hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textSecondary),
                      prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFFFF6B00), size: 22),
                      suffixIcon: _ctrl.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _ctrl.clear();
                                setState(() {});
                              },
                              icon: Icon(Icons.close_rounded, color: c.textSecondary, size: 19),
                            )
                          : null,
                      filled: true,
                      fillColor: c.surface,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.cardBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.cardBorder)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFFF6B00), width: 1.5)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('بستن', style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: !showSuggestions
                ? const SizedBox.shrink()
                : Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: isDark
                            ? [
                                c.surface,
                                c.card,
                              ]
                            : [
                                const Color(0xFFF8FAFC),
                                Colors.white,
                              ],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? c.cardBorder
                            : const Color(0xFFE2E8F0),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFFF6B00), Color(0xFFF59E0B)],
                                ),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: const Icon(
                                Icons.bolt_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              'پیشنهادهای سریع',
                              style: TextStyle(
                                fontFamily: 'Shabnam',
                                fontSize: 11.4,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.20 : 0.10),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(
                                  color: const Color(0xFFFF6B00).withValues(alpha: 0.24),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                '${faFormatInt(quickTags.length)} بخش',
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? const Color(0xFFFDBA74) : const Color(0xFFEA580C),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            for (int i = 0; i < quickTags.length; i++)
                              Builder(builder: (context) {
                                final item = quickTags[i];
                                final tg = item.$1;
                                final icon = item.$2;
                                final accent = item.$3;
                                final active = q == tg.toLowerCase();
                                return Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      if (active) {
                                        _ctrl.clear();
                                      } else {
                                        _ctrl.value = TextEditingValue(
                                          text: tg,
                                          selection: TextSelection.collapsed(offset: tg.length),
                                        );
                                      }
                                      setState(() {});
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeOutCubic,
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                                      decoration: BoxDecoration(
                                        gradient: active
                                            ? LinearGradient(
                                                begin: Alignment.topRight,
                                                end: Alignment.bottomLeft,
                                                colors: [
                                                  accent,
                                                  accent.withValues(alpha: 0.82),
                                                ],
                                              )
                                            : null,
                                        color: active
                                            ? null
                                            : (isDark
                                                ? accent.withValues(alpha: 0.14)
                                                : Colors.white),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: active
                                              ? accent
                                              : accent.withValues(alpha: isDark ? 0.34 : 0.24),
                                          width: active ? 1.2 : 0.95,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: accent.withValues(alpha: active ? 0.30 : (isDark ? 0.10 : 0.06)),
                                            blurRadius: active ? 10 : 5,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AnimatedContainer(
                                            duration: const Duration(milliseconds: 220),
                                            width: 21,
                                            height: 21,
                                            decoration: BoxDecoration(
                                              color: active
                                                  ? Colors.white.withValues(alpha: 0.24)
                                                  : accent.withValues(alpha: isDark ? 0.24 : 0.12),
                                              borderRadius: BorderRadius.circular(7),
                                            ),
                                            child: Icon(
                                              icon,
                                              size: 13,
                                              color: active ? Colors.white : accent,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            tg,
                                            style: TextStyle(
                                              fontFamily: 'Shabnam',
                                              fontSize: 10.9,
                                              fontWeight: FontWeight.w800,
                                              color: active ? Colors.white : c.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                                    .animate(delay: (35 * i).ms)
                                    .fadeIn(duration: 240.ms)
                                    .scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1), curve: Curves.easeOutBack);
                              }),
                          ],
                        ),
                      ],
                    ),
                  )
                    .animate()
                    .fadeIn(duration: 260.ms)
                    .slideY(begin: -0.04, end: 0, curve: Curves.easeOutCubic),
          ),
          const SizedBox(height: 6),
          Divider(height: 1, color: c.cardBorder),
          Flexible(
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).viewInsets.bottom + 20),
              children: [
                if (matchedVirtual.isNotEmpty) ...[
                  Text('محصولات مجازی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textSecondary)),
                  const SizedBox(height: 6),
                  ...matchedVirtual.map((p) => ListTile(
                        dense: true,
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(color: const Color(0xFF7C3AED).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.view_in_ar_rounded, color: Color(0xFF6366F1), size: 19),
                        ),
                        title: Text('${p['title']}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w800, color: c.textPrimary)),
                        subtitle: Text('${faFormatInt(int.tryParse('${p['price'] ?? 0}') ?? 0)} تومان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, color: c.success, fontWeight: FontWeight.w700)),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VirtualProductsScreen()));
                        },
                      )),
                  const SizedBox(height: 10),
                ],
                if (matchedShop.isNotEmpty) ...[
                  Text('فروشگاه کارا پی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textSecondary)),
                  const SizedBox(height: 6),
                  ...matchedShop.map((p) => ListTile(
                        dense: true,
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(color: const Color(0xFFEF4056).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.shopping_bag_rounded, color: Color(0xFFEF4056), size: 19),
                        ),
                        title: Text('${p['title']}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w800, color: c.textPrimary)),
                        subtitle: Text('${faFormatInt(int.tryParse('${p['price'] ?? 0}') ?? 0)} تومان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, color: const Color(0xFFEF4056), fontWeight: FontWeight.w700)),
                        onTap: () {
                          Navigator.pop(context);
                          widget.onOpenRoute('/shop');
                        },
                      )),
                  const SizedBox(height: 10),
                ],
                if (matchedMods.isNotEmpty) ...[
                  Text(q.isEmpty ? 'دسترسی سریع به بخش‌ها' : 'بخش‌های مرتبط', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textSecondary)),
                  const SizedBox(height: 8),
                  ...matchedMods.map((m) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(15), border: Border.all(color: c.cardBorder)),
                        child: ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(color: m.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                            child: Icon(m.icon, color: m.color, size: 21),
                          ),
                          title: Text(m.title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                          subtitle: Text(m.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary)),
                          trailing: Icon(Icons.chevron_left_rounded, color: c.textSecondary),
                          onTap: m.onTap,
                        ),
                      )),
                ],
                if (!_loadingRemote && matchedMods.isEmpty && matchedVirtual.isEmpty && matchedShop.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 34),
                    child: Column(
                      children: [
                        Icon(Icons.search_off_rounded, size: 46, color: c.textSecondary.withValues(alpha: 0.5)),
                        const SizedBox(height: 8),
                        Text('نتیجه‌ای برای «${_ctrl.text.trim()}» پیدا نشد', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
