import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';
import 'kara_push_guide_card.dart';

/// مرکز فرماندهی هوشمند پیامک و اعلان‌های کارا (پیکربندی، رویدادها، تست و گزارش زنده).
class KaraSmsPanel extends StatefulWidget {
  const KaraSmsPanel({super.key});

  @override
  State<KaraSmsPanel> createState() => _KaraSmsPanelState();
}

class _KaraSmsPanelState extends State<KaraSmsPanel> {
  static const _providers = <({String key, String label, String sub, IconData icon, Color color})>[
    (key: 'kavenegar', label: 'کاوه‌نگار', sub: 'Kavenegar API', icon: Icons.bolt_rounded, color: Color(0xFF10B981)),
    (key: 'niazpak', label: 'نیازپک', sub: 'Niazpak SMS', icon: Icons.sms_rounded, color: Color(0xFF0EA5E9)),
    (key: 'mendipayamak', label: 'ملی‌پیامک', sub: 'Melipayamak', icon: Icons.mark_email_read_rounded, color: Color(0xFF6366F1)),
    (key: 'smsir', label: 'اس‌ام‌اس‌ایر', sub: 'sms.ir v1', icon: Icons.hub_rounded, color: Color(0xFFF59E0B)),
  ];

  static const _events = <({String key, String label, String sub, IconData icon, Color color})>[
    (key: 'login', label: 'کد ورود به اپ (OTP)', sub: 'ارسال خودکار کد تایید هنگام ورود کاربر', icon: Icons.pin_rounded, color: Color(0xFF0EA5E9)),
    (key: 'payment', label: 'پرداخت موفق و تأیید رسید', sub: 'اطلاع‌رسانی پس از تأیید پرداخت یا شارژ کیف‌پول', icon: Icons.verified_rounded, color: Color(0xFF10B981)),
    (key: 'vpn', label: 'خرید سرویس قندشکن', sub: 'ارسال اطلاعات خرید جدید سرویس برای کاربر', icon: Icons.shield_rounded, color: Color(0xFF2563EB)),
    (key: 'renew', label: 'تمدید سرویس', sub: 'یادآوری و تأیید تمدید سرویس‌های فعال', icon: Icons.autorenew_rounded, color: Color(0xFF6366F1)),
    (key: 'ticket', label: 'تیکت پشتیبانی', sub: 'اعلان ثبت تیکت جدید و پاسخ پشتیبانی', icon: Icons.support_agent_rounded, color: Color(0xFFF59E0B)),
    (key: 'booking', label: 'رزرو اقامتگاه و تأیید میزبان', sub: 'اعلان به ادمین هنگام ثبت و به کاربر پس از تأیید', icon: Icons.villa_rounded, color: Color(0xFFEC4899)),
    (key: 'classified', label: 'ثبت و انتشار آگهی دیوار', sub: 'اعلان بررسی، تأیید و انتشار آگهی‌ها', icon: Icons.campaign_rounded, color: Color(0xFFEA580C)),
  ];

  final _apiKeyCtrl = TextEditingController();
  final _senderCtrl = TextEditingController();
  final _testPhoneCtrl = TextEditingController();
  final _testBodyCtrl = TextEditingController(text: 'سلام! این پیام آزمایشی کارا است.');

  int _sub = 0; // 0: config, 1: events, 2: test & log
  String _provider = 'kavenegar';
  String _logFilter = 'all'; // all | sent | failed | logged
  bool _enabled = false;
  bool _keySet = false;
  bool _showKey = false;
  bool _loading = true;
  bool _saving = false;
  bool _sending = false;
  bool _logLoading = false;
  String? _error;
  String? _ok;
  final Map<String, bool> _eventState = {};
  List<Map<String, dynamic>> _log = [];

