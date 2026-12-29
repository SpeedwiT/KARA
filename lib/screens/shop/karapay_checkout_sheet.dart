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
  final _postalCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String _province = 'تهران';
  String _city = 'تهران';
  String _shippingId = 'pishtaz';
  String _paymentMethod = 'wallet';
  bool _useWallet = true;
  int _walletBalance = 0;
  List<Map<String, dynamic>> _cards = [];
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
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _streetCtrl.dispose();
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
      if (!mounted) return;
      setState(() {
        _walletBalance = bal;
        _cards = cards;
        _useWallet = bal > 0;
        if (bal >= _total) {
          _paymentMethod = 'wallet';
        } else if (cards.isNotEmpty) {
          _paymentMethod = 'card';
        }
      });
    } catch (_) {}
  }

  int get _subtotal => widget.items.fold(0, (s, e) => s + e.lineTotal);
  KaraPayShippingOption get _shipping =>
      kKaraPayShippingOptions.firstWhere((e) => e.id == _shippingId, orElse: () => kKaraPayShippingOptions.first);
  int get _shippingCost {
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
          'street': _streetCtrl.text.trim(),
          'postal_code': _postalCtrl.text.trim(),
        },
      });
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
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: c.cardBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('اطلاعات گیرنده', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
              const SizedBox(height: 12),
              _input(c, _nameCtrl, 'نام و نام خانوادگی گیرنده', Icons.person_outline_rounded),
              const SizedBox(height: 10),
              _input(c, _phoneCtrl, 'شماره موبایل (مثلاً 0912...)', Icons.phone_android_rounded, type: TextInputType.phone),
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
                        child: Text('استان $_province  ·  شهر $_city', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                      ),
                      Icon(Icons.keyboard_arrow_down_rounded, color: c.textSecondary),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _input(c, _streetCtrl, 'آدرس کامل (خیابان، کوچه، پلاک، واحد)', Icons.home_outlined, maxLines: 2),
              const SizedBox(height: 10),
              _input(c, _postalCtrl, 'کد پستی ۱۰ رقمی', Icons.markunread_mailbox_outlined, type: TextInputType.number),
              const SizedBox(height: 10),
              _input(c, _noteCtrl, 'توضیحات اختیاری برای ارسال', Icons.note_outlined),
            ],
          ),
        ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.06, end: 0),
      ];

  List<Widget> _buildShippingStep(KaraColors c) => [
        ...kKaraPayShippingOptions.asMap().entries.map((entry) {
          final i = entry.key;
          final opt = entry.value;
          final sel = _shippingId == opt.id;
          final freePishtaz = opt.id == 'pishtaz' && _subtotal >= 2500000;
          final cost = freePishtaz ? 0 : opt.price;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _shippingId = opt.id);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.only(bottom: 11),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: sel ? opt.color.withValues(alpha: 0.08) : c.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: sel ? opt.color : c.cardBorder, width: sel ? 1.6 : 1),
                boxShadow: sel ? [BoxShadow(color: opt.color.withValues(alpha: 0.16), blurRadius: 14, offset: const Offset(0, 5))] : const [],
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: sel ? opt.color : opt.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                    child: Icon(opt.icon, color: sel ? Colors.white : opt.color, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(opt.title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            ),
                            if (opt.badge != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(color: opt.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
                                child: Text(opt.badge!, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.2, fontWeight: FontWeight.w800, color: opt.color)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(opt.subtitle, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.8, color: c.textSecondary)),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Icon(Icons.schedule_rounded, size: 13, color: opt.color),
                            const SizedBox(width: 4),
                            Text(opt.eta, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.8, fontWeight: FontWeight.w700, color: opt.color)),
                            const Spacer(),
                            Text(
                              cost == 0 ? (opt.id == 'tipax_cod' ? 'پس‌کرایه' : 'رایگان') : '${faFormatInt(cost)} تومان',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w900, color: cost == 0 ? const Color(0xFF10B981) : c.textPrimary),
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

  List<Widget> _buildPaymentStep(KaraColors c) => [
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
              _row(c, 'هزینه ارسال (${_shipping.title})', _shippingCost == 0 ? (_shipping.id == 'tipax_cod' ? 'پس‌کرایه' : 'رایگان') : '${faFormatInt(_shippingCost)} تومان'),
              if (_walletUsed > 0) _row(c, 'کسر از کیف پول کارا', '- ${faFormatInt(_walletUsed)} تومان', color: const Color(0xFF10B981)),
              Divider(color: c.cardBorder),
              _row(c, 'مبلغ باقی‌مانده', '${faFormatInt(_remaining)} تومان', bold: true),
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
        if (_remaining > 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('روش پرداخت باقی‌مانده', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                const SizedBox(height: 10),
                if (_cards.isNotEmpty) ...[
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
