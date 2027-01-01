import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_dest_card_box.dart';
import '../../widgets/kara_kit.dart';
import '../../widgets/kara_saved_card_picker.dart';

class VpnScreen extends StatefulWidget {
  final String? initialServiceId;
  final int initialTab;

  const VpnScreen({
    super.key,
    this.initialServiceId,
    this.initialTab = 0,
  });

  @override
  State<VpnScreen> createState() => _VpnScreenState();
}

class _VpnScreenState extends State<VpnScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _services = [];
  Set<String> _knownServiceIds = {};
  bool _servicesInitialized = false;
  Map<String, dynamic>? _subscription;
  bool _loading = true;
  bool _vpnEnabled = true;
  bool _connected = false;
  bool _connecting = false;
  int _tab = 0; // 0: خرید سرویس, 1: سرویس‌های من
  bool _autoOpenedInitial = false;
  String _selectedProtocol = 'V2Ray';
  late AnimationController _pulseCtrl;

  /// Polls the subscription so a purchase or renewal confirmed by the bot
  /// shows up in the app immediately, with no manual refresh.
  Timer? _poll;
  static const _pollInterval = Duration(seconds: 6);

  final _protocols = ['V2Ray', 'WireGuard', 'OpenVPN'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialTab != 0 || (widget.initialServiceId?.isNotEmpty ?? false)) {
      _tab = 1;
    }
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
    _loadData();
    _startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      _loadData(silent: true);
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _poll?.cancel();
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(_pollInterval, (_) {
      if (mounted && !_loading) _loadData(silent: true);
    });
  }

  Future<void> _loadData({bool silent = false}) async {
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.getVpnPlans();
      List<Map<String, dynamic>> svcs = _services;
      if (app.isLoggedIn && !app.isGuest) {
        try {
          final subRes = await app.api.get('/api/vpn/subscription');
          final raw = subRes['items'];
          if (raw is List) {
            svcs = raw
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .where((e) => '${e['status'] ?? ''}'.toLowerCase() != 'cancelled')
                .toList();
          }
        } catch (_) {}
      } else {
        svcs = [];
      }
      if (mounted) {
        final enabled = data['vpn_enabled'] != false;
        context.read<AppProvider>().setVpnEnabled(enabled);
        final newIds = svcs.map((e) => '${e['id'] ?? e['service_id'] ?? e['username'] ?? ''}').where((s) => s.isNotEmpty).toSet();
        Map<String, dynamic>? newlyAdded;
        if (_servicesInitialized && silent) {
          for (final s in svcs) {
            final sid = '${s['id'] ?? s['service_id'] ?? s['username'] ?? ''}';
            if (sid.isNotEmpty && !_knownServiceIds.contains(sid)) {
              newlyAdded = s;
              break;
            }
          }
        }
        _knownServiceIds = newIds;
        if (svcs.isNotEmpty || !silent) _servicesInitialized = true;
        setState(() {
          _vpnEnabled = enabled;
          _plans = List<Map<String, dynamic>>.from(data['plans'] ?? []);
          _subscription = data['subscription'] as Map<String, dynamic>?;
          _services = svcs;
          if (!_vpnEnabled) _tab = 1;
          _loading = false;
        });
        if (newlyAdded != null && mounted) {
          _showNewServiceCelebration(newlyAdded);
        }
        // Smart deep-open: jump straight into the exact service config sheet
        final wantId = (widget.initialServiceId ?? '').trim();
        if (!_autoOpenedInitial && wantId.isNotEmpty && svcs.isNotEmpty && mounted) {
          Map<String, dynamic>? match;
          for (final item in svcs) {
            final ids = [
              '${item['id'] ?? ''}'.trim(),
              '${item['service_id'] ?? ''}'.trim(),
              '${item['username'] ?? ''}'.trim(),
              '${item['code'] ?? ''}'.trim(),
            ];
            if (ids.contains(wantId)) {
              match = item;
              break;
            }
          }
          if (match != null) {
            _autoOpenedInitial = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _openServiceDetail(match!);
            });
          }
        }
      }
    } catch (_) {
      if (mounted && !silent) {
        setState(() {
          _plans = [];
          _subscription = null;
          _loading = false;
        });
      }
    }
  }

  /// Renews the current subscription with the wallet balance. The renewal is
  /// applied server-side in the same request, so the app's poll picks the new
  /// expiry up within a few seconds.
  Future<void> _renew() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      if (mounted) karaToastLike('برای تمدید ابتدا وارد حساب خود شوید.');
      return;
    }
    final sub = _subscription;
    final planId = int.tryParse('${sub?['plan_id'] ?? ''}') ??
        int.tryParse('${_plans.isNotEmpty ? _plans.first['id'] : ''}') ??
        0;
    if (planId == 0) {
      if (mounted) karaToastLike('پلنی برای تمدید پیدا نشد.');
      return;
    }
    try {
      final data = await app.api.renewVpnPlan(planId);
      if (!mounted) return;
      final message = '${data['message'] ?? 'سرویس شما تمدید شد.'}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
          backgroundColor: KaraColors.of(context).success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadData(silent: true);
    } catch (e) {
      if (!mounted) return;
      final message = e is KaraApiException ? e.message : 'تمدید سرویس ناموفق بود.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
          backgroundColor: KaraColors.of(context).danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showNewServiceCelebration(Map<String, dynamic> svc) {
    final c = KaraColors.of(context);
    final title = '${svc['title'] ?? svc['plan_name'] ?? 'سرویس جدید'}';
    final username = '${svc['username'] ?? ''}'.trim();
    HapticFeedback.heavyImpact();
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45), width: 1.5),
            boxShadow: [
              BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.28), blurRadius: 26, offset: const Offset(0, 8)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 36),
              ).animate().scale(begin: const Offset(0.5, 0.5), end: const Offset(1, 1), curve: Curves.easeOutBack),
              const SizedBox(height: 14),
              Text(
                'خرید تأیید و سرویس شما فعال شد!',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900, color: c.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                'پرداخت شما توسط مدیریت تأیید شد و سرویس «$title»${username.isNotEmpty ? ' ($username)' : ''} هم‌اکنون به لیست سرویس‌های شما اضافه شد.',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, height: 1.65, color: c.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() => _tab = 1);
                },
                icon: const Icon(Icons.shield_rounded, size: 18),
                label: const Text('مشاهده سرویس‌های من', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 240.ms).scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1), curve: Curves.easeOutBack),
      ),
    );
  }

  void karaToastLike(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
        backgroundColor: KaraColors.of(context).danger,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<Map<String, dynamic>> _demoPlans() => [
    {'id': '1', 'name': 'برنزی', 'traffic': '10 گیگ', 'days': 30, 'price': 50000, 'color': 0xFFCD7F32, 'protocols': ['V2Ray', 'OpenVPN']},
    {'id': '2', 'name': 'نقره‌ای', 'traffic': '30 گیگ', 'days': 30, 'price': 120000, 'color': 0xFF9CA3AF, 'protocols': ['V2Ray', 'WireGuard', 'OpenVPN']},
    {'id': '3', 'name': 'طلایی', 'traffic': 'نامحدود', 'days': 30, 'price': 220000, 'color': 0xFFFFB800, 'protocols': ['V2Ray', 'WireGuard', 'OpenVPN']},
  ];

  Map<String, dynamic> _demoSubscription() => {
    'plan_name': 'نقره‌ای',
    'traffic_used': 12.4,
    'traffic_total': 30.0,
    'days_left': 18,
    'config_v2ray': 'vmess://eyJhZGQiOiIxOTIuMTY4LjEuMSIsInBvcnQiOiI0NDMiLCJpZCI6ImRlbW8tdXVpZC0xMjM0NTY3OCIsIm5ldCI6IndzIn0=',
    'config_wireguard': '[Interface]\nPrivateKey = demo_key\nAddress = 10.0.0.1/24\n\n[Peer]\nPublicKey = demo_pub_key\nEndpoint = 192.168.1.1:51820',
    'server': 'DE-Frankfurt-01',
    'status': 'active',
  };

  Future<void> _toggleConnect() async {
    if (_connecting) return;
    setState(() => _connecting = true);
    await Future.delayed(const Duration(milliseconds: 1500));
    if (mounted) setState(() { _connected = !_connected; _connecting = false; });
  }

  void _showQrSheet(String config, String title) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _QrSheet(config: config, title: title),
    );
  }

  void _showPlanPurchase(Map<String, dynamic> plan) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _PlanPurchaseSheet(
        plan: plan,
        onPurchased: (service) {
          _loadData(silent: true);
          _openServiceDetail(service);
        },
      ),
    );
  }

  void _openServiceDetail(Map<String, dynamic> service) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _ServiceDetailSheet(
        initialService: service,
        vpnEnabled: _vpnEnabled,
        onChanged: () => _loadData(silent: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final presentProtos = <String>{
      for (final p in _plans) ...() {
        final catNorm = '${p['category'] ?? ''}'.toLowerCase().replaceAll(' ', '');
        final raw = (p['protocols'] as List?)?.map((e) => '$e'.toLowerCase().replaceAll(' ', '')).toList() ?? [];
        final out = <String>{};
        if (catNorm.contains('wireguard') || catNorm.contains('wg') || raw.any((x) => x.contains('wireguard'))) out.add('WireGuard');
        if (catNorm.contains('openvpn') || catNorm.contains('ovpn') || raw.any((x) => x.contains('openvpn'))) out.add('OpenVPN');
        if (catNorm.contains('v2ray') || catNorm.contains('xray') || catNorm.contains('vless') || catNorm.contains('vmess') || raw.any((x) => x.contains('v2ray') || x.contains('vless') || x.contains('vmess'))) out.add('V2Ray');
        if (out.isEmpty) out.add('V2Ray');
        return out;
      }(),
    };
    final dynamicProtocols = _protocols.where(presentProtos.contains).toList();
    final activeProtocol = dynamicProtocols.contains(_selectedProtocol)
        ? _selectedProtocol
        : (dynamicProtocols.isNotEmpty ? dynamicProtocols.first : _selectedProtocol);
    final selNorm = activeProtocol.toLowerCase().replaceAll(' ', '');
    final filteredPlans = _plans.where((p) {
      final catNorm = '${p['category'] ?? ''}'.toLowerCase().replaceAll(' ', '');
      if (catNorm.isNotEmpty) {
        if (selNorm == 'v2ray') return catNorm.contains('v2ray') || catNorm.contains('xray') || catNorm.contains('vless') || catNorm.contains('vmess');
        if (selNorm == 'wireguard') return catNorm.contains('wireguard') || catNorm.contains('wg');
        if (selNorm == 'openvpn') return catNorm.contains('openvpn') || catNorm.contains('ovpn');
      }
      final raw = p['protocols'];
      if (raw is! List || raw.isEmpty) return true;
      return raw.any((x) => x.toString().toLowerCase().replaceAll(' ', '') == selNorm);
    }).toList();
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: Text(_vpnEnabled ? 'قندشکن' : 'سرویس‌های خریداری‌شده من', style: TextStyle(color: c.textPrimary, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : RefreshIndicator(
              onRefresh: _loadData,
              color: c.primary,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 116),
                children: [
                  // Smart Hero Summary Header
                  Builder(builder: (_) {
                    final activeCount = _services.where((s) => '${s['status'] ?? ''}' == 'active').length;
                    final totalUsed = _services.fold<double>(0.0, (sum, s) => sum + ((s['used_gb'] as num?)?.toDouble() ?? 0.0));
                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [c.primary.withValues(alpha: 0.16), c.card],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: c.primary.withValues(alpha: 0.28)),
                        boxShadow: [
                          BoxShadow(color: c.primary.withValues(alpha: 0.1), blurRadius: 18, offset: const Offset(0, 6)),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              gradient: c.primaryGradient,
                              borderRadius: BorderRadius.circular(15),
                              boxShadow: [
                                BoxShadow(color: c.primary.withValues(alpha: 0.32), blurRadius: 12, offset: const Offset(0, 4)),
                              ],
                            ),
                            child: Icon(_vpnEnabled ? Icons.shield_rounded : Icons.inventory_2_rounded, color: Colors.white, size: 26),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _vpnEnabled ? 'سرویس‌های امن کارا' : 'سرویس‌های خریداری‌شده شما',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  activeCount > 0
                                      ? '${faFormatInt(activeCount)} سرویس فعال • مصرف کل: ${faDigits(totalUsed.toStringAsFixed(totalUsed == 0 ? 0 : 1))} GB'
                                      : (_vpnEnabled
                                          ? 'پروتکل‌های پرسرعت V2Ray، WireGuard و OpenVPN'
                                          : 'مشاهده و مدیریت سرویس‌های خریداری‌شده شما'),
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 260.ms).slideY(begin: -0.05, end: 0);
                  }),
                  if (!_vpnEnabled)
                    AnimatedBuilder(
                      animation: _pulseCtrl,
                      builder: (context, _) {
                        final pulse = _pulseCtrl.value;
                        final isDark = c.isDark;
                        final ink = c.textPrimary;
                        final subInk = c.textSecondary;
                        const amber = Color(0xFFF59E0B);
                        const deepOrange = Color(0xFFEA580C);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: isDark
                                  ? [
                                      amber.withValues(alpha: 0.16),
                                      deepOrange.withValues(alpha: 0.08),
                                      c.card,
                                    ]
                                  : [
                                      const Color(0xFFFFFBEB),
                                      const Color(0xFFFFF7ED),
                                      Colors.white,
                                    ],
                            ),
                            border: Border.all(
                              color: amber.withValues(alpha: 0.30 + pulse * 0.25),
                              width: 1.25,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: amber.withValues(alpha: (isDark ? 0.20 : 0.16) + pulse * 0.08),
                                blurRadius: 18 + pulse * 8,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(19),
                            child: Stack(
                              children: [
                                // Soft ambient glow circle
                                Positioned(
                                  top: -28,
                                  left: -24,
                                  child: Container(
                                    width: 96,
                                    height: 96,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: amber.withValues(alpha: 0.08 + pulse * 0.07),
                                    ),
                                  ),
                                ),
                                // Right RTL accent stripe
                                Positioned(
                                  top: 12,
                                  bottom: 12,
                                  right: 0,
                                  child: Container(
                                    width: 4,
                                    decoration: BoxDecoration(
                                      borderRadius: const BorderRadius.horizontal(left: Radius.circular(6)),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [amber, deepOrange],
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 14, 16, 13),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          // Pulsing status orb
                                          SizedBox(
                                            width: 48,
                                            height: 48,
                                            child: Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                Container(
                                                  width: 42 + pulse * 6,
                                                  height: 42 + pulse * 6,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: amber.withValues(alpha: 0.14 + (1 - pulse) * 0.12),
                                                  ),
                                                ),
                                                Container(
                                                  width: 38,
                                                  height: 38,
                                                  decoration: BoxDecoration(
                                                    borderRadius: BorderRadius.circular(13),
                                                    gradient: LinearGradient(
                                                      begin: Alignment.topRight,
                                                      end: Alignment.bottomLeft,
                                                      colors: [amber, deepOrange],
                                                    ),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: deepOrange.withValues(alpha: 0.35),
                                                        blurRadius: 10,
                                                        offset: const Offset(0, 3),
                                                      ),
                                                    ],
                                                  ),
                                                  child: const Icon(
                                                    Icons.pause_rounded,
                                                    color: Colors.white,
                                                    size: 22,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: amber.withValues(alpha: isDark ? 0.22 : 0.15),
                                                        borderRadius: BorderRadius.circular(20),
                                                        border: Border.all(
                                                          color: amber.withValues(alpha: 0.40),
                                                          width: 0.8,
                                                        ),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Container(
                                                            width: 6.5,
                                                            height: 6.5,
                                                            decoration: BoxDecoration(
                                                              shape: BoxShape.circle,
                                                              color: deepOrange.withValues(alpha: 0.55 + pulse * 0.45),
                                                              boxShadow: [
                                                                BoxShadow(
                                                                  color: deepOrange.withValues(alpha: pulse * 0.65),
                                                                  blurRadius: 6,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          const SizedBox(width: 5),
                                                          Text(
                                                            'توقف موقت فروش',
                                                            style: TextStyle(
                                                              fontFamily: 'Poppins',
                                                              fontFamilyFallback: const ['Shabnam'],
                                                              fontSize: 10,
                                                              fontWeight: FontWeight.w800,
                                                              color: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  'ثبت و تمدید سرویس جدید موقتاً غیرفعال است',
                                                  style: TextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontFamilyFallback: const ['Shabnam'],
                                                    fontSize: 12.6,
                                                    fontWeight: FontWeight.w900,
                                                    height: 1.45,
                                                    color: ink,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  'سرویس‌های خریداری‌شده قبلی شما همچنان فعال، قابل مشاهده و مدیریت هستند.',
                                                  style: TextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontFamilyFallback: const ['Shabnam'],
                                                    fontSize: 11.2,
                                                    height: 1.6,
                                                    color: subInk,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 11),
                                      Container(
                                        padding: const EdgeInsets.only(top: 10),
                                        decoration: BoxDecoration(
                                          border: Border(
                                            top: BorderSide(
                                              color: amber.withValues(alpha: isDark ? 0.18 : 0.22),
                                              width: 0.9,
                                            ),
                                          ),
                                        ),
                                        child: Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.18 : 0.11),
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: const Color(0xFF10B981).withValues(alpha: 0.30),
                                                  width: 0.8,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(Icons.verified_rounded, size: 13.5, color: Color(0xFF10B981)),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    'سرویس‌های قبلی فعال',
                                                    style: TextStyle(
                                                      fontFamily: 'Poppins',
                                                      fontFamilyFallback: const ['Shabnam'],
                                                      fontSize: 10.3,
                                                      fontWeight: FontWeight.w700,
                                                      color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF0EA5E9).withValues(alpha: isDark ? 0.18 : 0.10),
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: const Color(0xFF0EA5E9).withValues(alpha: 0.28),
                                                  width: 0.8,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(Icons.tune_rounded, size: 13.5, color: Color(0xFF0EA5E9)),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    'مدیریت و جزئیات در دسترس',
                                                    style: TextStyle(
                                                      fontFamily: 'Poppins',
                                                      fontFamilyFallback: const ['Shabnam'],
                                                      fontSize: 10.3,
                                                      fontWeight: FontWeight.w700,
                                                      color: isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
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
                              ],
                            ),
                          ),
                        );
                      },
                    )
                        .animate(onPlay: (ctrl) => ctrl.repeat())
                        .shimmer(
                          delay: 1400.ms,
                          duration: 1800.ms,
                          color: const Color(0xFFF59E0B).withValues(alpha: c.isDark ? 0.16 : 0.22),
                          angle: 0.45,
                        )
                        .animate()
                        .fadeIn(duration: 360.ms)
                        .slideY(begin: -0.06, end: 0, curve: Curves.easeOutCubic)
                  else
                    // Animated Sliding Pill Segmented Control
                    Container(
                      height: 50,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.cardBorder),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3)),
                        ],
                      ),
                      child: LayoutBuilder(builder: (context, box) {
                        final segW = box.maxWidth / 2;
                        return Stack(
                          children: [
                            AnimatedPositioned(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                              top: 0,
                              bottom: 0,
                              right: _tab * segW,
                              width: segW,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: c.primaryGradient,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(color: c.primary.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3)),
                                  ],
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final item in [
                                    (idx: 0, label: 'خرید سرویس', icon: Icons.shopping_bag_rounded),
                                    (idx: 1, label: 'سرویس‌های من', icon: Icons.shield_rounded),
                                  ])
                                    Expanded(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => setState(() => _tab = item.idx),
                                        child: Center(
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                item.icon,
                                                size: 16,
                                                color: _tab == item.idx ? Colors.white : c.textSecondary,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                item.label,
                                                style: TextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontFamilyFallback: const ['Shabnam'],
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: _tab == item.idx ? Colors.white : c.textSecondary,
                                                ),
                                              ),
                                              if (item.idx == 1 && _services.isNotEmpty) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                  decoration: BoxDecoration(
                                                    color: _tab == 1 ? Colors.white.withValues(alpha: 0.25) : c.primary.withValues(alpha: 0.14),
                                                    borderRadius: BorderRadius.circular(99),
                                                  ),
                                                  child: Text(
                                                    faFormatInt(_services.length),
                                                    style: TextStyle(
                                                      fontFamily: 'Poppins',
                                                      fontFamilyFallback: const ['Shabnam'],
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w800,
                                                      color: _tab == 1 ? Colors.white : c.primary,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  const SizedBox(height: 16),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(_tab == 1 ? -0.04 : 0.04, 0.02),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: (_tab == 1 || !_vpnEnabled)
                        ? Column(
                            key: const ValueKey('vpn_tab_services'),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_services.isEmpty)
                                Container(
                                  padding: const EdgeInsets.all(28),
                                  decoration: BoxDecoration(
                                    color: c.card,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: c.cardBorder),
                                  ),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 60,
                                        height: 60,
                                        decoration: BoxDecoration(
                                          color: c.primary.withValues(alpha: 0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(Icons.shield_outlined, size: 30, color: c.primary),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'هنوز سرویسی خریداری نکرده‌اید',
                                        style: TextStyle(color: c.textPrimary, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'از تب «خرید سرویس» پلن دلخواه خود را با تحویل آنی انتخاب کنید.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: c.textSecondary, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                ..._services.asMap().entries.map((entry) {
                                  final idx = entry.key;
                                  final s = entry.value;
                                  final st = '${s['status'] ?? ''}'.toLowerCase();
                                  final rawLinks = (s['links'] as List?) ?? const [];
                                  final rawFiles = (s['files'] as List?) ?? const [];
                                  final hasCfg = rawLinks.isNotEmpty || rawFiles.isNotEmpty || '${s['sub_url'] ?? ''}'.trim().isNotEmpty;
                                  final active = st == 'active';
                                  final isPrep = active && !hasCfg;
                                  final pending = st == 'pending';
                                  final disabled = st == 'disabled';
                                  final stColor = isPrep
                                      ? c.warning
                                      : (active
                                          ? c.success
                                          : (pending ? c.warning : (disabled ? const Color(0xFF8B5CF6) : c.danger)));
                                  final stLabel = isPrep
                                      ? 'در حال آماده‌سازی'
                                      : (active
                                          ? 'فعال'
                                          : (pending ? 'در انتظار تحویل' : (disabled ? 'غیرفعال' : 'لغوشده')));
                                  final rawTitle = stripEmojis('${s['title'] ?? 'سرویس قندشکن'}').trim();
                                  final planName = rawTitle.contains('·')
                                      ? rawTitle.split('·').last.trim()
                                      : (rawTitle.contains('•') ? rawTitle.split('•').last.trim() : rawTitle);
                                  final uname = '${s['username'] ?? ''}'.trim();
                                  final used = (s['used_gb'] as num?)?.toDouble() ?? 0.0;
                                  final total = (s['data_limit_gb'] as num?)?.toDouble() ?? 0.0;
                                  final ratio = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;
                                  final daysLeft = int.tryParse('${s['remaining_days'] ?? s['days_left'] ?? 0}') ?? 0;
                                  final expiresJalali = '${s['expires_jalali'] ?? ''}'.trim();
                                  final protos = (s['protocols'] as List?)?.map((e) => '$e'.toLowerCase()).where((e) => e.isNotEmpty).toList() ?? const <String>[];
                                  final barColor = ratio > 0.85 ? c.danger : (ratio > 0.65 ? c.warning : stColor);

                                  return GestureDetector(
                                    onTap: () => _openServiceDetail(s),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: c.card,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: active ? stColor.withValues(alpha: 0.35) : c.cardBorder, width: 1.2),
                                        boxShadow: [
                                          BoxShadow(color: stColor.withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 4)),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          // Top row: icon + real plan title + status badge
                                          Row(
                                            children: [
                                              Container(
                                                width: 44,
                                                height: 44,
                                                decoration: BoxDecoration(
                                                  color: stColor.withValues(alpha: 0.14),
                                                  borderRadius: BorderRadius.circular(13),
                                                  border: Border.all(color: stColor.withValues(alpha: 0.3)),
                                                ),
                                                child: Icon(Icons.shield_rounded, color: stColor, size: 22),
                                              ),
                                              const SizedBox(width: 11),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      planName.isEmpty ? 'سرویس قندشکن' : faDigits(planName),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                                                    ),
                                                    if (uname.isNotEmpty) ...[
                                                      const SizedBox(height: 2),
                                                      Directionality(
                                                        textDirection: TextDirection.ltr,
                                                        child: Text(
                                                          uname,
                                                          style: TextStyle(fontFamily: 'Poppins', fontSize: 11, fontWeight: FontWeight.w600, color: c.primary),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: stColor.withValues(alpha: 0.14),
                                                  borderRadius: BorderRadius.circular(99),
                                                  border: Border.all(color: stColor.withValues(alpha: 0.35)),
                                                ),
                                                child: Text(
                                                  stLabel,
                                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, fontWeight: FontWeight.w800, color: stColor),
                                                ),
                                              ),
                                            ],
                                          ),
                                          // Protocol badges
                                          if (protos.isNotEmpty) ...[
                                            const SizedBox(height: 10),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              children: protos.map((pr) {
                                                final pColor = pr == 'openvpn'
                                                    ? const Color(0xFF10B981)
                                                    : (pr == 'wireguard' ? const Color(0xFF0EA5E9) : c.primary);
                                                final pIcon = pr == 'openvpn'
                                                    ? Icons.lock_rounded
                                                    : (pr == 'wireguard' ? Icons.vpn_key_rounded : Icons.shield_rounded);
                                                final pLabel = pr == 'openvpn' ? 'OpenVPN' : (pr == 'wireguard' ? 'WireGuard' : 'V2Ray');
                                                return Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                                  decoration: BoxDecoration(
                                                    color: pColor.withValues(alpha: 0.12),
                                                    borderRadius: BorderRadius.circular(8),
                                                    border: Border.all(color: pColor.withValues(alpha: 0.32)),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(pIcon, size: 12.5, color: pColor),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        pLabel,
                                                        textDirection: TextDirection.ltr,
                                                        style: TextStyle(fontFamily: 'Poppins', fontSize: 10, fontWeight: FontWeight.w800, color: pColor),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              }).toList(),
                                            ),
                                          ],
                                          const SizedBox(height: 11),
                                          // Mini usage progress bar
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(99),
                                            child: LinearProgressIndicator(
                                              value: total > 0 ? ratio : 0.0,
                                              minHeight: 6,
                                              backgroundColor: c.surface,
                                              valueColor: AlwaysStoppedAnimation<Color>(barColor),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          // Stats row
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  'مصرف: ${faDigits(used.toStringAsFixed(used == 0 ? 0 : 1))} از ${total > 0 ? faDigits(total.toStringAsFixed(0)) : 'نامحدود'} GB',
                                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w600, color: c.textSecondary),
                                                ),
                                              ),
                                              Text(
                                                '${faFormatInt(daysLeft)} روز مانده',
                                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: daysLeft <= 3 ? c.danger : c.textPrimary),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 9),
                                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              if (expiresJalali.isNotEmpty)
                                                Text(
                                                  'انقضا: ${faDigits(expiresJalali)}',
                                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                                                ),
                                              const Spacer(),
                                              Text(
                                                'جزئیات و کانفیگ',
                                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.primary),
                                              ),
                                              const SizedBox(width: 2),
                                              Icon(Icons.chevron_left_rounded, size: 17, color: c.primary),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ).animate().fadeIn(delay: (idx.clamp(0, 6) * 45).ms, duration: 240.ms).slideY(begin: 0.05, end: 0);
                                }),
                            ],
                          )
                        : Column(
                            key: const ValueKey('vpn_tab_buy'),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (dynamicProtocols.isNotEmpty)
                                _ProtocolSelector(
                                  c: c,
                                  protocols: dynamicProtocols,
                                  selected: activeProtocol,
                                  onSelect: (p) => setState(() => _selectedProtocol = p),
                                ),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('پلن‌های قندشکن', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                                  Text('انتخاب پلن مناسب', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (filteredPlans.isEmpty)
                                Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: c.card,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: c.cardBorder),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(Icons.shield_outlined, size: 42, color: c.textSecondary),
                                      const SizedBox(height: 10),
                                      Text(
                                        'در حال حاضر پلنی برای $_selectedProtocol ثبت نشده است.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: c.textSecondary, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                ...filteredPlans.asMap().entries.map((e) => _PlanCard(
                                  c: c,
                                  plan: e.value,
                                  index: e.key,
                                  onBuy: () => _showPlanPurchase(e.value),
                                ).animate().fadeIn(delay: (e.key * 60).ms).slideY(begin: 0.08, end: 0)),
                            ],
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _ConnectCard extends StatelessWidget {
  final KaraColors c;
  final bool connected;
  final bool connecting;
  final String protocol;
  final Map<String, dynamic>? subscription;
  final AnimationController pulseCtrl;
  final VoidCallback onToggle;

  const _ConnectCard({
    required this.c,
    required this.connected,
    required this.connecting,
    required this.protocol,
    required this.subscription,
    required this.pulseCtrl,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF10B981);
    final borderColor = connected ? green.withValues(alpha: 0.5) : c.cardBorder;
    final statusColor = connected ? green : connecting ? c.primary : c.textSecondary;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor),
        boxShadow: connected
            ? [BoxShadow(color: green.withValues(alpha: 0.2), blurRadius: 24, spreadRadius: 2)]
            : c.shadow,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  boxShadow: connected ? [BoxShadow(color: green.withValues(alpha: 0.5), blurRadius: 8)] : [],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                connecting ? 'در حال اتصال...' : connected ? 'متصل' : 'قطع',
                style: TextStyle(color: statusColor, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
              ),
            ],
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: onToggle,
            child: AnimatedBuilder(
              animation: pulseCtrl,
              builder: (_, child) {
                final scale = connected ? (1.0 + pulseCtrl.value * 0.04) : 1.0;
                return Transform.scale(scale: scale, child: child);
              },
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: connected ? green.withValues(alpha: 0.15) : c.surface,
                  border: Border.all(color: connected ? green : connecting ? c.primary : c.cardBorder, width: 2.5),
                  boxShadow: connected
                      ? [BoxShadow(color: green.withValues(alpha: 0.3), blurRadius: 20)]
                      : [],
                ),
                child: connecting
                    ? Center(child: SizedBox(width: 32, height: 32, child: CircularProgressIndicator(color: c.primary, strokeWidth: 3)))
                    : Icon(
                        Icons.power_settings_new_rounded,
                        size: 40,
                        color: connected ? green : c.textSecondary,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (subscription != null)
            Text(
              subscription!['server'] as String? ?? '',
              style: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            ),
          if (subscription != null) ...[
            const SizedBox(height: 4),
            Text(protocol, style: TextStyle(color: c.primary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
          ],
        ],
      ),
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  final KaraColors c;
  final Map<String, dynamic> subscription;
  final Function(String, String) onQr;
  final String selectedProtocol;

  const _SubscriptionCard({
    required this.c,
    required this.subscription,
    required this.onQr,
    required this.selectedProtocol,
    this.onRenew,
  });

  final VoidCallback? onRenew;

  @override
  Widget build(BuildContext context) {
    final used = (subscription['traffic_used'] as num?)?.toDouble() ?? 0.0;
    final total = (subscription['traffic_total'] as num?)?.toDouble() ?? 1.0;
    final percent = (used / total).clamp(0.0, 1.0);
    final daysLeft = subscription['days_left'] as int? ?? 0;
    final isExpiringSoon = daysLeft <= 5;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [c.primary.withValues(alpha: 0.15), c.card],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.shield_rounded, color: c.primary, size: 18),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('اشتراک ${subscription['plan_name']}', style: TextStyle(color: c.textPrimary, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                      if ('${subscription['username'] ?? subscription['code'] ?? ''}'.isNotEmpty)
                        Text(
                          'کد پیگیری: ${subscription['username'] ?? subscription['code']}',
                          style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: ('${subscription['status'] ?? ''}' == 'pending'
                          ? const Color(0xFFF59E0B)
                          : (isExpiringSoon ? const Color(0xFFEF4444) : const Color(0xFF10B981)))
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${subscription['status'] ?? ''}' == 'pending'
                      ? 'در انتظار تحویل'
                      : '${faFormatInt(daysLeft)} روز مانده',
                  style: TextStyle(
                    color: '${subscription['status'] ?? ''}' == 'pending'
                        ? const Color(0xFFF59E0B)
                        : (isExpiringSoon ? const Color(0xFFEF4444) : const Color(0xFF10B981)),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('ترافیک', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              Text('${used.toStringAsFixed(1)} / ${total.toStringAsFixed(0)} گیگ', style: TextStyle(color: c.textPrimary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 8,
              backgroundColor: c.cardBorder,
              valueColor: AlwaysStoppedAnimation(percent > 0.8 ? const Color(0xFFEF4444) : c.primary),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ActionBtn(
                  c: c,
                  icon: Icons.qr_code_rounded,
                  label: 'کد QR',
                  onTap: () {
                    final config = selectedProtocol == 'WireGuard'
                        ? subscription['config_wireguard'] as String? ?? ''
                        : subscription['config_v2ray'] as String? ?? '';
                    onQr(config, 'کانفیگ $selectedProtocol');
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionBtn(
                  c: c,
                  icon: Icons.copy_rounded,
                  label: 'کپی کانفیگ',
                  onTap: () {
                    final config = selectedProtocol == 'WireGuard'
                        ? subscription['config_wireguard'] as String? ?? ''
                        : subscription['config_v2ray'] as String? ?? '';
                    Clipboard.setData(ClipboardData(text: config));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('کانفیگ کپی شد', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])), backgroundColor: c.primary, behavior: SnackBarBehavior.floating),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionBtn(
                  c: c,
                  icon: Icons.refresh_rounded,
                  label: 'تمدید',
                  primary: true,
                  onTap: onRenew ?? () {},
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final KaraColors c;
  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;

  const _ActionBtn({required this.c, required this.icon, required this.label, this.primary = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: primary ? c.primary : c.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: primary ? c.primary : c.cardBorder),
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: primary ? Colors.white : c.primary),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: primary ? Colors.white : c.textPrimary, fontSize: 10, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

class _ProtocolSelector extends StatelessWidget {
  final KaraColors c;
  final List<String> protocols;
  final String selected;
  final ValueChanged<String> onSelect;

  const _ProtocolSelector({required this.c, required this.protocols, required this.selected, required this.onSelect});

  ({IconData icon, Color color}) _meta(String p) {
    final norm = p.toLowerCase();
    if (norm.contains('wireguard')) return (icon: Icons.vpn_key_rounded, color: const Color(0xFF0EA5E9));
    if (norm.contains('openvpn')) return (icon: Icons.lock_rounded, color: const Color(0xFF10B981));
    return (icon: Icons.shield_rounded, color: c.primary);
  }

  @override
  Widget build(BuildContext context) {
    if (protocols.isEmpty) return const SizedBox.shrink();
    final idx = protocols.indexOf(selected).clamp(0, protocols.length - 1);
    final activeMeta = _meta(protocols[idx]);
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: c.cardBorder),
        boxShadow: c.shadow,
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final segW = box.maxWidth / protocols.length;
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
                    color: activeMeta.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: activeMeta.color.withValues(alpha: 0.4)),
                  ),
                ),
              ),
              Row(
                children: protocols.map((p) {
                  final sel = p == protocols[idx];
                  final m = _meta(p);
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(p),
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(m.icon, size: 15, color: sel ? m.color : c.textSecondary),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                p,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: sel ? m.color : c.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  fontFamily: 'Poppins',
                                  fontFamilyFallback: const ['Shabnam'],
                                ),
                              ),
                            ),
                          ],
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

class _PlanCard extends StatelessWidget {
  final KaraColors c;
  final Map<String, dynamic> plan;
  final int index;
  final VoidCallback onBuy;

  const _PlanCard({required this.c, required this.plan, required this.index, required this.onBuy});

  @override
  Widget build(BuildContext context) {
    final color = Color(plan['color'] as int? ?? 0xFFFF6B00);
    final isTop = index == 0 || plan['featured'] == true;
    final cleanName = faDigits(stripEmojis('${plan['name'] ?? ''}'));
    final trafficText = faDigits(stripEmojis('${plan['traffic'] ?? ''}'));
    final daysText = faDigits('${plan['days'] ?? 30}');
    final priceText = faFormatInt((plan['price'] as num?) ?? 0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onBuy,
      child: Container(
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          gradient: isTop
              ? LinearGradient(
                  colors: [
                    color.withValues(alpha: c.isDark ? 0.14 : 0.08),
                    c.card,
                  ],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                )
              : null,
          color: isTop ? null : c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isTop ? color.withValues(alpha: 0.7) : c.cardBorder, width: isTop ? 1.4 : 1),
          boxShadow: isTop
              ? [BoxShadow(color: color.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6))]
              : c.shadow,
        ),
        child: Column(
          children: [
            Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [color, color.withValues(alpha: 0.72)],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.28),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 28),
                    ),
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          shape: BoxShape.circle,
                          border: Border.all(color: c.card, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              cleanName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: c.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                          ),
                          if (isTop) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10)),
                              child: Text('محبوب', style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.data_usage_rounded, size: 13, color: c.textSecondary),
                          const SizedBox(width: 4),
                          Text(trafficText, style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                          const SizedBox(width: 8),
                          Icon(Icons.schedule_rounded, size: 13, color: c.textSecondary),
                          const SizedBox(width: 4),
                          Text('$daysText روزه', style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      priceText,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text('تومان', style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: onBuy,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  gradient: isTop ? c.primaryGradient : null,
                  color: isTop ? null : c.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: isTop ? null : Border.all(color: c.primary.withValues(alpha: 0.5)),
                ),
                child: Center(
                  child: Text('خرید پلن', style: TextStyle(color: isTop ? Colors.white : c.primary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatPrice(int price) {
    final s = price.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      buf.write(s[i]);
      final remaining = s.length - 1 - i;
      if (remaining > 0 && remaining % 3 == 0) buf.write(',');
    }
    return buf.toString();
  }
}

class _QrSheet extends StatelessWidget {
  final String config;
  final String title;

  const _QrSheet({required this.config, required this.title});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: QrImageView(
              data: config,
              size: 220,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF0F141C)),
              dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF0F141C)),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            () {
              final lc = config.trim().toLowerCase();
              if (lc.contains('[interface]') || lc.startsWith('wireguard://') || lc.startsWith('wg://')) {
                return 'کد را با اپلیکیشن WireGuard اسکن کنید';
              }
              if (lc.contains('dev tun') || lc.contains('openvpn') || lc.startsWith('client\n')) {
                return 'کانفیگ را در اپلیکیشن OpenVPN Connect وارد کنید';
              }
              if (lc.startsWith('vless://') || lc.startsWith('vmess://') || lc.startsWith('trojan://') || lc.startsWith('ss://') || lc.startsWith('ssr://')) {
                return 'کد را با اپلیکیشن V2RayNG، v2rayN یا Happ اسکن کنید';
              }
              if (lc.startsWith('http://') || lc.startsWith('https://')) {
                return 'این لینک اشتراک (Sub) را در اپلیکیشن سازگار اضافه کنید';
              }
              return 'کد را در اپلیکیشن سازگار با پروتکل سرویس اسکن کنید';
            }(),
            textAlign: TextAlign.center,
            style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: config));
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('کانفیگ کپی شد', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])), backgroundColor: c.primary, behavior: SnackBarBehavior.floating),
              );
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(gradient: c.primaryGradient, borderRadius: BorderRadius.circular(14)),
              child: Center(child: Text('کپی کانفیگ', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']))),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanPurchaseSheet extends StatefulWidget {
  final Map<String, dynamic> plan;
  final ValueChanged<Map<String, dynamic>>? onPurchased;

  const _PlanPurchaseSheet({required this.plan, this.onPurchased});

  @override
  State<_PlanPurchaseSheet> createState() => _PlanPurchaseSheetState();
}

class _PlanPurchaseSheetState extends State<_PlanPurchaseSheet> {
  String _method = 'wallet';
  bool _useWallet = true;
  bool _paying = false;
  bool _loadingMethods = true;
  int _walletBalance = 0;
  List<Map<String, dynamic>> _methods = [];
  List<Map<String, dynamic>> _cards = [];
  List<int>? _receiptBytes;
  String _receiptName = 'receipt.jpg';
  String? _error;
  final _usernameCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _payerCardCtrl = TextEditingController();

  void _randomUsername() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final ms = DateTime.now().microsecondsSinceEpoch;
    final buf = StringBuffer('kara_');
    var v = ms;
    for (int i = 0; i < 6; i++) {
      buf.write(chars[v % chars.length]);
      v = (v * 1103515245 + 12345) & 0x7fffffff;
    }
    setState(() => _usernameCtrl.text = buf.toString());
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _noteCtrl.dispose();
    _payerCardCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadMethods();
  }

  Future<void> _loadMethods() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/wallet');
      final raw = (res['methods'] as List?)?.map((e) => '$e'.toLowerCase()).toList() ?? [];
      final cards = ((res['cards'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (cards.isNotEmpty && !raw.contains('card') && !raw.contains('card_to_card')) {
        raw.add('card');
      }
      final bal = int.tryParse('${res['balance'] ?? 0}') ?? 0;
      const meta = <String, Map<String, dynamic>>{
        'zarinpal': {'name': 'زرین‌پال', 'icon': Icons.account_balance_rounded, 'color': Color(0xFFD97706)},
        'cubepay': {'name': 'کیوبی‌پی', 'icon': Icons.credit_card_rounded, 'color': Color(0xFF06B6D4)},
        'card': {'name': 'کارت به کارت', 'icon': Icons.payments_rounded, 'color': Color(0xFF10B981)},
        'card_to_card': {'name': 'کارت به کارت', 'icon': Icons.payments_rounded, 'color': Color(0xFF10B981)},
        'nowpayments': {'name': 'ارز دیجیتال خودکار', 'icon': Icons.currency_bitcoin_rounded, 'color': Color(0xFFF59E0B)},
        'crypto': {'name': 'ارز دیجیتال خودکار', 'icon': Icons.currency_bitcoin_rounded, 'color': Color(0xFFF59E0B)},
        'cafebazaar': {'name': 'کافه بازار', 'icon': Icons.storefront_rounded, 'color': Color(0xFF16A34A)},
        'myket': {'name': 'مایکت', 'icon': Icons.shopping_bag_rounded, 'color': Color(0xFF2563EB)},
      };
      final list = <Map<String, dynamic>>[];
      final seen = <String>{};
      for (final m in raw) {
        final key = m == 'crypto'
            ? 'nowpayments'
            : (m == 'card_to_card' ? 'card' : m);
        if (seen.contains(key) || !meta.containsKey(m)) continue;
        seen.add(key);
        list.add({'id': key, ...meta[m]!});
      }
      if (!mounted) return;
      final price = int.tryParse('${widget.plan['price'] ?? 0}') ?? 0;
      setState(() {
        _walletBalance = bal;
        _useWallet = bal > 0;
        _methods = list;
        _cards = cards;
        if (bal >= price && price > 0) {
          _method = 'wallet';
        } else if (list.isNotEmpty) {
          _method = '${list.first['id']}';
        } else {
          _method = 'wallet';
        }
        _loadingMethods = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMethods = false);
    }
  }

  String _formatCardNumber(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write('-');
      buf.write(digits[i]);
    }
    return buf.toString();
  }

  Future<void> _pickReceipt() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82);
      if (x == null || !mounted) return;
      final bytes = await x.readAsBytes();
      final name = x.name.contains('.') ? x.name : 'receipt.jpg';
      setState(() {
        _receiptBytes = bytes;
        _receiptName = name;
        _error = null;
      });
      HapticFeedback.lightImpact();
    } catch (_) {
      if (mounted) setState(() => _error = 'انتخاب تصویر رسید ناموفق بود.');
    }
  }

  /// Buys the plan with wallet balance OR submits inline card-to-card receipt without leaving the sheet.
  Future<void> _pay() async {
    if (_paying) return;
    final price = int.tryParse('${widget.plan['price'] ?? 0}') ?? 0;
    final walletDeduction = _useWallet ? (_walletBalance > price ? price : _walletBalance) : 0;
    final remaining = (price - walletDeduction).clamp(0, price);

    if (remaining > 0) {
      if (_method == 'card') {
        if (_receiptBytes == null) {
          setState(() => _error = 'لطفاً ابتدا تصویر فیش واریزی کارت به کارت را انتخاب کنید.');
          return;
        }
        setState(() { _paying = true; _error = null; });
        try {
          final app = context.read<AppProvider>();
          final customUser = _usernameCtrl.text.trim();
          final payerCard = _payerCardCtrl.text
              .replaceAllMapped(RegExp(r'[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}')
              .replaceAll(RegExp(r'[^0-9]'), '');
          final note = 'خرید پلن ${widget.plan['name']}'
              '${customUser.isNotEmpty ? ' | نام‌کاربری: $customUser' : ''}'
              '${_noteCtrl.text.trim().isNotEmpty ? ' | پیگیری: ${_noteCtrl.text.trim()}' : ''}';
          final planId = int.tryParse('${widget.plan['id']}') ?? 0;
          final receiptRes = await app.api.submitCardReceipt(
            amount: remaining,
            receiptBytes: _receiptBytes,
            receiptFilename: _receiptName,
            note: note,
            cardNumber: payerCard,
            planId: planId > 0 ? planId : null,
            vpnUsername: customUser.isNotEmpty ? customUser : null,
          );
          final trackingCode = '${receiptRes['code'] ?? receiptRes['invoice_code'] ?? ''}'.trim();
          if (!mounted) return;
          final c = KaraColors.of(context);
          Navigator.of(context).pop();
          await showDialog<void>(
            context: context,
            builder: (ctx) => Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4), width: 1.4),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check_rounded, color: Colors.white, size: 36),
                    ).animate().scale(begin: const Offset(0.5, 0.5), end: const Offset(1, 1), curve: Curves.easeOutBack),
                    const SizedBox(height: 14),
                    Text('سفارش شما ثبت و رسید ارسال شد', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Shabnam', fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                    const SizedBox(height: 6),
                    Text(
                      'رسید پرداخت مبلغ ${faFormatInt(remaining)} تومان برای مدیریت ارسال گردید. بلافاصله پس از تأیید ادمین، سرویس شما به لیست «سرویس‌های من» اضافه شده و اعلان آن برای شما ارسال خواهد شد.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, height: 1.65, color: c.textSecondary),
                    ),
                    if (trackingCode.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          'کد پیگیری رسید: $trackingCode',
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, fontWeight: FontWeight.w900, color: Color(0xFF0284C7)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10B981), minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                      child: const Text('متوجه شدم', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              ),
            ),
          );
          return;
        } catch (e) {
          if (!mounted) return;
          setState(() {
            _paying = false;
            _error = e is KaraApiException ? e.message : 'ارسال رسید با خطا مواجه شد.';
          });
          return;
        }
      }
      Navigator.of(context).pop();
      context.read<AppProvider>().goTab(2);
      return;
    }
    setState(() { _paying = true; _error = null; });
    final app = context.read<AppProvider>();
    final planId = int.tryParse('${widget.plan['id']}') ?? 0;
    try {
      final customUser = _usernameCtrl.text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_\-]'), '');
      final data = await app.api.buyVpnPlan(planId, username: customUser.isEmpty ? null : customUser);
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onPurchased?.call(Map<String, dynamic>.from(data));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _paying = false;
        _error = e is KaraApiException ? e.message : 'خرید سرویس ناموفق بود.';
      });
    }
  }

  void _showResult({
    required String title,
    required String message,
    required List<String> links,
    required String subUrl,
  }) {
    final c = KaraColors.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.check_circle_rounded, size: 52, color: c.success)
                .animate()
                .scaleXY(begin: 0.5, end: 1, duration: 480.ms, curve: Curves.elasticOut),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textSecondary, fontSize: 13, height: 1.7, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            ),
            const SizedBox(height: 16),
            if (subUrl.isNotEmpty)
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: subUrl));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('لینک اشتراک کپی شد', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                      backgroundColor: c.primary,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    subUrl,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.primary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                ),
              ),
            if (links.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...links.map((l) => GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: l));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('کانفیگ کپی شد', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                          backgroundColor: c.primary,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.vpn_key_rounded, size: 17, color: c.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l.length > 60 ? '${l.substring(0, 60)}…' : l,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                          ),
                          Icon(Icons.copy_rounded, size: 15, color: c.textSecondary),
                        ],
                      ),
                    ),
                  )),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final plan = widget.plan;
    final color = Color(plan['color'] as int? ?? 0xFFF97316);
    final price = int.tryParse('${plan['price'] ?? 0}') ?? 0;
    final priceText = faFormatInt(price);
    final walletDeduction = _useWallet ? (_walletBalance > price ? price : _walletBalance) : 0;
    final remaining = (price - walletDeduction).clamp(0, price);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: c.cardBorder),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 28, offset: const Offset(0, 10))],
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          // Drag handle
          Center(
            child: Container(
              width: 44,
              height: 4.5,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)),
            ),
          ),
          // Luxury Dark Header Card with Plan Details
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withValues(alpha: 0.4), width: 1.2),
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.2), blurRadius: 16, offset: const Offset(0, 6))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.72)]),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(Icons.shield_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${plan['name'] ?? ''}'.trim().startsWith('پلن')
                                ? 'خرید ${plan['name']}'
                                : 'خرید پلن ${plan['name']}',
                            style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900, fontFamily: 'Shabnam'),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'تحویل خودکار و رمزنگاری پرسرعت کارا',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 10.5, fontFamily: 'Shabnam'),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), shape: BoxShape.circle),
                        child: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.data_usage_rounded, size: 13, color: color),
                                const SizedBox(width: 4),
                                Text(faDigits('${plan['traffic'] ?? 'نامحدود'}'), style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700, fontFamily: 'Shabnam')),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.schedule_rounded, size: 13, color: Color(0xFF38BDF8)),
                                const SizedBox(width: 4),
                                Text('${faFormatInt(num.tryParse('${plan['days'] ?? 0}') ?? 0)} روزه', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700, fontFamily: 'Shabnam')),
                              ],
                            ),
                          ),
                          if ('${plan['protocol'] ?? ''}'.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                              child: Text('${plan['protocol']}'.toUpperCase(), style: const TextStyle(color: Color(0xFFFACC15), fontSize: 10, fontWeight: FontWeight.w900, fontFamily: 'Poppins')),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('$priceText', style: const TextStyle(color: Color(0xFFFACC15), fontSize: 17, fontWeight: FontWeight.w900, fontFamily: 'Shabnam')),
                        const Text('تومان', style: TextStyle(color: Colors.white70, fontSize: 10, fontFamily: 'Shabnam')),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ).animate().fadeIn(duration: 220.ms).slideY(begin: 0.06, end: 0),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              children: [
                Icon(Icons.person_outline_rounded, size: 19, color: c.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _usernameCtrl,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.w600, fontFamily: 'Poppins'),
                    decoration: InputDecoration(
                      hintText: 'نام کاربری (اختیاری)',
                      hintStyle: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                      isDense: true,
                    ),
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: c.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: _randomUsername,
                  icon: const Icon(Icons.shuffle_rounded, size: 15),
                  label: const Text('رندوم', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
          if (_walletBalance > 0) ...[
            const SizedBox(height: 14),
            Builder(builder: (context) {
              final isFull = remaining == 0;
              final afterBal = (_walletBalance - walletDeduction).clamp(0, _walletBalance);
              final coverRatio = price > 0 ? (walletDeduction / price).clamp(0.0, 1.0) : 1.0;
              final accent = isFull ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
              return GestureDetector(
                onTap: () => setState(() => _useWallet = !_useWallet),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: _useWallet
                        ? LinearGradient(
                            colors: isFull
                                ? const [Color(0xFF064E3B), Color(0xFF0F172A)]
                                : const [Color(0xFF451A03), Color(0xFF0F172A)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          )
                        : const LinearGradient(
                            colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _useWallet ? accent.withValues(alpha: 0.65) : Colors.white.withValues(alpha: 0.12),
                      width: _useWallet ? 1.5 : 1,
                    ),
                    boxShadow: _useWallet
                        ? [BoxShadow(color: accent.withValues(alpha: 0.22), blurRadius: 16, offset: const Offset(0, 6))]
                        : const [],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header row
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: _useWallet
                                    ? [accent, accent.withValues(alpha: 0.65)]
                                    : const [Color(0xFF334155), Color(0xFF1E293B)],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(13),
                              boxShadow: _useWallet
                                  ? [BoxShadow(color: accent.withValues(alpha: 0.4), blurRadius: 10)]
                                  : const [],
                            ),
                            child: const Icon(Icons.account_balance_wallet_rounded, size: 22, color: Colors.white),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Flexible(
                                      child: Text(
                                        'کسر از کیف پول کارا',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w900,
                                          fontFamily: 'Shabnam',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 220),
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: _useWallet
                                            ? accent.withValues(alpha: 0.22)
                                            : Colors.white.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(99),
                                        border: Border.all(
                                          color: _useWallet
                                              ? accent.withValues(alpha: 0.5)
                                              : Colors.white.withValues(alpha: 0.18),
                                        ),
                                      ),
                                      child: Text(
                                        !_useWallet
                                            ? 'غیرفعال'
                                            : (isFull ? 'کامل ✓' : 'ترکیبی'),
                                        style: TextStyle(
                                          color: _useWallet ? (isFull ? const Color(0xFF6EE7B7) : const Color(0xFFFCD34D)) : Colors.white60,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                          fontFamily: 'Shabnam',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'موجودی قابل استفاده: ${faFormatInt(_walletBalance)} تومان',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.72),
                                    fontSize: 10.5,
                                    fontFamily: 'Shabnam',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Custom pill switch
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: 46,
                            height: 26,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: _useWallet ? accent : Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: AnimatedAlign(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutBack,
                              alignment: _useWallet ? Alignment.centerLeft : Alignment.centerRight,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 1))],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Structured breakdown box (animated expand)
                      AnimatedCrossFade(
                        duration: const Duration(milliseconds: 240),
                        crossFadeState: _useWallet ? CrossFadeState.showFirst : CrossFadeState.showSecond,
                        firstChild: Column(
                          children: [
                            const SizedBox(height: 12),
                            // Coverage progress bar
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: SizedBox(
                                height: 6,
                                child: Stack(
                                  children: [
                                    Container(color: Colors.white.withValues(alpha: 0.1)),
                                    FractionallySizedBox(
                                      widthFactor: coverRatio,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: isFull
                                                ? const [Color(0xFF34D399), Color(0xFF10B981)]
                                                : const [Color(0xFFFBBF24), Color(0xFFF59E0B)],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.28),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('کسر از کیف پول', style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 11, fontFamily: 'Shabnam')),
                                      Text(
                                        '− ${faFormatInt(walletDeduction)} تومان',
                                        style: const TextStyle(color: Color(0xFF6EE7B7), fontSize: 11.5, fontWeight: FontWeight.w800, fontFamily: 'Shabnam'),
                                      ),
                                    ],
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    child: Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        isFull ? 'موجودی پس از خرید' : 'باقی‌مانده قابل پرداخت',
                                        style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 11, fontWeight: FontWeight.w700, fontFamily: 'Shabnam'),
                                      ),
                                      Text(
                                        isFull
                                            ? '${faFormatInt(afterBal)} تومان'
                                            : '${faFormatInt(remaining)} تومان',
                                        style: TextStyle(
                                          color: isFull ? Colors.white : const Color(0xFFFCD34D),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          fontFamily: 'Shabnam',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        secondChild: const SizedBox(width: double.infinity, height: 0),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
          if (remaining > 0) ...[
            const SizedBox(height: 14),
            Text(
              _useWallet && _walletBalance > 0
                  ? 'پرداخت باقی‌مانده (${faFormatInt(remaining)} تومان)'
                  : 'روش پرداخت فعال',
              style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            ),
            const SizedBox(height: 8),
            if (_loadingMethods)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: c.primary))),
              )
            else if (_methods.isEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Text(
                  'در حال حاضر درگاه پرداخت فعالی ثبت نشده است.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                ),
              )
            else
              ..._methods.map((m) {
                final sel = _method == m['id'];
                final mColor = (m['color'] as Color?) ?? c.primary;
                return GestureDetector(
                  onTap: () => setState(() => _method = m['id'] as String),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: sel ? mColor.withValues(alpha: 0.12) : c.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sel ? mColor : c.cardBorder, width: sel ? 1.5 : 1),
                    ),
                    child: Row(
                      children: [
                        Icon(m['icon'] as IconData, size: 20, color: sel ? mColor : c.textSecondary),
                        const SizedBox(width: 10),
                        Expanded(child: Text(m['name'] as String, style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold))),
                        if (sel) Icon(Icons.check_circle_rounded, size: 20, color: mColor),
                      ],
                    ),
                  ),
                );
              }),
            // INLINE LUXURY CARD-TO-CARD PANEL (no redirect to Wallet!)
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              child: (_method == 'card' && _cards.isNotEmpty)
                  ? Container(
                      margin: const EdgeInsets.only(top: 6, bottom: 4),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45), width: 1.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          KaraDestCardBox.fromMap(_cards.first),
                          const SizedBox(height: 12),
                          KaraSavedCardPicker(
                            controller: _payerCardCtrl,
                            dark: true,
                            onSelected: () => setState(() {}),
                          ),
                          TextField(
                            controller: _payerCardCtrl,
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.center,
                            inputFormatters: [_CardDashFormatter()],
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 1),
                            decoration: InputDecoration(
                              hintText: 'شماره کارت واریزکننده (۱۶ رقم)',
                              hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: Colors.white.withValues(alpha: 0.55)),
                              prefixIcon: Icon(Icons.credit_card_outlined, size: 18, color: Colors.white.withValues(alpha: 0.7)),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.08),
                              isDense: true,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.18))),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.18))),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _noteCtrl,
                            style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12, color: Colors.white),
                            decoration: InputDecoration(
                              hintText: 'شماره پیگیری یا ۴ رقم آخر کارت (اختیاری)',
                              hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: Colors.white.withValues(alpha: 0.55)),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.08),
                              isDense: true,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.18))),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.18))),
                            ),
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: _pickReceipt,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                              decoration: BoxDecoration(
                                color: _receiptBytes != null
                                    ? const Color(0xFF10B981).withValues(alpha: 0.22)
                                    : Colors.white.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _receiptBytes != null ? const Color(0xFF34D399) : Colors.white.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    _receiptBytes != null ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                                    color: _receiptBytes != null ? const Color(0xFF34D399) : Colors.white,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _receiptBytes != null ? 'فیش انتخاب شد ($_receiptName)' : 'انتخاب تصویر فیش واریزی',
                                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w800, color: _receiptBytes != null ? const Color(0xFF6EE7B7) : Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.danger.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 17, color: c.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(color: c.danger, fontSize: 12.5, height: 1.6, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _paying ? null : _pay,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(gradient: c.primaryGradient, borderRadius: BorderRadius.circular(14)),
              child: Center(
                child: _paying
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                      )
                    : Text(
                        remaining == 0
                            ? 'پرداخت با کیف پول و فعال‌سازی'
                            : (_method == 'card'
                                ? 'ثبت سفارش و ارسال رسید (${faFormatInt(remaining)} ت)'
                                : 'پرداخت باقی‌مانده (${faFormatInt(remaining)} ت)'),
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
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

class _ServiceDetailSheet extends StatefulWidget {
  final Map<String, dynamic> initialService;
  final bool vpnEnabled;
  final VoidCallback? onChanged;

  const _ServiceDetailSheet({required this.initialService, this.vpnEnabled = true, this.onChanged});

  @override
  State<_ServiceDetailSheet> createState() => _ServiceDetailSheetState();
}

class _ServiceDetailSheetState extends State<_ServiceDetailSheet> {
  late Map<String, dynamic> _svc = Map<String, dynamic>.from(widget.initialService);
  bool _syncing = false;
  bool _renewing = false;
  Timer? _liveTimer;

  int get _serviceId => int.tryParse('${_svc['service_id'] ?? _svc['id'] ?? 0}') ?? 0;

  @override
  void initState() {
    super.initState();
    _sync(silent: true);
    _liveTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_syncing && !_renewing) {
        _sync(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    super.dispose();
  }

  Future<void> _sync({bool silent = false}) async {
    if (_serviceId == 0) return;
    if (!silent) setState(() => _syncing = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/vpn/services/$_serviceId/sync', const {});
      if (!mounted) return;
      final svc = res['service'];
      if (svc is Map) {
        setState(() => _svc = Map<String, dynamic>.from(svc));
        widget.onChanged?.call();
      }
      if (!silent) {
        karaToast(context, 'وضعیت زنده سرویس از پنل بروزرسانی شد.');
      }
    } catch (_) {
      if (!silent && mounted) {
        karaToast(context, 'دریافت وضعیت جدید از پنل ناموفق بود.', error: true);
      }
    } finally {
      if (mounted && !silent) setState(() => _syncing = false);
    }
  }

  Future<void> _renew() async {
    if (!widget.vpnEnabled) {
      karaToast(context, 'ثبت و تمدید سرویس‌های جدید موقتاً متوقف شده است.', error: true);
      return;
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RenewServiceSheet(
        service: _svc,
        onRenewed: (freshSvc) {
          if (!mounted) return;
          if (freshSvc != null) {
            setState(() => _svc = Map<String, dynamic>.from(freshSvc));
          } else {
            _sync(silent: true);
          }
          widget.onChanged?.call();
        },
      ),
    );
  }

  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    karaToast(context, '$label کپی شد.');
  }

  Widget _detailCopyRow(KaraColors c, String label, String value, {bool copyable = true}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'monospace', fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary),
            ),
          ),
          if (copyable) ...[
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _copy(value, label),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.copy_rounded, size: 15, color: c.primary),
              ),
            ),
          ],
        ],
      ),
    );
  }

  ({String proto, Color color, String remark, String host, bool isFile, String ext}) _parseConfigMeta(String raw, int index) {
    final lower = raw.trim().toLowerCase();
    String proto = 'CONFIG';
    Color color = const Color(0xFF3B82F6);
    bool isFile = false;
    String ext = 'txt';
    if (lower.startsWith('vless://')) {
      proto = 'VLESS';
      color = const Color(0xFF3B82F6);
    } else if (lower.startsWith('vmess://')) {
      proto = 'VMESS';
      color = const Color(0xFFA855F7);
    } else if (lower.startsWith('trojan://')) {
      proto = 'TROJAN';
      color = const Color(0xFFF97316);
    } else if (lower.startsWith('ss://')) {
      proto = 'SS';
      color = const Color(0xFF14B8A6);
    } else if (lower.startsWith('hy2://') || lower.startsWith('hysteria2://')) {
      proto = 'HY2';
      color = const Color(0xFFEC4899);
    } else if (lower.startsWith('wg://') || lower.startsWith('wireguard://') || lower.contains('[interface]') || (lower.contains('privatekey') && lower.contains('[peer]'))) {
      proto = 'WG';
      color = const Color(0xFF0EA5E9);
      isFile = true;
      ext = 'conf';
    } else if (lower.startsWith('ovpn://') || lower.startsWith('openvpn://') || lower.contains('dev tun') || lower.contains('dev tap') || lower.contains('<ca>') || (lower.contains('remote ') && lower.contains('proto '))) {
      proto = 'OVPN';
      color = const Color(0xFF10B981);
      isFile = true;
      ext = 'ovpn';
    }

    String remark = isFile
        ? (proto == 'OVPN' ? 'فایل OpenVPN (${faFormatInt(index + 1)})' : 'فایل WireGuard (${faFormatInt(index + 1)})')
        : 'کانفیگ ${faFormatInt(index + 1)}';
    final hashIdx = raw.lastIndexOf('#');
    if (!isFile && hashIdx != -1 && hashIdx + 1 < raw.length) {
      final rawFrag = raw.substring(hashIdx + 1).trim();
      if (rawFrag.isNotEmpty) {
        try {
          remark = Uri.decodeComponent(rawFrag);
        } catch (_) {
          remark = rawFrag;
        }
      }
    }

    String host = isFile
        ? '${faFormatInt(raw.length)} بایت • فایل آماده دانلود (.$ext)'
        : (raw.length > 54 ? '${raw.substring(0, 54)}…' : raw);
    if (!isFile) {
      final atIdx = raw.indexOf('@');
      if (atIdx != -1 && atIdx + 1 < raw.length) {
        final afterAt = raw.substring(atIdx + 1);
        final qIdx = afterAt.indexOf('?');
        final hIdx = afterAt.indexOf('#');
        int end = afterAt.length;
        if (qIdx != -1 && qIdx < end) end = qIdx;
        if (hIdx != -1 && hIdx < end) end = hIdx;
        final candidate = afterAt.substring(0, end).trim();
        if (candidate.isNotEmpty) host = candidate;
      }
    }

    return (proto: proto, color: color, remark: remark, host: host, isFile: isFile, ext: ext);
  }

  Future<void> _downloadConfigFile(int index, String ext, {String? serverUrl}) async {
    try {
      final api = context.read<AppProvider>().api;
      final svcId = _svc['id'];
      final cleanExt = ext.trim().toLowerCase().replaceAll(RegExp(r'^\.+'), '');
      final safeExt = (cleanExt == 'ovpn') ? 'ovpn' : 'conf';
      String path = (serverUrl != null && serverUrl.isNotEmpty)
          ? serverUrl
          : '/api/vpn/services/$svcId/config-file?index=$index&format=$safeExt';
      if (safeExt == 'conf' && path.contains('format=')) {
        path = path.replaceAll(RegExp(r'format=[^&]+'), 'format=conf');
      } else if (!path.contains('format=')) {
        final s0 = path.contains('?') ? '&' : '?';
        path = '$path${s0}format=$safeExt';
      }
      final sep = path.contains('?') ? '&' : '?';
      final tok = api.token ?? '';
      final fullUrl = '${api.baseUrl}$path${tok.isNotEmpty ? '${sep}token=${Uri.encodeComponent(tok)}' : ''}';
      final uri = Uri.parse(fullUrl);
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!mounted) return;
      if (ok) {
        karaToast(context, 'دانلود فایل .$safeExt آغاز شد.');
      } else {
        karaToast(context, 'امکان باز کردن لینک دانلود وجود نداشت.', error: true);
      }
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در دریافت فایل کانفیگ.', error: true);
    }
  }

  void _openConfigFileModal({
    required String fileName,
    required String proto,
    required Color color,
    required String content,
    required int index,
    required String ext,
    String? downloadUrl,
  }) {
    final c = KaraColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: color.withValues(alpha: 0.35)),
                  ),
                  child: Icon(Icons.description_rounded, color: color, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fileName,
                        textDirection: TextDirection.ltr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'Poppins', fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                      Text(
                        'فایل کانفیگ $proto (.$ext)',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: color, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: c.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.cardBorder),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    content,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      height: 1.5,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _copy(content, 'محتوای فایل $proto'),
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: const Text('کپی کامل', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.textPrimary,
                      side: BorderSide(color: c.cardBorder),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _downloadConfigFile(index, ext, serverUrl: downloadUrl),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: Text('دانلود .$ext', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800)),
                    style: FilledButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _usageStatBox(KaraColors c, {required String label, required String value, required IconData icon, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontFamilyFallback: const ['Shabnam'],
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontFamilyFallback: const ['Shabnam'],
              fontSize: 9.5,
              color: c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final status = '${_svc['status'] ?? ''}';
    final active = status == 'active';
    final pending = status == 'pending';
    final disabled = status == 'disabled';
    final used = (_svc['traffic_used'] as num?)?.toDouble() ?? (_svc['used_gb'] as num?)?.toDouble() ?? 0.0;
    final total = (_svc['traffic_total'] as num?)?.toDouble() ?? (_svc['data_limit_gb'] as num?)?.toDouble() ?? 0.0;
    final ratio = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;
    final daysLeft = int.tryParse('${_svc['days_left'] ?? _svc['remaining_days'] ?? 0}') ?? 0;
    final subUrl = '${_svc['sub_url'] ?? ''}'.trim();
    final details = (_svc['details'] is Map) ? Map<String, dynamic>.from(_svc['details'] as Map) : const <String, dynamic>{};
    final svcUsername = '${_svc['username'] ?? details['auth_username'] ?? ''}'.trim();
    final svcPassword = '${_svc['password'] ?? details['password'] ?? ''}'.trim();
    final svcServer = '${details['server'] ?? ''}'.trim();
    final svcPort = '${details['port'] ?? ''}'.trim();
    final svcTransport = '${details['transport'] ?? ''}'.trim();
    final svcCipher = '${details['cipher'] ?? ''}'.trim();
    final svcDns = '${details['dns'] ?? ''}'.trim();
    final svcMtu = '${details['mtu'] ?? ''}'.trim();
    final hasDetails = svcUsername.isNotEmpty || svcPassword.isNotEmpty || svcServer.isNotEmpty || svcCipher.isNotEmpty || svcDns.isNotEmpty;
    final links = (_svc['links'] as List?)?.map((e) => '$e').where((e) => e.isNotEmpty).toList() ?? const <String>[];
    final files = (_svc['files'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? const <Map<String, dynamic>>[];
    final planProtos = (_svc['protocols'] as List?)?.map((e) => '$e'.toLowerCase()).toList() ?? const <String>[];
    final hasConfig = links.isNotEmpty || files.isNotEmpty || subUrl.isNotEmpty;
    final isPreparing = active && !hasConfig;
    final qrCandidate = subUrl.isNotEmpty
        ? subUrl
        : (links.isNotEmpty ? links.first : '');
    final qrData = (qrCandidate.isNotEmpty &&
            qrCandidate.length < 1200 &&
            !qrCandidate.toLowerCase().startsWith('file:') &&
            !qrCandidate.contains('\n') &&
            !qrCandidate.toLowerCase().contains('<ca>') &&
            !qrCandidate.toLowerCase().contains('[interface]'))
        ? qrCandidate
        : '';
    final accent = isPreparing
        ? c.warning
        : (active ? c.success : (pending ? c.warning : (disabled ? const Color(0xFF8B5CF6) : c.danger)));
    final statusBadgeLabel = isPreparing
        ? 'در حال آماده‌سازی'
        : (active ? 'فعال' : (pending ? 'در انتظار تحویل' : (disabled ? 'غیرفعال' : 'منقضی')));
    final gaugeColor = ratio > 0.85 ? c.danger : (ratio > 0.65 ? c.warning : c.primary);
    final usedLabel = used > 0 && used < 1
        ? '${faDigits((used * 1024).toStringAsFixed(0))} MB'
        : '${faDigits(used.toStringAsFixed(used == 0 ? 0 : 2))} GB';
    final totalLabel = total > 0 ? '${faDigits(total.toStringAsFixed(0))} GB' : 'نامحدود';

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      expand: false,
      builder: (_, sc) => Container(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: c.cardBorder),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 28, offset: const Offset(0, -6)),
          ],
        ),
        child: ListView(
          controller: sc,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            Center(
              child: Container(
                width: 46,
                height: 4.5,
                decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)),
              ),
            ),
            const SizedBox(height: 16),
            // Header
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [accent.withValues(alpha: 0.25), accent.withValues(alpha: 0.08)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Icon(Icons.shield_rounded, color: accent, size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        faDigits(stripEmojis('${_svc['plan_name'] ?? _svc['title'] ?? 'سرویس قندشکن'}')),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                      if ('${_svc['username'] ?? ''}'.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Text(
                            '${_svc['username']}',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(fontFamily: 'Poppins', fontSize: 10.5, fontWeight: FontWeight.w600, color: c.textSecondary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (isPreparing || pending)
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: accent.withValues(alpha: 0.3),
                                ),
                              ).animate(onPlay: (ctrl) => ctrl.repeat()).scale(begin: const Offset(0.5, 0.5), end: const Offset(1.35, 1.35), duration: 1000.ms).fade(begin: 0.85, end: 0.0, duration: 1000.ms),
                            Container(
                              width: 6.5,
                              height: 6.5,
                              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        statusBadgeLabel,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w800, color: accent),
                      ),
                    ],
                  ),
                ),
              ],
            ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.06, end: 0),
            const SizedBox(height: 16),

            // Live Usage Summary Card
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [c.card, c.primary.withValues(alpha: 0.06)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.primary.withValues(alpha: 0.28)),
                boxShadow: [
                  BoxShadow(color: c.primary.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: c.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: c.success.withValues(alpha: 0.42)),
                          boxShadow: [
                            BoxShadow(color: c.success.withValues(alpha: 0.18), blurRadius: 8),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 12,
                              height: 12,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: c.success.withValues(alpha: 0.35),
                                    ),
                                  ).animate(onPlay: (ctrl) => ctrl.repeat()).scale(begin: const Offset(0.5, 0.5), end: const Offset(1.5, 1.5), duration: 1100.ms).fade(begin: 0.9, end: 0.0, duration: 1100.ms),
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(color: c.success, shape: BoxShape.circle),
                                  ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).fade(begin: 0.65, end: 1.0, duration: 700.ms),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'زنده',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w800, color: c.success),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'آمار لحظه‌ای مصرف و اعتبار',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: _syncing ? null : () => _sync(),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: _syncing
                              ? SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: c.primary))
                              : Icon(Icons.refresh_rounded, size: 16, color: c.primary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      // Animated Circular Gauge
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: total > 0 ? ratio : 0.0),
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeOutCubic,
                        builder: (_, val, __) => SizedBox(
                          width: 72,
                          height: 72,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 72,
                                height: 72,
                                child: CircularProgressIndicator(
                                  value: 1,
                                  strokeWidth: 6.5,
                                  color: c.cardBorder,
                                ),
                              ),
                              SizedBox(
                                width: 72,
                                height: 72,
                                child: CircularProgressIndicator(
                                  value: total > 0 ? val : 0.05,
                                  strokeWidth: 6.5,
                                  strokeCap: StrokeCap.round,
                                  color: gaugeColor,
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    total > 0 ? '${faDigits('${(val * 100).round()}')}%' : '∞',
                                    textDirection: TextDirection.ltr,
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontFamilyFallback: const ['Shabnam'],
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'مصرف',
                                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9, color: c.textSecondary),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: _usageStatBox(
                                c,
                                label: 'مصرف‌شده',
                                value: usedLabel,
                                icon: Icons.data_usage_rounded,
                                color: gaugeColor,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _usageStatBox(
                                c,
                                label: 'حجم کل',
                                value: totalLabel,
                                icon: Icons.cloud_outlined,
                                color: c.primary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _usageStatBox(
                                c,
                                label: 'روز مانده',
                                value: faFormatInt(daysLeft),
                                icon: Icons.schedule_rounded,
                                color: daysLeft <= 3 ? c.danger : c.success,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: total > 0 ? ratio : 0.1),
                    duration: const Duration(milliseconds: 650),
                    curve: Curves.easeOutCubic,
                    builder: (_, val, __) => ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: val,
                        minHeight: 7,
                        backgroundColor: c.cardBorder,
                        color: gaugeColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        total > 0 ? 'باقی‌مانده: ${faDigits((total - used).clamp(0, total).toStringAsFixed(2))} GB' : 'حجم: نامحدود',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w600, color: c.textSecondary),
                      ),
                      if (_svc['expires_jalali'] != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.event_rounded, size: 13, color: c.textSecondary),
                            const SizedBox(width: 4),
                            Text(
                              'انقضا: ${faDigits('${_svc['expires_jalali']}')}',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w600, color: c.textSecondary),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 60.ms, duration: 280.ms).slideY(begin: 0.05, end: 0),
            const SizedBox(height: 14),

            // Detailed Connection & Credentials Card
            if (hasDetails) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.cardBorder),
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
                            color: c.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(Icons.vpn_key_rounded, size: 15, color: c.primary),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'اطلاعات اتصال و مشخصات کانفیگ',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (svcUsername.isNotEmpty)
                      _detailCopyRow(c, 'نام کاربری', svcUsername, copyable: true),
                    if (svcPassword.isNotEmpty)
                      _detailCopyRow(c, 'رمز عبور', svcPassword, copyable: true)
                    else if (details['requires_auth'] == true)
                      _detailCopyRow(c, 'رمز عبور', 'موجود نیست (در پنل بازیابی کنید)', copyable: false),
                    if (svcServer.isNotEmpty)
                      _detailCopyRow(c, 'سرور / آدرس', svcServer, copyable: true),
                    if (svcPort.isNotEmpty)
                      _detailCopyRow(c, 'پورت', svcPort, copyable: true),
                    if (svcTransport.isNotEmpty)
                      _detailCopyRow(c, 'پروتکل انتقال', svcTransport, copyable: false),
                    if (svcCipher.isNotEmpty)
                      _detailCopyRow(c, 'رمزنگاری (Cipher)', svcCipher, copyable: false),
                    if (svcDns.isNotEmpty)
                      _detailCopyRow(c, 'DNS', svcDns, copyable: true),
                    if (svcMtu.isNotEmpty)
                      _detailCopyRow(c, 'MTU', svcMtu, copyable: false),
                    if (planProtos.isNotEmpty)
                      _detailCopyRow(c, 'پروتکل‌های فعال', planProtos.join(' · ').toUpperCase(), copyable: false),
                  ],
                ),
              ).animate().fadeIn(delay: 90.ms, duration: 280.ms).slideY(begin: 0.05, end: 0),
              const SizedBox(height: 14),
            ],

            // QR & Subscription Card
            if (qrData.isNotEmpty || subUrl.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Column(
                  children: [
                    if (qrData.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 14, offset: const Offset(0, 4)),
                          ],
                        ),
                        child: QrImageView(
                          data: qrData,
                          size: 164,
                          backgroundColor: Colors.white,
                          eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF0F141C)),
                          dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF0F141C)),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (subUrl.isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Text(
                          subUrl,
                          textDirection: TextDirection.ltr,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: c.textSecondary),
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.primary,
                            backgroundColor: c.primary.withValues(alpha: 0.08),
                            side: BorderSide(color: c.primary.withValues(alpha: 0.45)),
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () => _copy(subUrl, 'لینک اشتراک (Sub URL)'),
                          icon: const Icon(Icons.link_rounded, size: 19),
                          label: const Text(
                            'کپی لینک اشتراک (Sub URL)',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ).animate().fadeIn(delay: 110.ms, duration: 280.ms).slideY(begin: 0.05, end: 0),
              const SizedBox(height: 14),
            ],

            if (pending) ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.danger,
                  backgroundColor: c.danger.withValues(alpha: 0.06),
                  side: BorderSide(color: c.danger.withValues(alpha: 0.40)),
                  minimumSize: const Size.fromHeight(46),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () async {
                  final sid = int.tryParse('${_svc['id'] ?? _svc['service_id'] ?? ''}') ?? 0;
                  if (sid == 0) return;
                  final ok = await showGeneralDialog<bool>(
                    context: context,
                    barrierDismissible: true,
                    barrierLabel: 'cancel_order',
                    barrierColor: Colors.black.withValues(alpha: 0.45),
                    transitionDuration: const Duration(milliseconds: 280),
                    pageBuilder: (ctx, _, __) {
                      final cc = KaraColors.of(ctx);
                      return Center(
                        child: Material(
                          color: Colors.transparent,
                          child: Container(
                            width: 310,
                            margin: const EdgeInsets.symmetric(horizontal: 20),
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: cc.card,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: cc.cardBorder),
                              boxShadow: [
                                BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 24, offset: const Offset(0, 8)),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: cc.danger.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: cc.danger.withValues(alpha: 0.35)),
                                  ),
                                  child: Icon(Icons.cancel_rounded, color: cc.danger, size: 30),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'لغو سفارش و بازگشت وجه',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800, color: cc.textPrimary),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'آیا مطمئن هستید که می‌خواهید این سفارش در انتظار تحویل را لغو کنید؟ مبلغ آن به‌صورت خودکار به کیف پول شما برگشت داده می‌شود.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, height: 1.7, color: cc.textSecondary),
                                ),
                                const SizedBox(height: 18),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: cc.textPrimary,
                                          side: BorderSide(color: cc.cardBorder),
                                          minimumSize: const Size.fromHeight(44),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                                        ),
                                        onPressed: () => Navigator.pop(ctx, false),
                                        child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700)),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: cc.danger,
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          minimumSize: const Size.fromHeight(44),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                                        ),
                                        onPressed: () => Navigator.pop(ctx, true),
                                        child: const Text('تأیید لغو', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800)),
                                      ),
                                    ),
                                  ],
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
                  if (ok != true || !mounted) return;
                  try {
                    final res = await context.read<AppProvider>().api.post('/api/vpn/services/$sid/cancel', const {});
                    if (!mounted) return;
                    Navigator.of(context).pop();
                    widget.onChanged?.call();
                    karaToast(
                      context,
                      faDigits('${res['message'] ?? 'سفارش لغو و مبلغ مسترد شد.'}'),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    final msg = e is KaraApiException ? e.message : 'لغو سفارش ناموفق بود.';
                    karaToast(context, faDigits(msg), error: true);
                  }
                },
                icon: const Icon(Icons.cancel_outlined, size: 18),
                label: const Text('لغو سفارش و بازگشت وجه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 14),
            ],

            // Downloadable Config Files Section (OpenVPN .ovpn / WireGuard .conf)
            if (files.isNotEmpty) ...[
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(Icons.insert_drive_file_rounded, size: 15, color: Color(0xFF10B981)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'فایل‌های کانفیگ قابل دانلود',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Text(
                      '${faFormatInt(files.length)} فایل',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...files.asMap().entries.map((entry) {
                final f = entry.value;
                final fIdx = int.tryParse('${f['index'] ?? entry.key}') ?? entry.key;
                final fProto = '${f['protocol'] ?? 'openvpn'}'.toLowerCase();
                final isOvpn = fProto == 'openvpn';
                final fColor = isOvpn ? const Color(0xFF10B981) : const Color(0xFF0EA5E9);
                final fExt = '${f['ext'] ?? (isOvpn ? 'ovpn' : 'conf')}';
                final fName = '${f['name'] ?? 'kara-${_svc['username'] ?? _svc['id']}.$fExt'}';
                final fContent = '${f['content'] ?? ''}';
                final fBytes = int.tryParse('${f['size_bytes'] ?? fContent.length}') ?? fContent.length;
                final fSizeLabel = fBytes >= 1024
                    ? '${faDigits((fBytes / 1024).toStringAsFixed(1))} KB'
                    : '${faFormatInt(fBytes)} B';
                final fDlUrl = f['download_url']?.toString();

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [fColor.withValues(alpha: 0.1), c.card],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: fColor.withValues(alpha: 0.38), width: 1.2),
                    boxShadow: [
                      BoxShadow(color: fColor.withValues(alpha: 0.08), blurRadius: 12, offset: const Offset(0, 4)),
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
                              color: fColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: fColor.withValues(alpha: 0.32)),
                            ),
                            child: Icon(isOvpn ? Icons.lock_rounded : Icons.vpn_key_rounded, color: fColor, size: 21),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  fName,
                                  textDirection: TextDirection.ltr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${isOvpn ? 'OpenVPN' : 'WireGuard'} (.$fExt) • $fSizeLabel',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w600, color: fColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: fContent.isEmpty
                                  ? null
                                  : () => _openConfigFileModal(
                                        fileName: fName,
                                        proto: isOvpn ? 'OVPN' : 'WG',
                                        color: fColor,
                                        content: fContent,
                                        index: fIdx,
                                        ext: fExt,
                                        downloadUrl: fDlUrl,
                                      ),
                              icon: Icon(Icons.visibility_rounded, size: 16, color: fColor),
                              label: const Text('باز کردن فایل', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.textPrimary,
                                backgroundColor: c.surface,
                                side: BorderSide(color: c.cardBorder),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _downloadConfigFile(fIdx, fExt, serverUrl: fDlUrl),
                              icon: const Icon(Icons.download_rounded, size: 17),
                              label: Text('دانلود .$fExt', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800)),
                              style: FilledButton.styleFrom(
                                backgroundColor: fColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (fContent.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: TextButton.icon(
                            onPressed: () => _copy(fContent, 'محتوای فایل ${isOvpn ? 'OpenVPN' : 'WireGuard'}'),
                            icon: Icon(Icons.copy_rounded, size: 15, color: fColor),
                            label: Text('کپی متن کامل فایل', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: fColor)),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ).animate().fadeIn(delay: (entry.key * 50).ms, duration: 240.ms).slideY(begin: 0.05, end: 0);
              }),
              const SizedBox(height: 6),
            ],

            // Animated Preparing Card when config/file is not yet delivered
            if (isPreparing) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [c.warning.withValues(alpha: 0.14), c.card],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.warning.withValues(alpha: 0.42), width: 1.3),
                  boxShadow: [
                    BoxShadow(color: c.warning.withValues(alpha: 0.1), blurRadius: 16, offset: const Offset(0, 4)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: c.warning.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border: Border.all(color: c.warning.withValues(alpha: 0.4)),
                          ),
                          child: Icon(Icons.autorenew_rounded, color: c.warning, size: 24)
                              .animate(onPlay: (ctrl) => ctrl.repeat())
                              .rotate(duration: 1800.ms),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'در حال آماده‌سازی و تحویل کانفیگ',
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                planProtos.contains('openvpn')
                                    ? 'فایل OpenVPN (.ovpn) در حال دریافت از پنل است...'
                                    : (planProtos.contains('wireguard')
                                        ? 'فایل WireGuard (.conf) در حال دریافت از پنل است...'
                                        : 'در حال ساخت و همگام‌سازی کانفیگ اختصاصی شما...'),
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, height: 1.5, color: c.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        minHeight: 5,
                        backgroundColor: c.warning.withValues(alpha: 0.15),
                        valueColor: AlwaysStoppedAnimation<Color>(c.warning),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'به‌محض آماده شدن، کانفیگ اینجا نمایش داده می‌شود. می‌توانید «بروزرسانی از پنل» را هم بزنید.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                    ),
                  ],
                ),
              ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.05, end: 0),
            ],

            // Configs Section
            if (links.isNotEmpty) ...[
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: c.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(Icons.vpn_key_rounded, size: 15, color: c.primary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'کانفیگ‌های اتصال',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Text(
                      '${faFormatInt(links.length)} مورد',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...links.asMap().entries.map((e) {
                final meta = _parseConfigMeta(e.value, e.key);
                final matchedFile = files.cast<Map<String, dynamic>?>().firstWhere(
                      (f) => f != null && int.tryParse('${f['index']}') == e.key,
                      orElse: () => null,
                    );
                final fileName = '${matchedFile?['name'] ?? 'kara-${_svc['username'] ?? _svc['id']}.${meta.ext}'}';
                final dlUrl = matchedFile?['download_url']?.toString();
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => meta.isFile
                        ? _openConfigFileModal(
                            fileName: fileName,
                            proto: meta.proto,
                            color: meta.color,
                            content: e.value,
                            index: e.key,
                            ext: meta.ext,
                            downloadUrl: dlUrl,
                          )
                        : _copy(e.value, 'کانفیگ ${meta.proto} (${faFormatInt(e.key + 1)})'),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: meta.color.withValues(alpha: 0.32)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: meta.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: meta.color.withValues(alpha: 0.35)),
                                ),
                                child: Text(
                                  meta.proto,
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 10, fontWeight: FontWeight.w800, color: meta.color, letterSpacing: 0.4),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  meta.isFile ? fileName : meta.remark,
                                  textDirection: meta.isFile ? TextDirection.ltr : null,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: c.cardBorder),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(meta.isFile ? Icons.visibility_rounded : Icons.copy_rounded, size: 13.5, color: meta.color),
                                    const SizedBox(width: 4),
                                    Text(
                                      meta.isFile ? 'باز کردن' : 'کپی',
                                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Text(
                              meta.host,
                              textDirection: meta.isFile ? TextDirection.rtl : TextDirection.ltr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary, letterSpacing: meta.isFile ? 0 : 0.2),
                            ),
                          ),
                          if (meta.isFile) ...[
                            const SizedBox(height: 9),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _openConfigFileModal(
                                      fileName: fileName,
                                      proto: meta.proto,
                                      color: meta.color,
                                      content: e.value,
                                      index: e.key,
                                      ext: meta.ext,
                                      downloadUrl: dlUrl,
                                    ),
                                    icon: Icon(Icons.open_in_new_rounded, size: 15, color: meta.color),
                                    label: const Text('مشاهده فایل', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700)),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: c.textPrimary,
                                      side: BorderSide(color: c.cardBorder),
                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => _downloadConfigFile(e.key, meta.ext, serverUrl: dlUrl),
                                    icon: const Icon(Icons.download_rounded, size: 16),
                                    label: Text('دانلود .${meta.ext}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800)),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: meta.color,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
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
                ).animate().fadeIn(delay: (120 + (e.key.clamp(0, 6) * 35)).ms, duration: 240.ms).slideX(begin: 0.03, end: 0);
              }),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.success,
                    backgroundColor: c.success.withValues(alpha: 0.08),
                    side: BorderSide(color: c.success.withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _copy(links.join('\n'), 'تمام کانفیگ‌ها'),
                  icon: const Icon(Icons.download_rounded, size: 19),
                  label: const Text('کپی / دریافت کامل کانفیگ‌ها', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Bottom Actions
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.textPrimary,
                      backgroundColor: c.card,
                      side: BorderSide(color: c.cardBorder),
                      minimumSize: const Size.fromHeight(48),
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _syncing ? null : () => _sync(),
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: Text(_syncing ? 'در حال بروزرسانی...' : 'بروزرسانی از پنل', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
                if (!pending) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: c.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size.fromHeight(48),
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: (_renewing || !widget.vpnEnabled) ? null : _renew,
                      icon: const Icon(Icons.autorenew_rounded, size: 18),
                      label: Text(
                        !widget.vpnEnabled ? 'فروش متوقف است' : (_renewing ? 'در حال تمدید...' : 'تمدید سرویس'),
                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RenewServiceSheet extends StatefulWidget {
  final Map<String, dynamic> service;
  final ValueChanged<Map<String, dynamic>?>? onRenewed;

  const _RenewServiceSheet({required this.service, this.onRenewed});

  @override
  State<_RenewServiceSheet> createState() => _RenewServiceSheetState();
}

class _RenewServiceSheetState extends State<_RenewServiceSheet> {
  bool _loading = true;
  bool _paying = false;
  bool _useWallet = true;
  int _walletBalance = 0;
  String _selectedMethod = 'wallet';
  String? _error;

  List<Map<String, dynamic>> _plans = [];
  Map<String, dynamic>? _selectedPlan;
  List<Map<String, dynamic>> _methods = [];

  int get _serviceId => int.tryParse('${widget.service['service_id'] ?? widget.service['id'] ?? 0}') ?? 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final api = context.read<AppProvider>().api;
    try {
      final results = await Future.wait([
        api.get('/api/wallet'),
        api.get('/api/vpn/plans'),
      ]);
      final walletRes = results[0];
      final plansRes = results[1];

      final rawMethods = (walletRes['methods'] as List?)?.map((e) => '$e'.toLowerCase()).toList() ?? [];
      final bal = int.tryParse('${walletRes['balance'] ?? 0}') ?? 0;
      const meta = <String, Map<String, dynamic>>{
        'zarinpal': {'name': 'زرین‌پال', 'icon': Icons.account_balance_rounded, 'color': Color(0xFFD97706)},
        'cubepay': {'name': 'کیوبی‌پی', 'icon': Icons.credit_card_rounded, 'color': Color(0xFF06B6D4)},
        'card': {'name': 'کارت به کارت', 'icon': Icons.payments_rounded, 'color': Color(0xFF10B981)},
        'nowpayments': {'name': 'ارز دیجیتال خودکار', 'icon': Icons.currency_bitcoin_rounded, 'color': Color(0xFFF59E0B)},
        'crypto': {'name': 'ارز دیجیتال خودکار', 'icon': Icons.currency_bitcoin_rounded, 'color': Color(0xFFF59E0B)},
        'cafebazaar': {'name': 'کافه بازار', 'icon': Icons.storefront_rounded, 'color': Color(0xFF16A34A)},
        'myket': {'name': 'مایکت', 'icon': Icons.shopping_bag_rounded, 'color': Color(0xFF2563EB)},
      };
      final methodsList = <Map<String, dynamic>>[];
      final seen = <String>{};
      for (final m in rawMethods) {
        final key = m == 'crypto' ? 'nowpayments' : m;
        if (seen.contains(key) || !meta.containsKey(m)) continue;
        seen.add(key);
        methodsList.add({'id': key, ...meta[m]!});
      }

      final rawPlans = (plansRes['plans'] as List?) ?? [];
      final parsedPlans = rawPlans.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

      final currentPlanId = int.tryParse('${widget.service['plan_id'] ?? 0}') ?? 0;
      Map<String, dynamic>? initialPlan;
      for (final p in parsedPlans) {
        if ((int.tryParse('${p['id'] ?? 0}') ?? 0) == currentPlanId) {
          initialPlan = p;
          break;
        }
      }
      initialPlan ??= parsedPlans.isNotEmpty ? parsedPlans.first : null;

      if (!mounted) return;
      final price = int.tryParse('${initialPlan?['price'] ?? widget.service['price'] ?? 0}') ?? 0;
      setState(() {
        _walletBalance = bal;
        _useWallet = bal > 0;
        _methods = methodsList;
        _plans = parsedPlans;
        _selectedPlan = initialPlan;
        if (bal >= price && price > 0) {
          _selectedMethod = 'wallet';
        } else if (methodsList.isNotEmpty) {
          _selectedMethod = '${methodsList.first['id']}';
        } else {
          _selectedMethod = 'wallet';
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'خطا در دریافت اطلاعات پلن‌ها و درگاه‌ها.';
      });
    }
  }

  Future<void> _submitRenew() async {
    if (_paying) return;
    final plan = _selectedPlan;
    final planId = int.tryParse('${plan?['id'] ?? widget.service['plan_id'] ?? 0}') ?? 0;
    if (planId == 0) {
      setState(() => _error = 'لطفاً یک پلن برای تمدید انتخاب کنید.');
      return;
    }
    final price = int.tryParse('${plan?['price'] ?? widget.service['price'] ?? 0}') ?? 0;
    final walletDeduction = _useWallet ? (_walletBalance > price ? price : _walletBalance) : 0;
    final remaining = (price - walletDeduction).clamp(0, price);

    if (remaining > 0) {
      final gwName = _methods.firstWhere(
        (m) => '${m['id']}' == _selectedMethod,
        orElse: () => {'name': 'درگاه پرداخت'},
      )['name'];
      Navigator.of(context).pop(); // close renew sheet
      Navigator.of(context).pop(); // close detail sheet
      context.read<AppProvider>().goTab(2);
      karaToast(
        context,
        'برای تکمیل تمدید، مبلغ ${faFormatInt(remaining)} تومان را از طریق «$gwName» در کیف پول شارژ کنید.',
      );
      return;
    }

    setState(() {
      _paying = true;
      _error = null;
    });
    try {
      final res = await context.read<AppProvider>().api.post('/api/vpn/renew', {
        'plan_id': planId,
        'service_id': _serviceId,
        'method': 'wallet',
      });
      if (!mounted) return;
      final freshSvc = res['service'] is Map ? Map<String, dynamic>.from(res['service']) : null;
      Navigator.of(context).pop();
      karaToast(
        context,
        faDigits('${res['message'] ?? 'سرویس با موفقیت تمدید و از پنل بروزرسانی شد.'}'),
      );
      widget.onRenewed?.call(freshSvc);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _paying = false;
        _error = e is KaraApiException ? e.message : 'تمدید سرویس ناموفق بود.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final plan = _selectedPlan;
    final price = int.tryParse('${plan?['price'] ?? widget.service['price'] ?? 0}') ?? 0;
    final addDays = int.tryParse('${plan?['days'] ?? widget.service['days'] ?? 30}') ?? 30;
    final addGb = double.tryParse('${plan?['traffic_gb'] ?? plan?['data_limit_gb'] ?? widget.service['data_limit_gb'] ?? 0}') ?? 0.0;
    final curTotal = (widget.service['traffic_total'] as num?)?.toDouble() ?? (widget.service['data_limit_gb'] as num?)?.toDouble() ?? 0.0;
    final curDaysLeft = int.tryParse('${widget.service['days_left'] ?? widget.service['remaining_days'] ?? 0}') ?? 0;

    final walletDeduction = _useWallet ? (_walletBalance > price ? price : _walletBalance) : 0;
    final remaining = (price - walletDeduction).clamp(0, price);

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + MediaQuery.of(context).viewInsets.bottom),
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: c.cardBorder),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 28, offset: const Offset(0, -6)),
          ],
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [c.primary.withValues(alpha: 0.28), c.primary.withValues(alpha: 0.1)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: c.primary.withValues(alpha: 0.35)),
                    ),
                    child: Icon(Icons.autorenew_rounded, color: c.primary, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تمدید هوشمند سرویس',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                        ),
                        Text(
                          faDigits(stripEmojis('${widget.service['plan_name'] ?? widget.service['title'] ?? 'سرویس قندشکن'}')),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: c.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 34),
                  child: Center(child: CircularProgressIndicator(color: c.primary)),
                )
              else ...[
                // Plan selector (when multiple plans exist)
                if (_plans.isNotEmpty) ...[
                  Text(
                    'انتخاب پلن تمدید',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 82,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: _plans.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final p = _plans[idx];
                        final selected = '${p['id']}' == '${_selectedPlan?['id']}';
                        final pPrice = int.tryParse('${p['price'] ?? 0}') ?? 0;
                        final pTraffic = '${p['traffic'] ?? '${p['data_limit_gb'] ?? 0} GB'}';
                        final pDays = int.tryParse('${p['days'] ?? 30}') ?? 30;
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            setState(() {
                              _selectedPlan = p;
                              if (_walletBalance >= pPrice && pPrice > 0) {
                                _selectedMethod = 'wallet';
                              } else if (_methods.isNotEmpty && _selectedMethod == 'wallet') {
                                _selectedMethod = '${_methods.first['id']}';
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: 148,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: selected ? c.primary.withValues(alpha: 0.14) : c.card,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: selected ? c.primary : c.cardBorder, width: selected ? 1.5 : 1),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        faDigits(stripEmojis('${p['name'] ?? p['title'] ?? 'پلن'}')),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: selected ? c.primary : c.textPrimary),
                                      ),
                                    ),
                                    if (selected) Icon(Icons.check_circle_rounded, size: 15, color: c.primary),
                                  ],
                                ),
                                Text(
                                  '${faDigits(pTraffic)} • ${faFormatInt(pDays)} روز',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, color: c.textSecondary),
                                ),
                                Text(
                                  '${faFormatInt(pPrice)} تومان',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.textPrimary),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Renewal Specs Preview Card
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline_rounded, size: 16, color: c.primary),
                          const SizedBox(width: 6),
                          Text(
                            'مشخصات تمدید پس از اتصال به پنل',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _specPill(c, label: 'حجم اضافه', value: addGb > 0 ? '+${faDigits(addGb.toStringAsFixed(0))} GB' : 'نامحدود', color: c.primary),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _specPill(c, label: 'مدت اضافه', value: '+${faFormatInt(addDays)} روز', color: c.success),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _specPill(
                              c,
                              label: 'مبلغ تمدید',
                              value: faFormatInt(price),
                              color: c.warning,
                            ),
                          ),
                        ],
                      ),
                      if (curTotal > 0 || curDaysLeft > 0) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Text(
                            'وضعیت فعلی: ${faDigits(curTotal > 0 ? '${curTotal.toStringAsFixed(0)} GB' : 'نامحدود')} • ${faFormatInt(curDaysLeft)} روز باقی‌مانده',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Smart Wallet Deduction
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _useWallet ? c.success.withValues(alpha: 0.08) : c.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _useWallet ? c.success.withValues(alpha: 0.35) : c.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.account_balance_wallet_rounded, size: 20, color: _useWallet ? c.success : c.textSecondary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'کسر از موجودی کیف پول',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary),
                            ),
                            Text(
                              'موجودی: ${faFormatInt(_walletBalance)} تومان',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _useWallet,
                        activeColor: c.success,
                        onChanged: _walletBalance > 0 ? (v) => setState(() => _useWallet = v) : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Payment breakdown
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    children: [
                      _priceRow(c, 'مبلغ کل تمدید', '${faFormatInt(price)} تومان'),
                      if (walletDeduction > 0) ...[
                        const SizedBox(height: 6),
                        _priceRow(c, 'کسر از کیف پول', '−${faFormatInt(walletDeduction)} تومان', valueColor: c.success),
                      ],
                      Divider(color: c.cardBorder, height: 16),
                      _priceRow(
                        c,
                        'مبلغ قابل پرداخت',
                        remaining == 0 ? 'تأمین‌شده از کیف پول' : '${faFormatInt(remaining)} تومان',
                        bold: true,
                        valueColor: remaining == 0 ? c.success : c.primary,
                      ),
                    ],
                  ),
                ),

                // Active Gateway Selector (when remaining > 0)
                if (remaining > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    'انتخاب درگاه پرداخت',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  if (_methods.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.warning.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.warning.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        'درگاه پرداخت فعالی ثبت نشده است. لطفاً ابتدا از بخش کیف پول موجودی خود را شارژ کنید.',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.warning),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _methods.map((m) {
                        final id = '${m['id']}';
                        final sel = _selectedMethod == id;
                        final col = m['color'] as Color? ?? c.primary;
                        return InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () => setState(() => _selectedMethod = id),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: sel ? col.withValues(alpha: 0.16) : c.card,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: sel ? col : c.cardBorder, width: sel ? 1.5 : 1),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(m['icon'] as IconData? ?? Icons.payment_rounded, size: 17, color: sel ? col : c.textSecondary),
                                const SizedBox(width: 6),
                                Text(
                                  '${m['name']}',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: sel ? c.textPrimary : c.textSecondary),
                                ),
                                if (sel) ...[
                                  const SizedBox(width: 5),
                                  Icon(Icons.check_circle_rounded, size: 14, color: col),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                ],

                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.danger.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      faDigits(_error!),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.danger),
                    ),
                  ),
                ],

                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: remaining == 0 ? c.success : c.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  onPressed: _paying ? null : _submitRenew,
                  icon: _paying
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Icon(remaining == 0 ? Icons.check_circle_rounded : Icons.account_balance_wallet_rounded, size: 20),
                  label: Text(
                    _paying
                        ? 'در حال تمدید و همگام‌سازی...'
                        : (remaining == 0 ? 'تأیید و تمدید فوری سرویس' : 'شارژ ${faFormatInt(remaining)} تومان و تمدید'),
                    style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _specPill(KaraColors c, {required String label, required String value, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: color),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.5, color: c.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _priceRow(KaraColors c, String label, String value, {bool bold = false, Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: bold ? 12.5 : 11.5, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, color: c.textSecondary)),
        Text(value, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: bold ? 13 : 11.5, fontWeight: FontWeight.w800, color: valueColor ?? c.textPrimary)),
      ],
    );
  }
}


class _CardDashFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text
        .replaceAllMapped(RegExp(r'[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}')
        .replaceAll(RegExp(r'[^0-9]'), '');
    final clipped = digits.length > 16 ? digits.substring(0, 16) : digits;
    final buf = StringBuffer();
    for (var i = 0; i < clipped.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write('-');
      buf.write(clipped[i]);
    }
    final s = buf.toString();
    return TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));
  }
}
