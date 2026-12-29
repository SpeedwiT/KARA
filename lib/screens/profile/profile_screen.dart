import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_avatar.dart';
import '../../widgets/kara_kit.dart';
import '../home/my_services_screen.dart';
import '../reports/intel_report_screen.dart';
import '../ads/banner_ads_screen.dart';
import '../server_setup_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static Map<String, dynamic> _cachedProfile = const {};
  static String? _cachedToken;
  Map<String, dynamic> _profile = const {};
  int _balance = 0;
  int _servicesCount = 0;
  int _ticketsCount = 0;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppProvider>();
    if (_cachedToken != null && _cachedToken == app.api.token && _cachedProfile.isNotEmpty) {
      _profile = _cachedProfile;
    }
    _hydrateFromPrefs();
    _loadProfile();
  }

  Future<void> _hydrateFromPrefs() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) return;
    if (_profile.isNotEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final tok = app.api.token ?? '';
      if (prefs.getString('kara_profile_tok') != tok) return;
      final savedName = prefs.getString('kara_profile_name') ?? '';
      final savedId = prefs.getString('kara_profile_id') ?? '';
      final savedAvatar = prefs.getString('kara_profile_avatar') ?? '';
      if (!mounted || (savedName.isEmpty && savedId.isEmpty && savedAvatar.isEmpty) || _profile.isNotEmpty) return;
      setState(() {
        _profile = {'full_name': savedName, 'kara_id': savedId, 'avatar_url': savedAvatar};
        _cachedProfile = _profile;
        _cachedToken = tok;
      });
    } catch (_) {}
  }

  Future<void> _loadProfile() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) return;
    try {
      final res = await app.api.get('/api/account/profile/details');
      if (!mounted) return;
      final prof = Map<String, dynamic>.from((res['profile'] as Map?) ?? const {});
      final tok = app.api.token ?? '';
      _cachedProfile = prof;
      _cachedToken = tok;
      setState(() => _profile = prof);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('kara_profile_tok', tok);
        await prefs.setString('kara_profile_name', '${prof['full_name'] ?? ''}'.trim());
        await prefs.setString('kara_profile_id', '${prof['kara_id'] ?? ''}'.trim());
        await prefs.setString('kara_profile_avatar', '${prof['avatar_url'] ?? ''}'.trim());
      } catch (_) {}
      try {
        final w = await app.api.get('/api/wallet');
        final d = await app.api.get('/api/account/dashboard');
        if (!mounted) return;
        setState(() {
          _balance = int.tryParse('${w['balance'] ?? d['balance'] ?? 0}') ?? 0;
          _servicesCount = int.tryParse('${d['active_services'] ?? d['services_count'] ?? 0}') ?? 0;
          _ticketsCount = int.tryParse('${d['open_tickets'] ?? d['tickets_count'] ?? 0}') ?? 0;
        });
      } catch (_) {}
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final app = context.watch<AppProvider>();
    final fullName = '${_profile['full_name'] ?? ''}'.trim();
    final karaId = '${_profile['kara_id'] ?? ''}'.trim();
    final avatarUrl = '${_profile['avatar_url'] ?? ''}'.trim();

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: const Text('پروفایل'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
        children: [
          _AvatarCard(
            c: c,
            phone: app.phone,
            fullName: fullName.isEmpty ? null : fullName,
            karaId: karaId.isEmpty ? null : karaId,
            avatarUrl: avatarUrl,
            onTapAvatar: (app.isLoggedIn && !app.isGuest) ? _openAvatarStudio : null,
          ).animate().fadeIn().scale(begin: const Offset(0.95, 0.95)),
          if (app.isLoggedIn && !app.isGuest) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => app.goTab(2),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: c.success.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.account_balance_wallet_rounded, color: c.success, size: 17),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${faFormatInt(_balance)} ت',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w900, color: c.textPrimary),
                            ),
                          ),
                          Text('کیف‌پول', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: c.textSecondary)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MyServicesScreen()),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: const Color(0xFF3B82F6).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.layers_rounded, color: Color(0xFF3B82F6), size: 17),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            faFormatInt(_servicesCount),
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: c.textPrimary),
                          ),
                          Text('سرویس فعال', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: c.textSecondary)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pushNamed('/tickets'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.confirmation_number_rounded, color: Color(0xFFF59E0B), size: 17),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            faFormatInt(_ticketsCount),
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: c.textPrimary),
                          ),
                          Text('تیکت باز', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: c.textSecondary)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ).animate().fadeIn(delay: 60.ms, duration: 240.ms).slideY(begin: 0.06, end: 0),
          ],
          if (app.isLoggedIn && !app.isGuest && _profile['intel_report_enabled'] == true) ...[
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const IntelReportScreen()),
              ),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF312E81), Color(0xFF4F46E5)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4F46E5).withValues(alpha: 0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(Icons.fact_check_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'گزارش اطلاعاتی',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.2, fontWeight: FontWeight.w900, color: Colors.white),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'ثبت گزارش با نقشه ایران، پیوست تصویر و پیگیری وضعیت',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 24),
                  ],
                ),
              ),
            ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.05, end: 0),
          ],
          const SizedBox(height: 16),
          _Section(c: c, title: 'تنظیمات', children: [
            _SwitchTile(
              c: c,
              icon: Icons.dark_mode_rounded,
              label: 'حالت تیره',
              value: app.isDark,
              onChanged: (_) => app.toggleTheme(),
            ),
          ]),
          const SizedBox(height: 16),
          _Section(c: c, title: 'حساب کاربری', children: [
            if (app.isLoggedIn && !app.isGuest) ...[
              _ActionTile(
                c: c,
                icon: Icons.edit_note_rounded,
                label: 'ویرایش حساب کاربری',
                subtitle: 'نام، شماره موبایل و ایمیل',
                onTap: () async {
                  final saved = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => const _EditProfileSheet(),
                  );
                  if (saved == true) _loadProfile();
                },
              ),
              _Divider(c: c),
              _ActionTile(
                c: c,
                icon: Icons.layers_rounded,
                label: 'سفارش‌ها و سرویس‌های من',
                subtitle: app.vpnEnabled ? 'مشاهده قندشکن، محصولات و خریدهای فعال' : 'مشاهده سرویس‌ها، محصولات و خریدهای فعال',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MyServicesScreen()),
                ),
              ),
              _Divider(c: c),
              _ActionTile(
                c: c,
                icon: Icons.credit_card_rounded,
                label: 'کیف‌پول و کارت بانکی من',
                subtitle: 'مدیریت موجودی، رسیدها و شماره کارت',
                onTap: () => app.goTab(2),
              ),
              _Divider(c: c),
              _ActionTile(
                c: c,
                icon: Icons.campaign_rounded,
                label: 'تبلیغات بنری من',
                subtitle: 'ثبت بنر در صفحه اصلی، پلن‌های روزانه/ماهه و تمدید',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BannerAdsScreen()),
                ),
              ),
              _Divider(c: c),
            ],
            _ActionTile(
              c: c,
              icon: Icons.notifications_active_rounded,
              label: 'اعلان‌ها',
              subtitle: 'پیام‌ها و اطلاع‌رسانی وضعیت سفارش‌ها',
              onTap: () => Navigator.of(context).pushNamed('/notifications'),
            ),
            _Divider(c: c),
            _ActionTile(
              c: c,
              icon: Icons.confirmation_number_rounded,
              label: 'تیکت‌های پشتیبانی',
              subtitle: 'گفتگو و پیگیری مستقیم با تیم کارا',
              onTap: () => Navigator.of(context).pushNamed('/tickets'),
            ),
          ]),
          const SizedBox(height: 16),
          if (app.isLoggedIn)
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _confirmLogout(context, app, c),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [c.danger.withValues(alpha: 0.13), c.danger.withValues(alpha: 0.05)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.danger.withValues(alpha: 0.35), width: 1.2),
                    boxShadow: [
                      BoxShadow(color: c.danger.withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: c.danger.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.danger.withValues(alpha: 0.3)),
                        ),
                        child: Icon(Icons.logout_rounded, color: c.danger, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'خروج از حساب کاربری',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontFamilyFallback: const ['Shabnam'],
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: c.danger,
                              ),
                            ),
                            const SizedBox(height: 1.5),
                            Text(
                              'پایان نشست فعلی در این دستگاه',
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
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c.danger.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(Icons.chevron_left_rounded, color: c.danger, size: 18),
                      ),
                    ],
                  ),
                ),
              ),
            ).animate().fadeIn(delay: 120.ms, duration: 240.ms).slideY(begin: 0.05, end: 0)
          else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.of(context).pushReplacementNamed('/login'),
                icon: const Icon(Icons.login_rounded),
                label: const Text('ورود به حساب', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              ),
            ),
          const SizedBox(height: 24),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPress: () => Navigator.of(context).pushNamed('/admin'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('نسخه ۱.۰.۰', textAlign: TextAlign.center, style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, AppProvider app, KaraColors c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.danger.withValues(alpha: 0.38), width: 1.3),
            boxShadow: [
              BoxShadow(color: c.danger.withValues(alpha: 0.16), blurRadius: 24),
              BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 8)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.danger.withValues(alpha: 0.14),
                  border: Border.all(color: c.danger.withValues(alpha: 0.38), width: 1.5),
                ),
                child: Icon(Icons.logout_rounded, color: c.danger, size: 26),
              ).animate().scale(begin: const Offset(0.7, 0.7), end: const Offset(1, 1), duration: 260.ms, curve: Curves.easeOutBack),
              const SizedBox(height: 14),
              Text(
                'خروج از حساب کاربری',
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w800, color: c.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                'آیا مطمئن هستید که می‌خواهید از حساب کارا خارج شوید؟ برای دسترسی مجدد نیاز به ورود دوباره خواهید داشت.',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, height: 1.6, color: c.textSecondary),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.textPrimary,
                        backgroundColor: c.card,
                        side: BorderSide(color: c.cardBorder),
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      ),
                      child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: c.danger,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      ),
                      child: const Text('خروج', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ).animate().scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1), duration: 200.ms, curve: Curves.easeOutCubic).fadeIn(duration: 160.ms),
      ),
    );
    if (ok == true && context.mounted) {
      _logout(context, app);
    }
  }

  Future<void> _openAvatarStudio() async {
    final current = '${_profile['avatar_url'] ?? ''}'.trim();
    final fullName = '${_profile['full_name'] ?? ''}'.trim();
    final saved = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AvatarPickerSheet(
        initialAvatar: current,
        fallbackName: fullName,
      ),
    );
    if (saved == null || !mounted) return;
    final nextProf = Map<String, dynamic>.from(_profile)..['avatar_url'] = saved;
    _cachedProfile = nextProf;
    setState(() => _profile = nextProf);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('kara_profile_avatar', saved);
    } catch (_) {}
  }

  void _logout(BuildContext context, AppProvider app) {
    _cachedProfile = const {};
    _cachedToken = null;
    SharedPreferences.getInstance().then((prefs) {
      prefs.remove('kara_profile_tok');
      prefs.remove('kara_profile_name');
      prefs.remove('kara_profile_id');
      prefs.remove('kara_profile_avatar');
    }).catchError((_) {});
    // Tell the server first (best effort) so the session is closed there too,
    // then clear the local token and go back to the login screen.
    app.api.logout();
    app.logout();
    Navigator.of(context).pushReplacementNamed('/login');
  }
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet();

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  bool _loading = true;
  bool _saving = false;
  final _nameCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _provCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _birthCtrl = TextEditingController();
  final _natCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _userCtrl.dispose();
    _provCtrl.dispose();
    _cityCtrl.dispose();
    _birthCtrl.dispose();
    _natCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/account/profile/details');
      final p = (res['profile'] as Map?) ?? const {};
      if (!mounted) return;
      _nameCtrl.text = '${p['full_name'] ?? ''}';
      _userCtrl.text = '${p['username'] ?? ''}';
      _provCtrl.text = '${p['province'] ?? ''}';
      _cityCtrl.text = '${p['city'] ?? ''}';
      _birthCtrl.text = '${p['birth_date'] ?? ''}';
      _natCtrl.text = '${p['national_code'] ?? ''}';
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.post('/api/account/profile/details', {
        'full_name': _nameCtrl.text.trim(),
        'username': _userCtrl.text.trim(),
        'province': _provCtrl.text.trim(),
        'city': _cityCtrl.text.trim(),
        'birth_date': _birthCtrl.text.trim(),
        'national_code': _natCtrl.text.trim(),
      });
      if (!mounted) return;
      karaToast(context, 'اطلاعات حساب شما با موفقیت ذخیره شد.');
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      karaToast(context, 'ذخیره اطلاعات ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 14),
              Text('ویرایش اطلاعات حساب', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w800, color: c.textPrimary)),
              const SizedBox(height: 4),
              Text('فیلدهای استان، شهر، تاریخ تولد و کد ملی اختیاری هستند.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
              const SizedBox(height: 14),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator(color: c.primary)),
                )
              else ...[
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'نام و نام خانوادگی')),
                const SizedBox(height: 10),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: TextField(controller: _userCtrl, textAlign: TextAlign.left, decoration: const InputDecoration(labelText: 'نام کاربری (انگلیسی)')),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: _provCtrl, decoration: const InputDecoration(labelText: 'استان (اختیاری)'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'شهر (اختیاری)'))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(controller: _birthCtrl, textAlign: TextAlign.left, decoration: const InputDecoration(labelText: 'تاریخ تولد (اختیاری)', hintText: '1375/04/12')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(controller: _natCtrl, keyboardType: TextInputType.number, textAlign: TextAlign.left, decoration: const InputDecoration(labelText: 'کد ملی (اختیاری)')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                KaraPrimaryButton(
                  label: _saving ? 'در حال ذخیره...' : 'ذخیره اطلاعات',
                  icon: Icons.save_rounded,
                  expand: true,
                  onPressed: _saving ? null : _save,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarCard extends StatelessWidget {
  final KaraColors c;
  final String? phone;
  final String? fullName;
  final String? karaId;
  final String? avatarUrl;
  final VoidCallback? onTapAvatar;
  const _AvatarCard({
    required this.c,
    this.phone,
    this.fullName,
    this.karaId,
    this.avatarUrl,
    this.onTapAvatar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.24 : 0.045),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: onTapAvatar,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                KaraAvatarView(
                  avatarUrl: avatarUrl,
                  fallbackText: fullName ?? phone,
                  size: 68,
                  accentColor: c.primary,
                  borderColor: c.primary.withValues(alpha: 0.45),
                  borderWidth: 2.2,
                ),
                if (onTapAvatar != null)
                  Positioned(
                    bottom: -2,
                    left: -2,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        gradient: c.primaryGradient,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.card, width: 2.2),
                        boxShadow: [
                          BoxShadow(
                            color: c.primary.withValues(alpha: 0.45),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 13),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fullName ?? (phone != null ? 'عضو کارا' : 'مهمان'),
                  style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.w900, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                ),
                const SizedBox(height: 5),
                if (phone != null)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(phone!, style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
                      if (karaId != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: c.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              karaId!,
                              style: TextStyle(color: c.primary, fontSize: 10.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins'),
                            ),
                          ),
                        ),
                    ],
                  )
                else
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pushNamed('/login'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: c.primaryGradient,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'وارد شوید!',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                      ),
                    ),
                  ),
                if (onTapAvatar != null) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: onTapAvatar,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: c.primary.withValues(alpha: 0.30)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 12.5, color: c.primary),
                          const SizedBox(width: 4),
                          Text(
                            'تنظیم و تغییر آواتار',
                            style: TextStyle(
                              fontFamily: 'Shabnam',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: c.primary,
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
      ),
    );
  }
}

