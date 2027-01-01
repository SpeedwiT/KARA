import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/app_provider.dart';
import '../services/api/kara_api_client.dart';
import '../theme/kara/kara_colors.dart';
import '../theme/kara/kara_logo.dart';
import '../widgets/kara_glass.dart';

/// The app's entrance: sign in with a phone code, a Google account or an email + password.
///
/// The layout follows the glassmorphism reference: a dark geometric backdrop, a frosted
/// panel that slides in, and the KARA mark on top of it.
class KaraLoginScreen extends StatefulWidget {
  const KaraLoginScreen({super.key});

  @override
  State<KaraLoginScreen> createState() => _KaraLoginScreenState();
}

enum _AuthMode { phone, email }

enum _Stage { credentials, otp }

class _KaraLoginScreenState extends State<KaraLoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  _AuthMode _mode = _AuthMode.phone;
  _Stage _stage = _Stage.credentials;
  bool _register = false;
  bool _loading = false;
  bool _verified = false;
  String? _error;
  int _resendSeconds = 0;
  bool _googleEnabled = true;
  bool _telegramEnabled = false;
  String _telegramBot = '';
  bool _vpnNoticeEnabled = false;
  String _vpnNoticeText = '';

  @override
  void initState() {
    super.initState();
    _loadAuthConfig();
  }

  Future<void> _loadAuthConfig() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/auth/config');
      if (!mounted) return;
      setState(() {
        _googleEnabled = res['google_enabled'] != false;
        _telegramEnabled = res['telegram_enabled'] == true;
        _telegramBot = '${res['telegram_bot_username'] ?? ''}'.trim().replaceFirst('@', '');
        _vpnNoticeEnabled = res['vpn_notice_enabled'] == true;
        _vpnNoticeText = '${res['vpn_notice_text'] ?? ''}'.trim();
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }


/// Turns a server error into a Persian sentence the customer can act on.
///
/// The server already sends Persian messages; the code in `code` says what kind of
/// problem it was, and some of them (a sign-in method that is switched off) need a
/// sentence of their own rather than the raw server text.
String _friendlyError(Object error) {
  if (error is KaraApiException) {
    switch (error.code) {
      case 'disabled':
        return 'این روش ورود الان فعال نیست. از روش دیگر استفاده کنید یا از مدیر سرور بخواهید آن را روشن کند.';
      case 'not_enabled':
        return 'این روش ورود الان فعال نیست. از روش دیگر استفاده کنید یا از مدیر سرور بخواهید آن را روشن کند.';
      case 'bad_phone':
        return 'شماره موبایل معتبر نیست.';
      case 'bad_email':
        return 'ایمیل معتبر نیست.';
      case 'bad_password':
        return 'رمز عبور درست نیست.';
      case 'email_taken':
        return 'این ایمیل قبلاً ثبت شده است. وارد شوید.';
      case 'rate_limit':
        return 'تعداد درخواست‌ها بیش از حد مجاز است. کمی بعد دوباره تلاش کنید.';
      case 'no_token':
        return 'نشست شما تمام شده است. دوباره وارد شوید.';
      case 'bad_token':
        return 'نشست شما معتبر نیست. دوباره وارد شوید.';
      case 'expired':
        return 'نشست شما منقضی شده است. دوباره وارد شوید.';
      case 'forbidden':
        return 'برای این کار باید وارد حساب خود شوید.';
      case 'network':
      case 'connection':
        return 'به سرور وصل نشدیم. اینترنت یا آدرس سرور را بررسی کنید.';
      case 'timeout':
        return 'سرور جواب نداد. کمی بعد دوباره تلاش کنید.';
    }
    final message = error.message.trim();
    if (message.isNotEmpty) return message;
    return 'خطایی رخ داد. کمی بعد دوباره تلاش کنید.';
  }
  final text = error.toString();
  if (text.contains('SocketException') || text.contains('Failed host lookup') || text.contains('ClientException')) {
    return 'به سرور وصل نشدیم. اینترنت یا آدرس سرور را بررسی کنید.';
  }
  if (text.contains('TimeoutException')) {
    return 'سرور جواب نداد. کمی بعد دوباره تلاش کنید.';
  }
  if (text.contains('No host specified') || text.contains('Invalid argument')) {
    return 'آدرس سرور تنظیم نشده است. لطفاً اپ را به‌روزرسانی کنید.';
  }
  return 'خطایی رخ داد. کمی بعد دوباره تلاش کنید.';
}

  // ---------------------------------------------------------------- phone + code

  Future<void> _sendOtp() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.length < 10) {
      setState(() => _error = 'شماره موبایل معتبر نیست');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      final res = await app.api.loginWithPhone(phone);
      if (!mounted) return;
      setState(() {
        _stage = _Stage.otp;
        _loading = false;
        _resendSeconds = 90;
      });
      _startResendTimer();
      final devCode = '${res['dev_code'] ?? ''}'.trim();
      if (devCode.length == 5) {
        _animateOtpAutoFill(devCode);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(e);
      });
    }
  }

  Future<void> _animateOtpAutoFill(String code) async {
    _otpCtrl.clear();
    for (var i = 1; i <= code.length; i++) {
      await Future.delayed(const Duration(milliseconds: 90));
      if (!mounted || _stage != _Stage.otp) return;
      _otpCtrl.text = code.substring(0, i);
    }
  }

  void _startResendTimer() async {
    while (_resendSeconds > 0 && mounted) {
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) setState(() => _resendSeconds--);
    }
  }

  Future<void> _routeAfterUserLogin(AppProvider app) async {
    try {
      final adm = await app.api.post('/api/admin/login-by-email', {});
      final admToken = '${adm['token'] ?? adm['access_token'] ?? ''}'.trim();
      if (adm['ok'] == true && adm['is_admin'] == true && admToken.isNotEmpty) {
        await app.setAdminSession(admToken);
        await app.setIsAdmin(true);
        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/admin');
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/home');
  }

  Future<void> _verifyOtp(String otp) async {
    if (otp.length < 5) return;
    final phone = _phoneCtrl.text.trim();
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      final result = await app.api.verifyOtp(phone, otp);
      final token = result['token'] as String? ?? result['access_token'] as String? ?? '';
      if (token.isEmpty) throw Exception('خطا در دریافت توکن');
      await app.setToken(token, phone);
      if (!mounted) return;
      setState(() {
        _verified = true;
        _loading = false;
      });
      await Future.delayed(const Duration(milliseconds: 1200));
      if (!mounted) return;
      await _routeAfterUserLogin(app);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(e);
        _otpCtrl.clear();
      });
    }
  }

  // ---------------------------------------------------------------- email + password

  Future<void> _submitEmail() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    final password = _passwordCtrl.text.trim();
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'ایمیل و رمز عبور را وارد کنید.');
      return;
    }
    if (_register && password.length < 8) {
      setState(() => _error = 'رمز عبور باید حداقل ۸ کاراکتر باشد.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      if (_register) {
        final pre = await app.api.post('/api/auth/email/register/send-code', {
          'email': email,
          'password': password,
          'name': _nameCtrl.text.trim(),
        });
        if (pre['requires_code'] == true) {
          if (!mounted) return;
          setState(() => _loading = false);
          final verifiedToken = await showModalBottomSheet<String>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => _EmailVerifyRegisterSheet(
              email: email,
              password: password,
              name: _nameCtrl.text.trim(),
            ),
          );
          if (verifiedToken != null && verifiedToken.isNotEmpty) {
            await app.setToken(verifiedToken, email);
            if (!mounted) return;
            await _routeAfterUserLogin(app);
          }
          return;
        }
      }
      final result = _register
          ? await app.api.registerWithEmail(
              email: email,
              password: password,
              name: _nameCtrl.text.trim(),
            )
          : await app.api.loginWithEmail(email: email, password: password);
      final token = result['token'] as String? ?? result['access_token'] as String? ?? '';
      if (token.isEmpty) throw Exception('خطا در دریافت توکن ورود.');
      await app.setToken(token, email);
      if (!mounted) return;
      await _routeAfterUserLogin(app);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(e);
      });
    }
  }

  // ---------------------------------------------------------------- guest

  Future<void> _guestSignIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      final result = await app.api.loginAsGuest();
      final token = result['token'] as String? ?? '';
      if (token.isEmpty) throw Exception('توکن ورود دریافت نشد.');
      await app.setGuest(token);
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/home');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(e);
      });
    }
  }

  // ---------------------------------------------------------------- google

  Future<void> _googleSignIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      // google_sign_in 6.x: on Android the client id comes from the native
      // config (google-services.json → default_web_client_id). A value passed
      // with --dart-define=GOOGLE_SERVER_CLIENT_ID=... overrides it, which is
      // handy for staging builds that use a different OAuth client.
      const override = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
      String? adminCid;
      bool googleEnabled = true;
      Object? cfgErr;
      try {
        final cfg = await app.api.get('/api/auth/google/config');
        googleEnabled = cfg['enabled'] != false;
        final cid = '${cfg['client_id'] ?? ''}'.trim();
        if (cid.isNotEmpty) adminCid = cid;
      } catch (e) {
        cfgErr = e;
      }
      if (cfgErr != null && override.isEmpty) {
        setState(() {
          _loading = false;
          _error = 'خطا در دریافت تنظیمات ورود با گوگل از سرور. اتصال اینترنت یا دامنه HTTPS را بررسی کنید.';
        });
        return;
      }
      if (!googleEnabled) {
        setState(() {
          _loading = false;
          _error = 'ورود با گوگل در حال حاضر در پنل مدیریت غیرفعال است.';
        });
        return;
      }
      final effectiveCid = override.isNotEmpty ? override : adminCid;
      if (kIsWeb && (effectiveCid == null || effectiveCid.isEmpty)) {
        setState(() {
          _loading = false;
          _error = 'شناسه Google Web Client ID در پنل ادمین تنظیم نشده است.';
        });
        return;
      }
      if (kIsWeb) {
        final base = app.api.baseUrl.replaceAll(RegExp(r'/+$'), '');
        await launchUrl(
          Uri.parse('$base/api/auth/google/login'),
          mode: LaunchMode.platformDefault,
          webOnlyWindowName: '_self',
        );
        return;
      }
      final google = GoogleSignIn(
        scopes: <String>['email', 'profile'],
        clientId: kIsWeb ? effectiveCid : null,
        serverClientId: kIsWeb ? null : effectiveCid,
      );
      GoogleSignInAccount? account;
      try {
        account = await google.signIn();
        if (account == null && !kIsWeb) {
          account = await google.signInSilently();
        }
      } catch (e) {
        final raw = e.toString();
        final low = raw.toLowerCase();
        if (!kIsWeb && (low.contains('sign_in_failed') || low.contains('apiexception: 10') || low.contains('developer_error') || low.contains('sha-1') || low.contains('12500') || low.contains('invalid_client'))) {
          await _googleBrowserSignIn(app);
          return;
        }
        if (raw.contains('Null check') || raw.contains('gsi') || raw.contains('google.accounts')) {
          throw Exception(
            'اسکریپت ورود گوگل بارگذاری نشده است. اتصال اینترنت را بررسی کنید و یک‌بار صفحه را رفرش نمایید.',
          );
        }
        throw Exception(_googleErrorText(e is Exception ? e : Exception(raw)));
      }
      if (account == null) {
        setState(() {
          _loading = false;
          _error = 'ورود با گوگل انجام نشد. دوباره تلاش کنید.';
        });
        return;
      }
      final auth = await account.authentication;
      final idToken = auth.idToken ?? '';
      // On Flutter Web google_sign_in often returns null idToken while providing
      // verified account.id + email + accessToken. Send both cleanly to backend.
      final result = await app.api.loginWithGoogle(
        idToken: idToken,
        subject: account.id,
        email: account.email,
        name: account.displayName,
        photoUrl: account.photoUrl,
      );
      final token = result['token'] as String? ?? result['access_token'] as String? ?? '';
      if (token.isEmpty) throw Exception('خطا در دریافت توکن ورود.');
      final user = result['user'];
      final phone = (user is Map && user['phone'] != null)
          ? '${user['phone']}'
          : account.email;
      await app.setToken(token, phone);
      if (!mounted) return;
      await _routeAfterUserLogin(app);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is KaraApiException
            ? e.message
            : e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  /// Fallback for Android when native GoogleSignIn hits SHA-1 / missing google-services.json:
  /// opens the server's verified OAuth2 flow in the system browser and polls one-time state.
  Future<void> _googleBrowserSignIn(AppProvider app) async {
    final base = app.api.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final rnd = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final state = 'app_${rnd}_${hashCode.abs().toRadixString(36)}';
    final loginUrl = Uri.parse('$base/api/auth/google/login?app_state=${Uri.encodeComponent(state)}');
    final launched = await launchUrl(loginUrl, mode: LaunchMode.externalApplication);
    if (!launched) {
      throw Exception('امکان باز کردن مرورگر برای ورود با گوگل وجود ندارد.');
    }
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = 'مرورگر برای انتخاب حساب گوگل باز شد؛ پس از تأیید، به اپ برگردید تا ورود خودکار انجام شود.';
    });
    for (int i = 0; i < 60; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
      try {
        final res = await app.api.get('/api/auth/google/poll?state=${Uri.encodeComponent(state)}');
        if (res['ready'] == true) {
          final tok = '${res['token'] ?? ''}'.trim();
          if (tok.isNotEmpty) {
            final phone = '${res['phone'] ?? ''}'.trim();
            await app.setToken(tok, phone);
            if (!mounted) return;
            setState(() => _error = null);
            await _routeAfterUserLogin(app);
            return;
          }
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = 'زمان انتظار برای تأیید گوگل به پایان رسید. دوباره تلاش کنید.';
    });
  }

  Future<void> _telegramSignIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      final base = app.api.baseUrl.replaceAll(RegExp(r'/+$'), '');
      final loginUrl = Uri.parse('$base/api/auth/telegram/login');
      await launchUrl(
        loginUrl,
        mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
        webOnlyWindowName: kIsWeb ? '_self' : null,
      );
      if (mounted && !kIsWeb) {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'باز کردن صفحه ورود رسمی تلگرام ناموفق بود. اتصال اینترنت خود را بررسی کنید.';
      });
    }
  }

  /// Turns the platform errors of google_sign_in into readable Persian text.
  String _googleErrorText(Exception e) {
    final text = e.toString();
    final low = text.toLowerCase();
    if (low.contains('popup_closed') || low.contains('canceled') || low.contains('cancel')) {
      return 'پنجره ورود گوگل بسته یا لغو شد.';
    }
    if (low.contains('access_denied')) {
      return 'دسترسی به حساب گوگل رد شد. در Google Cloud مطمئن شوید اپ روی حالت Published و External است.';
    }
    if (low.contains('org_internal')) {
      return 'اپ در Google Cloud روی حالت Internal است؛ آن را به External تغییر دهید.';
    }
    if (low.contains('origin_mismatch') || low.contains('redirect_uri_mismatch')) {
      return 'دامنه https://api.kara.hyperamlak.com در Authorized JavaScript origins ثبت نشده است.';
    }
    if (low.contains('people api') || low.contains('service_disabled')) {
      return 'سرویس People API در پروژه Google Cloud شما فعال نیست.';
    }
    if (low.contains('invalid_client')) {
      return 'شناسه Google Web Client ID نامعتبر است.';
    }
    if (low.contains('network_error') || low.contains('failed host lookup')) {
      return 'اتصال اینترنت برقرار نشد. وضعیت اینترنت خود را بررسی کنید.';
    }
    if (low.contains('sign_in_failed')) {
      return 'ورود با گوگل ناموفق بود. تنظیمات SHA-1 برنامه را بررسی کنید.';
    }
    if (low.contains('no') && low.contains('client')) {
      return 'ورود با گوگل روی این ساخت تنظیم نشده است. از ایمیل یا شماره موبایل وارد شوید.';
    }
    final shortErr = text.replaceFirst('Exception: ', '').trim();
    return 'ورود با گوگل ناموفق بود (${shortErr.length > 90 ? '${shortErr.substring(0, 90)}…' : shortErr}).';
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;

    return Scaffold(
      backgroundColor: c.bg,
      body: KaraGeoBackground(
        animate: false,
        child: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 64, 20, 28),
                child: Column(
                  children: [
                    const KaraLogo(size: 86)
                        .animate()
                        .scale(
                          begin: const Offset(0.88, 0.88),
                          end: const Offset(1, 1),
                          duration: 380.ms,
                          curve: Curves.easeOutCubic,
                        )
                        .fadeIn(duration: 300.ms),
                    const SizedBox(height: 14),
                    Text(
                      'کارا',
                      style: TextStyle(
                        fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'سوپر اپلیکیشن کارا',
                      style: TextStyle(
                        fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                        fontSize: 12.5,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 26),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: child,
                      ),
                      child: _verified
                          ? _VerifiedSheet(
                              key: const ValueKey('verified'),
                              message: 'شماره شما با موفقیت تأیید شد.',
                            )
                          : _stage == _Stage.otp
                          ? _OtpPanel(
                              key: const ValueKey('otp'),
                              ctrl: _otpCtrl,
                              loading: _loading,
                              error: _error,
                              phone: _phoneCtrl.text.trim(),
                              resendSeconds: _resendSeconds,
                              onComplete: _verifyOtp,
                              onResend: () {
                                _otpCtrl.clear();
                                _sendOtp();
                              },
                              onBack: () => setState(() {
                                _stage = _Stage.credentials;
                                _error = null;
                              }),
                            )
                          : _CredentialsPanel(
                              key: const ValueKey('credentials'),
                              mode: _mode,
                              register: _register,
                              phoneCtrl: _phoneCtrl,
                              emailCtrl: _emailCtrl,
                              passwordCtrl: _passwordCtrl,
                              nameCtrl: _nameCtrl,
                              loading: _loading,
                              error: _error,
                              onModeChanged: (m) {
                                if (_mode == m) return;
                                setState(() {
                                  _mode = m;
                                  _error = null;
                                });
                              },
                              onToggleRegister: () => setState(() {
                                _register = !_register;
                                _error = null;
                              }),
                              onSendOtp: _sendOtp,
                              onSubmitEmail: _submitEmail,
                              onGoogle: _googleSignIn,
                              onTelegram: _telegramEnabled ? _telegramSignIn : null,
                              showGoogle: _googleEnabled,
                              vpnNotice: (_vpnNoticeEnabled && _vpnNoticeText.isNotEmpty) ? _vpnNoticeText : null,
                              onGuest: _guestSignIn,
                            ),
                    ),
                  ],
                ),
              ),
              // Placed AFTER SingleChildScrollView so taps are never swallowed by the scroll view.
              PositionedDirectional(
                top: 8,
                end: 14,
                child: _ThemeToggle(
                  isDark: isDark,
                  onTap: () => context.read<AppProvider>().toggleTheme(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The sun/moon switch in the top corner of the login screen.
class _ThemeToggle extends StatelessWidget {
  final bool isDark;
  final VoidCallback onTap;

  const _ThemeToggle({required this.isDark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.white,
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.16)
                : const Color(0xFFCBD5E1),
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            key: ValueKey(isDark),
            size: 19,
            color: isDark ? const Color(0xFFFFB800) : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }
}

/// The frosted sign-in panel: the mode switch, the fields and the actions.
class _CredentialsPanel extends StatelessWidget {
  final _AuthMode mode;
  final bool register;
  final TextEditingController phoneCtrl;
  final TextEditingController emailCtrl;
  final TextEditingController passwordCtrl;
  final TextEditingController nameCtrl;
  final bool loading;
  final String? error;
  final ValueChanged<_AuthMode> onModeChanged;
  final VoidCallback onToggleRegister;
  final VoidCallback onSendOtp;
  final VoidCallback onSubmitEmail;
  final VoidCallback onGoogle;
  final VoidCallback? onTelegram;
  final bool showGoogle;
  final String? vpnNotice;
  final VoidCallback onGuest;

  const _CredentialsPanel({
    super.key,
    required this.mode,
    required this.register,
    required this.phoneCtrl,
    required this.emailCtrl,
    required this.passwordCtrl,
    required this.nameCtrl,
    required this.loading,
    this.error,
    required this.onModeChanged,
    required this.onToggleRegister,
    required this.onSendOtp,
    required this.onSubmitEmail,
    required this.onGoogle,
    this.onTelegram,
    this.showGoogle = true,
    this.vpnNotice,
    required this.onGuest,
  });

  @override
  Widget build(BuildContext context) {
    return KaraGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ModeSwitch(mode: mode, onChanged: onModeChanged),
          const SizedBox(height: 20),
          if (mode == _AuthMode.phone) ...[
            const KaraGreetingBlock(
              title: 'خوش آمدید!',
              subtitle: 'شماره موبایل خود را وارد کنید تا کد تأیید برایتان ارسال شود.',
            ),
            const SizedBox(height: 20),
            KaraGlassField(
              controller: phoneCtrl,
              hint: '09xxxxxxxxx',
              label: 'شماره موبایل',
              icon: Icons.phone_iphone_rounded,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              action: TextInputAction.done,
              onSubmitted: (_) => onSendOtp(),
            ),
            const SizedBox(height: 14),
            KaraGlassButton(
              label: 'دریافت کد تأیید',
              icon: Icons.sms_rounded,
              loading: loading,
              onTap: onSendOtp,
            ),
          ] else ...[
            const KaraGreetingBlock(
              title: 'خوش آمدید!',
              subtitle: 'با ایمیل و رمز عبور وارد شوید، یا حساب تازه‌ای بسازید.',
            ),
            const SizedBox(height: 20),
            if (register) ...[
              KaraGlassField(
                controller: nameCtrl,
                hint: 'نام و نام خانوادگی',
                label: 'نام',
                icon: Icons.badge_outlined,
                action: TextInputAction.next,
              ),
              const SizedBox(height: 14),
            ],
            KaraGlassField(
              controller: emailCtrl,
              hint: 'you@example.com',
              label: 'ایمیل',
              icon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
              action: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            KaraGlassField(
              controller: passwordCtrl,
              hint: 'رمز عبور',
              label: 'رمز عبور',
              icon: Icons.lock_outline_rounded,
              obscure: true,
              action: TextInputAction.done,
              onSubmitted: (_) => onSubmitEmail(),
            ),
            if (!register) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => _ForgotPasswordSheet(initialEmail: emailCtrl.text.trim()),
                    );
                  },
                  icon: const Icon(Icons.lock_reset_rounded, size: 15, color: Color(0xFF818CF8)),
                  label: const Text(
                    'فراموشی رمز عبور؟',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800, color: Color(0xFF818CF8)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            KaraGlassButton(
              label: register ? 'ساخت حساب کاربری' : 'ورود',
              icon: register ? Icons.person_add_alt_1_rounded : Icons.login_rounded,
              loading: loading,
              onTap: onSubmitEmail,
            ),
            const SizedBox(height: 12),
            _LinkLine(
              text: register ? 'قبلاً حساب ساخته‌اید؟' : 'حساب کاربری ندارید؟',
              action: register ? 'وارد شوید' : 'ثبت‌نام کنید',
              onTap: onToggleRegister,
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 14),
            _ErrorLine(message: error!),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.10), height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'یا',
                  style: TextStyle(
                    fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                ),
              ),
              Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.10), height: 1)),
            ],
          ),
          const SizedBox(height: 18),
          if (vpnNotice != null && vpnNotice!.isNotEmpty) ...[
            Builder(builder: (ctx) {
              final dark = Theme.of(ctx).brightness == Brightness.dark;
              return Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: dark
                        ? [const Color(0xFF451A03).withValues(alpha: 0.65), const Color(0xFF78350F).withValues(alpha: 0.35)]
                        : [const Color(0xFFFFFBEB), const Color(0xFFFEF3C7)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: dark ? 0.50 : 0.45),
                    width: 1.15,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withValues(alpha: dark ? 0.16 : 0.12),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    Container(
                      width: 4,
                      height: 52,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: dark ? 0.24 : 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.vpn_lock_rounded, color: Color(0xFFD97706), size: 17)
                          .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                          .scale(begin: const Offset(0.92, 0.92), end: const Offset(1.08, 1.08), duration: 1100.ms, curve: Curves.easeInOut),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          vpnNotice!,
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 10.6,
                            fontWeight: FontWeight.w800,
                            color: dark ? const Color(0xFFFDE68A) : const Color(0xFF78350F),
                            height: 1.45,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(left: 9, right: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(alpha: dark ? 0.30 : 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'VPN',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 8.8,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFB45309),
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              )
                  .animate()
                  .fadeIn(duration: 280.ms)
                  .slideY(begin: 0.08, end: 0)
                  .animate(onPlay: (ctrl) => ctrl.repeat(period: 4200.ms))
                  .shimmer(duration: 1300.ms, color: const Color(0xFFF59E0B).withValues(alpha: 0.18));
            }),
            const SizedBox(height: 10),
          ],
          if (showGoogle && onTelegram != null)
            Row(
              children: [
                Expanded(child: _GoogleButton(onTap: loading ? null : onGoogle, compact: true)),
                const SizedBox(width: 9),
                Expanded(child: _TelegramButton(onTap: loading ? null : onTelegram, compact: true)),
              ],
            )
          else if (showGoogle)
            _GoogleButton(onTap: loading ? null : onGoogle)
          else if (onTelegram != null)
            _TelegramButton(onTap: loading ? null : onTelegram),
          const SizedBox(height: 8),
          _GuestButton(onTap: loading ? null : onGuest),
        ],
      ),
    );
  }
}