  String get _senderHint => switch (_provider) {
        'smsir' => 'مثلاً 30004505000017',
        'mendipayamak' => 'مثلاً 10008566',
        'kavenegar' => 'شماره خط، مثلاً 10004346',
        'niazpak' => 'شماره یا شناسه فرستنده',
        _ => 'در حالت آزمایشی نیاز به خط نیست',
      };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _senderCtrl.dispose();
    _testPhoneCtrl.dispose();
    _testBodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await app.api.adminSettings();
      final settings = (data['settings'] as Map?)?.cast<String, dynamic>() ?? data;
      final events = settings['kara_sms_events'];
      if (!mounted) return;
      setState(() {
        _provider = '${settings['kara_sms_provider'] ?? 'kavenegar'}';
        _senderCtrl.text = '${settings['kara_sms_sender'] ?? ''}';
        _enabled = settings['kara_sms_enabled'] == true;
        _keySet = settings['kara_sms_api_key_set'] == true;
        if (events is Map) {
          for (final entry in events.entries) {
            _eventState['${entry.key}'] = entry.value == true;
          }
        }
        _loading = false;
        _error = null;
      });
      await _loadLog();
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'ارتباط با سرور برقرار نشد.';
        _loading = false;
      });
    }
  }

  Future<void> _loadLog() async {
    final app = context.read<AppProvider>();
    setState(() => _logLoading = true);
    try {
      final data = await app.api.adminSmsLog();
      final items = (data['items'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
      if (!mounted) return;
      setState(() {
        _log = items;
        _logLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _logLoading = false);
    }
  }

  Future<void> _save() async {
    final app = context.read<AppProvider>();
    setState(() {
      _saving = true;
      _error = null;
      _ok = null;
    });
    try {
      final settings = <String, dynamic>{
        'kara_sms_provider': _provider,
        'kara_sms_sender': _senderCtrl.text.trim(),
        'kara_sms_enabled': _enabled,
        'kara_sms_events': _eventState,
      };
      final key = _apiKeyCtrl.text.trim();
      if (key.isNotEmpty) settings['kara_sms_api_key'] = key;

      await app.api.adminSaveSettings(settings);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _saving = false;
        _ok = 'تنظیمات پیامک با موفقیت ذخیره و اعمال شد.';
        if (key.isNotEmpty) {
          _apiKeyCtrl.clear();
          _keySet = true;
        }
      });
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'ذخیره تنظیمات ناموفق بود.';
      });
    }
  }

  Future<void> _pasteInto(TextEditingController ctrl, {bool digitsOnly = false}) async {
    final data = await Clipboard.getData('text/plain');
    var txt = (data?.text ?? '').trim();
    if (digitsOnly) txt = txt.replaceAll(RegExp(r'[^0-9]'), '');
    if (txt.isEmpty) {
      if (mounted) karaToast(context, 'کلیپ‌بورد خالی است.', error: true);
      return;
    }
    setState(() => ctrl.text = txt);
    HapticFeedback.lightImpact();
  }

  Future<void> _sendTest() async {
    final phone = _testPhoneCtrl.text.replaceAll(RegExp(r'[^0-9]'), '').trim();
    if (phone.length < 10 || !phone.startsWith('09')) {
      setState(() {
        _error = 'شماره موبایل معتبر وارد کنید (مثلاً 09123456789).';
        _ok = null;
      });
      return;
    }
    final body = _testBodyCtrl.text.trim();
    if (body.isEmpty) {
      setState(() {
        _error = 'متن پیام آزمایشی نباید خالی باشد.';
        _ok = null;
      });
      return;
    }
    final app = context.read<AppProvider>();
    setState(() {
      _sending = true;
      _error = null;
      _ok = null;
    });
    try {
      final res = await app.api.adminSmsSend(phone, body);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _sending = false;
        _ok = '${res['message'] ?? 'پیامک آزمایشی ارسال شد.'}';
      });
      await _loadLog();
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = 'ارسال پیامک ناموفق بود.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: c.primary));
    }

    final activeProv = _providers.firstWhere((p) => p.key == _provider, orElse: () => _providers.first);
    final activeEventsCount = _events.where((e) => _eventState[e.key] == true).length;

    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        children: [
          // 1) Hero Live Status Card
          AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _enabled
                    ? const [Color(0xFF047857), Color(0xFF10B981)]
                    : (isDark ? const [Color(0xFF1E2430), Color(0xFF0F172A)] : const [Color(0xFF334155), Color(0xFF1E293B)]),
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: (_enabled ? const Color(0xFF10B981) : Colors.black).withValues(alpha: _enabled ? 0.30 : 0.16),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(activeProv.icon, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _enabled ? const Color(0xFFBBF7D0) : const Color(0xFFFCA5A5),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _enabled ? 'سرویس پیامک فعال است' : 'سرویس پیامک خاموش است',
                                style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: Colors.white),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'سرویس‌دهنده فعلی: ${activeProv.label}',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _enabled,
                      activeTrackColor: Colors.white.withValues(alpha: 0.42),
                      activeColor: Colors.white,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        setState(() => _enabled = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _heroStat('کلید API', _keySet ? 'ثبت شده' : 'خالی', _keySet ? Icons.verified_rounded : Icons.warning_amber_rounded),
                    const SizedBox(width: 8),
                    _heroStat('رویداد فعال', '${faFormatInt(activeEventsCount)} از ${faFormatInt(_events.length)}', Icons.notifications_active_rounded),
                    const SizedBox(width: 8),
                    _heroStat('گزارش‌ها', faFormatInt(_log.length), Icons.receipt_long_rounded),
                  ],
                ),
              ],
            ),
          ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

          const SizedBox(height: 12),

          if (_error != null) ...[
            KaraErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: 10),
          ],
          if (_ok != null) ...[
            _OkBanner(message: _ok!),
            const SizedBox(height: 10),
          ],

          // 2) Framed 3-Column Segmented Sub-Tab Dock
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: c.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.035),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                _subTab(0, 'پیکربندی', Icons.tune_rounded, const Color(0xFF0EA5E9), c),
                const SizedBox(width: 4),
                _subTab(1, 'رویدادها', Icons.notifications_active_rounded, const Color(0xFFF59E0B), c),
                const SizedBox(width: 4),
                _subTab(2, 'تست و گزارش', Icons.send_rounded, const Color(0xFF10B981), c),
                const SizedBox(width: 4),
                _subTab(3, 'موبایل', Icons.phone_android_rounded, const Color(0xFF8B5CF6), c),
              ],
            ),
          ),

          const SizedBox(height: 12),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _sub == 0
                ? _buildConfigTab(c, isDark, activeProv)
                : (_sub == 1
                    ? _buildEventsTab(c, isDark)
                    : (_sub == 3 ? const KaraPushGuideCard() : _buildTestAndLogTab(c, isDark))),
          ),
        ],
      ),
    );
  }

  Widget _heroStat(String label, String value, IconData icon) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: Column(
            children: [
              Icon(icon, size: 15, color: Colors.white.withValues(alpha: 0.92)),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
              Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, color: Colors.white.withValues(alpha: 0.80))),
            ],
          ),
        ),
      );

  Widget _subTab(int idx, String label, IconData icon, Color accent, KaraColors c) {
    final active = _sub == idx;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _sub = idx);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9.5, horizontal: 4),
          decoration: BoxDecoration(
            gradient: active
                ? LinearGradient(colors: [accent, accent.withValues(alpha: 0.82)], begin: Alignment.topRight, end: Alignment.bottomLeft)
                : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14.5, color: active ? Colors.white : accent),
              const SizedBox(width: 5),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Shabnam',
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                      color: active ? Colors.white : c.textPrimary,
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

  Widget _buildConfigTab(KaraColors c, bool isDark, ({String key, String label, String sub, IconData icon, Color color}) activeProv) {
    return Column(
      key: const ValueKey('sms_config_tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KaraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KaraSectionTitle(title: 'انتخاب پنل پیامک', icon: Icons.dns_rounded),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _providers.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 2.35,
                ),
                itemBuilder: (_, idx) {
                  final p = _providers[idx];
                  final active = _provider == p.key;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _provider = p.key);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: active ? p.color.withValues(alpha: isDark ? 0.22 : 0.11) : c.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: active ? p.color : c.cardBorder,
                          width: active ? 1.5 : 0.9,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: active ? p.color : p.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(p.icon, size: 17, color: active ? Colors.white : p.color),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    p.label,
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      fontSize: 11.6,
                                      fontWeight: active ? FontWeight.w900 : FontWeight.w800,
                                      color: active ? p.color : c.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  p.sub,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 9.2, color: c.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              // API Key Field
              Row(
                children: [
                  _Label(c: c, text: 'کلید API (${activeProv.label})'),
                  const Spacer(),
                  if (_keySet)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified_rounded, size: 12.5, color: Color(0xFF10B981)),
                          SizedBox(width: 4),
                          Text('ذخیره شده', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _apiKeyCtrl,
                obscureText: !_showKey,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Poppins'),
                decoration: InputDecoration(
                  hintText: _keySet ? 'برای تغییر، کلید جدید وارد کنید...' : 'کلید API را وارد یا جای‌گذاری کنید',
                  hintStyle: TextStyle(color: c.textSecondary.withValues(alpha: 0.72), fontSize: 11.6, fontFamily: 'Shabnam'),
                  filled: true,
                  fillColor: c.surface,
                  prefixIcon: Icon(Icons.key_rounded, color: activeProv.color, size: 19),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'چسباندن',
                        onPressed: () => _pasteInto(_apiKeyCtrl),
                        icon: Icon(Icons.content_paste_rounded, color: c.textSecondary, size: 17),
                      ),
                      IconButton(
                        onPressed: () => setState(() => _showKey = !_showKey),
                        icon: Icon(_showKey ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: c.textSecondary, size: 18),
                      ),
                    ],
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: activeProv.color, width: 1.4)),
                ),
              ),
              const SizedBox(height: 14),
              _Label(c: c, text: 'شماره خط فرستنده'),
              const SizedBox(height: 6),
              TextField(
                controller: _senderCtrl,
                keyboardType: TextInputType.text,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: c.textPrimary, fontSize: 13.8, fontWeight: FontWeight.w700, fontFamily: 'Poppins'),
                decoration: InputDecoration(
                  hintText: _senderHint,
                  hintStyle: TextStyle(color: c.textSecondary.withValues(alpha: 0.72), fontSize: 11.6, fontFamily: 'Shabnam'),
                  filled: true,
                  fillColor: c.surface,
                  prefixIcon: Icon(Icons.phone_rounded, color: activeProv.color, size: 19),
                  suffixIcon: _senderCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded, color: c.textSecondary, size: 17),
                          onPressed: () => setState(() => _senderCtrl.clear()),
                        )
                      : null,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: activeProv.color, width: 1.4)),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        KaraGlowPayButton(
          loading: _saving,
          icon: Icons.verified_rounded,
          colors: const [Color(0xFF0EA5E9), Color(0xFF2563EB)],
          label: _saving ? 'در حال ذخیره...' : 'ذخیره تنظیمات سرویس پیامک',
          onTap: _saving ? null : _save,
        ),
      ],
    );
  }

  Widget _buildEventsTab(KaraColors c, bool isDark) {
    return Column(
      key: const ValueKey('sms_events_tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    for (final e in _events) {
                      _eventState[e.key] = true;
                    }
                  });
                },
                icon: const Icon(Icons.done_all_rounded, size: 16, color: Color(0xFF10B981)),
                label: const Text('فعال‌سازی همه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    for (final e in _events) {
                      _eventState[e.key] = false;
                    }
                  });
                },
                icon: Icon(Icons.remove_done_rounded, size: 16, color: c.textSecondary),
                label: Text('خاموش کردن همه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.textSecondary)),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: c.cardBorder),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final e in _events)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: (_eventState[e.key] == true) ? e.color.withValues(alpha: 0.4) : c.cardBorder,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: e.color.withValues(alpha: isDark ? 0.18 : 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(e.icon, size: 19, color: e.color),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800, color: c.textPrimary)),
                        const SizedBox(height: 1.5),
                        Text(e.sub, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                      ],
                    ),
                  ),
                  Switch(
                    value: _eventState[e.key] == true,
                    activeTrackColor: e.color,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() => _eventState[e.key] = v);
                    },
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        KaraGlowPayButton(
          loading: _saving,
          icon: Icons.verified_rounded,
          colors: const [Color(0xFFF59E0B), Color(0xFFFF6B00)],
          label: _saving ? 'در حال ذخیره...' : 'ذخیره رویدادهای پیامکی',
          onTap: _saving ? null : _save,
        ),
      ],
    );
  }

  Widget _buildTestAndLogTab(KaraColors c, bool isDark) {
    final len = _testBodyCtrl.text.length;
    final parts = len == 0 ? 0 : ((len - 1) ~/ 70) + 1;
    final filtered = _log.where((row) {
      if (_logFilter == 'all') return true;
      return '${row['status'] ?? ''}' == _logFilter;
    }).toList();

    return Column(
      key: const ValueKey('sms_test_tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KaraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KaraSectionTitle(title: 'ارسال پیامک آزمایشی', icon: Icons.send_rounded),
              const SizedBox(height: 12),
              _Label(c: c, text: 'شماره موبایل گیرنده'),
              const SizedBox(height: 6),
              TextField(
                controller: _testPhoneCtrl,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
                style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.w700, fontFamily: 'Poppins'),
                decoration: InputDecoration(
                  hintText: '09xxxxxxxxx',
                  hintStyle: TextStyle(color: c.textSecondary.withValues(alpha: 0.7), fontSize: 12, fontFamily: 'Poppins'),
                  filled: true,
                  fillColor: c.surface,
                  prefixIcon: const Icon(Icons.phone_iphone_rounded, color: Color(0xFF10B981), size: 19),
                  suffixIcon: IconButton(
                    tooltip: 'چسباندن شماره',
                    onPressed: () => _pasteInto(_testPhoneCtrl, digitsOnly: true),
                    icon: Icon(Icons.content_paste_rounded, color: c.textSecondary, size: 17),
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.4)),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _Label(c: c, text: 'متن پیام آزمایشی'),
                  const Spacer(),
                  Text(
                    '${faFormatInt(len)} کاراکتر • ${faFormatInt(parts)} پیامک',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: c.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _testBodyCtrl,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: c.textPrimary, fontSize: 12.8, height: 1.6, fontFamily: 'Shabnam'),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: c.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.4)),
                ),
              ),
              const SizedBox(height: 12),
              KaraGlowPayButton(
                loading: _sending,
                icon: Icons.send_rounded,
                colors: const [Color(0xFF10B981), Color(0xFF059669)],
                label: _sending ? 'در حال ارسال...' : 'ارسال پیامک آزمایشی',
                onTap: _sending ? null : _sendTest,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Live Delivery Log
        Row(
          children: [
            Expanded(
              child: KaraSectionTitle(title: 'گزارش پیامک‌های ارسالی (${faFormatInt(_log.length)})', icon: Icons.receipt_long_rounded),
            ),
            IconButton(
              onPressed: _logLoading ? null : _loadLog,
              icon: _logLoading
                  ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.primary))
                  : Icon(Icons.refresh_rounded, color: c.primary, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in [
                (k: 'all', l: 'همه (${faFormatInt(_log.length)})', col: c.primary),
                (k: 'sent', l: 'ارسال شده (${faFormatInt(_log.where((r) => '${r['status']}' == 'sent').length)})', col: const Color(0xFF10B981)),
                (k: 'failed', l: 'ناموفق (${faFormatInt(_log.where((r) => '${r['status']}' == 'failed').length)})', col: c.danger),
              ])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => setState(() => _logFilter = f.k),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
                      decoration: BoxDecoration(
                        color: _logFilter == f.k ? f.col : c.card,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: _logFilter == f.k ? f.col : c.cardBorder),
                      ),
                      child: Text(
                        f.l,
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: _logFilter == f.k ? Colors.white : c.textPrimary),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          const KaraEmpty(icon: Icons.sms_outlined, title: 'گزارشی ثبت نشده', message: 'پیامک‌های ارسالی در این بخش نمایش داده می‌شوند.')
        else
          for (final row in filtered) _LogRow(row: row),
      ],
    );
  }
}

