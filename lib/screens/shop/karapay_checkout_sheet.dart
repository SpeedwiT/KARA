import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_dest_card_box.dart';
import '../../widgets/kara_discount_field.dart';
import '../../widgets/kara_kit.dart';
import '../stay/iran_locations.dart';
import 'karapay_addresses_sheet.dart';
import 'karapay_shipping_admin_sheet.dart';
import 'karapay_data.dart';

class KaraPayCheckoutScreen extends StatefulWidget {
  final List<KaraPayCartItem> items;
  final VoidCallback onSuccess;

  const KaraPayCheckoutScreen({
    super.key,
    required this.items,
    required this.onSuccess,
  });

  @override
  State<KaraPayCheckoutScreen> createState() => _KaraPayCheckoutScreenState();
}

class _KaraPayCheckoutScreenState extends State<KaraPayCheckoutScreen> {
  int _step = 0; // 0: address, 1: shipping (Post/Tipax), 2: payment
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _plaqueCtrl = TextEditingController();
  final _unitCtrl = TextEditingController();
  final _postalCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _saveToAddressBook = true;

  String _province = 'تهران';
  String _city = 'تهران';
  String _shippingId = 'pishtaz';
  String _paymentMethod = 'wallet';
  bool _useWallet = true;
  int _walletBalance = 0;
  List<Map<String, dynamic>> _cards = [];
  List<String> _enabledGateways = ['card'];
  List<Map<String, dynamic>> _shippingMethods = [];
  String _receiptUrl = '';
  bool _uploading = false;
  bool _submitting = false;
  KaraDiscountResult? _discount;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppProvider>();
    _nameCtrl.text = '';
    if ((app.phone ?? '').isNotEmpty && !(app.phone ?? '').contains('@')) {
      _phoneCtrl.text = app.phone!;
    }
    _loadWallet();
    _loadShipping();
  }

  Future<void> _loadShipping() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/shop/shipping');
      final raw = (res['items'] as List?) ?? const [];
      final items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      if (!mounted || items.isEmpty) return;
      setState(() {
        _shippingMethods = items;
        if (!items.any((m) => '${m['key'] ?? m['id']}' == _shippingId)) {
          _shippingId = '${items.first['key'] ?? items.first['id']}';
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _streetCtrl.dispose();
    _plaqueCtrl.dispose();
    _unitCtrl.dispose();
    _postalCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadWallet() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/wallet');
      final bal = int.tryParse('${res['balance'] ?? 0}') ?? 0;
      final cards = ((res['cards'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final gwRaw = (res['gateways'] as List?) ?? const [];
      final gws = <String>[];
      for (final g in gwRaw) {
        if (g is String) {
          gws.add(g);
        } else if (g is Map && g['enabled'] != false) {
          final id = '${g['id'] ?? g['key'] ?? ''}'.trim();
          if (id.isNotEmpty) gws.add(id);
        }
      }
      if (cards.isNotEmpty && !gws.contains('card')) gws.add('card');
      if (gws.isEmpty) gws.add('card');
      if (!mounted) return;
      setState(() {
        _walletBalance = bal;
        _cards = cards;
        _enabledGateways = gws;
        _useWallet = bal > 0;
        if (bal >= _total) {
          _paymentMethod = 'wallet';
        } else if (gws.isNotEmpty) {
          _paymentMethod = gws.first;
        }
      });
    } catch (_) {}
  }

  int get _subtotal => widget.items.fold(0, (s, e) => s + e.lineTotal);
  KaraPayShippingOption get _shipping =>
      kKaraPayShippingOptions.firstWhere((e) => e.id == _shippingId, orElse: () => kKaraPayShippingOptions.first);
  int get _shippingCost {
    if (_shippingMethods.isNotEmpty) {
      final m = _shippingMethods.firstWhere(
        (x) => '${x['key'] ?? x['id']}' == _shippingId,
        orElse: () => _shippingMethods.first,
      );
      if (m['pay_on_delivery'] == true) return 0;
      final freeOver = int.tryParse('${m['free_over'] ?? 0}') ?? 0;
      if (freeOver > 0 && _subtotal >= freeOver) return 0;
      return int.tryParse('${m['price'] ?? 0}') ?? 0;
    }
    if (_shipping.id == 'pishtaz' && _subtotal >= 2500000) return 0;
    return _shipping.price;
  }

  int get _rawTotal => _subtotal + _shippingCost;
  int get _total => _discount != null ? _discount!.finalAmount : _rawTotal;
  int get _walletUsed => _useWallet ? (_walletBalance > _total ? _total : _walletBalance) : 0;
  int get _remaining => (_total - _walletUsed).clamp(0, _total);

  String _formatCard(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write('-');
      buf.write(digits[i]);
    }
    return buf.toString();
  }

  Future<void> _pickReceipt() async {
    if (_uploading) return;
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82);
      if (x == null || !mounted) return;
      setState(() => _uploading = true);
      final bytes = await x.readAsBytes();
      final fname = x.name.contains('.') ? x.name : 'receipt.jpg';
      final res = await context.read<AppProvider>().api.uploadBytes('/api/forms/upload', 'file', bytes, filename: fname);
      final url = '${res['url'] ?? ''}'.trim();
      if (mounted) {
        setState(() {
          _uploading = false;
          if (url.isNotEmpty) _receiptUrl = url;
        });
        if (url.isNotEmpty) {
          karaToast(context, 'فیش واریزی با موفقیت آپلود شد.');
        } else {
          karaToast(context, 'آپلود رسید ناموفق بود.', error: true);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _uploading = false);
        karaToast(context, 'خطا در آپلود رسید.', error: true);
      }
    }
  }

  Future<void> _pickCity() async {
    final c = KaraColors.of(context);
    final provs = kIranProvincesCities.keys.toList()..sort();
    String selProv = '';
    final search = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final q = search.text.trim();
          final list = selProv.isEmpty
              ? provs.where((p) => q.isEmpty || p.contains(q)).toList()
              : (kIranProvincesCities[selProv] ?? const <String>[]).where((ct) => q.isEmpty || ct.contains(q)).toList();
          return Container(
            height: MediaQuery.of(ctx).size.height * 0.72,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
            child: Column(
              children: [
                Container(width: 42, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (selProv.isNotEmpty)
                      IconButton(onPressed: () => setS(() { selProv = ''; search.clear(); }), icon: const Icon(Icons.arrow_forward_rounded)),
                    Expanded(
                      child: Text(
                        selProv.isEmpty ? 'انتخاب استان مقصد' : 'شهرهای استان $selProv',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary),
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
                ),
                TextField(
                  controller: search,
                  onChanged: (_) => setS(() {}),
                  decoration: InputDecoration(
                    hintText: 'جستجو...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: c.card,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final it = list[i];
                      return ListTile(
                        title: Text(it, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                        trailing: Icon(Icons.chevron_left_rounded, color: c.textSecondary),
                        onTap: () {
                          if (selProv.isEmpty) {
                            setS(() { selProv = it; search.clear(); });
                          } else {
                            setState(() { _province = selProv; _city = it; });
                            Navigator.pop(ctx);
                          }
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    search.dispose();
  }

  void _next() {
    if (_step == 0) {
      if (_nameCtrl.text.trim().length < 2) {
        karaToast(context, 'نام و نام خانوادگی گیرنده را وارد کنید.', error: true);
        return;
      }
      if (_phoneCtrl.text.trim().length < 10) {
        karaToast(context, 'شماره تماس معتبر وارد کنید.', error: true);
        return;
      }
      if (_streetCtrl.text.trim().length < 6) {
        karaToast(context, 'آدرس دقیق تحویل را وارد کنید.', error: true);
        return;
      }
      final pc = _postalCtrl.text.replaceAll(RegExp(r'[^0-9۰-۹]'), '');
      if (pc.length != 10) {
        karaToast(context, 'کد پستی باید دقیقاً ۱۰ رقم باشد.', error: true);
        return;
      }
    }
    if (_step < 2) {
      HapticFeedback.lightImpact();
      setState(() => _step++);
    } else {
      _submitOrder();
    }
  }

  Future<void> _submitOrder() async {
    if (_submitting) return;
    if (_remaining > 0 && _paymentMethod == 'card' && _receiptUrl.isEmpty) {
      karaToast(context, 'لطفاً تصویر فیش واریزی کارت به کارت را آپلود کنید.', error: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      final res = await context.read<AppProvider>().api.post('/api/shop/checkout', {
        'items': widget.items.map((e) => e.toJson()).toList(),
        'shipping_method': _shippingId,
        'shipping_cost': _shippingCost,
        'payment_method': _remaining == 0 ? 'wallet' : _paymentMethod,
        'use_wallet': _useWallet,
        'receipt_url': _receiptUrl,
        'note': _noteCtrl.text.trim(),
        'address': {
          'name': _nameCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'province': _province,
          'city': _city,
          'street': [
            _streetCtrl.text.trim(),
            if (_plaqueCtrl.text.trim().isNotEmpty) 'پلاک ${_plaqueCtrl.text.trim()}',
            if (_unitCtrl.text.trim().isNotEmpty) 'واحد ${_unitCtrl.text.trim()}',
          ].join('، '),
          'postal_code': _postalCtrl.text.trim(),
        },
        if (_discount != null) 'discount_code': _discount!.code,
      });
      if (_saveToAddressBook && _streetCtrl.text.trim().isNotEmpty) {
        try {
          await context.read<AppProvider>().api.post('/api/shop/addresses', {
            'label': 'منزل',
            'receiver_name': _nameCtrl.text.trim(),
            'phone': _phoneCtrl.text.trim(),
            'province': _province,
            'city': _city,
            'address': _streetCtrl.text.trim(),
            'plaque': _plaqueCtrl.text.trim(),
            'unit': _unitCtrl.text.trim(),
            'postal_code': _postalCtrl.text.trim(),
          });
        } catch (_) {}
      }
      if (!mounted) return;
      final code = '${res['code'] ?? 'KP-1001'}';
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          final c = KaraColors.of(ctx);
          return Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4), width: 1.4),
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
                    child: const Icon(Icons.check_rounded, color: Colors.white, size: 38),
                  ).animate().scale(begin: const Offset(0.5, 0.5), end: const Offset(1, 1), curve: Curves.easeOutBack),
                  const SizedBox(height: 14),
                  Text('سفارش شما با موفقیت ثبت شد!', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900, color: c.textPrimary)),
                  const SizedBox(height: 6),
                  Text(
                    'سفارش شما برای واحد آماده‌سازی کارا پی ارسال شد و پس از ارسال با ${_shipping.title}، کد رهگیری برای شما اعلان می‌شود.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.8, height: 1.6, color: c.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                    child: Text('کد پیگیری: $code', style: const TextStyle(fontFamily: 'Poppins', fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF10B981))),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10B981), minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                    child: const Text('عالیه، متوجه شدم', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          );
        },
      );
      widget.onSuccess();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      karaToast(context, e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    const titles = ['مشخصات و آدرس گیرنده', 'انتخاب روش ارسال', 'پرداخت و ثبت نهایی'];

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => _step > 0 ? setState(() => _step--) : Navigator.pop(context),
          icon: Icon(_step > 0 ? Icons.arrow_back_rounded : Icons.close_rounded, color: c.textPrimary),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(titles[_step], style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
            Text('گام ${faFormatInt(_step + 1)} از ۳', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFFF6B00))),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3.5),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: (_step + 1) / 3),
            duration: const Duration(milliseconds: 260),
            builder: (_, v, __) => LinearProgressIndicator(
              value: v,
              minHeight: 3.5,
              backgroundColor: c.cardBorder,
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF6B00)),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: _step == 0 ? _buildAddressStep(c) : (_step == 1 ? _buildShippingStep(c) : _buildPaymentStep(c)),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.cardBorder))),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _submitting ? null : _next,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B00),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: _submitting
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                          : Text(_step < 2 ? 'ادامه' : 'تأیید و ثبت سفارش', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('قابل پرداخت', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, color: c.textSecondary)),
                      Text('${faFormatInt(_total)} تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAddressStep(KaraColors c) => [
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFFF6B00),
              side: const BorderSide(color: Color(0xFFFF6B00)),
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => KaraPayAddressesSheet(
                  onPick: (a) {
                    setState(() {
                      _nameCtrl.text = '${a['receiver_name'] ?? ''}';
                      _phoneCtrl.text = '${a['phone'] ?? ''}';
                      final pv = '${a['province'] ?? 'تهران'}';
                      if (kIranProvinces.contains(pv)) _province = pv;
                      final ct = '${a['city'] ?? 'تهران'}';
                      _city = ct;
                      final pl = '${a['plaque'] ?? ''}'.trim();
                      final un = '${a['unit'] ?? ''}'.trim();
                      final extra = [
                        if (pl.isNotEmpty) 'پلاک $pl',
                        if (un.isNotEmpty) 'واحد $un',
                      ].join('، ');
                      _streetCtrl.text = '${a['address'] ?? ''}${extra.isNotEmpty ? ' ($extra)' : ''}';
                      _postalCtrl.text = '${a['postal_code'] ?? ''}';
                    });
                    karaToast(context, 'آدرس انتخاب‌شده اعمال شد ✓');
                  },
                ),
              );
            },
            icon: const Icon(Icons.bookmarks_rounded, size: 18),
            label: const Text('انتخاب از دفترچه آدرس‌های ذخیره‌شده', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800)),
          ),
        ),
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [const Color(0xFFFF6B00).withValues(alpha: 0.14), const Color(0xFFEC4899).withValues(alpha: 0.08)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.32)),
          ),
          child: Row(
            children: [
              const Icon(Icons.shopping_bag_rounded, size: 19, color: Color(0xFFFF6B00)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'خلاصه سفارش: ${faFormatInt(widget.items.fold<int>(0, (s, e) => s + e.qty))} کالا',
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, fontWeight: FontWeight.w800, color: c.textPrimary),
                ),
              ),
              Text(
                '${faFormatInt(_subtotal)} تومان',
                style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFFFF6B00)),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: c.cardBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.person_pin_circle_rounded, size: 18, color: Color(0xFFFF6B00)),
                  const SizedBox(width: 6),
                  Text('اطلاعات گیرنده و نشانی دقیق', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                ],
              ),
              const SizedBox(height: 12),
              _input(c, _nameCtrl, 'نام و نام خانوادگی گیرنده *', Icons.person_outline_rounded),
              const SizedBox(height: 10),
              _input(c, _phoneCtrl, 'شماره موبایل (مثلاً 0912...) *', Icons.phone_android_rounded, type: TextInputType.phone),
              const SizedBox(height: 10),
              InkWell(
                onTap: _pickCity,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on_outlined, color: Color(0xFFFF6B00), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('استان $_province  ·  شهر $_city', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                      ),
                      Icon(Icons.keyboard_arrow_down_rounded, color: c.textSecondary),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _input(c, _streetCtrl, 'آدرس کامل (خیابان، کوچه، محله) *', Icons.home_outlined, maxLines: 2),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _input(c, _plaqueCtrl, 'پلاک', Icons.pin_rounded)),
                  const SizedBox(width: 8),
                  Expanded(child: _input(c, _unitCtrl, 'واحد', Icons.door_front_door_outlined)),
                ],
              ),
              const SizedBox(height: 10),
              _input(c, _postalCtrl, 'کد پستی ۱۰ رقمی', Icons.markunread_mailbox_outlined, type: TextInputType.number),
              const SizedBox(height: 10),
              _input(c, _noteCtrl, 'توضیحات اختیاری برای ارسال (ساعت تحویل و...)', Icons.note_outlined),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _saveToAddressBook,
                activeColor: const Color(0xFF10B981),
                title: Text(
                  'ذخیره این نشانی در دفترچه آدرس‌ها برای خریدهای بعدی',
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w700, color: c.textPrimary),
                ),
                onChanged: (v) => setState(() => _saveToAddressBook = v),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.06, end: 0),
      ];

  List<Widget> _buildShippingStep(KaraColors c) {
        final list = _shippingMethods.isNotEmpty
            ? _shippingMethods
            : kKaraPayShippingOptions
                .map((o) => <String, dynamic>{
                      'key': o.id,
                      'title': o.title,
                      'subtitle': o.subtitle,
                      'eta': o.eta,
                      'price': o.price,
                      'free_over': o.id == 'pishtaz' ? 2500000 : 0,
                      'pay_on_delivery': o.id == 'tipax_cod',
                      'badge': o.badge ?? '',
                      'icon': o.id == 'tipax_prepaid'
                          ? 'tipax'
                          : (o.id == 'tipax_cod' ? 'cod' : (o.id == 'courier' ? 'courier' : 'post')),
                      'color': '#${o.color.toARGB32().toRadixString(16).substring(2)}',
                    })
                .toList();
        return [
        ...list.asMap().entries.map((entry) {
          final i = entry.key;
          final m = entry.value;
          final id = '${m['key'] ?? m['id']}';
          final sel = _shippingId == id;
          final cod = m['pay_on_delivery'] == true;
          final basePrice = int.tryParse('${m['price'] ?? 0}') ?? 0;
          final freeOver = int.tryParse('${m['free_over'] ?? 0}') ?? 0;
          final isFree = !cod && ((freeOver > 0 && _subtotal >= freeOver) || basePrice == 0);
          final cost = (cod || isFree) ? 0 : basePrice;
          final col = karaShipColor(m['color']?.toString());
          final badge = '${m['badge'] ?? ''}'.trim();
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _shippingId = id);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.only(bottom: 11),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: sel ? col.withValues(alpha: 0.08) : c.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: sel ? col : c.cardBorder, width: sel ? 1.6 : 1),
                boxShadow: sel ? [BoxShadow(color: col.withValues(alpha: 0.16), blurRadius: 14, offset: const Offset(0, 5))] : const [],
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: sel ? col : col.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                    child: Icon(karaShipIcon(m['icon']?.toString()), color: sel ? Colors.white : col, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('${m['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.2, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            ),
                            if (badge.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(color: col.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
                                child: Text(badge, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w800, color: col)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text('${m['subtitle'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary)),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Icon(Icons.schedule_rounded, size: 13, color: col),
                            const SizedBox(width: 4),
                            Text('${m['eta'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w700, color: col)),
                            const Spacer(),
                            Text(
                              cod ? 'پس‌کرایه' : (isFree ? 'رایگان' : '${faFormatInt(cost)} تومان'),
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900, color: (cod || isFree) ? const Color(0xFF10B981) : c.textPrimary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate(delay: Duration(milliseconds: i * 50)).fadeIn(duration: 220.ms).slideY(begin: 0.08, end: 0),
          );
        }),
        ];
  }

  List<Widget> _buildPaymentStep(KaraColors c) {
    final shipObj = _shippingMethods.isNotEmpty
        ? _shippingMethods.firstWhere(
            (x) => '${x['key'] ?? x['id']}' == _shippingId,
            orElse: () => _shippingMethods.first,
          )
        : null;
    final shipTitle = shipObj != null ? '${shipObj['title'] ?? ''}' : _shipping.title;
    final isCod = shipObj != null ? (shipObj['pay_on_delivery'] == true) : (_shipping.id == 'tipax_cod');
    return [
        // Delivery Summary Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: c.cardBorder),
          ),
          child: Row(
            children: [
              const Icon(Icons.local_shipping_rounded, size: 18, color: Color(0xFFFF6B00)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ارسال به: $_province، $_city (${_nameCtrl.text.trim().isEmpty ? 'گیرنده' : _nameCtrl.text.trim()})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800, color: c.textPrimary),
                    ),
                    Text(
                      'روش ارسال: $shipTitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: Size.zero),
                onPressed: () => setState(() => _step = 0),
                child: const Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: Color(0xFFFF6B00))),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        KaraDiscountField(
          amount: _rawTotal,
          scope: 'shop',
          initial: _discount,
          onChanged: (res) => setState(() => _discount = res),
        ),
        // Order price breakdown
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
          child: Column(
            children: [
              _row(c, 'جمع کالاها (${faFormatInt(widget.items.length)})', '${faFormatInt(_subtotal)} تومان'),
              _row(c, 'هزینه ارسال ($shipTitle)', _shippingCost == 0 ? (isCod ? 'پس‌کرایه' : 'رایگان') : '${faFormatInt(_shippingCost)} تومان'),
              if (_discount != null)
                _row(c, 'تخفیف (${_discount!.code})', '- ${faFormatInt(_discount!.discountAmount)} تومان', color: const Color(0xFF10B981)),
              if (_walletUsed > 0) _row(c, 'کسر از کیف پول کارا', '- ${faFormatInt(_walletUsed)} تومان', color: const Color(0xFF10B981)),
              Divider(color: c.cardBorder),
              _row(c, _remaining == 0 ? 'وضعیت پرداخت' : 'مبلغ باقی‌مانده', _remaining == 0 ? 'تسویه کامل با کیف پول ✓' : '${faFormatInt(_remaining)} تومان', bold: true, color: _remaining == 0 ? const Color(0xFF10B981) : null),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_walletBalance > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35))),
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF10B981)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('کسر از کیف پول کارا', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                      Text('موجودی: ${faFormatInt(_walletBalance)} تومان', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF10B981))),
                    ],
                  ),
                ),
                Switch.adaptive(value: _useWallet, activeColor: const Color(0xFF10B981), onChanged: (v) => setState(() => _useWallet = v)),
              ],
            ),
          ),
        if (_remaining == 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
            ),
            child: const Row(
              children: [
                Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 24),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'موجودی کیف‌پول شما کل مبلغ سفارش را پوشش می‌دهد؛ با زدن «تأیید و ثبت سفارش» خرید شما به‌صورت آنی تکمیل می‌شود.',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w700, color: Color(0xFF047857), height: 1.55),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_remaining > 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('روش پرداخت باقی‌مانده', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                const SizedBox(height: 10),
                // Live Gateways Selector (matching Wallet & other KARA checkouts)
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final gw in const [
                      (id: 'zarinpal', name: 'زرین‌پال', cap: 'آنلاین شتابی', col: Color(0xFFDDAA33), ic: Icons.account_balance_wallet_rounded),
                      (id: 'cubipal', name: 'کیوبی‌پال', cap: 'کارت شتابی', col: Color(0xFF06B6D4), ic: Icons.credit_card_rounded),
                      (id: 'card', name: 'کارت به کارت', cap: 'ارسال رسید', col: Color(0xFF10B981), ic: Icons.payments_rounded),
                      (id: 'crypto', name: 'ارز دیجیتال', cap: 'کریپتو خودکار', col: Color(0xFFF59E0B), ic: Icons.currency_bitcoin_rounded),
                      (id: 'cafebazaar', name: 'کافه‌بازار', cap: 'درون‌برنامه‌ای', col: Color(0xFF16A34A), ic: Icons.storefront_rounded),
                      (id: 'myket', name: 'مایکت', cap: 'درون‌برنامه‌ای', col: Color(0xFF2563EB), ic: Icons.shopping_bag_rounded),
                    ])
                      if (_enabledGateways.contains(gw.id))
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _paymentMethod = gw.id);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: _paymentMethod == gw.id ? gw.col.withValues(alpha: 0.16) : c.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _paymentMethod == gw.id ? gw.col : c.cardBorder,
                                width: _paymentMethod == gw.id ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(gw.ic, size: 17, color: gw.col),
                                const SizedBox(width: 6),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(gw.name, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                    Text(gw.cap, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9, color: c.textSecondary)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_paymentMethod == 'card' && _cards.isNotEmpty) ...[
                  KaraDestCardBox.fromMap(_cards.first),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _uploading ? null : _pickReceipt,
                    icon: _uploading
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(_receiptUrl.isNotEmpty ? Icons.check_circle_rounded : Icons.upload_file_rounded),
                    label: Text(
                      _receiptUrl.isNotEmpty ? 'رسید واریزی آپلود شد (تغییر)' : 'آپلود تصویر فیش واریزی',
                      style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  ),
                ] else
                  Text('برای تکمیل خرید، ابتدا کیف پول خود را از بخش کیف پول شارژ کنید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)),
              ],
            ),
          ),
        ],
      ];
  }

  Widget _input(KaraColors c, TextEditingController ctrl, String hint, IconData icon, {TextInputType? type, int maxLines = 1}) => TextField(
        controller: ctrl,
        keyboardType: type,
        maxLines: maxLines,
        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, color: c.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, size: 19, color: c.textSecondary),
          filled: true,
          fillColor: c.surface,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
        ),
      );

  Widget _row(KaraColors c, String l, String v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Text(l, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: bold ? FontWeight.w900 : FontWeight.w600, color: c.textSecondary)),
            const Spacer(),
            Text(v, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: bold ? 14 : 12.2, fontWeight: FontWeight.w900, color: color ?? c.textPrimary)),
          ],
        ),
      );
}