/// "Continue without an account" — the visitor can look around before deciding to
/// sign in, and the parts that need an account ask for it when they are reached.
class _GuestButton extends StatelessWidget {
  final VoidCallback? onTap;

  const _GuestButton({this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          'ورود به‌عنوان مهمان',
          style: TextStyle(
            fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white70 : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }
}

/// The phone-code / email switch at the top of the panel.
class _ModeSwitch extends StatelessWidget {
  final _AuthMode mode;
  final ValueChanged<_AuthMode> onChanged;

  const _ModeSwitch({required this.mode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.26)
            : const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFCBD5E1),
        ),
      ),
      child: Row(
        children: [
          _Segment(
            label: 'شماره موبایل',
            icon: Icons.phone_iphone_rounded,
            active: mode == _AuthMode.phone,
            onTap: () => onChanged(_AuthMode.phone),
          ),
          _Segment(
            label: 'ایمیل',
            icon: Icons.alternate_email_rounded,
            active: mode == _AuthMode.email,
            onTap: () => onChanged(_AuthMode.email),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _Segment({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inactiveColor = isDark ? Colors.white.withValues(alpha: 0.65) : const Color(0xFF475569);
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: active
                  ? const LinearGradient(
                      colors: [Color(0xFFFF8A3D), Color(0xFFFF6B00)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    )
                  : null,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: active ? Colors.white : inactiveColor,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: active ? Colors.white : inactiveColor,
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

/// The "your code is on its way" panel — the glass sheet from the second reference.
class _OtpPanel extends StatelessWidget {
  final TextEditingController ctrl;
  final bool loading;
  final String? error;
  final String phone;
  final int resendSeconds;
  final ValueChanged<String> onComplete;
  final VoidCallback onResend;
  final VoidCallback onBack;

  const _OtpPanel({
    super.key,
    required this.ctrl,
    required this.loading,
    this.error,
    required this.phone,
    required this.resendSeconds,
    required this.onComplete,
    required this.onResend,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final subInk = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final lineCol = isDark ? Colors.white.withValues(alpha: 0.16) : const Color(0xFFCBD5E1);
    final boxFill = isDark ? Colors.black.withValues(alpha: 0.30) : const Color(0xFFF8FAFC);

    return KaraGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: GestureDetector(
              onTap: onBack,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: boxFill,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: lineCol),
                ),
                child: Icon(Icons.arrow_forward_rounded, color: subInk, size: 19),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'کد تأیید',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Shabnam',
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'کد ۵ رقمی ارسال‌شده به $phone را وارد کنید',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Shabnam',
              fontSize: 12,
              color: subInk,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 22),
          Theme(
            data: Theme.of(context).copyWith(
              inputDecorationTheme: const InputDecorationTheme(
                filled: false,
                fillColor: Colors.transparent,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: PinCodeTextField(
                controller: ctrl,
                length: 5,
                appContext: context,
                autoFocus: true,
                enableActiveFill: true,
                animationType: AnimationType.scale,
                animationDuration: const Duration(milliseconds: 140),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                pinTheme: PinTheme(
                  shape: PinCodeFieldShape.box,
                  borderRadius: BorderRadius.circular(14),
                  borderWidth: 1.4,
                  fieldHeight: 58,
                  fieldWidth: 52,
                  activeColor: const Color(0xFFFF6B00),
                  inactiveColor: lineCol,
                  selectedColor: const Color(0xFFFF6B00),
                  activeFillColor: const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.16 : 0.10),
                  inactiveFillColor: boxFill,
                  selectedFillColor: const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.12 : 0.08),
                ),
                textStyle: TextStyle(
                  fontFamily: 'Poppins',
                  fontFamilyFallback: const ['Shabnam'],
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
                onChanged: (_) {},
                onCompleted: onComplete,
              ),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 14),
            _ErrorLine(message: error!),
          ],
          const SizedBox(height: 18),
          if (loading)
            const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(color: Color(0xFFFF6B00), strokeWidth: 2.4),
              ),
            )
          else if (resendSeconds > 0)
            Center(
              child: Text(
                'ارسال مجدد تا $resendSeconds ثانیه',
                style: TextStyle(
                  fontFamily: 'Shabnam',
                  fontSize: 12,
                  color: subInk,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            Center(
              child: GestureDetector(
                onTap: onResend,
                child: const Text(
                  'ارسال مجدد کد',
                  style: TextStyle(
                    fontFamily: 'Shabnam',
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFFF6B00),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The "verified" sheet: a green check inside a glowing rounded square.
class _VerifiedSheet extends StatelessWidget {
  final String message;

  const _VerifiedSheet({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return KaraGlass(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: const Color(0xFF0E3B2A),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: 0.45),
                  blurRadius: 26,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 36),
          )
              .animate()
              .scale(
                begin: const Offset(0.4, 0.4),
                end: const Offset(1, 1),
                duration: 500.ms,
                curve: Curves.easeOutBack,
              ),
          const SizedBox(height: 20),
          const Text(
            'با موفقیت تأیید شد',
            style: TextStyle(
              fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
              fontSize: 12.5,
              height: 1.8,
              color: Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }
}

class _TelegramButton extends StatelessWidget {
  final VoidCallback? onTap;
  final bool compact;
  const _TelegramButton({this.onTap, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 46,
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark
                ? const Color(0xFF2AABEE).withValues(alpha: 0.38)
                : const Color(0xFFBAE6FD),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF37AEE2), Color(0xFF1E96C8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(Icons.send_rounded, size: 13, color: Colors.white),
              ),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  compact ? 'تلگرام' : 'ورود با تلگرام',
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontFamilyFallback: const ['Shabnam'],
                    fontSize: 12.6,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  final VoidCallback? onTap;
  final bool compact;
  const _GoogleButton({this.onTap, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 46,
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : const Color(0xFFCBD5E1),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: const Color(0xFFDB4437).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(Icons.g_mobiledata_rounded, size: 22, color: Color(0xFFDB4437)),
              ),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  compact ? 'گوگل' : 'ورود با گوگل',
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontFamilyFallback: const ['Shabnam'],
                    fontSize: 12.6,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinkLine extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onTap;

  const _LinkLine({required this.text, required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
              fontSize: 12.5,
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF94A3B8)
                  : const Color(0xFF475569),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            action,
            style: const TextStyle(
              fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFFFF6B00),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  final String message;
  const _ErrorLine({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.32)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, size: 17, color: Color(0xFFF87171)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                fontSize: 12,
                color: Color(0xFFFCA5A5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ForgotPasswordSheet extends StatefulWidget {
  final String initialEmail;
  const _ForgotPasswordSheet({this.initialEmail = ''});

  @override
  State<_ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<_ForgotPasswordSheet> {
  late final TextEditingController _emailCtrl;
  final _codeCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  int _step = 0; // 0: request code, 1: enter code + new password
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'لطفاً یک ایمیل معتبر وارد کنید.');
      return;
    }
    setState(() { _loading = true; _error = null; _info = null; });
    try {
      final res = await context.read<AppProvider>().api.post('/api/auth/email/forgot', {'email': email});
      if (!mounted) return;
      setState(() {
        _step = 1;
        _info = '${res['message'] ?? 'کد ۶ رقمی به ایمیل شما ارسال شد.'}';
      });
    } on KaraApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'خطا در ارسال ایمیل بازیابی.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    final code = _codeCtrl.text.trim();
    final pass = _passCtrl.text;
    if (code.length != 6) {
      setState(() => _error = 'کد تأیید باید ۶ رقم باشد.');
      return;
    }
    if (pass.length < 8) {
      setState(() => _error = 'رمز عبور جدید باید حداقل ۸ کاراکتر باشد.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final res = await context.read<AppProvider>().api.post('/api/auth/email/reset', {
        'email': email,
        'code': code,
        'new_password': pass,
      });
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF059669),
          content: Text(
            '${res['message'] ?? 'رمز عبور با موفقیت تغییر یافت.'}',
            style: const TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800),
          ),
        ),
      );
    } on KaraApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'خطا در تغییر رمز عبور.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final sheetBg = isDark ? const Color(0xFF0B1120) : Colors.white;
    final innerBg = isDark ? const Color(0xFF131C31) : const Color(0xFFF8FAFC);
    final lineCol = isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0);
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final subInk = isDark ? Colors.white.withValues(alpha: 0.64) : const Color(0xFF64748B);
    const accent = Color(0xFF4F46E5);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(context).viewInsets.bottom + 24),
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: lineCol, width: 1.2)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.12),
              blurRadius: 28,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(color: accent.withValues(alpha: 0.30), blurRadius: 12, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: const Icon(Icons.lock_reset_rounded, color: Colors.white, size: 23),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'بازیابی رمز عبور ایمیلی',
                          style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 15, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'دریافت کد تأیید ۶ رقمی و تنظیم رمز عبور جدید',
                          style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.6, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: innerBg,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: lineCol),
                      ),
                      child: Icon(Icons.close_rounded, color: subInk, size: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 2-Step Visual Indicator
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: innerBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: lineCol),
                ),
                child: Row(
                  children: [
                    for (final st in const [(0, '۱. ارسال کد ایمیل', Icons.mark_email_read_rounded), (1, '۲. ثبت رمز جدید', Icons.password_rounded)])
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                          decoration: BoxDecoration(
                            color: _step == st.$1
                                ? (isDark ? accent.withValues(alpha: 0.25) : Colors.white)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: _step == st.$1
                                ? Border.all(color: accent.withValues(alpha: isDark ? 0.55 : 0.35))
                                : null,
                            boxShadow: _step == st.$1 && !isDark
                                ? [BoxShadow(color: accent.withValues(alpha: 0.10), blurRadius: 8, offset: const Offset(0, 2))]
                                : const [],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _step > st.$1 ? Icons.check_circle_rounded : st.$3,
                                size: 15,
                                color: _step > st.$1
                                    ? const Color(0xFF10B981)
                                    : (_step == st.$1 ? accent : subInk),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  st.$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    fontSize: 10.6,
                                    fontWeight: _step == st.$1 ? FontWeight.w900 : FontWeight.w700,
                                    color: _step == st.$1 ? ink : subInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Email Field
              TextField(
                controller: _emailCtrl,
                enabled: _step == 0,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.emailAddress,
                style: TextStyle(fontFamily: 'Poppins', color: ink, fontSize: 13.2, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  labelText: 'آدرس ایمیل حساب',
                  hintText: 'you@example.com',
                  hintStyle: TextStyle(fontFamily: 'Poppins', color: subInk.withValues(alpha: 0.65), fontSize: 12),
                  labelStyle: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 11.4, fontWeight: FontWeight.w700),
                  prefixIcon: const Icon(Icons.alternate_email_rounded, color: accent, size: 19),
                  filled: true,
                  fillColor: innerBg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: lineCol)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: lineCol)),
                  disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: lineCol)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: accent, width: 1.5)),
                ),
              ),

              if (_step == 1) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _loading ? null : () => setState(() { _step = 0; _error = null; }),
                    icon: const Icon(Icons.edit_rounded, size: 14),
                    label: const Text('ویرایش آدرس ایمیل', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800)),
                    style: TextButton.styleFrom(foregroundColor: accent, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2)),
                  ),
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: _codeCtrl,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  style: TextStyle(fontFamily: 'Poppins', color: ink, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 8),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: 'کد تأیید ۶ رقمی',
                    hintText: '• • • • • •',
                    labelStyle: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 11.4, fontWeight: FontWeight.w700),
                    filled: true,
                    fillColor: innerBg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: lineCol)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: lineCol)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: accent, width: 1.5)),
                  ),
                ),
                const SizedBox(height: 11),
                TextField(
                  controller: _passCtrl,
                  obscureText: _obscure,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontFamily: 'Poppins', color: ink, fontSize: 13.2, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    labelText: 'رمز عبور جدید (حداقل ۸ کاراکتر، حرف و عدد)',
                    labelStyle: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 11.2, fontWeight: FontWeight.w700),
                    prefixIcon: const Icon(Icons.lock_outline_rounded, color: accent, size: 19),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded, color: subInk, size: 19),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                    filled: true,
                    fillColor: innerBg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: lineCol)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: lineCol)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: accent, width: 1.5)),
                  ),
                ),
              ],

              if (_info != null) ...[
                const SizedBox(height: 11),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.40)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _info!,
                          style: TextStyle(fontFamily: 'Shabnam', color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857), fontSize: 11.2, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 11),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.16 : 0.09),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.40)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(fontFamily: 'Shabnam', color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C), fontSize: 11.2, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(color: accent.withValues(alpha: 0.30), blurRadius: 14, offset: const Offset(0, 5)),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: _loading ? null : (_step == 0 ? _sendCode : _resetPassword),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13.5, horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_loading)
                            const SizedBox(width: 19, height: 19, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                          else
                            Icon(_step == 0 ? Icons.send_rounded : Icons.check_circle_rounded, color: Colors.white, size: 19),
                          const SizedBox(width: 8),
                          Text(
                            _loading
                                ? 'لطفاً صبر کنید...'
                                : (_step == 0 ? 'ارسال کد بازیابی به ایمیل' : 'تأیید کد و ثبت رمز جدید'),
                            style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_step == 1) ...[
                const SizedBox(height: 8),
                Center(
                  child: TextButton.icon(
                    onPressed: _loading ? null : _sendCode,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('ارسال مجدد کد تأیید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800)),
                    style: TextButton.styleFrom(foregroundColor: accent),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EmailVerifyRegisterSheet extends StatefulWidget {
  final String email;
  final String password;
  final String name;

  const _EmailVerifyRegisterSheet({
    required this.email,
    required this.password,
    required this.name,
  });

  @override
  State<_EmailVerifyRegisterSheet> createState() => _EmailVerifyRegisterSheetState();
}

class _EmailVerifyRegisterSheetState extends State<_EmailVerifyRegisterSheet> {
  final _codeCtrl = TextEditingController();
  bool _loading = false;
  bool _resending = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _codeCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'لطفاً کد ۶ رقمی ارسال‌شده به ایمیل را وارد کنید.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final res = await context.read<AppProvider>().api.post('/api/auth/email/register/verify', {
        'email': widget.email,
        'password': widget.password,
        'name': widget.name,
        'code': code,
      });
      final token = '${res['token'] ?? ''}';
      if (token.isEmpty) throw Exception('خطا در دریافت توکن');
      if (!mounted) return;
      Navigator.pop(context, token);
    } on KaraApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'خطا در تأیید کد ثبت‌نام.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    setState(() { _resending = true; _error = null; _info = null; });
    try {
      final res = await context.read<AppProvider>().api.post('/api/auth/email/register/send-code', {
        'email': widget.email,
        'password': widget.password,
        'name': widget.name,
      });
      if (mounted) setState(() => _info = '${res['message'] ?? 'کد جدید ارسال شد.'}');
    } on KaraApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'خطا در ارسال مجدد کد.');
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(context).viewInsets.bottom + 24),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFEC4899)]),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.mark_email_read_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('تأیید ایمیل و تکمیل ثبت‌نام', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
                      Text(widget.email, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(fontFamily: 'Poppins', color: Colors.white60, fontSize: 10.6)),
                    ],
                  ),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: Colors.white60)),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'کد تأیید ۶ رقمی به ایمیل شما ارسال شد. لطفاً آن را برای ساخت و فعال‌سازی حساب کارا وارد کنید:',
              style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.78), fontSize: 11.4, height: 1.6),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _codeCtrl,
              autofocus: true,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 10),
              decoration: InputDecoration(
                counterText: '',
                hintText: '------',
                hintStyle: const TextStyle(color: Colors.white24, letterSpacing: 10),
                filled: true,
                fillColor: const Color(0xFF1E293B),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFFF6B00), width: 1.5)),
              ),
              onSubmitted: (_) => _verify(),
            ),
            if (_info != null) ...[
              const SizedBox(height: 8),
              Text(_info!, style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFF6EE7B7), fontSize: 11, fontWeight: FontWeight.w700)),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFFFCA5A5), fontSize: 11, fontWeight: FontWeight.w700)),
            ],
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B00),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _loading ? null : _verify,
                icon: _loading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.verified_rounded, size: 19),
                label: const Text('تأیید و تکمیل ثبت‌نام', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900)),
              ),
            ),
            TextButton(
              onPressed: _resending ? null : _resend,
              child: Text(
                _resending ? 'در حال ارسال مجدد...' : 'ارسال مجدد کد تأیید',
                style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFF818CF8), fontSize: 11.2, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