class _AvatarPickerSheet extends StatefulWidget {
  final String initialAvatar;
  final String fallbackName;
  const _AvatarPickerSheet({required this.initialAvatar, required this.fallbackName});

  @override
  State<_AvatarPickerSheet> createState() => _AvatarPickerSheetState();
}

class _AvatarPickerSheetState extends State<_AvatarPickerSheet> {
  late String _selected;
  Uint8List? _localBytes;
  bool _uploading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialAvatar;
  }

  Future<void> _pickAndUpload() async {
    if (_uploading) return;
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 960,
      imageQuality: 86,
    );
    if (x == null) return;
    final bytes = await x.readAsBytes();
    setState(() {
      _localBytes = bytes;
      _uploading = true;
    });
    try {
      final res = await context.read<AppProvider>().api.uploadBytes(
            '/api/forms/upload',
            'file',
            bytes,
            filename: x.name.isNotEmpty ? x.name : 'avatar.jpg',
          );
      final url = '${res['url'] ?? ''}'.trim();
      if (url.isNotEmpty && mounted) {
        setState(() => _selected = url);
      }
    } catch (_) {
      if (mounted) karaToast(context, 'آپلود تصویر ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _uploading) return;
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.post('/api/account/avatar', {
        'avatar_url': _selected,
      });
      if (!mounted) return;
      karaToast(context, 'تصویر پروفایل شما با موفقیت ذخیره شد.');
      Navigator.of(context).pop(_selected);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      karaToast(context, 'ذخیره آواتار ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: c.cardBorder)),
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
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: c.primaryGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.face_retouching_natural_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('استودیوی آواتار پروفایل', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
                      Text('عکس دلخواه خود را آپلود کنید یا از آواتارهای آماده انتخاب کنید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: c.textSecondary),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Live Preview Framed Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.primary.withValues(alpha: 0.35)),
              ),
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: c.primary.withValues(alpha: 0.28),
                              blurRadius: 22,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                      if (_localBytes != null && !_selected.startsWith('preset:'))
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: c.primary, width: 3),
                          ),
                          child: ClipOval(
                            child: Image.memory(_localBytes!, fit: BoxFit.cover),
                          ),
                        )
                      else
                        KaraAvatarView(
                          avatarUrl: _selected,
                          fallbackText: widget.fallbackName,
                          size: 96,
                          accentColor: c.primary,
                          borderColor: c.primary,
                          borderWidth: 3,
                        ),
                      if (_uploading)
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withValues(alpha: 0.55),
                          ),
                          child: const Center(
                            child: SizedBox(
                              width: 26,
                              height: 26,
                              child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: _pickAndUpload,
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: c.primaryGradient,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.add_photo_alternate_rounded, color: Colors.white, size: 18),
                                const SizedBox(width: 6),
                                Text(
                                  _uploading ? 'در حال آپلود...' : 'آپلود عکس از گالری',
                                  style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_selected.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => setState(() {
                            _localBytes = null;
                            _selected = '';
                          }),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: c.danger.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: c.danger.withValues(alpha: 0.35)),
                            ),
                            child: Icon(Icons.delete_outline_rounded, color: c.danger, size: 20),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: c.primary, size: 16),
                const SizedBox(width: 6),
                Text(
                  'آواتارهای آماده و حرفه‌ای کارا',
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900, color: c.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: kKaraAvatarPresets.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.86,
              ),
              itemBuilder: (context, i) {
                final p = kKaraAvatarPresets[i];
                final isSel = _selected == p.key;
                return GestureDetector(
                  onTap: () => setState(() {
                    _localBytes = null;
                    _selected = p.key;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    decoration: BoxDecoration(
                      color: isSel ? p.colors.first.withValues(alpha: 0.14) : c.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSel ? p.colors.first : c.cardBorder,
                        width: isSel ? 1.8 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            KaraAvatarView(avatarUrl: p.key, size: 48),
                            if (isSel)
                              Positioned(
                                bottom: -2,
                                right: -2,
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: p.colors.first,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 1.6),
                                  ),
                                  child: const Icon(Icons.check_rounded, size: 11, color: Colors.white),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          p.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 10,
                            fontWeight: isSel ? FontWeight.w900 : FontWeight.w700,
                            color: isSel ? p.colors.first : c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: (_saving || _uploading) ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: c.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: _saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_circle_rounded, size: 19),
              label: Text(
                _saving ? 'در حال ذخیره...' : 'ذخیره تصویر پروفایل',
                style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final KaraColors c;
  final String title;
  final List<Widget> children;
  const _Section({required this.c, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
          child: Text(title, style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
        ),
        Container(
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  final KaraColors c;
  final IconData icon;
  final String label;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _ActionTile({required this.c, required this.icon, required this.label, this.subtitle, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: c.primary, size: 20)),
      title: Text(label, style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
      trailing: trailing ?? Icon(Icons.chevron_right_rounded, color: c.textSecondary, size: 20),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final KaraColors c;
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchTile({required this.c, required this.icon, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: c.primary, size: 20)),
      title: Text(label, style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
      trailing: Switch(value: value, onChanged: onChanged, activeColor: c.primary),
    );
  }
}

class _Divider extends StatelessWidget {
  final KaraColors c;
  const _Divider({required this.c});

  @override
  Widget build(BuildContext context) {
    return Divider(height: 0, indent: 60, color: c.cardBorder);
  }
}
