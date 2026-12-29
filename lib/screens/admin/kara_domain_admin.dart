import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

/// پنل هوشمند مدیریت دامنه، گواهی SSL خودکار (Let's Encrypt) و آدرس API اپلیکیشن کارا.
class KaraDomainAdminPanel extends StatefulWidget {
  const KaraDomainAdminPanel({super.key});

  @override
  State<KaraDomainAdminPanel> createState() => _KaraDomainAdminPanelState();
}

class _KaraDomainAdminPanelState extends State<KaraDomainAdminPanel>
    with SingleTickerProviderStateMixin {
  final _apiDomCtrl = TextEditingController();
  final _webDomCtrl = TextEditingController();
  final _mediaDomCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  bool _loading = true;
  bool _checking = false;
  bool _provisioning = false;
  bool _unified = true;
  bool _forceHttps = true;
  bool _sslActive = false;

  String _serverIp = '104.237.232.237';
  String _currentApiBase = '';
  String _currentWebBase = '';
  String _currentMediaBase = '';
  Map<String, dynamic> _agent = {};
  Map<String, dynamic> _sslInfo = {};
  Map<String, dynamic> _checkResults = {};
  List<String> _recommendations = [];
  String? _error;
  String? _okMsg;
  int _redirectCountdown = 0;
  bool _redirectDone = false;

  Timer? _pollTimer;
  Timer? _redirectTimer;
  late AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _load();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _redirectTimer?.cancel();
    _pulseCtrl.dispose();
    _apiDomCtrl.dispose();
    _webDomCtrl.dispose();
    _mediaDomCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _ensurePolling() {
    final st = '${_agent['state'] ?? 'idle'}';
    final activeJob = st == 'queued' ||
        st == 'checking_dns' ||
        st == 'configuring_proxy' ||
        st == 'issuing_ssl' ||
        st == 'verifying_https';
    if (activeJob) {
      _pollTimer ??= Timer.periodic(const Duration(seconds: 3), (_) {
        if (mounted) _pollStatus();
      });
    } else {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  Future<void> _load() async {
    final api = context.read<AppProvider>().api;
    try {
      final res = await api.adminGetDomain();
      final cfg = (res['config'] as Map?)?.cast<String, dynamic>() ?? {};
      final ag = (res['agent'] as Map?)?.cast<String, dynamic>() ?? {};
      if (!mounted) return;
      setState(() {
        _serverIp = '${res['server_ip'] ?? '104.237.232.237'}';
        _unified = cfg['unified'] != false;
        _forceHttps = cfg['force_https'] != false;
        _sslActive = cfg['ssl_active'] == true;
        _apiDomCtrl.text = '${cfg['api_domain'] ?? ''}';
        _webDomCtrl.text = '${cfg['web_domain'] ?? ''}';
        _mediaDomCtrl.text = '${cfg['media_domain'] ?? ''}';
        _emailCtrl.text = '${cfg['ssl_email'] ?? ''}';
        _currentApiBase = '${cfg['api_base'] ?? ''}';
        _currentWebBase = '${cfg['web_base'] ?? ''}';
        _currentMediaBase = '${cfg['media_base'] ?? ''}';
        _agent = ag;
        _sslInfo = (res['ssl_info'] as Map?)?.cast<String, dynamic>() ?? _sslInfo;
        _loading = false;
        _error = null;
      });
      _ensurePolling();
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'دریافت اطلاعات دامنه و SSL ناموفق بود.';
      });
    }
  }

  Future<void> _openSecureDomain(String url) async {
    final target = url.trim().isNotEmpty ? url.trim() : _currentWebBase.trim();
    final uri = Uri.tryParse(target);
    if (uri == null || !uri.hasScheme) return;
    _redirectTimer?.cancel();
    setState(() => _redirectCountdown = 0);
    await launchUrl(
      uri,
      mode: LaunchMode.platformDefault,
      webOnlyWindowName: kIsWeb ? '_self' : null,
    );
  }

  void _startAutoRedirect() {
    if (_redirectDone) return;
    final target = _currentWebBase.trim();
    if (!target.startsWith('https://')) return;
    // Skip auto-redirect if browser is already on this exact HTTPS host
    if (kIsWeb && Uri.base.scheme == 'https') {
      final tHost = Uri.tryParse(target)?.host ?? '';
      if (tHost.isNotEmpty && Uri.base.host.toLowerCase() == tHost.toLowerCase()) {
        return;
      }
    }
    _redirectDone = true;
    _redirectTimer?.cancel();
    setState(() => _redirectCountdown = 4);
    _redirectTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_redirectCountdown <= 1) {
        t.cancel();
        _openSecureDomain(target);
      } else {
        setState(() => _redirectCountdown -= 1);
      }
    });
  }

  Future<void> _pollStatus() async {
    final app = context.read<AppProvider>();
    final wasSslActive = _sslActive;
    final prevState = '${_agent['state'] ?? ''}';
    try {
      final res = await app.api.adminDomainStatus();
      final cfg = (res['config'] as Map?)?.cast<String, dynamic>() ?? {};
      final ag = (res['agent'] as Map?)?.cast<String, dynamic>() ?? {};
      final nextSsl = cfg['ssl_active'] == true;
      final nextState = '${ag['state'] ?? ''}';
      if (!mounted) return;
      setState(() {
        _agent = ag;
        _sslActive = nextSsl;
        _currentApiBase = '${cfg['api_base'] ?? _currentApiBase}';
        _currentWebBase = '${cfg['web_base'] ?? _currentWebBase}';
        _currentMediaBase = '${cfg['media_base'] ?? _currentMediaBase}';
      });
      if (_sslActive) {
        await app.syncActiveDomain();
        // Auto-redirect straight into the new HTTPS domain right after SSL finishes issuing
        if (!wasSslActive || (prevState != 'active' && nextState == 'active')) {
          _startAutoRedirect();
        }
      }
      _ensurePolling();
    } catch (_) {
      // Ignore transient polling failures
    }
  }

  Future<void> _checkDnsAndSsl() async {
    final apiDom = _apiDomCtrl.text.trim();
    if (apiDom.isEmpty) {
      setState(() => _error = 'ابتدا دامنه اصلی را وارد کنید (مثال: app.example.com).');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
      _okMsg = null;
    });
    try {
      final res = await context.read<AppProvider>().api.adminCheckDomain({
        'unified': _unified,
        'api_domain': apiDom,
        'web_domain': _webDomCtrl.text.trim(),
        'media_domain': _mediaDomCtrl.text.trim(),
      });
      if (!mounted) return;
      final recs = (res['recommendations'] as List?)?.map((e) => '$e').toList() ?? [];
      setState(() {
        _checking = false;
        _serverIp = '${res['server_ip'] ?? _serverIp}';
        _checkResults = (res['results'] as Map?)?.cast<String, dynamic>() ?? {};
        _recommendations = recs;
        _agent = (res['agent'] as Map?)?.cast<String, dynamic>() ?? _agent;
        final allSsl = res['all_ssl_ok'] == true;
        final allDns = res['all_dns_ok'] == true;
        if (allSsl) {
          _sslActive = true;
          _okMsg = 'تمامی دامنه‌ها متصل به سرور و دارای گواهی SSL معتبر هستند.';
        } else if (allDns) {
          _okMsg = 'DNS تمامی دامنه‌ها تأیید شد! اکنون می‌توانید صدور خودکار SSL را بزنید.';
        } else {
          _okMsg = null;
        }
      });
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = 'بررسی DNS و SSL با خطا مواجه شد.';
      });
    }
  }

  Future<void> _provision() async {
    final apiDom = _apiDomCtrl.text.trim();
    if (apiDom.isEmpty) {
      setState(() => _error = 'دامنه اصلی را وارد کنید.');
      return;
    }
    setState(() {
      _provisioning = true;
      _error = null;
      _okMsg = null;
    });
    final app = context.read<AppProvider>();
    try {
      final res = await app.api.adminProvisionDomain({
        'unified': _unified,
        'api_domain': apiDom,
        'web_domain': _webDomCtrl.text.trim(),
        'media_domain': _mediaDomCtrl.text.trim(),
        'ssl_email': _emailCtrl.text.trim(),
        'force_https': _forceHttps,
      });
      final cfg = (res['config'] as Map?)?.cast<String, dynamic>() ?? {};
      final ag = (res['agent'] as Map?)?.cast<String, dynamic>() ?? {};
      if (!mounted) return;
      setState(() {
        _provisioning = false;
        _agent = ag;
        _sslActive = cfg['ssl_active'] == true;
        _currentApiBase = '${cfg['api_base'] ?? ''}';
        _currentWebBase = '${cfg['web_base'] ?? ''}';
        _currentMediaBase = '${cfg['media_base'] ?? ''}';
        _okMsg = '${res['message'] ?? 'تنظیمات دامنه ثبت شد.'}';
      });
      _ensurePolling();
      await app.syncActiveDomain();
      if (mounted) karaToast(context, 'دامنه ثبت و در کل سیستم همگام شد.');
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _provisioning = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _provisioning = false;
        _error = 'ثبت دامنه و صدور SSL ناموفق بود.';
      });
    }
  }

  Future<void> _resetToIp() async {
    final app = context.read<AppProvider>();
    try {
      final res = await app.api.adminResetDomain();
      final cfg = (res['config'] as Map?)?.cast<String, dynamic>() ?? {};
      if (!mounted) return;
      setState(() {
        _apiDomCtrl.clear();
        _webDomCtrl.clear();
        _mediaDomCtrl.clear();
        _emailCtrl.clear();
        _sslActive = false;
        _checkResults = {};
        _recommendations = [];
        _currentApiBase = '${cfg['api_base'] ?? ''}';
        _currentWebBase = '${cfg['web_base'] ?? ''}';
        _currentMediaBase = '${cfg['media_base'] ?? ''}';
        _agent = {'state': 'idle', 'step': 0, 'message': 'برگشت به IP پیش‌فرض انجام شد.'};
        _okMsg = '${res['message'] ?? 'تنظیمات بازنشانی شد.'}';
      });
    } catch (_) {
      if (mounted) karaToast(context, 'بازنشانی ناموفق بود.', error: true);
    }
  }

  void _copy(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    HapticFeedback.selectionClick();
    karaToast(context, '$label کپی شد ✓');
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final ink = c.textPrimary;
    final subInk = c.textSecondary;

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: c.primary));
    }

    final agentState = '${_agent['state'] ?? 'idle'}';
    final agentStep = int.tryParse('${_agent['step'] ?? 0}') ?? 0;
    final agentMsg = '${_agent['message'] ?? 'آماده اتصال دامنه و صدور خودکار گواهی SSL'}';

    final isBusyAgent = agentState == 'queued' ||
        agentState == 'checking_dns' ||
        agentState == 'configuring_proxy' ||
        agentState == 'issuing_ssl' ||
        agentState == 'verifying_https';
    final isErrAgent = agentState == 'error';

    final heroColor = _sslActive
        ? const Color(0xFF10B981)
        : (isBusyAgent
            ? const Color(0xFF0EA5E9)
            : (isErrAgent ? const Color(0xFFEF4444) : const Color(0xFFF59E0B)));
    final heroTitle = _sslActive
        ? 'امن با گواهی SSL و HTTPS فعال'
        : (isBusyAgent
            ? 'در حال صدور و فعال‌سازی خودکار SSL...'
            : (isErrAgent
                ? 'نیاز به بررسی در پیکربندی دامنه'
                : 'بدون گواهی SSL (روی IP سرور)'));
    final heroIcon = _sslActive
        ? Icons.verified_user_rounded
        : (isBusyAgent
            ? Icons.autorenew_rounded
            : (isErrAgent ? Icons.gpp_bad_rounded : Icons.gpp_maybe_rounded));

    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          // 1) Animated Live Status Hero Card
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (context, _) {
              final pulse = _pulseCtrl.value;
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: isDark
                        ? [
                            heroColor.withValues(alpha: 0.22),
                            c.card,
                          ]
                        : [
                            heroColor.withValues(alpha: 0.11),
                            Colors.white,
                          ],
                  ),
                  border: Border.all(
                    color: heroColor.withValues(alpha: 0.34 + pulse * 0.20),
                    width: 1.3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: heroColor.withValues(alpha: (isDark ? 0.24 : 0.14) + pulse * 0.06),
                      blurRadius: 18 + pulse * 6,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 52,
                          height: 52,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 44 + pulse * 8,
                                height: 44 + pulse * 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: heroColor.withValues(alpha: 0.15 + (1 - pulse) * 0.10),
                                ),
                              ),
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  gradient: LinearGradient(
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                    colors: [heroColor, heroColor.withValues(alpha: 0.80)],
                                  ),
                                ),
                                child: Icon(heroIcon, color: Colors.white, size: 23),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'مرکز دامنه، SSL و API',
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w700, color: heroColor),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                heroTitle,
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.8, fontWeight: FontWeight.w900, color: ink),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                agentMsg.replaceAll('✅', '').trim(),
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, height: 1.5, color: subInk),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // 5-step Animated Timeline
                    _buildTimeline(agentStep, isErrAgent, isDark, ink, subInk),
                  ],
                ),
              );
            },
          ).animate().fadeIn(duration: 300.ms).slideY(begin: -0.04, end: 0),

          const SizedBox(height: 12),

          if (_error != null) ...[
            KaraErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: 10),
          ],
          if (_okMsg != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.16 : 0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _okMsg!,
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w700, color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          // 1.5) Auto-Redirect Banner (appears right after SSL finishes issuing)
          if (_redirectCountdown > 0) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF047857), Color(0xFF10B981)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.rocket_launch_rounded, color: Colors.white, size: 22),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'انتقال خودکار به دامنه امن تا ${faFormatInt(_redirectCountdown)} ثانیه دیگر...',
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _openSecureDomain(_currentWebBase),
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: const Text('ورود فوری به اپ روی دامنه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF047857),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () {
                          _redirectTimer?.cancel();
                          setState(() => _redirectCountdown = 0);
                        },
                        child: const Text('لغو', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: Colors.white)),
                      ),
                    ],
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 240.ms).slideY(begin: -0.05, end: 0),
            const SizedBox(height: 12),
          ],

          // 1.6) Smart SSL Certificate Details & Validity Duration Card
          if (_sslActive) ...[
            _buildSslDetailsCard(c, isDark, ink, subInk),
            const SizedBox(height: 12),
          ],

          // 2) Active Endpoints Snapshot
          KaraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const KaraSectionTitle(title: 'آدرس‌های فعال فعلی', icon: Icons.hub_rounded),
                const SizedBox(height: 10),
                _endpointRow('API و سرور اپ', _currentApiBase, Icons.dns_rounded, const Color(0xFF0EA5E9), isDark, ink, subInk),
                const SizedBox(height: 7),
                _endpointRow('وب‌پریویو / پنل', _currentWebBase, Icons.language_rounded, const Color(0xFF8B5CF6), isDark, ink, subInk),
                const SizedBox(height: 7),
                _endpointRow('دانلود و استریم ویدیو', _currentMediaBase, Icons.play_circle_fill_rounded, const Color(0xFFE1306C), isDark, ink, subInk),
              ],
            ),
          ).animate(delay: 60.ms).fadeIn(duration: 280.ms).slideY(begin: 0.03, end: 0),

          const SizedBox(height: 12),

          // 3) Smart DNS A-Record Guide Box
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? c.surface : const Color(0xFFF0F9FF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.30)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0EA5E9).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(Icons.alt_route_rounded, color: Color(0xFF0EA5E9), size: 17),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'راهنمای سریع اتصال DNS دامنه',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w800, color: ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'در پنل دامنه یا کلودفلر، یک رکورد نوع A روی IP سرور زیر ثبت کنید (در کلودفلر ترجیحاً حالت DNS Only خاکستری برای صدور SSL):',
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, height: 1.6, color: subInk),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: isDark ? c.card : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0EA5E9).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('A', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w900, fontSize: 11, color: Color(0xFF0284C7))),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SelectableText(
                          _serverIp,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w800, color: ink),
                        ),
                      ),
                      IconButton(
                        tooltip: 'کپی IP سرور',
                        onPressed: () => _copy(_serverIp, 'IP سرور'),
                        icon: const Icon(Icons.copy_rounded, color: Color(0xFF0EA5E9), size: 19),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).animate(delay: 100.ms).fadeIn(duration: 280.ms).slideY(begin: 0.03, end: 0),

          const SizedBox(height: 12),

          // 4) Domain Registration & Settings Card
          KaraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const KaraSectionTitle(title: 'ثبت دامنه و گواهی SSL خودکار', icon: Icons.language_rounded),
                const SizedBox(height: 12),
                // Unified toggle
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? c.surface : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeTrackColor: const Color(0xFF0EA5E9),
                    value: _unified,
                    onChanged: (v) => setState(() => _unified = v),
                    title: Text(
                      'همه سرویس‌ها روی یک دامنه واحد',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800, color: ink),
                    ),
                    subtitle: Text(
                      _unified
                          ? 'وب، API، دانلود فایل و استریم ویدیو همگی با یک دامنه HTTPS'
                          : 'امکان تعریف ساب‌دامنه مجزا برای وب و دانلود/ویدیو',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: subInk),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _domainField(
                  controller: _apiDomCtrl,
                  label: _unified ? 'دامنه اصلی اپلیکیشن، وب و API *' : 'دامنه اصلی API و اپلیکیشن *',
                  hint: 'app.example.com',
                  icon: Icons.public_rounded,
                  color: const Color(0xFF0EA5E9),
                  c: c,
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: _unified
                      ? const SizedBox.shrink()
                      : Column(
                          children: [
                            const SizedBox(height: 10),
                            _domainField(
                              controller: _webDomCtrl,
                              label: 'دامنه وب‌پریویو / پنل وب (اختیاری)',
                              hint: 'web.example.com',
                              icon: Icons.web_rounded,
                              color: const Color(0xFF8B5CF6),
                              c: c,
                            ),
                            const SizedBox(height: 10),
                            _domainField(
                              controller: _mediaDomCtrl,
                              label: 'دامنه دانلود و استریم ویدیو / CDN (اختیاری)',
                              hint: 'media.example.com',
                              icon: Icons.cloud_download_rounded,
                              color: const Color(0xFFE1306C),
                              c: c,
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 10),
                _domainField(
                  controller: _emailCtrl,
                  label: 'ایمیل دریافت و تمدید خودکار SSL (اختیاری)',
                  hint: 'admin@example.com',
                  icon: Icons.mark_email_read_rounded,
                  color: const Color(0xFF10B981),
                  c: c,
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? c.surface : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeTrackColor: const Color(0xFF10B981),
                    value: _forceHttps,
                    onChanged: (v) => setState(() => _forceHttps = v),
                    title: Text(
                      'اجبار به HTTPS برای کل لینک‌ها و استریم',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w700, color: ink),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0EA5E9),
                    side: const BorderSide(color: Color(0xFF0EA5E9)),
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _checking ? null : _checkDnsAndSsl,
                  icon: _checking
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0EA5E9)))
                      : const Icon(Icons.radar_rounded, size: 19),
                  label: Text(
                    _checking ? 'در حال بررسی هوشمند DNS و SSL...' : 'بررسی هوشمند DNS و وضعیت SSL',
                    style: const TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800, fontSize: 12.2),
                  ),
                ),
                const SizedBox(height: 10),
                KaraGlowPayButton(
                  loading: _provisioning,
                  icon: Icons.verified_user_rounded,
                  colors: const [Color(0xFF0284C7), Color(0xFF10B981)],
                  label: _provisioning ? 'در حال ثبت و فعال‌سازی...' : 'ثبت دامنه و صدور خودکار SSL',
                  onTap: _provisioning ? null : _provision,
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton.icon(
                    onPressed: _resetToIp,
                    icon: Icon(Icons.restore_rounded, size: 16, color: subInk),
                    label: Text(
                      'بازگشت به IP پیش‌فرض سرور',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, color: subInk),
                    ),
                  ),
                ),
              ],
            ),
          ).animate(delay: 140.ms).fadeIn(duration: 280.ms).slideY(begin: 0.03, end: 0),

          // 5) Live Diagnostic Check Results
          if (_checkResults.isNotEmpty) ...[
            const SizedBox(height: 12),
            KaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const KaraSectionTitle(title: 'گزارش لحظه‌ای DNS و SSL', icon: Icons.checklist_rounded),
                  const SizedBox(height: 10),
                  for (final entry in _checkResults.entries)
                    _buildDiagnosticCard(
                      entry.key,
                      (entry.value as Map?)?.cast<String, dynamic>() ?? {},
                      isDark,
                      c,
                    ),
                  if (_recommendations.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.14 : 0.10),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.30)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('پیشنهادهای هوشمند:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800, color: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309))),
                          const SizedBox(height: 4),
                          for (final r in _recommendations)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text('• $r', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.9, height: 1.5, color: ink)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.03, end: 0),
          ],
        ],
      ),
    );
  }

  Widget _buildTimeline(int activeStep, bool isErr, bool isDark, Color ink, Color subInk) {
    const steps = <({int n, String label})>[
      (n: 1, label: 'DNS'),
      (n: 2, label: 'پروکسی'),
      (n: 3, label: 'SSL'),
      (n: 4, label: 'تست'),
      (n: 5, label: 'فعال'),
    ];
    return Row(
      children: [
        for (int i = 0; i < steps.length; i++) ...[
          Expanded(
            child: Builder(builder: (context) {
              final st = steps[i];
              final done = activeStep >= st.n && !isErr;
              final errHere = isErr && activeStep == st.n;
              final col = errHere
                  ? const Color(0xFFEF4444)
                  : (done ? const Color(0xFF10B981) : (isDark ? Colors.white24 : const Color(0xFFCBD5E1)));
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done || errHere ? col : col.withValues(alpha: 0.25),
                      border: Border.all(color: col, width: 1.2),
                    ),
                    child: Icon(
                      errHere ? Icons.close_rounded : (done ? Icons.check_rounded : Icons.circle),
                      size: done || errHere ? 14 : 6,
                      color: done || errHere ? Colors.white : subInk,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    st.label,
                    style: TextStyle(
                      fontFamily: 'Shabnam',
                      fontSize: 9.8,
                      fontWeight: done || errHere ? FontWeight.w800 : FontWeight.w600,
                      color: done || errHere ? ink : subInk,
                    ),
                  ),
                ],
              );
            }),
          ),
          if (i < steps.length - 1)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: activeStep > steps[i].n && !isErr
                      ? const Color(0xFF10B981)
                      : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _endpointRow(String title, String url, IconData icon, Color accent, bool isDark, Color ink, Color subInk) {
    final val = url.isEmpty ? 'تنظیم نشده' : url;
    final isHttps = val.startsWith('https://');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: accent, size: 17),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: subInk)),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: (isHttps ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        isHttps ? 'HTTPS' : 'HTTP',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 8.6,
                          fontWeight: FontWeight.w800,
                          color: isHttps ? const Color(0xFF10B981) : const Color(0xFFD97706),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                SelectableText(
                  val,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontFamily: 'Poppins', fontSize: 11.4, fontWeight: FontWeight.w700, color: ink),
                ),
              ],
            ),
          ),
          if (url.isNotEmpty)
            IconButton(
              onPressed: () => _copy(url, title),
              icon: Icon(Icons.copy_rounded, size: 17, color: subInk),
            ),
        ],
      ),
    );
  }

  Widget _domainField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required Color color,
    required KaraColors c,
  }) {
    return TextField(
      controller: controller,
      textDirection: TextDirection.ltr,
      keyboardType: TextInputType.url,
      style: TextStyle(fontFamily: 'Poppins', fontSize: 13.2, fontWeight: FontWeight.w700, color: c.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, color: c.textSecondary),
        hintText: hint,
        hintStyle: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: c.textSecondary.withValues(alpha: 0.6)),
        filled: true,
        fillColor: c.isDark ? c.surface : const Color(0xFFF8FAFC),
        prefixIcon: Icon(icon, color: color, size: 19),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color, width: 1.5)),
      ),
    );
  }

  Widget _buildDiagnosticCard(String domain, Map<String, dynamic> data, bool isDark, KaraColors c) {
    final dns = (data['dns'] as Map?)?.cast<String, dynamic>() ?? {};
    final ssl = (data['ssl'] as Map?)?.cast<String, dynamic>() ?? {};
    final dnsOk = dns['ok'] == true;
    final sslOk = ssl['ok'] == true;
    final daysLeft = ssl['days_left'];
    final issuer = '${ssl['issuer'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isDark ? c.surface : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(domain, textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'Poppins', fontSize: 12.6, fontWeight: FontWeight.w800, color: c.textPrimary)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              _diagChip(
                dnsOk ? 'DNS متصل' : 'DNS نامعتبر',
                dnsOk ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                icon: dnsOk ? Icons.verified_rounded : Icons.error_outline_rounded,
              ),
              _diagChip(
                sslOk
                    ? 'SSL فعال${daysLeft != null ? ' (${faFormatInt(int.tryParse('$daysLeft') ?? 0)} روز)' : ''}'
                    : 'بدون SSL',
                sslOk ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
              ),
              if (issuer.isNotEmpty) _diagChip(issuer, const Color(0xFF0EA5E9)),
            ],
          ),
          if (!dnsOk && '${dns['error'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text('${dns['error']}', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: Color(0xFFEF4444))),
          ],
        ],
      ),
    );
  }

  Widget _buildSslDetailsCard(KaraColors c, bool isDark, Color ink, Color subInk) {
    final daysLeft = int.tryParse('${_sslInfo['days_left'] ?? ''}');
    final daysTotal = (int.tryParse('${_sslInfo['days_total'] ?? 90}') ?? 90).clamp(1, 3650);
    final issuer = '${_sslInfo['issuer'] ?? "Let's Encrypt"}'.trim();
    final issuedJ = faDigits('${_sslInfo['issued_jalali'] ?? ''}'.trim());
    final expiresJ = faDigits('${_sslInfo['expires_jalali'] ?? ''}'.trim());
    final progress = daysLeft != null ? (daysLeft / daysTotal).clamp(0.0, 1.0) : 1.0;
    final statusCol = daysLeft == null
        ? const Color(0xFF10B981)
        : (daysLeft > 30
            ? const Color(0xFF10B981)
            : (daysLeft > 10 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444)));

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: statusCol.withValues(alpha: 0.34), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: statusCol.withValues(alpha: isDark ? 0.16 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: statusCol.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.security_rounded, color: statusCol, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('وضعیت و اعتبار گواهی SSL', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: ink)),
                    const SizedBox(height: 1.5),
                    Text('صادرکننده: $issuer', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: subInk)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: statusCol.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.autorenew_rounded, size: 12.5, color: statusCol),
                    const SizedBox(width: 4),
                    Text('تمدید خودکار', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: statusCol)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                daysLeft != null
                    ? '${faFormatInt(daysLeft)} روز باقی‌مانده از ${faFormatInt(daysTotal)} روز'
                    : 'گواهی SSL معتبر و فعال است',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: ink),
              ),
              const Spacer(),
              Text(
                daysLeft != null ? '${faFormatInt((progress * 100).round())}٪' : '۱۰۰٪',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w900, color: statusCol),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: c.surface,
              valueColor: AlwaysStoppedAnimation<Color>(statusCol),
            ),
          ),
          if (issuedJ.isNotEmpty || expiresJ.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (issuedJ.isNotEmpty)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('تاریخ صدور', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: subInk)),
                          const SizedBox(height: 2),
                          Text(issuedJ, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: ink)),
                        ],
                      ),
                    ),
                  ),
                if (issuedJ.isNotEmpty && expiresJ.isNotEmpty) const SizedBox(width: 8),
                if (expiresJ.isNotEmpty)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('تاریخ انقضا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: subInk)),
                          const SizedBox(height: 2),
                          Text(expiresJ, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: statusCol)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (_currentWebBase.startsWith('https://')) ...[
            const SizedBox(height: 12),
            KaraGlowPayButton(
              icon: Icons.open_in_new_rounded,
              colors: const [Color(0xFF047857), Color(0xFF10B981)],
              label: 'باز کردن اپلیکیشن روی دامنه امن (HTTPS)',
              onTap: () => _openSecureDomain(_currentWebBase),
            ),
          ],
        ],
      ),
    ).animate(delay: 40.ms).fadeIn(duration: 280.ms).slideY(begin: 0.03, end: 0);
  }

  Widget _diagChip(String label, Color color, {IconData? icon}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: color.withValues(alpha: 0.32)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12.5, color: color),
              const SizedBox(width: 4),
            ],
            Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: color)),
          ],
        ),
      );
}
