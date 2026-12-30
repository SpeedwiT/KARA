import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/any_file_picker.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_banner_media_layer.dart';
import '../../widgets/kara_dest_card_box.dart';
import '../../widgets/kara_discount_field.dart';
import '../../widgets/kara_kit.dart';
import '../../widgets/kara_saved_card_picker.dart';

// =============================================================================
// تبلیغات بنری کاربران — پلن روزانه/ماهه + استودیو ساخت بنر + پرداخت + تمدید
// =============================================================================

Color _baHex(String? raw, Color fallback) {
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

DateTime? _baParseExp(dynamic raw) {
  final s = '${raw ?? ''}'.trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s)?.toUtc();
}

String _baPad2(int n) => n.toString().padLeft(2, '0');

String _baJalali(DateTime dtUtc) {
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
  return faDigits('$jy/${_baPad2(jm)}/${_baPad2(jd)} • ${_baPad2(local.hour)}:${_baPad2(local.minute)}');
}

String _baRemaining(Duration d) {
  if (d.inSeconds <= 0) return 'منقضی شد';
  final days = d.inDays;
  final hours = d.inHours % 24;
  final mins = d.inMinutes % 60;
  final secs = d.inSeconds % 60;
  if (days > 0) {
    return faDigits('$days روز و ${_baPad2(hours)}:${_baPad2(mins)}:${_baPad2(secs)}');
  }
  return faDigits('${_baPad2(hours)}:${_baPad2(mins)}:${_baPad2(secs)}');
}