class _LogRow extends StatelessWidget {
  final Map<String, dynamic> row;
  const _LogRow({required this.row});

  static String _eventFa(String ev) => switch (ev.toLowerCase()) {
        'login' || 'otp' => 'کد ورود (OTP)',
        'admin_test' => 'تست ادمین',
        'payment' || 'payment_ok' || 'topup' => 'پرداخت / شارژ',
        'vpn' || 'purchase' || 'vpn_ready' => 'قندشکن',
        'renew' || 'renewal' => 'تمدید سرویس',
        'ticket' || 'ticket_new' || 'ticket_reply' => 'تیکت',
        'booking' || 'booking_status' || 'stay_booking' => 'اقامتگاه',
        'classified' || 'ad_new' || 'ad_approved' || 'ad_paid' => 'آگهی دیوار',
        _ => ev.isEmpty ? 'سیستمی' : ev,
      };

  static String _providerFa(String p) => switch (p.toLowerCase()) {
        'smsir' || 'sms.ir' => 'اس‌ام‌اس‌ایر',
        'kavenegar' => 'کاوه‌نگار',
        'niazpak' => 'نیازپک',
        'mendipayamak' => 'ملی‌پیامک',
        _ => p,
      };

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final status = '${row['status'] ?? ''}'.toLowerCase();
    final isSent = status == 'sent';
    final isFailed = status == 'failed';
    final statusFa = isSent
        ? 'ارسال شده'
        : (isFailed ? 'ناموفق' : (status == 'logged' ? 'ثبت داخلی' : 'در صف'));
    final IconData statusIcon = isSent
        ? Icons.done_all_rounded
        : (isFailed ? Icons.error_outline_rounded : Icons.schedule_rounded);
    final tone = isFailed
        ? c.danger
        : (isSent ? const Color(0xFF10B981) : const Color(0xFFF59E0B));

