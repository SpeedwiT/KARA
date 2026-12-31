import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_avatar.dart';
import '../../widgets/kara_banner_media_layer.dart';
import '../../utils/any_file_picker.dart';
import '../../widgets/kara_pay_logo.dart';
import '../../widgets/kara_duotone_tile.dart';
import '../../widgets/kara_update_banner.dart';
import '../shop/my_shop_screen.dart';
import '../classifieds/classifieds_screen.dart';
import '../classifieds/divar_ad_wizard.dart';
import '../stay/stay_screen.dart';
import '../stay/stay_detail_screen.dart';
import '../stay/stay_wizard_screen.dart';
import 'kara_sms_panel.dart';
import 'kara_domain_admin.dart';
import 'kara_backup_admin.dart';
import 'kara_broadcast_sheet.dart';
import 'kara_auth_admin.dart';
import 'kara_revenue_admin.dart';
import 'kara_stay_settings_panel.dart';
import 'kara_ads_settings_panel.dart';
import 'kara_amazing_admin.dart';
import 'kara_general_settings_panel.dart';
import 'kara_banner_ads_admin.dart';
import 'kara_discounts_admin.dart';
import 'kara_forms_admin.dart';
import 'kara_media_admin.dart';
import 'kara_virtual_admin.dart';
import 'kara_intel_reports_admin.dart';

/// پنل مدیریت کارا — the app's full-ownership admin panel.
///
/// The sign-in is deliberately stricter than the user login:
///   * a username (a Telegram id, or a name listed in `kara_admin_users`)
///   * a password (stored server-side as a bcrypt hash)
///   * an owner key for the first sign-in and for untrusted devices
///   * a lockout after repeated failures, and revocable sessions
/// The token is kept on the device, and the panel can list and revoke its own
/// sessions.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  bool _loggedIn = false;
  bool _checking = true;
  String? _error;

  /// A stable per-install id, so the server can bind a session to this device
  /// and let the owner trust it.
  String _deviceId = '';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    var deviceId = prefs.getString('kara_admin_device_id');
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = 'app-${DateTime.now().microsecondsSinceEpoch}';
      await prefs.setString('kara_admin_device_id', deviceId);
    }
    _deviceId = deviceId;

    final token = prefs.getString('kara_admin_token');
    if (token == null || token.isEmpty) {
      if (mounted) setState(() => _checking = false);
      return;
    }
    final app = context.read<AppProvider>();
    app.api.adminToken = token;
    try {
      await app.api.adminStats();
      await app.setAdminSession(token);
      if (!mounted) return;
      setState(() { _loggedIn = true; _checking = false; });
    } catch (_) {
      await app.clearAdminSession();
      if (mounted) setState(() { _loggedIn = false; _checking = false; });
    }
  }

  Future<void> _onLoggedIn(String token) async {
    await context.read<AppProvider>().setAdminSession(token);
    if (mounted) setState(() { _loggedIn = true; _error = null; });
  }

  Future<void> _logout() async {
    final app = context.read<AppProvider>();
    try {
      await app.api.adminLogout();
    } catch (_) {
      // The local session is cleared either way.
    }
    await app.clearAdminSession();
    if (mounted) setState(() => _loggedIn = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: _checking
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : _loggedIn
              ? _AdminShell(onLogout: _logout)
              : _AdminLogin(onLoggedIn: _onLoggedIn, error: _error, deviceId: _deviceId),
    );
  }
}

// =====================================================================================
// login
// =====================================================================================

class _AdminLogin extends StatefulWidget {
  final Future<void> Function(String token) onLoggedIn;
  final String? error;
  final String deviceId;
  const _AdminLogin({required this.onLoggedIn, this.error, required this.deviceId});

  @override
  State<_AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<_AdminLogin> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _ownerKey = TextEditingController();
  bool _showKey = false;
  bool _trustDevice = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.error;
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _ownerKey.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    setState(() { _loading = true; _error = null; });
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.adminLogin(
        _username.text.trim(),
        _password.text,
        ownerKey: _ownerKey.text.trim(),
        trustDevice: _trustDevice,
        deviceId: widget.deviceId,
      );
      final token = (data['token'] ?? data['access_token'] ?? '').toString();
      if (token.isEmpty) throw const KaraApiException(500, 'no_token', 'پاسخ سر معتبر نبود.');
      app.api.adminToken = token;
      await widget.onLoggedIn(token);
      karaToast(context, 'با موفقیت وارد پنل مدیریت شدید.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _extractError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      gradient: c.primaryGradient,
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(color: c.primary.withValues(alpha: 0.35), blurRadius: 26, offset: const Offset(0, 12)),
                      ],
                    ),
                    child: const Icon(Icons.admin_panel_settings_rounded, size: 40, color: Colors.white),
                  )
                      .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                      .scaleXY(begin: 0.95, end: 1.05, duration: 2600.ms, curve: Curves.easeInOut)
                      .fadeIn(duration: 600.ms),
                ),
                const SizedBox(height: 22),
                Text(
                  'ورود به پنل مدیریت',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.textPrimary, fontSize: 22, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                ),
                const SizedBox(height: 8),
                Text(
                  'این بخش فقط برای مالک سرویس است. ورود با نام کاربری، رمز عبور و کلید مالکیت انجام می‌شود.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.textSecondary, fontSize: 12.5, height: 1.9, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                ),
                const SizedBox(height: 28),
                TextField(
                  controller: _username,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(color: c.textPrimary, fontSize: 14.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  decoration: const InputDecoration(
                    labelText: 'نام کاربری مدیر',
                    hintText: 'شناسه عددی تلگرام یا نام کاربری مجاز',
                    prefixIcon: Icon(Icons.person_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(color: c.textPrimary, fontSize: 14.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  decoration: const InputDecoration(
                    labelText: 'رمز عبور',
                    hintText: 'حداقل ۸ نویسه',
                    prefixIcon: Icon(Icons.lock_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _ownerKey,
                  obscureText: !_showKey,
                  style: TextStyle(color: c.textPrimary, fontSize: 14.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  decoration: InputDecoration(
                    labelText: 'کلید مالکیت',
                    hintText: 'در اولین ورود لازم است',
                    prefixIcon: const Icon(Icons.key_rounded, size: 19),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _showKey = !_showKey),
                      icon: Icon(_showKey ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 19),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Checkbox(
                      value: _trustDevice,
                      onChanged: (v) => setState(() => _trustDevice = v ?? false),
                      activeColor: c.primary,
                    ),
                    Expanded(
                      child: Text(
                        'این دستگاه را معتبر نگه دار (ورود بعدی فقط با رمز عبور)',
                        style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  KaraErrorBanner(message: _error!),
                ],
                const SizedBox(height: 18),
                KaraPrimaryButton(
                  label: 'ورود امن',
                  icon: Icons.lock_open_rounded,
                  loading: _loading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.shield_outlined, size: 14, color: c.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      'پس از چند ورود ناموفق، حساب موقتاً قفل می‌شود.',
                      style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================================================
// shell with the 11 tabs
// =====================================================================================

class _AdminShell extends StatefulWidget {
  final VoidCallback onLogout;
  const _AdminShell({required this.onLogout});

  @override
  State<_AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<_AdminShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _index = 0;
  Timer? _alertTimer;
  int _lastAlertId = -1;
  final Map<int, int> _unreadByTab = {};
  final Set<int> _seenTabs = {};
  int _lastSeenPendingReceipts = 0;
  int _currentPendingReceipts = 0;

  int? _tabForAlertKind(String kind) {
    final k = kind.toLowerCase();
    // Specific modules FIRST so substrings like 'order' or 'ad' never misroute!
    if (k.contains('banner_ad') || k.contains('banner') || k.contains('promo')) return 18; // بنرهای صفحه اصلی
    if (k.contains('karapay') || k.contains('shop') || k.contains('store') || k.contains('product')) return 11; // کارا پی
    if (k.contains('virtual')) return 19; // محصولات مجازی
    if (k.contains('media') || k.contains('video')) return 14; // مولتی‌مدیا
    if (k.contains('intel') || k.contains('report_info')) return 21; // گزارش اطلاعاتی
    if (k.contains('discount') || k.contains('coupon')) return 22; // کدهای تخفیف
    if (k.contains('book') || k.contains('stay') || k.contains('reserv') || k.contains('hotel')) return 6; // اقامتگاه‌ها
    if (k.contains('ad_') || k == 'ad' || k.contains('classified') || k.contains('listing')) return 4; // آگهی‌ها
    if (k.contains('ticket') || k.contains('support')) return 3; // تیکت‌ها
    if (k.contains('receipt') || k.contains('card_payment') || k.contains('topup') || k.contains('pay') || k.contains('invoice') || k.contains('deposit')) return 15; // بخش مالی
    if (k.contains('order') || k.contains('cancel') || k.contains('renew')) return 16; // سفارش‌ها (VPN)
    if (k.contains('user') || k.contains('signup') || k.contains('register')) return 1; // کاربران
    return null;
  }

  int _financeInitialSub = 0;

  void _selectTab(int i, {int financeSub = 0}) {
    setState(() {
      if (i == 15) {
        _financeInitialSub = financeSub;
        _lastSeenPendingReceipts = _currentPendingReceipts;
      }
      _index = i;
      _seenTabs.add(i);
      _unreadByTab.remove(i);
    });
  }

  @override
  void initState() {
    super.initState();
    _pollAlerts();
    _seedInitialUnread();
    _alertTimer = Timer.periodic(const Duration(seconds: 8), (_) => _pollAlerts());
  }

  Future<void> _seedInitialUnread() async {
    if (!mounted) return;
    try {
      final api = context.read<AppProvider>().api;
      final results = await Future.wait([
        api.get('/api/admin/stats'),
        api.get('/api/admin/orders?status=pending'),
        api.get('/api/admin/alerts?after_id=0'),
        api.get('/api/admin/banner-ads/orders').catchError((_) => <String, dynamic>{}),
        api.get('/api/admin/shop/orders').catchError((_) => <String, dynamic>{}),
        api.get('/api/admin/intel-reports').catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final stats = results[0];
      final ordersRes = results[1];
      final alertsRes = results[2];
      final bannerAdsRes = results[3];
      final shopOrdersRes = results[4];
      final intelRes = results[5];
      final openTickets = int.tryParse('${stats['open_tickets'] ?? 0}') ?? 0;
      final pendingAds = int.tryParse('${stats['pending_ads'] ?? 0}') ?? 0;
      final pendingOrders = int.tryParse('${(ordersRes['counts'] is Map ? ordersRes['counts']['pending'] : 0) ?? 0}') ?? 0;
      final pendingReceipts = int.tryParse('${alertsRes['pending_receipts'] ?? 0}') ?? 0;
      final pendingBannerAds = _list(bannerAdsRes['items'])
          .where((o) => o['status'] == 'pending_review' || o['status'] == 'payment_review')
          .length;
      final pendingShopOrders = _list(shopOrdersRes['items'])
          .where((o) => o['status'] == 'pending_review' || o['status'] == 'pending' || o['status'] == 'new')
          .length;
      final pendingIntel = _list(intelRes['items'])
          .where((r) => r['status'] == 'queued' || r['status'] == 'pending' || r['status'] == 'reviewing')
          .length;
      _currentPendingReceipts = pendingReceipts;
      setState(() {
        if (openTickets > 0 && !_seenTabs.contains(3) && _index != 3) _unreadByTab[3] = openTickets;
        if (pendingAds > 0 && !_seenTabs.contains(4) && _index != 4) _unreadByTab[4] = pendingAds;
        if (pendingOrders > 0 && !_seenTabs.contains(16) && _index != 16) _unreadByTab[16] = pendingOrders;
        if (pendingShopOrders > 0 && !_seenTabs.contains(11) && _index != 11) _unreadByTab[11] = pendingShopOrders;
        if (pendingBannerAds > 0 && !_seenTabs.contains(18) && _index != 18) _unreadByTab[18] = pendingBannerAds;
        if (pendingIntel > 0 && !_seenTabs.contains(21) && _index != 21) _unreadByTab[21] = pendingIntel;
        if (pendingReceipts > _lastSeenPendingReceipts && _index != 15) {
          _unreadByTab[15] = pendingReceipts - _lastSeenPendingReceipts;
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _alertTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollAlerts() async {
    if (!mounted) return;
    try {
      final after = _lastAlertId < 0 ? 0 : _lastAlertId;
      final res = await context.read<AppProvider>().api.get('/api/admin/alerts?after_id=$after');
      if (!mounted) return;
      final latestId = int.tryParse('${res['latest_id'] ?? 0}') ?? 0;
      final pendingReceipts = int.tryParse('${res['pending_receipts'] ?? 0}') ?? 0;
      _currentPendingReceipts = pendingReceipts;
      if (_lastAlertId < 0) {
        // First sync: seed watermark without flooding old alerts, show badge only for real review receipts.
        _lastAlertId = latestId;
        if (pendingReceipts > 0 && !_seenTabs.contains(15) && _index != 15) {
          setState(() => _unreadByTab[15] = pendingReceipts);
        }
        return;
      }
      bool changed = false;
      if (pendingReceipts == 0) {
        _lastSeenPendingReceipts = 0;
        if (_unreadByTab.containsKey(15)) {
          _unreadByTab.remove(15);
          changed = true;
        }
      } else if (_index == 15) {
        _lastSeenPendingReceipts = pendingReceipts;
      } else if (pendingReceipts > _lastSeenPendingReceipts) {
        final unreadFin = pendingReceipts - _lastSeenPendingReceipts;
        if (_unreadByTab[15] != unreadFin) {
          _unreadByTab[15] = unreadFin;
          changed = true;
        }
      } else if (_unreadByTab.containsKey(15)) {
        _unreadByTab.remove(15);
        changed = true;
      }
      final items = _list(res['items']);
      if (items.isNotEmpty) {
        for (final it in items) {
          final tIdx = _tabForAlertKind('${it['kind'] ?? ''}');
          if (tIdx != null && tIdx != _index) {
            _unreadByTab[tIdx] = (_unreadByTab[tIdx] ?? 0) + 1;
            _seenTabs.remove(tIdx);
            changed = true;
          }
        }
        if (changed) setState(() {});
        final newest = items.last;
        final kind = '${newest['kind'] ?? ''}';
        final title = '${newest['title'] ?? 'اعلان جدید'}';
        final body = '${newest['body'] ?? ''}';
        karaToast(
          context,
          body.isNotEmpty ? '$title — $body' : title,
          error: kind == 'manual_order',
        );
      } else if (changed) {
        setState(() {});
      }
      if (latestId > _lastAlertId) _lastAlertId = latestId;
    } catch (_) {}
  }

  static const _drawerIndices = <int>[0, 21, 17, 12, 13, 8, 9, 10, 7];
  static const _homeIndices = <int>[1, 2, 16, 15, 3, 4, 6, 11, 14, 18, 19, 20];

  static const _tabList = <_AdminTab>[
    _AdminTab('داشبورد مدیریت', Icons.dashboard_rounded),
    _AdminTab('کاربران', Icons.people_rounded),
    _AdminTab('مدیریت قندشکن', Icons.shield_rounded),
    _AdminTab('تیکت‌ها', Icons.support_agent_rounded),
    _AdminTab('آگهی‌ها', Icons.storefront_rounded),
    _AdminTab('پرداخت‌ها', Icons.payments_rounded),
    _AdminTab('اقامتگاه‌ها', Icons.villa_rounded),
    _AdminTab('تنظیمات', Icons.tune_rounded),
    _AdminTab('سلامت', Icons.monitor_heart_rounded),
    _AdminTab('پشتیبان‌گیری', Icons.backup_rounded),
    _AdminTab('امنیت', Icons.security_rounded),
    _AdminTab('کارا پی', Icons.sell_rounded),
    _AdminTab('پیامک و اعلان‌ها', Icons.sms_rounded),
    _AdminTab('فرم‌ساز', Icons.dynamic_form_rounded),
    _AdminTab('مولتی‌مدیا', Icons.movie_creation_rounded),
    _AdminTab('بخش مالی', Icons.account_balance_rounded),
    _AdminTab('سفارش‌ها', Icons.inventory_2_rounded),
    _AdminTab('رهگیری کد پیگیری', Icons.track_changes_rounded),
    _AdminTab('بنرهای صفحه اصلی', Icons.view_carousel_rounded),
    _AdminTab('محصولات مجازی', Icons.view_in_ar_rounded),
    _AdminTab('دامنه، SSL و API', Icons.language_rounded),
    _AdminTab('گزارش اطلاعاتی', Icons.fact_check_rounded),
    _AdminTab('کدهای تخفیف', Icons.local_offer_rounded),
  ];

  static const _tileColors = <Color>[
    Color(0xFFFF6B00),
    Color(0xFF3B82F6),
    Color(0xFF10B981),
    Color(0xFF06B6D4),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF6366F1),
    Color(0xFFEF4444),
    Color(0xFF14B8A6),
    Color(0xFF0EA5E9),
    Color(0xFFF97316),
    Color(0xFF84CC16),
    Color(0xFFA855F7),
    Color(0xFFE11D48),
    Color(0xFF10B981),
    Color(0xFF0EA5E9),
    Color(0xFF8B5CF6),
    Color(0xFFF43F5E),
    Color(0xFF7C3AED),
    Color(0xFF0891B2),
    Color(0xFF4F46E5),
    Color(0xFFEC4899),
  ];

  Widget _currentBody() {
    switch (_index) {
      case 1:
        return const _UsersTab();
      case 2:
        return const _PlansTab();
      case 3:
        return const _AdminTicketsTab();
      case 4:
        return const _AdsTab();
      case 5:
        return const _PaymentsTab();
      case 6:
        return const _BookingsTab();
      case 7:
        return const _SettingsTab();
      case 8:
        return const _HealthTab();
      case 9:
        return const KaraBackupAdminPanel();
      case 10:
        return const _SecurityTab();
      case 11:
        return const _ShopTab();
      case 12:
        return const KaraSmsPanel();
      case 13:
        return const KaraFormsAdminPanel();
      case 14:
        return const KaraMediaAdminPanel();
      case 15:
        return _FinanceTab(
          key: ValueKey('finance_$_financeInitialSub'),
          initialSub: _financeInitialSub,
        );
      case 16:
        return const _OrdersTab();
      case 17:
        return const _TrackingTab();
      case 18:
        return const _HomeBannersAdminTab();
      case 19:
        return const KaraVirtualAdminPanel();
      case 20:
        return const KaraDomainAdminPanel();
      case 21:
        return const KaraIntelReportsAdminPanel();
      case 22:
        return const KaraDiscountsAdminTab();
      default:
        return _AdminDashboardHome(
          tabs: _tabList,
          colors: _tileColors,
          unreadCounts: _unreadByTab,
          onSelect: _selectTab,
          onOpenRevenue: () => _selectTab(15, financeSub: 2),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: isDark ? const Color(0xFF0F1115) : const Color(0xFFF3F5F9),
      drawer: Drawer(
        backgroundColor: isDark ? const Color(0xFF14171D) : const Color(0xFFF8FAFC),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(left: Radius.circular(26)),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Luxury Framed Admin Header Card
              Container(
                margin: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: isDark
                        ? [const Color(0xFF1F242D), const Color(0xFF181C23)]
                        : [const Color(0xFFFFF7ED), Colors.white],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFFFE4C4),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: c.primaryGradient,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: c.primary.withValues(alpha: 0.36),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.admin_panel_settings_rounded, color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'پنل مدیریت کارا',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w900, color: c.textPrimary, fontSize: 14.5),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 5),
                              const Text(
                                'دسترسی کامل مدیریت',
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w700, color: Color(0xFF10B981)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(11),
                      onTap: () => context.read<AppProvider>().toggleTheme(),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Icon(
                          isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                          size: 19,
                          color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
                  physics: const BouncingScrollPhysics(),
                  itemCount: _drawerIndices.length,
                  itemBuilder: (context, pos) {
                    final i = _drawerIndices[pos];
                    final active = _index == i;
                    final col = _tileColors[i % _tileColors.length];
                    final unread = _unreadByTab[i] ?? 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(15),
                          onTap: () {
                            Navigator.pop(context);
                            _selectTab(i);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                            decoration: BoxDecoration(
                              color: active
                                  ? c.primary.withValues(alpha: isDark ? 0.16 : 0.10)
                                  : (isDark ? const Color(0xFF1C2027) : Colors.white),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: active
                                    ? c.primary.withValues(alpha: 0.45)
                                    : (isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFE2E8F0)),
                                width: active ? 1.2 : 0.9,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.03),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                active
                                    ? Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          gradient: c.primaryGradient,
                                          borderRadius: BorderRadius.circular(14),
                                          boxShadow: [
                                            BoxShadow(
                                              color: c.primary.withValues(alpha: 0.36),
                                              blurRadius: 10,
                                              offset: const Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                        child: Icon(
                                          _tabList[i].icon,
                                          size: 24,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFF14171D) : Colors.white,
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(
                                            color: col.withValues(alpha: isDark ? 0.22 : 0.16),
                                            width: 1.0,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: col.withValues(alpha: isDark ? 0.12 : 0.08),
                                              blurRadius: 8,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Center(
                                          child: KaraDuotoneIcon(
                                            icon: _tabList[i].icon,
                                            color: col,
                                            size: 26,
                                            isDark: isDark,
                                          ),
                                        ),
                                      ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Text(
                                    _tabList[i].label,
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontFamilyFallback: const ['Shabnam'],
                                      fontSize: 13.2,
                                      fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                                      color: active ? c.primary : c.textPrimary,
                                    ),
                                  ),
                                ),
                                if (unread > 0) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF4444),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      faFormatInt(unread),
                                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Icon(
                                  Icons.chevron_left_rounded,
                                  size: 19,
                                  color: active ? c.primary : c.textSecondary.withValues(alpha: 0.7),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Framed Footer Switch-to-App Card (keeps admin session active for testing)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).pushReplacementNamed('/home');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF0EA5E9).withValues(alpha: isDark ? 0.18 : 0.12),
                            const Color(0xFF10B981).withValues(alpha: isDark ? 0.14 : 0.08),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF14171D) : Colors.white,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.3)),
                            ),
                            child: Center(
                              child: KaraDuotoneIcon(
                                icon: Icons.phone_android_rounded,
                                color: const Color(0xFF0EA5E9),
                                size: 23,
                                isDark: isDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ورود به اپلیکیشن',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0EA5E9)),
                                ),
                                Text(
                                  'تست و مشاهده بخش کاربران',
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_left_rounded, color: Color(0xFF0EA5E9), size: 19),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Framed Footer Logout Card
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: () {
                      Navigator.pop(context);
                      widget.onLogout();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: c.danger.withValues(alpha: isDark ? 0.14 : 0.08),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: c.danger.withValues(alpha: 0.28)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF14171D) : Colors.white,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: c.danger.withValues(alpha: 0.28)),
                            ),
                            child: Center(
                              child: KaraDuotoneIcon(
                                icon: Icons.logout_rounded,
                                color: c.danger,
                                size: 24,
                                isDark: isDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'خروج از پنل ادمین',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.2, fontWeight: FontWeight.w800, color: c.danger),
                          ),
                          const Spacer(),
                          Icon(Icons.chevron_left_rounded, color: c.danger, size: 19),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: _index == 0
            ? IconButton(
                tooltip: 'منوی مدیریت',
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                icon: Icon(Icons.menu_rounded, color: c.textPrimary, size: 26),
              )
            : IconButton(
                tooltip: 'بازگشت به داشبورد',
                onPressed: () => setState(() => _index = 0),
                icon: Icon(Icons.arrow_back_rounded, color: c.textPrimary, size: 24),
              ),
        title: Text(
          _tabList[_index].label,
          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800, color: c.textPrimary, fontSize: 16.5),
        ),
        actions: [
          if (_index == 0)
            IconButton(
              tooltip: 'خروج',
              onPressed: widget.onLogout,
              icon: Icon(Icons.logout_rounded, color: c.danger, size: 22),
            )
          else
            IconButton(
              tooltip: 'منو',
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: Icon(Icons.menu_rounded, color: c.textPrimary, size: 24),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: _currentBody(),
    );
  }
}

String _formatAdminCardDash(String raw) {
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

class _AdminCardDashFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final formatted = _formatAdminCardDash(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _AdminDashboardHome extends StatelessWidget {
  final List<_AdminTab> tabs;
  final List<Color> colors;
  final Map<int, int> unreadCounts;
  final ValueChanged<int> onSelect;
  final VoidCallback? onOpenRevenue;

  const _AdminDashboardHome({
    required this.tabs,
    required this.colors,
    required this.unreadCounts,
    required this.onSelect,
    this.onOpenRevenue,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final tileBg = isDark ? const Color(0xFF1A1D23) : Colors.white;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      children: [
        // Live KPI Summary (2x2 clean cards, clickable into each section)
        _DashboardSummaryGrid(
          onSelectTab: (labelNeedle) {
            if (labelNeedle == 'درآمد' && onOpenRevenue != null) {
              onOpenRevenue!();
              return;
            }
            final idx = tabs.indexWhere((t) => t.label.contains(labelNeedle));
            if (idx >= 0) onSelect(idx);
          },
        ),
        const SizedBox(height: 22),
        _adminCenteredHeader(
          c: c,
          title: 'بخش‌های مدیریت',
          icon: Icons.grid_view_rounded,
          color: c.primary,
          delayMs: 180,
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 14,
            childAspectRatio: 0.86,
          ),
          itemCount: _AdminShellState._homeIndices.length,
          itemBuilder: (context, idx) {
            final i = _AdminShellState._homeIndices[idx];
            final color = colors[i % colors.length];
            final unread = unreadCounts[i] ?? 0;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(i),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      KaraSquircleCover(
                        isDark: isDark,
                        size: 76,
                        borderColor: unread > 0
                            ? const Color(0xFFEF4444).withValues(alpha: 0.55)
                            : null,
                        child: tabs[i].label == 'کارا پی'
                            ? KaraDuotoneIcon(
                                icon: Icons.shopping_bag_rounded,
                                color: color,
                                size: 42,
                                isDark: isDark,
                              )
                            : tabs[i].label == 'محصولات مجازی'
                                ? KaraVirtualProductsIcon(
                                    size: 42,
                                    isDark: isDark,
                                  )
                                : KaraDuotoneIcon(
                                    icon: tabs[i].icon,
                                    color: color,
                                    size: 42,
                                    isDark: isDark,
                                  ),
                      ),
                      if (unread > 0)
                        Positioned(
                          top: -6,
                          left: -6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFEF4444), Color(0xFFF97316)],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: isDark ? const Color(0xFF0F1115) : Colors.white,
                                width: 1.8,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFEF4444).withValues(alpha: 0.55),
                                  blurRadius: 10,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              unread > 99 ? '+۹۹' : faFormatInt(unread),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'Shabnam',
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                height: 1.15,
                              ),
                            ),
                          ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).scaleXY(begin: 0.94, end: 1.06, duration: 750.ms, curve: Curves.easeInOut),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    tabs[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _DashboardSummaryGrid extends StatefulWidget {
  final ValueChanged<String>? onSelectTab;
  const _DashboardSummaryGrid({this.onSelectTab});

  @override
  State<_DashboardSummaryGrid> createState() => _DashboardSummaryGridState();
}

class _DashboardSummaryGridState extends State<_DashboardSummaryGrid> {
  static Map<String, dynamic>? _cachedStats;
  Map<String, dynamic>? _stats = _cachedStats;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminStats();
      _cachedStats = data;
      if (mounted) setState(() => _stats = data);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final loadingInitial = _stats == null;
    final s = _stats ?? const {};
    final items = [
      (
        label: 'کل کاربران',
        value: faFormatInt(num.tryParse('${s['users'] ?? 0}') ?? 0),
        sub: '${faFormatInt(num.tryParse('${s['active_users'] ?? 0}') ?? 0)} فعال این هفته',
        icon: Icons.people_rounded,
        color: const Color(0xFF3B82F6),
        target: 'کاربران',
      ),
      (
        label: 'درآمد ۳۰ روز',
        value: faFormatInt(num.tryParse('${s['revenue_30d'] ?? 0}') ?? 0),
        sub: 'تومان',
        icon: Icons.trending_up_rounded,
        color: c.success,
        target: 'درآمد',
      ),
      (
        label: 'درآمد امروز',
        value: faFormatInt(num.tryParse('${s['revenue_today'] ?? 0}') ?? 0),
        sub: 'تومان',
        icon: Icons.today_rounded,
        color: c.primary,
        target: 'درآمد',
      ),
      (
        label: 'تیکت‌های باز',
        value: faFormatInt(num.tryParse('${s['open_tickets'] ?? 0}') ?? 0),
        sub: (num.tryParse('${s['open_tickets'] ?? 0}') ?? 0) > 0
            ? 'در انتظار پاسخ'
            : 'همه پاسخ‌داده‌شده',
        icon: Icons.support_agent_rounded,
        color: const Color(0xFFF59E0B),
        target: 'تیکت',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _adminCenteredHeader(
          c: c,
          title: 'نمای کلی',
          icon: Icons.insights_rounded,
          color: const Color(0xFF10B981),
          delayMs: 0,
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.24,
          ),
          itemBuilder: (context, i) {
            final it = items[i];
            final isDark = c.isDark;
            return Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () {
                  HapticFeedback.selectionClick();
                  widget.onSelectTab?.call(it.target);
                },
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        it.color.withValues(alpha: isDark ? 0.20 : 0.11),
                        c.card,
                      ],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: it.color.withValues(alpha: isDark ? 0.34 : 0.26),
                      width: 1.15,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: it.color.withValues(alpha: isDark ? 0.16 : 0.10),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // Soft decorative watermark glyph for luxury depth
                      Positioned(
                        left: -14,
                        bottom: -14,
                        child: Transform.rotate(
                          angle: -0.18,
                          child: Icon(
                            it.icon,
                            size: 76,
                            color: it.color.withValues(alpha: isDark ? 0.08 : 0.065),
                          ),
                        ),
                      ),
                      // Top accent highlight bar
                      Positioned(
                        top: 0,
                        right: 18,
                        left: 18,
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                it.color.withValues(alpha: 0.0),
                                it.color,
                                it.color.withValues(alpha: 0.0),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    it.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      fontSize: 11.8,
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [it.color, it.color.withValues(alpha: 0.72)],
                                      begin: Alignment.topRight,
                                      end: Alignment.bottomLeft,
                                    ),
                                    borderRadius: BorderRadius.circular(13),
                                    boxShadow: [
                                      BoxShadow(
                                        color: it.color.withValues(alpha: 0.36),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Icon(it.icon, size: 22, color: Colors.white),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (loadingInitial) ...[
                                  Container(
                                    width: 78,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: it.color.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).fade(begin: 0.35, end: 0.9, duration: 750.ms),
                                  const SizedBox(height: 6),
                                  Container(
                                    width: 52,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: it.color.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).fade(begin: 0.3, end: 0.75, duration: 750.ms),
                                ] else ...[
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      it.value,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontFamily: 'Shabnam',
                                        fontSize: 21.5,
                                        fontWeight: FontWeight.w900,
                                        color: c.textPrimary,
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: it.color.withValues(alpha: isDark ? 0.22 : 0.14),
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerRight,
                                              child: Text(
                                                it.sub,
                                                maxLines: 1,
                                                style: TextStyle(
                                                  fontFamily: 'Shabnam',
                                                  fontSize: 9.8,
                                                  fontWeight: FontWeight.w800,
                                                  color: it.color,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Container(
                                        width: 20,
                                        height: 20,
                                        decoration: BoxDecoration(
                                          color: it.color.withValues(alpha: isDark ? 0.18 : 0.10),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(Icons.chevron_left_rounded, size: 14, color: it.color),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
                .animate(delay: (70 * i).ms)
                .fadeIn(duration: 320.ms)
                .scale(begin: const Offset(0.94, 0.94), end: const Offset(1, 1), curve: Curves.easeOutBack)
                .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic);
          },
        ),
      ],
    );
  }
}

/// Centered luxury animated section header with gradient hairline dividers.
Widget _adminCenteredHeader({
  required KaraColors c,
  required String title,
  required IconData icon,
  required Color color,
  int delayMs = 0,
}) {
  final isDark = c.isDark;
  return Row(
    children: [
      Expanded(
        child: Container(
          height: 1.4,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                color.withValues(alpha: 0.0),
                color.withValues(alpha: isDark ? 0.45 : 0.35),
              ],
            ),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
      ),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: color.withValues(alpha: isDark ? 0.35 : 0.28)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: isDark ? 0.16 : 0.10),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [color, color.withValues(alpha: 0.72)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 13, color: Colors.white),
            ),
            const SizedBox(width: 7),
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Shabnam',
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: c.textPrimary,
              ),
            ),
          ],
        ),
      ).animate(delay: delayMs.ms).fadeIn(duration: 300.ms).scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1)),
      Expanded(
        child: Container(
          height: 1.4,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                color.withValues(alpha: isDark ? 0.45 : 0.35),
                color.withValues(alpha: 0.0),
              ],
            ),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
      ),
    ],
  );
}

class _AdminTab {
  final String label;
  final IconData icon;
  const _AdminTab(this.label, this.icon);
}

// =====================================================================================
// 1. dashboard
// =====================================================================================

class _StatsTab extends StatefulWidget {
  const _StatsTab();

  @override
  State<_StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<_StatsTab> {
  Map<String, dynamic>? _stats;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminStats();
      if (!mounted) return;
      setState(() { _stats = data; _loading = false; _error = null; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = 'دریافت آمار ممکن نشد.'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [KaraErrorBanner(message: _error!, onRetry: _load)],
      );
    }
    final s = _stats ?? {};
    final tiles = <Widget>[
      KaraStatTile(
        label: 'کل کاربران',
        value: faFormatInt(num.tryParse('${s['users'] ?? 0}') ?? 0),
        icon: Icons.people_rounded,
        color: const Color(0xFF3B82F6),
        hint: '${faFormatInt(num.tryParse('${s['active_users'] ?? 0}') ?? 0)} فعال این هفته',
      ),
      KaraStatTile(
        label: 'درآمد ۳۰ روز',
        value: faFormatInt(num.tryParse('${s['revenue_30d'] ?? 0}') ?? 0),
        icon: Icons.trending_up_rounded,
        color: c.success,
        hint: 'تومان',
      ),
      KaraStatTile(
        label: 'درآمد امروز',
        value: faFormatInt(num.tryParse('${s['revenue_today'] ?? 0}') ?? 0),
        icon: Icons.today_rounded,
        color: c.primary,
        hint: 'تومان',
      ),
      KaraStatTile(
        label: 'تیکت‌های باز',
        value: faFormatInt(num.tryParse('${s['open_tickets'] ?? 0}') ?? 0),
        icon: Icons.support_agent_rounded,
        color: const Color(0xFFF59E0B),
      ),
      KaraStatTile(
        label: 'آگهی‌های در انتظار',
        value: faFormatInt(num.tryParse('${s['pending_ads'] ?? 0}') ?? 0),
        icon: Icons.storefront_rounded,
        color: const Color(0xFF8B5CF6),
      ),
      KaraStatTile(
        label: 'سرویس‌های فعال',
        value: faFormatInt(num.tryParse('${s['services'] ?? 0}') ?? 0),
        icon: Icons.shield_rounded,
        color: const Color(0xFF06B6D4),
      ),
      KaraStatTile(
        label: 'رزروها',
        value: faFormatInt(num.tryParse('${s['bookings'] ?? 0}') ?? 0),
        icon: Icons.hotel_rounded,
        color: const Color(0xFFEC4899),
      ),
      KaraStatTile(
        label: 'کاربران مسدود',
        value: faFormatInt(num.tryParse('${s['banned_users'] ?? 0}') ?? 0),
        icon: Icons.block_rounded,
        color: c.danger,
      ),
    ];

    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const KaraUpdateBanner(
            subtitle: 'نسخه جدید کارا برای مشتری‌ها منتشر شد. با دکمه کنارش فایل APK را بگیرید و برایشان بفرستید.',
          ),
          const SizedBox(height: 12),
          const KaraSectionTitle(
            title: 'نمای کلی',
            subtitle: 'آمار لحظه‌ای کاربران و درآمد',
            icon: Icons.dashboard_rounded,
          ),
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.25,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: tiles,
          ),
          const SizedBox(height: 16),
          KaraListTile(
            icon: Icons.history_rounded,
            title: 'گزارش فعالیت مدیریتی',
            subtitle: 'همه عملیات حساس در گزارش ممیزی ثبت می‌شوند',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const _AuditScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditScreen extends StatefulWidget {
  const _AuditScreen();

  @override
  State<_AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends State<_AuditScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _filter = 'all';
  String _search = '';
  final _searchCtrl = TextEditingController();
  final Set<int> _expandedIds = {};

  static const _cats = <({String key, String label, IconData icon, Color color})>[
    (key: 'all', label: 'همه', icon: Icons.grid_view_rounded, color: Color(0xFFFF6B00)),
    (key: 'settings', label: 'تنظیمات', icon: Icons.tune_rounded, color: Color(0xFF0EA5E9)),
    (key: 'payment', label: 'مالی', icon: Icons.payments_rounded, color: Color(0xFF10B981)),
    (key: 'ticket', label: 'تیکت', icon: Icons.support_agent_rounded, color: Color(0xFF6366F1)),
    (key: 'ad', label: 'آگهی', icon: Icons.storefront_rounded, color: Color(0xFFF59E0B)),
    (key: 'security', label: 'امنیت', icon: Icons.security_rounded, color: Color(0xFFEF4444)),
    (key: 'sms', label: 'پیامک', icon: Icons.sms_rounded, color: Color(0xFF8B5CF6)),
    (key: 'form', label: 'فرم', icon: Icons.dynamic_form_rounded, color: Color(0xFF14B8A6)),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.get('/api/admin/audit');
      if (!mounted) return;
      setState(() {
        _items = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  ({IconData icon, Color color, String label}) _catMeta(String cat) {
    for (final x in _cats) {
      if (x.key == cat) return (icon: x.icon, color: x.color, label: x.label);
    }
    return (icon: Icons.bolt_rounded, color: const Color(0xFF64748B), label: 'سایر');
  }

  String _clientActionFa(String raw) {
    return switch (raw) {
      'settings.save' => 'ذخیره تنظیمات سیستم',
      'payment.confirm' => 'تأیید پرداخت',
      'payment.reject' => 'رد پرداخت',
      'ticket.reply' => 'پاسخ به تیکت',
      'ticket.close' => 'بستن تیکت',
      'ad.approve' => 'تأیید آگهی',
      'ad.reject' => 'رد آگهی',
      'ad.delete' => 'حذف آگهی',
      'sms.send' => 'ارسال پیامک',
      'forms.save' => 'ذخیره فرم‌ساز',
      'session.revoke' => 'خروج اجباری نشست',
      'session.block_device' => 'مسدودسازی دائم دستگاه',
      'session.unblock_device' => 'آزادسازی دسترسی دستگاه',
      _ => raw,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final q = _search.trim().toLowerCase();

    final filtered = _items.where((it) {
      final cat = '${it['category'] ?? 'other'}';
      if (_filter != 'all' && cat != _filter) return false;
      if (q.isEmpty) return true;
      final hay = '${it['action_fa'] ?? ''} ${it['action'] ?? ''} ${it['detail_fa'] ?? ''} ${it['detail'] ?? ''} ${it['ip'] ?? ''} ${it['admin_name'] ?? ''}'.toLowerCase();
      return hay.contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text('گزارش فعالیت', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی',
            onPressed: _load,
            icon: Icon(Icons.refresh_rounded, color: c.primary),
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : Column(
              children: [
                // Search Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _search = v),
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, color: c.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'جستجو در فعالیت‌ها، کاربر یا IP...',
                      hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, color: c.textSecondary),
                      prefixIcon: Icon(Icons.search_rounded, color: c.primary, size: 20),
                      suffixIcon: _search.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _search = '');
                              },
                              icon: Icon(Icons.close_rounded, color: c.textSecondary, size: 18),
                            )
                          : null,
                      filled: true,
                      fillColor: c.card,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.primary, width: 1.4)),
                    ),
                  ),
                ),
                // Category Filter Bar
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _cats.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 7),
                    itemBuilder: (context, idx) {
                      final cat = _cats[idx];
                      final active = _filter == cat.key;
                      final cnt = cat.key == 'all'
                          ? _items.length
                          : _items.where((x) => '${x['category'] ?? ''}' == cat.key).length;
                      return GestureDetector(
                        onTap: () => setState(() => _filter = cat.key),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: active ? cat.color : c.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: active ? cat.color : c.cardBorder,
                            ),
                            boxShadow: active
                                ? [BoxShadow(color: cat.color.withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 2))]
                                : null,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(cat.icon, size: 13.5, color: active ? Colors.white : cat.color),
                              const SizedBox(width: 5),
                              Text(
                                cat.label,
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  fontSize: 10.6,
                                  fontWeight: FontWeight.w800,
                                  color: active ? Colors.white : c.textPrimary,
                                ),
                              ),
                              if (cnt > 0) ...[
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 0.5),
                                  decoration: BoxDecoration(
                                    color: active ? Colors.white.withValues(alpha: 0.24) : cat.color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    faFormatInt(cnt),
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      fontSize: 9.2,
                                      fontWeight: FontWeight.w900,
                                      color: active ? Colors.white : cat.color,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: filtered.isEmpty
                      ? const KaraEmpty(
                          icon: Icons.receipt_long_rounded,
                          title: 'فعالیتی یافت نشد',
                          message: 'با تغییر فیلتر یا جستجو دوباره بررسی کنید.',
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          color: c.primary,
                          backgroundColor: c.card,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                            itemCount: filtered.length,
                            itemBuilder: (context, i) {
                              final it = filtered[i];
                              final id = int.tryParse('${it['id'] ?? i}') ?? i;
                              final cat = '${it['category'] ?? 'other'}';
                              final meta = _catMeta(cat);
                              final actionFa = '${it['action_fa'] ?? ''}'.trim().isNotEmpty
                                  ? '${it['action_fa']}'
                                  : _clientActionFa('${it['action'] ?? ''}');
                              final detailFa = '${it['detail_fa'] ?? ''}'.trim();
                              final rawDetail = '${it['detail'] ?? ''}'.trim();
                              final showExpand = rawDetail.length > 48 && rawDetail != detailFa;
                              final isExp = _expandedIds.contains(id);
                              final jalaliRaw = '${it['created_jalali'] ?? ''}'.trim();
                              final timeText = jalaliRaw.isNotEmpty
                                  ? faDigits(jalaliRaw)
                                  : faDigits('${it['created_at'] ?? ''}'.replaceAll('T', ' ').split('.').first);
                              final adminName = '${it['admin_name'] ?? 'مدیر سیستم'}';
                              final ip = '${it['ip'] ?? ''}'.trim();

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 9),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: c.card,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: c.cardBorder),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.035),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: meta.color.withValues(alpha: 0.14),
                                              borderRadius: BorderRadius.circular(11),
                                            ),
                                            child: Icon(meta.icon, size: 18, color: meta.color),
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
                                                        actionFa,
                                                        style: TextStyle(color: c.textPrimary, fontSize: 12.8, fontWeight: FontWeight.w800, fontFamily: 'Shabnam'),
                                                      ),
                                                    ),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: meta.color.withValues(alpha: 0.12),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(meta.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w800, color: meta.color)),
                                                    ),
                                                  ],
                                                ),
                                                if (detailFa.isNotEmpty) ...[
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    detailFa,
                                                    style: TextStyle(color: c.textSecondary, fontSize: 11.2, height: 1.5, fontFamily: 'Shabnam'),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (showExpand) ...[
                                        const SizedBox(height: 6),
                                        GestureDetector(
                                          onTap: () => setState(() {
                                            if (isExp) {
                                              _expandedIds.remove(id);
                                            } else {
                                              _expandedIds.add(id);
                                            }
                                          }),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(isExp ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 15, color: meta.color),
                                              const SizedBox(width: 3),
                                              Text(isExp ? 'بستن جزئیات فنی' : 'مشاهده جزئیات فنی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: meta.color)),
                                            ],
                                          ),
                                        ),
                                        if (isExp)
                                          Container(
                                            width: double.infinity,
                                            margin: const EdgeInsets.only(top: 5),
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: c.surface,
                                              borderRadius: BorderRadius.circular(9),
                                              border: Border.all(color: c.cardBorder),
                                            ),
                                            child: SelectableText(
                                              rawDetail,
                                              textDirection: TextDirection.ltr,
                                              style: TextStyle(fontFamily: 'Poppins', fontSize: 9.8, color: c.textSecondary, height: 1.45),
                                            ),
                                          ),
                                      ],
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.only(top: 7),
                                        decoration: BoxDecoration(
                                          border: Border(top: BorderSide(color: c.cardBorder.withValues(alpha: 0.7), width: 0.7)),
                                        ),
                                        child: Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.schedule_rounded, size: 13, color: c.textSecondary),
                                                const SizedBox(width: 4),
                                                Text(timeText, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.3, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                              ],
                                            ),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.person_outline_rounded, size: 13, color: c.textSecondary),
                                                const SizedBox(width: 3),
                                                Text(adminName, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.1, color: c.textSecondary)),
                                              ],
                                            ),
                                            if (ip.isNotEmpty)
                                              Text(
                                                'IP: $ip',
                                                textDirection: TextDirection.ltr,
                                                style: TextStyle(fontFamily: 'Poppins', fontSize: 9.6, color: c.textSecondary),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ).animate(delay: (i < 12 ? i * 28 : 0).ms).fadeIn(duration: 220.ms).slideY(begin: 0.03, end: 0),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}

// =====================================================================================
// 2. users
// =====================================================================================

class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  String _query = '';
  String _statusFilter = 'all'; // all | active | banned
  int _page = 1;
  int _total = 0;
  int _activeTotal = 0;
  int _bannedTotal = 0;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await context.read<AppProvider>().api.adminUsers(
        page: _page,
        query: _query,
        source: 'app',
      );
      if (!mounted) return;
      final items = _list(data['items']);
      final banned = items.where((u) => u['is_banned'] == true).length;
      final appTotal = int.tryParse('${data['app_total'] ?? data['total'] ?? items.length}') ?? items.length;
      setState(() {
        _users = items;
        _total = appTotal >= items.length ? appTotal : items.length;
        _bannedTotal = banned;
        _activeTotal = (_total - banned).clamp(0, _total);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _initialChar(Map<String, dynamic> u) {
    final name = stripEmojis('${u['full_name'] ?? ''}').trim();
    if (name.isNotEmpty) return name.characters.first;
    final uname = '${u['username'] ?? ''}'.trim();
    if (uname.isNotEmpty) return uname.characters.first;
    return 'ک';
  }

  void _openUserProfile(Map<String, dynamic> u) {
    final id = int.tryParse('${u['id']}') ?? 0;
    if (id == 0) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: KaraColors.of(context).card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _UserProfileSheet(
        userId: id,
        initialUser: u,
        onStatusChanged: _load,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final activeCount = _activeTotal;
    final bannedCount = _bannedTotal;
    final visibleUsers = _users.where((u) {
      if (_statusFilter == 'active') return u['is_banned'] != true;
      if (_statusFilter == 'banned') return u['is_banned'] == true;
      return true;
    }).toList();

    return Column(
      children: [
        // Sleek Framed Search Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: TextField(
                    controller: _searchCtrl,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (v) {
                      _query = v.trim();
                      _page = 1;
                      _load();
                    },
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 13,
                      fontFamily: 'Poppins',
                      fontFamilyFallback: const ['Shabnam'],
                    ),
                    decoration: InputDecoration(
                      hintText: 'جستجوی کاربر...',
                      hintStyle: TextStyle(
                        color: c.textSecondary,
                        fontSize: 12.5,
                        fontFamily: 'Poppins',
                        fontFamilyFallback: const ['Shabnam'],
                      ),
                      prefixIcon: Icon(Icons.search_rounded, color: c.primary, size: 20),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.close_rounded, color: c.textSecondary, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                _query = '';
                                _page = 1;
                                _load();
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: () {
                  _query = _searchCtrl.text.trim();
                  _page = 1;
                  _load();
                },
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: c.primary.withValues(alpha: 0.35)),
                  ),
                  child: Icon(Icons.refresh_rounded, color: c.primary, size: 21),
                ),
              ),
            ],
          ),
        ),

        // Compact Live Summary Strip
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.people_alt_rounded, size: 14, color: c.primary),
                      const SizedBox(width: 5),
                      Text(
                        'کل: ${faFormatInt(_total)}',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  decoration: BoxDecoration(
                    color: c.success.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.success.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.verified_user_rounded, size: 14, color: c.success),
                      const SizedBox(width: 5),
                      Text(
                        'فعال: ${faFormatInt(activeCount)}',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.success),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  decoration: BoxDecoration(
                    color: c.danger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.danger.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.block_rounded, size: 14, color: c.danger),
                      const SizedBox(width: 5),
                      Text(
                        'مسدود: ${faFormatInt(bannedCount)}',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.danger),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Smart Broadcast Message Strip
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => showKaraBroadcastSheet(
                context,
                totalUsers: _total,
                activeUsers: activeCount,
                bannedUsers: bannedCount,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFFF6B00).withValues(alpha: 0.16),
                      const Color(0xFFEC4899).withValues(alpha: 0.12),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.42)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFEC4899)]),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.campaign_rounded, color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ارسال پیام همگانی به کاربران',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                          ),
                          Text(
                            'اعلان آنی برای همه یا گروه‌های انتخابی + تاریخچه',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B00),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.send_rounded, size: 13, color: Colors.white),
                          SizedBox(width: 4),
                          Text('ارسال', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // App Users Status Filter Bar (All / Active / Banned)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              children: [
                for (final f in [
                  (key: 'all', label: 'همه (${faFormatInt(_total)})', icon: Icons.groups_rounded, color: const Color(0xFFFF6B00)),
                  (key: 'active', label: 'فعال (${faFormatInt(activeCount)})', icon: Icons.verified_user_rounded, color: c.success),
                  (key: 'banned', label: 'مسدود (${faFormatInt(bannedCount)})', icon: Icons.block_rounded, color: c.danger),
                ])
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        if (_statusFilter == f.key) return;
                        setState(() => _statusFilter = f.key);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                        decoration: BoxDecoration(
                          color: _statusFilter == f.key ? f.color : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(f.icon, size: 13.5, color: _statusFilter == f.key ? Colors.white : f.color),
                            const SizedBox(width: 4),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  f.label,
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    fontSize: 10.2,
                                    fontWeight: FontWeight.w800,
                                    color: _statusFilter == f.key ? Colors.white : c.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: c.primary))
              : visibleUsers.isEmpty
                  ? const KaraEmpty(
                      icon: Icons.person_off_rounded,
                      title: 'کاربری یافت نشد',
                      message: 'با عبارت یا فیلتر دیگری جست‌وجو کنید.',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      color: c.primary,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                        itemCount: visibleUsers.length,
                        itemBuilder: (context, i) {
                          final u = visibleUsers[i];
                          final banned = u['is_banned'] == true;
                          final isOnline = !banned && u['is_online'] == true;
                          final accent = banned ? c.danger : c.primary;
                          final displayName = stripEmojis('${u['full_name'] ?? ''}').trim();
                          final title = displayName.isNotEmpty
                              ? displayName
                              : (u['phone'] ?? u['email'] ?? u['username'] ?? 'کاربر کارا').toString();
                          final rawKid = '${u['kara_id'] ?? ''}'.trim();
                          final karaId = rawKid.isNotEmpty ? rawKid.toUpperCase() : 'K-${u['id']}';
                          final bal = num.tryParse('${u['balance'] ?? 0}') ?? 0;
                          final svcCount = int.tryParse('${u['services_count'] ?? 0}') ?? 0;
                          final ordCount = int.tryParse('${u['orders_count'] ?? 0}') ?? 0;
                          final phone = '${u['phone'] ?? ''}'.trim();
                          final email = '${u['email'] ?? ''}'.trim();
                          final uname = '${u['username'] ?? ''}'.trim();
                          final contact = phone.isNotEmpty
                              ? phone
                              : (email.isNotEmpty ? email : (uname.isNotEmpty ? '@$uname' : ''));
                          final createdJ = '${u['created_jalali'] ?? ''}'.trim();

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 11),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () => _openUserProfile(u),
                                child: Container(
                                  padding: const EdgeInsets.all(13),
                                  decoration: BoxDecoration(
                                    color: c.card,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: banned ? c.danger.withValues(alpha: 0.35) : c.cardBorder,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: c.isDark ? 0.20 : 0.035),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Stack(
                                            children: [
                                              KaraAvatarView(
                                                avatarUrl: '${u['avatar_url'] ?? ''}',
                                                fallbackText: _initialChar(u),
                                                size: 48,
                                                radius: 15,
                                                accentColor: accent,
                                                borderColor: accent.withValues(alpha: 0.40),
                                                borderWidth: 1.5,
                                              ),
                                              Positioned(
                                                bottom: -2,
                                                left: -2,
                                                child: _OnlinePulseDot(
                                                  isOnline: isOnline,
                                                  isBanned: banned,
                                                  borderColor: c.card,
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
                                                        title,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(
                                                          color: c.textPrimary,
                                                          fontSize: 14,
                                                          fontWeight: FontWeight.w800,
                                                          fontFamily: 'Poppins',
                                                          fontFamilyFallback: const ['Shabnam'],
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: (banned
                                                                ? c.danger
                                                                : (isOnline ? const Color(0xFF10B981) : c.success))
                                                            .withValues(alpha: 0.12),
                                                        borderRadius: BorderRadius.circular(99),
                                                      ),
                                                      child: Text(
                                                        banned ? 'مسدود' : (isOnline ? 'آنلاین' : 'فعال'),
                                                        style: TextStyle(
                                                          fontFamily: 'Poppins',
                                                          fontFamilyFallback: const ['Shabnam'],
                                                          fontSize: 9.5,
                                                          fontWeight: FontWeight.w800,
                                                          color: banned ? c.danger : c.success,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 5),
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 4,
                                                  crossAxisAlignment: WrapCrossAlignment.center,
                                                  children: [
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: c.surface,
                                                        borderRadius: BorderRadius.circular(7),
                                                        border: Border.all(color: c.cardBorder),
                                                      ),
                                                      child: Text(
                                                        karaId,
                                                        textDirection: TextDirection.ltr,
                                                        style: TextStyle(
                                                          fontFamily: 'Poppins',
                                                          fontSize: 10.2,
                                                          fontWeight: FontWeight.w700,
                                                          color: c.primary,
                                                          letterSpacing: 0.4,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            width: 30,
                                            height: 30,
                                            decoration: BoxDecoration(
                                              color: c.surface,
                                              borderRadius: BorderRadius.circular(9),
                                              border: Border.all(color: c.cardBorder),
                                            ),
                                            child: Icon(Icons.chevron_left_rounded, size: 19, color: c.textSecondary),
                                          ),
                                        ],
                                      ),
                                      if (contact.isNotEmpty || createdJ.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            if (contact.isNotEmpty) ...[
                                              Icon(
                                                phone.isNotEmpty
                                                    ? Icons.phone_rounded
                                                    : (email.isNotEmpty ? Icons.alternate_email_rounded : Icons.person_outline_rounded),
                                                size: 13,
                                                color: c.textSecondary,
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  contact,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  textDirection: TextDirection.ltr,
                                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 10.6, color: c.textSecondary, fontWeight: FontWeight.w600),
                                                ),
                                              ),
                                            ] else
                                              const Spacer(),
                                            if (createdJ.isNotEmpty)
                                              Text(
                                                'عضویت: ${faDigits(createdJ.split(' ').first)}',
                                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: c.textSecondary),
                                              ),
                                          ],
                                        ),
                                      ],
                                      const SizedBox(height: 9),
                                      Row(
                                        children: [
                                          Expanded(
                                            flex: 3,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: c.surface,
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(color: c.cardBorder),
                                              ),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Icon(Icons.account_balance_wallet_rounded, size: 13.5, color: c.success),
                                                  const SizedBox(width: 4),
                                                  Flexible(
                                                    child: FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      child: Text(
                                                        '${faFormatInt(bal)} ت',
                                                        style: TextStyle(
                                                          color: c.success,
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w800,
                                                          fontFamily: 'Poppins',
                                                          fontFamilyFallback: const ['Shabnam'],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            flex: 2,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: c.surface,
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(color: c.cardBorder),
                                              ),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Icon(Icons.inventory_2_rounded, size: 13, color: c.primary),
                                                  const SizedBox(width: 3),
                                                  FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(
                                                      '${faFormatInt(svcCount)} سرویس',
                                                      style: TextStyle(
                                                        color: c.textPrimary,
                                                        fontSize: 10.4,
                                                        fontWeight: FontWeight.w700,
                                                        fontFamily: 'Poppins',
                                                        fontFamilyFallback: const ['Shabnam'],
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            flex: 2,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: c.surface,
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(color: c.cardBorder),
                                              ),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  const Icon(Icons.receipt_long_rounded, size: 13, color: Color(0xFF0EA5E9)),
                                                  const SizedBox(width: 3),
                                                  FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(
                                                      '${faFormatInt(ordCount)} سفارش',
                                                      style: TextStyle(
                                                        color: c.textPrimary,
                                                        fontSize: 10.4,
                                                        fontWeight: FontWeight.w700,
                                                        fontFamily: 'Poppins',
                                                        fontFamilyFallback: const ['Shabnam'],
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ).animate().fadeIn(delay: (i.clamp(0, 6) * 35).ms, duration: 240.ms).slideY(begin: 0.05, end: 0),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}

class _UserProfileSheet extends StatefulWidget {
  final int userId;
  final Map<String, dynamic> initialUser;
  final VoidCallback onStatusChanged;

  const _UserProfileSheet({
    required this.userId,
    required this.initialUser,
    required this.onStatusChanged,
  });

  @override
  State<_UserProfileSheet> createState() => _UserProfileSheetState();
}

class _UserProfileSheetState extends State<_UserProfileSheet> {
  Map<String, dynamic>? _detail;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await context.read<AppProvider>().api.adminUserDetail(widget.userId);
      if (mounted) setState(() { _detail = d; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final u = (_detail?['user'] as Map<String, dynamic>?) ?? widget.initialUser;
    final services = _list(_detail?['services']);
    final orders = _list(_detail?['orders']);
    final banned = u['is_banned'] == true;
    final name = stripEmojis('${u['full_name'] ?? ''}').trim();
    final title = name.isNotEmpty ? name : 'کاربر ${faDigits('${u['id']}')}';
    final src = '${u['source'] ?? 'bot'}';
    final srcText = 'کاربر کارا';

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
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
              Stack(
                clipBehavior: Clip.none,
                children: [
                  KaraAvatarView(
                    avatarUrl: '${u['avatar_url'] ?? ''}',
                    fallbackText: title,
                    size: 62,
                    accentColor: banned ? c.danger : c.primary,
                    borderColor: (banned ? c.danger : c.primary).withValues(alpha: 0.45),
                    borderWidth: 2.2,
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    child: Container(
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        color: banned ? c.danger : c.success,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.card, width: 2.2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w800, color: c.textPrimary)),
                    const SizedBox(height: 2),
                    Text(
                      '$srcText • شناسه: ${('${u['kara_id'] ?? ''}'.trim().isNotEmpty ? '${u['kara_id']}'.toUpperCase() : 'K-${u['id']}')}',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              KaraChip(
                label: banned ? 'مسدود' : 'فعال',
                color: banned ? c.danger : c.success,
                filled: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          KaraCard(
            child: Column(
              children: [
                _profileRow(c, 'موجودی کیف‌پول', '${faFormatInt(num.tryParse('${u['balance'] ?? 0}') ?? 0)} تومان', valueColor: c.success),
                if (u['username'] != null && '${u['username']}'.isNotEmpty)
                  _profileRow(c, 'نام کاربری', '@${u['username']}'),
                if (u['phone'] != null)
                  _profileRow(c, 'شماره موبایل', faDigits('${u['phone']}')),
                if (u['email'] != null)
                  _profileRow(c, 'ایمیل', '${u['email']}'),
                if (u['created_jalali'] != null)
                  _profileRow(c, 'تاریخ عضویت', faDigits('${u['created_jalali']}')),
                if (u['last_seen_jalali'] != null)
                  _profileRow(c, 'آخرین بازدید', faDigits('${u['last_seen_jalali']}')),
                if (_detail?['profile_details'] is Map) ...[
                  if ('${(_detail!['profile_details'] as Map)['province'] ?? ''}'.trim().isNotEmpty ||
                      '${(_detail!['profile_details'] as Map)['city'] ?? ''}'.trim().isNotEmpty)
                    _profileRow(
                      c,
                      'استان / شهر',
                      [
                        '${(_detail!['profile_details'] as Map)['province'] ?? ''}'.trim(),
                        '${(_detail!['profile_details'] as Map)['city'] ?? ''}'.trim(),
                      ].where((s) => s.isNotEmpty).join(' — '),
                    ),
                  if ('${(_detail!['profile_details'] as Map)['national_code'] ?? ''}'.trim().isNotEmpty)
                    _profileRow(c, 'کد ملی', faDigits('${(_detail!['profile_details'] as Map)['national_code']}')),
                  if ('${(_detail!['profile_details'] as Map)['birth_date'] ?? ''}'.trim().isNotEmpty)
                    _profileRow(c, 'تاریخ تولد', faDigits('${(_detail!['profile_details'] as Map)['birth_date']}')),
                ],
              ],
            ),
          ),
          if (u['bank_card'] is Map && '${(u['bank_card'] as Map)['card_number'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 12),
            Builder(builder: (context) {
              final bc = u['bank_card'] as Map;
              final rawNum = '${bc['card_number'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
              final formatted = rawNum.length == 16
                  ? '${rawNum.substring(0, 4)}-${rawNum.substring(4, 8)}-${rawNum.substring(8, 12)}-${rawNum.substring(12, 16)}'
                  : rawNum;
              final holder = '${bc['holder_name'] ?? ''}'.trim();
              final bank = '${bc['bank_name'] ?? ''}'.trim();
              final sheba = '${bc['sheba'] ?? ''}'.trim();
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.credit_card_rounded, color: Color(0xFF38BDF8), size: 18),
                        ),
                        const SizedBox(width: 9),
                        const Expanded(
                          child: Text(
                            'کارت بانکی ثبت‌شده کاربر',
                            style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w900),
                          ),
                        ),
                        if (bank.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(bank, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: rawNum));
                        karaToast(context, 'شماره کارت کاربر کپی شد.');
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            formatted,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800, letterSpacing: 1.2),
                          ),
                          const Icon(Icons.copy_rounded, color: Color(0xFF7DD3FC), size: 15),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Divider(height: 1, color: Colors.white.withValues(alpha: 0.14)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text('صاحب حساب:', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 11)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            holder.isEmpty ? '—' : holder,
                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.8, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    if (sheba.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: sheba));
                          karaToast(context, 'شماره شبا کپی شد.');
                        },
                        child: Row(
                          children: [
                            const Text('شبا:', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 10.5)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                sheba,
                                textDirection: TextDirection.ltr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontFamily: 'Poppins', color: Color(0xFFBAE6FD), fontSize: 10.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                            const Icon(Icons.copy_rounded, color: Color(0xFF7DD3FC), size: 13),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
          const SizedBox(height: 14),
          // Per-user Intel Report access switch
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF4F46E5).withValues(alpha: 0.28)),
            ),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.fact_check_rounded, color: Color(0xFF4F46E5), size: 22),
              title: Text(
                'دسترسی به گزارش اطلاعاتی',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: c.textPrimary),
              ),
              subtitle: Text(
                u['intel_report_enabled'] == true ? 'فعال در پروفایل کاربر' : 'غیرفعال',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: u['intel_report_enabled'] == true ? const Color(0xFF10B981) : c.textSecondary),
              ),
              value: u['intel_report_enabled'] == true,
              activeColor: const Color(0xFF10B981),
              onChanged: (v) async {
                final uid = widget.userId;
                setState(() => u['intel_report_enabled'] = v);
                try {
                  await context.read<AppProvider>().api.post('/api/admin/users/$uid/intel-access', {'enabled': v});
                  if (!mounted) return;
                  karaToast(context, v ? 'گزارش اطلاعاتی برای کاربر فعال شد.' : 'دسترسی غیرفعال شد.');
                  widget.onStatusChanged();
                } catch (_) {
                  if (!mounted) return;
                  setState(() => u['intel_report_enabled'] = !v);
                  karaToast(context, 'تغییر دسترسی ناموفق بود.', error: true);
                }
              },
            ),
          ),
          const SizedBox(height: 12),
          // Smart Admin Action Grid (Charge / Deduct / Ban / Message)
          Row(
            children: [
              Expanded(
                child: _userActionTile(
                  c,
                  label: 'شارژ موجودی',
                  icon: Icons.add_card_rounded,
                  color: c.success,
                  onTap: () => _openBalanceDialog('credit'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _userActionTile(
                  c,
                  label: 'کسر موجودی',
                  icon: Icons.remove_circle_outline_rounded,
                  color: const Color(0xFFF59E0B),
                  onTap: () => _openBalanceDialog('debit'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _userActionTile(
                  c,
                  label: banned ? 'فعال‌سازی حساب' : 'مسدودسازی حساب',
                  icon: banned ? Icons.check_circle_outline_rounded : Icons.block_rounded,
                  color: banned ? const Color(0xFF3B82F6) : c.danger,
                  onTap: _toggleBan,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _userActionTile(
                  c,
                  label: 'ارسال پیام',
                  icon: Icons.send_rounded,
                  color: c.primary,
                  onTap: _openQuickMessageDialog,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator(color: c.primary)),
            )
          else ...[
            Text('سرویس‌های کاربر (${faFormatInt(services.length)})', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, color: c.textPrimary)),
            const SizedBox(height: 8),
            if (services.isEmpty)
              KaraCard(child: Text('سرویسی برای این کاربر ثبت نشده است.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)))
            else
              ...services.map((s) {
                final sid = int.tryParse('${s['id'] ?? 0}') ?? 0;
                final titleStr = faDigits(stripEmojis('${s['title'] ?? s['label'] ?? 'سرویس'}'));
                final uname = '${s['username'] ?? ''}'.trim();
                final gb = int.tryParse('${s['data_gb'] ?? 0}') ?? 0;
                final days = int.tryParse('${s['days'] ?? 0}') ?? 0;
                final price = int.tryParse('${s['price'] ?? 0}') ?? 0;
                final st = '${s['status'] ?? ''}'.toLowerCase();
                final isActive = st == 'active';
                final isDisabled = st == 'disabled' || st == 'suspended' || st == 'cancelled';
                final volStr = gb > 0 ? '${faFormatInt(gb)} GB' : 'نامحدود';
                final daysStr = days > 0 ? '${faFormatInt(days)} روز' : '—';
                final priceStr = price > 0 ? faFormatInt(price) : 'رایگان';
                final stLabel = isActive
                    ? 'فعال'
                    : (st == 'pending'
                        ? 'در انتظار'
                        : (st == 'cancelled' ? 'لغوشده' : (st == 'disabled' || st == 'suspended' ? 'غیرفعال' : 'منقضی')));
                final stColor = isActive ? c.success : (st == 'pending' ? c.warning : c.danger);
                final isVpn = '${s['kind'] ?? 'vpn'}'.toLowerCase() == 'vpn';

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: isDisabled ? c.danger.withValues(alpha: 0.35) : c.cardBorder),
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
                              gradient: LinearGradient(
                                colors: [stColor.withValues(alpha: 0.22), stColor.withValues(alpha: 0.08)],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: stColor.withValues(alpha: 0.35)),
                            ),
                            child: Icon(isVpn ? Icons.shield_rounded : Icons.inventory_2_rounded, color: stColor, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  titleStr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                                ),
                                if (uname.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: c.surface,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: c.cardBorder),
                                    ),
                                    child: Text(
                                      uname,
                                      textDirection: TextDirection.ltr,
                                      style: TextStyle(fontFamily: 'Poppins', fontSize: 10.5, fontWeight: FontWeight.w600, color: c.primary),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          KaraChip(label: stLabel, color: stColor, filled: true),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _svcStatBox(c, 'حجم', volStr, Icons.data_usage_rounded, c.primary)),
                          const SizedBox(width: 6),
                          Expanded(child: _svcStatBox(c, 'مدت', daysStr, Icons.schedule_rounded, c.success)),
                          const SizedBox(width: 6),
                          Expanded(child: _svcStatBox(c, 'مبلغ (تومان)', priceStr, Icons.payments_rounded, c.warning)),
                        ],
                      ),
                      if (s['expires_jalali'] != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.event_rounded, size: 13.5, color: c.textSecondary),
                            const SizedBox(width: 5),
                            Text(
                              'تاریخ انقضا: ${faDigits('${s['expires_jalali']}')}',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.primary,
                                backgroundColor: c.primary.withValues(alpha: 0.06),
                                side: BorderSide(color: c.primary.withValues(alpha: 0.35)),
                                minimumSize: const Size.fromHeight(38),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                              ),
                              onPressed: () => _openAdminServiceSheet(s),
                              icon: const Icon(Icons.visibility_rounded, size: 15),
                              label: const Text('جزئیات و کانفیگ', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          if (sid > 0) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isActive ? c.danger : c.success,
                                  backgroundColor: (isActive ? c.danger : c.success).withValues(alpha: 0.07),
                                  side: BorderSide(color: (isActive ? c.danger : c.success).withValues(alpha: 0.38)),
                                  minimumSize: const Size.fromHeight(38),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                ),
                                onPressed: () => _toggleAdminService(s, !isActive),
                                icon: Icon(isActive ? Icons.block_rounded : Icons.check_circle_rounded, size: 15),
                                label: Text(
                                  isActive ? 'قطع و غیرفعال' : 'فعال‌سازی مجدد',
                                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 12),
            Text('پرداخت‌ها و سفارش‌ها (${faFormatInt(orders.length)})', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, color: c.textPrimary)),
            const SizedBox(height: 8),
            if (orders.isEmpty)
              KaraCard(child: Text('پرداختی ثبت نشده است.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)))
            else
              ...orders.take(15).map((o) {
                final st = '${o['status'] ?? ''}';
                final stLabel = st == 'paid'
                    ? 'تأیید شده'
                    : (st == 'cancelled' ? 'لغو شده' : (st == 'rejected' ? 'رد شده' : (st == 'review' ? 'در انتظار تأیید' : 'در انتظار')));
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: KaraCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(faDigits(stripEmojis('${o['description'] ?? o['code'] ?? ''}')), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.bold, color: c.textPrimary)),
                              const SizedBox(height: 2),
                              Text('${faDigits('${o['created_jalali'] ?? ''}')} • ${faFormatInt(num.tryParse('${o['amount'] ?? 0}') ?? 0)} تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                            ],
                          ),
                        ),
                        KaraChip(
                          label: stLabel,
                          color: st == 'paid' ? c.success : (st == 'rejected' || st == 'cancelled' ? c.danger : c.warning),
                          filled: true,
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }

  Future<void> _openBalanceDialog(String mode) async {
    final amountCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final isCredit = mode == 'credit';
    final u = (_detail?['user'] as Map?)?.cast<String, dynamic>() ?? widget.initialUser;
    final curBal = num.tryParse('${u['balance'] ?? 0}') ?? 0;
    final userName = stripEmojis('${u['full_name'] ?? ''}').trim();
    final rawKid = '${u['kara_id'] ?? ''}'.trim();
    final karaId = rawKid.isNotEmpty ? rawKid.toUpperCase() : 'K-${u['id']}';
    const presets = <int>[50000, 100000, 500000, 1000000];

    final ok = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'balance_adjust',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, __) => StatefulBuilder(
        builder: (ctx, setS) {
          final cc = KaraColors.of(ctx);
          final accent = isCredit ? cc.success : const Color(0xFFF59E0B);
          return Center(
            child: Material(
              color: Colors.transparent,
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
                child: Container(
                  width: 340,
                  margin: const EdgeInsets.symmetric(horizontal: 18),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cc.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.32), blurRadius: 28, offset: const Offset(0, 10)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [accent, accent.withValues(alpha: 0.65)],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4)),
                              ],
                            ),
                            child: Icon(isCredit ? Icons.add_card_rounded : Icons.remove_circle_outline_rounded, color: Colors.white, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isCredit ? 'شارژ موجودی کاربر' : 'کسر از موجودی کاربر',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: cc.textPrimary),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${userName.isNotEmpty ? userName : 'کاربر کارا'} • $karaId',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: cc.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => Navigator.pop(ctx, false),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(Icons.close_rounded, color: cc.textSecondary, size: 20),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Current balance pill
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: cc.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: cc.cardBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('موجودی فعلی:', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: cc.textSecondary)),
                            Text('${faFormatInt(curBal)} تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: cc.success)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Amount input with auto-comma
                      Text('مبلغ (تومان)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: cc.textSecondary)),
                      const SizedBox(height: 5),
                      TextField(
                        controller: amountCtrl,
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        onChanged: (_) => setS(() {}),
                        inputFormatters: [_PersianCommaFormatter()],
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: cc.textPrimary),
                        decoration: InputDecoration(
                          hintText: '0',
                          hintStyle: TextStyle(color: cc.textSecondary.withValues(alpha: 0.5), fontFamily: 'Poppins'),
                          suffixIcon: Padding(
                            padding: const EdgeInsets.only(left: 12, right: 8),
                            child: Center(
                              widthFactor: 1,
                              child: Text('تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: accent)),
                            ),
                          ),
                          filled: true,
                          fillColor: cc.surface,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: cc.cardBorder)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: cc.cardBorder)),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: accent, width: 1.5)),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Preset amounts
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: presets.map((p) {
                          return InkWell(
                            borderRadius: BorderRadius.circular(9),
                            onTap: () {
                              setS(() {
                                amountCtrl.text = faFormatInt(p);
                                amountCtrl.selection = TextSelection.collapsed(offset: amountCtrl.text.length);
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(color: accent.withValues(alpha: 0.28)),
                              ),
                              child: Text(
                                '${isCredit ? '+' : '−'}${faFormatInt(p)}',
                                textDirection: TextDirection.ltr,
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: accent),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      Builder(
                        builder: (_) {
                          final raw = amountCtrl.text
                              .replaceAll('۰', '0').replaceAll('۱', '1').replaceAll('۲', '2').replaceAll('۳', '3').replaceAll('۴', '4')
                              .replaceAll('۵', '5').replaceAll('۶', '6').replaceAll('۷', '7').replaceAll('۸', '8').replaceAll('۹', '9')
                              .replaceAll(RegExp(r'[^0-9]'), '');
                          final typed = int.tryParse(raw) ?? 0;
                          if (typed <= 0) return const SizedBox.shrink();
                          final nextBal = isCredit ? curBal + typed : curBal - typed;
                          final invalidDebit = !isCredit && nextBal < 0;
                          final pCol = invalidDebit ? cc.danger : accent;
                          return Container(
                            margin: const EdgeInsets.only(top: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                            decoration: BoxDecoration(
                              color: pCol.withValues(alpha: 0.09),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: pCol.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  invalidDebit ? 'مبلغ بیشتر از موجودی کاربر است!' : (isCredit ? 'موجودی پس از شارژ:' : 'موجودی پس از کسر:'),
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: pCol),
                                ),
                                if (!invalidDebit)
                                  Text(
                                    '${faFormatInt(nextBal)} تومان',
                                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: pCol),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),

                      // Reason input
                      Text('توضیح / دلیل (اختیاری)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: cc.textSecondary)),
                      const SizedBox(height: 5),
                      TextField(
                        controller: reasonCtrl,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: cc.textPrimary),
                        decoration: InputDecoration(
                          hintText: isCredit ? 'مثلاً هدیه یا تسویه حساب' : 'مثلاً اصلاح تراکنش',
                          hintStyle: TextStyle(color: cc.textSecondary.withValues(alpha: 0.55), fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                          filled: true,
                          fillColor: cc.surface,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: cc.cardBorder)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: cc.cardBorder)),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: accent, width: 1.4)),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Notification info
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: cc.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: cc.primary.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.notifications_active_rounded, size: 15, color: cc.primary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'پس از تأیید، اعلان ${isCredit ? 'افزایش' : 'کاهش'} موجودی فوراً برای کاربر ارسال می‌شود.',
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: cc.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Styled equal-width action buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: cc.textPrimary,
                                backgroundColor: cc.surface,
                                side: BorderSide(color: cc.cardBorder),
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                              ),
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              icon: Icon(isCredit ? Icons.check_circle_rounded : Icons.remove_circle_rounded, size: 18),
                              label: Text(
                                isCredit ? 'افزایش موجودی' : 'کسر موجودی',
                                style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return ScaleTransition(scale: curved, child: FadeTransition(opacity: anim, child: child));
      },
    );
    if (ok != true || !mounted) return;
    final clean = amountCtrl.text
        .replaceAll('۰', '0').replaceAll('۱', '1').replaceAll('۲', '2').replaceAll('۳', '3').replaceAll('۴', '4')
        .replaceAll('۵', '5').replaceAll('۶', '6').replaceAll('۷', '7').replaceAll('۸', '8').replaceAll('۹', '9')
        .replaceAll(RegExp(r'[^0-9]'), '');
    final amount = int.tryParse(clean) ?? 0;
    if (amount <= 0) {
      karaToast(context, 'مبلغ معتبری وارد کنید.', error: true);
      return;
    }
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/users/${widget.userId}/balance', {
        'mode': mode,
        'amount': amount,
        'reason': reasonCtrl.text.trim(),
      });
      if (!mounted) return;
      karaToast(context, '${res['message'] ?? 'موجودی بروزرسانی شد و اعلان برای کاربر ارسال گردید.'}');
      widget.onStatusChanged();
      await _load();
    } catch (e) {
      if (!mounted) return;
      karaToast(context, e is KaraApiException ? e.message : 'بروزرسانی موجودی ناموفق بود.', error: true);
    }
  }

  Future<void> _toggleBan() async {
    final u = (_detail?['user'] as Map?)?.cast<String, dynamic>() ?? widget.initialUser;
    final active = u['is_banned'] == true; // true = reactivate, false = ban
    final userName = stripEmojis('${u['full_name'] ?? ''}').trim();
    final rawKid = '${u['kara_id'] ?? ''}'.trim();
    final karaId = rawKid.isNotEmpty ? rawKid.toUpperCase() : 'K-${u['id']}';
    final reasonCtrl = TextEditingController();
    bool busy = false;
    const quickReasons = <String>[
      'نقض قوانین استفاده',
      'فعالیت مشکوک',
      'عدم تسویه / بدهی',
      'درخواست خود کاربر',
    ];

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'ban_toggle',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, __) => StatefulBuilder(
        builder: (ctx, setS) {
          final cc = KaraColors.of(ctx);
          final accent = active ? cc.success : cc.danger;
          return Center(
            child: Material(
              color: Colors.transparent,
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
                child: Container(
                  width: 344,
                  margin: const EdgeInsets.symmetric(horizontal: 18),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cc.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: accent.withValues(alpha: 0.38)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.32), blurRadius: 28, offset: const Offset(0, 10)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [accent, accent.withValues(alpha: 0.65)],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4)),
                              ],
                            ),
                            child: Icon(active ? Icons.verified_user_rounded : Icons.block_rounded, color: Colors.white, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  active ? 'فعال‌سازی مجدد حساب' : 'مسدودسازی حساب کاربر',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: cc.textPrimary),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${userName.isNotEmpty ? userName : 'کاربر کارا'} • $karaId',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: cc.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => Navigator.pop(ctx),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(Icons.close_rounded, color: cc.textSecondary, size: 20),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (!active) ...[
                        Text('دلایل آماده', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: cc.textSecondary)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: quickReasons.map((r) {
                            final sel = reasonCtrl.text.trim() == r;
                            return InkWell(
                              borderRadius: BorderRadius.circular(9),
                              onTap: () => setS(() => reasonCtrl.text = r),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: sel ? accent.withValues(alpha: 0.16) : cc.surface,
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(color: sel ? accent : cc.cardBorder),
                                ),
                                child: Text(
                                  r,
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: sel ? accent : cc.textSecondary),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        Text('علت مسدودسازی (برای کاربر نمایش داده می‌شود)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: cc.textSecondary)),
                        const SizedBox(height: 5),
                        TextField(
                          controller: reasonCtrl,
                          maxLines: 3,
                          onChanged: (_) => setS(() {}),
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: cc.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'علت مسدودسازی را بنویسید...',
                            hintStyle: TextStyle(color: cc.textSecondary.withValues(alpha: 0.55), fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            filled: true,
                            fillColor: cc.surface,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: cc.cardBorder)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: cc.cardBorder)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: accent, width: 1.4)),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: accent.withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          children: [
                            Icon(active ? Icons.notifications_active_rounded : Icons.warning_amber_rounded, size: 16, color: accent),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                active
                                    ? 'دسترسی کاربر به اپ فوراً باز شده و اعلان فعال‌سازی برای او ارسال می‌شود.'
                                    : 'دسترسی کاربر به اپ تا زمان فعال‌سازی مجدد قطع شده و دلیل برای او ارسال می‌شود.',
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, height: 1.5, color: cc.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: cc.textPrimary,
                                backgroundColor: cc.surface,
                                side: BorderSide(color: cc.cardBorder),
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                              ),
                              onPressed: busy ? null : () => Navigator.pop(ctx),
                              child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                              ),
                              onPressed: busy
                                  ? null
                                  : () async {
                                      setS(() => busy = true);
                                      try {
                                        await context.read<AppProvider>().api.post('/api/admin/users/${widget.userId}/status', {
                                          'active': active,
                                          if (!active && reasonCtrl.text.trim().isNotEmpty) 'reason': reasonCtrl.text.trim(),
                                        });
                                        if (!ctx.mounted) return;
                                        Navigator.pop(ctx);
                                        if (mounted) {
                                          karaToast(
                                            context,
                                            active ? 'حساب کاربر فعال شد و اعلان ارسال گردید.' : 'حساب کاربر مسدود شد و دلیل ارسال گردید.',
                                            error: !active,
                                          );
                                          widget.onStatusChanged();
                                          await _load();
                                        }
                                      } catch (_) {
                                        setS(() => busy = false);
                                        if (mounted) karaToast(context, 'تغییر وضعیت حساب ناموفق بود.', error: true);
                                      }
                                    },
                              icon: busy
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : Icon(active ? Icons.check_circle_rounded : Icons.block_rounded, size: 18),
                              label: Text(
                                busy ? 'در حال اعمال...' : (active ? 'تأیید فعال‌سازی' : 'مسدود کردن حساب'),
                                style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return ScaleTransition(scale: curved, child: FadeTransition(opacity: anim, child: child));
      },
    );
  }

  Future<void> _openQuickMessageDialog() async {
    final subjCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    final u = (_detail?['user'] as Map?)?.cast<String, dynamic>() ?? widget.initialUser;
    final userName = stripEmojis('${u['full_name'] ?? ''}').trim();
    final rawKid = '${u['kara_id'] ?? ''}'.trim();
    final karaId = rawKid.isNotEmpty ? rawKid.toUpperCase() : 'K-${u['id']}';

    String priority = 'normal';
    String? attachmentUrl;
    bool uploading = false;
    bool sending = false;

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'quick_ticket',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, __) => StatefulBuilder(
        builder: (ctx, setS) {
          final cc = KaraColors.of(ctx);
          const priorities = <({String id, String label, Color color})>[
            (id: 'normal', label: 'عادی', color: Color(0xFF3B82F6)),
            (id: 'high', label: 'مهم', color: Color(0xFFF59E0B)),
            (id: 'urgent', label: 'فوری', color: Color(0xFFEF4444)),
          ];
          return Center(
            child: Material(
              color: Colors.transparent,
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
                child: Container(
                  width: 350,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cc.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: cc.primary.withValues(alpha: 0.35)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.32), blurRadius: 28, offset: const Offset(0, 10)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF97316), Color(0xFFEA580C)],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(color: const Color(0xFFF97316).withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4)),
                              ],
                            ),
                            child: const Icon(Icons.mark_email_read_rounded, color: Colors.white, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ارسال پیام و تیکت',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: cc.textPrimary),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'گیرنده: ${userName.isNotEmpty ? userName : 'کاربر کارا'} • $karaId',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: cc.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => Navigator.pop(ctx),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(Icons.close_rounded, color: cc.textSecondary, size: 20),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Priority pills
                      Text('اولویت پیام', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: cc.textSecondary)),
                      const SizedBox(height: 6),
                      Row(
                        children: priorities.map((p) {
                          final sel = priority == p.id;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(left: p.id == 'urgent' ? 0 : 6),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: () => setS(() => priority = p.id),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  decoration: BoxDecoration(
                                    color: sel ? p.color.withValues(alpha: 0.16) : cc.surface,
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: sel ? p.color : cc.cardBorder, width: sel ? 1.4 : 1),
                                  ),
                                  child: Text(
                                    p.label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: sel ? p.color : cc.textSecondary),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),

                      Text('موضوع تیکت *', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: cc.textSecondary)),
                      const SizedBox(height: 5),
                      TextField(
                        controller: subjCtrl,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: cc.textPrimary),
                        decoration: InputDecoration(
                          hintText: 'مثلاً اطلاعیه درباره سرویس شما',
                          hintStyle: TextStyle(color: cc.textSecondary.withValues(alpha: 0.55), fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                          filled: true,
                          fillColor: cc.surface,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: cc.cardBorder)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: cc.cardBorder)),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: cc.primary, width: 1.4)),
                        ),
                      ),
                      const SizedBox(height: 10),

                      Text('متن پیام *', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: cc.textSecondary)),
                      const SizedBox(height: 5),
                      TextField(
                        controller: msgCtrl,
                        maxLines: 4,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: cc.textPrimary),
                        decoration: InputDecoration(
                          hintText: 'متن پیام پشتیبانی برای کاربر...',
                          hintStyle: TextStyle(color: cc.textSecondary.withValues(alpha: 0.55), fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                          filled: true,
                          fillColor: cc.surface,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: cc.cardBorder)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: cc.cardBorder)),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: cc.primary, width: 1.4)),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Attachment picker
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: uploading
                            ? null
                            : () async {
                                try {
                                  final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
                                  if (x == null) return;
                                  setS(() => uploading = true);
                                  final res = await context.read<AppProvider>().api.uploadFile('/api/forms/upload', 'file', x.path);
                                  setS(() {
                                    attachmentUrl = '${res['url'] ?? ''}';
                                    uploading = false;
                                  });
                                  if (mounted) karaToast(context, 'فایل پیوست آپلود شد.');
                                } catch (_) {
                                  setS(() => uploading = false);
                                  if (mounted) karaToast(context, 'آپلود فایل ناموفق بود.', error: true);
                                }
                              },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: (attachmentUrl != null ? cc.success : cc.primary).withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: (attachmentUrl != null ? cc.success : cc.primary).withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (uploading)
                                SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: cc.primary))
                              else
                                Icon(attachmentUrl != null ? Icons.check_circle_rounded : Icons.attach_file_rounded, size: 17, color: attachmentUrl != null ? cc.success : cc.primary),
                              const SizedBox(width: 6),
                              Text(
                                uploading ? 'در حال آپلود پیوست...' : (attachmentUrl != null ? 'فایل پیوست شد (تغییر)' : 'افزودن تصویر یا فایل پیوست'),
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: attachmentUrl != null ? cc.success : cc.primary),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: cc.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: cc.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.notifications_active_rounded, size: 14, color: cc.primary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'تیکت با امکان پاسخ کاربر و اعلان فوری ارسال می‌شود.',
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, color: cc.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 15),

                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: cc.textPrimary,
                                backgroundColor: cc.surface,
                                side: BorderSide(color: cc.cardBorder),
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                              ),
                              onPressed: sending ? null : () => Navigator.pop(ctx),
                              child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: cc.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                              ),
                              onPressed: sending
                                  ? null
                                  : () async {
                                      final subj = subjCtrl.text.trim();
                                      final msg = msgCtrl.text.trim();
                                      if (subj.isEmpty || msg.isEmpty) {
                                        karaToast(context, 'موضوع و متن پیام را وارد کنید.', error: true);
                                        return;
                                      }
                                      setS(() => sending = true);
                                      try {
                                        await context.read<AppProvider>().api.post('/api/admin/tickets/create', {
                                          'user_id': widget.userId,
                                          'subject': subj,
                                          'message': msg,
                                          'priority': priority,
                                          if (attachmentUrl != null && attachmentUrl!.isNotEmpty) 'attachment_url': attachmentUrl,
                                        });
                                        if (!ctx.mounted) return;
                                        Navigator.pop(ctx);
                                        if (mounted) karaToast(context, 'تیکت و اعلان فوری برای کاربر ارسال شد.');
                                      } catch (_) {
                                        setS(() => sending = false);
                                        if (mounted) karaToast(context, 'ارسال پیام ناموفق بود.', error: true);
                                      }
                                    },
                              icon: sending
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.send_rounded, size: 18),
                              label: Text(
                                sending ? 'در حال ارسال...' : 'ارسال تیکت و اعلان',
                                style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return ScaleTransition(scale: curved, child: FadeTransition(opacity: anim, child: child));
      },
    );
  }

  Widget _userActionTile(KaraColors c, {required String label, required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _svcStatBox(KaraColors c, String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 13.5, color: color),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.textPrimary),
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9, color: c.textSecondary),
          ),
        ],
      ),
    );
  }

  void _openAdminServiceSheet(Map<String, dynamic> s) {
    final c = KaraColors.of(context);
    final title = faDigits(stripEmojis('${s['title'] ?? s['label'] ?? 'سرویس'}'));
    final uname = '${s['username'] ?? ''}'.trim();
    final subUrl = '${s['sub_url'] ?? ''}'.trim();
    final links = ((s['links'] as List?) ?? []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
    final st = '${s['status'] ?? ''}';
    final isActive = st == 'active';
    final gb = int.tryParse('${s['data_gb'] ?? 0}') ?? 0;
    final usedGb = (s['used_gb'] as num?)?.toDouble() ?? 0.0;
    final days = int.tryParse('${s['days'] ?? 0}') ?? 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800, color: c.textPrimary))),
                  KaraChip(label: isActive ? 'فعال' : 'غیرفعال', color: isActive ? c.success : c.danger, filled: true),
                ],
              ),
              const SizedBox(height: 12),
              KaraCard(
                child: Column(
                  children: [
                    if (uname.isNotEmpty) _profileRow(c, 'شناسه / نام کاربری پنل', uname),
                    _profileRow(c, 'حجم مصرف‌شده / کل', '${faDigits(usedGb.toStringAsFixed(2))} از ${gb > 0 ? '${faFormatInt(gb)} GB' : 'نامحدود'}'),
                    _profileRow(c, 'مدت اعتبار', days > 0 ? '${faFormatInt(days)} روز' : '—'),
                    if (s['expires_jalali'] != null) _profileRow(c, 'تاریخ انقضا', faDigits('${s['expires_jalali']}')),
                    if (s['created_jalali'] != null) _profileRow(c, 'تاریخ ثبت', faDigits('${s['created_jalali']}')),
                  ],
                ),
              ),
              if (subUrl.isNotEmpty) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.primary,
                    side: BorderSide(color: c.primary.withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: subUrl));
                    karaToast(context, 'لینک اشتراک (Sub URL) کپی شد.');
                  },
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: const Text('کپی لینک اشتراک (Sub URL)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
                ),
              ],
              if (links.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('کانفیگ‌ها (${faFormatInt(links.length)})', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                const SizedBox(height: 8),
                ...links.asMap().entries.map((e) => InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: e.value));
                        karaToast(context, 'کانفیگ ${faFormatInt(e.key + 1)} کپی شد.');
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.vpn_key_rounded, size: 16, color: c.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                e.value,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(fontFamily: 'Poppins', fontSize: 10.5, color: c.textSecondary),
                              ),
                            ),
                            Icon(Icons.copy_rounded, size: 15, color: c.primary),
                          ],
                        ),
                      ),
                    )),
              ],
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isActive ? c.danger : c.success,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  _toggleAdminService(s, !isActive);
                },
                icon: Icon(isActive ? Icons.block_rounded : Icons.check_circle_rounded, size: 18),
                label: Text(
                  isActive ? 'قطع کانفیگ و غیرفعال‌سازی در پنل' : 'فعال‌سازی مجدد در پنل',
                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleAdminService(Map<String, dynamic> s, bool activate) async {
    final sid = int.tryParse('${s['id'] ?? 0}') ?? 0;
    if (sid == 0) return;
    final res = await _showServiceToggleDialog(context, service: s, activate: activate);
    if (res == null || !mounted) return;
    try {
      final resp = await context.read<AppProvider>().api.post(
        '/api/admin/services/$sid/toggle',
        {'active': activate, if (!activate && res.isNotEmpty) 'reason': res},
      );
      if (!mounted) return;
      karaToast(context, '${resp['message'] ?? (activate ? 'سرویس فعال شد.' : 'سرویس غیرفعال و روی پنل قطع شد.')}');
      widget.onStatusChanged();
      await _load();
    } catch (e) {
      if (!mounted) return;
      karaToast(context, e is KaraApiException ? e.message : 'تغییر وضعیت سرویس ناموفق بود.', error: true);
    }
  }

  Widget _profileRow(KaraColors c, String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.left,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.bold, color: valueColor ?? c.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================================
// 3. VPN plans
// =====================================================================================

class _PlansTab extends StatefulWidget {
  const _PlansTab();

  @override
  State<_PlansTab> createState() => _PlansTabState();
}

class _PlansTabState extends State<_PlansTab> {
  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _panels = [];
  bool _loading = true;
  bool _vpnEnabled = true;
  int _subTab = 0; // 0: پلن‌های فروش, 1: مدیریت پنل‌ها, 2: وضعیت پنل‌ها
  String _protoFilter = 'all';
  final Map<int, Map<String, dynamic>> _testResults = {};
  final Set<int> _testingIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final api = context.read<AppProvider>().api;
      final results = await Future.wait([
        api.adminPlans(),
        api.get('/api/admin/vpn/panels'),
      ]);
      if (!mounted) return;
      setState(() {
        _plans = _list(results[0]['items'] ?? results[0]['plans']);
        _vpnEnabled = results[0]['vpn_enabled'] != false;
        _panels = _list(results[1]['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleVpnSales(bool v) async {
    setState(() => _vpnEnabled = v);
    context.read<AppProvider>().setVpnEnabled(v);
    try {
      await context.read<AppProvider>().api.post('/api/admin/vpn/settings', {'vpn_enabled': v});
      if (!mounted) return;
      karaToast(context, v ? 'فروش قندشکن فعال شد.' : 'فروش قندشکن متوقف و از بخش کاربران پنهان شد.');
    } catch (_) {
      if (mounted) {
        setState(() => _vpnEnabled = !v);
        context.read<AppProvider>().setVpnEnabled(!v);
        karaToast(context, 'تغییر وضعیت فروش ناموفق بود.', error: true);
      }
    }
  }

  Future<void> _editPlan(Map<String, dynamic>? plan) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlanSheet(plan: plan, panels: _panels),
    );
    if (saved == true) _load();
  }

  Future<void> _deletePlan(Map<String, dynamic> plan) async {
    final id = int.tryParse('${plan['id']}') ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KaraColors.of(ctx).card,
        title: const Text('حذف پلن', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
        content: Text(
          'پلن «${stripEmojis('${plan['name'] ?? ''}')}» از فهرست خرید کاربران حذف می‌شود.',
          style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, height: 1.7),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('حذف', style: TextStyle(color: KaraColors.of(ctx).danger, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.adminDeletePlan(id);
      if (!mounted) return;
      setState(() => _plans.removeWhere((p) => '${p['id']}' == '$id'));
      karaToast(context, 'پلن حذف شد.');
      _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف پلن ناموفق بود.', error: true);
    }
  }

  Future<void> _editPanel(Map<String, dynamic>? panel) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _VpnPanelSheet(panel: panel),
    );
    if (saved == true) _load();
  }

  Future<void> _deletePanel(Map<String, dynamic> panel) async {
    final id = int.tryParse('${panel['id']}') ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KaraColors.of(ctx).card,
        title: const Text('حذف پنل', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
        content: Text('پنل «${panel['name'] ?? ''}» حذف شود؟', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('حذف', style: TextStyle(color: KaraColors.of(ctx).danger))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.post('/api/admin/vpn/panels/$id/delete', const {});
      if (!mounted) return;
      setState(() => _panels.removeWhere((p) => '${p['id']}' == '$id'));
      karaToast(context, 'پنل حذف شد.');
      _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف پنل ناموفق بود.', error: true);
    }
  }

  Future<void> _testPanel(int id) async {
    setState(() => _testingIds.add(id));
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/vpn/panels/$id/test', const {});
      if (!mounted) return;
      setState(() => _testResults[id] = res);
    } catch (e) {
      if (mounted) setState(() => _testResults[id] = {'ok': false, 'error': '$e'});
    } finally {
      if (mounted) setState(() => _testingIds.remove(id));
    }
  }

  String _panelTypeLabel(String t) {
    switch (t.toLowerCase()) {
      case 'nova':
        return 'Nova (نوا)';
      case 'xui':
        return 'ثنایی (3x-ui)';
      case 'marzban':
        return 'مرزبان (Marzban)';
      case 'pasarguard':
        return 'پاسارگارد (Pasarguard)';
      default:
        return t.toUpperCase();
    }
  }

  String _panelNameById(dynamic pid) {
    if (pid == null) return 'تعیین‌نشده';
    for (final pnl in _panels) {
      if ('${pnl['id']}' == '$pid') return '${pnl['name'] ?? ''}';
    }
    return 'پنل #${faDigits('$pid')}';
  }

  String _planPrimaryProto(Map<String, dynamic> p) {
    final protos = (p['protocols'] as List?)?.map((e) => '$e'.toLowerCase()).toList() ?? [];
    final cat = '${p['category'] ?? ''}'.toLowerCase();
    final combined = '${protos.join(' ')} $cat';
    if (combined.contains('wireguard') || combined.contains('وایرگارد')) return 'wireguard';
    if (combined.contains('openvpn') || combined.contains('اوپن')) return 'openvpn';
    return 'v2ray';
  }

  ({IconData icon, Color color}) _protoVisual(String proto, KaraColors c) {
    switch (proto) {
      case 'wireguard':
        return (icon: Icons.vpn_key_rounded, color: const Color(0xFF0EA5E9));
      case 'openvpn':
        return (icon: Icons.lock_rounded, color: const Color(0xFF10B981));
      default:
        return (icon: Icons.shield_rounded, color: c.primary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final presentProtos = <String>{for (final p in _plans) _planPrimaryProto(p)};
    final protoTabs = <({String id, String label, IconData icon})>[
      (id: 'all', label: 'همه', icon: Icons.grid_view_rounded),
      if (presentProtos.contains('v2ray'))
        (id: 'v2ray', label: 'V2Ray', icon: Icons.shield_rounded),
      if (presentProtos.contains('wireguard'))
        (id: 'wireguard', label: 'WireGuard', icon: Icons.vpn_key_rounded),
      if (presentProtos.contains('openvpn'))
        (id: 'openvpn', label: 'OpenVPN', icon: Icons.lock_rounded),
    ];
    final activeProtoId = protoTabs.any((t) => t.id == _protoFilter) ? _protoFilter : 'all';
    final activeProtoIdx = protoTabs.indexWhere((t) => t.id == activeProtoId).clamp(0, protoTabs.length - 1);

    final filteredPlans = activeProtoId == 'all'
        ? _plans
        : _plans.where((p) => _planPrimaryProto(p) == activeProtoId).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: _subTab == 2
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _subTab == 0 ? _editPlan(null) : _editPanel(null),
              backgroundColor: c.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: Text(_subTab == 0 ? 'پلن جدید' : 'اتصال پنل جدید', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: KaraCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: (_vpnEnabled ? c.success : c.danger).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _vpnEnabled ? Icons.shield_rounded : Icons.pause_circle_outline_rounded,
                      size: 18,
                      color: _vpnEnabled ? c.success : c.danger,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('فروش بخش قندشکن', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                        Text(
                          _vpnEnabled ? 'فعال برای خرید و تمدید کاربران' : 'متوقف (فقط سرویس‌های قبلی نمایش داده می‌شوند)',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _vpnEnabled,
                    activeColor: c.primary,
                    onChanged: _toggleVpnSales,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Container(
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.cardBorder),
                boxShadow: c.shadow,
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  const items = [
                    (idx: 0, label: 'پلن‌های فروش', icon: Icons.shield_rounded),
                    (idx: 1, label: 'مدیریت پنل‌ها', icon: Icons.dns_rounded),
                    (idx: 2, label: 'وضعیت پنل‌ها', icon: Icons.monitor_heart_rounded),
                  ];
                  final tabW = box.maxWidth / items.length;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        top: 0,
                        bottom: 0,
                        right: _subTab * tabW,
                        width: tabW,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: c.primaryGradient,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: c.primary.withValues(alpha: 0.30),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final item in items)
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => setState(() => _subTab = item.idx),
                                child: Center(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      AnimatedScale(
                                        scale: _subTab == item.idx ? 1.08 : 1.0,
                                        duration: const Duration(milliseconds: 200),
                                        child: Icon(
                                          item.icon,
                                          size: 15,
                                          color: _subTab == item.idx ? Colors.white : c.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: AnimatedDefaultTextStyle(
                                          duration: const Duration(milliseconds: 200),
                                          style: TextStyle(
                                            fontFamily: 'Poppins',
                                            fontFamilyFallback: const ['Shabnam'],
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: _subTab == item.idx ? Colors.white : c.textSecondary,
                                          ),
                                          child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          if (_subTab == 0 && protoTabs.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Container(
                height: 40,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: c.cardBorder),
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final segW = box.maxWidth / protoTabs.length;
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          top: 0,
                          bottom: 0,
                          right: activeProtoIdx * segW,
                          width: segW,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: c.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.primary.withValues(alpha: 0.35)),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (final pf in protoTabs)
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() => _protoFilter = pf.id),
                                  child: Center(
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          pf.icon,
                                          size: 13.5,
                                          color: activeProtoId == pf.id ? c.primary : c.textSecondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            pf.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Poppins',
                                              fontFamilyFallback: const ['Shabnam'],
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: activeProtoId == pf.id ? c.primary : c.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: c.primary))
                : RefreshIndicator(
                    onRefresh: _load,
                    color: c.primary,
                    child: _subTab == 0
                        ? (filteredPlans.isEmpty
                            ? const KaraEmpty(icon: Icons.shield_outlined, title: 'پلنی ثبت نشده است', message: 'با دکمه «پلن جدید» اولین پلن را بسازید.')
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                                itemCount: filteredPlans.length,
                                itemBuilder: (context, i) {
                                  final p = filteredPlans[i];
                                  final active = p['is_active'] != false;
                                  final proto = _planPrimaryProto(p);
                                  final vis = _protoVisual(proto, c);
                                  final iconColor = active ? vis.color : c.textSecondary;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: KaraCard(
                                      onTap: () => _editPlan(p),
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(9),
                                            decoration: BoxDecoration(
                                              color: iconColor.withValues(alpha: 0.13),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Icon(vis.icon, size: 18, color: iconColor),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  faDigits(stripEmojis('${p['name'] ?? p['title'] ?? ''}')),
                                                  style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                                ),
                                                Text(
                                                  '${faDigits('${p['traffic'] ?? ''}')} • ${faFormatInt(num.tryParse('${p['days'] ?? 0}') ?? 0)} روز • پنل: ${_panelNameById(p['panel_id'])}',
                                                  style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                                ),
                                                Text(
                                                  '${faFormatInt(num.tryParse('${p['price'] ?? 0}') ?? 0)} تومان',
                                                  style: TextStyle(color: c.primary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: () => _deletePlan(p),
                                            icon: Icon(Icons.delete_outline_rounded, color: c.danger, size: 20),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ))
                        : _subTab == 1
                            ? (_panels.isEmpty
                                ? const KaraEmpty(icon: Icons.hub_outlined, title: 'پنلی متصل نیست', message: 'پنل Nova، ثنایی (3x-ui)، مرزبان یا پاسارگارد را متصل کنید.')
                                : ListView.builder(
                                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                                    itemCount: _panels.length,
                                    itemBuilder: (context, i) {
                                      final pnl = _panels[i];
                                      final active = pnl['is_active'] != false;
                                      final online = pnl['online'] == true;
                                      final uri = Uri.tryParse('${pnl['base_url'] ?? ''}');
                                      final host = uri?.host ?? '${pnl['base_url'] ?? ''}';
                                      final port = (uri != null && uri.hasPort) ? '${uri.port}' : (uri?.scheme == 'https' ? '443' : '80');
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: KaraCard(
                                          onTap: () => _editPanel(pnl),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  _panelBadge('${pnl['type'] ?? ''}', size: 38),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          '${pnl['name'] ?? ''}',
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                                        ),
                                                        Text(
                                                          _panelTypeLabel('${pnl['type'] ?? ''}'),
                                                          style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  KaraChip(
                                                    label: online ? 'آنلاین' : 'آفلاین',
                                                    color: online ? c.success : c.danger,
                                                    filled: true,
                                                  ),
                                                  IconButton(
                                                    onPressed: () => _deletePanel(pnl),
                                                    icon: Icon(Icons.delete_outline_rounded, color: c.danger, size: 20),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 10),
                                              Container(
                                                padding: const EdgeInsets.all(10),
                                                decoration: BoxDecoration(
                                                  color: c.bg,
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(color: c.cardBorder),
                                                ),
                                                child: Column(
                                                  children: [
                                                    _InfoRow(label: 'دامنه / سرور', value: host),
                                                    _InfoRow(label: 'پورت', value: faDigits(port)),
                                                    _InfoRow(label: 'اکانت‌های متصل', value: faFormatInt(num.tryParse('${pnl['services_count'] ?? 0}') ?? 0)),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ))
                            : (_panels.isEmpty
                                ? const KaraEmpty(icon: Icons.monitor_heart_outlined, title: 'پنلی ثبت نشده', message: 'ابتدا از تب «مدیریت پنل‌ها» یک پنل اضافه کنید.')
                                : ListView.builder(
                                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                                    itemCount: _panels.length,
                                    itemBuilder: (context, i) {
                                      final pnl = _panels[i];
                                      final id = int.tryParse('${pnl['id']}') ?? 0;
                                      final testing = _testingIds.contains(id);
                                      final test = _testResults[id];
                                      final online = test != null ? (test['ok'] == true) : (pnl['online'] == true);
                                      final uri = Uri.tryParse('${pnl['base_url'] ?? ''}');
                                      final host = uri?.host ?? '${pnl['base_url'] ?? ''}';
                                      final port = (uri != null && uri.hasPort) ? '${uri.port}' : (uri?.scheme == 'https' ? '443' : '80');
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: KaraCard(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  _panelBadge('${pnl['type'] ?? ''}', size: 36),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          '${pnl['name'] ?? ''}',
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                                                        ),
                                                        Text(
                                                          _panelTypeLabel('${pnl['type'] ?? ''}'),
                                                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  KaraChip(
                                                    label: online ? 'آنلاین' : 'آفلاین',
                                                    color: online ? c.success : c.danger,
                                                    filled: true,
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 10),
                                              Container(
                                                padding: const EdgeInsets.all(10),
                                                decoration: BoxDecoration(
                                                  color: c.bg,
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(color: c.cardBorder),
                                                ),
                                                child: Column(
                                                  children: [
                                                    _InfoRow(label: 'دامنه', value: host),
                                                    _InfoRow(label: 'پورت', value: faDigits(port)),
                                                    _InfoRow(label: 'سرویس‌های فعال', value: faFormatInt(num.tryParse('${pnl['services_count'] ?? 0}') ?? 0)),
                                                  ],
                                                ),
                                              ),
                                              if (test != null) ...[
                                                const SizedBox(height: 10),
                                                Container(
                                                  width: double.infinity,
                                                  padding: const EdgeInsets.all(12),
                                                  decoration: BoxDecoration(
                                                    color: (test['ok'] == true ? c.success : c.danger).withValues(alpha: 0.08),
                                                    borderRadius: BorderRadius.circular(14),
                                                    border: Border.all(color: (test['ok'] == true ? c.success : c.danger).withValues(alpha: 0.30)),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          Icon(
                                                            test['ok'] == true ? Icons.check_circle_rounded : Icons.error_rounded,
                                                            size: 16,
                                                            color: test['ok'] == true ? c.success : c.danger,
                                                          ),
                                                          const SizedBox(width: 6),
                                                          Expanded(
                                                            child: Text(
                                                              test['ok'] == true
                                                                  ? 'اتصال برقرار است (${faFormatInt(num.tryParse('${test['latency_ms'] ?? 0}') ?? 0)} میلی‌ثانیه)'
                                                                  : 'خطای اتصال: ${test['error'] ?? 'ناموفق'}',
                                                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: test['ok'] == true ? c.success : c.danger),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      if (test['ok'] == true && test['inbounds'] is List && (test['inbounds'] as List).isNotEmpty) ...[
                                                        const SizedBox(height: 10),
                                                        _InboundsWrap(inbounds: test['inbounds'] as List),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ],
                                              const SizedBox(height: 10),
                                              SizedBox(
                                                width: double.infinity,
                                                child: KaraGhostButton(
                                                  label: testing ? 'در حال تست...' : 'تست اتصال و همگام‌سازی',
                                                  icon: Icons.bolt_rounded,
                                                  color: c.primary,
                                                  onPressed: testing ? null : () => _testPanel(id),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  )),
                  ),
          ),
        ],
      ),
    );
  }
}

class _VpnPanelSheet extends StatefulWidget {
  final Map<String, dynamic>? panel;
  const _VpnPanelSheet({this.panel});

  @override
  State<_VpnPanelSheet> createState() => _VpnPanelSheetState();
}

class _VpnPanelSheetState extends State<_VpnPanelSheet> {
  late final _name = TextEditingController(text: '${widget.panel?['name'] ?? ''}');
  late final _hostCtrl = TextEditingController();
  late final _portCtrl = TextEditingController();
  late final _pathCtrl = TextEditingController();
  late final _user = TextEditingController(text: '${widget.panel?['username'] ?? ''}');
  final _pass = TextEditingController();
  final _apiToken = TextEditingController();
  late final _subUrl = TextEditingController(text: '${widget.panel?['sub_url'] ?? ''}');
  late String _type = '${widget.panel?['type'] ?? 'marzban'}';
  late bool _active = widget.panel?['is_active'] != false;
  bool _saving = false;
  bool _testing = false;
  Map<String, dynamic>? _testOut;

  @override
  void initState() {
    super.initState();
    final raw = '${widget.panel?['base_url'] ?? ''}'.trim();
    final uri = Uri.tryParse(raw);
    if (uri != null && uri.host.isNotEmpty) {
      _hostCtrl.text = '${uri.scheme.isNotEmpty ? uri.scheme : 'https'}://${uri.host}';
      _portCtrl.text = uri.hasPort ? '${uri.port}' : (uri.scheme == 'https' ? '443' : '80');
      _pathCtrl.text = uri.path == '/' ? '' : uri.path;
    } else {
      _hostCtrl.text = raw;
    }
  }

  String _assembleBaseUrl() {
    var host = _hostCtrl.text.trim().replaceAll(RegExp(r'/+$'), '');
    if (host.isNotEmpty && !host.startsWith('http://') && !host.startsWith('https://')) {
      host = 'https://$host';
    }
    final port = _portCtrl.text.trim();
    var path = _pathCtrl.text.trim().replaceAll(RegExp(r'/+$'), '');
    if (path.isNotEmpty && !path.startsWith('/')) path = '/$path';
    if (port.isNotEmpty) {
      return '$host:$port$path';
    }
    return '$host$path';
  }

  @override
  void dispose() {
    _name.dispose();
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _pathCtrl.dispose();
    _user.dispose();
    _pass.dispose();
    _apiToken.dispose();
    _subUrl.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() { _testing = true; _testOut = null; });
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/vpn/panels/test-raw', {
        if (widget.panel != null) 'id': widget.panel!['id'],
        'name': _name.text.trim(),
        'type': _type,
        'base_url': _assembleBaseUrl(),
        'username': _user.text.trim(),
        if (_pass.text.isNotEmpty) 'password': _pass.text,
        if (_apiToken.text.trim().isNotEmpty) 'api_token': _apiToken.text.trim(),
        'sub_url': _subUrl.text.trim(),
      });
      if (mounted) setState(() => _testOut = res);
    } catch (e) {
      if (mounted) setState(() => _testOut = {'ok': false, 'error': _extractError(e)});
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    final baseUrl = _assembleBaseUrl();
    if (_name.text.trim().isEmpty || baseUrl.isEmpty || _user.text.trim().isEmpty) {
      karaToast(context, 'نام، دامنه و نام کاربری پنل الزامی است.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/vpn/panels', {
        if (widget.panel != null) 'id': widget.panel!['id'],
        'name': _name.text.trim(),
        'type': _type,
        'base_url': baseUrl,
        'username': _user.text.trim(),
        if (_pass.text.isNotEmpty) 'password': _pass.text,
        if (_apiToken.text.trim().isNotEmpty) 'api_token': _apiToken.text.trim(),
        'sub_url': _subUrl.text.trim(),
        'is_active': _active,
      });
      if (!mounted) return;
      karaToast(context, 'پنل ذخیره شد.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        karaToast(context, 'ذخیره پنل ناموفق بود: ${_extractError(e)}', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.panel == null ? 'اتصال پنل VPN جدید' : 'ویرایش پنل VPN',
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w800, color: c.textPrimary),
              ),
              const SizedBox(height: 14),
              _AnimatedSelectCard<String>(
                label: 'نوع پنل',
                value: _type,
                icon: Icons.dns_rounded,
                leadingBuilder: (v) => _panelBadge(v, size: 34),
                options: const [
                  (value: 'nova', label: 'Nova (نوا)', subtitle: 'پنل پرسرعت و هوشمند'),
                  (value: 'xui', label: 'ثنایی (3x-ui)', subtitle: 'Xray 3x-ui پنل'),
                  (value: 'marzban', label: 'مرزبان (Marzban)', subtitle: 'پنل استاندارد مرزبان'),
                  (value: 'pasarguard', label: 'پاسارگارد (Pasarguard)', subtitle: 'پنل پاسارگارد'),
                ],
                onChanged: (v) => setState(() => _type = v),
              ),
              const SizedBox(height: 10),
              TextField(controller: _name, decoration: const InputDecoration(labelText: 'نام نمایشی پنل', floatingLabelBehavior: FloatingLabelBehavior.always)),
              const SizedBox(height: 10),
              TextField(
                controller: _hostCtrl,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: c.textPrimary),
                decoration: const InputDecoration(labelText: 'دامنه یا IP پنل', hintText: 'https://panel.domain.com'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: _portCtrl,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.left,
                      keyboardType: TextInputType.number,
                      style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: c.textPrimary),
                      decoration: const InputDecoration(labelText: 'پورت', hintText: '2053'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _pathCtrl,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.left,
                      style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: c.textPrimary),
                      decoration: const InputDecoration(labelText: 'مسیر وب (اختیاری)', hintText: '/subpath'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(controller: _user, decoration: const InputDecoration(labelText: 'نام کاربری پنل')),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _pass,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: 'رمز عبور پنل',
                        hintText: widget.panel != null ? 'برای تغییر بنویسید' : null,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _apiToken,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: c.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'کلید API پنل (اختیاری)',
                  hintText: 'در صورت نیاز پنل به توکن API',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _subUrl,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: c.textPrimary),
                decoration: const InputDecoration(labelText: 'آدرس ساب (اختیاری)'),
              ),
              const SizedBox(height: 12),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: (_active ? c.success : const Color(0xFFF59E0B)).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: (_active ? c.success : const Color(0xFFF59E0B)).withValues(alpha: 0.35),
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _active = !_active),
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: (_active ? c.success : const Color(0xFFF59E0B)).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          _active ? Icons.bolt_rounded : Icons.support_agent_rounded,
                          color: _active ? c.success : const Color(0xFFF59E0B),
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _active ? 'تحویل خودکار فعال' : 'تحویل دستی (پنل غیرفعال)',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontFamilyFallback: const ['Shabnam'],
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: _active ? c.success : const Color(0xFFD97706),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _active
                                  ? 'کانفیگ بلافاصله پس از خرید از این پنل صادر می‌شود'
                                  : 'سفارش برای تحویل دستی به ادمین ارسال می‌شود',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontFamilyFallback: const ['Shabnam'],
                                fontSize: 10.5,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Switch(
                        value: _active,
                        activeColor: c.success,
                        inactiveThumbColor: const Color(0xFFF59E0B),
                        inactiveTrackColor: const Color(0xFFF59E0B).withValues(alpha: 0.25),
                        onChanged: (v) => setState(() => _active = v),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_testOut != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (_testOut!['ok'] == true ? c.success : c.danger).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: (_testOut!['ok'] == true ? c.success : c.danger).withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _testOut!['ok'] == true ? Icons.check_circle_rounded : Icons.error_rounded,
                            size: 16,
                            color: _testOut!['ok'] == true ? c.success : c.danger,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _testOut!['ok'] == true
                                  ? 'اتصال موفق (${faFormatInt(num.tryParse('${_testOut!['latency_ms'] ?? 0}') ?? 0)} میلی‌ثانیه)'
                                  : 'خطا: ${_testOut!['error'] ?? 'اتصال برقرار نشد'}',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: _testOut!['ok'] == true ? c.success : c.danger),
                            ),
                          ),
                        ],
                      ),
                      if (_testOut!['ok'] == true && _testOut!['inbounds'] is List && (_testOut!['inbounds'] as List).isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _InboundsWrap(inbounds: _testOut!['inbounds'] as List),
                      ],
                    ],
                  ),
                ),
              ],
              Row(
                children: [
                  Expanded(
                    child: KaraGhostButton(
                      label: _testing ? 'در حال تست...' : 'تست اتصال',
                      icon: Icons.bolt_rounded,
                      color: c.success,
                      onPressed: _testing ? null : _test,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KaraPrimaryButton(
                      label: _saving ? 'در حال ذخیره...' : 'ذخیره پنل',
                      icon: Icons.save_rounded,
                      loading: _saving,
                      onPressed: _saving ? null : _save,
                    ),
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

class _PlanSheet extends StatefulWidget {
  final Map<String, dynamic>? plan;
  final List<Map<String, dynamic>> panels;
  const _PlanSheet({this.plan, required this.panels});

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late final _name = TextEditingController(text: '${widget.plan?['name'] ?? widget.plan?['title'] ?? ''}');
  late final _price = TextEditingController(
    text: widget.plan?['price'] != null ? faFormatInt(num.tryParse('${widget.plan?['price']}') ?? 0) : '',
  );
  late final _dataGb = TextEditingController(text: '${widget.plan?['data_gb'] ?? 0}');
  late final _days = TextEditingController(text: '${widget.plan?['days'] ?? 30}');
  late final _users = TextEditingController(text: '${widget.plan?['user_limit'] ?? 1}');
  late final _description = TextEditingController(text: '${widget.plan?['description'] ?? ''}');
  late int? _panelId = int.tryParse('${widget.plan?['panel_id'] ?? ''}');
  late final _protocols = <String>{
    ...((widget.plan?['protocols'] as List?)?.map((e) => '$e'.toLowerCase()).toList() ??
        const <String>[])
  };
  List<Map<String, dynamic>> _inbounds = [];
  bool _loadingInbounds = false;
  bool _saving = false;

  String _inboundFamily(Map<String, dynamic> ib) {
    final proto = '${ib['protocol'] ?? ''}'.toLowerCase();
    final name = '${ib['name'] ?? ''}'.toLowerCase();
    if (proto.contains('wireguard') || name.contains('wireguard') || name.contains('وایرگارد')) return 'wireguard';
    if (proto.contains('openvpn') || name.contains('openvpn') || name.contains('اوپن')) return 'openvpn';
    return 'v2ray';
  }

  List<String> _inboundsForSelectedProtocols() {
    if (_inbounds.isEmpty || _protocols.isEmpty) return const [];
    return _inbounds
        .where((ib) => _protocols.contains(_inboundFamily(ib)))
        .map((ib) => '${ib['name'] ?? ''}')
        .where((n) => n.isNotEmpty)
        .toList();
  }

  @override
  void initState() {
    super.initState();
    if (_panelId != null) {
      _fetchInbounds(_panelId!);
    }
  }

  Future<void> _fetchInbounds(int panelId) async {
    setState(() {
      _loadingInbounds = true;
      _inbounds = [];
    });
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/vpn/panels/$panelId/inbounds');
      if (!mounted) return;
      final fetched = _list(res['items']);
      final activeFamilies = fetched.map(_inboundFamily).toSet();
      setState(() {
        _inbounds = fetched;
        _protocols.removeWhere((p) => !activeFamilies.contains(p));
        if (_protocols.isEmpty && activeFamilies.length == 1) {
          _protocols.add(activeFamilies.first);
        }
        _loadingInbounds = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingInbounds = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _dataGb.dispose();
    _days.dispose();
    _users.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      karaToast(context, 'نام پلن را وارد کنید.', error: true);
      return;
    }
    if (_protocols.isEmpty) {
      karaToast(context, 'حداقل یک پروتکل تحویل انتخاب کنید.', error: true);
      return;
    }
    final autoInbounds = _inboundsForSelectedProtocols();
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.adminSavePlan({
        if (widget.plan != null) 'id': widget.plan!['id'],
        'name': _name.text.trim(),
        'price': int.tryParse(_SettingsTabState._asciiDigits(_price.text).replaceAll(RegExp(r'[^0-9]'), '')) ?? 0,
        'data_gb': int.tryParse(_SettingsTabState._asciiDigits(_dataGb.text).replaceAll(RegExp(r'[^0-9]'), '')) ?? 0,
        'days': int.tryParse(_SettingsTabState._asciiDigits(_days.text).replaceAll(RegExp(r'[^0-9]'), '')) ?? 0,
        'user_limit': int.tryParse(_SettingsTabState._asciiDigits(_users.text).replaceAll(RegExp(r'[^0-9]'), '')) ?? 0,
        'description': _description.text.trim(),
        'protocols': _protocols.toList(),
        if (_panelId != null) 'panel_id': _panelId,
        if (autoInbounds.isNotEmpty) 'specs': {'inbound_names': autoInbounds},
        'is_active': true,
      });
      if (!mounted) return;
      karaToast(context, 'پلن ذخیره شد.');
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      karaToast(context, 'ذخیره پلن ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.plan == null ? 'پلن جدید' : 'ویرایش پلن',
                style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _name,
                style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                decoration: const InputDecoration(labelText: 'نام پلن'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _price,
                      keyboardType: TextInputType.number,
                      inputFormatters: [_PersianCommaFormatter()],
                      style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      decoration: const InputDecoration(labelText: 'قیمت (تومان)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _dataGb,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      decoration: const InputDecoration(labelText: 'حجم (گیگ)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _days,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      decoration: const InputDecoration(labelText: 'مدت (روز)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _users,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      decoration: const InputDecoration(labelText: 'تعداد دستگاه'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                maxLines: 3,
                style: TextStyle(color: c.textPrimary, fontSize: 14, height: 1.7, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                decoration: const InputDecoration(labelText: 'توضیحات'),
              ),
              const SizedBox(height: 12),
              if (widget.panels.isNotEmpty) ...[
                _AnimatedSelectCard<int?>(
                  label: 'اتصال به پنل VPN',
                  value: widget.panels.any((p) => p['id'] == _panelId) ? _panelId : null,
                  icon: Icons.dns_rounded,
                  options: [
                    const (value: null, label: 'بدون پنل (پیش‌فرض دسته)', subtitle: 'انتخاب خودکار بر اساس دسته'),
                    ...widget.panels.map((p) => (
                          value: int.tryParse('${p['id']}'),
                          label: '${p['name']}',
                          subtitle: '${p['type']}'.toUpperCase(),
                        )),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _panelId = v;
                      _inbounds = [];
                    });
                    if (v != null) _fetchInbounds(v);
                  },
                ),
                const SizedBox(height: 12),
                if (_loadingInbounds)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.primary)),
                        const SizedBox(width: 8),
                        Text('در حال شناسایی پروتکل‌های پنل...', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
                      ],
                    ),
                  ),
              ],
              Text(
                'انتخاب پروتکل تحویل',
                style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
              ),
              const SizedBox(height: 8),
              Builder(builder: (_) {
                final allProtos = [
                  (id: 'v2ray', label: 'V2Ray', icon: Icons.shield_rounded, color: c.primary),
                  (id: 'wireguard', label: 'WireGuard', icon: Icons.vpn_key_rounded, color: const Color(0xFF0EA5E9)),
                  (id: 'openvpn', label: 'OpenVPN', icon: Icons.lock_rounded, color: const Color(0xFF10B981)),
                ];
                if (widget.panels.isNotEmpty && _panelId == null) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.radar_rounded, size: 19, color: c.primary.withValues(alpha: 0.8)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'ابتدا پنل VPN را انتخاب کنید تا اینباندها و پروتکل‌های فعال آن به‌صورت خودکار شناسایی شوند.',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontFamilyFallback: const ['Shabnam'],
                              fontSize: 11.5,
                              height: 1.55,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                if (_loadingInbounds) {
                  return const SizedBox.shrink();
                }
                final activeProtos = _panelId != null
                    ? allProtos.where((p) => _inbounds.any((ib) => _inboundFamily(ib) == p.id)).toList()
                    : allProtos;
                if (_panelId != null && activeProtos.isEmpty) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    decoration: BoxDecoration(
                      color: c.warning.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.warning.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, size: 19, color: c.warning),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'اینباند فعالی روی این پنل شناسایی نشد.',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontFamilyFallback: const ['Shabnam'],
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: c.warning,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _fetchInbounds(_panelId!),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'تلاش مجدد',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontFamilyFallback: const ['Shabnam'],
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: c.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                final selectedInbounds = _inboundsForSelectedProtocols();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < activeProtos.length; i++)
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(left: i < activeProtos.length - 1 ? 8 : 0),
                              child: Builder(builder: (_) {
                                final p = activeProtos[i];
                                final selected = _protocols.contains(p.id);
                                final count = _inbounds.where((ib) => _inboundFamily(ib) == p.id).length;
                                return GestureDetector(
                                  onTap: () => setState(() {
                                    if (selected) {
                                      _protocols.remove(p.id);
                                    } else {
                                      _protocols.add(p.id);
                                    }
                                  }),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutCubic,
                                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                    decoration: BoxDecoration(
                                      color: selected ? p.color.withValues(alpha: 0.13) : c.card,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: selected ? p.color : c.cardBorder,
                                        width: selected ? 1.6 : 1,
                                      ),
                                      boxShadow: selected
                                          ? [BoxShadow(color: p.color.withValues(alpha: 0.2), blurRadius: 10, offset: const Offset(0, 3))]
                                          : null,
                                    ),
                                    child: Stack(
                                      children: [
                                        Positioned(
                                          top: 0,
                                          left: 0,
                                          child: AnimatedSwitcher(
                                            duration: const Duration(milliseconds: 180),
                                            child: Icon(
                                              selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                              key: ValueKey(selected),
                                              size: 16,
                                              color: selected ? p.color : c.textSecondary.withValues(alpha: 0.45),
                                            ),
                                          ),
                                        ),
                                        Center(
                                          child: Column(
                                            children: [
                                              const SizedBox(height: 2),
                                              Icon(p.icon, size: 22, color: selected ? p.color : c.textSecondary),
                                              const SizedBox(height: 6),
                                              Text(
                                                p.label,
                                                style: TextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: selected ? p.color : c.textPrimary,
                                                ),
                                              ),
                                              if (_panelId != null && count > 0) ...[
                                                const SizedBox(height: 3),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: p.color.withValues(alpha: 0.12),
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    '${faFormatInt(count)} اینباند فعال',
                                                    style: TextStyle(
                                                      fontFamily: 'Poppins',
                                                      fontFamilyFallback: const ['Shabnam'],
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.w700,
                                                      color: p.color,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                      ],
                    ),
                    if (_panelId != null && selectedInbounds.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: selectedInbounds
                            .map((name) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: c.primary.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: c.primary.withValues(alpha: 0.22)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.check_rounded, size: 12, color: c.primary),
                                      const SizedBox(width: 4),
                                      Text(
                                        name,
                                        textDirection: TextDirection.ltr,
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ))
                            .toList(),
                      ),
                    ],
                  ],
                );
              }),
              const SizedBox(height: 20),
              KaraPrimaryButton(
                label: 'ذخیره پلن',
                icon: Icons.save_rounded,
                loading: _saving,
                expand: true,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _panelBadge(String type, {double size = 36}) {
  final t = type.toLowerCase();
  final (String code, List<Color> colors) = switch (t) {
    'nova' => ('NV', [const Color(0xFFFF6B00), const Color(0xFF8B5CF6)]),
    'xui' => ('3X', [const Color(0xFF06B6D4), const Color(0xFF2563EB)]),
    'marzban' => ('MZ', [const Color(0xFF10B981), const Color(0xFF059669)]),
    'pasarguard' => ('PG', [const Color(0xFF6366F1), const Color(0xFF4F46E5)]),
    _ => ('PN', [const Color(0xFF64748B), const Color(0xFF475569)]),
  };
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
      borderRadius: BorderRadius.circular(size * 0.28),
      boxShadow: [BoxShadow(color: colors.first.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 2))],
    ),
    child: Text(
      code,
      style: TextStyle(
        fontFamily: 'Poppins',
        fontSize: size * 0.34,
        fontWeight: FontWeight.w900,
        color: Colors.white,
        letterSpacing: -0.3,
      ),
    ),
  );
}

class _InboundsWrap extends StatelessWidget {
  final List inbounds;
  const _InboundsWrap({required this.inbounds});

  Color _protoColor(String proto, KaraColors c) {
    switch (proto) {
      case 'VLESS':
        return c.primary;
      case 'WIREGUARD':
        return const Color(0xFF0EA5E9);
      case 'OPENVPN':
        return const Color(0xFF10B981);
      case 'VMESS':
        return const Color(0xFF8B5CF6);
      case 'TROJAN':
        return const Color(0xFFEC4899);
      default:
        return c.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'اینباندهای شناسایی‌شده',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontFamilyFallback: const ['Shabnam'],
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: c.textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: c.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${faFormatInt(inbounds.length)} مورد',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontFamilyFallback: const ['Shabnam'],
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: c.success,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: c.cardBorder),
          for (int i = 0; i < inbounds.length; i++) ...[
            Builder(builder: (_) {
              final ib = inbounds[i];
              final name = ib is Map ? '${ib['name'] ?? ''}' : '$ib';
              final proto = ib is Map ? '${ib['protocol'] ?? ''}'.toUpperCase() : '';
              final port = ib is Map && ib['port'] != null ? '${ib['port']}' : '';
              final pColor = _protoColor(proto, c);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(color: pColor, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontFamilyFallback: const ['Shabnam'],
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      if (proto.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: pColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: pColor.withValues(alpha: 0.25)),
                          ),
                          child: Text(
                            proto,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: pColor,
                            ),
                          ),
                        ),
                      ],
                      if (port.isNotEmpty) ...[
                        const SizedBox(width: 5),
                        Container(
                          constraints: const BoxConstraints(minWidth: 46),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Text(
                            ':$port',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
            if (i < inbounds.length - 1)
              Divider(height: 1, thickness: 1, color: c.cardBorder.withValues(alpha: 0.6)),
          ],
        ],
      ),
    );
  }
}

class _AnimatedSelectCard<T> extends StatefulWidget {
  final String label;
  final T value;
  final IconData icon;
  final Widget Function(T value)? leadingBuilder;
  final List<({T value, String label, String subtitle})> options;
  final ValueChanged<T> onChanged;

  const _AnimatedSelectCard({
    required this.label,
    required this.value,
    required this.icon,
    this.leadingBuilder,
    required this.options,
    required this.onChanged,
  });

  @override
  State<_AnimatedSelectCard<T>> createState() => _AnimatedSelectCardState<T>();
}

class _AnimatedSelectCardState<T> extends State<_AnimatedSelectCard<T>> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final selected = widget.options.firstWhere(
      (o) => o.value == widget.value,
      orElse: () => widget.options.first,
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _open ? c.primary : c.cardBorder, width: _open ? 1.5 : 1),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  if (widget.leadingBuilder != null)
                    widget.leadingBuilder!(widget.value)
                  else
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(widget.icon, size: 18, color: c.primary),
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                        Text(selected.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(Icons.keyboard_arrow_down_rounded, color: c.primary),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: _open
                ? Column(
                    children: [
                      Divider(color: c.cardBorder, height: 1),
                      ...widget.options.map((opt) {
                        final isSel = opt.value == widget.value;
                        return InkWell(
                          onTap: () {
                            widget.onChanged(opt.value);
                            setState(() => _open = false);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            color: isSel ? c.primary.withValues(alpha: 0.10) : Colors.transparent,
                            child: Row(
                              children: [
                                if (widget.leadingBuilder != null) ...[
                                  widget.leadingBuilder!(opt.value),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(opt.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: isSel ? FontWeight.w800 : FontWeight.w600, color: isSel ? c.primary : c.textPrimary)),
                                      if (opt.subtitle.isNotEmpty)
                                        Text(opt.subtitle, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                                    ],
                                  ),
                                ),
                                if (isSel) Icon(Icons.check_circle_rounded, size: 18, color: c.primary),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

// =====================================================================================
// 4. admin tickets
// =====================================================================================

class _AdminTicketsTab extends StatefulWidget {
  const _AdminTicketsTab();

  @override
  State<_AdminTicketsTab> createState() => _AdminTicketsTabState();
}

class _AdminTicketsTabState extends State<_AdminTicketsTab> {
  List<Map<String, dynamic>> _tickets = [];
  bool _loading = true;
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminTickets();
      if (!mounted) return;
      setState(() {
        _tickets = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _statusFa(String st) {
    switch (st.toLowerCase()) {
      case 'open':
        return 'باز';
      case 'answered':
        return 'پاسخ داده شده';
      case 'pending':
      case 'waiting':
        return 'در انتظار پاسخ';
      case 'closed':
        return 'بسته شده';
      default:
        return st.isEmpty ? 'نامشخص' : st;
    }
  }

  Color _statusColor(String st, KaraColors c) {
    switch (st.toLowerCase()) {
      case 'open':
      case 'pending':
      case 'waiting':
        return c.primary;
      case 'answered':
        return c.success;
      default:
        return c.textSecondary;
    }
  }

  void _openTicket(Map<String, dynamic> t) {
    final id = int.tryParse('${t['id']}') ?? 0;
    if (id == 0) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: KaraColors.of(context).card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _TicketDetailSheet(ticketId: id, initial: t, onChanged: _load),
    );
  }

  void _openCreateTicket() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: KaraColors.of(context).card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _CreateTicketSheet(onCreated: _load),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));

    const filters = [
      (id: 'all', label: 'همه'),
      (id: 'open', label: 'باز'),
      (id: 'admin_sent', label: 'ارسالی ادمین'),
      (id: 'answered', label: 'پاسخ‌داده‌شده'),
      (id: 'closed', label: 'بسته'),
    ];
    final items = _statusFilter == 'all'
        ? _tickets
        : (_statusFilter == 'admin_sent'
            ? _tickets.where((t) => t['from_admin'] == true).toList()
            : _tickets.where((t) => '${t['status'] ?? ''}'.toLowerCase() == _statusFilter).toList());

    return Stack(
      children: [
        Column(
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(
                  children: filters.map((f) {
                    final sel = _statusFilter == f.id;
                    final cnt = f.id == 'all'
                        ? _tickets.length
                        : (f.id == 'admin_sent'
                            ? _tickets.where((t) => t['from_admin'] == true).length
                            : _tickets.where((t) => '${t['status'] ?? ''}'.toLowerCase() == f.id).length);
                    return Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(11),
                        onTap: () => setState(() => _statusFilter = f.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                          decoration: BoxDecoration(
                            gradient: sel ? const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFEA580C)]) : null,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                f.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontFamilyFallback: const ['Shabnam'],
                                  fontSize: 9.5,
                                  fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                                  color: sel ? Colors.white : c.textSecondary,
                                ),
                              ),
                              Text(
                                faFormatInt(cnt),
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontFamilyFallback: const ['Shabnam'],
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: sel ? Colors.white70 : c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: items.isEmpty
                  ? const KaraEmpty(
                      icon: Icons.inbox_rounded,
                      title: 'تیکتی در این بخش نیست',
                      message: 'تیکت‌های کاربران و پیام‌های ارسالی ادمین اینجا فهرست می‌شوند.',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      color: c.primary,
                      backgroundColor: c.card,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 92),
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: items.length,
                        itemBuilder: (context, i) {
                          final t = items[i];
                          final st = '${t['status'] ?? ''}';
                          final fromAdmin = t['from_admin'] == true;
                          final isSupportMsg = fromAdmin && st != 'closed';
                          final chipColor = isSupportMsg ? const Color(0xFF0EA5E9) : _statusColor(st, c);
                          final chipLabel = isSupportMsg ? 'پیام پشتیبانی' : _statusFa(st);
                          final karaId = '${t['user_kara_id'] ?? ''}'.trim();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => _openTicket(t),
                              child: KaraCard(
                                borderColor: isSupportMsg ? chipColor.withValues(alpha: 0.35) : c.cardBorder,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          faDigits('${t['code'] ?? ''}'),
                                          style: TextStyle(color: c.primary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                        ),
                                        const SizedBox(width: 8),
                                        KaraChip(
                                          label: chipLabel,
                                          color: chipColor,
                                          filled: true,
                                        ),
                                        const Spacer(),
                                        Text(
                                          faDigits('${t['created_jalali'] ?? ''}'),
                                          style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      faDigits(stripEmojis('${t['subject'] ?? ''}')),
                                      style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                    ),
                                    if ('${t['user_name'] ?? ''}'.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(Icons.person_outline_rounded, size: 13.5, color: c.textSecondary),
                                          const SizedBox(width: 4),
                                          Text(
                                            stripEmojis('${t['user_name']}'),
                                            style: TextStyle(color: c.textSecondary, fontSize: 11, fontWeight: FontWeight.w600, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                          ),
                                          if (karaId.isNotEmpty) ...[
                                            const SizedBox(width: 6),
                                            Directionality(
                                              textDirection: TextDirection.ltr,
                                              child: Text(
                                                karaId,
                                                style: TextStyle(color: c.primary, fontSize: 10.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins'),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                    if ('${t['last_message'] ?? ''}'.isNotEmpty) ...[
                                      const SizedBox(height: 5),
                                      Text(
                                        faDigits(stripEmojis('${t['last_message']}')),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: c.textSecondary, fontSize: 12, height: 1.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                      ),
                                    ],
                                    if (st != 'closed') ...[
                                      const SizedBox(height: 8),
                                      Align(
                                        alignment: AlignmentDirectional.centerEnd,
                                        child: OutlinedButton.icon(
                                          onPressed: () async {
                                            try {
                                              await context.read<AppProvider>().api.post(
                                                '/api/admin/tickets/${t['id']}/status',
                                                {'status': 'closed'},
                                              );
                                              if (!mounted) return;
                                              karaToast(context, 'تیکت بسته شد.');
                                              _load();
                                            } catch (_) {
                                              if (mounted) karaToast(context, 'بستن تیکت ناموفق بود.', error: true);
                                            }
                                          },
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: c.danger,
                                            side: BorderSide(color: c.danger.withValues(alpha: 0.35)),
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                                          ),
                                          icon: const Icon(Icons.lock_outline_rounded, size: 13.5),
                                          label: const Text('بستن تیکت', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700)),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ).animate().fadeIn(delay: (i.clamp(0, 6) * 28).ms, duration: 220.ms).slideY(begin: 0.04, end: 0);
                        },
                      ),
                    ),
            ),
          ],
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFEA580C)]),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF97316).withValues(alpha: 0.42),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: _openCreateTicket,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14, horizontal: 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_comment_rounded, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'ارسال تیکت / پیام جدید به کاربر',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontFamilyFallback: ['Shabnam'],
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.35, end: 0, curve: Curves.easeOutBack),
        ),
      ],
    );
  }
}

class _TicketDetailSheet extends StatefulWidget {
  final int ticketId;
  final Map<String, dynamic> initial;
  final VoidCallback onChanged;

  const _TicketDetailSheet({required this.ticketId, required this.initial, required this.onChanged});

  @override
  State<_TicketDetailSheet> createState() => _TicketDetailSheetState();
}

class _TicketDetailSheetState extends State<_TicketDetailSheet> {
  Map<String, dynamic>? _ticket;
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  final _replyCtrl = TextEditingController();
  String? _attachmentUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await context.read<AppProvider>().api.get('/api/admin/tickets/${widget.ticketId}');
      if (!mounted) return;
      setState(() {
        _ticket = (d['ticket'] as Map?)?.cast<String, dynamic>();
        _messages = _list(d['messages']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAttachment() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (x == null || !mounted) return;
      final res = await context.read<AppProvider>().api.uploadFile('/api/forms/upload', 'file', x.path);
      if (!mounted) return;
      setState(() => _attachmentUrl = '${res['url'] ?? ''}');
      karaToast(context, 'فایل پیوست آماده ارسال شد.');
    } catch (_) {
      if (mounted) karaToast(context, 'آپلود پیوست ناموفق بود.', error: true);
    }
  }

  Future<void> _sendReply() async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty && (_attachmentUrl == null || _attachmentUrl!.isEmpty)) return;
    setState(() => _sending = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/tickets/${widget.ticketId}/reply', {
        'message': text,
        if (_attachmentUrl != null && _attachmentUrl!.isNotEmpty) 'attachment_url': _attachmentUrl,
      });
      if (!mounted) return;
      _replyCtrl.clear();
      _attachmentUrl = null;
      await _load();
      widget.onChanged();
    } catch (_) {
      if (mounted) karaToast(context, 'ارسال پاسخ ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleClose() async {
    final cur = '${(_ticket ?? widget.initial)['status'] ?? ''}'.toLowerCase();
    final next = cur == 'closed' ? 'open' : 'closed';
    try {
      await context.read<AppProvider>().api.post('/api/admin/tickets/${widget.ticketId}/status', {'status': next});
      if (!mounted) return;
      await _load();
      widget.onChanged();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final t = _ticket ?? widget.initial;
    final st = '${t['status'] ?? ''}'.toLowerCase();
    final isClosed = st == 'closed';
    final prio = '${t['priority'] ?? 'normal'}'.toLowerCase();
    final prioMeta = switch (prio) {
      'urgent' || 'critical' => (label: 'فوری', color: const Color(0xFFEF4444), icon: Icons.priority_high_rounded),
      'high' || 'important' => (label: 'اولویت بالا', color: const Color(0xFFF59E0B), icon: Icons.arrow_upward_rounded),
      'low' => (label: 'عادی', color: const Color(0xFF10B981), icon: Icons.arrow_downward_rounded),
      _ => (label: 'معمولی', color: const Color(0xFF0EA5E9), icon: Icons.flag_rounded),
    };
    final isTyping = _replyCtrl.text.trim().isNotEmpty;
    final apiBase = context.read<AppProvider>().api.baseUrl.replaceAll(RegExp(r'/+$'), '');

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, sc) => Column(
        children: [
          // Drag handle
          const SizedBox(height: 8),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)),
          ),
          // Modern Ticket Header Card (shows Priority badge!)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.cardBorder),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: prioMeta.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: prioMeta.color.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(prioMeta.icon, size: 12.5, color: prioMeta.color),
                          const SizedBox(width: 3),
                          Text(prioMeta.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w900, color: prioMeta.color)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (isClosed ? c.textSecondary : c.success).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        isClosed ? 'بسته شده' : 'باز',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: isClosed ? c.textSecondary : c.success),
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(9),
                      onTap: _toggleClose,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                        decoration: BoxDecoration(
                          color: (isClosed ? c.success : c.danger).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: (isClosed ? c.success : c.danger).withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          isClosed ? 'بازگشایی' : 'بستن تیکت',
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: isClosed ? c.success : c.danger),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${faDigits('${t['code'] ?? ''}')} • ${faDigits(stripEmojis('${t['subject'] ?? ''}'))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(13),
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
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.person_rounded, size: 16, color: c.primary),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              stripEmojis('${t['user_name'] ?? ''}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w900, color: c.textPrimary),
                            ),
                          ),
                          if ('${t['user_kara_id'] ?? ''}'.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: '${t['user_kara_id']}'));
                                karaToast(context, 'شناسه کارا کپی شد');
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: c.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(color: c.primary.withValues(alpha: 0.3)),
                                ),
                                child: Text(
                                  '${t['user_kara_id']}',
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 9.8, fontWeight: FontWeight.w800, color: c.primary),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        children: [
                          if ('${t['user_phone'] ?? ''}'.trim().isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: '${t['user_phone']}'));
                                karaToast(context, 'شماره تلفن کپی شد');
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.phone_rounded, size: 12, color: Color(0xFF10B981)),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${t['user_phone']}',
                                      textDirection: TextDirection.ltr,
                                      style: const TextStyle(fontFamily: 'Poppins', fontSize: 9.8, fontWeight: FontWeight.w700, color: Color(0xFF059669)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if ('${t['user_email'] ?? ''}'.trim().isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: '${t['user_email']}'));
                                karaToast(context, 'ایمیل کپی شد');
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0EA5E9).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.email_rounded, size: 12, color: Color(0xFF0EA5E9)),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${t['user_email']}',
                                      textDirection: TextDirection.ltr,
                                      style: const TextStyle(fontFamily: 'Poppins', fontSize: 9.8, fontWeight: FontWeight.w700, color: Color(0xFF0284C7)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if ('${t['created_jalali'] ?? ''}'.trim().isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: c.card,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: c.cardBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.schedule_rounded, size: 12, color: c.textSecondary),
                                  const SizedBox(width: 4),
                                  Text(
                                    faDigits('${t['created_jalali']}'),
                                    textDirection: TextDirection.ltr,
                                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w700, color: c.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Chat Messages Area
          Expanded(
            child: Container(
              color: c.bg,
              child: _loading
                  ? Center(child: CircularProgressIndicator(color: c.primary))
                  : _messages.isEmpty
                      ? Center(
                          child: Text(
                            'پیامی ثبت نشده است.',
                            style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary),
                          ),
                        )
                      : ListView.builder(
                          controller: sc,
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          itemCount: _messages.length + (_sending || isTyping ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (i == _messages.length) {
                              // Smart live typing / sending indicator bubble
                              return Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: c.primary.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: c.primary.withValues(alpha: 0.28)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(strokeWidth: 1.8, color: c.primary),
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        _sending ? 'در حال ارسال پاسخ...' : 'پشتیبانی در حال تایپ...',
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w700, color: c.primary),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                            final m = _messages[i];
                            final isAdmin = '${m['sender'] ?? ''}'.toLowerCase() == 'admin';
                            final rawAtt = '${m['attachment_url'] ?? ''}'.trim();
                            final attUrl = rawAtt.isEmpty
                                ? ''
                                : (rawAtt.startsWith('http') ? rawAtt : '$apiBase${rawAtt.startsWith('/') ? '' : '/'}$rawAtt');

                            return Align(
                              alignment: isAdmin ? Alignment.centerLeft : Alignment.centerRight,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
                                constraints: const BoxConstraints(maxWidth: 292),
                                decoration: BoxDecoration(
                                  gradient: isAdmin
                                      ? const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFF97316)], begin: Alignment.topRight, end: Alignment.bottomLeft)
                                      : null,
                                  color: isAdmin ? null : c.card,
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(16),
                                    topRight: const Radius.circular(16),
                                    bottomRight: Radius.circular(isAdmin ? 16 : 4),
                                    bottomLeft: Radius.circular(isAdmin ? 4 : 16),
                                  ),
                                  border: isAdmin ? null : Border.all(color: c.cardBorder),
                                  boxShadow: [
                                    BoxShadow(
                                      color: isAdmin ? const Color(0xFFFF6B00).withValues(alpha: 0.22) : Colors.black.withValues(alpha: 0.04),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isAdmin ? Icons.support_agent_rounded : Icons.person_rounded,
                                          size: 12.5,
                                          color: isAdmin ? Colors.white.withValues(alpha: 0.9) : c.primary,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          isAdmin ? 'پشتیبانی کارا' : 'کاربر',
                                          style: TextStyle(
                                            fontFamily: 'Shabnam',
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: isAdmin ? Colors.white.withValues(alpha: 0.92) : c.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    if (attUrl.isNotEmpty) ...[
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.network(
                                          attUrl,
                                          height: 140,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Text(
                                            'فایل پیوست',
                                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: isAdmin ? Colors.white : c.primary),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                    ],
                                    Text(
                                      faDigits('${m['text'] ?? ''}'),
                                      style: TextStyle(
                                        fontFamily: 'Shabnam',
                                        fontSize: 12.6,
                                        height: 1.55,
                                        fontWeight: FontWeight.w600,
                                        color: isAdmin ? Colors.white : c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          faDigits('${m['created_jalali'] ?? ''}'),
                                          style: TextStyle(
                                            fontFamily: 'Shabnam',
                                            fontSize: 9.2,
                                            color: isAdmin ? Colors.white.withValues(alpha: 0.78) : c.textSecondary,
                                          ),
                                        ),
                                        if (isAdmin) ...[
                                          const SizedBox(width: 4),
                                          Icon(
                                            m['seen'] == true ? Icons.done_all_rounded : Icons.done_rounded,
                                            size: 13.5,
                                            color: m['seen'] == true
                                                ? const Color(0xFFBAE6FD)
                                                : Colors.white.withValues(alpha: 0.72),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ),

          // Smart Modern Composer Bar
          Container(
            padding: EdgeInsets.fromLTRB(12, 8, 12, MediaQuery.of(context).viewInsets.bottom + 12),
            decoration: BoxDecoration(
              color: c.card,
              border: Border(top: BorderSide(color: c.cardBorder)),
            ),
            child: Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _pickAttachment,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: (_attachmentUrl != null ? c.success : c.surface).withValues(alpha: _attachmentUrl != null ? 0.16 : 1.0),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _attachmentUrl != null ? c.success : c.cardBorder),
                    ),
                    child: Icon(
                      _attachmentUrl != null ? Icons.check_rounded : Icons.attach_file_rounded,
                      color: _attachmentUrl != null ? c.success : c.textSecondary,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _replyCtrl,
                    onChanged: (_) => setState(() {}),
                    minLines: 1,
                    maxLines: 3,
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, color: c.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'پاسخ پشتیبانی را بنویسید...',
                      hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 12, color: c.textSecondary),
                      filled: true,
                      fillColor: c.surface,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.cardBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.cardBorder)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.primary, width: 1.3)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _sending ? null : _sendReply,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: isTyping
                          ? const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFF43F5E)])
                          : LinearGradient(colors: [c.primary, c.primary.withValues(alpha: 0.78)]),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: (isTyping ? const Color(0xFFFF6B00) : c.primary).withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: _sending
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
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

class _CreateTicketSheet extends StatefulWidget {
  final VoidCallback onCreated;
  const _CreateTicketSheet({required this.onCreated});

  @override
  State<_CreateTicketSheet> createState() => _CreateTicketSheetState();
}

class _CreateTicketSheetState extends State<_CreateTicketSheet> {
  List<Map<String, dynamic>> _users = [];
  Map<String, dynamic>? _selectedUser;
  bool _loadingUsers = true;
  bool _showPicker = false;
  String _priority = 'normal';
  final _searchCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  String? _attachmentUrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _subjectCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUsers({String q = ''}) async {
    try {
      final query = q.trim();
      final url = query.isEmpty
          ? '/api/admin/users?page=1&source=app'
          : '/api/admin/users?page=1&source=app&q=${Uri.encodeQueryComponent(query)}';
      final d = await context.read<AppProvider>().api.get(url);
      if (!mounted) return;
      final list = _list(d['items']).where((u) => '${u['source'] ?? ''}' == 'app').toList();
      setState(() {
        _users = list;
        _loadingUsers = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingUsers = false);
    }
  }

  Future<void> _pickAttachment() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (x == null || !mounted) return;
      final res = await context.read<AppProvider>().api.uploadFile('/api/forms/upload', 'file', x.path);
      if (!mounted) return;
      setState(() => _attachmentUrl = '${res['url'] ?? ''}');
      karaToast(context, 'فایل پیوست آپلود شد.');
    } catch (_) {
      if (mounted) karaToast(context, 'آپلود ناموفق بود.', error: true);
    }
  }

  Future<void> _send() async {
    final uid = int.tryParse('${_selectedUser?['id'] ?? 0}') ?? 0;
    if (uid == 0 || _subjectCtrl.text.trim().isEmpty || _msgCtrl.text.trim().isEmpty) {
      karaToast(context, 'لطفاً کاربر، موضوع و متن پیام را کامل کنید.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/tickets/create', {
        'user_id': uid,
        'subject': _subjectCtrl.text.trim(),
        'message': _msgCtrl.text.trim(),
        'priority': _priority,
        if (_attachmentUrl != null) 'attachment_url': _attachmentUrl,
      });
      if (!mounted) return;
      Navigator.pop(context);
      karaToast(context, 'تیکت ارسال شد و اعلان آن برای کاربر ثبت گردید.');
      widget.onCreated();
    } catch (_) {
      if (mounted) karaToast(context, 'ارسال تیکت ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _tField(KaraColors c, String label, TextEditingController ctrl, {String? hint, int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          maxLines: maxLines,
          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            filled: true,
            fillColor: c.surface,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.primary, width: 1.4)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _users
        : _users.where((u) {
            final hay = '${u['kara_id'] ?? ''} ${u['full_name'] ?? ''} ${u['email'] ?? ''} ${u['phone'] ?? ''} ${u['username'] ?? ''}'.toLowerCase();
            return hay.contains(q);
          }).toList();

    const priorities = <({String id, String label, Color color})>[
      (id: 'normal', label: 'عادی', color: Color(0xFF3B82F6)),
      (id: 'high', label: 'مهم', color: Color(0xFFF59E0B)),
      (id: 'urgent', label: 'فوری', color: Color(0xFFEF4444)),
    ];

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.90),
      padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(context).viewInsets.bottom + 20),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: c.cardBorder),
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFEA580C)]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.mark_email_read_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ارسال تیکت و پیام هوشمند', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
                      Text('هم‌زمان در تیکت‌ها و اعلان‌های کاربر ارسال می‌شود', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                    ],
                  ),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close_rounded, color: c.textSecondary)),
              ],
            ),
            const SizedBox(height: 14),

            // Searchable App-Only User Picker
            Text('انتخاب گیرنده (فقط کاربران اپ کارا)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _showPicker = !_showPicker),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _selectedUser != null ? c.primary : c.cardBorder, width: _selectedUser != null ? 1.4 : 1),
                ),
                child: Row(
                  children: [
                    Icon(Icons.person_search_rounded, size: 20, color: _selectedUser != null ? c.primary : c.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _selectedUser == null
                          ? Text('جستجو و انتخاب کاربر با نام، K-ID، ایمیل یا موبایل...', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary))
                          : Text(
                              '${stripEmojis('${_selectedUser!['full_name'] ?? _selectedUser!['username'] ?? 'کاربر'}')} (${_selectedUser!['kara_id'] ?? _selectedUser!['id']})',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                            ),
                    ),
                    Icon(_showPicker ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: c.textSecondary),
                  ],
                ),
              ),
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 220),
              crossFadeState: _showPicker ? CrossFadeState.showSecond : CrossFadeState.showFirst,
              firstChild: const SizedBox.shrink(),
              secondChild: Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) {
                        setState(() {});
                        _loadUsers(q: v);
                      },
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'جستجو: K-0001، نام، ایمیل یا شماره تماس...',
                        hintStyle: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        prefixIcon: Icon(Icons.search_rounded, size: 18, color: c.primary),
                        filled: true,
                        fillColor: c.card,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.cardBorder)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_loadingUsers)
                      Padding(padding: const EdgeInsets.all(12), child: CircularProgressIndicator(color: c.primary, strokeWidth: 2))
                    else if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text('کاربری در اپ یافت نشد.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 190),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final u = filtered[idx];
                            final isSel = '${_selectedUser?['id']}' == '${u['id']}';
                            final name = stripEmojis('${u['full_name'] ?? ''}').trim();
                            final sub = '${u['phone'] ?? u['email'] ?? u['username'] ?? ''}';
                            return InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => setState(() {
                                _selectedUser = u;
                                _showPicker = false;
                              }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSel ? c.primary.withValues(alpha: 0.14) : c.card,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: isSel ? c.primary : c.cardBorder),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.15), shape: BoxShape.circle),
                                      child: Icon(Icons.person_rounded, size: 17, color: c.primary),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(name.isNotEmpty ? name : 'کاربر کارا', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                          if (sub.isNotEmpty)
                                            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, color: c.textSecondary)),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(6)),
                                      child: Text('${u['kara_id'] ?? u['id']}', textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'Poppins', fontSize: 9.5, fontWeight: FontWeight.w700, color: c.primary)),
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
              ),
            ),
            const SizedBox(height: 12),

            // Priority pills
            Text('اولویت پیام', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
            const SizedBox(height: 6),
            Row(
              children: priorities.map((p) {
                final sel = _priority == p.id;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: p.id == 'urgent' ? 0 : 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(11),
                      onTap: () => setState(() => _priority = p.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: sel ? p.color.withValues(alpha: 0.16) : c.surface,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: sel ? p.color : c.cardBorder, width: sel ? 1.4 : 1),
                        ),
                        child: Text(p.label, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: sel ? p.color : c.textSecondary)),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            _tField(c, 'موضوع تیکت *', _subjectCtrl, hint: 'مثلاً اطلاعیه مهم درباره سرویس شما'),
            const SizedBox(height: 10),
            _tField(c, 'متن پیام *', _msgCtrl, hint: 'متن پیام پشتیبانی برای کاربر...', maxLines: 4),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _attachmentUrl != null ? c.success : c.primary,
                    side: BorderSide(color: (_attachmentUrl != null ? c.success : c.primary).withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _pickAttachment,
                  icon: Icon(_attachmentUrl != null ? Icons.check_circle_rounded : Icons.attach_file_rounded, size: 17),
                  label: Text(_attachmentUrl != null ? 'پیوست شد' : 'پیوست فایل', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                    onPressed: _busy ? null : _send,
                    icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, size: 18),
                    label: Text(_busy ? 'در حال ارسال...' : 'ارسال تیکت و اعلان', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================================
// 5. classifieds moderation
// =====================================================================================

class _AdsTab extends StatefulWidget {
  const _AdsTab();

  @override
  State<_AdsTab> createState() => _AdsTabState();
}

class _AdsTabState extends State<_AdsTab> {
  int _sub = 0; // 0: list & moderation, 1: create/edit
  String _filter = 'all';
  bool _loading = true;
  bool _saving = false;
  List<Map<String, dynamic>> _ads = [];
  Map<String, dynamic> _counts = {'all': 0, 'pending': 0, 'approved': 0, 'rejected': 0};

  int? _editingId;
  String _category = 'digital';
  bool _featured = false;
  bool _vip = false;
  String _condition = 'در حد نو';
  bool _exchangeable = false;
  bool _uploadingAdImage = false;
  final List<String> _images = [];

  String _resolveAdImgUrl(String raw) {
    final r = raw.trim();
    if (r.isEmpty) return '';
    if (r.startsWith('http://') || r.startsWith('https://')) return r;
    final base = context.read<AppProvider>().api.baseUrl;
    return r.startsWith('/') ? '$base$r' : '$base/$r';
  }

  Future<void> _pickAdImages() async {
    if (_uploadingAdImage) return;
    try {
      final picker = ImagePicker();
      List<XFile> picked = [];
      try {
        picked = await picker.pickMultiImage(imageQuality: 85);
      } catch (_) {
        final single = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
        if (single != null) picked = [single];
      }
      if (picked.isEmpty || !mounted) return;
      setState(() => _uploadingAdImage = true);
      final api = context.read<AppProvider>().api;
      int added = 0;
      for (final x in picked) {
        try {
          final res = await api.uploadFile('/api/forms/upload', 'file', x.path);
          final url = '${res['url'] ?? ''}'.trim();
          if (url.isNotEmpty && mounted) {
            setState(() => _images.add(url));
            added++;
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() => _uploadingAdImage = false);
      if (added > 0) {
        karaToast(context, '${faFormatInt(added)} تصویر با موفقیت آپلود شد.');
      } else {
        karaToast(context, 'آپلود تصویر ناموفق بود.', error: true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _uploadingAdImage = false);
        karaToast(context, 'انتخاب تصویر ناموفق بود.', error: true);
      }
    }
  }


  final _titleCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _neighborhoodCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _imageUrlCtrl = TextEditingController();

  static const _categories = <({String id, String label, IconData icon})>[
    (id: 'digital', label: 'موبایل و دیجیتال', icon: Icons.smartphone_rounded),
    (id: 'vehicles', label: 'خودرو', icon: Icons.directions_car_rounded),
    (id: 'real_estate', label: 'املاک', icon: Icons.apartment_rounded),
    (id: 'home', label: 'لوازم خانه', icon: Icons.chair_rounded),
    (id: 'services', label: 'خدمات', icon: Icons.build_rounded),
    (id: 'jobs', label: 'استخدام', icon: Icons.work_rounded),
    (id: 'general', label: 'سایر', icon: Icons.category_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final ctrl in [_titleCtrl, _priceCtrl, _cityCtrl, _neighborhoodCtrl, _phoneCtrl, _descCtrl, _imageUrlCtrl]) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/classifieds?status=$_filter');
      if (!mounted) return;
      setState(() {
        _ads = _list(res['items']);
        if (res['counts'] is Map) _counts = Map<String, dynamic>.from(res['counts']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  int _parseDigits(String raw) {
    final norm = raw
        .replaceAll('۰', '0').replaceAll('۱', '1').replaceAll('۲', '2').replaceAll('۳', '3').replaceAll('۴', '4')
        .replaceAll('۵', '5').replaceAll('۶', '6').replaceAll('۷', '7').replaceAll('۸', '8').replaceAll('۹', '9')
        .replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(norm) ?? 0;
  }

  void _resetForm() {
    _editingId = null;
    _category = 'digital';
    _featured = false;
    _vip = false;
    _images.clear();
    _titleCtrl.clear();
    _priceCtrl.clear();
    _cityCtrl.clear();
    _neighborhoodCtrl.clear();
    _phoneCtrl.clear();
    _descCtrl.clear();
    _imageUrlCtrl.clear();
  }

  void _editAd(Map<String, dynamic> ad) {
    setState(() {
      _editingId = int.tryParse('${ad['id']}');
      _category = '${ad['category'] ?? 'general'}';
      _featured = ad['featured'] == true;
      _vip = ad['vip'] == true;
      _images
        ..clear()
        ..addAll(((ad['images'] as List?) ?? []).map((e) => '$e').where((e) => e.isNotEmpty));
      _titleCtrl.text = '${ad['title'] ?? ''}';
      final p = int.tryParse('${ad['price'] ?? 0}') ?? 0;
      _priceCtrl.text = p > 0 ? faFormatInt(p) : '';
      _cityCtrl.text = '${ad['city'] ?? ''}';
      _neighborhoodCtrl.text = '${ad['neighborhood'] ?? ''}';
      _phoneCtrl.text = '${ad['contact_phone'] ?? ''}';
      _descCtrl.text = '${ad['description'] ?? ''}';
      _sub = 1;
    });
  }

  Future<void> _saveAd() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      karaToast(context, 'عنوان آگهی الزامی است.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/classifieds', {
        if (_editingId != null) 'id': _editingId,
        'title': title,
        'category': _category,
        'price': _parseDigits(_priceCtrl.text),
        'city': _cityCtrl.text.trim(),
        'neighborhood': _neighborhoodCtrl.text.trim(),
        'contact_phone': _phoneCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'images': _images,
        'featured': _featured,
        'vip': _vip,
        'specs': {
          'condition': _condition,
          'exchangeable': _exchangeable,
        },
      });
      if (!mounted) return;
      karaToast(context, '${res['message'] ?? 'آگهی با اعتبار ۳۰ روزه منتشر شد.'}');
      _resetForm();
      setState(() => _sub = 0);
      await _load();
    } catch (e) {
      if (!mounted) return;
      karaToast(context, e is KaraApiException ? e.message : 'ثبت آگهی ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _moderate(Map<String, dynamic> ad, String action, {String? reason}) async {
    final id = int.tryParse('${ad['id']}') ?? 0;
    try {
      await context.read<AppProvider>().api.post('/api/admin/classifieds/$id/moderate', {
        'action': action,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      });
      if (!mounted) return;
      final msg = action == 'approve'
          ? 'آگهی تأیید و با اعتبار ۳۰ روزه برای همه کاربران منتشر شد.'
          : (action == 'renew'
              ? 'اعتبار آگهی به مدت ۳۰ روز دیگر تمدید شد.'
              : (action == 'delete' ? 'آگهی حذف شد.' : 'آگهی رد شد.'));
      karaToast(context, msg);
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'عملیات ناموفق بود.', error: true);
    }
  }

  void _showRejectDialog(Map<String, dynamic> ad) {
    final ctrl = TextEditingController();
    final selectedReasons = <String>{};
    const presets = <({String label, IconData icon})>[
      (label: 'تصاویر بی‌کیفیت یا نامرتبط', icon: Icons.broken_image_rounded),
      (label: 'اطلاعات ناقص یا اشتباه', icon: Icons.info_outline_rounded),
      (label: 'قیمت غیرواقعی یا نامشخص', icon: Icons.payments_outlined),
      (label: 'مغایرت با قوانین کارا', icon: Icons.gavel_rounded),
      (label: 'آگهی تکراری', icon: Icons.content_copy_rounded),
      (label: 'شماره تماس نامعتبر', icon: Icons.phone_disabled_rounded),
    ];
    final adTitle = '${ad['title'] ?? 'آگهی'}'.trim();
    final adOwner = '${ad['user_name'] ?? ad['owner_name'] ?? ''}'.trim();
    final adPrice = int.tryParse('${ad['price'] ?? 0}') ?? 0;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final cc = KaraColors.of(ctx);
          final accent = cc.danger;
          return Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 22),
            decoration: BoxDecoration(
              color: cc.card,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: accent.withValues(alpha: 0.45), width: 1.4)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: cc.isDark ? 0.45 : 0.16),
                  blurRadius: 24,
                  offset: const Offset(0, -6),
                ),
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
                      decoration: BoxDecoration(color: cc.cardBorder, borderRadius: BorderRadius.circular(99)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Header
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [accent, accent.withValues(alpha: 0.72)]),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.32), blurRadius: 10, offset: const Offset(0, 4))],
                        ),
                        child: const Icon(Icons.gpp_bad_rounded, color: Colors.white, size: 23),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'رد و عدم انتشار آگهی',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: cc.textPrimary),
                            ),
                            Text(
                              'دلیل رد آگهی فوراً برای کاربر ارسال می‌شود',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: cc.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, color: cc.textSecondary),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Target Ad Preview Card
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: cc.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: accent.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.storefront_rounded, color: accent, size: 19),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                adTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900, color: cc.textPrimary),
                              ),
                              Text(
                                [
                                  if (adPrice > 0) '${faFormatInt(adPrice)} تومان',
                                  if (adOwner.isNotEmpty) adOwner,
                                ].join(' • '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: cc.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Quick Reason Chips
                  Text(
                    'انتخاب سریع دلیل رد آگهی:',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, fontWeight: FontWeight.w900, color: cc.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: presets.map((p) {
                      final isSel = selectedReasons.contains(p.label);
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setS(() {
                            if (isSel) {
                              selectedReasons.remove(p.label);
                            } else {
                              selectedReasons.add(p.label);
                            }
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: isSel ? accent : cc.surface,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: isSel ? accent : cc.cardBorder,
                              width: isSel ? 1.3 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(p.icon, size: 14, color: isSel ? Colors.white : accent),
                              const SizedBox(width: 5),
                              Text(
                                p.label,
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  fontSize: 10.4,
                                  fontWeight: FontWeight.w800,
                                  color: isSel ? Colors.white : cc.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Custom note field
                  Row(
                    children: [
                      Text(
                        'توضیحات تکمیلی برای کاربر (اختیاری):',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: cc.textPrimary),
                      ),
                      const Spacer(),
                      Text(
                        '${faFormatInt(ctrl.text.trim().length)} کاراکتر',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: cc.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    onChanged: (_) => setS(() {}),
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: cc.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'مثلاً: لطفاً عکس واضح‌تری از محصول بارگذاری کنید و مجدد ثبت نمایید...',
                      hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, color: cc.textSecondary),
                      filled: true,
                      fillColor: cc.surface,
                      contentPadding: const EdgeInsets.all(12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: cc.cardBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: cc.cardBorder)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: accent, width: 1.4)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Notification info note
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.30)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.notifications_active_rounded, color: Color(0xFFF59E0B), size: 16),
                        SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'اعلان رد آگهی به‌همراه دلیل انتخاب‌شده در پنل آگهی‌های کاربر نمایش داده می‌شود.',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFB45309)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: cc.textPrimary,
                            side: BorderSide(color: cc.cardBorder),
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.block_rounded, size: 18),
                          label: const Text('تأیید و رد آگهی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900)),
                          onPressed: () {
                            final parts = <String>[
                              ...selectedReasons,
                              if (ctrl.text.trim().isNotEmpty) ctrl.text.trim(),
                            ];
                            final reason = parts.join(' — ');
                            Navigator.pop(ctx);
                            _moderate(ad, 'reject', reason: reason);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showDetailSheet(Map<String, dynamic> ad) {
    final c = KaraColors.of(context);
    final imgs = ((ad['images'] as List?) ?? []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
    final price = int.tryParse('${ad['price'] ?? 0}') ?? 0;
    final status = '${ad['status'] ?? ''}';
    final daysLeft = int.tryParse('${ad['days_left'] ?? 0}') ?? 0;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: Text('${ad['title'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w800, color: c.textPrimary))),
                  KaraChip(label: _adStatusLabel(status), color: status == 'approved' ? c.success : (status == 'rejected' ? c.danger : c.warning), filled: true),
                ],
              ),
              const SizedBox(height: 10),
              if (imgs.isNotEmpty) ...[
                SizedBox(
                  height: 140,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: imgs.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) => ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(imgs[idx], width: 170, height: 140, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 170, color: c.card, child: Icon(Icons.broken_image_rounded, color: c.textSecondary))),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final rowData in [
                      (icon: Icons.payments_outlined, label: 'قیمت', value: price > 0 ? '${faFormatInt(price)} تومان' : 'توافقی', color: c.primary, ltr: false),
                      (icon: Icons.person_outline_rounded, label: 'ثبت‌کننده', value: '${ad['user_name'] ?? '—'}', color: c.textPrimary, ltr: false),
                      if ('${ad['user_kara_id'] ?? ''}'.trim().isNotEmpty)
                        (icon: Icons.badge_outlined, label: 'شناسه کاربری', value: '${ad['user_kara_id']}'.trim(), color: c.primary, ltr: true),
                      (icon: Icons.phone_outlined, label: 'شماره تماس', value: '${ad['contact_phone'] ?? ad['user_phone'] ?? '—'}', color: c.textPrimary, ltr: true),
                      if ('${ad['user_email'] ?? ''}'.trim().isNotEmpty)
                        (icon: Icons.email_outlined, label: 'ایمیل', value: '${ad['user_email']}'.trim(), color: c.textPrimary, ltr: true),
                      (icon: Icons.location_on_outlined, label: 'مکان', value: '${ad['city'] ?? '—'}${'${ad['neighborhood'] ?? ''}'.isNotEmpty ? ' (${ad['neighborhood']})' : ''}', color: c.textPrimary, ltr: false),
                      (icon: Icons.event_available_outlined, label: 'اعتبار', value: '${faFormatInt(daysLeft)} روز مانده${'${ad['expires_jalali'] ?? ''}'.isNotEmpty ? ' (تا ${faDigits('${ad['expires_jalali']}')})' : ''}', color: daysLeft <= 3 ? c.danger : c.success, ltr: false),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(7), border: Border.all(color: c.cardBorder.withValues(alpha: 0.7))),
                              child: Icon(rowData.icon, size: 13.5, color: c.textSecondary),
                            ),
                            const SizedBox(width: 8),
                            Text(rowData.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                rowData.value,
                                textDirection: rowData.ltr ? TextDirection.ltr : TextDirection.rtl,
                                textAlign: TextAlign.left,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: rowData.color),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if ('${ad['description'] ?? ''}'.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('توضیحات آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
                  child: Text('${ad['description']}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, height: 1.7, color: c.textSecondary)),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: c.success, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      onPressed: () {
                        Navigator.pop(context);
                        _moderate(ad, 'approve');
                      },
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('تأیید و انتشار', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: c.primary, side: BorderSide(color: c.primary), minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      onPressed: () {
                        Navigator.pop(context);
                        _moderate(ad, 'renew');
                      },
                      icon: const Icon(Icons.autorenew_rounded, size: 18),
                      label: const Text('تمدید ۳۰ روزه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _adField(KaraColors c, String label, TextEditingController ctrl, {String? hint, int maxLines = 1, TextInputType? keyboard, bool ltr = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          maxLines: maxLines,
          keyboardType: keyboard,
          textDirection: ltr ? TextDirection.ltr : null,
          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            filled: true,
            fillColor: c.surface,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.primary, width: 1.4)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Container(
            padding: const EdgeInsets.all(4),
            height: 48,
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.cardBorder),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            child: LayoutBuilder(builder: (context, box) {
              final segW = box.maxWidth / 3;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    top: 0,
                    bottom: 0,
                    right: _sub * segW,
                    width: segW,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFF97316)]),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [BoxShadow(color: const Color(0xFFF59E0B).withValues(alpha: 0.32), blurRadius: 10, offset: const Offset(0, 3))],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _sub = 0),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.storefront_rounded, size: 14, color: _sub == 0 ? Colors.white : c.textSecondary),
                                  const SizedBox(width: 4),
                                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('آگهی‌ها (${faFormatInt(int.tryParse('${_counts['all'] ?? _ads.length}') ?? 0)})', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.6, fontWeight: FontWeight.w800, color: _sub == 0 ? Colors.white : c.textSecondary)))),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () async {
                              if (_editingId == null) {
                                final added = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(builder: (_) => const DivarAdWizardScreen()),
                                );
                                if (added == true) _load();
                                return;
                              }
                              setState(() => _sub = 1);
                            },
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_box_rounded, size: 14, color: _sub == 1 ? Colors.white : c.textSecondary),
                                  const SizedBox(width: 4),
                                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(_editingId != null ? 'ویرایش' : 'ثبت جدید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.6, fontWeight: FontWeight.w800, color: _sub == 1 ? Colors.white : c.textSecondary)))),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _sub = 2),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.tune_rounded, size: 14, color: _sub == 2 ? Colors.white : c.textSecondary),
                                  const SizedBox(width: 4),
                                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('تنظیمات', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.6, fontWeight: FontWeight.w800, color: _sub == 2 ? Colors.white : c.textSecondary)))),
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
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(anim),
                child: child,
              ),
            ),
            child: _sub == 0
                ? _buildList(c)
                : (_sub == 1 ? _buildForm(c) : const KaraAdsSettingsPanel()),
          ),
        ),
      ],
    );
  }

  Widget _buildList(KaraColors c) {
    final allCnt = int.tryParse('${_counts['all'] ?? 0}') ?? 0;
    final pendCnt = int.tryParse('${_counts['pending'] ?? 0}') ?? 0;
    final apprCnt = int.tryParse('${_counts['approved'] ?? 0}') ?? 0;
    final rejCnt = int.tryParse('${_counts['rejected'] ?? 0}') ?? 0;
    final filters = <({String id, String label, int count, Color color, IconData icon})>[
      (id: 'all', label: 'همه', count: allCnt, color: const Color(0xFFFF6B00), icon: Icons.grid_view_rounded),
      (id: 'pending', label: 'در انتظار', count: pendCnt, color: const Color(0xFFF59E0B), icon: Icons.hourglass_top_rounded),
      (id: 'approved', label: 'تأییدشده', count: apprCnt, color: const Color(0xFF10B981), icon: Icons.verified_rounded),
      (id: 'rejected', label: 'ردشده', count: rejCnt, color: const Color(0xFFEF4444), icon: Icons.block_rounded),
    ];
    return Column(
      key: const ValueKey('ads_list'),
      children: [
        // Sleek Summary & Preview Bar (duplicate 'ثبت آگهی' button removed!)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFF59E0B)]),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.campaign_rounded, color: Colors.white, size: 19),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${faFormatInt(allCnt)} آگهی ثبت‌شده',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900, color: c.textPrimary),
                      ),
                      Text(
                        pendCnt > 0
                            ? '${faFormatInt(pendCnt)} مورد در انتظار بررسی و تأیید'
                            : 'همه آگهی‌ها بررسی شده‌اند',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w700, color: pendCnt > 0 ? const Color(0xFFF59E0B) : const Color(0xFF10B981)),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ClassifiedsScreen()),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B00).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.35)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.visibility_rounded, size: 15, color: Color(0xFFFF6B00)),
                        SizedBox(width: 4),
                        Text('نمای کاربر', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w900, color: Color(0xFFFF6B00))),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Engineered Status Filter Strip with Icons & Live Counts
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: filters.map((f) {
              final sel = _filter == f.id;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _filter = f.id);
                  _load();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(left: 7),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: sel ? f.color : c.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: sel ? f.color : c.cardBorder, width: sel ? 1.3 : 1),
                    boxShadow: sel
                        ? [BoxShadow(color: f.color.withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 3))]
                        : const [],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(f.icon, size: 14, color: sel ? Colors.white : f.color),
                      const SizedBox(width: 5),
                      Text(
                        f.label,
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textPrimary),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1),
                        decoration: BoxDecoration(
                          color: sel ? Colors.white.withValues(alpha: 0.24) : f.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          faFormatInt(f.count),
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w900, color: sel ? Colors.white : f.color),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: _ads.isEmpty
              ? const KaraEmpty(
                  icon: Icons.storefront_outlined,
                  title: 'آگهی یافت نشد',
                  message: 'آگهی‌های ثبت‌شده و درخواست‌های کاربران در این بخش نمایش داده می‌شوند.',
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  color: c.primary,
                  backgroundColor: c.card,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: _ads.length,
                    itemBuilder: (context, i) {
                      final ad = _ads[i];
                      final status = '${ad['status'] ?? ''}';
                      final price = int.tryParse('${ad['price'] ?? 0}') ?? 0;
                      final imgs = ((ad['images'] as List?) ?? []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
                      final daysLeft = int.tryParse('${ad['days_left'] ?? 0}') ?? 0;
                      final expired = ad['is_expired'] == true;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              onTap: () => _showDetailSheet(ad),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      width: 58,
                                      height: 58,
                                      color: c.surface,
                                      child: imgs.isNotEmpty
                                          ? Image.network(imgs.first, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.storefront_rounded, color: c.primary))
                                          : Icon(Icons.storefront_rounded, color: c.primary),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(child: Text('${ad['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']))),
                                            const SizedBox(width: 6),
                                            KaraChip(label: _adStatusLabel(status), color: status == 'approved' ? c.success : (status == 'rejected' ? c.danger : c.warning), filled: true),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${price > 0 ? '${faFormatInt(price)} تومان' : 'توافقی'} • ${ad['city'] ?? '—'}',
                                          style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Icon(Icons.person_outline_rounded, size: 12.5, color: c.textSecondary),
                                            const SizedBox(width: 3),
                                            Flexible(
                                              child: Text(
                                                '${ad['user_name'] ?? '—'}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontWeight: FontWeight.w600, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                              ),
                                            ),
                                            if ('${ad['user_kara_id'] ?? ''}'.trim().isNotEmpty) ...[
                                              const SizedBox(width: 5),
                                              Directionality(
                                                textDirection: TextDirection.ltr,
                                                child: Text(
                                                  '${ad['user_kara_id']}'.trim(),
                                                  style: TextStyle(color: c.primary, fontSize: 10, fontWeight: FontWeight.w700, fontFamily: 'Poppins'),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          expired ? 'منقضی شده (نیاز به تمدید)' : 'اعتبار: ${faFormatInt(daysLeft)} روز مانده',
                                          style: TextStyle(color: expired || daysLeft <= 3 ? c.danger : c.success, fontSize: 10.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Row 1: Primary decision actions (equal width)
                            Row(
                              children: [
                                if (status != 'approved') ...[
                                  Expanded(
                                    flex: 3,
                                    child: _adActionBtn(
                                      c,
                                      'تأیید و انتشار',
                                      Icons.check_circle_rounded,
                                      c.success,
                                      () => _moderate(ad, 'approve'),
                                      filled: true,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                if (status != 'rejected') ...[
                                  Expanded(
                                    flex: 2,
                                    child: _adActionBtn(
                                      c,
                                      'رد آگهی',
                                      Icons.cancel_rounded,
                                      c.danger,
                                      () => _showRejectDialog(ad),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  flex: 2,
                                  child: _adActionBtn(
                                    c,
                                    'جزئیات',
                                    Icons.visibility_rounded,
                                    c.primary,
                                    () => _showDetailSheet(ad),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // Row 2: Secondary management actions (balanced 3-column grid)
                            Row(
                              children: [
                                Expanded(
                                  child: _adActionBtn(
                                    c,
                                    'تمدید ۳۰ روز',
                                    Icons.autorenew_rounded,
                                    const Color(0xFF0EA5E9),
                                    () => _moderate(ad, 'renew'),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: _adActionBtn(
                                    c,
                                    'ویرایش',
                                    Icons.edit_rounded,
                                    const Color(0xFF8B5CF6),
                                    () => _editAd(ad),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: _adActionBtn(
                                    c,
                                    'حذف',
                                    Icons.delete_outline_rounded,
                                    c.danger,
                                    () => _moderate(ad, 'delete'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: (i.clamp(0, 6) * 35).ms, duration: 240.ms).slideY(begin: 0.05, end: 0);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _adActionBtn(
    KaraColors c,
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap, {
    bool filled = false,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            gradient: filled
                ? LinearGradient(
                    colors: [color, color.withValues(alpha: 0.82)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  )
                : null,
            color: filled ? null : color.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: filled ? color.withValues(alpha: 0.6) : color.withValues(alpha: 0.3),
              width: filled ? 1.2 : 1,
            ),
            boxShadow: filled
                ? [BoxShadow(color: color.withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 3))]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14.5, color: filled ? Colors.white : color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontFamilyFallback: const ['Shabnam'],
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: filled ? Colors.white : color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm(KaraColors c) {
    return ListView(
      key: const ValueKey('ads_form'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      physics: const BouncingScrollPhysics(),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _adField(c, 'عنوان آگهی *', _titleCtrl, hint: 'مثلاً آیفون ۱۳ پرو ۲۵۶ گیگابایت در حد نو'),
              const SizedBox(height: 10),
              Text('دسته‌بندی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _categories.map((cat) {
                  final sel = _category == cat.id;
                  return ChoiceChip(
                    avatar: Icon(cat.icon, size: 14, color: sel ? Colors.white : c.textSecondary),
                    label: Text(cat.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: sel ? Colors.white : c.textPrimary)),
                    selected: sel,
                    selectedColor: c.primary,
                    backgroundColor: c.surface,
                    onSelected: (_) => setState(() => _category = cat.id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _adField(c, 'قیمت (تومان، ۰=توافقی)', _priceCtrl, keyboard: TextInputType.number, ltr: true)),
                  const SizedBox(width: 8),
                  Expanded(child: _adField(c, 'شماره تماس', _phoneCtrl, keyboard: TextInputType.phone, ltr: true)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _adField(c, 'شهر', _cityCtrl, hint: 'بندرعباس')),
                  const SizedBox(width: 8),
                  Expanded(child: _adField(c, 'محله', _neighborhoodCtrl, hint: 'گلشهر')),
                ],
              ),
              const SizedBox(height: 10),
              Text('وضعیت کالا', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ['نو', 'در حد نو', 'کارکرده', 'نیاز به تعمیر'].map((cond) {
                  final sel = _condition == cond;
                  return GestureDetector(
                    onTap: () => setState(() => _condition = cond),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: sel ? c.primary : c.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: sel ? c.primary : c.cardBorder),
                      ),
                      child: Text(
                        cond,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontFamilyFallback: const ['Shabnam'],
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: sel ? Colors.white : c.textSecondary,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              _adField(c, 'توضیحات کامل آگهی', _descCtrl, hint: 'وضعیت کالا، شرایط معامله و جزئیات مهم...', maxLines: 4),
              const SizedBox(height: 12),
              Text('تصاویر آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _uploadingAdImage ? null : _pickAdImages,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [c.primary.withValues(alpha: 0.12), c.surface],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.primary.withValues(alpha: 0.4), width: 1.2),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_uploadingAdImage) ...[
                          SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: c.primary)),
                          const SizedBox(height: 6),
                          Text('در حال آپلود تصاویر...', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                        ] else ...[
                          Icon(Icons.add_photo_alternate_rounded, color: c.primary, size: 28),
                          const SizedBox(height: 5),
                          Text('انتخاب عکس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          Text(
                            _images.isEmpty
                                ? 'امکان انتخاب همزمان چند تصویر'
                                : '${faFormatInt(_images.length)} تصویر ثبت شده — برای افزودن بیشتر کلیک کنید',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              if (_images.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 86,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _images.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) => Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 96,
                            height: 86,
                            decoration: BoxDecoration(
                              border: Border.all(color: idx == 0 ? c.primary : c.cardBorder, width: idx == 0 ? 1.8 : 1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Image.network(
                              _resolveAdImgUrl(_images[idx]),
                              width: 96,
                              height: 86,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(width: 96, height: 86, color: c.surface, child: Icon(Icons.broken_image_rounded, color: c.textSecondary)),
                            ),
                          ),
                        ),
                        if (idx == 0)
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(6)),
                              child: const Text('کاور', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white)),
                            ),
                          ),
                        Positioned(
                          top: 4,
                          left: 4,
                          child: InkWell(
                            onTap: () => setState(() => _images.removeAt(idx)),
                            child: Container(padding: const EdgeInsets.all(3), decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 13, color: Colors.white)),
                          ),
                        ),
                      ],
                    ).animate().fadeIn(duration: 180.ms).scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1)),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text('امکان معاوضه وجود دارد', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
                value: _exchangeable,
                onChanged: (v) => setState(() => _exchangeable = v),
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text('آگهی ویژه (پیشنهادی)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
                value: _featured,
                onChanged: (v) => setState(() => _featured = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text('برچسب VIP', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
                value: _vip,
                onChanged: (v) => setState(() => _vip = v),
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12), border: Border.all(color: c.primary.withValues(alpha: 0.25))),
                child: Row(
                  children: [
                    Icon(Icons.schedule_rounded, size: 16, color: c.primary),
                    const SizedBox(width: 6),
                    Expanded(child: Text('مدت اعتبار انتشار هر آگهی ۳۰ روز (۱ ماه) است و پس از آن قابل تمدید می‌باشد.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textPrimary))),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: c.success, foregroundColor: Colors.white, elevation: 0, minimumSize: const Size.fromHeight(50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
          onPressed: _saving ? null : _saveAd,
          icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.publish_rounded, size: 20),
          label: Text(_saving ? 'در حال انتشار...' : (_editingId != null ? 'ذخیره تغییرات آگهی' : 'انتشار فوری آگهی (۳۰ روزه)'), style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

// =====================================================================================
// 6. payments
// =====================================================================================

class _PaymentsTab extends StatefulWidget {
  const _PaymentsTab({super.key});

  @override
  State<_PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<_PaymentsTab> {
  List<Map<String, dynamic>> _payments = [];
  bool _loading = true;
  String _category = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminPayments();
      if (!mounted) return;
      final raw = _list(data['items']);
      final seen = <String>{};
      final dedup = <Map<String, dynamic>>[];
      for (final p in raw) {
        final key = '${p['code'] ?? ''}'.trim().isNotEmpty
            ? '${p['code']}'
            : 'id_${p['id']}';
        if (seen.add(key)) dedup.add(p);
      }
      setState(() {
        _payments = dedup;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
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

  String _resolveReceiptUrl(String raw) {
    final r = raw.trim();
    if (r.isEmpty) return '';
    if (r.startsWith('http://') || r.startsWith('https://')) return r;
    final base = context.read<AppProvider>().api.baseUrl;
    return r.startsWith('/') ? '$base$r' : '$base/$r';
  }

  Future<void> _confirm(Map<String, dynamic> p, bool approve, {String reason = ''}) async {
    final api = context.read<AppProvider>().api;
    final id = int.tryParse('${p['id']}') ?? 0;
    try {
      if (approve) {
        await api.adminConfirmPayment(id);
      } else {
        await api.adminRejectPayment(id, reason: reason);
      }
      if (!mounted) return;
      karaToast(context, approve ? 'پرداخت تأیید و موجودی شارژ شد.' : 'پرداخت رد شد و به کاربر اعلام گردید.');
      _load();
    } catch (_) {
      if (mounted) karaToast(context, 'عملیات ناموفق بود.', error: true);
    }
  }

  Future<String?> _askRejectReason(Map<String, dynamic> p) async {
    final ctrl = TextEditingController();
    const presets = ['تصویر رسید ناخوانا', 'مبلغ مطابقت ندارد', 'شماره کارت اشتباه', 'عدم واریز در حساب'];
    final res = await showDialog<String?>(
      context: context,
      builder: (ctx) {
        final c = KaraColors.of(ctx);
        return StatefulBuilder(builder: (ctx, setS) {
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: c.danger.withValues(alpha: 0.4), width: 1.3),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.cancel_rounded, color: c.danger, size: 22),
                      const SizedBox(width: 8),
                      Text('رد درخواست شارژ', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: presets.map((r) {
                      final sel = ctrl.text.trim() == r;
                      return GestureDetector(
                        onTap: () => setS(() => ctrl.text = r),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: sel ? c.danger.withValues(alpha: 0.16) : c.card,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: sel ? c.danger : c.cardBorder),
                          ),
                          child: Text(r, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: sel ? c.danger : c.textSecondary)),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ctrl,
                    maxLines: 2,
                    onChanged: (_) => setS(() {}),
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'علت رد رسید (برای کاربر ارسال می‌شود)...',
                      filled: true,
                      fillColor: c.card,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.danger)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx, null),
                          style: OutlinedButton.styleFrom(side: BorderSide(color: c.cardBorder), minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                          child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                          style: FilledButton.styleFrom(backgroundColor: c.danger, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                          child: const Text('تأیید رد رسید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ).animate().scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1), duration: 200.ms, curve: Curves.easeOutCubic).fadeIn(duration: 160.ms),
          );
        });
      },
    );
    ctrl.dispose();
    return res;
  }

  void _openFullReceiptImage(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.5,
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 28,
              left: 16,
              child: IconButton(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPaymentDetail(Map<String, dynamic> p) async {
    final c = KaraColors.of(context);
    final status = '${p['status'] ?? ''}'.toLowerCase();
    final isReview = status == 'review';
    final statusColor = status == 'paid' ? c.success : (status == 'rejected' || status == 'cancelled' ? c.danger : c.warning);
    final receiptUrl = _resolveReceiptUrl('${p['receipt_url'] ?? ''}');
    final cardRaw = '${p['card_number'] ?? ''}'.trim();
    final cardFormatted = cardRaw.isNotEmpty ? _formatCardDash(cardRaw) : '';
    final userName = '${p['user_name'] ?? '—'}'.trim();
    final userKaraId = '${p['user_kara_id'] ?? ''}'.trim();
    final userPhone = '${p['user_phone'] ?? ''}'.trim();
    final userEmail = '${p['user_email'] ?? ''}'.trim();
    final userBalance = int.tryParse('${p['user_balance'] ?? 0}') ?? 0;
    final note = '${p['note'] ?? ''}'.trim();
    final adminNote = '${p['admin_note'] ?? ''}'.trim();
    final amount = num.tryParse('${p['amount'] ?? 0}') ?? 0;

    Widget row(IconData icon, String label, String value, {Color? color, bool ltr = false, bool copyable = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: c.cardBorder.withValues(alpha: 0.7)),
              ),
              child: Icon(icon, size: 13.5, color: c.textSecondary),
            ),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
            const SizedBox(width: 10),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: GestureDetector(
                  onTap: copyable && value.isNotEmpty
                      ? () {
                          Clipboard.setData(ClipboardData(text: value.replaceAll('-', '')));
                          karaToast(context, '$label کپی شد.');
                        }
                      : null,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (copyable && value.isNotEmpty) ...[
                        Icon(Icons.copy_rounded, size: 12.5, color: c.primary),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          value,
                          textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontFamilyFallback: const ['Shabnam'],
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: color ?? c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.92),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: statusColor.withValues(alpha: 0.35)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                    ),
                    child: Icon(Icons.receipt_long_rounded, color: statusColor, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          faDigits(stripEmojis('${p['description'] ?? 'درخواست پرداخت'}')).trim(),
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, height: 1.45, fontWeight: FontWeight.w800, color: c.textPrimary),
                        ),
                        const SizedBox(height: 3),
                        KaraChip(label: _statusFa(status), color: statusColor, filled: true),
                      ],
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: Icon(Icons.close_rounded, color: c.textSecondary)),
                ],
              ),
              const SizedBox(height: 14),
              // Amount highlight banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [c.primary.withValues(alpha: 0.14), c.card],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.primary.withValues(alpha: 0.28)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('مبلغ درخواست', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)),
                    Text('${faFormatInt(amount)} تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 17, fontWeight: FontWeight.w800, color: c.primary)),
                  ],
                ),
              ),
              // Receipt Image Preview
              if (receiptUrl.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('تصویر رسید ارسالی (برای بزرگ‌نمایی کلیک کنید)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => _openFullReceiptImage(receiptUrl),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      height: 220,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: c.card,
                        border: Border.all(color: c.cardBorder),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            receiptUrl,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.broken_image_outlined, size: 32, color: c.textSecondary),
                                  const SizedBox(height: 6),
                                  Text('امکان نمایش تصویر رسید وجود ندارد', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 10,
                            left: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.zoom_in_rounded, color: Colors.white, size: 15),
                                  SizedBox(width: 4),
                                  Text('بزرگ‌نمایی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              // User & Card Details
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Column(
                  children: [
                    row(Icons.person_outline_rounded, 'نام کاربر', userName),
                    if (userKaraId.isNotEmpty) ...[
                      Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                      row(Icons.badge_outlined, 'شناسه کاربری', userKaraId, color: c.primary, ltr: true, copyable: true),
                    ],
                    if (userPhone.isNotEmpty) ...[
                      Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                      row(Icons.phone_outlined, 'شماره تماس', userPhone, ltr: true),
                    ],
                    if (userEmail.isNotEmpty) ...[
                      Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                      row(Icons.email_outlined, 'ایمیل', userEmail, ltr: true),
                    ],
                    Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                    row(Icons.account_balance_wallet_outlined, 'موجودی فعلی', '${faFormatInt(userBalance)} تومان'),
                    if (cardFormatted.isNotEmpty) ...[
                      Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                      row(Icons.credit_card_rounded, 'شماره کارت واریزکننده', cardFormatted, color: c.primary, ltr: true, copyable: true),
                    ],
                    Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                    row(Icons.qr_code_rounded, 'کد تراکنش', '${p['code'] ?? '—'}', ltr: true, copyable: true),
                    Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                    row(Icons.payments_outlined, 'روش پرداخت', _methodFa('${p['method'] ?? ''}')),
                    Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                    row(Icons.schedule_rounded, 'تاریخ و ساعت', faDigits('${p['created_jalali'] ?? ''}')),
                    if (note.isNotEmpty) ...[
                      Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                      row(Icons.notes_rounded, 'یادداشت کاربر', note),
                    ],
                    if (adminNote.isNotEmpty) ...[
                      Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                      row(Icons.admin_panel_settings_outlined, 'علت رد / یادداشت ادمین', adminNote, color: c.danger),
                    ],
                  ],
                ),
              ),
              if (isReview) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _confirm(p, true);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: c.success,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        icon: const Icon(Icons.check_circle_rounded, size: 19),
                        label: const Text('تأیید و شارژ کیف پول', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final reason = await _askRejectReason(p);
                          if (reason == null) return;
                          if (ctx.mounted) Navigator.pop(ctx);
                          _confirm(p, false, reason: reason);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.danger,
                          backgroundColor: c.danger.withValues(alpha: 0.08),
                          side: BorderSide(color: c.danger.withValues(alpha: 0.4)),
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        label: const Text('رد کردن', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800)),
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

  String _statusFa(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return 'تأیید شده';
      case 'cancelled':
        return 'لغو شده';
      case 'rejected':
        return 'رد شده';
      case 'review':
        return 'در انتظار تأیید';
      case 'pending':
        return 'در انتظار پرداخت';
      default:
        return status.isEmpty ? 'نامشخص' : status;
    }
  }

  String _methodFa(String method) {
    switch (method.toLowerCase()) {
      case 'wallet':
        return 'کیف‌پول';
      case 'card':
        return 'کارت‌به‌کارت';
      case 'zarinpal':
        return 'زرین‌پال';
      case 'cubepay':
      case 'cubipal':
        return 'کیوبی‌پال';
      case 'crypto':
      case 'nowpayments':
        return 'ارز دیجیتال';
      default:
        return method;
    }
  }

  String _kindKey(Map<String, dynamic> p) {
    final kind = '${p['kind'] ?? ''}'.toLowerCase();
    final desc = '${p['description'] ?? ''}'.toLowerCase();
    if (kind.contains('topup') || desc.contains('شارژ کیف')) return 'topup';
    if (kind.contains('vpn') || desc.contains('گیگ') || desc.contains('قندشکن')) return 'vpn';
    if (kind.contains('ad') || kind.contains('classified') || desc.contains('آگهی')) return 'classified';
    if (kind.contains('stay') || kind.contains('book') || desc.contains('اقامت')) return 'stay';
    if (kind.contains('media') || desc.contains('اشتراک')) return 'media';
    return 'other';
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    const cats = [
      (id: 'all', label: 'همه'),
      (id: 'vpn', label: 'قندشکن'),
      (id: 'topup', label: 'شارژ کیف‌پول'),
      (id: 'classified', label: 'آگهی‌ها'),
      (id: 'stay', label: 'اقامتگاه'),
      (id: 'media', label: 'مولتی‌مدیا'),
    ];
    final items = _category == 'all'
        ? _payments
        : _payments.where((p) => _kindKey(p) == _category).toList();

    return Column(
      children: [
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final cat = cats[i];
              final selected = _category == cat.id;
              return ChoiceChip(
                label: Text(
                  cat.label,
                  style: TextStyle(
                    fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : c.textSecondary,
                  ),
                ),
                selected: selected,
                selectedColor: c.primary,
                backgroundColor: c.card,
                side: BorderSide(color: selected ? c.primary : c.cardBorder),
                onSelected: (_) => setState(() => _category = cat.id),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: items.isEmpty
              ? const KaraEmpty(
                  icon: Icons.receipt_long_rounded,
                  title: 'پرداختی در این بخش نیست',
                  message: 'صورتحساب‌های این دسته‌بندی در این فهرست نمایش داده می‌شوند.',
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  color: c.primary,
                  backgroundColor: c.card,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final p = items[i];
                      final status = '${p['status'] ?? ''}'.toLowerCase();
                      final isReview = status == 'review';
                      final statusColor = status == 'paid' ? c.success : (status == 'rejected' || status == 'cancelled' ? c.danger : c.warning);
                      final cleanTitle = faDigits(stripEmojis('${p['description'] ?? p['code'] ?? ''}')).trim();
                      final method = _methodFa('${p['method'] ?? ''}');
                      final dateStr = faDigits('${p['created_jalali'] ?? ''}');
                      final codeStr = '${p['code'] ?? ''}';
                      final userName = '${p['user_name'] ?? ''}'.trim();
                      final userKaraId = '${p['user_kara_id'] ?? ''}'.trim();
                      final cardRaw = '${p['card_number'] ?? ''}'.trim();
                      final cardFormatted = cardRaw.isNotEmpty ? _formatCardDash(cardRaw) : '';
                      final receiptUrl = _resolveReceiptUrl('${p['receipt_url'] ?? ''}');

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => _openPaymentDetail(p),
                            child: KaraCard(
                              borderColor: isReview ? c.warning.withValues(alpha: 0.45) : c.cardBorder,
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Builder(builder: (_) {
                                    final fullTxt = cleanTitle.isEmpty ? codeStr : cleanTitle;
                                    final colonIdx = fullTxt.indexOf(':');
                                    final hasSplit = colonIdx > 0 && colonIdx < fullTxt.length - 1;
                                    final headTxt = hasSplit ? fullTxt.substring(0, colonIdx).trim() : fullTxt;
                                    final prodTxt = hasSplit ? fullTxt.substring(colonIdx + 1).trim() : '';
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                headTxt,
                                                style: TextStyle(
                                                  color: c.textPrimary,
                                                  fontSize: 13.4,
                                                  height: 1.4,
                                                  fontWeight: FontWeight.w900,
                                                  fontFamily: 'Shabnam',
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            KaraChip(
                                              label: _statusFa(status),
                                              color: statusColor,
                                              filled: true,
                                            ),
                                          ],
                                        ),
                                        if (prodTxt.isNotEmpty) ...[
                                          const SizedBox(height: 7),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                            decoration: BoxDecoration(
                                              color: statusColor.withValues(alpha: c.isDark ? 0.14 : 0.08),
                                              borderRadius: BorderRadius.circular(11),
                                              border: Border.all(color: statusColor.withValues(alpha: 0.28)),
                                            ),
                                            child: Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Padding(
                                                  padding: const EdgeInsets.only(top: 1.5),
                                                  child: Icon(Icons.inventory_2_rounded, size: 14, color: statusColor),
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    prodTxt,
                                                    style: TextStyle(
                                                      color: c.textPrimary,
                                                      fontSize: 12,
                                                      height: 1.45,
                                                      fontWeight: FontWeight.w800,
                                                      fontFamily: 'Shabnam',
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  }),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: c.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: c.cardBorder),
                                    ),
                                    child: Column(
                                      children: [
                                        if (userName.isNotEmpty) ...[
                                          Row(
                                            children: [
                                              Icon(Icons.person_outline_rounded, size: 13.5, color: c.textSecondary),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  userName,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                                                ),
                                              ),
                                              if (userKaraId.isNotEmpty)
                                                Directionality(
                                                  textDirection: TextDirection.ltr,
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: c.primary.withValues(alpha: 0.14),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: Text(
                                                      userKaraId,
                                                      style: TextStyle(fontFamily: 'Poppins', fontSize: 10, fontWeight: FontWeight.w800, color: c.primary),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          if ('${p['code'] ?? ''}'.trim().isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                Icon(Icons.confirmation_number_outlined, size: 13.5, color: const Color(0xFF38BDF8)),
                                                const SizedBox(width: 6),
                                                Text('کد پیگیری رسید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary)),
                                                const Spacer(),
                                                GestureDetector(
                                                  onTap: () {
                                                    Clipboard.setData(ClipboardData(text: '${p['code'] ?? ''}'));
                                                    karaToast(context, 'کد پیگیری کپی شد.');
                                                  },
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFF38BDF8).withValues(alpha: 0.14),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: Text(
                                                      '${p['code'] ?? ''}',
                                                      textDirection: TextDirection.ltr,
                                                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF38BDF8)),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                        if (cardFormatted.isNotEmpty) ...[
                                          if (userName.isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                                            const SizedBox(height: 6),
                                          ],
                                          Row(
                                            children: [
                                              Icon(Icons.credit_card_rounded, size: 13.5, color: c.primary),
                                              const SizedBox(width: 6),
                                              Text('کارت واریزکننده', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                                              const Spacer(),
                                              Directionality(
                                                textDirection: TextDirection.ltr,
                                                child: Text(
                                                  cardFormatted,
                                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.textPrimary),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        const SizedBox(height: 6),
                                        Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.55)),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Text(
                                              '${faFormatInt(num.tryParse('${p['amount'] ?? 0}') ?? 0)} تومان',
                                              style: TextStyle(color: c.primary, fontSize: 13.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                            ),
                                            const Spacer(),
                                            Text(
                                              '$method • $dateStr',
                                              style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (receiptUrl.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(10),
                                          child: Container(
                                            width: 48,
                                            height: 48,
                                            color: c.surface,
                                            child: Image.network(
                                              receiptUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) => Icon(Icons.receipt_rounded, color: c.textSecondary, size: 22),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            'تصویر رسید پیوست شده است (برای بررسی کلیک کنید)',
                                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w600, color: c.textSecondary),
                                          ),
                                        ),
                                        Icon(Icons.zoom_in_rounded, color: c.primary, size: 20),
                                      ],
                                    ),
                                  ],
                                  if (isReview) ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: KaraGhostButton(
                                            label: 'تأیید',
                                            icon: Icons.check_rounded,
                                            color: c.success,
                                            onPressed: () => _confirm(p, true),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: KaraGhostButton(
                                            label: 'رد کردن',
                                            icon: Icons.close_rounded,
                                            color: c.danger,
                                            onPressed: () async {
                                              final reason = await _askRejectReason(p);
                                              if (reason != null) _confirm(p, false, reason: reason);
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ).animate().fadeIn(delay: (i.clamp(0, 6) * 30).ms, duration: 220.ms).slideY(begin: 0.04, end: 0);
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

// =====================================================================================
// 7. bookings
// =====================================================================================

class _BookingsTab extends StatefulWidget {
  const _BookingsTab();

  @override
  State<_BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<_BookingsTab> {
  int _sub = 0; // 0: stays list, 1: add/edit stay, 2: bookings
  bool _loading = true;
  bool _saving = false;
  List<Map<String, dynamic>> _stays = [];
  List<Map<String, dynamic>> _bookings = [];

  int? _editingId;
  String _kind = 'villa';
  bool _active = true;
  bool _featured = false;
  bool _allowSmoking = false;
  bool _allowPets = false;
  bool _allowParty = false;
  final Set<String> _amenities = {'wifi', 'parking'};
  final List<String> _images = [];
  bool _uploadingImage = false;
  final _staySearchCtrl = TextEditingController();
  String _stayFilter = 'all';

  Future<void> _moderateStay(int id, Map<String, dynamic> body, String okMsg) async {
    try {
      await context.read<AppProvider>().api.adminModerateStay(id, body);
      if (mounted) karaToast(context, okMsg);
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'اعمال تغییر ناموفق بود.', error: true);
    }
  }

  String _resolveStayImgUrl(String raw) {
    final r = raw.trim();
    if (r.isEmpty) return '';
    if (r.startsWith('http://') || r.startsWith('https://')) return r;
    final base = context.read<AppProvider>().api.baseUrl;
    return r.startsWith('/') ? '$base$r' : '$base/$r';
  }

  Future<void> _pickStayImages() async {
    if (_uploadingImage) return;
    try {
      final picker = ImagePicker();
      List<XFile> picked = [];
      try {
        picked = await picker.pickMultiImage(imageQuality: 85);
      } catch (_) {
        final single = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
        if (single != null) picked = [single];
      }
      if (picked.isEmpty || !mounted) return;
      setState(() => _uploadingImage = true);
      final api = context.read<AppProvider>().api;
      int added = 0;
      for (final x in picked) {
        try {
          final res = await api.uploadFile('/api/forms/upload', 'file', x.path);
          final url = '${res['url'] ?? ''}'.trim();
          if (url.isNotEmpty) {
            if (mounted) {
              setState(() => _images.add(url));
              added++;
            }
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() => _uploadingImage = false);
      if (added > 0) {
        karaToast(context, '${faFormatInt(added)} تصویر با موفقیت آپلود شد.');
      } else {
        karaToast(context, 'آپلود تصویر ناموفق بود.', error: true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _uploadingImage = false);
        karaToast(context, 'انتخاب تصویر از گالری ناموفق بود.', error: true);
      }
    }
  }

  final _titleCtrl = TextEditingController();
  final _provinceCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _neighborhoodCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _discountCtrl = TextEditingController(text: '0');
  final _extraGuestCtrl = TextEditingController(text: '0');
  final _maxGuestsCtrl = TextEditingController(text: '4');
  final _bedroomsCtrl = TextEditingController(text: '2');
  final _bathroomsCtrl = TextEditingController(text: '1');
  final _areaCtrl = TextEditingController();
  final _minNightsCtrl = TextEditingController(text: '1');
  final _maxNightsCtrl = TextEditingController(text: '30');
  final _checkInCtrl = TextEditingController(text: '14:00');
  final _checkOutCtrl = TextEditingController(text: '12:00');
  final _descCtrl = TextEditingController();
  final _rulesCtrl = TextEditingController();
  final _cancelPolicyCtrl = TextEditingController();
  final _imageUrlCtrl = TextEditingController();

  static const _kindOptions = <({String id, String label})>[
    (id: 'villa', label: 'ویلا'),
    (id: 'suite', label: 'سوئیت'),
    (id: 'apartment', label: 'آپارتمان'),
    (id: 'cottage', label: 'کلبه'),
    (id: 'ecotourism', label: 'بوم‌گردی'),
    (id: 'hotel', label: 'هتل'),
  ];

  static const _amenityOptions = <({String id, String label, IconData icon})>[
    (id: 'wifi', label: 'اینترنت وای‌فای', icon: Icons.wifi_rounded),
    (id: 'parking', label: 'پارکینگ', icon: Icons.local_parking_rounded),
    (id: 'pool', label: 'استخر', icon: Icons.pool_rounded),
    (id: 'kitchen', label: 'آشپزخانه', icon: Icons.kitchen_rounded),
    (id: 'ac', label: 'سرمایش/گرمایش', icon: Icons.ac_unit_rounded),
    (id: 'bbq', label: 'باربیکیو', icon: Icons.outdoor_grill_rounded),
    (id: 'yard', label: 'حیاط اختصاصی', icon: Icons.park_rounded),
    (id: 'security', label: 'نگهبانی', icon: Icons.security_rounded),
    (id: 'terrace', label: 'تراس/بالکن', icon: Icons.balcony_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final ctrl in [
      _titleCtrl, _provinceCtrl, _cityCtrl, _addressCtrl, _neighborhoodCtrl,
      _priceCtrl, _discountCtrl, _extraGuestCtrl, _maxGuestsCtrl, _bedroomsCtrl,
      _bathroomsCtrl, _areaCtrl, _minNightsCtrl, _maxNightsCtrl, _checkInCtrl,
      _checkOutCtrl, _descCtrl, _rulesCtrl, _cancelPolicyCtrl, _imageUrlCtrl,
    ]) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final api = context.read<AppProvider>().api;
      final results = await Future.wait([
        api.get('/api/admin/stays'),
        api.adminBookings(),
      ]);
      if (!mounted) return;
      setState(() {
        _stays = _list(results[0]['items']);
        _bookings = _list(results[1]['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _resetForm() {
    _editingId = null;
    _kind = 'villa';
    _active = true;
    _featured = false;
    _allowSmoking = false;
    _allowPets = false;
    _allowParty = false;
    _amenities
      ..clear()
      ..addAll(['wifi', 'parking']);
    _images.clear();
    _titleCtrl.clear();
    _provinceCtrl.clear();
    _cityCtrl.clear();
    _addressCtrl.clear();
    _neighborhoodCtrl.clear();
    _priceCtrl.clear();
    _discountCtrl.text = '0';
    _extraGuestCtrl.text = '0';
    _maxGuestsCtrl.text = '4';
    _bedroomsCtrl.text = '2';
    _bathroomsCtrl.text = '1';
    _areaCtrl.clear();
    _minNightsCtrl.text = '1';
    _maxNightsCtrl.text = '30';
    _checkInCtrl.text = '14:00';
    _checkOutCtrl.text = '12:00';
    _descCtrl.clear();
    _rulesCtrl.clear();
    _cancelPolicyCtrl.clear();
    _imageUrlCtrl.clear();
  }

  void _editStay(Map<String, dynamic> s) {
    final specs = s['specs'] is Map ? Map<String, dynamic>.from(s['specs']) : <String, dynamic>{};
    setState(() {
      _editingId = int.tryParse('${s['id']}');
      _kind = '${s['kind'] ?? 'villa'}';
      _active = '${s['status'] ?? 'active'}' == 'active';
      _featured = s['featured'] == true;
      _allowSmoking = specs['smoking_allowed'] == true;
      _allowPets = specs['pets_allowed'] == true;
      _allowParty = specs['party_allowed'] == true;
      _amenities
        ..clear()
        ..addAll(((s['amenities'] as List?) ?? []).map((e) => '$e'));
      _images
        ..clear()
        ..addAll(((s['images'] as List?) ?? []).map((e) => '$e').where((e) => e.isNotEmpty));
      _titleCtrl.text = '${s['title'] ?? ''}';
      _provinceCtrl.text = '${specs['province'] ?? ''}';
      _cityCtrl.text = '${s['city'] ?? ''}';
      _addressCtrl.text = '${s['address'] ?? ''}';
      _neighborhoodCtrl.text = '${s['neighborhood'] ?? ''}';
      final p = int.tryParse('${s['price_per_night'] ?? 0}') ?? 0;
      _priceCtrl.text = p > 0 ? faFormatInt(p) : '';
      _discountCtrl.text = '${s['discount_percent'] ?? 0}';
      _extraGuestCtrl.text = '${specs['extra_guest_fee'] ?? 0}';
      _maxGuestsCtrl.text = '${s['max_guests'] ?? 4}';
      _bedroomsCtrl.text = '${specs['bedrooms'] ?? 2}';
      _bathroomsCtrl.text = '${specs['bathrooms'] ?? 1}';
      _areaCtrl.text = '${specs['area_sqm'] ?? ''}';
      _minNightsCtrl.text = '${specs['min_nights'] ?? 1}';
      _maxNightsCtrl.text = '${specs['max_nights'] ?? 30}';
      _checkInCtrl.text = '${specs['check_in'] ?? '14:00'}';
      _checkOutCtrl.text = '${specs['check_out'] ?? '12:00'}';
      _descCtrl.text = '${s['description'] ?? ''}';
      _rulesCtrl.text = '${specs['rules'] ?? ''}';
      _cancelPolicyCtrl.text = '${specs['cancel_policy'] ?? ''}';
      _sub = 1;
    });
  }

  int _parseDigits(String raw) {
    final norm = raw
        .replaceAll('۰', '0').replaceAll('۱', '1').replaceAll('۲', '2').replaceAll('۳', '3').replaceAll('۴', '4')
        .replaceAll('۵', '5').replaceAll('۶', '6').replaceAll('۷', '7').replaceAll('۸', '8').replaceAll('۹', '9')
        .replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(norm) ?? 0;
  }

  Future<void> _saveStay() async {
    final title = _titleCtrl.text.trim();
    final city = _cityCtrl.text.trim();
    if (title.isEmpty || city.isEmpty) {
      karaToast(context, 'عنوان اقامتگاه و نام شهر الزامی هستند.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/stays', {
        if (_editingId != null) 'id': _editingId,
        'title': title,
        'kind': _kind,
        'city': city,
        'address': _addressCtrl.text.trim(),
        'neighborhood': _neighborhoodCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'price_per_night': _parseDigits(_priceCtrl.text),
        'discount_percent': _parseDigits(_discountCtrl.text).clamp(0, 95),
        'max_guests': _parseDigits(_maxGuestsCtrl.text).clamp(1, 100),
        'amenities': _amenities.toList(),
        'images': _images,
        'active': _active,
        'featured': _featured,
        'specs': {
          'province': _provinceCtrl.text.trim(),
          'extra_guest_fee': _parseDigits(_extraGuestCtrl.text),
          'bedrooms': _parseDigits(_bedroomsCtrl.text),
          'bathrooms': _parseDigits(_bathroomsCtrl.text),
          'area_sqm': _parseDigits(_areaCtrl.text),
          'min_nights': _parseDigits(_minNightsCtrl.text).clamp(1, 90),
          'max_nights': _parseDigits(_maxNightsCtrl.text).clamp(1, 365),
          'check_in': _checkInCtrl.text.trim().isEmpty ? '14:00' : _checkInCtrl.text.trim(),
          'check_out': _checkOutCtrl.text.trim().isEmpty ? '12:00' : _checkOutCtrl.text.trim(),
          'rules': _rulesCtrl.text.trim(),
          'cancel_policy': _cancelPolicyCtrl.text.trim(),
          'smoking_allowed': _allowSmoking,
          'pets_allowed': _allowPets,
          'party_allowed': _allowParty,
        },
      });
      if (!mounted) return;
      karaToast(context, '${res['message'] ?? 'اقامتگاه ذخیره شد.'}');
      _resetForm();
      setState(() => _sub = 0);
      await _load();
    } catch (e) {
      if (!mounted) return;
      karaToast(context, e is KaraApiException ? e.message : 'ذخیره اقامتگاه ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleStay(int id) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/stays/$id/toggle', const {});
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'تغییر وضعیت اقامتگاه ناموفق بود.', error: true);
    }
  }

  Future<void> _deleteStay(int id) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/stays/$id/delete', const {});
      if (mounted) karaToast(context, 'اقامتگاه حذف شد.');
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف اقامتگاه ناموفق بود.', error: true);
    }
  }

  Widget _stayField(KaraColors c, String label, TextEditingController ctrl, {String? hint, int maxLines = 1, TextInputType? keyboard, bool ltr = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          maxLines: maxLines,
          keyboardType: keyboard,
          textDirection: ltr ? TextDirection.ltr : null,
          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            filled: true,
            fillColor: c.surface,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.primary, width: 1.4)),
          ),
        ),
      ],
    );
  }

  Widget _staySection(KaraColors c, {required String title, required IconData icon, required Color color, required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 17, color: color),
              ),
              const SizedBox(width: 8),
              Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));

    final subLabels = <({String label, IconData icon})>[
      (label: 'اقامتگاه‌ها (${faFormatInt(_stays.length)})', icon: Icons.villa_rounded),
      (label: 'رزروها (${faFormatInt(_bookings.length)})', icon: Icons.event_available_rounded),
      (label: 'تنظیمات', icon: Icons.tune_rounded),
    ];

    return Column(
      children: [
        // Sliding animated pill sub-tab bar
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Container(
            height: 48,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.cardBorder),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 12, offset: const Offset(0, 3)),
              ],
            ),
            child: LayoutBuilder(builder: (context, box) {
              final segW = box.maxWidth / subLabels.length;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    top: 0,
                    bottom: 0,
                    right: _sub * segW,
                    width: segW,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFEC4899), Color(0xFFF97316)],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(color: const Color(0xFFEC4899).withValues(alpha: 0.32), blurRadius: 10, offset: const Offset(0, 3)),
                        ],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: List.generate(subLabels.length, (idx) {
                        final sel = _sub == idx;
                        return Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              setState(() {
                                _sub = idx;
                              });
                            },
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(subLabels[idx].icon, size: 15, color: sel ? Colors.white : c.textSecondary),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      subLabels[idx].label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontFamilyFallback: const ['Shabnam'],
                                        fontSize: 10.5,
                                        fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                                        color: sel ? Colors.white : c.textSecondary,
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
                  ),
                ],
              );
            }),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(anim),
                child: child,
              ),
            ),
            child: _sub == 0
                ? _buildStaysList(c)
                : (_sub == 1 ? _buildBookingsList(c) : const KaraStaySettingsPanel()),
          ),
        ),
      ],
    );
  }

  Widget _miniStayBadge(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(
          label,
          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.5, fontWeight: FontWeight.w800, color: color),
        ),
      );

  Widget _kpiStayCard(KaraColors c, {required String label, required String value, required IconData icon, required Color color}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white.withValues(alpha: 0.08), Colors.white.withValues(alpha: 0.03)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.35), width: 1.1),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: Colors.white.withValues(alpha: 0.72), fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStaysList(KaraColors c) {
    final activeCount = _stays.where((s) => '${s['status'] ?? 'active'}' == 'active').length;
    final pendingCount = _stays.where((s) => '${s['status'] ?? ''}' == 'pending').length;
    final bookingCount = _bookings.where((b) => '${b['status'] ?? ''}' != 'cancelled').length;
    final totalRev = _bookings.fold<int>(0, (sum, b) => sum + ('${b['status'] ?? ''}' == 'cancelled' ? 0 : (int.tryParse('${b['total'] ?? 0}') ?? 0)));
    final revLabel = totalRev >= 1000000
        ? '${faDigits((totalRev / 1000000).toStringAsFixed(1))} م'
        : faFormatInt(totalRev);

    final q = _staySearchCtrl.text.trim().toLowerCase();
    final filtered = _stays.where((s) {
      if (_stayFilter == 'pending' && '${s['status'] ?? ''}' != 'pending') return false;
      if (_stayFilter == 'premium' && s['premium'] != true && s['featured'] != true) return false;
      if (_stayFilter == 'instant' && s['instant_book'] != true) return false;
      if (_stayFilter == 'discount' && (int.tryParse('${s['discount_percent'] ?? 0}') ?? 0) <= 0) return false;
      if (q.isNotEmpty) {
        final hay = '${s['title'] ?? ''} ${s['city'] ?? ''} ${s['host_kara_id'] ?? ''} ${s['host_name'] ?? ''}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    final filterChips = <({String id, String label})>[
      (id: 'all', label: 'همه (${faFormatInt(_stays.length)})'),
      (id: 'pending', label: 'در انتظار (${faFormatInt(pendingCount)})'),
      (id: 'premium', label: 'ممتاز'),
      (id: 'instant', label: 'رزرو فوری'),
      (id: 'discount', label: 'تخفیف‌دار'),
    ];

    return RefreshIndicator(
      key: const ValueKey('stays_list'),
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          // Luxurious Dark Command-Center KPI Hub
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 20, offset: const Offset(0, 8)),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFEC4899), Color(0xFFF97316)]),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Icons.villa_rounded, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مرکز مدیریت اقامتگاه‌ها', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: Colors.white)),
                          Text('آمار زنده اقامتگاه‌ها، رزروها و درآمد', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: Colors.white70)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _kpiStayCard(c, label: 'اقامتگاه فعال', value: faFormatInt(activeCount), icon: Icons.villa_rounded, color: const Color(0xFF10B981)),
                    const SizedBox(width: 8),
                    _kpiStayCard(c, label: 'در انتظار تأیید', value: faFormatInt(pendingCount), icon: Icons.hourglass_top_rounded, color: const Color(0xFFF59E0B)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _kpiStayCard(c, label: 'رزروهای فعال', value: faFormatInt(bookingCount), icon: Icons.event_available_rounded, color: const Color(0xFF38BDF8)),
                    const SizedBox(width: 8),
                    _kpiStayCard(c, label: 'درآمد کل', value: revLabel, icon: Icons.account_balance_wallet_rounded, color: const Color(0xFFF472B6)),
                  ],
                ),
              ],
            ),
          ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.06, end: 0),
          const SizedBox(height: 12),
          // Single clean CTA Row (NO duplicate tab, NO «ویزارد ۱۷ مرحله»)
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFEC4899), Color(0xFFF97316)]),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [BoxShadow(color: const Color(0xFFEC4899).withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4))],
                  ),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final added = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(builder: (_) => const StayWizardScreen()),
                      );
                      if (added == true) _load();
                    },
                    icon: const Icon(Icons.add_home_work_rounded, size: 19),
                    label: const Text(
                      'ثبت اقامتگاه جدید',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.primary,
                    side: BorderSide(color: c.primary.withValues(alpha: 0.45), width: 1.3),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const StayScreen()),
                  ),
                  icon: const Icon(Icons.visibility_rounded, size: 17),
                  label: const Text(
                    'نمای کاربر',
                    maxLines: 1,
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Search Bar
          TextField(
            controller: _staySearchCtrl,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
            decoration: InputDecoration(
              hintText: 'جستجو در نام اقامتگاه، شهر یا کد میزبان...',
              hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary),
              prefixIcon: Icon(Icons.search_rounded, color: c.primary, size: 20),
              suffixIcon: _staySearchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() => _staySearchCtrl.clear()),
                    )
                  : null,
              filled: true,
              fillColor: c.card,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
            ),
          ),
          const SizedBox(height: 8),
          // Filter Chips
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filterChips.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final f = filterChips[i];
                final sel = _stayFilter == f.id;
                return ChoiceChip(
                  selected: sel,
                  selectedColor: const Color(0xFF0F172A),
                  backgroundColor: c.card,
                  side: BorderSide(color: sel ? const Color(0xFF0F172A) : c.cardBorder),
                  label: Text(
                    f.label,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontFamilyFallback: const ['Shabnam'],
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: sel ? Colors.white : c.textSecondary,
                    ),
                  ),
                  onSelected: (_) => setState(() => _stayFilter = f.id),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: KaraEmpty(
                icon: Icons.villa_outlined,
                title: 'هنوز اقامتگاهی ثبت نشده است',
                message: 'با دکمه «ثبت اقامتگاه جدید» اولین اقامتگاه را با عکس، نرخ فصلی و قوانین اضافه کنید.',
              ),
            )
          else
            ...filtered.map((s) {
              final id = int.tryParse('${s['id']}') ?? 0;
              final status = '${s['status'] ?? 'active'}';
              final active = status == 'active';
              final isPending = status == 'pending';
              final isPremium = s['premium'] == true || s['featured'] == true;
              final isInstant = s['instant_book'] == true;
              final disc = int.tryParse('${s['discount_percent'] ?? 0}') ?? 0;
              final rating = double.tryParse('${s['rating'] ?? 0}') ?? 0;
              final imgs = ((s['images'] as List?) ?? []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
              final price = int.tryParse('${s['price_per_night'] ?? 0}') ?? 0;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isPending
                        ? const Color(0xFFF59E0B).withValues(alpha: 0.55)
                        : (active ? c.cardBorder : c.danger.withValues(alpha: 0.35)),
                  ),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 3)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 78,
                            height: 78,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                imgs.isNotEmpty
                                    ? Image.network(imgs.first, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: c.surface, child: Icon(Icons.villa_rounded, color: c.primary, size: 30)))
                                    : Container(color: c.surface, child: Icon(Icons.villa_rounded, color: c.primary, size: 30)),
                                if (disc > 0)
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                      decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(6)),
                                      child: Text('${faFormatInt(disc)}٪', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white)),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 5,
                                runSpacing: 4,
                                children: [
                                  if (isPending)
                                    _miniStayBadge('در انتظار تأیید', const Color(0xFFF59E0B)),
                                  if (isPremium)
                                    _miniStayBadge('ممتاز', const Color(0xFFD97706)),
                                  if (isInstant)
                                    _miniStayBadge('رزرو فوری', const Color(0xFF10B981)),
                                  if (!active && !isPending)
                                    _miniStayBadge('غیرفعال', c.danger),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text('${s['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                              const SizedBox(height: 3),
                              Text(
                                '${s['city'] ?? ''} · میزبان: ${s['host_kara_id'] ?? 'K-$id'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text('${faFormatInt(price)} تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w900, color: c.primary)),
                                  const Spacer(),
                                  const Icon(Icons.star_rounded, size: 14, color: Color(0xFFF59E0B)),
                                  Text(faDigits(rating.toStringAsFixed(1)), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: active,
                          activeColor: c.success,
                          onChanged: (_) => _toggleStay(id),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (isPending) ...[
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                minimumSize: const Size.fromHeight(36),
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () => _moderateStay(id, {'action': 'approve'}, 'اقامتگاه تأیید و منتشر شد.'),
                              icon: const Icon(Icons.check_rounded, size: 15),
                              label: const Text('تأیید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800)),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ] else ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: isPremium ? const Color(0xFFD97706) : c.textSecondary,
                                side: BorderSide(color: isPremium ? const Color(0xFFF59E0B) : c.cardBorder),
                                minimumSize: const Size.fromHeight(36),
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () => _moderateStay(id, {'premium': !isPremium}, isPremium ? 'نشان ممتاز برداشته شد.' : 'نشان ممتاز فعال شد.'),
                              icon: Icon(isPremium ? Icons.star_rounded : Icons.star_outline_rounded, size: 15),
                              label: const Text('ممتاز', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.primary,
                              side: BorderSide(color: c.primary.withValues(alpha: 0.4)),
                              minimumSize: const Size.fromHeight(36),
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StayDetailScreen(listingId: id, initialData: s))),
                            icon: const Icon(Icons.visibility_outlined, size: 15),
                            label: const Text('مشاهده', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.textPrimary,
                              side: BorderSide(color: c.cardBorder),
                              minimumSize: const Size.fromHeight(36),
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () async {
                              final updated = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(builder: (_) => StayWizardScreen(existingStay: s, isAdminEdit: true)),
                              );
                              if (updated == true) _load();
                            },
                            icon: const Icon(Icons.edit_rounded, size: 15),
                            label: const Text('ویرایش', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _deleteStay(id),
                          icon: Icon(Icons.delete_outline_rounded, size: 19, color: c.danger),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildStayForm(KaraColors c) {
    return ListView(
      key: const ValueKey('stay_form'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      physics: const BouncingScrollPhysics(),
      children: [
        _staySection(
          c,
          title: 'مشخصات اصلی اقامتگاه',
          icon: Icons.home_work_rounded,
          color: const Color(0xFFEC4899),
          children: [
            _stayField(c, 'عنوان اقامتگاه *', _titleCtrl, hint: 'مثلاً ویلا ساحلی مدرن با استخر آبگرم'),
            const SizedBox(height: 10),
            Text('نوع اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _kindOptions.map((k) {
                final sel = _kind == k.id;
                return ChoiceChip(
                  label: Text(k.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: sel ? Colors.white : c.textPrimary)),
                  selected: sel,
                  selectedColor: const Color(0xFFEC4899),
                  backgroundColor: c.surface,
                  onSelected: (_) => setState(() => _kind = k.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _stayField(c, 'استان', _provinceCtrl, hint: 'مازندران')),
                const SizedBox(width: 8),
                Expanded(child: _stayField(c, 'شهر *', _cityCtrl, hint: 'رامسر')),
              ],
            ),
            const SizedBox(height: 10),
            _stayField(c, 'محله / منطقه', _neighborhoodCtrl, hint: 'ساحل نقره‌ای'),
            const SizedBox(height: 10),
            _stayField(c, 'آدرس کامل', _addressCtrl, hint: 'بلوار ساحلی، خیابان...'),
          ],
        ),
        _staySection(
          c,
          title: 'قیمت‌گذاری و ظرفیت',
          icon: Icons.payments_rounded,
          color: const Color(0xFF10B981),
          children: [
            Row(
              children: [
                Expanded(child: _stayField(c, 'قیمت هر شب (تومان)', _priceCtrl, keyboard: TextInputType.number, ltr: true)),
                const SizedBox(width: 8),
                Expanded(child: _stayField(c, 'درصد تخفیف (%)', _discountCtrl, keyboard: TextInputType.number, ltr: true)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _stayField(c, 'هزینه نفر اضافه (تومان)', _extraGuestCtrl, keyboard: TextInputType.number, ltr: true)),
                const SizedBox(width: 8),
                Expanded(child: _stayField(c, 'حداکثر مهمان', _maxGuestsCtrl, keyboard: TextInputType.number, ltr: true)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _stayField(c, 'تعداد اتاق', _bedroomsCtrl, keyboard: TextInputType.number, ltr: true)),
                const SizedBox(width: 8),
                Expanded(child: _stayField(c, 'سرویس بهداشتی', _bathroomsCtrl, keyboard: TextInputType.number, ltr: true)),
                const SizedBox(width: 8),
                Expanded(child: _stayField(c, 'متراژ (متر)', _areaCtrl, keyboard: TextInputType.number, ltr: true)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _stayField(c, 'حداقل شب', _minNightsCtrl, keyboard: TextInputType.number, ltr: true)),
                const SizedBox(width: 8),
                Expanded(child: _stayField(c, 'حداکثر شب', _maxNightsCtrl, keyboard: TextInputType.number, ltr: true)),
              ],
            ),
          ],
        ),
        _staySection(
          c,
          title: 'امکانات اقامتگاه',
          icon: Icons.check_circle_outline_rounded,
          color: const Color(0xFF3B82F6),
          children: [
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: _amenityOptions.map((a) {
                final sel = _amenities.contains(a.id);
                return FilterChip(
                  avatar: Icon(a.icon, size: 15, color: sel ? Colors.white : c.textSecondary),
                  label: Text(a.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: sel ? Colors.white : c.textPrimary)),
                  selected: sel,
                  selectedColor: const Color(0xFF3B82F6),
                  backgroundColor: c.surface,
                  checkmarkColor: Colors.white,
                  onSelected: (v) => setState(() => v ? _amenities.add(a.id) : _amenities.remove(a.id)),
                );
              }).toList(),
            ),
          ],
        ),
        _staySection(
          c,
          title: 'تصاویر اقامتگاه',
          icon: Icons.photo_library_rounded,
          color: const Color(0xFFF59E0B),
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _uploadingImage ? null : _pickStayImages,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [const Color(0xFFF59E0B).withValues(alpha: 0.12), c.surface],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                      width: 1.3,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_uploadingImage) ...[
                        const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(strokeWidth: 2.6, color: Color(0xFFF59E0B)),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'در حال آپلود تصاویر اقامتگاه...',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: c.textPrimary),
                        ),
                      ] else ...[
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.add_photo_alternate_rounded, color: Color(0xFFF59E0B), size: 26),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'انتخاب عکس',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _images.isEmpty
                              ? 'می‌توانید چند تصویر با کیفیت را همزمان انتخاب کنید'
                              : '${faFormatInt(_images.length)} تصویر اضافه شده — برای افزودن بیشتر کلیک کنید',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (_images.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _images.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 9),
                  itemBuilder: (_, idx) {
                    final imgUrl = _resolveStayImgUrl(_images[idx]);
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 104,
                            height: 92,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: idx == 0 ? const Color(0xFFF59E0B) : c.cardBorder,
                                width: idx == 0 ? 1.8 : 1,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Image.network(
                              imgUrl,
                              width: 104,
                              height: 92,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(width: 104, height: 92, color: c.surface, child: Icon(Icons.broken_image_rounded, color: c.textSecondary)),
                            ),
                          ),
                        ),
                        if (idx == 0)
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'کاور',
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white),
                              ),
                            ),
                          ),
                        Positioned(
                          top: 4,
                          left: 4,
                          child: InkWell(
                            onTap: () => setState(() => _images.removeAt(idx)),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                              child: const Icon(Icons.close_rounded, size: 13, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ).animate().fadeIn(duration: 200.ms).scale(begin: const Offset(0.9, 0.9), end: const Offset(1, 1));
                  },
                ),
              ),
            ],
          ],
        ),
        _staySection(
          c,
          title: 'توضیحات، ساعت ورود و قوانین',
          icon: Icons.gavel_rounded,
          color: const Color(0xFF8B5CF6),
          children: [
            Row(
              children: [
                Expanded(child: _stayField(c, 'ساعت ورود (Check-in)', _checkInCtrl, ltr: true)),
                const SizedBox(width: 8),
                Expanded(child: _stayField(c, 'ساعت خروج (Check-out)', _checkOutCtrl, ltr: true)),
              ],
            ),
            const SizedBox(height: 10),
            _stayField(c, 'توضیحات کامل اقامتگاه', _descCtrl, hint: 'معرفی کامل، دسترسی‌ها، چشم‌انداز و ویژگی‌های خاص...', maxLines: 3),
            const SizedBox(height: 10),
            _stayField(c, 'قوانین و مقررات اقامتگاه', _rulesCtrl, hint: 'مقررات نظافت، تحویل کلید، همراه داشتن کارت ملی...', maxLines: 3),
            const SizedBox(height: 10),
            _stayField(c, 'شرایط و قوانین کنسلی', _cancelPolicyCtrl, hint: 'درصد جریمه لغو رزرو و مهلت اعلام...', maxLines: 2),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text('مصرف دخانیات مجاز است', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
              value: _allowSmoking,
              onChanged: (v) => setState(() => _allowSmoking = v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text('ورود حیوان خانگی مجاز است', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
              value: _allowPets,
              onChanged: (v) => setState(() => _allowPets = v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text('برگزاری مهمانی مجاز است', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
              value: _allowParty,
              onChanged: (v) => setState(() => _allowParty = v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text('نمایش در بخش ویژه / پیشنهادی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
              value: _featured,
              onChanged: (v) => setState(() => _featured = v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text('اقامتگاه فعال و قابل رزرو باشد', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: c.textPrimary)),
              value: _active,
              activeColor: c.success,
              onChanged: (v) => setState(() => _active = v),
            ),
          ],
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
            foregroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
          onPressed: _saving ? null : _saveStay,
          icon: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.save_rounded, size: 20),
          label: Text(
            _saving ? 'در حال ذخیره...' : (_editingId != null ? 'ذخیره تغییرات اقامتگاه' : 'انتشار و ثبت اقامتگاه'),
            style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _buildBookingsList(KaraColors c) {
    if (_bookings.isEmpty) {
      return const KaraEmpty(
        key: ValueKey('bookings_empty'),
        icon: Icons.event_busy_rounded,
        title: 'رزروی ثبت نشده است',
        message: 'رزروهای اقامتگاه‌ها در این بخش نمایش داده می‌شوند.',
      );
    }
    return RefreshIndicator(
      key: const ValueKey('bookings_list'),
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _bookings.length,
        itemBuilder: (context, i) {
          final b = _bookings[i];
          final bid = int.tryParse('${b['id'] ?? 0}') ?? 0;
          final st = '${b['status'] ?? 'pending'}';
          final instantBook = b['instant_book'] == true;
          final invCode = '${b['invoice_code'] ?? ''}'.trim();
          final adminNote = '${b['admin_note'] ?? ''}'.trim();
          final totalAmt = num.tryParse('${b['total'] ?? b['total_price'] ?? 0}') ?? 0;
          final (String stLabel, Color stColor, IconData stIcon) = switch (st) {
            'awaiting_payment' || 'approved' => ('تأیید میزبان • آماده پرداخت', const Color(0xFF6366F1), Icons.payments_rounded),
            'payment_review' => ('در حال بررسی رسید', const Color(0xFF8B5CF6), Icons.receipt_long_rounded),
            'confirmed' => ('تأیید نهایی و قطعی', const Color(0xFF10B981), Icons.verified_rounded),
            'completed' => ('تکمیل شده', const Color(0xFF0EA5E9), Icons.done_all_rounded),
            'rejected' => ('رد شده توسط میزبان', const Color(0xFFEF4444), Icons.block_rounded),
            'cancelled' => ('لغو شده', const Color(0xFFEF4444), Icons.cancel_rounded),
            _ => ('در انتظار تأیید میزبان', const Color(0xFFF59E0B), Icons.hourglass_top_rounded),
          };
          Future<void> setStatus(String next, String okMsg, {String note = ''}) async {
            try {
              await context.read<AppProvider>().api.adminUpdateBookingStatus(bid, next, adminNote: note);
              if (mounted) karaToast(context, okMsg);
              await _load();
            } catch (_) {
              if (mounted) karaToast(context, 'تغییر وضعیت رزرو ناموفق بود.', error: true);
            }
          }
          Future<void> promptReject(String targetStatus, String titleText, String okMsg) async {
            final ctrl = TextEditingController();
            final res = await showDialog<String>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: c.card,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                title: Text(
                  titleText,
                  style: TextStyle(color: c.textPrimary, fontSize: 15, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                ),
                content: TextField(
                  controller: ctrl,
                  maxLines: 3,
                  style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  decoration: InputDecoration(
                    hintText: 'دلیل یا توضیح برای مهمان (اختیاری)...',
                    hintStyle: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                    filled: true,
                    fillColor: c.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text('انصراف', style: TextStyle(color: c.textSecondary, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                    child: const Text('ثبت رد / لغو', style: TextStyle(color: Colors.white, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            );
            ctrl.dispose();
            if (res == null) return;
            await setStatus(targetStatus, okMsg, note: res);
          }
          final isPendingHost = st == 'pending' || st == 'awaiting_host';
          final isAwaitingPay = st == 'awaiting_payment' || st == 'approved';
          final isPayReview = st == 'payment_review';
          final isDone = st == 'cancelled' || st == 'rejected' || st == 'completed';
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: KaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: stColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(stIcon, color: stColor, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${b['title'] ?? ''}',
                              style: TextStyle(color: c.textPrimary, fontSize: 13.8, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  'کد: ${b['code'] ?? ''}',
                                  style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: (instantBook ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    instantBook ? 'رزرو آنی' : 'تأیید میزبان',
                                    style: TextStyle(
                                      color: instantBook ? const Color(0xFF059669) : const Color(0xFFD97706),
                                      fontSize: 9.8,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'Poppins',
                                      fontFamilyFallback: const ['Shabnam'],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _miniStayBadge(stLabel, stColor),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.person_outline_rounded, size: 15, color: c.textSecondary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${b['guest_name'] ?? '-'}  •  ${b['guest_phone'] ?? '-'}',
                                style: TextStyle(color: c.textPrimary, fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Icon(Icons.calendar_month_rounded, size: 15, color: c.textSecondary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${b['check_in_jalali'] ?? ''} تا ${b['check_out_jalali'] ?? ''} • ${karaDigits('${b['nights'] ?? 0}')} شب • ${karaDigits('${b['guests'] ?? 1}')} مهمان',
                                style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(Icons.account_balance_wallet_outlined, size: 15, color: c.primary),
                            const SizedBox(width: 6),
                            Text(
                              '${karaDigits(karaMoney(totalAmt))} تومان',
                              style: TextStyle(color: c.primary, fontSize: 13.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                            if (invCode.isNotEmpty) ...[
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'فاکتور: $invCode',
                                  style: const TextStyle(color: Color(0xFF7C3AED), fontSize: 10.2, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (adminNote.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: stColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: stColor.withValues(alpha: 0.25)),
                      ),
                      child: Text(
                        'یادداشت ادمین: $adminNote',
                        style: TextStyle(color: c.textPrimary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      ),
                    ),
                  ],
                  if (isAwaitingPay) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.28)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFF6366F1)),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'تأیید میزبان ثبت شد؛ منتظر پرداخت مهمان از بخش «سرویس‌ها و سفارش‌های من».',
                              style: TextStyle(color: Color(0xFF4F46E5), fontSize: 11.2, fontWeight: FontWeight.w600, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (isPayReview) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.30)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.receipt_long_rounded, size: 16, color: Color(0xFF8B5CF6)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              invCode.isNotEmpty
                                  ? 'رسید پرداخت ($invCode) ارسال شده است. از بخش مالی/رسیدها تأیید کنید تا رزرو خودکار قطعی شود.'
                                  : 'رسید پرداخت ارسال شده است. از بخش مالی/رسیدها تأیید کنید تا رزرو خودکار قطعی شود.',
                              style: const TextStyle(color: Color(0xFF7C3AED), fontSize: 11.2, fontWeight: FontWeight.w600, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (!isDone) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (isPendingHost) ...[
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                minimumSize: const Size.fromHeight(38),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                              ),
                              onPressed: () => setStatus('awaiting_payment', 'تأیید میزبان ثبت شد و درگاه پرداخت برای مهمان باز شد (نوتیف + پیامک ارسال گردید).'),
                              icon: const Icon(Icons.verified_rounded, size: 16, color: Colors.white),
                              label: const Text(
                                'تأیید میزبان (باز کردن پرداخت)',
                                style: TextStyle(color: Colors.white, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.danger,
                                side: BorderSide(color: c.danger.withValues(alpha: 0.45)),
                                minimumSize: const Size.fromHeight(38),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                              ),
                              onPressed: () => promptReject('rejected', 'رد درخواست رزرو', 'رزرو رد شد و به مهمان اطلاع داده شد.'),
                              icon: const Icon(Icons.close_rounded, size: 16),
                              label: const Text('رد / لغو', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.2, fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ] else if (isAwaitingPay) ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF10B981),
                                side: const BorderSide(color: Color(0xFF10B981)),
                                minimumSize: const Size.fromHeight(38),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                              ),
                              onPressed: () => setStatus('confirmed', 'رزرو به صورت دستی قطعی شد.'),
                              icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                              label: const Text('قطعی کردن', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.2, fontWeight: FontWeight.w800)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.danger,
                                side: BorderSide(color: c.danger.withValues(alpha: 0.45)),
                                minimumSize: const Size.fromHeight(38),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                              ),
                              onPressed: () => promptReject('cancelled', 'لغو رزرو', 'رزرو لغو شد و به مهمان اطلاع داده شد.'),
                              icon: const Icon(Icons.close_rounded, size: 16),
                              label: const Text('لغو', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.2, fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ] else if (st == 'confirmed') ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF0EA5E9),
                                side: const BorderSide(color: Color(0xFF0EA5E9)),
                                minimumSize: const Size.fromHeight(38),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                              ),
                              onPressed: () => setStatus('completed', 'رزرو به عنوان تکمیل‌شده ثبت شد.'),
                              icon: const Icon(Icons.done_all_rounded, size: 16),
                              label: const Text('تکمیل شد', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.danger,
                                side: BorderSide(color: c.danger.withValues(alpha: 0.45)),
                                minimumSize: const Size.fromHeight(38),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                              ),
                              onPressed: () => promptReject('cancelled', 'لغو رزرو قطعی', 'رزرو لغو شد و به مهمان اطلاع داده شد.'),
                              icon: const Icon(Icons.close_rounded, size: 16),
                              label: const Text('لغو', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =====================================================================================
// 8. settings
// =====================================================================================

class _SettingsTab extends StatefulWidget {
  const _SettingsTab();

  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  final _values = <String, TextEditingController>{};
  final _events = <String, bool>{};
  bool _loading = true;
  bool _saving = false;
  String? _activeSection;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static const _sections = <({String id, String title, String subtitle, IconData icon, Color color})>[
    (
      id: 'auth',
      title: 'احراز هویت و دسترسی',
      subtitle: 'ورود پیامکی، گوگل، مدیران و نشست ادمین',
      icon: Icons.verified_user_rounded,
      color: Color(0xFF3B82F6),
    ),
    (
      id: 'ai',
      title: 'دستیار هوشمند (AI)',
      subtitle: 'مدل، آدرس سرویس و دستورالعمل هوشمند',
      icon: Icons.auto_awesome_rounded,
      color: Color(0xFF8B5CF6),
    ),
    (
      id: 'general',
      title: 'عمومی و برند',
      subtitle: 'اطلاعات برند، پشتیبانی، شبکه‌های اجتماعی و نسخه اپ',
      icon: Icons.tune_rounded,
      color: Color(0xFF06B6D4),
    ),
  ];

  /// The settings the panel exposes, grouped by section.
  static const _fields = <_Field>[
    _Field('kara_otp_enabled', 'ورود با کد یک‌بار مصرف', _Kind.bool, 'auth'),
    _Field('kara_google_enabled', 'ورود با گوگل', _Kind.bool, 'auth'),
    _Field('kara_admin_users', 'کاربران مدیر (جداشده با کاما)', _Kind.text, 'auth'),
    _Field('kara_admin_session_hours', 'مدت نشست ادمین (ساعت)', _Kind.number, 'auth'),

    _Field('kara_wallet_min', 'حداقل شارژ (تومان)', _Kind.number, 'wallet'),
    _Field('kara_wallet_max', 'حداکثر شارژ (تومان)', _Kind.number, 'wallet'),
    _Field('kara_wallet_presets', 'مقادیر پیشنهادی شارژ (تومان)', _Kind.list, 'wallet'),
    _Field('card_enabled', 'پرداخت کارت‌به‌کارت', _Kind.bool, 'wallet'),
    _Field('zarinpal_enabled', 'درگاه زرین‌پال', _Kind.bool, 'wallet'),
    _Field('zarinpal_sandbox', 'زرین‌پال آزمایشی', _Kind.bool, 'wallet'),
    _Field('cubepay_enabled', 'درگاه کوبی‌پی', _Kind.bool, 'wallet'),
    _Field('nowpayments_enabled', 'درگاه کریپتو', _Kind.bool, 'wallet'),
    _Field('nowpayments_currencies', 'ارزهای کریپتو', _Kind.list, 'wallet'),

    _Field('kara_ai_chat_enabled', 'دستیار هوشمند فعال باشد', _Kind.bool, 'ai'),
    _Field('kara_ai_system_prompt', 'دستورالعمل دستیار هوشمند', _Kind.text, 'ai'),
    _Field('ai_enabled', 'هوش مصنوعی فعال باشد', _Kind.bool, 'ai'),
    _Field('ai_model', 'مدل هوش مصنوعی', _Kind.text, 'ai'),
    _Field('ai_base_url', 'آدرس سرویس هوش مصنوعی', _Kind.text, 'ai'),

    _Field('kara_brand', 'نام برند (انگلیسی)', _Kind.text, 'general'),
    _Field('kara_brand_fa', 'نام برند (فارسی)', _Kind.text, 'general'),
    _Field('kara_support_phone', 'تلفن پشتیبانی', _Kind.text, 'general'),
    _Field('kara_support_email', 'ایمیل پشتیبانی', _Kind.text, 'general'),
    _Field('kara_telegram', 'کانال تلگرام', _Kind.text, 'general'),
    _Field('kara_instagram', 'اینستاگرام', _Kind.text, 'general'),
    _Field('kara_push_enabled', 'اعلان درون‌برنامه‌ای', _Kind.bool, 'general'),
    _Field('kara_maintenance', 'حالت تعمیرات', _Kind.bool, 'general'),
    _Field('kara_app_version', 'نسخه اپلیکیشن', _Kind.text, 'general'),
    _Field('kara_server_version', 'نسخه سرور', _Kind.text, 'general'),
  ];

  /// The SMS events are a map on the server, so they get their own switches
  /// instead of a text box.
  static const _smsEvents = <String, String>{
    'login': 'ورود به حساب',
    'purchase': 'خرید سرویس',
    'renewal': 'تمدید سرویس',
    'payment_ok': 'پرداخت موفق',
    'payment_fail': 'پرداخت ناموفق',
    'ticket_new': 'تیکت جدید',
    'ticket_reply': 'پاسخ پشتیبانی',
    'topup': 'شارژ کیف‌پول',
    'ad_new': 'آگهی جدید',
    'ad_approved': 'تأیید آگهی',
    'ad_rejected': 'رد آگهی',
    'booking': 'رزرو اقامت',
  };

  @override
  void dispose() {
    for (final ctrl in _values.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminSettings();
      final map = (data['settings'] as Map?) ?? const {};
      for (final f in _fields) {
        final value = map[f.key];
        _values[f.key] = TextEditingController(text: _display(f.kind, value));
      }
      final rawEvents = map['kara_sms_events'];
      for (final key in _smsEvents.keys) {
        _events[key] = rawEvents is Map ? rawEvents[key] == true : false;
      }
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  static String _asciiDigits(String s) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final buf = StringBuffer();
    for (final r in s.runes) {
      final ch = String.fromCharCode(r);
      final iFa = fa.indexOf(ch);
      final iAr = ar.indexOf(ch);
      if (iFa >= 0) {
        buf.write(iFa);
      } else if (iAr >= 0) {
        buf.write(iAr);
      } else {
        buf.write(ch);
      }
    }
    return buf.toString();
  }

  /// Renders a server value for editing: numbers formatted with Persian digits + commas.
  static String _display(_Kind kind, Object? value) {
    if (value == null) return '';
    if (kind == _Kind.number) {
      final n = num.tryParse('$value');
      return n == null ? '$value' : faFormatInt(n);
    }
    if (kind == _Kind.list) {
      if (value is List) {
        return value.map((e) {
          final n = num.tryParse('$e');
          return n != null ? faFormatInt(n) : '$e';
        }).join('، ');
      }
      return '$value';
    }
    return '$value';
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final payload = <String, dynamic>{};
    for (final f in _fields) {
      final ctrl = _values[f.key];
      if (ctrl == null) continue;
      switch (f.kind) {
        case _Kind.bool:
          payload[f.key] = ctrl.text.trim().toLowerCase() == 'true' || ctrl.text.trim() == '1';
          break;
        case _Kind.number:
          final clean = _asciiDigits(ctrl.text).replaceAll(RegExp(r'[^0-9\-]'), '');
          payload[f.key] = int.tryParse(clean) ?? 0;
          break;
        case _Kind.list:
          payload[f.key] = ctrl.text
              .split(RegExp(r'[،,]'))
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .map((e) {
                final clean = _asciiDigits(e).replaceAll(RegExp(r'[^0-9]'), '');
                return clean.isNotEmpty && RegExp(r'^[0-9]+$').hasMatch(clean) ? int.parse(clean) : e;
              })
              .toList();
          break;
        case _Kind.text:
          payload[f.key] = ctrl.text.trim();
          break;
      }
    }
    payload['kara_sms_events'] = Map<String, bool>.from(_events);
    try {
      await context.read<AppProvider>().api.adminSaveSettings(payload);
      if (!mounted) return;
      karaToast(context, 'تنظیمات ذخیره شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'ذخیره تنظیمات ناموفق بود: ${_extractError(e)}', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));

    if (_activeSection == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          const KaraSectionTitle(
            title: 'مدیریت تنظیمات اپلیکیشن',
            subtitle: 'برای ویرایش، بخش مورد نظر را انتخاب کنید',
            icon: Icons.tune_rounded,
          ),
          ..._sections.map((sec) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => setState(() => _activeSection = sec.id),
                  child: KaraCard(
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: sec.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(sec.icon, color: sec.color, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(sec.title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                              const SizedBox(height: 2),
                              Text(sec.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_left_rounded, color: c.textSecondary),
                      ],
                    ),
                  ),
                ),
              )),
        ],
      );
    }

    final sec = _sections.firstWhere((s) => s.id == _activeSection);
    final sectionFields = _fields.where((f) => f.section == _activeSection).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: (_activeSection == 'ai' || _activeSection == 'auth' || _activeSection == 'general')
          ? null
          : FloatingActionButton.extended(
        onPressed: _saving ? null : _save,
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        icon: _saving
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.save_rounded),
        label: const Text('ذخیره تنظیمات', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        children: [
          Row(
            children: [
              TextButton.icon(
                onPressed: () => setState(() => _activeSection = null),
                icon: Icon(Icons.arrow_forward_rounded, size: 18, color: c.primary),
                label: Text('بازگشت به بخش‌ها', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.primary)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          KaraSectionTitle(
            title: sec.title,
            subtitle: sec.subtitle,
            icon: sec.icon,
          ),
          if (_activeSection == 'ai')
            const _AiRouterPanel()
          else if (_activeSection == 'auth')
            const KaraAuthAdminPanel()
          else if (_activeSection == 'general')
            const KaraGeneralSettingsPanel()
          else
            ...sectionFields.map((f) {
            final ctrl = _values[f.key];
            if (ctrl == null) return const SizedBox.shrink();
            final isBool = f.kind == _Kind.bool;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: KaraCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: isBool
                    ? Row(
                        children: [
                          Expanded(
                            child: Text(
                              f.label,
                              style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                          ),
                          Switch(
                            value: ctrl.text.trim().toLowerCase() == 'true' || ctrl.text.trim() == '1',
                            onChanged: (v) => setState(() => ctrl.text = v ? 'true' : 'false'),
                            activeColor: c.primary,
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.label,
                            style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: ctrl,
                            keyboardType: f.kind == _Kind.number ? TextInputType.number : TextInputType.text,
                            inputFormatters: f.kind == _Kind.number ? [_PersianCommaFormatter()] : null,
                            style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              hintText: f.kind == _Kind.list ? 'با کاما جدا کنید' : f.key,
                            ),
                          ),
                        ],
                      ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _PersianCommaFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final ascii = _SettingsTabState._asciiDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    if (ascii.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    final formatted = faFormatInt(int.parse(ascii));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

enum _Kind { text, number, bool, list }

class _Field {
  final String key;
  final String label;
  final _Kind kind;
  final String section;
  const _Field(this.key, this.label, this.kind, this.section);
}

// =====================================================================================
// 9. servers
// =====================================================================================

class _ServersTab extends StatefulWidget {
  const _ServersTab();

  @override
  State<_ServersTab> createState() => _ServersTabState();
}

class _ServersTabState extends State<_ServersTab> {
  List<Map<String, dynamic>> _servers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminServers();
      if (!mounted) return;
      setState(() {
        _servers = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    if (_servers.isEmpty) {
      return const KaraEmpty(
        icon: Icons.dns_outlined,
        title: 'سروری ثبت نشده است',
        message: 'سرورهای متصل به پنل‌ها در این فهرست نمایش داده می‌شوند.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _servers.length,
        itemBuilder: (context, i) {
          final s = _servers[i];
          final isPanel = s['kind'] == 'panel';
          if (isPanel) {
            final online = s['online'] == true;
            final active = s['is_active'] != false;
            final statusColor = !active ? c.textSecondary : (online ? c.success : c.danger);
            final svcCount = int.tryParse('${s['services_count'] ?? 0}') ?? 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  final pid = int.tryParse('${s['id']}') ?? 0;
                  if (pid > 0) {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: c.card,
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                      builder: (_) => _ServerStatsSheet(panelId: pid, initial: s),
                    );
                  }
                },
                child: KaraCard(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.dns_rounded, size: 20, color: statusColor),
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
                                    stripEmojis('${s['name'] ?? 'پنل'}'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                KaraChip(
                                  label: '${s['type'] ?? 'vpn'}'.toUpperCase(),
                                  color: c.primary,
                                  filled: false,
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${s['base_url'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'سرویس‌های متصل: ${faFormatInt(svcCount)} • برای جزئیات لمس کنید',
                              style: TextStyle(color: c.primary, fontSize: 11, fontWeight: FontWeight.w600, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      KaraChip(
                        label: !active ? 'غیرفعال' : (online ? 'آنلاین' : 'آفلاین'),
                        color: statusColor,
                        filled: true,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: KaraCard(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: c.success.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.dns_rounded, size: 18, color: c.success),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s['ip'] ?? ''}',
                          style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                        Text(
                          '${s['os'] ?? ''} • ${s['username'] ?? ''}:${faDigits('${s['port'] ?? 22}')}',
                          style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '#${faDigits('${s['service_id'] ?? ''}')}',
                    style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =====================================================================================
// 10. health + versions + SMS
// =====================================================================================

class _HealthTab extends StatefulWidget {
  const _HealthTab();

  @override
  State<_HealthTab> createState() => _HealthTabState();
}

class _HealthTabState extends State<_HealthTab> {
  Map<String, dynamic>? _health;
  List<Map<String, dynamic>> _versions = [];
  bool _loading = true;
  bool _refreshing = false;
  bool _autoRefresh = false;
  Timer? _autoTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  void _toggleAutoRefresh(bool v) {
    setState(() => _autoRefresh = v);
    _autoTimer?.cancel();
    if (v) {
      _autoTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted) _load(silent: true);
      });
    }
  }

  Future<void> _load({bool silent = false}) async {
    final api = context.read<AppProvider>().api;
    if (!silent && mounted) setState(() => _refreshing = true);
    try {
      final health = await api.adminHealth();
      final versions = await api.adminVersions();
      if (!mounted) return;
      setState(() {
        _health = health;
        _versions = _list(versions['items']);
        _loading = false;
        _refreshing = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  Color _pctColor(int pct) {
    if (pct >= 88) return const Color(0xFFEF4444);
    if (pct >= 70) return const Color(0xFFF59E0B);
    return const Color(0xFF10B981);
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));

    final h = _health ?? {};
    final isHealthy = h['ok'] == true || '${h['status']}' == 'healthy';
    final score = int.tryParse('${h['score'] ?? (isHealthy ? 100 : 60)}') ?? (isHealthy ? 100 : 60);
    final res = (h['resources'] as Map?)?.cast<String, dynamic>() ?? {};
    final met = (h['metrics'] as Map?)?.cast<String, dynamic>() ?? {};

    final diskPct = int.tryParse('${res['disk_pct'] ?? 0}') ?? 0;
    final ramPct = int.tryParse('${res['ram_pct'] ?? 0}') ?? 0;
    final cpuLoad = double.tryParse('${res['cpu_load'] ?? 0}') ?? 0;
    final cpuCores = int.tryParse('${res['cpu_cores'] ?? 1}') ?? 1;
    final cpuPct = ((cpuLoad / (cpuCores > 0 ? cpuCores : 1)) * 100).clamp(0, 100).round();
    final uptimeH = double.tryParse('${res['uptime_hours'] ?? 0}') ?? 0;
    final uptimeStr = uptimeH >= 24
        ? '${faFormatInt((uptimeH / 24).floor())} روز و ${faFormatInt((uptimeH % 24).round())} ساعت'
        : '${faDigits(uptimeH.toStringAsFixed(1))} ساعت';

    final heroGrad = isHealthy
        ? const [Color(0xFF047857), Color(0xFF10B981)]
        : const [Color(0xFFB45309), Color(0xFFEF4444)];

    return RefreshIndicator(
      onRefresh: () => _load(),
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        children: [
          // 1) Hero Live Health Score Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: heroGrad,
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: heroGrad.last.withValues(alpha: 0.34),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                      ),
                      child: Center(
                        child: Text(
                          '${faFormatInt(score)}٪',
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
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
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isHealthy ? const Color(0xFFBBF7D0) : const Color(0xFFFDE68A),
                                ),
                              )
                                  .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                                  .scale(begin: const Offset(0.8, 0.8), end: const Offset(1.3, 1.3), duration: 900.ms),
                              const SizedBox(width: 7),
                              Text(
                                isHealthy ? 'همه سیستم‌ها پایدار و آنلاین' : 'نیاز به بررسی سرویس‌ها',
                                style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13.8, fontWeight: FontWeight.w900, color: Colors.white),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'آخرین پایش: ${faDigits('${h['checked_jalali'] ?? 'لحظاتی پیش'}')}',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: Colors.white.withValues(alpha: 0.86)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _refreshing ? null : () => _load(),
                      icon: _refreshing
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.refresh_rounded, color: Colors.white, size: 22),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.autorenew_rounded, size: 16, color: Colors.white),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'پایش زنده خودکار (هر ۱۵ ثانیه)',
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      ),
                      Switch(
                        value: _autoRefresh,
                        activeTrackColor: Colors.white.withValues(alpha: 0.45),
                        activeColor: Colors.white,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: _toggleAutoRefresh,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0),

          const SizedBox(height: 18),
          _adminCenteredHeader(c: c, title: 'هسته و سرویس‌های اصلی', icon: Icons.monitor_heart_rounded, color: const Color(0xFF10B981), delayMs: 60),
          const SizedBox(height: 12),

          // 2) Core Services 2-Column Grid (4 balanced cards + full-width SSL card)
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.55,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _serviceHealthCard(c, 'API سرور', '${h['api']}' == 'up', '${faFormatInt(h['api_ms'] ?? 0)} ms', Icons.cloud_done_rounded, const Color(0xFF0EA5E9), 0),
              _serviceHealthCard(c, 'پایگاه داده', '${h['database']}' == 'up', '${faFormatInt(h['database_ms'] ?? 0)} ms', Icons.storage_rounded, const Color(0xFF6366F1), 1),
              _serviceHealthCard(c, 'حافظه Redis', '${h['redis']}' == 'up', '${faFormatInt(h['redis_ms'] ?? 0)} ms', Icons.memory_rounded, const Color(0xFFEF4444), 2),
              _serviceHealthCard(c, 'سرورهای VPS', '${h['servers_status']}' != 'down', '${faFormatInt(h['servers'] ?? 0)} سرور', Icons.dns_rounded, const Color(0xFF10B981), 3),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            width: double.infinity,
            child: _serviceHealthCard(
              c,
              'گواهی SSL دامنه',
              h['ssl_active'] == true,
              h['ssl_active'] == true ? 'فعال' : 'حالت IP',
              Icons.https_rounded,
              const Color(0xFFF59E0B),
              4,
            ),
          ),

          // 3) Server Resources Card
          if (res.isNotEmpty) ...[
            const SizedBox(height: 18),
            _adminCenteredHeader(c: c, title: 'منابع زنده سرور', icon: Icons.speed_rounded, color: const Color(0xFF6366F1), delayMs: 120),
            const SizedBox(height: 12),
            KaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _resourceBar(c, 'پردازنده (CPU)', '${faDigits(cpuLoad.toStringAsFixed(2))} / ${faFormatInt(cpuCores)} هسته', cpuPct, _pctColor(cpuPct), Icons.developer_board_rounded),
                  const SizedBox(height: 12),
                  _resourceBar(c, 'حافظه رم (RAM)', '${faDigits('${res['ram_used_gb'] ?? 0}')} از ${faDigits('${res['ram_total_gb'] ?? 0}')} GB', ramPct, _pctColor(ramPct), Icons.memory_rounded),
                  const SizedBox(height: 12),
                  _resourceBar(c, 'فضای دیسک', '${faDigits('${res['disk_used_gb'] ?? 0}')} از ${faDigits('${res['disk_total_gb'] ?? 0}')} GB', diskPct, _pctColor(diskPct), Icons.sd_storage_rounded),
                  const Divider(height: 22),
                  Row(
                    children: [
                      Icon(Icons.schedule_rounded, size: 16, color: c.primary),
                      const SizedBox(width: 6),
                      Text('مدت زمان روشن بودن سرور (Uptime):', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, color: c.textSecondary, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Text(uptimeStr, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, fontWeight: FontWeight.w900, color: c.textPrimary)),
                    ],
                  ),
                ],
              ),
            ).animate(delay: 140.ms).fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0),
          ],

          // 4) Live App Modules Snapshot
          if (met.isNotEmpty) ...[
            const SizedBox(height: 18),
            _adminCenteredHeader(c: c, title: 'وضعیت آنی بخش‌های اپ', icon: Icons.apps_rounded, color: const Color(0xFFFF6B00), delayMs: 160),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.08,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _miniMetricTile(c, 'سرویس فعال', faFormatInt(met['active_services'] ?? 0), Icons.shield_rounded, const Color(0xFF2563EB)),
                _miniMetricTile(c, 'تیکت باز', faFormatInt(met['tickets_open'] ?? 0), Icons.support_agent_rounded, const Color(0xFFF59E0B)),
                _miniMetricTile(c, 'رسید منتظر', faFormatInt(met['pending_receipts'] ?? 0), Icons.receipt_long_rounded, const Color(0xFFEF4444)),
                _miniMetricTile(c, 'آگهی منتظر', faFormatInt(met['pending_ads'] ?? 0), Icons.campaign_rounded, const Color(0xFFEA580C)),
                _miniMetricTile(c, 'مولتی‌مدیا', faFormatInt(met['media_items'] ?? 0), Icons.play_circle_filled_rounded, const Color(0xFFE11D48)),
                _miniMetricTile(c, 'محصول مجازی', faFormatInt(met['virtual_products'] ?? 0), Icons.view_in_ar_rounded, const Color(0xFF6366F1)),
              ],
            ),
          ],

          // 5) Versions
          const SizedBox(height: 18),
          _adminCenteredHeader(c: c, title: 'نسخه‌ها و عیب‌یابی', icon: Icons.health_and_safety_rounded, color: const Color(0xFF8B5CF6), delayMs: 200),
          const SizedBox(height: 12),
          KaraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final v in _versions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(Icons.tag_rounded, size: 15, color: c.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${v['name'] ?? ''} ${v['version'] ?? ''}',
                            style: TextStyle(color: c.textPrimary, fontSize: 12.6, fontFamily: 'Shabnam', fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${v['updated_at'] ?? ''}'.split('T').first,
                          style: TextStyle(color: c.textSecondary, fontSize: 10.6, fontFamily: 'Shabnam'),
                        ),
                      ],
                    ),
                  ),
                if (_versions.isEmpty) ...[
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: c.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.smartphone_rounded, size: 18, color: c.primary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('اپلیکیشن کارا (اندروید / ویندوز / وب)', style: TextStyle(color: c.textPrimary, fontSize: 12.6, fontWeight: FontWeight.w800, fontFamily: 'Shabnam')),
                      ),
                      KaraChip(label: 'نسخه ۱.۰.۰', color: c.success, filled: true),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Divider(height: 1, color: c.cardBorder),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: c.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.cloud_done_rounded, size: 18, color: c.success),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('هسته API و پایشگر کارا', style: TextStyle(color: c.textPrimary, fontSize: 12.6, fontWeight: FontWeight.w800, fontFamily: 'Shabnam')),
                      ),
                      KaraChip(label: 'آنلاین', color: c.success, filled: true),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                KaraGlowPayButton(
                  loading: _refreshing,
                  icon: Icons.bolt_rounded,
                  colors: const [Color(0xFF8B5CF6), Color(0xFF6366F1)],
                  label: _refreshing ? 'در حال پایش عمیق...' : 'اجرای عیب‌یابی فوری و کامل',
                  onTap: _refreshing
                      ? null
                      : () async {
                          HapticFeedback.mediumImpact();
                          await _load();
                          if (!context.mounted) return;
                          karaToast(context, 'پایش کامل انجام شد؛ امتیاز سلامت: ${faFormatInt(score)}٪');
                        },
                ),
              ],
            ),
          ).animate(delay: 220.ms).fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0),
        ],
      ),
    );
  }

  Widget _serviceHealthCard(KaraColors c, String title, bool ok, String meta, IconData icon, Color accent, int idx) {
    final stColor = ok ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ok ? accent.withValues(alpha: 0.25) : stColor.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.20 : 0.03), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: stColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: stColor)),
                    const SizedBox(width: 4),
                    Text(ok ? 'فعال' : 'بررسی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w800, color: stColor)),
                  ],
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.textPrimary)),
              ),
              const SizedBox(height: 1.5),
              Text(meta, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w700, color: c.textSecondary)),
            ],
          ),
        ],
      ),
    ).animate(delay: (idx * 45).ms).fadeIn(duration: 240.ms).slideY(begin: 0.06, end: 0);
  }

  Widget _resourceBar(KaraColors c, String label, String value, int pct, Color col, IconData icon) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: col),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w800, color: c.textPrimary)),
              const Spacer(),
              Text(value, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary, fontWeight: FontWeight.w700)),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(color: col.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
                child: Text('${faFormatInt(pct)}٪', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w900, color: col)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (pct / 100.0).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: c.surface,
              valueColor: AlwaysStoppedAnimation<Color>(col),
            ),
          ),
        ],
      );

  Widget _miniMetricTile(KaraColors c, String label, String val, IconData icon, Color accent) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: c.cardBorder),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: accent.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 17, color: accent),
            ),
            const SizedBox(height: 6),
            Text(val, style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w700, color: c.textSecondary)),
            ),
          ],
        ),
      );
}

class _HealthRow extends StatelessWidget {
  final String label;
  final bool ok;
  const _HealthRow({required this.label, required this.ok});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 17, color: ok ? c.success : c.danger),
          const SizedBox(width: 9),
          Expanded(
            child: Text(label, style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
          ),
          Text(
            ok ? 'فعال' : 'قطع',
            style: TextStyle(
              color: ok ? c.success : c.danger,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
            ),
          ),
        ],
      ),
    );
  }
}

class _SmsCard extends StatefulWidget {
  const _SmsCard();

  @override
  State<_SmsCard> createState() => _SmsCardState();
}

class _SmsCardState extends State<_SmsCard> {
  final _phone = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _phone.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_phone.text.trim().isEmpty || _message.text.trim().isEmpty) {
      karaToast(context, 'شماره و متن پیامک را وارد کنید.', error: true);
      return;
    }
    setState(() => _sending = true);
    try {
      await context.read<AppProvider>().api.adminSmsSend(_phone.text.trim(), _message.text.trim());
      if (!mounted) return;
      karaToast(context, 'پیامک ارسال شد.');
      _message.clear();
    } catch (_) {
      if (mounted) karaToast(context, 'ارسال پیامک ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return KaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            decoration: const InputDecoration(labelText: 'شماره گیرنده', isDense: true),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _message,
            maxLines: 3,
            style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            decoration: const InputDecoration(labelText: 'متن پیامک', isDense: true),
          ),
          const SizedBox(height: 12),
          KaraPrimaryButton(label: 'ارسال آزمایشی', icon: Icons.send_rounded, loading: _sending, onPressed: _send),
        ],
      ),
    );
  }
}

// =====================================================================================
// 11. backup
// =====================================================================================

class _BackupTab extends StatefulWidget {
  const _BackupTab();

  @override
  State<_BackupTab> createState() => _BackupTabState();
}

class _BackupTabState extends State<_BackupTab> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.get('/api/admin/backups');
      if (!mounted) return;
      setState(() {
        _items = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createNow() async {
    setState(() => _busy = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/backups/create', const {});
      if (!mounted) return;
      karaToast(context, 'بکاپ با موفقیت ایجاد شد.');
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در ایجاد بکاپ.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بازگردانی بکاپ', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
        content: Text('آیا از بازگردانی فایل «$name» مطمئن هستید؟', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('بازگردانی')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/backups/restore', {'name': name});
      if (!mounted) return;
      karaToast(context, 'اطلاعات از بکاپ بازیابی شد.');
    } catch (_) {
      if (mounted) karaToast(context, 'بازگردانی ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const KaraSectionTitle(
            title: 'پشتیبان‌گیری خودکار و دستی',
            subtitle: 'بکاپ خودکار هر ۶ ساعت از کاربران، فرم‌ها و تنظیمات اپ',
            icon: Icons.backup_rounded,
          ),
          KaraPrimaryButton(
            label: _busy ? 'در حال انجام...' : 'ایجاد بکاپ فوری',
            icon: Icons.cloud_upload_rounded,
            expand: true,
            onPressed: _busy ? null : _createNow,
          ),
          const SizedBox(height: 18),
          KaraSectionTitle(title: 'نسخه‌های موجود (${faFormatInt(_items.length)})', icon: Icons.folder_zip_rounded),
          if (_items.isEmpty)
            const KaraCard(child: Text('هنوز نسخه پشتیبانی ایجاد نشده است.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])))
          else
            ..._items.map((it) {
              final name = '${it['name'] ?? ''}';
              final isAuto = it['auto'] == true;
              final kb = ((num.tryParse('${it['size'] ?? 0}') ?? 0) / 1024).ceil();
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: KaraCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Icon(Icons.archive_rounded, size: 20, color: c.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${isAuto ? 'خودکار' : 'دستی'} • ${faDigits('${it['created_jalali'] ?? ''}')} • ${faFormatInt(kb)} کیلوبایت',
                              style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _busy ? null : () => _restore(name),
                        icon: Icon(Icons.restore_rounded, size: 16, color: c.success),
                        label: Text('بازیابی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.success, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _GoogleSetupCard extends StatefulWidget {
  const _GoogleSetupCard();

  @override
  State<_GoogleSetupCard> createState() => _GoogleSetupCardState();
}

class _GoogleSetupCardState extends State<_GoogleSetupCard> {
  final _clientIdCtrl = TextEditingController();
  bool _configured = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _clientIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/auth/google/config');
      if (!mounted) return;
      setState(() {
        _clientIdCtrl.text = '${res['client_id'] ?? ''}';
        _configured = res['configured'] == true;
      });
    } catch (_) {}
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/google/config', {
        'client_id': _clientIdCtrl.text.trim(),
      });
      if (!mounted) return;
      setState(() => _configured = res['configured'] == true);
      karaToast(context, 'تنظیمات ورود با گوگل ذخیره شد.');
    } catch (_) {
      if (mounted) karaToast(context, 'ذخیره تنظیمات گوگل ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return KaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.g_mobiledata_rounded, color: c.primary, size: 26),
              const SizedBox(width: 8),
              Expanded(
                child: Text('اتصال و وضعیت Google Sign-In', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
              ),
              KaraChip(
                label: _configured ? 'متصل' : 'نیاز به تنظیم',
                color: _configured ? c.success : c.warning,
                filled: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'برای فعال‌سازی ورود با گوگل:\n۱. در Google Cloud Console یک OAuth 2.0 Client ID (نوع Web و Android با SHA-1) بسازید.\n۲. شناسه Web Client ID را در کادر زیر وارد و ذخیره کنید.',
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, height: 1.7, color: c.textSecondary),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _clientIdCtrl,
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
            decoration: const InputDecoration(
              labelText: 'Google Web Client ID',
              hintText: 'xxxx.apps.googleusercontent.com',
            ),
          ),
          const SizedBox(height: 10),
          KaraPrimaryButton(
            label: _saving ? 'در حال ذخیره...' : 'ذخیره و بررسی وضعیت گوگل',
            icon: Icons.check_circle_outline_rounded,
            expand: true,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
          const Spacer(),
          Text(
            value,
            style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
          ),
        ],
      ),
    );
  }
}

// =====================================================================================
// 12. security — sessions and password
// =====================================================================================

class _SecurityTab extends StatefulWidget {
  const _SecurityTab();

  @override
  State<_SecurityTab> createState() => _SecurityTabState();
}

class _SecurityTabState extends State<_SecurityTab> {
  List<Map<String, dynamic>> _sessions = [];
  List<Map<String, dynamic>> _blocked = [];
  bool _loading = true;
  bool _savingCreds = false;
  bool _actionBusy = false;
  bool _showPass = false;
  bool _showConfirm = false;
  bool _revokeOthers = true;
  bool _hasCustomPassword = false;
  String _adminFullName = 'مدیر سیستم کارا';
  String _adminRole = 'owner';
  String _adminId = '';
  String _updatedJalali = '';
  int _tab = 0; // 0: حساب و رمز عبور, 1: نشست‌های فعال, 2: مسدودشده‌ها
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _adminEmailCtrl = TextEditingController();
  final _adminPhoneCtrl = TextEditingController();
  List<String> _adminEmails = const [];
  List<String> _adminPhones = const [];
  String _defaultAdminEmail = 'alireza.oliaei1208@gmail.com';
  bool _savingAdminEmail = false;
  bool _savingAdminPhone = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _adminEmailCtrl.dispose();
    _adminPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _addAdminPhone() async {
    final ph = _adminPhoneCtrl.text.trim();
    if (ph.length < 10) {
      karaToast(context, 'لطفاً شماره موبایل معتبر وارد کنید (مثال: 09123456789).', error: true);
      return;
    }
    setState(() => _savingAdminPhone = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/security/admin-phones', {'phone': ph});
      if (!mounted) return;
      final items = (res['items'] is List) ? (res['items'] as List).map((e) => '$e').toList() : <String>[];
      setState(() {
        _adminPhones = items;
        _adminPhoneCtrl.clear();
        _savingAdminPhone = false;
      });
      karaToast(context, 'شماره «${res['added'] ?? ph}» به لیست دسترسی مدیریت اضافه شد ✓');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingAdminPhone = false);
      karaToast(context, e is KaraApiException ? e.message : 'ثبت شماره مدیریت ناموفق بود.', error: true);
    }
  }

  Future<void> _removeAdminPhone(String ph) async {
    setState(() => _savingAdminPhone = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/security/admin-phones/remove', {'phone': ph});
      if (!mounted) return;
      final items = (res['items'] is List) ? (res['items'] as List).map((e) => '$e').toList() : <String>[];
      setState(() {
        _adminPhones = items;
        _savingAdminPhone = false;
      });
      karaToast(context, 'دسترسی مدیریت شماره «$ph» حذف شد.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingAdminPhone = false);
      karaToast(context, e is KaraApiException ? e.message : 'حذف شماره ناموفق بود.', error: true);
    }
  }

  Future<void> _addAdminEmail() async {
    final em = _adminEmailCtrl.text.trim().toLowerCase();
    if (em.isEmpty || !em.contains('@') || !em.split('@').last.contains('.')) {
      karaToast(context, 'لطفاً یک آدرس ایمیل معتبر وارد کنید.', error: true);
      return;
    }
    setState(() => _savingAdminEmail = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/security/admin-emails', {'email': em});
      if (!mounted) return;
      final items = (res['items'] is List) ? (res['items'] as List).map((e) => '$e').toList() : <String>[];
      setState(() {
        _adminEmails = items;
        _adminEmailCtrl.clear();
        _savingAdminEmail = false;
      });
      karaToast(context, 'ایمیل «$em» به لیست دسترسی مدیریت اضافه شد ✓');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingAdminEmail = false);
      karaToast(context, e is KaraApiException ? e.message : 'ثبت ایمیل مدیریت ناموفق بود.', error: true);
    }
  }

  Future<void> _removeAdminEmail(String em) async {
    setState(() => _savingAdminEmail = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/security/admin-emails/remove', {'email': em});
      if (!mounted) return;
      final items = (res['items'] is List) ? (res['items'] as List).map((e) => '$e').toList() : <String>[];
      setState(() {
        _adminEmails = items;
        _savingAdminEmail = false;
      });
      karaToast(context, 'دسترسی مدیریت ایمیل «$em» حذف شد.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingAdminEmail = false);
      karaToast(context, e is KaraApiException ? e.message : 'حذف ایمیل ناموفق بود.', error: true);
    }
  }

  Future<void> _load() async {
    try {
      final api = context.read<AppProvider>().api;
      final data = await api.adminSessions();
      String uname = 'admin';
      String fName = 'مدیر سیستم کارا';
      String role = 'owner';
      String aid = '';
      String updJ = '';
      bool hasPw = false;
      try {
        final creds = await api.get('/api/admin/security/credentials');
        uname = '${creds['username'] ?? 'admin'}';
        fName = '${creds['full_name'] ?? 'مدیر سیستم کارا'}';
        role = '${creds['role'] ?? 'owner'}';
        aid = '${creds['admin_id'] ?? ''}';
        updJ = '${creds['updated_jalali'] ?? ''}';
        hasPw = creds['has_password'] == true;
      } catch (_) {}
      List<String> admEmails = const ['alireza.oliaei1208@gmail.com'];
      String defAdmEmail = 'alireza.oliaei1208@gmail.com';
      try {
        final er = await api.get('/api/admin/security/admin-emails');
        if (er['items'] is List) {
          admEmails = (er['items'] as List).map((e) => '$e').where((e) => e.isNotEmpty).toList();
        }
        if (er['default_email'] != null && '${er['default_email']}'.trim().isNotEmpty) {
          defAdmEmail = '${er['default_email']}'.trim().toLowerCase();
        }
      } catch (_) {}
      List<String> admPhones = const [];
      try {
        final pr = await api.get('/api/admin/security/admin-phones');
        if (pr['items'] is List) {
          admPhones = (pr['items'] as List).map((e) => '$e').where((e) => e.isNotEmpty).toList();
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _sessions = _list(data['items']);
        _blocked = _list(data['blocked']);
        _adminEmails = admEmails;
        _adminPhones = admPhones;
        _defaultAdminEmail = defAdmEmail;
        _userCtrl.text = uname;
        _adminFullName = fName;
        _adminRole = role;
        _adminId = aid;
        _updatedJalali = updJ;
        _hasCustomPassword = hasPw;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _revokeSession(int sid) async {
    final c = KaraColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('خروج اجباری نشست', style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontWeight: FontWeight.w800)),
        content: Text('این دستگاه فوراً از پنل مدیریت خارج می‌شود. ادامه می‌دهید؟', style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontSize: 12)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF59E0B)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('خروج اجباری', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _actionBusy = true);
    try {
      await context.read<AppProvider>().api.adminRevokeSession(sid);
      if (!mounted) return;
      setState(() => _sessions.removeWhere((s) => (int.tryParse('${s['id']}') ?? 0) == sid));
      karaToast(context, 'نشست با موفقیت بسته شد');
      await _load();
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
    } catch (_) {
      if (mounted) karaToast(context, 'بستن نشست ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _blockSession(int sid, String devName) async {
    final c = KaraColors.of(context);
    final reasonCtrl = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('خروج و مسدودسازی دائم دستگاه', style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontWeight: FontWeight.w900, fontSize: 14.5)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('دستگاه «$devName» فوراً خارج شده و دیگر اجازه ورود به اپ با این دستگاه یا IP را نخواهد داشت.', style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontSize: 11.8, height: 1.6)),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontSize: 12.2),
              decoration: InputDecoration(
                hintText: 'دلیل مسدودسازی (اختیاری)...',
                filled: true,
                fillColor: c.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam'))),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, reasonCtrl.text.trim()),
            icon: const Icon(Icons.block_rounded, size: 16, color: Colors.white),
            label: const Text('مسدودسازی و خروج', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    if (res == null || !mounted) return;
    setState(() => _actionBusy = true);
    try {
      final out = await context.read<AppProvider>().api.adminBlockSession(sid, reason: res);
      if (!mounted) return;
      karaToast(context, '${out['message'] ?? 'دستگاه مسدود شد.'}');
      await _load();
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
    } catch (_) {
      if (mounted) karaToast(context, 'مسدودسازی دستگاه ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _unblockDevice(String devId, String ip) async {
    setState(() => _actionBusy = true);
    try {
      await context.read<AppProvider>().api.adminUnblockDevice(deviceId: devId, ip: ip);
      if (!mounted) return;
      karaToast(context, 'دسترسی دستگاه آزاد شد ✓');
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'آزادسازی ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _saveCredentials() async {
    final uname = _userCtrl.text.trim();
    final pass = _passCtrl.text;
    final conf = _confirmCtrl.text;
    if (pass.isNotEmpty && pass != conf) {
      karaToast(context, 'رمز عبور جدید با تکرار آن یکسان نیست.', error: true);
      return;
    }
    if (pass.isNotEmpty && pass.length < 6) {
      karaToast(context, 'رمز عبور باید حداقل ۶ نویسه باشد.', error: true);
      return;
    }
    setState(() => _savingCreds = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/security/credentials', {
        if (uname.isNotEmpty) 'username': uname,
        if (pass.isNotEmpty) 'password': pass,
        'revoke_others': _revokeOthers,
      });
      if (!mounted) return;
      _passCtrl.clear();
      _confirmCtrl.clear();
      setState(() {
        if (res['has_password'] == true) _hasCustomPassword = true;
        if ('${res['updated_jalali'] ?? ''}'.isNotEmpty) _updatedJalali = '${res['updated_jalali']}';
      });
      karaToast(context, '${res['message'] ?? 'نام کاربری و رمز عبور ادمین ذخیره و اعمال شد.'}');
      await _load();
    } catch (e) {
      if (mounted) karaToast(context, _extractError(e), error: true);
    } finally {
      if (mounted) setState(() => _savingCreds = false);
    }
  }

  (double score, String label, Color color) _pwStrength(String p) {
    if (p.isEmpty) return (0, '', const Color(0xFF94A3B8));
    var pts = 0;
    if (p.length >= 6) pts++;
    if (p.length >= 10) pts++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) pts++;
    if (RegExp(r'\d').hasMatch(p)) pts++;
    if (RegExp(r'[^a-zA-Z0-9]').hasMatch(p)) pts++;
    if (pts <= 1) return (0.25, 'ضعیف', const Color(0xFFEF4444));
    if (pts == 2) return (0.50, 'متوسط', const Color(0xFFF59E0B));
    if (pts == 3) return (0.75, 'قوی', const Color(0xFF0EA5E9));
    return (1.0, 'بسیار قوی', const Color(0xFF10B981));
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Container(
            height: 46,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.cardBorder),
            ),
            child: LayoutBuilder(builder: (context, box) {
              final segW = box.maxWidth / 3;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    top: 0,
                    bottom: 0,
                    right: _tab * segW,
                    width: segW,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: _tab == 2
                            ? const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFDC2626)])
                            : c.primaryGradient,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final t in [
                        (idx: 0, label: 'حساب و رمز', icon: Icons.admin_panel_settings_rounded),
                        (idx: 1, label: 'نشست‌ها (${faFormatInt(_sessions.length)})', icon: Icons.devices_rounded),
                        (idx: 2, label: 'مسدود (${faFormatInt(_blocked.length)})', icon: Icons.block_rounded),
                      ])
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _tab = t.idx),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(t.icon, size: 13.5, color: _tab == t.idx ? Colors.white : c.textSecondary),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        t.label,
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontFamilyFallback: const ['Shabnam'],
                                          fontSize: 10.6,
                                          fontWeight: FontWeight.w800,
                                          color: _tab == t.idx ? Colors.white : c.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            }),
          ),
          const SizedBox(height: 14),
          if (_tab == 0) ...[
            // Luxury Admin Identity Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: c.isDark
                      ? [const Color(0xFF1E293B), c.card]
                      : [const Color(0xFFFFF7ED), Colors.white],
                ),
                border: Border.all(
                  color: (_hasCustomPassword ? const Color(0xFF10B981) : const Color(0xFFFF6B00)).withValues(alpha: 0.34),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: c.isDark ? 0.24 : 0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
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
                          gradient: c.primaryGradient,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(Icons.admin_panel_settings_rounded, color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _adminFullName,
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.2, fontWeight: FontWeight.w900, color: c.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  '@${_userCtrl.text.isEmpty ? 'admin' : _userCtrl.text}',
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 11.4, fontWeight: FontWeight.w700, color: c.primary),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF6366F1).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _adminRole == 'owner' ? 'مالک سیستم' : 'مدیر',
                                    style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.4, fontWeight: FontWeight.w800, color: Color(0xFF6366F1)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: (_hasCustomPassword ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          _hasCustomPassword ? 'رمز فعال ✓' : 'بدون رمز',
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 9.8,
                            fontWeight: FontWeight.w800,
                            color: _hasCustomPassword ? const Color(0xFF10B981) : const Color(0xFFD97706),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.only(top: 10),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: c.cardBorder.withValues(alpha: 0.7))),
                    ),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        if (_adminId.isNotEmpty)
                          Text('شناسه: ${faDigits(_adminId)}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: c.textSecondary)),
                        if (_updatedJalali.isNotEmpty)
                          Text('آخرین تغییر: ${faDigits(_updatedJalali)}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: c.textSecondary)),
                        Text('نشست‌های فعال: ${faFormatInt(_sessions.length)}', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: Color(0xFF0EA5E9), fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 280.ms).slideY(begin: -0.04, end: 0),
            const SizedBox(height: 12),
            KaraCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const KaraSectionTitle(title: 'تغییر نام کاربری و رمز عبور', icon: Icons.lock_reset_rounded),
                  const SizedBox(height: 12),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      controller: _userCtrl,
                      onChanged: (_) => setState(() {}),
                      textAlign: TextAlign.left,
                      style: TextStyle(fontFamily: 'Poppins', fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'نام کاربری ادمین',
                        prefixIcon: Icon(Icons.person_outline_rounded, color: c.primary),
                        filled: true,
                        fillColor: c.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.primary, width: 1.4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      controller: _passCtrl,
                      obscureText: !_showPass,
                      onChanged: (_) => setState(() {}),
                      textAlign: TextAlign.left,
                      style: TextStyle(fontFamily: 'Poppins', fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'رمز عبور جدید (اختیاری)',
                        prefixIcon: const Icon(Icons.lock_outline_rounded, color: Color(0xFF0EA5E9)),
                        suffixIcon: IconButton(
                          icon: Icon(_showPass ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 19, color: c.textSecondary),
                          onPressed: () => setState(() => _showPass = !_showPass),
                        ),
                        filled: true,
                        fillColor: c.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFF0EA5E9), width: 1.4)),
                      ),
                    ),
                  ),
                  if (_passCtrl.text.isNotEmpty) ...[
                    Builder(builder: (_) {
                      final st = _pwStrength(_passCtrl.text);
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: st.$1,
                                  minHeight: 5,
                                  backgroundColor: c.cardBorder,
                                  valueColor: AlwaysStoppedAnimation<Color>(st.$3),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('قدرت: ${st.$2}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, fontWeight: FontWeight.w800, color: st.$3)),
                          ],
                        ),
                      );
                    }),
                  ],
                  const SizedBox(height: 10),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      controller: _confirmCtrl,
                      obscureText: !_showConfirm,
                      onChanged: (_) => setState(() {}),
                      textAlign: TextAlign.left,
                      style: TextStyle(fontFamily: 'Poppins', fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'تکرار رمز عبور جدید',
                        prefixIcon: const Icon(Icons.verified_user_outlined, color: Color(0xFF10B981)),
                        suffixIcon: IconButton(
                          icon: Icon(_showConfirm ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 19, color: c.textSecondary),
                          onPressed: () => setState(() => _showConfirm = !_showConfirm),
                        ),
                        filled: true,
                        fillColor: c.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.4)),
                      ),
                    ),
                  ),
                  if (_confirmCtrl.text.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      _confirmCtrl.text == _passCtrl.text ? 'رمز عبور و تکرار آن مطابقت دارند ✓' : 'رمز عبور با تکرار آن یکسان نیست',
                      style: TextStyle(
                        fontFamily: 'Shabnam',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _confirmCtrl.text == _passCtrl.text ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      activeTrackColor: c.primary,
                      value: _revokeOthers,
                      onChanged: (v) => setState(() => _revokeOthers = v),
                      title: Text('خروج سایر دستگاه‌ها پس از تغییر رمز', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  KaraGlowPayButton(
                    loading: _savingCreds,
                    icon: Icons.verified_user_rounded,
                    colors: const [Color(0xFFFF6B00), Color(0xFFEA580C)],
                    label: _savingCreds ? 'در حال ذخیره و اعمال...' : 'ذخیره و اعمال فوری مشخصات امنیتی',
                    onTap: _savingCreds ? null : _saveCredentials,
                  ),
                ],
              ),
            ).animate(delay: 60.ms).fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0),
            const SizedBox(height: 14),
            // Smart Admin Email Access Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(Icons.admin_panel_settings_rounded, color: Color(0xFF10B981), size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'دسترسی مدیریت با ایمیل',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary),
                            ),
                            Text(
                              'ورود مستقیم به پنل ادمین با ایمیل یا گوگل',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${faFormatInt(_adminEmails.length)} ایمیل',
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF10B981)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'هر کاربری که با یکی از ایمیل‌های مجاز زیر وارد شود (با ایمیل یا گوگل)، به‌صورت خودکار دسترسی مدیریت گرفته و مستقیم وارد پنل ادمین می‌شود.',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary, height: 1.55),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: TextField(
                            controller: _adminEmailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            style: TextStyle(fontFamily: 'Poppins', fontSize: 12.5, color: c.textPrimary),
                            decoration: InputDecoration(
                              hintText: 'admin@gmail.com',
                              prefixIcon: const Icon(Icons.alternate_email_rounded, size: 18, color: Color(0xFF10B981)),
                              isDense: true,
                              filled: true,
                              fillColor: c.surface,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.4)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: _savingAdminEmail ? null : _addAdminEmail,
                          icon: _savingAdminEmail
                              ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.add_rounded, size: 18),
                          label: const Text('افزودن', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800)),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ..._adminEmails.map((em) {
                    final isPrimary = em.toLowerCase() == _defaultAdminEmail.toLowerCase();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 7),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: isPrimary ? const Color(0xFF10B981).withValues(alpha: 0.4) : c.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isPrimary ? Icons.verified_user_rounded : Icons.mark_email_read_outlined,
                            size: 17,
                            color: const Color(0xFF10B981),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                em,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Poppins', fontSize: 12, fontWeight: FontWeight.w700, color: c.textPrimary),
                              ),
                            ),
                          ),
                          if (isPrimary)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: const Text('اصلی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
                            )
                          else
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: 'حذف دسترسی',
                              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                              onPressed: _savingAdminEmail ? null : () => _removeAdminEmail(em),
                            ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ).animate(delay: 110.ms).fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0),
            const SizedBox(height: 14),
            // Smart Admin Phone Access Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0EA5E9).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(Icons.phone_android_rounded, color: Color(0xFF0EA5E9), size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'دسترسی مدیریت با شماره موبایل',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary),
                            ),
                            Text(
                              'ورود مستقیم به پنل ادمین با کد پیامکی (OTP)',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0EA5E9).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${faFormatInt(_adminPhones.length)} شماره',
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF0EA5E9)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'هر کاربری که با یکی از شماره‌های مجاز زیر (از طریق پیامک OTP) وارد شود، به‌صورت خودکار دسترسی مدیریت گرفته و مستقیم وارد پنل ادمین می‌شود.',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary, height: 1.55),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: TextField(
                            controller: _adminPhoneCtrl,
                            keyboardType: TextInputType.phone,
                            style: TextStyle(fontFamily: 'Poppins', fontSize: 12.5, color: c.textPrimary),
                            decoration: InputDecoration(
                              hintText: '09123456789',
                              prefixIcon: const Icon(Icons.call_outlined, size: 18, color: Color(0xFF0EA5E9)),
                              isDense: true,
                              filled: true,
                              fillColor: c.surface,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF0EA5E9), width: 1.4)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: _savingAdminPhone ? null : _addAdminPhone,
                          icon: _savingAdminPhone
                              ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.add_rounded, size: 18),
                          label: const Text('افزودن', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800)),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0EA5E9),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_adminPhones.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ..._adminPhones.map((ph) => Container(
                          margin: const EdgeInsets.only(bottom: 7),
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.verified_user_rounded, size: 17, color: Color(0xFF0EA5E9)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    ph,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontFamily: 'Poppins', fontSize: 12.2, fontWeight: FontWeight.w700, color: c.textPrimary),
                                  ),
                                ),
                              ),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                tooltip: 'حذف دسترسی',
                                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                                onPressed: _savingAdminPhone ? null : () => _removeAdminPhone(ph),
                              ),
                            ],
                          ),
                        )),
                  ] else ...[
                    const SizedBox(height: 10),
                    Text(
                      'هنوز شماره‌ای برای ورود مستقیم ادمین ثبت نشده است.',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary),
                    ),
                  ],
                ],
              ),
            ).animate(delay: 145.ms).fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0),
          ] else if (_tab == 1) ...[
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_sessions.isEmpty)
              const KaraEmpty(icon: Icons.devices_other_rounded, title: 'نشست فعالی یافت نشد', message: 'هیچ دستگاه فعالی ثبت نشده است.')
            else
              ..._sessions.asMap().entries.map((entry) {
                final s = entry.value;
                final sid = int.tryParse('${s['id'] ?? 0}') ?? 0;
                final isCurrent = s['is_current'] == true;
                final isBlocked = s['is_blocked'] == true;
                final dtype = '${s['device_type'] ?? 'unknown'}';
                final devName = '${s['device_name'] ?? s['user_agent'] ?? 'دستگاه ناشناس'}';
                final osName = '${s['os'] ?? 'نامشخص'}';
                final browser = '${s['browser'] ?? 'نامشخص'}';
                final ip = '${s['ip'] ?? '—'}';
                final devId = '${s['device_id'] ?? ''}';
                final exp = '${s['expires_at'] ?? ''}'.split('T').first;
                final (IconData dIcon, Color dColor) = switch (dtype) {
                  'ios' => (Icons.phone_iphone_rounded, const Color(0xFF6366F1)),
                  'tablet' => (Icons.tablet_mac_rounded, const Color(0xFF8B5CF6)),
                  'android' => (Icons.android_rounded, const Color(0xFF10B981)),
                  'desktop_mac' => (Icons.laptop_mac_rounded, const Color(0xFF0EA5E9)),
                  'desktop_win' => (Icons.desktop_windows_rounded, const Color(0xFF2563EB)),
                  'desktop_linux' => (Icons.computer_rounded, const Color(0xFF14B8A6)),
                  _ => (Icons.devices_other_rounded, const Color(0xFFF59E0B)),
                };
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isCurrent
                            ? const Color(0xFF10B981).withValues(alpha: 0.45)
                            : (isBlocked ? const Color(0xFFEF4444).withValues(alpha: 0.45) : c.cardBorder),
                        width: isCurrent || isBlocked ? 1.25 : 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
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
                                color: dColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(dIcon, size: 22, color: dColor),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    devName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: c.textPrimary, fontSize: 12.6, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'IP: $ip  •  انقضا: $exp',
                                    style: TextStyle(color: c.textSecondary, fontSize: 10.8, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                  ),
                                ],
                              ),
                            ),
                            if (isCurrent)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text('فعلی شما', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
                              )
                            else if (isBlocked)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text('مسدود', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: Color(0xFFEF4444))),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 5,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(color: dColor.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(7)),
                              child: Text('سیستم: $osName', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w700, color: dColor)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(7), border: Border.all(color: c.cardBorder)),
                              child: Text('مرورگر: $browser', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w700, color: c.textSecondary)),
                            ),
                            if (devId.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(7), border: Border.all(color: c.cardBorder)),
                                child: Text(
                                  'ID: ${devId.length > 14 ? '${devId.substring(0, 14)}…' : devId}',
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 9.2, color: c.textSecondary),
                                ),
                              ),
                          ],
                        ),
                        if (!isCurrent && sid > 0) ...[
                          const SizedBox(height: 12),
                          Divider(height: 1, color: c.cardBorder),
                          const SizedBox(height: 11),
                          Row(
                            children: [
                              Expanded(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(13),
                                    onTap: _actionBusy ? null : () {
                                      HapticFeedback.selectionClick();
                                      _revokeSession(sid);
                                    },
                                    child: Container(
                                      height: 46,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF59E0B).withValues(alpha: c.isDark ? 0.16 : 0.10),
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                          color: const Color(0xFFF59E0B).withValues(alpha: 0.65),
                                          width: 1.3,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            width: 26,
                                            height: 26,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF59E0B).withValues(alpha: 0.22),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Icon(Icons.logout_rounded, size: 15, color: Color(0xFFD97706)),
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                'خروج اجباری',
                                                maxLines: 1,
                                                style: TextStyle(
                                                  fontFamily: 'Shabnam',
                                                  fontSize: 11.4,
                                                  fontWeight: FontWeight.w900,
                                                  color: c.isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(13),
                                    onTap: _actionBusy ? null : () {
                                      HapticFeedback.mediumImpact();
                                      _blockSession(sid, devName);
                                    },
                                    child: Container(
                                      height: 46,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [Color(0xFFDC2626), Color(0xFFEF4444)],
                                          begin: Alignment.topRight,
                                          end: Alignment.bottomLeft,
                                        ),
                                        borderRadius: BorderRadius.circular(13),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFFEF4444).withValues(alpha: 0.32),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            width: 26,
                                            height: 26,
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(alpha: 0.22),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Icon(Icons.gpp_bad_rounded, size: 15.5, color: Colors.white),
                                          ),
                                          const SizedBox(width: 6),
                                          const Flexible(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                'خروج و مسدودسازی',
                                                maxLines: 1,
                                                style: TextStyle(
                                                  fontFamily: 'Shabnam',
                                                  color: Colors.white,
                                                  fontSize: 11.4,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ).animate().fadeIn(delay: (35 * entry.key).ms).slideY(begin: 0.05, end: 0),
                );
              }),
          ] else ...[
            if (_blocked.isEmpty)
              const KaraEmpty(
                icon: Icons.verified_user_rounded,
                title: 'هیچ دستگاهی مسدود نشده است',
                message: 'دستگاه‌ها و IPهای مسدودشده در اینجا نمایش داده می‌شوند و هر زمان می‌توانید آن‌ها را آزاد کنید.',
              )
            else
              ..._blocked.asMap().entries.map((entry) {
                final b = entry.value;
                final bKind = '${b['kind'] ?? 'device'}';
                final devId = '${b['device_id'] ?? ''}';
                final ip = '${b['ip'] ?? ''}';
                final devName = '${b['device_name'] ?? 'دستگاه مسدودشده'}';
                final reason = '${b['reason'] ?? ''}';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: KaraCard(
                    padding: const EdgeInsets.all(13),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(Icons.gpp_bad_rounded, color: Color(0xFFEF4444), size: 22),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(devName, style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontSize: 12.2, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 2),
                              Text(
                                bKind == 'ip' ? 'IP مسدود: $ip' : 'دستگاه: $devId${ip.isNotEmpty ? ' • $ip' : ''}',
                                textDirection: TextDirection.ltr,
                                style: TextStyle(fontFamily: 'Poppins', color: c.textSecondary, fontSize: 10.4),
                              ),
                              if (reason.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text('دلیل: $reason', style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFFEF4444), fontSize: 10.4)),
                              ],
                            ],
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF10B981),
                            side: const BorderSide(color: Color(0xFF10B981)),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: _actionBusy ? null : () => _unblockDevice(bKind == 'device' ? devId : '', bKind == 'ip' ? ip : ''),
                          child: const Text('آزادسازی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
          const SizedBox(height: 20),
          const KaraSectionTitle(title: 'گزارش فعالیت', icon: Icons.history_rounded),
          KaraListTile(
            icon: Icons.receipt_long_rounded,
            title: 'مشاهده گزارش ممیزی',
            subtitle: 'همه عملیات حساس مدیریتی',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const _AuditScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================================
// helpers
// =====================================================================================

String _extractError(Object e) {
  if (e is KaraApiException) return e.message;
  final text = e.toString();
  if (text.contains('SocketException') || text.contains('Connection refused')) {
    return 'اتصال به سرور برقرار نشد. آدرس API را بررسی کنید.';
  }
  if (text.contains('TimeoutException')) {
    return 'پاسخی از سرور دریافت نشد. دوباره تلاش کنید.';
  }
  return 'ورود ناموفق بود. اطلاعات خود را بررسی کنید.';
}

List<Map<String, dynamic>> _list(Object? raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}

String _adStatusLabel(String status) {
  switch (status) {
    case 'approved':
      return 'تأیید شده';
    case 'rejected':
      return 'رد شده';
    default:
      return 'در انتظار';
  }
}

// =====================================================================================
// 13. the customer's own shop (products and orders)
// =====================================================================================

/// The admin panel's own shop: the products the customer registered themselves and the
/// orders waiting for delivery. This path works without a bot license.
class _ShopTab extends StatefulWidget {
  const _ShopTab();

  @override
  State<_ShopTab> createState() => _ShopTabState();
}

class _ShopTabState extends State<_ShopTab> {
  int _sub = 0; // 0: products & orders, 1: amazing deals manager

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Container(
            padding: const EdgeInsets.all(4.5),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              children: [
                for (final t in [
                  (i: 0, l: 'فروشگاه و محصولات', ic: Icons.shopping_bag_rounded, col: const Color(0xFFFF6B00)),
                  (i: 1, l: 'شگفت‌انگیز', ic: Icons.local_fire_department_rounded, col: const Color(0xFFE11D48)),
                ])
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(11),
                      onTap: () => setState(() => _sub = t.i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 8.5),
                        decoration: BoxDecoration(
                          color: _sub == t.i ? t.col : Colors.transparent,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(t.ic, size: 15.5, color: _sub == t.i ? Colors.white : t.col),
                            const SizedBox(width: 5),
                            Text(
                              t.l,
                              style: TextStyle(
                                fontFamily: 'Shabnam',
                                fontSize: 11.4,
                                fontWeight: _sub == t.i ? FontWeight.w900 : FontWeight.w700,
                                color: _sub == t.i ? Colors.white : c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _sub == 0
              ? const MyShopScreen(embedded: true)
              : const KaraAmazingAdminPanel(),
        ),
      ],
    );
  }
}

class _ServerStatsSheet extends StatefulWidget {
  final int panelId;
  final Map<String, dynamic> initial;
  const _ServerStatsSheet({required this.panelId, required this.initial});

  @override
  State<_ServerStatsSheet> createState() => _ServerStatsSheetState();
}

class _ServerStatsSheetState extends State<_ServerStatsSheet> {
  Map<String, dynamic>? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await context.read<AppProvider>().api.get('/api/admin/servers/${widget.panelId}/stats');
      if (mounted) setState(() { _data = d; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final panel = (_data?['panel'] as Map?)?.cast<String, dynamic>() ?? widget.initial;
    final sys = (_data?['system'] as Map?)?.cast<String, dynamic>() ?? const {};
    final online = panel['online'] == true;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.dns_rounded, color: online ? c.success : c.danger, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  stripEmojis('${panel['name'] ?? 'سرور'}'),
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                ),
              ),
              KaraChip(label: online ? 'آنلاین' : 'آفلاین', color: online ? c.success : c.danger, filled: true),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            Center(child: Padding(padding: const EdgeInsets.all(24), child: CircularProgressIndicator(color: c.primary)))
          else ...[
            KaraCard(
              child: Column(
                children: [
                  _InfoRow(label: 'نوع پنل', value: '${panel['type'] ?? ''}'.toUpperCase()),
                  _InfoRow(label: 'آدرس پنل', value: '${panel['base_url'] ?? ''}'),
                  _InfoRow(label: 'سرویس‌های فعال', value: faFormatInt(num.tryParse('${panel['active_services'] ?? 0}') ?? 0)),
                  _InfoRow(label: 'کل سرویس‌ها', value: faFormatInt(num.tryParse('${panel['total_services'] ?? 0}') ?? 0)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            KaraCard(
              child: Column(
                children: [
                  _InfoRow(label: 'سیستم‌عامل سرور', value: '${sys['os'] ?? 'Linux'}'),
                  _InfoRow(label: 'مصرف پردازنده (CPU)', value: '${faDigits('${sys['cpu_pct'] ?? 0}')}٪'),
                  _InfoRow(label: 'مصرف رم (RAM)', value: '${faFormatInt(num.tryParse('${sys['ram_used_mb'] ?? 0}') ?? 0)} / ${faFormatInt(num.tryParse('${sys['ram_total_mb'] ?? 0}') ?? 0)} مگابایت (${faDigits('${sys['ram_pct'] ?? 0}')}٪)'),
                  _InfoRow(label: 'فضای دیسک', value: '${faDigits('${sys['disk_used_gb'] ?? 0}')} / ${faDigits('${sys['disk_total_gb'] ?? 0}')} گیگابایت (${faDigits('${sys['disk_pct'] ?? 0}')}٪)'),
                  _InfoRow(label: 'آپتایم سرور', value: '${faDigits('${sys['uptime_hours'] ?? 0}')} ساعت'),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrackingTab extends StatefulWidget {
  const _TrackingTab();

  @override
  State<_TrackingTab> createState() => _TrackingTabState();
}

class _TrackingTabState extends State<_TrackingTab> {
  final _ctrl = TextEditingController();
  String _prefix = 'TXN-';
  bool _loading = false;
  bool _searched = false;
  List<Map<String, dynamic>> _items = [];
  final List<String> _recentCodes = [];

  static const _prefixes = <({String id, String label, String sub, IconData icon, Color color})>[
    (id: 'TXN-', label: 'TXN-', sub: 'تراکنش', icon: Icons.swap_horiz_rounded, color: Color(0xFF10B981)),
    (id: 'INV-', label: 'INV-', sub: 'فاکتور', icon: Icons.receipt_long_rounded, color: Color(0xFF6366F1)),
    (id: 'SRV-', label: 'SRV-', sub: 'سرویس', icon: Icons.shield_rounded, color: Color(0xFF0EA5E9)),
    (id: 'VRC-', label: 'VRC-', sub: 'مجازی', icon: Icons.view_in_ar_rounded, color: Color(0xFF7C3AED)),
    (id: 'TKT-', label: 'TKT-', sub: 'تیکت', icon: Icons.support_agent_rounded, color: Color(0xFFF59E0B)),
    (id: 'BKG-', label: 'BKG-', sub: 'اقامتگاه', icon: Icons.villa_rounded, color: Color(0xFFEC4899)),
    (id: 'ADS-', label: 'ADS-', sub: 'آگهی', icon: Icons.campaign_rounded, color: Color(0xFFEA580C)),
    (id: 'ORD-', label: 'ORD-', sub: 'فروشگاه', icon: Icons.shopping_bag_rounded, color: Color(0xFFF43F5E)),
    (id: '', label: 'سایر', sub: 'جستجوی آزاد', icon: Icons.manage_search_rounded, color: Color(0xFF64748B)),
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData('text/plain');
    final txt = (data?.text ?? '').trim();
    if (txt.isEmpty) {
      if (mounted) karaToast(context, 'کلیپ‌بورد خالی است.', error: true);
      return;
    }
    // Auto-detect prefix from pasted code
    final up = txt.toUpperCase();
    String matched = _prefix;
    for (final pf in _prefixes) {
      if (pf.id.isNotEmpty && up.startsWith(pf.id)) {
        matched = pf.id;
        break;
      }
    }
    setState(() {
      _prefix = matched;
      _ctrl.text = matched.isNotEmpty && up.startsWith(matched) ? txt.substring(matched.length) : txt;
    });
    HapticFeedback.lightImpact();
  }

  Future<void> _search([String? overrideCode]) async {
    final raw = (overrideCode ?? _ctrl.text).trim();
    if (raw.isEmpty) {
      karaToast(context, 'ادامه کد پیگیری را وارد کنید.', error: true);
      return;
    }
    final code = overrideCode != null
        ? raw
        : ((_prefix.isNotEmpty && !raw.toUpperCase().startsWith(_prefix.toUpperCase())) ? '$_prefix$raw' : raw);
    HapticFeedback.selectionClick();
    setState(() {
      _loading = true;
      _searched = true;
    });
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/track?code=${Uri.encodeComponent(code)}');
      if (!mounted) return;
      _recentCodes.removeWhere((e) => e.toUpperCase() == code.toUpperCase());
      _recentCodes.insert(0, code);
      if (_recentCodes.length > 5) _recentCodes.removeLast();
      setState(() {
        _items = _list(res['items']);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _items = [];
        _loading = false;
      });
      karaToast(context, 'جستجو ناموفق بود.', error: true);
    }
  }

  Widget _detailRow(KaraColors c, IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        children: [
          Icon(icon, size: 15, color: c.textSecondary),
          const SizedBox(width: 7),
          Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, color: c.textSecondary)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w700, color: c.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final activePf = _prefixes.firstWhere((p) => p.id == _prefix, orElse: () => _prefixes.first);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        // Luxury Header & Prefix Picker Card
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: c.cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.045),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF14171D) : Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: activePf.color.withValues(alpha: 0.28)),
                      boxShadow: [
                        BoxShadow(color: activePf.color.withValues(alpha: 0.14), blurRadius: 10, offset: const Offset(0, 3)),
                      ],
                    ),
                    child: Center(
                      child: KaraDuotoneIcon(
                        icon: Icons.qr_code_scanner_rounded,
                        color: activePf.color,
                        size: 28,
                        isDark: isDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'رهگیری هوشمند کد پیگیری',
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'پشتیبانی از تمامی پیشوندهای سیستم کارا با تشخیص خودکار',
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              // 3x3 All-Prefix Grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _prefixes.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1.55,
                ),
                itemBuilder: (_, idx) {
                  final pf = _prefixes[idx];
                  final sel = _prefix == pf.id;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _prefix = pf.id);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: sel
                              ? LinearGradient(
                                  colors: [pf.color, pf.color.withValues(alpha: 0.78)],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                )
                              : null,
                          color: sel ? null : c.surface,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: sel ? pf.color : c.cardBorder,
                            width: sel ? 1.2 : 0.9,
                          ),
                          boxShadow: sel
                              ? [BoxShadow(color: pf.color.withValues(alpha: 0.30), blurRadius: 8, offset: const Offset(0, 3))]
                              : const [],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(pf.icon, size: 13.5, color: sel ? Colors.white : pf.color),
                                const SizedBox(width: 4),
                                Text(
                                  pf.label,
                                  textDirection: pf.id.isEmpty ? TextDirection.rtl : TextDirection.ltr,
                                  style: TextStyle(
                                    fontFamily: pf.id.isEmpty ? 'Shabnam' : 'Poppins',
                                    fontSize: 10.6,
                                    fontWeight: FontWeight.w800,
                                    color: sel ? Colors.white : c.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              pf.sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Shabnam',
                                fontSize: 9.2,
                                fontWeight: FontWeight.w700,
                                color: sel ? Colors.white.withValues(alpha: 0.9) : c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),
              // Framed LTR Input with Live Prefix Badge + Paste & Clear
              Container(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: activePf.color.withValues(alpha: 0.42), width: 1.2),
                ),
                child: Row(
                  children: [
                    if (_prefix.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.all(6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: activePf.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _prefix,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: activePf.color,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: _ctrl,
                          textAlign: TextAlign.left,
                          onSubmitted: (_) => _search(),
                          style: TextStyle(fontFamily: 'Poppins', fontSize: 13.8, fontWeight: FontWeight.w700, color: c.textPrimary),
                          decoration: InputDecoration(
                            hintText: _prefix.isEmpty ? 'نام کاربری، شناسه یا کد...' : 'ادامه کد پیگیری...',
                            hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, color: c.textSecondary),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'چسباندن',
                      onPressed: _paste,
                      icon: Icon(Icons.content_paste_rounded, color: activePf.color, size: 19),
                    ),
                    if (_ctrl.text.isNotEmpty)
                      IconButton(
                        onPressed: () {
                          _ctrl.clear();
                          setState(() {});
                        },
                        icon: Icon(Icons.close_rounded, color: c.textSecondary, size: 18),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              KaraPrimaryButton(
                label: _loading ? 'در حال جستجو...' : 'رهگیری لحظه‌ای',
                icon: Icons.search_rounded,
                expand: true,
                onPressed: _loading ? null : () => _search(),
              ),
              if (_recentCodes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('اخیر:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: c.textSecondary)),
                    for (final rc in _recentCodes)
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _search(rc),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Text(
                            rc,
                            textDirection: TextDirection.ltr,
                            style: TextStyle(fontFamily: 'Poppins', fontSize: 10, fontWeight: FontWeight.w700, color: c.textPrimary),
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
        if (_loading)
          Center(child: Padding(padding: const EdgeInsets.all(24), child: CircularProgressIndicator(color: c.primary)))
        else if (_searched && _items.isEmpty)
          const KaraEmpty(icon: Icons.search_off_rounded, title: 'موردی یافت نشد', message: 'کد پیگیری دیگری را بررسی کنید.')
        else
          ..._items.map((it) {
            final amt = num.tryParse('${it['amount'] ?? 0}') ?? 0;
            final st = '${it['status'] ?? ''}'.toLowerCase();
            final stColor = (st == 'active' || st == 'success' || st == 'paid')
                ? c.success
                : (st == 'pending' || st == 'review' ? const Color(0xFFF59E0B) : c.danger);
            final stLabel = (st == 'active' || st == 'success' || st == 'paid')
                ? 'تکمیل‌شده / موفق'
                : (st == 'pending' || st == 'review' ? 'در انتظار' : 'لغوشده / ناموفق');
            final userName = '${it['user_name'] ?? ''}'.trim();
            final userPhone = '${it['user_phone'] ?? ''}'.trim();
            final codeStr = '${it['code'] ?? ''}'.trim();
            final dateStr = '${it['date_jalali'] ?? ''}'.trim();

            Widget framedRow({
              required IconData icon,
              required Color iconColor,
              required String label,
              required Widget value,
            }) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(icon, size: 15, color: iconColor),
                    ),
                    const SizedBox(width: 9),
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: 'Shabnam',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: value,
                      ),
                    ),
                  ],
                ),
              );
            }

            final rows = <Widget>[
              if (codeStr.isNotEmpty)
                framedRow(
                  icon: Icons.qr_code_2_rounded,
                  iconColor: const Color(0xFF0EA5E9),
                  label: 'کد پیگیری',
                  value: GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: codeStr));
                      karaToast(context, 'کد پیگیری کپی شد.');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0EA5E9).withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              codeStr,
                              textDirection: TextDirection.ltr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0284C7),
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Icon(Icons.copy_rounded, size: 12.5, color: Color(0xFF0284C7)),
                        ],
                      ),
                    ),
                  ),
                ),
              if (userName.isNotEmpty)
                framedRow(
                  icon: Icons.person_rounded,
                  iconColor: const Color(0xFF6366F1),
                  label: 'کاربر',
                  value: Text(
                    userName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Shabnam',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              if (userPhone.isNotEmpty)
                framedRow(
                  icon: Icons.phone_rounded,
                  iconColor: const Color(0xFF8B5CF6),
                  label: 'شماره تماس',
                  value: Text(
                    userPhone,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              if (amt != 0)
                framedRow(
                  icon: Icons.payments_rounded,
                  iconColor: const Color(0xFF10B981),
                  label: 'مبلغ پرداختی',
                  value: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${faFormatInt(amt.abs())} تومان',
                      style: const TextStyle(
                        fontFamily: 'Shabnam',
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF059669),
                      ),
                    ),
                  ),
                ),
              if (dateStr.isNotEmpty)
                framedRow(
                  icon: Icons.schedule_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  label: 'تاریخ و ساعت',
                  value: Text(
                    faDigits(dateStr),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontFamily: 'Shabnam',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ),
            ];

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: KaraCard(
                borderColor: stColor.withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        KaraChip(label: '${it['kind_label'] ?? ''}', color: c.primary, filled: false),
                        const Spacer(),
                        KaraChip(label: stLabel, color: stColor, filled: true),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: stColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(11),
                        border: Border(right: BorderSide(color: stColor, width: 3.2)),
                      ),
                      child: Text(
                        '${it['title'] ?? ''}',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontFamilyFallback: const ['Shabnam'],
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    if (rows.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.cardBorder.withValues(alpha: 0.85)),
                        ),
                        child: Column(
                          children: [
                            for (int ri = 0; ri < rows.length; ri++) ...[
                              rows[ri],
                              if (ri < rows.length - 1)
                                Divider(height: 1, indent: 12, endIndent: 12, color: c.cardBorder.withValues(alpha: 0.6)),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

/// Sleek animated dialog for enabling/disabling a user's service with optional reason.
/// Returns `null` if cancelled, or the trimmed reason string (may be empty) if confirmed.
Future<String?> _showServiceToggleDialog(
  BuildContext context, {
  required Map<String, dynamic> service,
  required bool activate,
}) async {
  final reasonCtrl = TextEditingController();
  const quickReasons = [
    'عدم رعایت قوانین',
    'بررسی فنی و امنیتی',
    'درخواست کاربر',
    'مصرف غیرعادی',
  ];
  final titleRaw = '${service['title'] ?? 'سرویس'}'.trim();
  final cleanTitle = titleRaw.contains('·')
      ? titleRaw.split('·').first.trim()
      : (titleRaw.contains('•') ? titleRaw.split('•').first.trim() : titleRaw);
  final code = '${service['username'] ?? service['code'] ?? ''}'.trim();
  final limitGb = (service['data_limit_gb'] as num?)?.toDouble() ?? 0.0;
  final expires = '${service['expires_jalali'] ?? ''}'.trim();

  final result = await showDialog<String?>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      final c = KaraColors.of(ctx);
      final accent = activate ? c.success : c.danger;
      return StatefulBuilder(builder: (ctx, setS) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: accent.withValues(alpha: 0.42), width: 1.4),
              boxShadow: [
                BoxShadow(color: accent.withValues(alpha: 0.18), blurRadius: 28, spreadRadius: 1),
                BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 10)),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [accent.withValues(alpha: 0.25), accent.withValues(alpha: 0.08)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.6),
                        boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.28), blurRadius: 16)],
                      ),
                      child: Icon(
                        activate ? Icons.power_settings_new_rounded : Icons.gpp_bad_rounded,
                        size: 30,
                        color: accent,
                      ),
                    ).animate().scale(begin: const Offset(0.7, 0.7), end: const Offset(1, 1), duration: 280.ms, curve: Curves.easeOutBack),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    activate ? 'فعال‌سازی مجدد سرویس' : 'قطع و غیرفعال‌سازی سرویس',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w800, color: c.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    activate
                        ? 'با تأیید، سرویس روی پنل و حساب کاربر مجدداً فعال می‌شود و اعلان آن ارسال خواهد شد.'
                        : 'در صورت قندشکن بودن، کانفیگ کاربر فوراً روی پنل قطع می‌شود و علت برای او ارسال می‌گردد.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, height: 1.6, color: c.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  // Service details card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Icon(Icons.shield_rounded, size: 15, color: accent),
                            const SizedBox(width: 6),
                            Text('سرویس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                            const Spacer(),
                            Flexible(
                              child: Text(
                                cleanTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                              ),
                            ),
                          ],
                        ),
                        if (code.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.qr_code_rounded, size: 14, color: c.textSecondary),
                              const SizedBox(width: 6),
                              Text('شناسه / نام کاربری', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                              const Spacer(),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(code, style: TextStyle(fontFamily: 'Poppins', fontSize: 11.5, fontWeight: FontWeight.w700, color: c.primary)),
                              ),
                            ],
                          ),
                        ],
                        if (limitGb > 0 || expires.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.info_outline_rounded, size: 14, color: c.textSecondary),
                              const SizedBox(width: 6),
                              Text('مشخصات', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                              const Spacer(),
                              Text(
                                [
                                  if (limitGb > 0) '${faDigits(limitGb.toStringAsFixed(0))} GB',
                                  if (expires.isNotEmpty) 'انقضا ${faDigits(expires)}',
                                ].join(' • '),
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w600, color: c.textPrimary),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!activate) ...[
                    const SizedBox(height: 14),
                    Text(
                      'علت غیرفعال‌سازی (برای کاربر ارسال می‌شود)',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: quickReasons.map((r) {
                        final selected = reasonCtrl.text.trim() == r;
                        return GestureDetector(
                          onTap: () => setS(() => reasonCtrl.text = r),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: selected ? accent.withValues(alpha: 0.16) : c.card,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: selected ? accent : c.cardBorder),
                            ),
                            child: Text(
                              r,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontFamilyFallback: const ['Shabnam'],
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: selected ? accent : c.textSecondary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 2,
                      onChanged: (_) => setS(() {}),
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'علت را بنویسید یا از گزینه‌های بالا انتخاب کنید...',
                        hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary.withValues(alpha: 0.7)),
                        filled: true,
                        fillColor: c.card,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: accent, width: 1.4)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx, null),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.textPrimary,
                            backgroundColor: c.card,
                            side: BorderSide(color: c.cardBorder, width: 1.2),
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                          ),
                          child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () => Navigator.pop(ctx, reasonCtrl.text.trim()),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                          ),
                          icon: Icon(activate ? Icons.check_circle_rounded : Icons.block_rounded, size: 18),
                          label: Text(
                            activate ? 'تأیید فعال‌سازی' : 'قطع و غیرفعال‌سازی',
                            style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ).animate().scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1), duration: 220.ms, curve: Curves.easeOutCubic).fadeIn(duration: 180.ms),
        );
      });
    },
  );
  reasonCtrl.dispose();
  return result;
}

class _OrdersTab extends StatefulWidget {
  const _OrdersTab();

  @override
  State<_OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<_OrdersTab> {
  bool _loading = true;
  String _filter = 'all';
  Map<String, dynamic> _counts = const {'all': 0, 'pending': 0, 'active': 0, 'cancelled': 0};
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/orders?status=$_filter');
      if (!mounted) return;
      setState(() {
        _counts = Map<String, dynamic>.from((res['counts'] as Map?) ?? const {});
        _items = _list(res['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _deliver(Map<String, dynamic> order) async {
    final linksCtrl = TextEditingController(text: ((order['links'] as List?) ?? const []).join('\n'));
    final subCtrl = TextEditingController(text: '${order['sub_url'] ?? ''}');
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = KaraColors.of(ctx);
        bool busy = false;
        return StatefulBuilder(builder: (ctx, setS) {
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: c.cardBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(4)))),
                  const SizedBox(height: 14),
                  Text('تحویل دستی سفارش — ${order['title']}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  const SizedBox(height: 4),
                  Text('شناسه: ${order['code']} • ${order['user_name']}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
                  const SizedBox(height: 14),
                  TextField(
                    controller: subCtrl,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    decoration: const InputDecoration(labelText: 'لینک اشتراک (Sub URL - اختیاری)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: linksCtrl,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'لینک کانفیگ‌ها (هر لینک در یک خط)'),
                  ),
                  const SizedBox(height: 14),
                  KaraPrimaryButton(
                    label: busy ? 'در حال ثبت...' : 'ثبت و تحویل به کاربر',
                    icon: Icons.check_circle_rounded,
                    expand: true,
                    onPressed: busy
                        ? null
                        : () async {
                            setS(() => busy = true);
                            try {
                              await context.read<AppProvider>().api.post('/api/admin/orders/${order['id']}/deliver', {
                                'links': linksCtrl.text.trim(),
                                'sub_url': subCtrl.text.trim(),
                              });
                              if (ctx.mounted) Navigator.pop(ctx, true);
                            } catch (_) {
                              setS(() => busy = false);
                              if (ctx.mounted) karaToast(ctx, 'ثبت تحویل ناموفق بود.', error: true);
                            }
                          },
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
    linksCtrl.dispose();
    subCtrl.dispose();
    if (saved == true && mounted) {
      karaToast(context, 'سفارش با موفقیت تحویل داده شد.');
      _load();
    }
  }

  Future<void> _cancel(Map<String, dynamic> order) async {
    try {
      await context.read<AppProvider>().api.post('/api/admin/orders/${order['id']}/cancel', const {});
      if (!mounted) return;
      karaToast(context, 'سفارش لغو شد.');
      _load();
    } catch (_) {
      if (mounted) karaToast(context, 'لغو سفارش ناموفق بود.', error: true);
    }
  }

  Future<void> _toggleOrderService(Map<String, dynamic> order, bool activate) async {
    final reason = await _showServiceToggleDialog(context, service: order, activate: activate);
    if (reason == null || !mounted) return;
    try {
      final res = await context.read<AppProvider>().api.post(
        '/api/admin/services/${order['id']}/toggle',
        {'active': activate, if (!activate && reason.isNotEmpty) 'reason': reason},
      );
      if (!mounted) return;
      karaToast(context, '${res['message'] ?? (activate ? 'محصول فعال شد.' : 'محصول غیرفعال شد.')}');
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'تغییر وضعیت محصول ناموفق بود.', error: true);
    }
  }

  Future<void> _openOrderDetail(Map<String, dynamic> initialOrder) async {
    var order = Map<String, dynamic>.from(initialOrder);
    bool toggling = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = KaraColors.of(ctx);
        return StatefulBuilder(builder: (ctx, setS) {
          final st = '${order['status'] ?? ''}'.toLowerCase();
          final isPending = st == 'pending';
          final isActive = st == 'active';
          final isDisabled = st == 'disabled';
          final isCancelled = st == 'cancelled';
          final isVpn = order['is_vpn'] == true;
          final stColor = isActive
              ? c.success
              : (isPending ? const Color(0xFFF59E0B) : (isDisabled ? const Color(0xFF8B5CF6) : c.danger));
          final stLabel = isActive
              ? 'فعال / تکمیل‌شده'
              : (isPending ? 'در انتظار تحویل' : (isDisabled ? 'غیرفعال‌شده (قطع)' : 'لغوشده'));
          final rawTitle = '${order['product_title'] ?? order['title'] ?? ''}'.trim();
          final cleanTitle = rawTitle.contains('·')
              ? rawTitle.split('·').last.trim()
              : (rawTitle.contains('•') ? rawTitle.split('•').last.trim() : rawTitle);
          final kindLabel = '${order['kind_label'] ?? (isVpn ? 'قندشکن (VPN)' : 'محصول / سرویس')}'.trim();
          final categoryName = '${order['category_name'] ?? ''}'.trim();
          final price = int.tryParse('${order['price'] ?? 0}') ?? 0;
          final payMethod = '${order['payment_method'] ?? 'کیف پول کارا'}';
          final userKaraId = '${order['user_kara_id'] ?? ''}'.trim();
          final protos = (order['protocols'] as List?)?.map((e) => '$e'.toUpperCase()).toList() ?? const <String>[];
          final usedGb = (order['used_gb'] as num?)?.toDouble() ?? 0.0;
          final limitGb = (order['data_limit_gb'] as num?)?.toDouble() ?? 0.0;
          final linksCount = (order['links'] as List?)?.length ?? 0;

          Widget infoRow(IconData icon, String label, String value, {Color? valueColor, bool ltr = false, bool copyable = false}) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: c.cardBorder.withValues(alpha: 0.7)),
                    ),
                    child: Icon(icon, size: 13.5, color: c.textSecondary),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontFamilyFallback: const ['Shabnam'],
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: GestureDetector(
                        onTap: copyable && value != '—'
                            ? () {
                                Clipboard.setData(ClipboardData(text: value));
                                karaToast(ctx, '$label کپی شد.');
                              }
                            : null,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (copyable && value != '—') ...[
                              Icon(Icons.copy_rounded, size: 12.5, color: c.primary),
                              const SizedBox(width: 5),
                            ],
                            Flexible(
                              child: Text(
                                value,
                                textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
                                textAlign: TextAlign.left,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontFamilyFallback: const ['Shabnam'],
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: valueColor ?? c.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(color: stColor.withValues(alpha: 0.3)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(4)))),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: stColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: stColor.withValues(alpha: 0.35)),
                        ),
                        child: Icon(isVpn ? Icons.shield_rounded : Icons.shopping_bag_rounded, color: stColor, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cleanTitle.isEmpty ? 'سفارش قندشکن' : cleanTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            KaraChip(label: stLabel, color: stColor, filled: true),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: Icon(Icons.close_rounded, color: c.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Price & Payment highlight banner
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [c.primary.withValues(alpha: 0.14), c.card],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.primary.withValues(alpha: 0.28)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('مبلغ پرداختی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                              const SizedBox(height: 2),
                              Text(
                                price > 0 ? '${faFormatInt(price)} تومان' : 'رایگان',
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w800, color: c.primary),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.account_balance_wallet_rounded, size: 15, color: c.success),
                              const SizedBox(width: 6),
                              Text(
                                payMethod,
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: c.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Details box
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Column(
                      children: [
                        infoRow(Icons.person_outline_rounded, 'کاربر', '${order['user_name'] ?? '—'}'),
                        if (userKaraId.isNotEmpty) ...[
                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                          infoRow(Icons.badge_outlined, 'شناسه کاربری', userKaraId, valueColor: c.primary, ltr: true, copyable: true),
                        ],
                        if ('${order['user_phone'] ?? ''}'.isNotEmpty) ...[
                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                          infoRow(Icons.phone_outlined, 'شماره تماس', '${order['user_phone']}', ltr: true),
                        ],
                        Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                        infoRow(Icons.category_rounded, 'نوع محصول', kindLabel, valueColor: c.primary),
                        if (categoryName.isNotEmpty) ...[
                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                          infoRow(Icons.folder_outlined, 'دسته‌بندی', categoryName),
                        ],
                        Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                        infoRow(Icons.qr_code_rounded, 'کد پیگیری / سرویس', '${order['code'] ?? '—'}', valueColor: c.primary, ltr: true, copyable: true),
                        if (protos.isNotEmpty) ...[
                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                          infoRow(Icons.hub_rounded, 'پروتکل', protos.join(' • '), ltr: true),
                        ],
                        if (isVpn) ...[
                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                          infoRow(
                            Icons.data_usage_rounded,
                            'مصرف حجم',
                            limitGb > 0
                                ? '${faDigits(usedGb.toStringAsFixed(usedGb == 0 ? 0 : 2))} / ${faDigits(limitGb.toStringAsFixed(0))} GB'
                                : '${faDigits(usedGb.toStringAsFixed(usedGb == 0 ? 0 : 2))} GB (نامحدود)',
                            ltr: true,
                          ),
                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                          infoRow(Icons.vpn_key_rounded, 'تعداد کانفیگ', '${faFormatInt(linksCount)} مورد'),
                        ],
                        if ('${order['created_jalali'] ?? ''}'.isNotEmpty) ...[
                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                          infoRow(Icons.schedule_rounded, 'تاریخ و ساعت ثبت', faDigits('${order['created_jalali']}')),
                        ],
                        if ('${order['expires_jalali'] ?? ''}'.isNotEmpty) ...[
                          Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                          infoRow(Icons.event_rounded, 'تاریخ انقضا', faDigits('${order['expires_jalali']}')),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Instant Enable / Disable button (cuts/restores VPN config immediately on panel!)
                  if (!isCancelled) ...[
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      child: FilledButton.icon(
                        onPressed: toggling
                            ? null
                            : () async {
                                final targetActive = !isActive;
                                final reason = await _showServiceToggleDialog(ctx, service: order, activate: targetActive);
                                if (reason == null) return;
                                setS(() => toggling = true);
                                try {
                                  final res = await context.read<AppProvider>().api.post(
                                    '/api/admin/services/${order['id']}/toggle',
                                    {'active': targetActive, if (!targetActive && reason.isNotEmpty) 'reason': reason},
                                  );
                                  if (!mounted) return;
                                  setS(() {
                                    order['status'] = '${res['status'] ?? (targetActive ? 'active' : 'disabled')}';
                                    toggling = false;
                                  });
                                  karaToast(context, '${res['message'] ?? (targetActive ? 'محصول فعال شد.' : 'محصول غیرفعال شد.')}');
                                  _load();
                                } catch (_) {
                                  setS(() => toggling = false);
                                  if (ctx.mounted) karaToast(ctx, 'تغییر وضعیت ناموفق بود.', error: true);
                                }
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: isActive ? c.danger : c.success,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: toggling
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : Icon(isActive ? Icons.block_rounded : Icons.power_settings_new_rounded, size: 19),
                        label: Text(
                          toggling
                              ? 'در حال اعمال روی پنل...'
                              : (isActive
                                  ? (isVpn ? 'غیرفعال کردن محصول و قطع کانفیگ' : 'غیرفعال کردن محصول')
                                  : (isVpn ? 'فعال‌سازی مجدد محصول و کانفیگ' : 'فعال‌سازی مجدد محصول')),
                          style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      if (isVpn)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _deliver(order);
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.primary,
                              backgroundColor: c.primary.withValues(alpha: 0.08),
                              side: BorderSide(color: c.primary.withValues(alpha: 0.35)),
                              minimumSize: const Size.fromHeight(44),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.edit_note_rounded, size: 18),
                            label: Text(isPending ? 'تحویل محصول' : 'ویرایش کانفیگ', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      if (isVpn && !isCancelled) const SizedBox(width: 8),
                      if (!isCancelled)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _cancel(order);
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.danger,
                              backgroundColor: c.danger.withValues(alpha: 0.06),
                              side: BorderSide(color: c.danger.withValues(alpha: 0.35)),
                              minimumSize: const Size.fromHeight(44),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.cancel_outlined, size: 17),
                            label: const Text('لغو سفارش', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    const tabs = [
      (id: 'all', label: 'همه', icon: Icons.dashboard_rounded, color: Color(0xFFFF6B00)),
      (id: 'pending', label: 'در انتظار', icon: Icons.hourglass_top_rounded, color: Color(0xFFF59E0B)),
      (id: 'active', label: 'فعال', icon: Icons.verified_rounded, color: Color(0xFF10B981)),
      (id: 'disabled', label: 'غیرفعال', icon: Icons.pause_circle_rounded, color: Color(0xFF6366F1)),
      (id: 'cancelled', label: 'لغوشده', icon: Icons.cancel_rounded, color: Color(0xFFEF4444)),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.cardBorder.withValues(alpha: 0.85)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  for (final t in tabs) ...[
                    Builder(builder: (context) {
                      final isSel = _filter == t.id;
                      final cnt = num.tryParse('${_counts[t.id] ?? 0}') ?? 0;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (_filter == t.id) return;
                          HapticFeedback.selectionClick();
                          setState(() => _filter = t.id);
                          _load();
                        },
                        child: AnimatedScale(
                          scale: isSel ? 1.0 : 0.96,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutBack,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              gradient: isSel
                                  ? LinearGradient(
                                      colors: [t.color, t.color.withValues(alpha: 0.78)],
                                      begin: Alignment.topRight,
                                      end: Alignment.bottomLeft,
                                    )
                                  : null,
                              color: isSel ? null : c.surface,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: isSel ? t.color.withValues(alpha: 0.6) : c.cardBorder.withValues(alpha: 0.7),
                                width: isSel ? 1.2 : 1,
                              ),
                              boxShadow: isSel
                                  ? [
                                      BoxShadow(
                                        color: t.color.withValues(alpha: 0.36),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ]
                                  : const [],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  t.icon,
                                  size: 15,
                                  color: isSel ? Colors.white : t.color,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  t.label,
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: isSel ? Colors.white : c.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: isSel
                                        ? Colors.white.withValues(alpha: 0.24)
                                        : t.color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    faFormatInt(cnt),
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
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: c.primary))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: c.primary,
                  child: _items.isEmpty
                      ? const KaraEmpty(icon: Icons.inventory_2_outlined, title: 'سفارشی یافت نشد', message: 'در این دسته فعلاً سفارشی ثبت نشده است.')
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
                          itemCount: _items.length,
                          itemBuilder: (_, i) {
                            final o = _items[i];
                            final st = '${o['status'] ?? ''}'.toLowerCase();
                            final isPending = st == 'pending';
                            final isDone = st == 'active';
                            final isDisabled = st == 'disabled';
                            final stColor = isDone
                                ? c.success
                                : (isPending ? const Color(0xFFF59E0B) : (isDisabled ? const Color(0xFF8B5CF6) : c.danger));
                            final stLabel = isDone
                                ? 'فعال'
                                : (isPending ? 'در انتظار' : (isDisabled ? 'غیرفعال' : 'لغوشده'));
                            final rawTitle = '${o['product_title'] ?? o['title'] ?? ''}'.trim();
                            final cleanTitle = rawTitle.contains('·')
                                ? rawTitle.split('·').last.trim()
                                : (rawTitle.contains('•') ? rawTitle.split('•').last.trim() : rawTitle);
                            final isVpn = o['is_vpn'] == true;
                            final kindLabel = '${o['kind_label'] ?? (isVpn ? 'قندشکن (VPN)' : 'محصول / سرویس')}'.trim();
                            final categoryName = '${o['category_name'] ?? ''}'.trim();
                            final price = int.tryParse('${o['price'] ?? 0}') ?? 0;
                            final payMethod = '${o['payment_method'] ?? 'کیف پول کارا'}';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(18),
                                  onTap: () => _openOrderDetail(o),
                                  child: KaraCard(
                                    borderColor: isPending ? stColor.withValues(alpha: 0.38) : (isDisabled ? stColor.withValues(alpha: 0.32) : c.cardBorder),
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 42,
                                              height: 42,
                                              decoration: BoxDecoration(
                                                color: stColor.withValues(alpha: 0.14),
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(color: stColor.withValues(alpha: 0.28)),
                                              ),
                                              child: Icon(Icons.shield_rounded, color: stColor, size: 21),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    cleanTitle.isEmpty ? 'سفارش قندشکن' : cleanTitle,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    price > 0 ? '${faFormatInt(price)} تومان • $payMethod' : 'رایگان',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w600, color: c.textSecondary),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            KaraChip(label: stLabel, color: stColor, filled: true),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: c.surface,
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(color: c.cardBorder),
                                          ),
                                          child: Column(
                                            children: [
                                              // Sleek framed user info block
                                              Container(
                                                padding: const EdgeInsets.all(10),
                                                decoration: BoxDecoration(
                                                  color: c.primary.withValues(alpha: 0.05),
                                                  borderRadius: BorderRadius.circular(11),
                                                  border: Border.all(color: c.primary.withValues(alpha: 0.16)),
                                                ),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Container(
                                                          width: 30,
                                                          height: 30,
                                                          decoration: BoxDecoration(
                                                            gradient: c.primaryGradient,
                                                            borderRadius: BorderRadius.circular(9),
                                                          ),
                                                          child: const Icon(Icons.person_rounded, size: 16, color: Colors.white),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        Expanded(
                                                          child: Text(
                                                            '${o['user_name'] ?? '—'}',
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                                                          ),
                                                        ),
                                                        if ('${o['user_kara_id'] ?? ''}'.trim().isNotEmpty)
                                                          GestureDetector(
                                                            onTap: () {
                                                              final kid = '${o['user_kara_id']}'.trim();
                                                              Clipboard.setData(ClipboardData(text: kid));
                                                              karaToast(context, 'شناسه کارا کپی شد.');
                                                            },
                                                            child: Container(
                                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                                              decoration: BoxDecoration(
                                                                color: c.primary.withValues(alpha: 0.14),
                                                                borderRadius: BorderRadius.circular(7),
                                                                border: Border.all(color: c.primary.withValues(alpha: 0.3)),
                                                              ),
                                                              child: Row(
                                                                mainAxisSize: MainAxisSize.min,
                                                                children: [
                                                                  Text(
                                                                    '${o['user_kara_id']}'.trim(),
                                                                    textDirection: TextDirection.ltr,
                                                                    style: TextStyle(fontFamily: 'Poppins', fontSize: 10, fontWeight: FontWeight.w800, color: c.primary),
                                                                  ),
                                                                  const SizedBox(width: 4),
                                                                  Icon(Icons.copy_rounded, size: 11, color: c.primary),
                                                                ],
                                                              ),
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                    if ('${o['user_phone'] ?? ''}'.trim().isNotEmpty || '${o['user_email'] ?? ''}'.trim().isNotEmpty) ...[
                                                      const SizedBox(height: 8),
                                                      Divider(height: 1, color: c.primary.withValues(alpha: 0.14)),
                                                      const SizedBox(height: 7),
                                                      if ('${o['user_phone'] ?? ''}'.trim().isNotEmpty)
                                                        Padding(
                                                          padding: EdgeInsets.only(bottom: '${o['user_email'] ?? ''}'.trim().isNotEmpty ? 5 : 0),
                                                          child: Row(
                                                            children: [
                                                              Icon(Icons.phone_rounded, size: 13, color: const Color(0xFF10B981)),
                                                              const SizedBox(width: 6),
                                                              Text('تلفن', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary)),
                                                              const Spacer(),
                                                              GestureDetector(
                                                                onTap: () {
                                                                  Clipboard.setData(ClipboardData(text: '${o['user_phone']}'.trim()));
                                                                  karaToast(context, 'شماره تماس کپی شد.');
                                                                },
                                                                child: Text(
                                                                  '${o['user_phone']}'.trim(),
                                                                  textDirection: TextDirection.ltr,
                                                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 11, fontWeight: FontWeight.w700, color: c.textPrimary),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      if ('${o['user_email'] ?? ''}'.trim().isNotEmpty)
                                                        Row(
                                                          children: [
                                                            Icon(Icons.email_rounded, size: 13, color: const Color(0xFF0EA5E9)),
                                                            const SizedBox(width: 6),
                                                            Text('ایمیل', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary)),
                                                            const SizedBox(width: 8),
                                                            Expanded(
                                                              child: GestureDetector(
                                                                onTap: () {
                                                                  Clipboard.setData(ClipboardData(text: '${o['user_email']}'.trim()));
                                                                  karaToast(context, 'ایمیل کپی شد.');
                                                                },
                                                                child: Text(
                                                                  '${o['user_email']}'.trim(),
                                                                  textAlign: TextAlign.left,
                                                                  textDirection: TextDirection.ltr,
                                                                  maxLines: 1,
                                                                  overflow: TextOverflow.ellipsis,
                                                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Row(
                                                children: [
                                                  Icon(Icons.category_rounded, size: 14, color: c.textSecondary),
                                                  const SizedBox(width: 6),
                                                  Text('نوع / دسته‌بندی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      categoryName.isNotEmpty && categoryName != kindLabel ? '$kindLabel • $categoryName' : kindLabel,
                                                      textAlign: TextAlign.left,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: c.primary),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                                              const SizedBox(height: 6),
                                              Row(
                                                children: [
                                                  Icon(Icons.qr_code_rounded, size: 14, color: c.textSecondary),
                                                  const SizedBox(width: 6),
                                                  Text('کد پیگیری', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                                                  const Spacer(),
                                                  Directionality(
                                                    textDirection: TextDirection.ltr,
                                                    child: Text('${o['code'] ?? '—'}', style: TextStyle(fontFamily: 'Poppins', fontSize: 11.5, fontWeight: FontWeight.w700, color: c.primary)),
                                                  ),
                                                ],
                                              ),
                                              if ('${o['created_jalali'] ?? ''}'.isNotEmpty) ...[
                                                const SizedBox(height: 6),
                                                Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                                                const SizedBox(height: 6),
                                                Row(
                                                  children: [
                                                    Icon(Icons.schedule_rounded, size: 14, color: c.textSecondary),
                                                    const SizedBox(width: 6),
                                                    Text('تاریخ و ساعت', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                                                    const Spacer(),
                                                    Text(faDigits('${o['created_jalali']}'), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w600, color: c.textPrimary)),
                                                  ],
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            if (isPending) ...[
                                              Expanded(
                                                flex: 2,
                                                child: ElevatedButton.icon(
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: c.primary,
                                                    foregroundColor: Colors.white,
                                                    elevation: 0,
                                                    minimumSize: const Size.fromHeight(40),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                                  ),
                                                  onPressed: () => _deliver(o),
                                                  icon: const Icon(Icons.send_rounded, size: 15),
                                                  label: const Text('تحویل محصول', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800)),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                            Expanded(
                                              child: OutlinedButton.icon(
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor: isDone ? c.danger : c.success,
                                                  backgroundColor: (isDone ? c.danger : c.success).withValues(alpha: 0.06),
                                                  side: BorderSide(color: (isDone ? c.danger : c.success).withValues(alpha: 0.35)),
                                                  minimumSize: const Size.fromHeight(40),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                                ),
                                                onPressed: st == 'cancelled' ? null : () => _toggleOrderService(o, !isDone),
                                                icon: Icon(isDone ? Icons.block_rounded : Icons.power_settings_new_rounded, size: 15),
                                                label: Text(
                                                  isDone ? 'غیرفعال' : (isDisabled ? 'فعال‌سازی' : 'جزئیات'),
                                                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: OutlinedButton.icon(
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor: c.primary,
                                                  backgroundColor: c.primary.withValues(alpha: 0.06),
                                                  side: BorderSide(color: c.primary.withValues(alpha: 0.3)),
                                                  minimumSize: const Size.fromHeight(40),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                                ),
                                                onPressed: () => _openOrderDetail(o),
                                                icon: const Icon(Icons.visibility_rounded, size: 15),
                                                label: const Text('جزئیات', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700)),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ).animate().fadeIn(delay: (i.clamp(0, 6) * 30).ms, duration: 220.ms).slideY(begin: 0.04, end: 0);
                          },
                        ),
                ),
        ),
      ],
    );
  }
}

class _FinanceTab extends StatefulWidget {
  final int initialSub;
  const _FinanceTab({super.key, this.initialSub = 0});

  @override
  State<_FinanceTab> createState() => _FinanceTabState();
}

class _FinanceTabState extends State<_FinanceTab> {
  late int _sub; // 0: gateways & wallet, 1: payments & receipts, 2: revenue analytics

  @override
  void initState() {
    super.initState();
    _sub = widget.initialSub.clamp(0, 2);
  }

  Widget _financeDockItem({
    required int index,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Color> gradient,
    required KaraColors c,
  }) {
    final active = _sub == index;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (_sub == index) return;
            HapticFeedback.selectionClick();
            setState(() => _sub = index);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              gradient: active
                  ? LinearGradient(
                      colors: gradient,
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    )
                  : null,
              color: active ? null : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: gradient.last.withValues(alpha: 0.32),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : const [],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: active
                        ? Colors.white.withValues(alpha: 0.22)
                        : gradient.first.withValues(alpha: c.isDark ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    size: 17,
                    color: active ? Colors.white : gradient.first,
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Shabnam',
                      fontSize: 11.4,
                      fontWeight: active ? FontWeight.w900 : FontWeight.w800,
                      color: active ? Colors.white : c.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 1.5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: 'Shabnam',
                      fontSize: 9.2,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white.withValues(alpha: 0.86) : c.textSecondary,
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

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: c.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.26 : 0.045),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                _financeDockItem(
                  index: 0,
                  title: 'درگاه‌ها',
                  subtitle: 'بانک و کیف‌پول',
                  icon: Icons.account_balance_rounded,
                  gradient: const [Color(0xFF2563EB), Color(0xFF4F46E5)],
                  c: c,
                ),
                const SizedBox(width: 5),
                _financeDockItem(
                  index: 1,
                  title: 'پرداخت‌ها',
                  subtitle: 'رسید و تأیید',
                  icon: Icons.receipt_long_rounded,
                  gradient: const [Color(0xFFFF8A3D), Color(0xFFFF5500)],
                  c: c,
                ),
                const SizedBox(width: 5),
                _financeDockItem(
                  index: 2,
                  title: 'درآمد و آمار',
                  subtitle: 'گزارش زنده',
                  icon: Icons.trending_up_rounded,
                  gradient: const [Color(0xFF10B981), Color(0xFF059669)],
                  c: c,
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            child: _sub == 0
                ? ListView(
                    key: const ValueKey('finance_gateways'),
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                    physics: const BouncingScrollPhysics(),
                    children: const [_WalletGatewaysPanel()],
                  )
                : (_sub == 1
                    ? const _PaymentsTab(key: ValueKey('finance_payments'))
                    : const KaraRevenueAdminPanel(key: ValueKey('finance_revenue'))),
          ),
        ),
      ],
    );
  }
}

class _WalletGatewaysPanel extends StatefulWidget {
  const _WalletGatewaysPanel();

  @override
  State<_WalletGatewaysPanel> createState() => _WalletGatewaysPanelState();
}

class _WalletGatewaysPanelState extends State<_WalletGatewaysPanel> {
  bool _loading = true;
  bool _saving = false;
  String _expandedGw = '';

  int _minCharge = 50000;
  int _maxCharge = 100000000;

  bool _cardEnabled = true;
  final _cardNumCtrl = TextEditingController();
  final _cardHolderCtrl = TextEditingController();
  final _cardBankCtrl = TextEditingController();
  final _cardShebaCtrl = TextEditingController();

  bool _zpEnabled = false;
  bool _zpSandbox = false;
  final _zpMerchantCtrl = TextEditingController();

  bool _cpEnabled = false;
  final _cpKeyCtrl = TextEditingController();

  bool _npEnabled = false;
  final _npKeyCtrl = TextEditingController();

  bool _cbEnabled = false;
  final _cbPkgCtrl = TextEditingController();
  final _cbRsaCtrl = TextEditingController();
  final _cbTokenCtrl = TextEditingController();
  final _cbSkuCtrl = TextEditingController(text: 'kara_wallet_');

  bool _mkEnabled = false;
  final _mkPkgCtrl = TextEditingController();
  final _mkRsaCtrl = TextEditingController();
  final _mkTokenCtrl = TextEditingController();
  final _mkSkuCtrl = TextEditingController(text: 'kara_wallet_');

  List<Map<String, dynamic>> _coins = [];
  final Map<String, TextEditingController> _coinCtrls = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cardNumCtrl.dispose();
    _cardHolderCtrl.dispose();
    _cardBankCtrl.dispose();
    _cardShebaCtrl.dispose();
    _zpMerchantCtrl.dispose();
    _cpKeyCtrl.dispose();
    _npKeyCtrl.dispose();
    _cbPkgCtrl.dispose();
    _cbRsaCtrl.dispose();
    _cbTokenCtrl.dispose();
    _cbSkuCtrl.dispose();
    _mkPkgCtrl.dispose();
    _mkRsaCtrl.dispose();
    _mkTokenCtrl.dispose();
    _mkSkuCtrl.dispose();
    for (final c in _coinCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final api = context.read<AppProvider>().api;
      final gw = await api.get('/api/admin/gateways');
      final st = await api.adminSettings();
      final map = (st['settings'] as Map?) ?? const {};
      if (!mounted) return;
      setState(() {
        _minCharge = int.tryParse('${map['kara_wallet_min'] ?? 50000}') ?? 50000;
        _maxCharge = int.tryParse('${map['kara_wallet_max'] ?? 100000000}') ?? 100000000;

        final card = (gw['card'] as Map?) ?? const {};
        _cardEnabled = card['enabled'] == true;
        _cardNumCtrl.text = _formatAdminCardDash('${card['card_number'] ?? ''}');
        _cardHolderCtrl.text = '${card['holder_name'] ?? ''}';
        _cardBankCtrl.text = '${card['bank_name'] ?? ''}';
        _cardShebaCtrl.text = '${card['sheba'] ?? ''}';

        final zp = (gw['zarinpal'] as Map?) ?? const {};
        _zpEnabled = zp['enabled'] == true;
        _zpSandbox = zp['sandbox'] == true;
        _zpMerchantCtrl.text = '${zp['merchant_id'] ?? ''}';

        final cp = (gw['cubepay'] as Map?) ?? const {};
        _cpEnabled = cp['enabled'] == true;
        _cpKeyCtrl.text = '${cp['api_key'] ?? ''}';

        final np = (gw['nowpayments'] as Map?) ?? const {};
        _npEnabled = np['enabled'] == true;
        _npKeyCtrl.text = '${np['api_key'] ?? ''}';

        final cb = (gw['cafebazaar'] as Map?) ?? const {};
        _cbEnabled = cb['enabled'] == true;
        _cbPkgCtrl.text = '${cb['package_name'] ?? ''}';
        _cbRsaCtrl.text = '${cb['rsa_public_key'] ?? ''}';
        _cbTokenCtrl.text = '${cb['refresh_token'] ?? ''}';
        _cbSkuCtrl.text = '${cb['sku_prefix'] ?? 'kara_wallet_'}';

        final mk = (gw['myket'] as Map?) ?? const {};
        _mkEnabled = mk['enabled'] == true;
        _mkPkgCtrl.text = '${mk['package_name'] ?? ''}';
        _mkRsaCtrl.text = '${mk['rsa_public_key'] ?? ''}';
        _mkTokenCtrl.text = '${mk['access_token'] ?? ''}';
        _mkSkuCtrl.text = '${mk['sku_prefix'] ?? 'kara_wallet_'}';

        _coins = _list(gw['crypto_catalog']);
        for (final coin in _coins) {
          final id = '${coin['id']}';
          _coinCtrls[id] = TextEditingController(text: '${coin['address'] ?? ''}');
        }
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveAll() async {
    setState(() => _saving = true);
    try {
      final api = context.read<AppProvider>().api;
      await api.adminSaveSettings({
        'kara_wallet_min': _minCharge,
        'kara_wallet_max': _maxCharge,
      });
      final cryptoMap = <String, dynamic>{};
      for (final coin in _coins) {
        final id = '${coin['id']}';
        cryptoMap[id] = {
          'enabled': coin['enabled'] == true,
          'address': _coinCtrls[id]?.text.trim() ?? '',
        };
      }
      await api.post('/api/admin/gateways', {
        'card': {
          'enabled': _cardEnabled,
          'card_number': _cardNumCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
          'holder_name': _cardHolderCtrl.text.trim(),
          'bank_name': _cardBankCtrl.text.trim(),
          'sheba': _cardShebaCtrl.text.replaceAll(RegExp(r'\s+'), '').toUpperCase(),
        },
        'zarinpal': {
          'enabled': _zpEnabled,
          'sandbox': _zpSandbox,
          'merchant_id': _zpMerchantCtrl.text.trim(),
        },
        'cubepay': {
          'enabled': _cpEnabled,
          'api_key': _cpKeyCtrl.text.trim(),
        },
        'nowpayments': {
          'enabled': _npEnabled,
          'api_key': _npKeyCtrl.text.trim(),
        },
        'cafebazaar': {
          'enabled': _cbEnabled,
          'package_name': _cbPkgCtrl.text.trim(),
          'rsa_public_key': _cbRsaCtrl.text.trim(),
          'refresh_token': _cbTokenCtrl.text.trim(),
          'sku_prefix': _cbSkuCtrl.text.trim(),
        },
        'myket': {
          'enabled': _mkEnabled,
          'package_name': _mkPkgCtrl.text.trim(),
          'rsa_public_key': _mkRsaCtrl.text.trim(),
          'access_token': _mkTokenCtrl.text.trim(),
          'sku_prefix': _mkSkuCtrl.text.trim(),
        },
        'crypto_coins': cryptoMap,
      });
      if (!mounted) return;
      karaToast(context, 'تنظیمات کیف‌پول و درگاه‌ها ذخیره شد.');
    } catch (_) {
      if (mounted) karaToast(context, 'ذخیره ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: Padding(padding: const EdgeInsets.all(24), child: CircularProgressIndicator(color: c.primary)));
    const minOpts = [20000, 50000, 100000, 200000];
    const maxOpts = [10000000, 50000000, 100000000, 200000000];

    final activeCount = [
      _cardEnabled,
      _zpEnabled,
      _cpEnabled,
      _npEnabled,
      _cbEnabled,
      _mkEnabled,
    ].where((e) => e).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KaraCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF10B981), Color(0xFF059669)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.account_balance_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مدیریت مالی و درگاه‌ها',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'سقف شارژ کیف‌پول و درگاه‌های پرداخت کاربران',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: (activeCount > 0 ? c.success : c.warning).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${faFormatInt(activeCount)} از ۶ فعال',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontFamilyFallback: const ['Shabnam'],
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: activeCount > 0 ? c.success : c.warning,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        KaraCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.tune_rounded, size: 17, color: c.primary),
                  const SizedBox(width: 6),
                  Text('محدوده شارژ کیف‌پول', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                ],
              ),
              const SizedBox(height: 12),
              Text('حداقل مبلغ شارژ', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
              const SizedBox(height: 8),
              _amountGrid(
                c: c,
                values: minOpts,
                selected: _minCharge,
                labelOf: (v) => '${faFormatInt(v)} تومان',
                onSelect: (v) => setState(() => _minCharge = v),
              ),
              const SizedBox(height: 14),
              Text('حداکثر مبلغ شارژ', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
              const SizedBox(height: 8),
              _amountGrid(
                c: c,
                values: maxOpts,
                selected: _maxCharge,
                labelOf: (v) => '${faFormatInt(v ~/ 1000000)} میلیون تومان',
                onSelect: (v) => setState(() => _maxCharge = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 8),
          child: Text(
            'درگاه‌های پرداخت',
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
          ),
        ),
        _gatewayCard(
          id: 'card',
          c: c,
          title: 'کارت به کارت',
          subtitle: 'واریز مستقیم و تأیید رسید',
          accent: const Color(0xFF10B981),
          icon: Icons.payments_rounded,
          enabled: _cardEnabled,
          onToggle: (v) => setState(() {
            _cardEnabled = v;
            if (v) {
              _expandedGw = 'card';
            } else if (_expandedGw == 'card') {
              _expandedGw = '';
            }
          }),
          children: [
            TextField(
              controller: _cardNumCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [_AdminCardDashFormatter()],
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: const TextStyle(fontFamily: 'Poppins', letterSpacing: 1.0, fontWeight: FontWeight.w700),
              decoration: const InputDecoration(labelText: 'شماره کارت', hintText: '6037-0000-0000-0000'),
            ),
            const SizedBox(height: 8),
            TextField(controller: _cardHolderCtrl, decoration: const InputDecoration(labelText: 'نام صاحب کارت')),
            const SizedBox(height: 8),
            TextField(controller: _cardBankCtrl, decoration: const InputDecoration(labelText: 'نام بانک')),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF14B8A6).withValues(alpha: c.isDark ? 0.12 : 0.07),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: const Color(0xFF14B8A6).withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF0D9488), size: 16),
                      const SizedBox(width: 6),
                      Text(
                        'شماره شبا (اختیاری)',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF14B8A6).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text(
                          'نمایش در همه درگاه‌ها',
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF0F766E)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _cardShebaCtrl,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 12.6, letterSpacing: 0.7, fontWeight: FontWeight.w700),
                    decoration: const InputDecoration(
                      labelText: 'شماره شبا (IR + ۲۴ رقم)',
                      hintText: 'IR120170000000123456789012',
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _gatewayCard(
          id: 'zp',
          c: c,
          title: 'زرین‌پال',
          subtitle: 'درگاه آنلاین بانکی (شتاب)',
          accent: const Color(0xFFD97706),
          icon: Icons.account_balance_wallet_rounded,
          enabled: _zpEnabled,
          onToggle: (v) => setState(() {
            _zpEnabled = v;
            if (v) {
              _expandedGw = 'zp';
            } else if (_expandedGw == 'zp') {
              _expandedGw = '';
            }
          }),
          children: [
            TextField(controller: _zpMerchantCtrl, textDirection: TextDirection.ltr, textAlign: TextAlign.left, decoration: const InputDecoration(labelText: 'Merchant ID زرین‌پال')),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('حالت آزمایشی (Sandbox)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5)),
              value: _zpSandbox,
              activeColor: const Color(0xFFD97706),
              onChanged: (v) => setState(() => _zpSandbox = v),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _gatewayCard(
          id: 'cp',
          c: c,
          title: 'کیوبی‌پی (CubePay)',
          subtitle: 'پرداخت سریع آنلاین',
          accent: const Color(0xFF06B6D4),
          icon: Icons.credit_card_rounded,
          enabled: _cpEnabled,
          onToggle: (v) => setState(() {
            _cpEnabled = v;
            if (v) {
              _expandedGw = 'cp';
            } else if (_expandedGw == 'cp') {
              _expandedGw = '';
            }
          }),
          children: [
            TextField(controller: _cpKeyCtrl, textDirection: TextDirection.ltr, textAlign: TextAlign.left, decoration: const InputDecoration(labelText: 'کلید API کیوبی‌پی')),
          ],
        ),
        const SizedBox(height: 10),
        _gatewayCard(
          id: 'np',
          c: c,
          title: 'ارز دیجیتال خودکار',
          subtitle: 'NowPayments و کیف‌پول مستقیم',
          accent: const Color(0xFFF59E0B),
          icon: Icons.currency_bitcoin_rounded,
          enabled: _npEnabled,
          onToggle: (v) => setState(() {
            _npEnabled = v;
            if (v) {
              _expandedGw = 'np';
            } else if (_expandedGw == 'np') {
              _expandedGw = '';
            }
          }),
          children: [
            TextField(controller: _npKeyCtrl, textDirection: TextDirection.ltr, textAlign: TextAlign.left, decoration: const InputDecoration(labelText: 'کلید API NowPayments')),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: Text('ارزهای فعال', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.bold, color: c.textPrimary)),
            ),
            const SizedBox(height: 8),
            ..._coins.map((coin) {
              final id = '${coin['id']}';
              final sym = '${coin['symbol']}';
              final on = coin['enabled'] == true;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: on ? const Color(0xFFF59E0B).withValues(alpha: 0.45) : c.cardBorder),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(sym, style: const TextStyle(fontFamily: 'Poppins', fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFFF59E0B))),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('${coin['name']} • ${coin['network']}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.bold, color: c.textPrimary)),
                        ),
                        Switch(
                          value: on,
                          activeColor: const Color(0xFFF59E0B),
                          onChanged: (v) => setState(() => coin['enabled'] = v),
                        ),
                      ],
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: on
                          ? Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: TextField(
                                controller: _coinCtrls[id],
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.left,
                                decoration: InputDecoration(labelText: 'آدرس ولت $sym (${coin['network']})', isDense: true),
                              ),
                            ).animate().fadeIn(duration: 220.ms).slideY(begin: -0.06, end: 0, curve: Curves.easeOutCubic)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
        const SizedBox(height: 10),
        _gatewayCard(
          id: 'cb',
          c: c,
          title: 'کافه بازار',
          subtitle: 'پرداخت درون‌برنامه‌ای اندروید',
          accent: const Color(0xFF16A34A),
          icon: Icons.storefront_rounded,
          enabled: _cbEnabled,
          onToggle: (v) => setState(() {
            _cbEnabled = v;
            if (v) {
              _expandedGw = 'cb';
            } else if (_expandedGw == 'cb') {
              _expandedGw = '';
            }
          }),
          children: [
            TextField(
              controller: _cbPkgCtrl,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              decoration: const InputDecoration(labelText: 'نام پکیج (Package Name)', hintText: 'com.example.kara'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _cbRsaCtrl,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'کلید عمومی RSA (Billing Key)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _cbTokenCtrl,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              decoration: const InputDecoration(labelText: 'توکن احراز هویت (Refresh Token)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _cbSkuCtrl,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              decoration: const InputDecoration(labelText: 'پیشوند شناسه محصول (SKU Prefix)'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _gatewayCard(
          id: 'mk',
          c: c,
          title: 'مایکت',
          subtitle: 'پرداخت درون‌برنامه‌ای اندروید',
          accent: const Color(0xFF2563EB),
          icon: Icons.shopping_bag_rounded,
          enabled: _mkEnabled,
          onToggle: (v) => setState(() {
            _mkEnabled = v;
            if (v) {
              _expandedGw = 'mk';
            } else if (_expandedGw == 'mk') {
              _expandedGw = '';
            }
          }),
          children: [
            TextField(
              controller: _mkPkgCtrl,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              decoration: const InputDecoration(labelText: 'نام پکیج (Package Name)', hintText: 'com.example.kara'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _mkRsaCtrl,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'کلید عمومی RSA مایکت'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _mkTokenCtrl,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              decoration: const InputDecoration(labelText: 'Access Token (X-Access-Token)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _mkSkuCtrl,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              decoration: const InputDecoration(labelText: 'پیشوند شناسه محصول (SKU Prefix)'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        KaraPrimaryButton(
          label: _saving ? 'در حال ذخیره...' : 'ذخیره تنظیمات مالی و درگاه‌ها',
          icon: Icons.save_rounded,
          expand: true,
          onPressed: _saving ? null : _saveAll,
        ),
      ],
    );
  }

  Widget _amountGrid({
    required KaraColors c,
    required List<int> values,
    required int selected,
    required String Function(int) labelOf,
    required ValueChanged<int> onSelect,
  }) {
    return Column(
      children: [
        for (int r = 0; r < values.length; r += 2) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (int col = 0; col < 2; col++) ...[
                if (col > 0) const SizedBox(width: 8),
                if (r + col < values.length)
                  Expanded(
                    child: Builder(builder: (_) {
                      final v = values[r + col];
                      final sel = selected == v;
                      return GestureDetector(
                        onTap: () => onSelect(v),
                        child: AnimatedScale(
                          scale: sel ? 1.0 : 0.99,
                          duration: const Duration(milliseconds: 160),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                            decoration: BoxDecoration(
                              gradient: sel ? c.primaryGradient : null,
                              color: sel ? null : c.bg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: sel ? Colors.transparent : c.cardBorder,
                              ),
                              boxShadow: sel
                                  ? [BoxShadow(color: c.primary.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 3))]
                                  : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (sel) ...[
                                  const Icon(Icons.check_circle_rounded, size: 14, color: Colors.white),
                                  const SizedBox(width: 5),
                                ],
                                Flexible(
                                  child: Text(
                                    labelOf(v),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontFamilyFallback: const ['Shabnam'],
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: sel ? Colors.white : c.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  )
                else
                  const Expanded(child: SizedBox.shrink()),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _gatewayCard({
    required String id,
    required KaraColors c,
    required String title,
    required String subtitle,
    required Color accent,
    required IconData icon,
    required bool enabled,
    required ValueChanged<bool> onToggle,
    required List<Widget> children,
  }) {
    final expanded = _expandedGw == id;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (expanded || enabled) ? accent.withValues(alpha: expanded ? 0.55 : 0.35) : c.cardBorder,
          width: expanded ? 1.4 : 1,
        ),
        boxShadow: (expanded || enabled)
            ? [BoxShadow(color: accent.withValues(alpha: expanded ? 0.14 : 0.08), blurRadius: expanded ? 16 : 12, offset: const Offset(0, 4))]
            : c.shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _expandedGw = expanded ? '' : id),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: (enabled ? accent : c.textSecondary).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: enabled ? accent : c.textSecondary, size: 21),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (enabled ? c.success : c.textSecondary).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    enabled ? 'فعال' : 'خاموش',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontFamilyFallback: const ['Shabnam'],
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: enabled ? c.success : c.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Switch(value: enabled, activeColor: accent, onChanged: onToggle),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: Icon(Icons.keyboard_arrow_down_rounded, color: expanded ? accent : c.textSecondary, size: 20),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var idx = 0; idx < children.length; idx++)
                          children[idx]
                              .animate()
                              .fadeIn(delay: (idx.clamp(0, 14) * 40).ms, duration: 240.ms, curve: Curves.easeOut)
                              .slideY(begin: 0.08, end: 0, delay: (idx.clamp(0, 14) * 40).ms, duration: 260.ms, curve: Curves.easeOutCubic),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _AiRouterPanel extends StatefulWidget {
  const _AiRouterPanel();

  @override
  State<_AiRouterPanel> createState() => _AiRouterPanelState();
}

class _AiRouterPanelState extends State<_AiRouterPanel> {
  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  bool _enabled = false;
  bool _autoModel = true;
  bool _keySet = false;
  String _preset = 'support';
  String _keyMask = '';
  String? _testResult;
  final _keyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await context.read<AppProvider>().api.get('/api/admin/ai/config');
      if (!mounted) return;
      setState(() {
        _enabled = d['enabled'] == true;
        _autoModel = d['auto_model'] != false;
        _preset = '${d['preset'] ?? 'support'}';
        _keySet = d['api_key_set'] == true;
        _keyMask = '${d['api_key_masked'] ?? ''}';
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/ai/config', {
        'enabled': _enabled,
        'auto_model': _autoModel,
        'preset': _preset,
        if (_keyCtrl.text.trim().isNotEmpty) 'api_key': _keyCtrl.text.trim(),
      });
      if (!mounted) return;
      _keyCtrl.clear();
      setState(() => _keySet = res['api_key_set'] == true);
      karaToast(context, 'تنظیمات OpenRouter ذخیره شد.');
    } catch (_) {
      if (mounted) karaToast(context, 'ذخیره ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _test() async {
    setState(() { _testing = true; _testResult = null; });
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/ai/test', const {});
      if (!mounted) return;
      if (res['ok'] == true) {
        setState(() {
          _testResult = 'موفق • مدل انتخابی: ${res['model_used']} (${faFormatInt(num.tryParse('${res['latency_ms'] ?? 0}') ?? 0)} میلی‌ثانیه)\nپاسخ: ${res['reply']}';
        });
      } else {
        setState(() => _testResult = 'خطا: ${res['error']}');
      }
    } catch (e) {
      if (mounted) setState(() => _testResult = 'خطا در تست: $e');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: Padding(padding: const EdgeInsets.all(24), child: CircularProgressIndicator(color: c.primary)));
    const presets = [
      (id: 'support', label: 'پشتیبان فروش و راهنما'),
      (id: 'formal', label: 'پاسخگوی سریع و رسمی'),
      (id: 'vpn', label: 'متخصص فنی قندشکن'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KaraCard(
          padding: const EdgeInsets.all(14),
          borderColor: (_keySet ? c.success : c.warning).withValues(alpha: 0.35),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(color: const Color(0xFF8B5CF6).withValues(alpha: 0.30), blurRadius: 10, offset: const Offset(0, 3)),
                  ],
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('اتصال هوشمند OpenRouter', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                    const SizedBox(height: 2),
                    Text(
                      _keySet ? 'کلید API متصل و آماده پاسخ‌گویی است' : 'برای فعال‌سازی، کلید API را وارد کنید',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              KaraChip(label: _keySet ? 'متصل' : 'نیاز به کلید', color: _keySet ? c.success : c.warning, filled: true),
            ],
          ),
        ),
        const SizedBox(height: 10),
        KaraCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: (_enabled ? c.success : c.textSecondary).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.power_settings_new_rounded, size: 19, color: _enabled ? c.success : c.textSecondary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('دستیار هوشمند فعال باشد', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                  ),
                  Switch(value: _enabled, activeColor: c.success, onChanged: (v) => setState(() => _enabled = v)),
                ],
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: c.cardBorder),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: (_autoModel ? c.primary : c.textSecondary).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.shuffle_rounded, size: 19, color: _autoModel ? c.primary : c.textSecondary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('انتخاب رندوم ارزان‌ترین مدل', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                        Text('در صورت خطا یا تاخیر، خودکار مدل بعدی را می‌زند', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, color: c.textSecondary)),
                      ],
                    ),
                  ),
                  Switch(value: _autoModel, activeColor: c.primary, onChanged: (v) => setState(() => _autoModel = v)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        KaraCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('شخصیت پاسخ‌گویی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
              const SizedBox(height: 10),
              ...presets.map((p) {
                final sel = _preset == p.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _preset = p.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      decoration: BoxDecoration(
                        gradient: sel ? c.primaryGradient : null,
                        color: sel ? null : c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: sel ? Colors.transparent : c.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            sel ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                            size: 18,
                            color: sel ? Colors.white : c.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              p.label,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontFamilyFallback: const ['Shabnam'],
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: sel ? Colors.white : c.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: _keyCtrl,
                  obscureText: true,
                  textAlign: TextAlign.left,
                  decoration: InputDecoration(
                    labelText: 'کلید OpenRouter API',
                    hintText: _keySet ? 'کلید ذخیره شده ($_keyMask)' : 'sk-or-v1-...',
                    prefixIcon: const Icon(Icons.key_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_rounded, size: 18),
                label: Text(_saving ? 'در حال ذخیره...' : 'ذخیره تنظیمات دستیار', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.success,
                  backgroundColor: c.success.withValues(alpha: 0.06),
                  side: BorderSide(color: c.success.withValues(alpha: 0.40)),
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                onPressed: _testing ? null : _test,
                icon: const Icon(Icons.bolt_rounded, size: 18),
                label: Text(_testing ? 'در حال تست اتصال...' : 'تست زنده اتصال OpenRouter', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
              if (_testResult != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Text(_testResult!, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, height: 1.6, color: c.textPrimary)),
                ),
              ],
            ],
          ),
        ),
      ],
    ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0);
  }
}


// =============================================================================
// بنرهای صفحه اصلی — مستقل و کاملاً جدا از بنرهای کارا پی
// =============================================================================

Color _hbParseHex(String? raw, Color fallback) {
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

DateTime? _hbParseExp(dynamic raw) {
  final s = '${raw ?? ''}'.trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s)?.toUtc();
}

int _hbParseFaInt(String raw) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final sb = StringBuffer();
  for (final ch in raw.runes) {
    final s = String.fromCharCode(ch);
    final fi = fa.indexOf(s);
    final ai = ar.indexOf(s);
    if (fi >= 0) {
      sb.write(fi);
    } else if (ai >= 0) {
      sb.write(ai);
    } else if (ch >= 48 && ch <= 57) {
      sb.write(s);
    }
  }
  return int.tryParse(sb.toString()) ?? 0;
}

String _hbPad2(int n) => n.toString().padLeft(2, '0');

String _hbJalaliDateTime(DateTime dtUtc) {
  final local = dtUtc.toLocal();
  final gy = local.year;
  final gm = local.month;
  final gd = local.day;
  const gdm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
  final gy2 = (gm > 2) ? (gy + 1) : gy;
  int days = 355666 +
      (365 * gy) +
      ((gy2 + 3) ~/ 4) -
      ((gy2 + 99) ~/ 100) +
      ((gy2 + 399) ~/ 400) +
      gd +
      gdm[gm - 1];
  int jy = -1595 + (33 * (days ~/ 12053));
  days %= 12053;
  jy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    jy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  final int jm;
  final int jd;
  if (days < 186) {
    jm = 1 + (days ~/ 31);
    jd = 1 + (days % 31);
  } else {
    jm = 7 + ((days - 186) ~/ 30);
    jd = 1 + ((days - 186) % 30);
  }
  return faDigits('$jy/${_hbPad2(jm)}/${_hbPad2(jd)} • ${_hbPad2(local.hour)}:${_hbPad2(local.minute)}');
}

String _hbFormatRemaining(Duration d) {
  if (d.inSeconds <= 0) return 'منقضی شد';
  final days = d.inDays;
  final hours = d.inHours % 24;
  final mins = d.inMinutes % 60;
  final secs = d.inSeconds % 60;
  if (days > 0) {
    return faDigits('$days روز و ${_hbPad2(hours)}:${_hbPad2(mins)}:${_hbPad2(secs)}');
  }
  return faDigits('${_hbPad2(hours)}:${_hbPad2(mins)}:${_hbPad2(secs)}');
}

IconData _hbIcon(String? key) {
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

const _hbPresets = <({String name, String c1, String c2})>[
  (name: 'بنفش کارا', c1: '#4C1D95', c2: '#7C3AED'),
  (name: 'نارنجی انرژی', c1: '#B45309', c2: '#FF6B00'),
  (name: 'زمردی مدرن', c1: '#0F766E', c2: '#14B8A6'),
  (name: 'اقیانوسی', c1: '#1E3A8A', c2: '#0EA5E9'),
  (name: 'صورتی لوکس', c1: '#831843', c2: '#EC4899'),
  (name: 'مشکی طلایی', c1: '#0F172A', c2: '#D97706'),
  (name: 'یاقوتی آتشین', c1: '#7F1D1D', c2: '#EF4444'),
  (name: 'نیلی سایبری', c1: '#312E81', c2: '#6366F1'),
  (name: 'سبز لیمویی', c1: '#14532D', c2: '#22C55E'),
  (name: 'فیروزه‌ای شیک', c1: '#164E63', c2: '#06B6D4'),
  (name: 'غروب آفتاب', c1: '#9A3412', c2: '#F43F5E'),
  (name: 'گرافیت نقره', c1: '#111827', c2: '#475569'),
  (name: 'کهربایی سلطنتی', c1: '#78350F', c2: '#F59E0B'),
  (name: 'ارغوانی نئون', c1: '#581C87', c2: '#D946EF'),
  // 14 new luxury gradients
  (name: 'سایبرپانک نئون', c1: '#3B0764', c2: '#06B6D4'),
  (name: 'رزگلد پرمیوم', c1: '#4C0519', c2: '#FB7185'),
  (name: 'سفایر سلطنتی', c1: '#0C4A6E', c2: '#3B82F6'),
  (name: 'شب قطبی', c1: '#020617', c2: '#4F46E5'),
  (name: 'شفق زمردی', c1: '#064E3B', c2: '#2DD4BF'),
  (name: 'گدازه آتشفشان', c1: '#450A0A', c2: '#F97316'),
  (name: 'بنفش مخملی', c1: '#2E1065', c2: '#A855F7'),
  (name: 'طلایی شامپاینی', c1: '#451A03', c2: '#FBBF24'),
  (name: 'آبی الکتریک', c1: '#172554', c2: '#38BDF8'),
  (name: 'نعنایی مدرن', c1: '#065F46', c2: '#34D399'),
  (name: 'کالباسی لوکس', c1: '#881337', c2: '#F472B6'),
  (name: 'ذغالی فیروزه‌ای', c1: '#0F172A', c2: '#0891B2'),
  (name: 'مریخی آتشین', c1: '#7C2D12', c2: '#DC2626'),
  (name: 'کیهان بنفش-صورتی', c1: '#1E1B4B', c2: '#DB2777'),
];

const _hbStyles = kKaraBannerStyles;

const _hbIconChoices = <({String key, String label, IconData icon})>[
  (key: 'rocket', label: 'موشک', icon: Icons.rocket_launch_rounded),
  (key: 'play', label: 'مدیا', icon: Icons.play_circle_fill_rounded),
  (key: 'store', label: 'آگهی', icon: Icons.storefront_rounded),
  (key: 'villa', label: 'اقامتگاه', icon: Icons.villa_rounded),
  (key: 'pay', label: 'کارا پی', icon: Icons.shopping_bag_rounded),
  (key: 'rates', label: 'نرخ ارز', icon: Icons.currency_exchange_rounded),
  (key: 'sparkles', label: 'ویژه', icon: Icons.auto_awesome_rounded),
  (key: 'percent', label: 'تخفیف', icon: Icons.local_offer_rounded),
  (key: 'gift', label: 'هدیه', icon: Icons.card_giftcard_rounded),
  (key: 'shield', label: 'امنیت', icon: Icons.shield_rounded),
  (key: 'crown', label: 'VIP', icon: Icons.workspace_premium_rounded),
  (key: 'fire', label: 'داغ', icon: Icons.local_fire_department_rounded),
  (key: 'star', label: 'ستاره', icon: Icons.star_rounded),
  (key: 'bolt', label: 'سرعت', icon: Icons.bolt_rounded),
  (key: 'diamond', label: 'الماس', icon: Icons.diamond_rounded),
  (key: 'support', label: 'پشتیبانی', icon: Icons.support_agent_rounded),
  (key: 'bell', label: 'اعلان', icon: Icons.notifications_active_rounded),
  (key: 'wallet', label: 'کیف پول', icon: Icons.account_balance_wallet_rounded),
  (key: 'megaphone', label: 'خبر', icon: Icons.campaign_rounded),
  (key: 'check', label: 'تأیید', icon: Icons.verified_rounded),
  (key: 'trending', label: 'رشد', icon: Icons.trending_up_rounded),
  (key: 'truck', label: 'ارسال', icon: Icons.local_shipping_rounded),
  (key: 'tag', label: 'فروش', icon: Icons.sell_rounded),
  (key: 'trophy', label: 'جایزه', icon: Icons.emoji_events_rounded),
];

const _hbTargets = <({String key, String label, String type, String target, IconData icon})>[
  (key: 'none', label: 'بدون مقصد (فقط نمایشی)', type: 'none', target: '', icon: Icons.visibility_rounded),
  (key: 'vpn', label: 'قندشکن', type: 'tab', target: '1', icon: Icons.shield_rounded),
  (key: 'wallet', label: 'کیف پول', type: 'tab', target: '2', icon: Icons.account_balance_wallet_rounded),
  (key: 'ads', label: 'آگهی‌ها', type: 'tab', target: '3', icon: Icons.storefront_rounded),
  (key: 'profile', label: 'پروفایل کاربری', type: 'tab', target: '4', icon: Icons.person_rounded),
  (key: 'shop', label: 'فروشگاه کارا پی', type: 'route', target: '/shop', icon: Icons.shopping_bag_rounded),
  (key: 'stays', label: 'رزرو اقامتگاه', type: 'route', target: '/stays', icon: Icons.villa_rounded),
  (key: 'media', label: 'مولتی‌مدیا و فیلم', type: 'route', target: '/media', icon: Icons.play_circle_fill_rounded),
  (key: 'rates', label: 'صرافی و نرخ ارز', type: 'route', target: '/rates', icon: Icons.currency_exchange_rounded),
  (key: 'support', label: 'پشتیبانی و تیکت‌ها', type: 'route', target: '/tickets', icon: Icons.support_agent_rounded),
  (key: 'notifications', label: 'اعلان‌ها و پیام‌ها', type: 'route', target: '/notifications', icon: Icons.notifications_active_rounded),
];

class _HomeBannersAdminTab extends StatefulWidget {
  const _HomeBannersAdminTab();

  @override
  State<_HomeBannersAdminTab> createState() => _HomeBannersAdminTabState();
}

class _HomeBannersAdminTabState extends State<_HomeBannersAdminTab> {
  bool _loading = true;
  bool _enabled = true;
  bool _toggling = false;
  List<Map<String, dynamic>> _items = [];
  Timer? _tickTimer;
  bool _sweeping = false;
  int _subTab = 0; // 0: Active Banners, 1: User Ad Orders, 2: Ad Plans

  @override
  void initState() {
    super.initState();
    _load();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now().toUtc();
      bool hasTimed = false;
      bool justExpired = false;
      for (final b in _items) {
        final exp = _hbParseExp(b['expires_at']);
        if (exp != null) {
          hasTimed = true;
          final wasActive = b['active'] != false && b['expired'] != true;
          if (wasActive && !now.isBefore(exp)) {
            justExpired = true;
          }
        }
      }
      if (justExpired && !_sweeping) {
        _sweeping = true;
        _load().whenComplete(() => _sweeping = false);
      } else if (hasTimed) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/home/banners');
      if (!mounted) return;
      final raw = (res['items'] as List?) ?? const [];
      setState(() {
        _enabled = res['enabled'] != false;
        _items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      });
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در دریافت بنرها: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleSection(bool v) async {
    setState(() {
      _enabled = v;
      _toggling = true;
    });
    try {
      await context.read<AppProvider>().api.post('/api/admin/home/banners/settings', {'enabled': v});
      if (!mounted) return;
      karaToast(context, v ? 'نمایش بنرهای صفحه اصلی فعال شد.' : 'بخش بنرهای صفحه اصلی خاموش شد.');
    } catch (e) {
      if (mounted) {
        setState(() => _enabled = !v);
        karaToast(context, 'خطا: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  Future<void> _toggleItem(Map<String, dynamic> item, bool active) async {
    final exp = _hbParseExp(item['expires_at']);
    final isExpired = item['expired'] == true || (exp != null && !DateTime.now().toUtc().isBefore(exp));
    if (active && isExpired) {
      karaToast(context, 'زمان نمایش این بنر پایان یافته است؛ تایمر را تمدید یا نامحدود کنید.', error: true);
      await _openEditor(item, true);
      return;
    }
    final copy = Map<String, dynamic>.from(item);
    copy['active'] = active;
    try {
      await context.read<AppProvider>().api.post('/api/admin/home/banners', copy);
      await _load();
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در تغییر وضعیت: $e', error: true);
    }
  }

  Future<void> _moveItem(int idx, int delta) async {
    final newIdx = idx + delta;
    if (newIdx < 0 || newIdx >= _items.length) return;
    final list = List<Map<String, dynamic>>.from(_items);
    final moved = list.removeAt(idx);
    list.insert(newIdx, moved);
    setState(() => _items = list);
    try {
      final api = context.read<AppProvider>().api;
      for (int i = 0; i < list.length; i++) {
        final copy = Map<String, dynamic>.from(list[i]);
        copy['sort_order'] = i;
        await api.post('/api/admin/home/banners', copy);
      }
      await _load();
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در مرتب‌سازی: $e', error: true);
    }
  }

  Future<void> _deleteItem(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141B2D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('حذف بنر صفحه اصلی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
        content: Text('آیا از حذف بنر «${item['title']}» مطمئن هستید؟', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 12.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white60))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.post('/api/admin/home/banners/${item['id']}/delete', {});
      if (mounted) karaToast(context, 'بنر حذف شد.');
      await _load();
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در حذف: $e', error: true);
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? item, bool openTimerInitially = false]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _HomeBannerEditorSheet(
        initial: item,
        nextSort: _items.length,
        openTimerInitially: openTimerInitially,
      ),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final nowUtc = DateTime.now().toUtc();
    bool isExp(Map<String, dynamic> e) {
      final exp = _hbParseExp(e['expires_at']);
      return e['expired'] == true || (exp != null && !nowUtc.isBefore(exp));
    }
    final activeCount = _items.where((e) => e['active'] != false && !isExp(e)).length;
    final timedCount = _items.where((e) => _hbParseExp(e['expires_at']) != null && !isExp(e)).length;
    final offCount = _items.length - activeCount;

    final tabSwitcher = Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.isDark ? const Color(0xFF131C31) : const Color(0xFFE2E8F0).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final t in [
            (i: 0, l: 'بنرهای فعال', ic: Icons.view_carousel_rounded),
            (i: 1, l: 'درخواست کاربران', ic: Icons.inbox_rounded),
            (i: 2, l: 'پلن تبلیغات', ic: Icons.workspace_premium_rounded),
          ])
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _subTab = t.i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 8.5),
                  decoration: BoxDecoration(
                    gradient: _subTab == t.i ? const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFF43F5E)]) : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(t.ic, size: 14, color: _subTab == t.i ? Colors.white : (c.isDark ? Colors.white70 : const Color(0xFF475569))),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          t.l,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 10.6,
                            fontWeight: FontWeight.w800,
                            color: _subTab == t.i ? Colors.white : (c.isDark ? Colors.white70 : const Color(0xFF334155)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (_subTab == 1) {
      return Column(
        children: [
          tabSwitcher,
          Expanded(child: KaraBannerAdOrdersPanel(onChanged: _load)),
        ],
      );
    }
    if (_subTab == 2) {
      return Column(
        children: [
          tabSwitcher,
          const Expanded(child: KaraBannerAdPlansPanel()),
        ],
      );
    }

    return Column(
      children: [
        tabSwitcher,
        Expanded(
          child: RefreshIndicator(
      onRefresh: _load,
      color: const Color(0xFFF43F5E),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        children: [
          // Hero Master Switch Card
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _enabled
                    ? const [Color(0xFF881337), Color(0xFFE11D48)]
                    : const [Color(0xFF1E293B), Color(0xFF0F172A)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: _enabled ? const Color(0xFFFB7185).withValues(alpha: 0.45) : Colors.white.withValues(alpha: 0.08),
              ),
              boxShadow: _enabled
                  ? [BoxShadow(color: const Color(0xFFE11D48).withValues(alpha: 0.35), blurRadius: 22, offset: const Offset(0, 8))]
                  : const [],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.view_carousel_rounded, color: Colors.white, size: 25),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'بنرهای صفحه اصلی',
                            style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _enabled ? 'فعال و در حال نمایش برای کاربران' : 'خاموش — از صفحه اصلی پنهان است',
                            style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.85), fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    _toggling
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Switch(
                            value: _enabled,
                            activeColor: Colors.white,
                            activeTrackColor: const Color(0xFF10B981),
                            inactiveThumbColor: Colors.white70,
                            inactiveTrackColor: Colors.black38,
                            onChanged: _toggleSection,
                          ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _hbKpi('کل بنرها', faFormatInt(_items.length), Colors.white),
                    const SizedBox(width: 6),
                    _hbKpi('فعال', faFormatInt(activeCount), const Color(0xFF86EFAC)),
                    const SizedBox(width: 6),
                    _hbKpi('زمان‌دار', faFormatInt(timedCount), const Color(0xFFC4B5FD)),
                    const SizedBox(width: 6),
                    _hbKpi('خاموش/منقضی', faFormatInt(offCount), const Color(0xFFFCA5A5)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Add Banner Button
          GestureDetector(
            onTap: () => _openEditor(),
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFF43F5E)]),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: const Color(0xFFF43F5E).withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 5))],
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_circle_rounded, color: Colors.white, size: 20),
                  SizedBox(width: 8),
                  Text('افزودن بنر جدید صفحه اصلی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          const SizedBox(height: 16),

          if (_loading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator(color: Color(0xFFF43F5E))),
            )
          else if (_items.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.cardBorder),
              ),
              child: Column(
                children: [
                  Icon(Icons.view_carousel_outlined, color: c.textSecondary, size: 42),
                  const SizedBox(height: 10),
                  Text('هنوز بنر اختصاصی ثبت نشده', style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(
                    'تا زمانی که بنر جدید اضافه نکنید، بنرهای پیش‌فرض نمایش داده می‌شوند.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontSize: 11.5),
                  ),
                ],
              ),
            )
          else
            ...List.generate(_items.length, (i) {
              final b = _items[i];
              return _HomeBannerAdminCard(
                key: ValueKey('hb_${b['id']}_$i'),
                banner: b,
                index: i,
                total: _items.length,
                onToggle: (v) => _toggleItem(b, v),
                onMoveUp: i > 0 ? () => _moveItem(i, -1) : null,
                onMoveDown: i < _items.length - 1 ? () => _moveItem(i, 1) : null,
                onEdit: () => _openEditor(b),
                onDelete: () => _deleteItem(b),
              );
            }),
        ],
      ),
    ),
        ),
      ],
    );
  }

  Widget _hbKpi(String label, String value, Color valueColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontFamily: 'Poppins', color: valueColor, fontSize: 16, fontWeight: FontWeight.w900)),
            Text(label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

class _HomeBannerEditorSheet extends StatefulWidget {
  final Map<String, dynamic>? initial;
  final int nextSort;
  final bool openTimerInitially;

  const _HomeBannerEditorSheet({
    this.initial,
    required this.nextSort,
    this.openTimerInitially = false,
  });

  @override
  State<_HomeBannerEditorSheet> createState() => _HomeBannerEditorSheetState();
}

class _HomeBannerEditorSheetState extends State<_HomeBannerEditorSheet> with SingleTickerProviderStateMixin {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _subCtrl;
  late final TextEditingController _badgeCtrl;
  late final TextEditingController _ctaCtrl;
  late final TextEditingController _durationCtrl;
  late final AnimationController _animCtrl;

  late String _c1;
  late String _c2;
  late String _style;
  late String _iconKey;
  late String _targetKey;
  late bool _showCta;
  late bool _active;
  late String _mediaUrl;
  late String _mediaType;
  late String _mediaFit;
  late String _mediaAnim;
  late double _mediaOpacity;
  late String _durationMode; // 'none' | 'hours' | 'days'
  late DateTime? _existingExpiresAt;
  bool _resetTimer = false;
  bool _uploadingMedia = false;
  bool _openMedia = false;
  bool _saving = false;

  // Accordion section states
  bool _openText = true;
  bool _openTheme = false;
  bool _openIcon = false;
  bool _openDest = false;
  bool _openTimer = false;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat(reverse: true);
    final b = widget.initial;
    _titleCtrl = TextEditingController(text: '${b?['title'] ?? ''}');
    _subCtrl = TextEditingController(text: '${b?['subtitle'] ?? ''}');
    _badgeCtrl = TextEditingController(text: '${b?['badge'] ?? ''}');
    final rawCta = b == null ? 'مشاهده' : '${b['cta'] ?? ''}';
    _ctaCtrl = TextEditingController(text: rawCta.isEmpty ? 'مشاهده' : rawCta);
    _showCta = b == null ? true : rawCta.trim().isNotEmpty;
    _c1 = '${b?['color'] ?? '#4C1D95'}';
    _c2 = '${b?['color2'] ?? '#7C3AED'}';
    _style = '${b?['style'] ?? 'aurora'}';
    _iconKey = '${b?['icon'] ?? 'rocket'}';
    final aType = '${b?['action_type'] ?? 'none'}';
    final aTarget = '${b?['action_target'] ?? ''}';
    final matched = _hbTargets.where((t) => t.type == aType && t.target == aTarget);
    _targetKey = matched.isNotEmpty ? matched.first.key : 'none';
    _active = b?['active'] != false;
    _mediaUrl = '${b?['media_url'] ?? ''}'.trim();
    _mediaType = '${b?['media_type'] ?? 'none'}'.trim();
    _mediaFit = '${b?['media_fit'] ?? 'smart_cover'}'.trim();
    _mediaAnim = '${b?['media_anim'] ?? 'ken_burns'}'.trim();
    _mediaOpacity = (num.tryParse('${b?['media_opacity'] ?? 0.78}') ?? 0.78).toDouble().clamp(0.15, 1.0);
    final rawMode = '${b?['duration_mode'] ?? 'none'}'.trim().toLowerCase();
    _durationMode = (rawMode == 'hours' || rawMode == 'days') ? rawMode : 'none';
    final rawVal = int.tryParse('${b?['duration_value'] ?? 0}') ?? 0;
    _durationCtrl = TextEditingController(text: rawVal > 0 ? '$rawVal' : (_durationMode == 'hours' ? '24' : '7'));
    _existingExpiresAt = _hbParseExp(b?['expires_at']);
    final isExpired = b?['expired'] == true ||
        (_existingExpiresAt != null && !DateTime.now().toUtc().isBefore(_existingExpiresAt!));
    if (isExpired && _durationMode != 'none') {
      _resetTimer = true;
    }
    if (widget.openTimerInitially) {
      _openText = false;
      _openTimer = true;
    }
  }

  String _resolveBannerUrl(String raw) {
    final u = raw.trim();
    if (u.isEmpty) return '';
    return context.read<AppProvider>().resolveMediaUrl(u);
  }

  Future<void> _pickBannerImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 88);
    if (x == null || !mounted) return;
    setState(() => _uploadingMedia = true);
    try {
      final bytes = await x.readAsBytes();
      final res = await context.read<AppProvider>().api.uploadBytes(
        '/api/admin/virtual/upload-file',
        'file',
        bytes,
        filename: x.name.isNotEmpty ? x.name : 'banner.jpg',
      );
      final url = '${res['url'] ?? ''}'.trim();
      if (url.isNotEmpty && mounted) {
        setState(() {
          _mediaUrl = url;
          _mediaType = 'image';
          // Always auto-fit cleanly with zero cropping (full image/text visible inside banner)
          _mediaFit = 'smart_cover';
          if (_mediaAnim == 'none') _mediaAnim = 'ken_burns';
        });
        karaToast(context, 'عکس بنر آپلود و روی کل کادر به‌صورت هوشمند تنظیم شد ✓');
      }
    } catch (_) {
      if (mounted) karaToast(context, 'آپلود عکس بنر ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _uploadingMedia = false);
    }
  }

  Future<void> _pickBannerVideo() async {
    final picked = await pickAnyFile();
    if (picked == null || !mounted) return;
    final lower = picked.name.toLowerCase();
    final isVid = lower.endsWith('.mp4') || lower.endsWith('.mov') || lower.endsWith('.webm') || lower.endsWith('.m4v');
    if (!isVid) {
      karaToast(context, 'لطفاً فایل ویدیو (MP4 / MOV / WebM) انتخاب کنید.', error: true);
      return;
    }
    setState(() => _uploadingMedia = true);
    try {
      final res = await context.read<AppProvider>().api.uploadBytes(
        '/api/admin/virtual/upload-file',
        'file',
        picked.bytes,
        filename: picked.name,
      );
      final url = '${res['url'] ?? ''}'.trim();
      if (url.isNotEmpty && mounted) {
        setState(() {
          _mediaUrl = url;
          _mediaType = 'video';
          _mediaFit = 'smart_cover';
        });
        karaToast(context, 'ویدیو بنر آپلود و روی پیش‌نمایش اعمال شد ✓');
      }
    } catch (_) {
      if (mounted) karaToast(context, 'آپلود ویدیو بنر ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _uploadingMedia = false);
    }
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _titleCtrl.dispose();
    _subCtrl.dispose();
    _badgeCtrl.dispose();
    _ctaCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      karaToast(context, 'عنوان بنر الزامی است.', error: true);
      setState(() => _openText = true);
      return;
    }
    final durVal = _durationMode == 'none' ? 0 : _hbParseFaInt(_durationCtrl.text.trim());
    if (_durationMode != 'none' && durVal <= 0) {
      karaToast(context, 'لطفاً مدت نمایش بنر (ساعت یا روز) را وارد کنید.', error: true);
      setState(() => _openTimer = true);
      return;
    }
    final tgt = _hbTargets.firstWhere((t) => t.key == _targetKey, orElse: () => _hbTargets.first);
    final wasExpired = widget.initial?['expired'] == true ||
        (_existingExpiresAt != null && !DateTime.now().toUtc().isBefore(_existingExpiresAt!));
    final shouldReset = _resetTimer || (wasExpired && _durationMode != 'none' && _active);
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/home/banners', {
        if (widget.initial?['id'] != null) 'id': widget.initial!['id'],
        'title': title,
        'subtitle': _subCtrl.text.trim(),
        'badge': _badgeCtrl.text.trim(),
        'cta': _showCta ? (_ctaCtrl.text.trim().isEmpty ? 'مشاهده' : _ctaCtrl.text.trim()) : '',
        'color': _c1,
        'color2': _c2,
        'style': _style,
        'icon': _iconKey,
        'action_type': tgt.type,
        'action_target': tgt.target,
        'media_url': _mediaUrl,
        'media_type': _mediaType,
        'media_fit': _mediaFit,
        'media_anim': _mediaAnim,
        'media_opacity': _mediaOpacity,
        'duration_mode': _durationMode,
        'duration_value': durVal,
        'reset_timer': shouldReset,
        'active': shouldReset && _durationMode != 'none' ? true : _active,
        'sort_order': widget.initial?['sort_order'] ?? widget.nextSort,
      });
      if (!mounted) return;
      karaToast(context, widget.initial == null ? 'بنر صفحه اصلی اضافه شد.' : 'تغییرات بنر ذخیره شد.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در ذخیره: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickStyle() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.68),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99))),
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: Color(0xFFF43F5E), size: 20),
                  SizedBox(width: 8),
                  Text('انتخاب طرح و افکت انیمیشنی (۱۲ طرح)', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Flexible(
              child: ListView.separated(
                padding: const EdgeInsets.all(14),
                shrinkWrap: true,
                itemCount: _hbStyles.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final st = _hbStyles[i];
                  final sel = _style == st.key;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() => _style = st.key);
                      Navigator.pop(ctx);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFFF43F5E).withValues(alpha: 0.16) : const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sel ? const Color(0xFFF43F5E) : Colors.white10, width: sel ? 1.4 : 1),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: sel ? const Color(0xFFF43F5E) : Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(st.icon, size: 19, color: Colors.white),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(st.label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.8, fontWeight: FontWeight.w800)),
                                Text(st.desc, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.6), fontSize: 10.5)),
                              ],
                            ),
                          ),
                          if (sel) const Icon(Icons.check_circle_rounded, color: Color(0xFFFB7185), size: 20),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickGradient() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.72),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99))),
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                children: [
                  Icon(Icons.palette_rounded, color: Color(0xFFF43F5E), size: 20),
                  SizedBox(width: 8),
                  Text('انتخاب تم رنگی گرادیانت (۲۸ رنگ)', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Flexible(
              child: GridView.builder(
                padding: const EdgeInsets.all(14),
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 2.35,
                ),
                itemCount: _hbPresets.length,
                itemBuilder: (_, i) {
                  final p = _hbPresets[i];
                  final sel = _c1.toUpperCase() == p.c1 && _c2.toUpperCase() == p.c2;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() {
                        _c1 = p.c1;
                        _c2 = p.c2;
                      });
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [_hbParseHex(p.c1, Colors.purple), _hbParseHex(p.c2, Colors.blue)],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sel ? Colors.white : Colors.white.withValues(alpha: 0.18), width: sel ? 2.2 : 1),
                        boxShadow: sel ? [BoxShadow(color: _hbParseHex(p.c2, Colors.blue).withValues(alpha: 0.45), blurRadius: 12)] : const [],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.2, fontWeight: FontWeight.w900),
                            ),
                          ),
                          if (sel) const Icon(Icons.check_circle_rounded, color: Colors.white, size: 17),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDestination() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.68),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99))),
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                children: [
                  Icon(Icons.alt_route_rounded, color: Color(0xFF10B981), size: 20),
                  SizedBox(width: 8),
                  Text('انتخاب مقصد کلیک روی بنر', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Flexible(
              child: ListView.separated(
                padding: const EdgeInsets.all(14),
                shrinkWrap: true,
                itemCount: _hbTargets.length,
                separatorBuilder: (_, __) => const SizedBox(height: 7),
                itemBuilder: (_, i) {
                  final t = _hbTargets[i];
                  final sel = _targetKey == t.key;
                  final isNone = t.key == 'none';
                  final accent = isNone ? const Color(0xFF94A3B8) : const Color(0xFF10B981);
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() => _targetKey = t.key);
                      Navigator.pop(ctx);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      decoration: BoxDecoration(
                        color: sel ? accent.withValues(alpha: 0.16) : const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sel ? accent : Colors.white10, width: sel ? 1.4 : 1),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: sel ? accent : Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(t.icon, size: 17, color: Colors.white),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(t.label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
                          ),
                          if (sel) Icon(Icons.check_circle_rounded, color: accent, size: 20),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pickerTrigger({
    required String label,
    required String value,
    required Widget leading,
    required Color accent,
    required VoidCallback onTap,
  }) {
    final kc = KaraColors.of(context);
    final isDark = kc.isDark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 6),
          child: Text(label, style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white70 : const Color(0xFF475569), fontSize: 11, fontWeight: FontWeight.w700)),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.14) : const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white : const Color(0xFF0F172A), fontSize: 12.2, fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(Icons.keyboard_arrow_down_rounded, color: accent, size: 22),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _accordion({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required bool isOpen,
    required VoidCallback onTap,
    required Widget child,
  }) {
    final kc = KaraColors.of(context);
    final isDark = kc.isDark;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131C31) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isOpen
              ? accent.withValues(alpha: 0.5)
              : (isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0)),
          width: isOpen ? 1.2 : 1,
        ),
        boxShadow: isDark
            ? null
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.035), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: accent, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white : const Color(0xFF0F172A), fontSize: 12.8, fontWeight: FontWeight.w800)),
                        Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white.withValues(alpha: 0.55) : const Color(0xFF64748B), fontSize: 10)),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(Icons.keyboard_arrow_down_rounded, color: isOpen ? accent : (isDark ? Colors.white54 : const Color(0xFF64748B))),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 240),
            crossFadeState: isOpen ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: child,
            ),
            secondChild: const SizedBox(width: double.infinity, height: 0),
          ),
        ],
      ),
    );
  }

  Widget _styledInput(TextEditingController ctrl, String label, IconData icon) {
    final kc = KaraColors.of(context);
    final isDark = kc.isDark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 5),
          child: Text(label, style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white.withValues(alpha: 0.72) : const Color(0xFF475569), fontSize: 10.5, fontWeight: FontWeight.w700)),
        ),
        TextField(
          controller: ctrl,
          onChanged: (_) => setState(() {}),
          style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white : const Color(0xFF0F172A), fontSize: 12.5, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: isDark ? Colors.white38 : const Color(0xFF64748B), size: 18),
            filled: true,
            fillColor: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: BorderSide(color: isDark ? Colors.white.withValues(alpha: 0.1) : const Color(0xFFE2E8F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: Color(0xFFF43F5E), width: 1.4),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final kc = KaraColors.of(context);
    final isDark = kc.isDark;
    final c1 = _hbParseHex(_c1, const Color(0xFF4C1D95));
    final c2 = _hbParseHex(_c2, const Color(0xFF7C3AED));
    final selTarget = _hbTargets.firstWhere((t) => t.key == _targetKey, orElse: () => _hbTargets.first);
    final selStyle = _hbStyles.firstWhere((st) => st.key == _style, orElse: () => _hbStyles.first);
    final selIcon = _hbIconChoices.firstWhere((ic) => ic.key == _iconKey, orElse: () => _hbIconChoices.first);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle & Title
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
            child: Column(
              children: [
                Container(width: 44, height: 4, decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(99))),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFF43F5E)]),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 17),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.initial == null ? 'استودیو ساخت بنر صفحه اصلی' : 'استودیو ویرایش بنر صفحه اصلی',
                            style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white : const Color(0xFF0F172A), fontSize: 14.5, fontWeight: FontWeight.w900),
                          ),
                          Text('پیش‌نمایش زنده و همگام‌سازی آنی', style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white.withValues(alpha: 0.5) : const Color(0xFF64748B), fontSize: 10)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: isDark ? Colors.white60 : const Color(0xFF475569)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Pinned Live Animated Preview
                AnimatedBuilder(
                  animation: _animCtrl,
                  builder: (context, _) {
                    final t = _animCtrl.value;
                    return Container(
                      height: 126,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [c1, c2],
                          begin: _style == 'diagonal' ? Alignment(-1 + t * 0.6, -1) : Alignment.topRight,
                          end: _style == 'diagonal' ? Alignment(1, 1 - t * 0.4) : Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: _style == 'glass' ? Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.3) : null,
                        boxShadow: [BoxShadow(color: c2.withValues(alpha: 0.38), blurRadius: 18, offset: const Offset(0, 6))],
                      ),
                      child: Stack(
                        children: [
                          if (_mediaUrl.isNotEmpty && _mediaType != 'none')
                            KaraBannerMediaLayer(
                              url: _resolveBannerUrl(_mediaUrl),
                              mediaType: _mediaType,
                              fitMode: _mediaFit,
                              animMode: _mediaAnim,
                              opacity: _mediaOpacity,
                              progress: _animCtrl.value,
                            ),
                          KaraBannerFxLayer(
                            style: _style,
                            progress: _animCtrl.value,
                            c1: c1,
                            c2: c2,
                          ),
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (_badgeCtrl.text.trim().isNotEmpty) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(99)),
                                          child: Text(_badgeCtrl.text.trim(), style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                                        ),
                                        const SizedBox(height: 4),
                                      ],
                                      Text(
                                        _titleCtrl.text.trim().isEmpty ? 'عنوان بنر شما' : _titleCtrl.text.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _subCtrl.text.trim().isEmpty ? 'توضیح کوتاه زیر عنوان بنر' : _subCtrl.text.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.86), fontSize: 11),
                                      ),
                                      if (_showCta) ...[
                                        const SizedBox(height: 7),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                                          child: Text(
                                            _ctaCtrl.text.trim().isEmpty ? 'مشاهده' : _ctaCtrl.text.trim(),
                                            style: TextStyle(fontFamily: 'Shabnam', color: c1, fontSize: 10, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: _style == 'glass' ? 0.24 : 0.16),
                                    borderRadius: BorderRadius.circular(16),
                                    border: _style == 'glass' ? Border.all(color: Colors.white.withValues(alpha: 0.35)) : null,
                                  ),
                                  child: Icon(_hbIcon(_iconKey), color: Colors.white, size: 28),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // Scrollable accordion sections
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).viewInsets.bottom + 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Text & CTA
                  _accordion(
                    title: 'محتوای متنی و دکمه',
                    subtitle: _titleCtrl.text.trim().isEmpty ? 'عنوان، زیرعنوان و برچسب' : _titleCtrl.text.trim(),
                    icon: Icons.text_fields_rounded,
                    accent: const Color(0xFF38BDF8),
                    isOpen: _openText,
                    onTap: () => setState(() => _openText = !_openText),
                    child: Column(
                      children: [
                        _styledInput(_titleCtrl, 'عنوان بنر *', Icons.title_rounded),
                        const SizedBox(height: 10),
                        _styledInput(_subCtrl, 'زیرعنوان (توضیح کوتاه)', Icons.short_text_rounded),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: _styledInput(_badgeCtrl, 'برچسب (اختیاری)', Icons.local_offer_outlined)),
                            const SizedBox(width: 10),
                            Expanded(child: _styledInput(_ctaCtrl, 'متن دکمه', Icons.smart_button_rounded)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.touch_app_rounded, color: isDark ? Colors.white60 : const Color(0xFF64748B), size: 17),
                              const SizedBox(width: 8),
                              Expanded(child: Text('نمایش دکمه اقدام (CTA)', style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white : const Color(0xFF0F172A), fontSize: 11.5, fontWeight: FontWeight.w700))),
                              Switch(
                                value: _showCta,
                                activeColor: const Color(0xFF38BDF8),
                                onChanged: (v) => setState(() => _showCta = v),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2. Theme & Live Animated Style (Sleek modal bottom-sheet pickers)
                  _accordion(
                    title: 'تم رنگی و طرح انیمیشنی لایو',
                    subtitle: '${selStyle.label} • ۱۲ طرح لایو • ۲۸ گرادیانت',
                    icon: Icons.palette_rounded,
                    accent: const Color(0xFFF43F5E),
                    isOpen: _openTheme,
                    onTap: () => setState(() => _openTheme = !_openTheme),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _pickerTrigger(
                          label: 'طرح و افکت انیمیشنی',
                          value: '${selStyle.label} — ${selStyle.desc}',
                          accent: const Color(0xFFF43F5E),
                          onTap: _pickStyle,
                          leading: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF43F5E).withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(selStyle.icon, size: 15, color: const Color(0xFFFB7185)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _pickerTrigger(
                          label: 'رنگ‌بندی گرادیانت',
                          value: _hbPresets
                              .firstWhere(
                                (p) => p.c1 == _c1.toUpperCase() && p.c2 == _c2.toUpperCase(),
                                orElse: () => _hbPresets.first,
                              )
                              .name,
                          accent: const Color(0xFFF43F5E),
                          onTap: _pickGradient,
                          leading: Container(
                            width: 34,
                            height: 22,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [c1, c2]),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 3. Icon Picker (24 icons)
                  _accordion(
                    title: 'انتخاب آیکون بنر',
                    subtitle: 'انتخاب فعلی: ${selIcon.label} (۲۴ آیکون متنوع)',
                    icon: Icons.emoji_emotions_rounded,
                    accent: const Color(0xFFF59E0B),
                    isOpen: _openIcon,
                    onTap: () => setState(() => _openIcon = !_openIcon),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _hbIconChoices.map((ic) {
                        final sel = _iconKey == ic.key;
                        return GestureDetector(
                          onTap: () => setState(() => _iconKey = ic.key),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: sel ? const Color(0xFFF59E0B) : (isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC)),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: sel ? const Color(0xFFF59E0B) : (isDark ? Colors.white12 : const Color(0xFFE2E8F0))),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(ic.icon, color: sel ? Colors.white : (isDark ? Colors.white : const Color(0xFF334155)), size: 15),
                                const SizedBox(width: 4),
                                Text(ic.label, style: TextStyle(fontFamily: 'Shabnam', color: sel ? Colors.white : (isDark ? Colors.white : const Color(0xFF0F172A)), fontSize: 10, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                  // 4. Destination Modal Picker (replaces cramped native dropdown)
                  _accordion(
                    title: 'مقصد کلیک روی بنر',
                    subtitle: selTarget.label,
                    icon: Icons.alt_route_rounded,
                    accent: const Color(0xFF10B981),
                    isOpen: _openDest,
                    onTap: () => setState(() => _openDest = !_openDest),
                    child: _pickerTrigger(
                      label: 'مقصد بازشونده هنگام لمس بنر',
                      value: selTarget.label,
                      accent: const Color(0xFF10B981),
                      onTap: _pickDestination,
                      leading: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: (selTarget.key == 'none' ? Colors.white38 : const Color(0xFF10B981)).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          selTarget.icon,
                          size: 16,
                          color: selTarget.key == 'none' ? Colors.white70 : const Color(0xFF34D399),
                        ),
                      ),
                    ),
                  ),

                  // 5. Smart Gallery Photo & Video + Auto-Fit + Animations
                  _accordion(
                    title: 'عکس و ویدیو بنر (کادربندی هوشمند)',
                    subtitle: _mediaUrl.isEmpty
                        ? 'انتخاب از گالری با تنظیم خودکار سایز و انیمیشن'
                        : (_mediaType == 'video' ? 'ویدیو لایو تنظیم شده ✓' : 'عکس هوشمند تنظیم شده ✓'),
                    icon: Icons.perm_media_rounded,
                    accent: const Color(0xFF0EA5E9),
                    isOpen: _openMedia,
                    onTap: () => setState(() => _openMedia = !_openMedia),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF0EA5E9),
                                  side: const BorderSide(color: Color(0xFF0EA5E9)),
                                  minimumSize: const Size.fromHeight(40),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                ),
                                onPressed: _uploadingMedia ? null : _pickBannerImage,
                                icon: const Icon(Icons.photo_library_rounded, size: 17),
                                label: const Text('عکس از گالری', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFE1306C),
                                  side: const BorderSide(color: Color(0xFFE1306C)),
                                  minimumSize: const Size.fromHeight(40),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                ),
                                onPressed: _uploadingMedia ? null : _pickBannerVideo,
                                icon: const Icon(Icons.video_library_rounded, size: 17),
                                label: const Text('ویدیو از گالری', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                              ),
                            ),
                          ],
                        ),
                        if (_uploadingMedia) ...[
                          const SizedBox(height: 8),
                          const LinearProgressIndicator(minHeight: 4, color: Color(0xFF0EA5E9)),
                          const SizedBox(height: 4),
                          Text('در حال آپلود و بهینه‌سازی کادر...', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: isDark ? Colors.white70 : const Color(0xFF475569))),
                        ],
                        if (_mediaUrl.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text('تنظیم هوشمند سایز و کادر:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final fm in [
                                (key: 'contain_blur', label: 'کادر کامل (پس‌زمینه محو)'),
                                (key: 'smart_cover', label: 'پرکردن هوشمند (برش لبه)'),
                              ])
                                GestureDetector(
                                  onTap: () => setState(() => _mediaFit = fm.key),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: _mediaFit == fm.key ? const Color(0xFF0EA5E9) : (isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9)),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Text(fm.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w700, color: _mediaFit == fm.key ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155)))),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text('انیمیشن روی عکس و ویدیو:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final am in [
                                (key: 'ken_burns', label: 'زوم سینمایی'),
                                (key: 'pan_lr', label: 'حرکت افقی'),
                                (key: 'float_pulse', label: 'شناور و نبض'),
                                (key: 'parallax_zoom', label: 'پارالاکس'),
                                (key: 'shimmer_glow', label: 'درخشش'),
                                (key: 'none', label: 'ثابت'),
                              ])
                                GestureDetector(
                                  onTap: () => setState(() => _mediaAnim = am.key),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: _mediaAnim == am.key ? const Color(0xFFE1306C) : (isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9)),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Text(am.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w700, color: _mediaAnim == am.key ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155)))),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text('شفافیت: ${faFormatInt((_mediaOpacity * 100).round())}٪', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: isDark ? Colors.white70 : const Color(0xFF475569))),
                              Expanded(
                                child: Slider(
                                  value: _mediaOpacity,
                                  min: 0.15,
                                  max: 1.0,
                                  activeColor: const Color(0xFF0EA5E9),
                                  onChanged: (v) => setState(() => _mediaOpacity = v),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => setState(() {
                                  _mediaUrl = '';
                                  _mediaType = 'none';
                                }),
                                icon: const Icon(Icons.delete_outline_rounded, size: 15, color: Color(0xFFEF4444)),
                                label: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: Color(0xFFEF4444))),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  // 6. Smart Expiration Timer (Hours / Days / Unlimited)
                  Builder(builder: (_) {
                    final durVal = _hbParseFaInt(_durationCtrl.text.trim());
                    final nowUtc = DateTime.now().toUtc();
                    final isExistingTimed = _existingExpiresAt != null;
                    final existingMode = '${widget.initial?['duration_mode'] ?? 'none'}';
                    final existingVal = int.tryParse('${widget.initial?['duration_value'] ?? 0}') ?? 0;
                    final sameAsExisting = isExistingTimed &&
                        !_resetTimer &&
                        existingMode == _durationMode &&
                        existingVal == durVal;
                    final previewExp = _durationMode == 'none' || durVal <= 0
                        ? null
                        : (sameAsExisting
                            ? _existingExpiresAt!
                            : nowUtc.add(_durationMode == 'hours'
                                ? Duration(hours: durVal)
                                : Duration(days: durVal)));
                    final wasExpired = _existingExpiresAt != null && !nowUtc.isBefore(_existingExpiresAt!);
                    final presets = _durationMode == 'hours' ? [1, 3, 6, 12, 24, 48] : [1, 3, 7, 14, 30];
                    final timerSubtitle = _durationMode == 'none'
                        ? 'بدون محدودیت زمانی (همیشه فعال)'
                        : (durVal > 0
                            ? 'نمایش به مدت ${faFormatInt(durVal)} ${_durationMode == 'hours' ? 'ساعت' : 'روز'} • پایان: ${previewExp != null ? _hbJalaliDateTime(previewExp) : ''}'
                            : 'مدت زمان نمایش را مشخص کنید');

                    return _accordion(
                      title: 'زمان‌بندی و انقضای خودکار (تایمر)',
                      subtitle: timerSubtitle,
                      icon: Icons.timer_rounded,
                      accent: const Color(0xFF8B5CF6),
                      isOpen: _openTimer,
                      onTap: () => setState(() => _openTimer = !_openTimer),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 3-way Segmented Selector
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Row(
                              children: [
                                for (final m in [
                                  (key: 'none', label: 'نامحدود', icon: Icons.all_inclusive_rounded),
                                  (key: 'hours', label: 'ساعتی', icon: Icons.schedule_rounded),
                                  (key: 'days', label: 'روزانه', icon: Icons.calendar_today_rounded),
                                ])
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => setState(() {
                                        if (_durationMode != m.key) {
                                          _durationMode = m.key;
                                          if (m.key == 'hours' && _hbParseFaInt(_durationCtrl.text) <= 0) {
                                            _durationCtrl.text = '24';
                                          } else if (m.key == 'days' && _hbParseFaInt(_durationCtrl.text) <= 0) {
                                            _durationCtrl.text = '7';
                                          }
                                          _resetTimer = true;
                                        }
                                      }),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 200),
                                        padding: const EdgeInsets.symmetric(vertical: 9),
                                        decoration: BoxDecoration(
                                          gradient: _durationMode == m.key
                                              ? const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFF9333EA)])
                                              : null,
                                          borderRadius: BorderRadius.circular(10),
                                          boxShadow: _durationMode == m.key
                                              ? [BoxShadow(color: const Color(0xFF7C3AED).withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 2))]
                                              : null,
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              m.icon,
                                              size: 14,
                                              color: _durationMode == m.key
                                                  ? Colors.white
                                                  : (isDark ? Colors.white60 : const Color(0xFF475569)),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              m.label,
                                              style: TextStyle(
                                                fontFamily: 'Shabnam',
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: _durationMode == m.key
                                                    ? Colors.white
                                                    : (isDark ? Colors.white70 : const Color(0xFF334155)),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (_durationMode != 'none') ...[
                            const SizedBox(height: 12),
                            // Numeric duration input
                            TextField(
                              controller: _durationCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() => _resetTimer = true),
                              style: TextStyle(
                                fontFamily: 'Shabnam',
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                              decoration: InputDecoration(
                                labelText: _durationMode == 'hours' ? 'مدت نمایش (به ساعت)' : 'مدت نمایش (به روز)',
                                labelStyle: TextStyle(
                                  fontFamily: 'Shabnam',
                                  color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                  fontSize: 11.5,
                                ),
                                prefixIcon: Icon(
                                  _durationMode == 'hours' ? Icons.schedule_rounded : Icons.date_range_rounded,
                                  color: const Color(0xFF8B5CF6),
                                  size: 19,
                                ),
                                suffixText: _durationMode == 'hours' ? 'ساعت' : 'روز',
                                suffixStyle: const TextStyle(
                                  fontFamily: 'Shabnam',
                                  color: Color(0xFF8B5CF6),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                                filled: true,
                                fillColor: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(13),
                                  borderSide: BorderSide(color: const Color(0xFF8B5CF6).withValues(alpha: 0.35)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(13),
                                  borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            // Quick Preset Chips
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: presets.map((v) {
                                final sel = durVal == v;
                                return GestureDetector(
                                  onTap: () => setState(() {
                                    _durationCtrl.text = '$v';
                                    _resetTimer = true;
                                  }),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                                    decoration: BoxDecoration(
                                      color: sel
                                          ? const Color(0xFF8B5CF6)
                                          : (isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9)),
                                      borderRadius: BorderRadius.circular(9),
                                      border: Border.all(
                                        color: sel
                                            ? const Color(0xFF8B5CF6)
                                            : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                                      ),
                                    ),
                                    child: Text(
                                      '${faFormatInt(v)} ${_durationMode == 'hours' ? 'ساعت' : 'روز'}',
                                      style: TextStyle(
                                        fontFamily: 'Shabnam',
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: sel ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155)),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 12),
                            // Live Expiration Preview Box
                            if (previewExp != null)
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: isDark
                                        ? [const Color(0xFF2E1065).withValues(alpha: 0.65), const Color(0xFF0F172A)]
                                        : [const Color(0xFFF5F3FF), Colors.white],
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.42)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.event_available_rounded, color: Color(0xFF8B5CF6), size: 17),
                                        const SizedBox(width: 6),
                                        Text(
                                          sameAsExisting && wasExpired
                                              ? 'این بنر منقضی شده بود؛ با ذخیره تمدید می‌شود'
                                              : 'زمان دقیق پایان نمایش و غیرفعال‌سازی خودکار',
                                          style: TextStyle(
                                            fontFamily: 'Shabnam',
                                            fontSize: 10.6,
                                            fontWeight: FontWeight.w800,
                                            color: isDark ? const Color(0xFFDDD6FE) : const Color(0xFF5B21B6),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _hbJalaliDateTime(previewExp),
                                      style: TextStyle(
                                        fontFamily: 'Shabnam',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'پس از رسیدن به این لحظه، بنر به‌صورت آنی از صفحه اصلی حذف و در پنل ادمین غیرفعال می‌شود.',
                                      style: TextStyle(
                                        fontFamily: 'Shabnam',
                                        fontSize: 9.8,
                                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                      ),
                                    ),
                                    if (widget.initial != null && isExistingTimed) ...[
                                      const SizedBox(height: 8),
                                      GestureDetector(
                                        onTap: () => setState(() => _resetTimer = !_resetTimer),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: _resetTimer
                                                ? const Color(0xFF10B981).withValues(alpha: 0.18)
                                                : const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: _resetTimer
                                                  ? const Color(0xFF10B981).withValues(alpha: 0.5)
                                                  : const Color(0xFF8B5CF6).withValues(alpha: 0.4),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                _resetTimer ? Icons.check_circle_rounded : Icons.refresh_rounded,
                                                size: 13.5,
                                                color: _resetTimer ? const Color(0xFF10B981) : const Color(0xFF8B5CF6),
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                _resetTimer
                                                    ? 'تایمر پس از ذخیره از الان شروع می‌شود'
                                                    : 'شروع مجدد تایمر از الان',
                                                style: TextStyle(
                                                  fontFamily: 'Shabnam',
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  color: _resetTimer ? const Color(0xFF10B981) : const Color(0xFF8B5CF6),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        ],
                      ),
                    );
                  }),

                  const SizedBox(height: 4),

                  // Sleek Upgraded Active & Visible Card
                  GestureDetector(
                    onTap: () => setState(() => _active = !_active),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        gradient: _active
                            ? LinearGradient(
                                colors: isDark
                                    ? [const Color(0xFF064E3B), const Color(0xFF0F172A)]
                                    : [const Color(0xFFECFDF5), Colors.white],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              )
                            : LinearGradient(
                                colors: isDark
                                    ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                                    : [const Color(0xFFF8FAFC), Colors.white],
                              ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _active
                              ? const Color(0xFF10B981).withValues(alpha: 0.65)
                              : (isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0)),
                          width: _active ? 1.3 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _active ? const Color(0xFF10B981) : (isDark ? Colors.white38 : const Color(0xFF94A3B8)),
                              boxShadow: _active ? [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.6), blurRadius: 8)] : const [],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('فعال و قابل نمایش', style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white : const Color(0xFF0F172A), fontSize: 12.8, fontWeight: FontWeight.w800)),
                                Text(
                                  _active ? 'بلافاصله پس از ذخیره در صفحه اصلی نمایش داده می‌شود' : 'به‌صورت پیش‌نویس ذخیره می‌شود',
                                  style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.65), fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: 46,
                            height: 26,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: _active ? const Color(0xFF10B981) : Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: AnimatedAlign(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutBack,
                              alignment: _active ? Alignment.centerLeft : Alignment.centerRight,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Submit button
                  GestureDetector(
                    onTap: _saving ? null : _save,
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFF43F5E)]),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: const Color(0xFFF43F5E).withValues(alpha: 0.36), blurRadius: 14, offset: const Offset(0, 5))],
                      ),
                      child: Center(
                        child: _saving
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                                  const SizedBox(width: 8),
                                  Text(
                                    widget.initial == null ? 'ثبت و انتشار آنی بنر' : 'ذخیره و همگام‌سازی آنی',
                                    style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.8, fontWeight: FontWeight.w900),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _HomeBannerAdminCard extends StatefulWidget {
  final Map<String, dynamic> banner;
  final int index;
  final int total;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _HomeBannerAdminCard({
    super.key,
    required this.banner,
    required this.index,
    required this.total,
    required this.onToggle,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_HomeBannerAdminCard> createState() => _HomeBannerAdminCardState();
}

class _HomeBannerAdminCardState extends State<_HomeBannerAdminCard> with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kc = KaraColors.of(context);
    final isDark = kc.isDark;
    final b = widget.banner;
    final c1 = _hbParseHex(b['color']?.toString(), const Color(0xFF7C3AED));
    final c2 = _hbParseHex(b['color2']?.toString(), const Color(0xFF2563EB));
    final styleKey = '${b['style'] ?? 'aurora'}';
    final styleMeta = _hbStyles.firstWhere((s) => s.key == styleKey, orElse: () => _hbStyles.first);
    final aType = '${b['action_type'] ?? 'none'}';
    final aTarget = '${b['action_target'] ?? ''}';
    final destMeta = _hbTargets.firstWhere((t) => t.type == aType && t.target == aTarget, orElse: () => _hbTargets.first);
    final badge = '${b['badge'] ?? ''}'.trim();
    final title = '${b['title'] ?? ''}'.trim();
    final subtitle = '${b['subtitle'] ?? ''}'.trim();
    final cta = '${b['cta'] ?? ''}'.trim();
    final expAt = _hbParseExp(b['expires_at']);
    final nowUtc = DateTime.now().toUtc();
    final isExpired = b['expired'] == true || (expAt != null && !nowUtc.isBefore(expAt));
    final isTimed = expAt != null && !isExpired;
    final rem = isTimed ? expAt.difference(nowUtc) : Duration.zero;
    final isActive = b['active'] != false && !isExpired;

    return AnimatedOpacity(
      opacity: isActive ? 1.0 : 0.65,
      duration: const Duration(milliseconds: 240),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isActive
                ? c2.withValues(alpha: isDark ? 0.42 : 0.30)
                : (isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0)),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: isActive
                  ? c2.withValues(alpha: isDark ? 0.18 : 0.10)
                  : Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header bar: order + status + live pill switch
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '#${faFormatInt(widget.index + 1)}',
                      style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white70 : const Color(0xFF334155), fontSize: 10.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (isExpired
                              ? const Color(0xFFEF4444)
                              : (isActive ? const Color(0xFF10B981) : const Color(0xFF64748B)))
                          .withValues(alpha: isDark ? 0.18 : 0.12),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: (isExpired
                                ? const Color(0xFFEF4444)
                                : (isActive ? const Color(0xFF10B981) : const Color(0xFF64748B)))
                            .withValues(alpha: 0.42),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isExpired)
                          const Icon(Icons.timer_off_rounded, size: 11, color: Color(0xFFEF4444))
                        else
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isActive ? const Color(0xFF10B981) : const Color(0xFF94A3B8),
                              boxShadow: isActive ? [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.7), blurRadius: 6)] : const [],
                            ),
                          ),
                        const SizedBox(width: 5),
                        Text(
                          isExpired ? 'منقضی شده' : (isActive ? 'فعال و لایو' : 'غیرفعال'),
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            color: isExpired
                                ? (isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C))
                                : (isActive
                                    ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857))
                                    : (isDark ? Colors.white70 : const Color(0xFF475569))),
                            fontSize: 9.8,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isTimed && isActive) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.timer_rounded, size: 11, color: Color(0xFF8B5CF6)),
                          const SizedBox(width: 3.5),
                          Text(
                            _hbFormatRemaining(rem),
                            style: TextStyle(
                              fontFamily: 'Shabnam',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: isDark ? const Color(0xFFDDD6FE) : const Color(0xFF6D28D9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Spacer(),
                  GestureDetector(
                    onTap: () => widget.onToggle(!isActive),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 44,
                      height: 24,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: isActive
                            ? const Color(0xFF10B981)
                            : (isDark ? Colors.white.withValues(alpha: 0.16) : const Color(0xFFCBD5E1)),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: AnimatedAlign(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutBack,
                        alignment: isActive ? Alignment.centerLeft : Alignment.centerRight,
                        child: Container(
                          width: 19,
                          height: 19,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Live animated preview
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, _) {
                  final t = Curves.easeInOutSine.transform(_anim.value);
                  return Container(
                    height: 122,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [c1, c2],
                        begin: styleKey == 'diagonal' ? Alignment(-1.0 + t * 0.7, -1.0) : Alignment(1.0 - t * 0.25, -1.0),
                        end: styleKey == 'diagonal' ? Alignment(1.0, 1.0 - t * 0.5) : Alignment(-1.0, 1.0 - t * 0.2),
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: styleKey == 'glass' ? Border.all(color: Colors.white.withValues(alpha: 0.26 + t * 0.22), width: 1.2) : null,
                      boxShadow: [BoxShadow(color: c2.withValues(alpha: 0.34), blurRadius: 14, offset: const Offset(0, 5))],
                    ),
                    child: Stack(
                      children: [
                        if ('${b['media_url'] ?? ''}'.trim().isNotEmpty && '${b['media_type'] ?? 'none'}' != 'none')
                          KaraBannerMediaLayer(
                            url: context.read<AppProvider>().resolveMediaUrl('${b['media_url']}'),
                            mediaType: '${b['media_type'] ?? 'image'}',
                            fitMode: '${b['media_fit'] ?? 'smart_cover'}',
                            animMode: '${b['media_anim'] ?? 'ken_burns'}',
                            opacity: (num.tryParse('${b['media_opacity'] ?? 0.78}') ?? 0.78).toDouble().clamp(0.15, 1.0),
                            progress: _anim.value,
                          ),
                        KaraBannerFxLayer(
                          style: styleKey,
                          progress: _anim.value,
                          c1: c1,
                          c2: c2,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(15),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (badge.isNotEmpty) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(99)),
                                        child: Text(badge, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w800)),
                                      ),
                                      const SizedBox(height: 4),
                                    ],
                                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
                                    if (subtitle.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.88), fontSize: 10.8)),
                                    ],
                                    if (cta.isNotEmpty) ...[
                                      const SizedBox(height: 7),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3.5),
                                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                                        child: Text(cta, style: TextStyle(fontFamily: 'Shabnam', color: c1, fontSize: 10, fontWeight: FontWeight.w800)),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Transform.translate(
                                offset: Offset(0, -2.5 + t * 5),
                                child: Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: styleKey == 'glass' ? 0.24 : 0.16),
                                    borderRadius: BorderRadius.circular(16),
                                    border: styleKey == 'glass' ? Border.all(color: Colors.white.withValues(alpha: 0.35)) : null,
                                  ),
                                  child: Icon(_hbIcon(b['icon']?.toString()), color: Colors.white, size: 28),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Metadata detail chips
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _metaChip(isDark, styleMeta.icon, styleMeta.label, const Color(0xFFF43F5E)),
                  _metaChip(isDark, destMeta.icon, destMeta.label, const Color(0xFF0284C7)),
                  _metaChip(
                    isDark,
                    cta.isNotEmpty ? Icons.smart_button_rounded : Icons.hide_source_rounded,
                    cta.isNotEmpty ? 'دکمه: $cta' : 'بدون دکمه',
                    const Color(0xFFD97706),
                  ),
                  _metaChip(
                    isDark,
                    isExpired
                        ? Icons.timer_off_rounded
                        : (expAt != null ? Icons.timer_rounded : Icons.all_inclusive_rounded),
                    isExpired
                        ? 'منقضی شد • غیرفعال خودکار'
                        : (expAt != null ? 'تا ${_hbJalaliDateTime(expAt)}' : 'نامحدود'),
                    isExpired
                        ? const Color(0xFFEF4444)
                        : (expAt != null ? const Color(0xFF8B5CF6) : const Color(0xFF10B981)),
                  ),
                ],
              ),
            ),

            Divider(height: 1, indent: 12, endIndent: 12, color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0)),

            // Luxury action bar
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Row(
                children: [
                  _moveBtn(isDark, Icons.keyboard_arrow_up_rounded, widget.onMoveUp),
                  const SizedBox(width: 6),
                  _moveBtn(isDark, Icons.keyboard_arrow_down_rounded, widget.onMoveDown),
                  const Spacer(),
                  _actionPill(
                    icon: Icons.edit_rounded,
                    label: 'ویرایش',
                    color: const Color(0xFF0284C7),
                    onTap: widget.onEdit,
                  ),
                  const SizedBox(width: 8),
                  _actionPill(
                    icon: Icons.delete_outline_rounded,
                    label: 'حذف',
                    color: const Color(0xFFEF4444),
                    onTap: widget.onDelete,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaChip(bool isDark, IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white : const Color(0xFF0F172A), fontSize: 10, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _moveBtn(bool isDark, IconData icon, VoidCallback? onTap) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: 34,
        height: 32,
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: enabled ? 0.08 : 0.03)
              : (enabled ? const Color(0xFFF1F5F9) : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: enabled ? 0.14 : 0.05)
                : const Color(0xFFE2E8F0),
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled
              ? (isDark ? Colors.white : const Color(0xFF0F172A))
              : (isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
        ),
      ),
    );
  }

  Widget _actionPill({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14.5, color: color),
            const SizedBox(width: 5),
            Text(label, style: TextStyle(fontFamily: 'Shabnam', color: color, fontSize: 11, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

class _OnlinePulseDot extends StatefulWidget {
  final bool isOnline;
  final bool isBanned;
  final Color borderColor;

  const _OnlinePulseDot({
    required this.isOnline,
    required this.isBanned,
    required this.borderColor,
  });

  @override
  State<_OnlinePulseDot> createState() => _OnlinePulseDotState();
}

class _OnlinePulseDotState extends State<_OnlinePulseDot> with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;

  @override
  void initState() {
    super.initState();
    _syncAnim();
  }

  @override
  void didUpdateWidget(covariant _OnlinePulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isOnline != widget.isOnline || oldWidget.isBanned != widget.isBanned) {
      _syncAnim();
    }
  }

  void _syncAnim() {
    final active = widget.isOnline && !widget.isBanned;
    if (active) {
      _ctrl ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1400),
      )..repeat();
      if (!_ctrl!.isAnimating) _ctrl!.repeat();
    } else {
      _ctrl?.stop();
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isBanned) {
      return Container(
        width: 13,
        height: 13,
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444),
          shape: BoxShape.circle,
          border: Border.all(color: widget.borderColor, width: 2),
        ),
      );
    }
    if (!widget.isOnline || _ctrl == null) {
      return Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: const Color(0xFF64748B),
          shape: BoxShape.circle,
          border: Border.all(color: widget.borderColor, width: 2),
        ),
      );
    }
    const green = Color(0xFF10B981);
    return SizedBox(
      width: 16,
      height: 16,
      child: AnimatedBuilder(
        animation: _ctrl!,
        builder: (_, __) {
          final t = _ctrl!.value;
          final ringSize = 10.0 + (t * 10.0);
          final ringOpacity = (1.0 - t).clamp(0.0, 1.0) * 0.72;
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: ringSize,
                height: ringSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: green.withValues(alpha: ringOpacity * 0.55),
                  border: Border.all(
                    color: green.withValues(alpha: ringOpacity),
                    width: 1.4,
                  ),
                ),
              ),
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: green,
                  shape: BoxShape.circle,
                  border: Border.all(color: widget.borderColor, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: green.withValues(alpha: 0.65),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