const _baPresets = <({String name, String c1, String c2})>[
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

const _baIcons = <({String key, String label, IconData icon})>[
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

IconData _baIconData(String? key) {
  final k = (key ?? '').toLowerCase();
  for (final ic in _baIcons) {
    if (ic.key == k) return ic.icon;
  }
  return Icons.rocket_launch_rounded;
}

const _baTargets = <({String key, String label, String type, String target, IconData icon})>[
  (key: 'none', label: 'بدون مقصد (فقط نمایشی)', type: 'none', target: '', icon: Icons.visibility_rounded),
  (key: 'url', label: 'لینک دلخواه (سایت / تلگرام / اینستاگرام)', type: 'url', target: '', icon: Icons.link_rounded),
  (key: 'shop', label: 'فروشگاه کارا پی', type: 'route', target: '/shop', icon: Icons.shopping_bag_rounded),
  (key: 'stays', label: 'رزرو اقامتگاه', type: 'route', target: '/stays', icon: Icons.villa_rounded),
  (key: 'media', label: 'مولتی‌مدیا و فیلم', type: 'route', target: '/media', icon: Icons.play_circle_fill_rounded),
  (key: 'ads', label: 'بخش آگهی‌ها', type: 'tab', target: '3', icon: Icons.storefront_rounded),
];

class BannerAdsScreen extends StatefulWidget {
  const BannerAdsScreen({super.key});

  @override
  State<BannerAdsScreen> createState() => _BannerAdsScreenState();
}

class _BannerAdsScreenState extends State<BannerAdsScreen> with SingleTickerProviderStateMixin {
  int _tab = 0; // 0: Plans, 1: Studio, 2: My Ads
  bool _loading = true;
  bool _enabled = true;
  bool _autoApprove = false;
  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _orders = [];
  int _balance = 0;
  List<String> _methods = [];
  List<Map<String, dynamic>> _cards = [];
  Map<String, dynamic>? _selectedPlan;
  Timer? _tickTimer;

  // Studio state (mirrors Admin Banner Studio)
  late final AnimationController _animCtrl;
  final _titleCtrl = TextEditingController();
  final _subCtrl = TextEditingController();
  final _badgeCtrl = TextEditingController();
  final _ctaCtrl = TextEditingController(text: 'مشاهده');
  final _urlTargetCtrl = TextEditingController();
  final _payerCardCtrl = TextEditingController();
  String _c1 = '#4C1D95';
  String _c2 = '#7C3AED';
  String _style = 'aurora';
  String _iconKey = 'rocket';
  String _targetKey = 'none';
  bool _showCta = true;
  String _mediaUrl = '';
  String _mediaType = 'none';
  String _mediaFit = 'smart_cover';
  String _mediaAnim = 'ken_burns';
  double _mediaOpacity = 0.78;
  bool _uploadingMedia = false;

  // Payment
  bool _useWallet = true;
  String _payMethod = 'card'; // active gateway key: 'card' | 'zarinpal' | 'cubepay' | 'nowpayments' | 'cafebazaar' | 'myket'
  String _receiptUrl = '';
  bool _uploadingReceipt = false;
  bool _submitting = false;
  KaraDiscountResult? _discount;

  // Accordions
  bool _openText = true;
  bool _openTheme = false;
  bool _openIcon = false;
  bool _openMedia = false;
  bool _openDest = false;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat(reverse: true);
    _loadAll();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_tab == 2 && _orders.any((o) => o['status'] == 'active')) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _animCtrl.dispose();
    _titleCtrl.dispose();
    _subCtrl.dispose();
    _badgeCtrl.dispose();
    _ctaCtrl.dispose();
    _urlTargetCtrl.dispose();
    _payerCardCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final api = context.read<AppProvider>().api;
      final resPlans = await api.get('/api/banner-ads/plans');
      final rawPlans = (resPlans['items'] as List?) ?? const [];
      final plans = rawPlans.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

      List<Map<String, dynamic>> orders = [];
      int bal = 0;
      List<String> methods = _methods;
      List<Map<String, dynamic>> cards = _cards;
      if (context.read<AppProvider>().isLoggedIn) {
        try {
          final resMy = await api.get('/api/banner-ads/my');
          orders = ((resMy['items'] as List?) ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        } catch (_) {}
        try {
          final w = await api.get('/api/wallet');
          bal = int.tryParse('${w['balance'] ?? 0}') ?? 0;
          methods = ((w['methods'] as List?) ?? const []).map((e) => '$e'.toLowerCase()).toList();
          cards = ((w['cards'] as List?) ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _enabled = resPlans['enabled'] != false;
        _autoApprove = resPlans['auto_approve'] == true;
        _plans = plans;
        _orders = orders;
        _balance = bal;
        _methods = methods;
        _cards = cards;
        final activeGateways = _activeGateways();
        if (!activeGateways.contains(_payMethod)) {
          _payMethod = activeGateways.first;
        }
        _useWallet = bal > 0;
        if (_selectedPlan == null && plans.isNotEmpty) {
          _selectedPlan = plans.first;
        } else if (_selectedPlan != null) {
          final id = _selectedPlan!['id'];
          final match = plans.where((p) => p['id'] == id);
          _selectedPlan = match.isNotEmpty ? match.first : (plans.isNotEmpty ? plans.first : null);
        }
      });
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در دریافت اطلاعات تبلیغات: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _resolveUrl(String raw) {
    final u = raw.trim();
    if (u.isEmpty) return '';
    return context.read<AppProvider>().resolveMediaUrl(u);
  }

  int _planDays(Map<String, dynamic>? p) {
    if (p == null) return 0;
    final u = '${p['duration_unit'] ?? 'days'}';
    final v = int.tryParse('${p['duration_value'] ?? 1}') ?? 1;
    return u == 'months' ? v * 30 : v;
  }

  String _planDurationText(Map<String, dynamic>? p) {
    if (p == null) return '-';
    final u = '${p['duration_unit'] ?? 'days'}';
    final v = int.tryParse('${p['duration_value'] ?? 1}') ?? 1;
    return '${faFormatInt(v)} ${u == 'months' ? 'ماه' : 'روز'}';
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 88);
    if (x == null || !mounted) return;
    setState(() => _uploadingMedia = true);
    try {
      final bytes = await x.readAsBytes();
      final res = await context.read<AppProvider>().api.uploadBytes(
        '/api/banner-ads/upload',
        'file',
        bytes,
        filename: x.name.isNotEmpty ? x.name : 'banner.jpg',
      );
      final url = '${res['url'] ?? ''}'.trim();
      if (url.isNotEmpty && mounted) {
        setState(() {
          _mediaUrl = url;
          _mediaType = 'image';
          _mediaFit = 'smart_cover';
          if (_mediaAnim == 'none') _mediaAnim = 'ken_burns';
        });
        karaToast(context, 'تصویر بنر با موفقیت بارگذاری شد.');
      }
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در آپلود تصویر: $e', error: true);
    } finally {
      if (mounted) setState(() => _uploadingMedia = false);
    }
  }

  Future<void> _pickVideo() async {
    if (_selectedPlan?['allow_video'] == false) {
      karaToast(context, 'پلن انتخاب‌شده از ویدیو پشتیبانی نمی‌کند؛ پلن دیگری انتخاب کنید.', error: true);
      return;
    }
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
        '/api/banner-ads/upload',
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
        karaToast(context, 'ویدیو بنر با موفقیت بارگذاری شد.');
      }
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در آپلود ویدیو: $e', error: true);
    } finally {
      if (mounted) setState(() => _uploadingMedia = false);
    }
  }

  Future<void> _pickReceipt() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1400, imageQuality: 85);
    if (x == null || !mounted) return;
    setState(() => _uploadingReceipt = true);
    try {
      final bytes = await x.readAsBytes();
      final res = await context.read<AppProvider>().api.uploadBytes(
        '/api/banner-ads/upload',
        'file',
        bytes,
        filename: x.name.isNotEmpty ? x.name : 'receipt.jpg',
      );
      final url = '${res['url'] ?? ''}'.trim();
      if (url.isNotEmpty && mounted) {
        setState(() => _receiptUrl = url);
        karaToast(context, 'تصویر فیش واریزی بارگذاری شد.');
      }
    } catch (e) {
      if (mounted) karaToast(context, 'آپلود رسید ناموفق بود: $e', error: true);
    } finally {
      if (mounted) setState(() => _uploadingReceipt = false);
    }
  }

  List<String> _activeGateways() {
    if (_methods.isNotEmpty) return _methods;
    if (_cards.isNotEmpty) return const ['card'];
    return const ['card'];
  }

  ({String label, IconData icon, Color color}) _gwMeta(String k) {
    switch (k) {
      case 'card':
        return (label: 'کارت به کارت', icon: Icons.credit_card_rounded, color: const Color(0xFF0EA5E9));
      case 'zarinpal':
        return (label: 'زرین‌پال', icon: Icons.verified_user_rounded, color: const Color(0xFFF59E0B));
      case 'cubepay':
        return (label: 'کیوبی‌پی', icon: Icons.account_balance_rounded, color: const Color(0xFF8B5CF6));
      case 'nowpayments':
        return (label: 'ارز دیجیتال', icon: Icons.currency_bitcoin_rounded, color: const Color(0xFFF97316));
      case 'cafebazaar':
        return (label: 'کافه‌بازار', icon: Icons.storefront_rounded, color: const Color(0xFF10B981));
      case 'myket':
        return (label: 'مایکت', icon: Icons.shopping_bag_rounded, color: const Color(0xFF06B6D4));
      default:
        return (label: k, icon: Icons.payments_rounded, color: const Color(0xFF64748B));
    }
  }

  Future<void> _submitOrder() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      karaToast(context, 'برای ثبت تبلیغ ابتدا وارد حساب کاربری شوید.', error: true);
      return;
    }
    if (_selectedPlan == null) {
      karaToast(context, 'لطفاً ابتدا یک پلن تبلیغاتی انتخاب کنید.', error: true);
      setState(() => _tab = 0);
      return;
    }
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      karaToast(context, 'عنوان بنر الزامی است.', error: true);
      setState(() => _openText = true);
      return;
    }
    final rawPrice = int.tryParse('${_selectedPlan!['price'] ?? 0}') ?? 0;
    final price = _discount != null ? _discount!.finalAmount : rawPrice;
    final deduct = (_useWallet && price > 0) ? (_balance < price ? _balance : price) : 0;
    final payable = (price - deduct).clamp(0, price);
    final needGateway = price > 0 && (!_useWallet || payable > 0);
    final activeGateways = _activeGateways();
    final selGw = activeGateways.contains(_payMethod) ? _payMethod : activeGateways.first;

    if (needGateway) {
      if (selGw != 'card') {
        setState(() => _submitting = true);
        try {
          final cRes = await app.api.post('/api/wallet/charge', {
            'gateway': selGw,
            'amount': payable,
          });
          final url = '${cRes['pay_url'] ?? cRes['redirect_url'] ?? cRes['url'] ?? ''}'.trim();
          if (url.isNotEmpty) {
            final uri = Uri.tryParse(url);
            if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
            if (mounted) karaToast(context, 'درگاه پرداخت باز شد؛ پس از شارژ کیف‌پول، روی ثبت کلیک کنید.');
          } else if (mounted) {
            karaToast(context, 'لینک درگاه آماده نشد.', error: true);
          }
        } catch (e) {
          if (mounted) karaToast(context, 'ارتباط با درگاه برقرار نشد: $e', error: true);
        } finally {
          if (mounted) setState(() => _submitting = false);
        }
        return;
      }
      if (_uploadingReceipt) {
        karaToast(context, 'لطفاً صبر کنید تا آپلود فیش کامل شود.', error: true);
        return;
      }
      if (_receiptUrl.isEmpty) {
        karaToast(context, 'لطفاً تصویر فیش پرداخت را بارگذاری کنید.', error: true);
        return;
      }
    }
    final tgt = _baTargets.firstWhere((t) => t.key == _targetKey, orElse: () => _baTargets.first);
    final actionTarget = tgt.type == 'url' ? _urlTargetCtrl.text.trim() : tgt.target;

    setState(() => _submitting = true);
    try {
      final res = await app.api.post('/api/banner-ads/orders', {
        'plan_id': _selectedPlan!['id'],
        'method': needGateway ? 'card' : 'wallet',
        'receipt_url': _receiptUrl,
        'payer_card': _payerCardCtrl.text.trim(),
        if (_discount != null) 'discount_code': _discount!.code,
        'banner': {
          'title': title,
          'subtitle': _subCtrl.text.trim(),
          'badge': _badgeCtrl.text.trim(),
          'cta': _showCta ? (_ctaCtrl.text.trim().isEmpty ? 'مشاهده' : _ctaCtrl.text.trim()) : '',
          'color': _c1,
          'color2': _c2,
          'style': _style,
          'icon': _iconKey,
          'action_type': tgt.type,
          'action_target': actionTarget,
          'media_url': _mediaUrl,
          'media_type': _mediaType,
          'media_fit': _mediaFit,
          'media_anim': _mediaAnim,
          'media_opacity': _mediaOpacity,
        },
      });
      if (!mounted) return;
      karaToast(context, '${res['message'] ?? 'سفارش تبلیغ بنری ثبت شد.'}');
      _titleCtrl.clear();
      _subCtrl.clear();
      _badgeCtrl.clear();
      _receiptUrl = '';
      _mediaUrl = '';
      _mediaType = 'none';
      _discount = null;
      setState(() => _tab = 2);
      await _loadAll();
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در ثبت تبلیغ: $e', error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openRenewSheet(Map<String, dynamic> order) async {
    if (_plans.isEmpty) {
      karaToast(context, 'در حال حاضر پلن فعالی برای تمدید موجود نیست.', error: true);
      return;
    }
    int selectedPlanId = int.tryParse('${order['plan_id'] ?? 0}') ?? (_plans.first['id'] as int);
    if (!_plans.any((p) => p['id'] == selectedPlanId)) {
      selectedPlanId = _plans.first['id'] as int;
    }
    String method = 'wallet';
    String rnReceipt = '';
    bool rnUploading = false;
    bool rnSubmitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final isDark = KaraColors.of(ctx).isDark;
          final selPlan = _plans.firstWhere((p) => p['id'] == selectedPlanId, orElse: () => _plans.first);
          final price = int.tryParse('${selPlan['price'] ?? 0}') ?? 0;

          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFEC4899)]),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.autorenew_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('تمدید تبلیغ بنری ${order['code'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                            Text('${(order['banner'] as Map?)?['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: isDark ? Colors.white60 : const Color(0xFF64748B))),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text('انتخاب مدت تمدید:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                  const SizedBox(height: 8),
                  ..._plans.map((p) {
                    final sel = p['id'] == selectedPlanId;
                    final pr = int.tryParse('${p['price'] ?? 0}') ?? 0;
                    return GestureDetector(
                      onTap: () => setS(() => selectedPlanId = p['id'] as int),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: sel ? const Color(0xFF7C3AED).withValues(alpha: isDark ? 0.20 : 0.08) : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC)),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: sel ? const Color(0xFF7C3AED) : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)), width: sel ? 1.5 : 1),
                        ),
                        child: Row(
                          children: [
                            Icon(sel ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: sel ? const Color(0xFF7C3AED) : Colors.grey, size: 19),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${p['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                                  Text(_planDurationText(p), style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: isDark ? Colors.white60 : const Color(0xFF64748B))),
                                ],
                              ),
                            ),
                            Text('${faFormatInt(pr)} تومان', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w900, color: Color(0xFF7C3AED))),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: Text('کیف پول (${faFormatInt(_balance)} ت)', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w700)),
                          selected: method == 'wallet',
                          onSelected: (_) => setS(() => method = 'wallet'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('کارت به کارت / فیش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w700)),
                          selected: method == 'card',
                          onSelected: (_) => setS(() => method = 'card'),
                        ),
                      ),
                    ],
                  ),
                  if (method == 'card' && price > 0) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: rnUploading
                          ? null
                          : () async {
                              final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1400, imageQuality: 85);
                              if (x == null) return;
                              setS(() => rnUploading = true);
                              try {
                                final bytes = await x.readAsBytes();
                                final res = await context.read<AppProvider>().api.uploadBytes(
                                  '/api/banner-ads/upload',
                                  'file',
                                  bytes,
                                  filename: x.name.isNotEmpty ? x.name : 'receipt.jpg',
                                );
                                setS(() => rnReceipt = '${res['url'] ?? ''}'.trim());
                              } catch (_) {
                                if (mounted) karaToast(context, 'آپلود رسید ناموفق بود.', error: true);
                              } finally {
                                setS(() => rnUploading = false);
                              }
                            },
                      icon: Icon(rnReceipt.isNotEmpty ? Icons.check_circle_rounded : Icons.upload_file_rounded, size: 18),
                      label: Text(rnReceipt.isNotEmpty ? 'فیش پرداخت بارگذاری شد ✓' : (rnUploading ? 'در حال آپلود...' : 'بارگذاری فیش تمدید'), style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w800)),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: rnSubmitting
                          ? null
                          : () async {
                              setS(() => rnSubmitting = true);
                              try {
                                final res = await context.read<AppProvider>().api.post(
                                  '/api/banner-ads/orders/${order['id']}/renew',
                                  {
                                    'plan_id': selectedPlanId,
                                    'method': method,
                                    'receipt_url': rnReceipt,
                                  },
                                );
                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                                karaToast(context, '${res['message'] ?? 'تمدید انجام شد.'}');
                                await _loadAll();
                              } on KaraApiException catch (e) {
                                if (mounted) karaToast(context, e.message, error: true);
                              } catch (e) {
                                if (mounted) karaToast(context, 'خطا در تمدید: $e', error: true);
                              } finally {
                                if (ctx.mounted) setS(() => rnSubmitting = false);
                              }
                            },
                      icon: rnSubmitting
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.verified_rounded, size: 19),
                      label: Text('پرداخت و تمدید (${faFormatInt(price)} تومان)', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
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
                itemCount: kKaraBannerStyles.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final st = kKaraBannerStyles[i];
                  final sel = _style == st.key;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() => _style = st.key);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFFF43F5E).withValues(alpha: 0.16) : const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sel ? const Color(0xFFF43F5E) : Colors.white10),
                      ),
                      child: Row(
                        children: [
                          Icon(st.icon, size: 19, color: Colors.white),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(st.label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
                                Text(st.desc, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.6), fontSize: 10.2)),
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
                itemCount: _baPresets.length,
                itemBuilder: (_, i) {
                  final p = _baPresets[i];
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
                          colors: [_baHex(p.c1, Colors.purple), _baHex(p.c2, Colors.blue)],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sel ? Colors.white : Colors.white.withValues(alpha: 0.18), width: sel ? 2.2 : 1),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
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

  Widget _accordion({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required bool isOpen,
    required VoidCallback onTap,
    required Widget child,
  }) {
    final isDark = KaraColors.of(context).isDark;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131C31) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isOpen ? accent.withValues(alpha: 0.5) : (isDark ? Colors.white10 : const Color(0xFFE2E8F0))),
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
                    decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                    child: Icon(icon, color: accent, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white : const Color(0xFF0F172A), fontSize: 12.6, fontWeight: FontWeight.w800)),
                        Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white54 : const Color(0xFF64748B), fontSize: 10)),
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
            duration: const Duration(milliseconds: 220),
            crossFadeState: isOpen ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), child: child),
            secondChild: const SizedBox(width: double.infinity, height: 0),
          ),
        ],
      ),
    );
  }

  Widget _styledInput(TextEditingController ctrl, String label, IconData icon) {
    final isDark = KaraColors.of(context).isDark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 5),
          child: Text(label, style: TextStyle(fontFamily: 'Shabnam', color: isDark ? Colors.white70 : const Color(0xFF475569), fontSize: 10.5, fontWeight: FontWeight.w700)),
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
              borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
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

  Widget _buildPlansTab(bool isDark) {
    final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
    final innerBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
    final lineCol = isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0);
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final subInk = isDark ? Colors.white.withValues(alpha: 0.62) : const Color(0xFF64748B);

    if (!_enabled) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: lineCol),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(Icons.campaign_outlined, size: 30, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                Text(
                  'ثبت تبلیغات بنری در حال حاضر موقتاً غیرفعال است.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w800, color: ink),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Color planAccent(int days) {
      if (days >= 90) return const Color(0xFF10B981);
      if (days >= 30) return const Color(0xFF7C3AED);
      if (days >= 7) return const Color(0xFFFF6B00);
      return const Color(0xFF0EA5E9);
    }

    void goToStudio(Map<String, dynamic> p) {
      HapticFeedback.selectionClick();
      setState(() {
        _selectedPlan = p;
        _discount = null;
        if (p['allow_video'] == false && _mediaType == 'video') {
          _mediaUrl = '';
          _mediaType = 'none';
        }
        _tab = 1;
      });
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 44),
      children: [
        // Hero Promo Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF4C1D95), Color(0xFF7C3AED), Color(0xFFEC4899)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1.1),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFEC4899).withValues(alpha: 0.28),
                blurRadius: 18,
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
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                    ),
                    child: const Icon(Icons.campaign_rounded, color: Colors.white, size: 26),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'نمایش در اسلایدر اول صفحه اصلی',
                            style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const Text(
                          'تبلیغ خود را در صفحه اصلی کارا نمایش دهید',
                          style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.4, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'با استودیو حرفه‌ای ساخت بنر، تم، گرادیانت، عکس، ویدیو و انیمیشن زنده',
                          style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.88), fontSize: 10.2, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final s in const [
                    (Icons.auto_awesome_rounded, '۱۲ افکت زنده'),
                    (Icons.palette_rounded, '۲۸ تم رنگی'),
                    (Icons.perm_media_rounded, 'عکس و ویدیو'),
                  ])
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 6.5, horizontal: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(s.$1, color: const Color(0xFFFDE047), size: 13.5),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                s.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w800),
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
        const SizedBox(height: 14),

        if (_plans.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: lineCol),
            ),
            child: Center(
              child: Text('هنوز پلن تبلیغاتی تعریف نشده است.', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 12.2)),
            ),
          )
        else
          ..._plans.map((p) {
            final sel = _selectedPlan?['id'] == p['id'];
            final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
            final badge = '${p['badge'] ?? ''}'.trim();
            final allowVideo = p['allow_video'] != false;
            final unit = '${p['duration_unit'] ?? 'days'}';
            final dval = (int.tryParse('${p['duration_value'] ?? 1}') ?? 1).clamp(1, 365);
            final days = (unit == 'months' ? dval * 30 : dval).clamp(1, 3650);
            final daily = price > 0 ? (price / days).round() : 0;
            final accent = planAccent(days);

            return Container(
              margin: const EdgeInsets.only(bottom: 13),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: sel ? accent : accent.withValues(alpha: isDark ? 0.34 : 0.24),
                  width: sel ? 1.8 : 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: sel ? (isDark ? 0.22 : 0.14) : (isDark ? 0.10 : 0.05)),
                    blurRadius: sel ? 16 : 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Colored tier top stripe
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [accent, accent.withValues(alpha: 0.35)]),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(21)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Duration tile
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [accent, Color.lerp(accent, const Color(0xFF0F172A), 0.22)!],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                ),
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.30), blurRadius: 8, offset: const Offset(0, 3))],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    faFormatInt(dval),
                                    style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w900, height: 1.0),
                                  ),
                                  Text(
                                    unit == 'months' ? 'ماه' : 'روز',
                                    style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        '${p['title'] ?? ''}',
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.8, fontWeight: FontWeight.w900, color: ink),
                                      ),
                                      if (badge.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(colors: [accent, Color.lerp(accent, const Color(0xFFEC4899), 0.45)!]),
                                            borderRadius: BorderRadius.circular(99),
                                          ),
                                          child: Text(badge, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w900)),
                                        ),
                                    ],
                                  ),
                                  if ('${p['description'] ?? ''}'.trim().isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      '${p['description']}',
                                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, height: 1.5, color: subInk),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _infoChip(Icons.schedule_rounded, '${faFormatInt(days)} روز نمایش', const Color(0xFF0EA5E9), isDark),
                            _infoChip(allowVideo ? Icons.videocam_rounded : Icons.image_rounded, allowVideo ? 'پشتیبانی از عکس و ویدیو' : 'فقط تصویر', allowVideo ? const Color(0xFF10B981) : const Color(0xFFF59E0B), isDark),
                            if (daily > 0)
                              _infoChip(Icons.calculate_rounded, 'روزی ~${faFormatInt(daily)} ت', const Color(0xFF8B5CF6), isDark),
                          ],
                        ),
                        const SizedBox(height: 11),
                        // Framed Price Strip
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8.5),
                          decoration: BoxDecoration(
                            color: innerBg,
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: lineCol),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('هزینه کل پلن:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: subInk, fontWeight: FontWeight.w700)),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    price > 0 ? faFormatInt(price) : 'رایگان',
                                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900, color: accent),
                                  ),
                                  if (price > 0) ...[
                                    const SizedBox(width: 4),
                                    Text('تومان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w700, color: subInk)),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        // Full-width Sleek Gradient CTA Button -> Directly opens Studio Tab
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [accent, Color.lerp(accent, const Color(0xFFEC4899), 0.35)!],
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.30),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => goToStudio(p),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 11.5, horizontal: 14),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.22),
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 15),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      sel ? 'ادامه و ساخت بنر با این پلن' : 'انتخاب پلن و ورود به ساخت بنر',
                                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 12),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildStudioTab(bool isDark) {
    final c1 = _baHex(_c1, const Color(0xFF4C1D95));
    final c2 = _baHex(_c2, const Color(0xFF7C3AED));
    final selStyle = kKaraBannerStyles.firstWhere((s) => s.key == _style, orElse: () => kKaraBannerStyles.first);
    final selPlan = _selectedPlan;
    final rawPrice = int.tryParse('${selPlan?['price'] ?? 0}') ?? 0;
    final price = _discount != null ? _discount!.finalAmount : rawPrice;
    final ddays = _planDays(selPlan);
    final estEnd = DateTime.now().toUtc().add(Duration(days: ddays > 0 ? ddays : 1));
    final allowVideo = selPlan?['allow_video'] != false;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
      children: [
        // Live Animated Preview
        AnimatedBuilder(
          animation: _animCtrl,
          builder: (context, _) {
            final t = _animCtrl.value;
            return Container(
              height: 132,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [c1, c2],
                  begin: _style == 'diagonal' ? Alignment(-1 + t * 0.6, -1) : Alignment.topRight,
                  end: _style == 'diagonal' ? Alignment(1, 1 - t * 0.4) : Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [BoxShadow(color: c2.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
              ),
              child: Stack(
                children: [
                  if (_mediaUrl.isNotEmpty && _mediaType != 'none')
                    KaraBannerMediaLayer(
                      url: _resolveUrl(_mediaUrl),
                      mediaType: _mediaType,
                      fitMode: _mediaFit,
                      animMode: _mediaAnim,
                      opacity: _mediaOpacity,
                      progress: t,
                    ),
                  KaraBannerFxLayer(style: _style, progress: t, c1: c1, c2: c2),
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
                                _titleCtrl.text.trim().isEmpty ? 'عنوان تبلیغ شما' : _titleCtrl.text.trim(),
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
                                  child: Text(_ctaCtrl.text.trim().isEmpty ? 'مشاهده' : _ctaCtrl.text.trim(), style: TextStyle(fontFamily: 'Shabnam', color: c1, fontSize: 10, fontWeight: FontWeight.w800)),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
                          child: Icon(_baIconData(_iconKey), color: Colors.white, size: 28),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // Selected Plan Banner
        if (selPlan != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6).withValues(alpha: isDark ? 0.18 : 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                const Icon(Icons.workspace_premium_rounded, color: Color(0xFF8B5CF6), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('پلن: ${selPlan['title']} (${_planDurationText(selPlan)})', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                      Text('نمایش تا تقریباً: ${_baJalali(estEnd)}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: isDark ? Colors.white60 : const Color(0xFF64748B))),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _tab = 0),
                  child: const Text('تغییر', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),

        // 1. Text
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
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('نمایش دکمه اقدام (CTA)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                value: _showCta,
                onChanged: (v) => setState(() => _showCta = v),
              ),
            ],
          ),
        ),

        // 2. Theme & Style
        _accordion(
          title: 'تم رنگی و طرح انیمیشنی لایو',
          subtitle: '${selStyle.label} • ۱۲ طرح لایو • ۲۸ گرادیانت',
          icon: Icons.palette_rounded,
          accent: const Color(0xFFF43F5E),
          isOpen: _openTheme,
          onTap: () => setState(() => _openTheme = !_openTheme),
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(selStyle.icon, color: const Color(0xFFF43F5E)),
                title: Text(selStyle.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                subtitle: Text(selStyle.desc, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: isDark ? Colors.white54 : const Color(0xFF64748B))),
                trailing: const Icon(Icons.keyboard_arrow_down_rounded),
                onTap: _pickStyle,
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(width: 34, height: 22, decoration: BoxDecoration(gradient: LinearGradient(colors: [c1, c2]), borderRadius: BorderRadius.circular(7))),
                title: Text('رنگ‌بندی گرادیانت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                trailing: const Icon(Icons.keyboard_arrow_down_rounded),
                onTap: _pickGradient,
              ),
            ],
          ),
        ),

        // 3. Icon
        _accordion(
          title: 'انتخاب آیکون بنر',
          subtitle: '۲۴ آیکون متنوع',
          icon: Icons.emoji_emotions_rounded,
          accent: const Color(0xFFF59E0B),
          isOpen: _openIcon,
          onTap: () => setState(() => _openIcon = !_openIcon),
          child: Wrap(
            spacing: 7,
            runSpacing: 7,
            children: _baIcons.map((ic) {
              final sel = _iconKey == ic.key;
              return GestureDetector(
                onTap: () => setState(() => _iconKey = ic.key),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: sel ? const Color(0xFFF59E0B) : (isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(ic.icon, size: 15, color: sel ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155))),
                      const SizedBox(width: 4),
                      Text(ic.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w700, color: sel ? Colors.white : (isDark ? Colors.white : const Color(0xFF0F172A)))),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),

        // 4. Media (Photo / Video)
        _accordion(
          title: 'عکس و ویدیو بنر (کادربندی هوشمند)',
          subtitle: _mediaUrl.isEmpty ? (allowVideo ? 'انتخاب تصویر یا ویدیو از گالری' : 'انتخاب تصویر از گالری (این پلن بدون ویدیو)') : (_mediaType == 'video' ? 'ویدیو بارگذاری شد ✓' : 'تصویر بارگذاری شد ✓'),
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
                      onPressed: _uploadingMedia ? null : _pickImage,
                      icon: const Icon(Icons.photo_library_rounded, size: 17),
                      label: const Text('عکس از گالری', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (_uploadingMedia || !allowVideo) ? null : _pickVideo,
                      icon: const Icon(Icons.video_library_rounded, size: 17),
                      label: Text(allowVideo ? 'ویدیو از گالری' : 'ویدیو غیرفعال', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
              if (_uploadingMedia) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(minHeight: 4, color: Color(0xFF0EA5E9)),
              ],
              if (_mediaUrl.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final fm in [
                      (key: 'contain_blur', label: 'کادر کامل (پس‌زمینه محو)'),
                      (key: 'smart_cover', label: 'پرکردن هوشمند'),
                    ])
                      ChoiceChip(
                        label: Text(fm.label, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10)),
                        selected: _mediaFit == fm.key,
                        onSelected: (_) => setState(() => _mediaFit = fm.key),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final am in [
                      (key: 'ken_burns', label: 'زوم سینمایی'),
                      (key: 'pan_lr', label: 'حرکت افقی'),
                      (key: 'float_pulse', label: 'شناور'),
                      (key: 'parallax_zoom', label: 'پارالاکس'),
                      (key: 'shimmer_glow', label: 'درخشش'),
                      (key: 'none', label: 'ثابت'),
                    ])
                      ChoiceChip(
                        label: Text(am.label, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10)),
                        selected: _mediaAnim == am.key,
                        onSelected: (_) => setState(() => _mediaAnim = am.key),
                      ),
                  ],
                ),
                Row(
                  children: [
                    Text('شفافیت: ${faFormatInt((_mediaOpacity * 100).round())}٪', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.5)),
                    Expanded(
                      child: Slider(value: _mediaOpacity, min: 0.15, max: 1.0, onChanged: (v) => setState(() => _mediaOpacity = v)),
                    ),
                    IconButton(
                      onPressed: () => setState(() {
                        _mediaUrl = '';
                        _mediaType = 'none';
                      }),
                      icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        // 5. Destination
        _accordion(
          title: 'مقصد کلیک روی بنر',
          subtitle: _baTargets.firstWhere((t) => t.key == _targetKey, orElse: () => _baTargets.first).label,
          icon: Icons.alt_route_rounded,
          accent: const Color(0xFF10B981),
          isOpen: _openDest,
          onTap: () => setState(() => _openDest = !_openDest),
          child: Column(
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _baTargets.map((t) {
                  final sel = _targetKey == t.key;
                  return ChoiceChip(
                    avatar: Icon(t.icon, size: 15),
                    label: Text(t.label, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.2)),
                    selected: sel,
                    onSelected: (_) => setState(() => _targetKey = t.key),
                  );
                }).toList(),
              ),
              if (_targetKey == 'url') ...[
                const SizedBox(height: 10),
                _styledInput(_urlTargetCtrl, 'آدرس لینک (مثلاً https://... یا https://t.me/...)', Icons.link_rounded),
              ],
            ],
          ),
        ),

        // Discount Code Box ("کد تخفیف داری؟")
        if (rawPrice > 0)
          KaraDiscountField(
            amount: rawPrice,
            scope: 'banner_ads',
            initial: _discount,
            onChanged: (res) => setState(() => _discount = res),
          ),

        // Smart Wallet Toggle & Live Payment Gateways (identical to KaraPay & Multimedia)
        if (price > 0)
          Builder(builder: (_) {
            final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
            final innerBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9);
            final lineCol = isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0);
            final ink = isDark ? Colors.white : const Color(0xFF0F172A);
            final subInk = isDark ? Colors.white.withValues(alpha: 0.65) : const Color(0xFF64748B);
            final deduct = _useWallet ? (_balance < price ? _balance : price) : 0;
            final payable = (price - deduct).clamp(0, price);
            final needGateway = !_useWallet || payable > 0;
            final activeGateways = _activeGateways();
            final selGw = activeGateways.contains(_payMethod) ? _payMethod : activeGateways.first;
            final selMeta = _gwMeta(selGw);
            final card = _cards.isNotEmpty ? _cards.first : null;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _useWallet = !_useWallet);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: _useWallet ? const Color(0xFF10B981).withValues(alpha: 0.75) : lineCol,
                        width: _useWallet ? 1.4 : 1,
                      ),
                      boxShadow: _useWallet
                          ? [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.12), blurRadius: 12, offset: const Offset(0, 4))]
                          : const [],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: 46,
                              height: 26,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: _useWallet ? const Color(0xFF10B981) : (isDark ? Colors.white.withValues(alpha: 0.18) : const Color(0xFFCBD5E1)),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: AnimatedAlign(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutBack,
                                alignment: _useWallet ? Alignment.centerLeft : Alignment.centerRight,
                                child: Container(width: 20, height: 20, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('کسر از کیف‌پول کارا', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.6, fontWeight: FontWeight.w900)),
                                  Text('موجودی فعلی: ${faFormatInt(_balance)} تومان', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.2)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: (_useWallet ? const Color(0xFF10B981) : subInk).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(Icons.account_balance_wallet_rounded, color: _useWallet ? const Color(0xFF10B981) : subInk, size: 20),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                          decoration: BoxDecoration(color: innerBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: lineCol)),
                          child: Column(
                            children: [
                              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                Text('هزینه تبلیغ:', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.5)),
                                Text('${faFormatInt(rawPrice)} تومان', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11, fontWeight: FontWeight.w800)),
                              ]),
                              if (_discount != null && _discount!.discountAmount > 0) ...[
                                const SizedBox(height: 4),
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  Text('تخفیف (${_discount!.code}):', style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFF059669), fontSize: 10.5, fontWeight: FontWeight.w700)),
                                  Text('- ${faFormatInt(_discount!.discountAmount)} تومان', style: const TextStyle(fontFamily: 'Shabnam', color: Color(0xFF059669), fontSize: 11, fontWeight: FontWeight.w900)),
                                ]),
                              ],
                              const SizedBox(height: 4),
                              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                Text('کسر از کیف‌پول:', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.5)),
                                Text(deduct > 0 ? '- ${faFormatInt(deduct)} تومان' : '۰ تومان', style: TextStyle(fontFamily: 'Shabnam', color: deduct > 0 ? const Color(0xFF059669) : subInk, fontSize: 11, fontWeight: FontWeight.w800)),
                              ]),
                              Divider(color: lineCol, height: 12),
                              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                Text('مبلغ قابل پرداخت:', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.4, fontWeight: FontWeight.w900)),
                                Text(
                                  needGateway ? '${faFormatInt(payable)} تومان' : 'پرداخت کامل از کیف‌پول ✓',
                                  style: TextStyle(fontFamily: 'Shabnam', color: needGateway ? const Color(0xFFD97706) : const Color(0xFF059669), fontSize: 12, fontWeight: FontWeight.w900),
                                ),
                              ]),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Live Payment Gateways Panel (auto-expands when balance doesn't cover full price)
                AnimatedSize(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  child: !needGateway
                      ? const SizedBox.shrink()
                      : Container(
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: selMeta.color.withValues(alpha: 0.45)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.payments_rounded, color: Color(0xFFF59E0B), size: 17),
                                  const SizedBox(width: 6),
                                  Text('انتخاب درگاه پرداخت باقیمانده', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.8, fontWeight: FontWeight.w900)),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: activeGateways.map((m) {
                                  final gm = _gwMeta(m);
                                  final isSel = m == selGw;
                                  return GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _payMethod = m);
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: isSel ? gm.color.withValues(alpha: isDark ? 0.22 : 0.14) : innerBg,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: isSel ? gm.color : lineCol, width: isSel ? 1.4 : 1),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(gm.icon, size: 15, color: isSel ? gm.color : subInk),
                                          const SizedBox(width: 5),
                                          Text(gm.label, style: TextStyle(fontFamily: 'Shabnam', color: isSel ? (isDark ? Colors.white : gm.color) : subInk, fontSize: 10.8, fontWeight: FontWeight.w800)),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              if (selGw == 'card') ...[
                                if (card != null) ...[
                                  const SizedBox(height: 12),
                                  KaraDestCardBox.fromMap(card),
                                ],
                                const SizedBox(height: 10),
                                KaraSavedCardPicker(
                                  controller: _payerCardCtrl,
                                  dark: isDark,
                                  onSelected: () => setState(() {}),
                                ),
                                _styledInput(_payerCardCtrl, 'شماره کارت واریزکننده (مثلاً 6037-...)', Icons.credit_card_rounded),
                                const SizedBox(height: 10),
                                GestureDetector(
                                  onTap: _uploadingReceipt ? null : _pickReceipt,
                                  child: Container(
                                    height: 54,
                                    decoration: BoxDecoration(
                                      color: innerBg,
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(
                                        color: _receiptUrl.isNotEmpty ? const Color(0xFF10B981) : const Color(0xFF38BDF8).withValues(alpha: 0.45),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          _receiptUrl.isNotEmpty ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                                          color: _receiptUrl.isNotEmpty ? const Color(0xFF10B981) : const Color(0xFF38BDF8),
                                          size: 20,
                                        ),
                                        const SizedBox(width: 7),
                                        Text(
                                          _receiptUrl.isNotEmpty
                                              ? 'تصویر فیش پرداخت آپلود شد ✓'
                                              : (_uploadingReceipt ? 'در حال آپلود فیش...' : 'آپلود تصویر فیش واریز'),
                                          style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.6, fontWeight: FontWeight.w800),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                ),
                const SizedBox(height: 12),
              ],
            );
          }),

        // Submit Button
        Builder(builder: (_) {
          final deduct = (_useWallet && price > 0) ? (_balance < price ? _balance : price) : 0;
          final payable = (price - deduct).clamp(0, price);
          final needGateway = price > 0 && (!_useWallet || payable > 0);
          final activeGateways = _activeGateways();
          final selGw = activeGateways.contains(_payMethod) ? _payMethod : activeGateways.first;
          final selMeta = _gwMeta(selGw);
          final label = price <= 0
              ? (_autoApprove ? 'ثبت و انتشار آنی بنر' : 'ثبت و ارسال برای تأیید')
              : (!needGateway
                  ? 'پرداخت آنی با کیف‌پول و ثبت تبلیغ'
                  : (selGw == 'card'
                      ? (_receiptUrl.isEmpty
                          ? 'ابتدا تصویر فیش را آپلود کنید'
                          : 'ثبت تبلیغ و ارسال فیش (${faFormatInt(payable)} ت)')
                      : 'پرداخت ${faFormatInt(payable)} تومان با ${selMeta.label}'));
          final btnColors = (needGateway && selGw == 'card' && _receiptUrl.isEmpty)
              ? const [Color(0xFF64748B), Color(0xFF475569)]
              : (!needGateway
                  ? const [Color(0xFF059669), Color(0xFF0D9488)]
                  : const [Color(0xFFFF6B00), Color(0xFFF43F5E)]);

          return GestureDetector(
            onTap: _submitting ? null : _submitOrder,
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: btnColors),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: btnColors.last.withValues(alpha: 0.32), blurRadius: 14, offset: const Offset(0, 5))],
              ),
              child: Center(
                child: _submitting
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            !needGateway ? Icons.account_balance_wallet_rounded : Icons.rocket_launch_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            label,
                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.8, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMyAdsTab(bool isDark) {
    final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
    final innerBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
    final lineCol = isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0);
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final subInk = isDark ? Colors.white.withValues(alpha: 0.62) : const Color(0xFF64748B);

    if (_orders.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.30 : 0.22), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.14 : 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF6B00), Color(0xFFEC4899)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF6B00).withValues(alpha: 0.32),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.view_carousel_rounded, size: 36, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'هنوز تبلیغ بنری ثبت نکرده‌اید',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: ink),
                ),
                const SizedBox(height: 6),
                Text(
                  'کسب‌وکار یا صفحه خود را در بالاترین نقطه صفحه اصلی کارا به هزاران کاربر نمایش دهید.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, height: 1.65, color: subInk),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    for (final b in const [
                      (Icons.bolt_rounded, 'پخش آنی', Color(0xFFF59E0B)),
                      (Icons.timer_rounded, 'شمارنده زنده', Color(0xFF0EA5E9)),
                      (Icons.autorenew_rounded, 'تمدید آسان', Color(0xFF10B981)),
                    ])
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                          decoration: BoxDecoration(
                            color: innerBg,
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: b.$3.withValues(alpha: 0.28)),
                          ),
                          child: Column(
                            children: [
                              Icon(b.$1, color: b.$3, size: 18),
                              const SizedBox(height: 4),
                              Text(
                                b.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w800, color: ink),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF6B00), Color(0xFFF43F5E)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFF43F5E).withValues(alpha: 0.30),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _tab = 0);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: const Icon(Icons.add_rounded, color: Colors.white, size: 17),
                            ),
                            const SizedBox(width: 8),
                            const Flexible(
                              child: Text(
                                'مشاهده پلن‌ها و ثبت اولین تبلیغ',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Material(
                  color: innerBg,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _tab = 1);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: lineCol),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7C3AED), size: 17),
                          const SizedBox(width: 7),
                          Text(
                            'ورود به استودیو ساخت بنر',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, fontWeight: FontWeight.w800, color: ink),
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
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
      itemCount: _orders.length,
      itemBuilder: (_, i) {
        final o = _orders[i];
        final b = (o['banner'] as Map?) ?? {};
        final status = '${o['status'] ?? 'pending_review'}';
        final exp = _baParseExp(o['expires_at']);
        final nowUtc = DateTime.now().toUtc();
        final isActive = status == 'active' && (exp == null || nowUtc.isBefore(exp));
        final isExpired = status == 'expired' || (status == 'active' && exp != null && !nowUtc.isBefore(exp));
        final rem = (isActive && exp != null) ? exp.difference(nowUtc) : Duration.zero;
        final c1 = _baHex(b['color']?.toString(), const Color(0xFF4C1D95));
        final c2 = _baHex(b['color2']?.toString(), const Color(0xFF7C3AED));

        final (String stLabel, Color stColor, IconData stIcon) = isActive
            ? ('فعال و در حال نمایش', const Color(0xFF10B981), Icons.verified_rounded)
            : isExpired
                ? ('منقضی شده', const Color(0xFFEF4444), Icons.timer_off_rounded)
                : status == 'rejected'
                    ? ('رد شده', const Color(0xFFEF4444), Icons.gpp_bad_rounded)
                    : status == 'payment_review'
                        ? ('در انتظار تأیید پرداخت', const Color(0xFFF59E0B), Icons.receipt_long_rounded)
                        : ('در انتظار تأیید مدیریت', const Color(0xFF0EA5E9), Icons.hourglass_top_rounded);

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF131C31) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: stColor.withValues(alpha: 0.38)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Row(
                  children: [
                    Text('${o['code'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontSize: 11, fontWeight: FontWeight.w800, color: isDark ? Colors.white70 : const Color(0xFF475569))),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(color: stColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99), border: Border.all(color: stColor.withValues(alpha: 0.4))),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(stIcon, size: 12.5, color: stColor),
                          const SizedBox(width: 4),
                          Text(stLabel, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: stColor)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Container(
                  height: 92,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [c1, c2]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Stack(
                    children: [
                      if ('${b['media_url'] ?? ''}'.isNotEmpty && '${b['media_type'] ?? 'none'}' != 'none')
                        KaraBannerMediaLayer(
                          url: _resolveUrl('${b['media_url']}'),
                          mediaType: '${b['media_type']}',
                          fitMode: '${b['media_fit'] ?? 'smart_cover'}',
                          animMode: 'none',
                          opacity: (num.tryParse('${b['media_opacity'] ?? 0.78}') ?? 0.78).toDouble(),
                          progress: 0,
                        ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('${b['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w900)),
                                  if ('${b['subtitle'] ?? ''}'.isNotEmpty)
                                    Text('${b['subtitle']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10.5)),
                                ],
                              ),
                            ),
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                              child: Icon(_baIconData(b['icon']?.toString()), color: Colors.white, size: 22),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _infoChip(Icons.workspace_premium_rounded, '${o['plan_title'] ?? ''}', const Color(0xFF8B5CF6), isDark),
                        _infoChip(Icons.payments_rounded, '${faFormatInt(int.tryParse('${o['price'] ?? 0}') ?? 0)} ت', const Color(0xFF0EA5E9), isDark),
                        if (isActive && exp != null)
                          _infoChip(Icons.timer_rounded, _baRemaining(rem), const Color(0xFF10B981), isDark),
                        if (exp != null)
                          _infoChip(Icons.event_rounded, 'تا ${_baJalali(exp)}', isExpired ? const Color(0xFFEF4444) : const Color(0xFF64748B), isDark),
                      ],
                    ),
                    if (status == 'rejected' && '${o['reject_reason'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(color: const Color(0xFFEF4444).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                        child: Text('دلیل رد: ${o['reject_reason']}', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: Color(0xFFEF4444), fontWeight: FontWeight.w700)),
                      ),
                    ],
                    if (isActive || isExpired) ...[
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isExpired ? const Color(0xFFFF6B00) : const Color(0xFF7C3AED),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          minimumSize: const Size.fromHeight(42),
                        ),
                        onPressed: () => _openRenewSheet(o),
                        icon: const Icon(Icons.autorenew_rounded, size: 18),
                        label: Text(isExpired ? 'تمدید و فعال‌سازی مجدد' : 'تمدید مدت نمایش', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _infoChip(IconData icon, String label, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w700, color: isDark ? Colors.white : const Color(0xFF0F172A))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = KaraColors.of(context).isDark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
          elevation: 0,
          title: Text('تبلیغات بنری کارا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A))),
          actions: [
            IconButton(
              onPressed: _loadAll,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: Column(
          children: [
            // Sleek Segmented Tab Bar
            Container(
              margin: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF131C31) : const Color(0xFFE2E8F0).withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  for (final t in [
                    (idx: 0, label: 'پلن‌ها', icon: Icons.workspace_premium_rounded),
                    (idx: 1, label: 'ساخت بنر', icon: Icons.auto_awesome_rounded),
                    (idx: 2, label: 'تبلیغات من (${faFormatInt(_orders.length)})', icon: Icons.view_carousel_rounded),
                  ])
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _tab = t.idx),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            gradient: _tab == t.idx ? const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFF43F5E)]) : null,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(t.icon, size: 14.5, color: _tab == t.idx ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF475569))),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  t.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: _tab == t.idx ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155))),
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
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFFF43F5E)))
                  : (_tab == 0
                      ? _buildPlansTab(isDark)
                      : (_tab == 1 ? _buildStudioTab(isDark) : _buildMyAdsTab(isDark))),
            ),
          ],
        ),
      ),
    );
  }
}