    final evFa = _eventFa('${row['event'] ?? ''}');
    final provFa = _providerFa('${row['provider'] ?? ''}');
    final ref = '${row['provider_ref'] ?? ''}'.trim();
    final jalali = faDigits('${row['created_jalali'] ?? ''}'.trim());
    final errText = '${row['error'] ?? ''}'.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFailed ? c.danger.withValues(alpha: 0.45) : tone.withValues(alpha: 0.25),
          width: isFailed ? 1.25 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: tone),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header: Phone + Status Vector Pill
                    Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: tone.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(Icons.phone_iphone_rounded, size: 16, color: tone),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            faDigits('${row['phone'] ?? ''}'),
                            style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.w900, fontFamily: 'Shabnam'),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: tone.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: tone.withValues(alpha: 0.34)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(statusIcon, size: 13.5, color: tone),
                              const SizedBox(width: 4),
                              Text(statusFa, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w900, color: tone)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Message Body Box
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Text(
                        faDigits('${row['body'] ?? ''}'),
                        style: TextStyle(color: c.textPrimary, fontSize: 11.4, height: 1.55, fontFamily: 'Shabnam'),
                      ),
                    ),
                    if (errText.isNotEmpty)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 7),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6.5),
                        decoration: BoxDecoration(
                          color: c.danger.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.danger.withValues(alpha: 0.28)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.report_problem_rounded, size: 14, color: c.danger),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'علت خطا: $errText',
                                style: TextStyle(color: c.danger, fontSize: 10.4, fontWeight: FontWeight.w700, fontFamily: 'Shabnam', height: 1.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    // Meta Footer: Event + Provider + Ref ID + Jalali Timestamp
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _metaPill(evFa, c.primary, c),
                        if (provFa.isNotEmpty) _metaPill(provFa, const Color(0xFF0EA5E9), c),
                        if (ref.isNotEmpty) _metaPill('شناسه: $ref', c.textSecondary, c, ltr: true),
                      ],
                    ),
                    if (jalali.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.schedule_rounded, size: 11.5, color: c.textSecondary),
                          const SizedBox(width: 4),
                          Text(jalali, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w600, color: c.textSecondary)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaPill(String label, Color col, KaraColors c, {bool ltr = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: col.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
          style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.4, fontWeight: FontWeight.w700, color: col),
        ),
      );
}

class _Label extends StatelessWidget {
  final KaraColors c;
  final String text;
  const _Label({required this.c, required this.text});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(color: c.textSecondary, fontSize: 11.6, fontWeight: FontWeight.w800, fontFamily: 'Shabnam'),
      );
}

class _OkBanner extends StatelessWidget {
  final String message;
  const _OkBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: c.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.success.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, size: 18, color: c.success),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: c.success, fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'Shabnam'),
            ),
          ),
        ],
      ),
    );
  }
}
