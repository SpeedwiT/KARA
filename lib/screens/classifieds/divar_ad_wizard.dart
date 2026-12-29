import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_dest_card_box.dart';
import '../../widgets/kara_saved_card_picker.dart';
import '../stay/iran_osm_map.dart';
import 'divar_data.dart';
import 'divar_map_picker.dart';

class DivarAdWizardScreen extends StatefulWidget {
  final Map<String, dynamic>? existingAd;
  const DivarAdWizardScreen({super.key, this.existingAd});

  @override
  State<DivarAdWizardScreen> createState() => _DivarAdWizardScreenState();
}

class _DivarAdWizardScreenState extends State<DivarAdWizardScreen> {
  int _step = 0; // 0: photos+intro, 1: category+specs, 2: location, 3: price+contact
  bool _uploading = false;
  bool _submitting = false;
  bool _feeEnabled = false;
  bool _bumpEnabled = false;
  bool _wantBump = false;
  int _defaultAdFee = 0;
  int _bumpFee = 0;
  Map<String, int> _catFees = {};

  int get _currentCategoryFee {
    if (!_feeEnabled) return 0;
    return _catFees[_category] ?? _defaultAdFee;
  }

  int get _totalPayableFee {
    return _currentCategoryFee + ((_bumpEnabled && _wantBump) ? _bumpFee : 0);
  }

  Future<void> _loadAdPricing() async {
    try {
      final pr = await context.read<AppProvider>().api.get('/api/classifieds/pricing');
      if (!mounted) return;
      final rawCats = pr['category_fees'];
      final mapped = <String, int>{};
      if (rawCats is Map) {
        for (final e in rawCats.entries) {
          mapped['${e.key}'] = int.tryParse('${e.value}') ?? 0;
        }
      }
      setState(() {
        _feeEnabled = pr['fee_enabled'] == true;
        _bumpEnabled = pr['bump_enabled'] == true;
        _defaultAdFee = int.tryParse('${pr['default_fee'] ?? 0}') ?? 0;
        _bumpFee = int.tryParse('${pr['bump_fee'] ?? 0}') ?? 0;
        _catFees = mapped;
      });
    } catch (_) {}
  }

  Future<bool> _openAdPaymentSheet(int adId, int total) async {
    final api = context.read<AppProvider>().api;
    int walletBal = 0;
    List<Map<String, dynamic>> cards = [];
    try {
      final w = await api.get('/api/wallet');
      walletBal = int.tryParse('${w['balance'] ?? 0}') ?? 0;
      final rawC = w['cards'];
      if (rawC is List) {
        cards = rawC.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    if (!mounted) return false;
    String method = walletBal >= total ? 'wallet' : (cards.isNotEmpty ? 'card' : 'wallet');
    String receiptUrl = '';
    Uint8List? receiptBytes;
    bool uploading = false;
    bool busy = false;
    final payerCtrl = TextEditingController();
    final c = KaraColors.of(context);
    final isDark = c.isDark;

    final paid = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.90),
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(top: BorderSide(color: c.cardBorder)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 12),
                  Text('پرداخت هزینه آگهی${_wantBump ? ' + نردبان ⭐' : ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
                  const SizedBox(height: 6),
                  Text('مبلغ قابل پرداخت: ${faFormatInt(total)} تومان', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setS(() => method = 'wallet'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: method == 'wallet' ? const Color(0xFF10B981).withValues(alpha: 0.16) : c.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: method == 'wallet' ? const Color(0xFF10B981) : c.cardBorder),
                            ),
                            child: Column(
                              children: [
                                Icon(Icons.account_balance_wallet_rounded, color: method == 'wallet' ? const Color(0xFF10B981) : c.textSecondary, size: 20),
                                const SizedBox(height: 3),
                                Text('کیف‌پول', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                Text('${faFormatInt(walletBal)} ت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: c.textSecondary)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (cards.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setS(() => method = 'card'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: method == 'card' ? const Color(0xFF0EA5E9).withValues(alpha: 0.16) : c.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: method == 'card' ? const Color(0xFF0EA5E9) : c.cardBorder),
                              ),
                              child: Column(
                                children: [
                                  Icon(Icons.credit_card_rounded, color: method == 'card' ? const Color(0xFF0EA5E9) : c.textSecondary, size: 20),
                                  const SizedBox(height: 3),
                                  Text('کارت‌به‌کارت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                  Text('ثبت رسید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: c.textSecondary)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (method == 'card' && cards.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    KaraDestCardBox.fromMap(cards.first, payableLabel: '${faFormatInt(total)} تومان'),
                    const SizedBox(height: 10),
                    KaraSavedCardPicker(controller: payerCtrl, dark: isDark, onSelected: () => setS(() {})),
                    TextField(
                      controller: payerCtrl,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'Poppins', color: c.textPrimary, fontWeight: FontWeight.w700),
                      decoration: InputDecoration(
                        labelText: 'شماره کارت واریزکننده',
                        filled: true,
                        fillColor: c.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: uploading
                          ? null
                          : () async {
                              final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 84);
                              if (x == null) return;
                              final bytes = await x.readAsBytes();
                              setS(() {
                                receiptBytes = bytes;
                                uploading = true;
                              });
                              try {
                                final up = await api.uploadBytes('/api/forms/upload', 'file', bytes, filename: x.name.isNotEmpty ? x.name : 'receipt.jpg');
                                final u = '${up['url'] ?? ''}'.trim();
                                if (u.isNotEmpty) setS(() => receiptUrl = u);
                              } catch (_) {
                                if (mounted) karaToast(context, 'آپلود رسید ناموفق بود.', error: true);
                              } finally {
                                if (ctx.mounted) setS(() => uploading = false);
                              }
                            },
                      child: Container(
                        height: receiptBytes != null ? 110 : 54,
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: receiptUrl.isNotEmpty ? const Color(0xFF10B981) : const Color(0xFF0EA5E9).withValues(alpha: 0.45)),
                        ),
                        child: receiptBytes != null
                            ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(receiptBytes!, fit: BoxFit.cover))
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.upload_file_rounded, color: Color(0xFF0EA5E9), size: 20),
                                  const SizedBox(width: 7),
                                  Text(uploading ? 'در حال آپلود...' : 'آپلود تصویر رسید واریز', style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontSize: 11.6, fontWeight: FontWeight.w800)),
                                ],
                              ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  KaraGlowPayButton(
                    loading: busy || uploading,
                    icon: method == 'card' ? Icons.upload_file_rounded : Icons.verified_rounded,
                    colors: const [Color(0xFF059669), Color(0xFF10B981)],
                    label: busy
                        ? 'در حال پرداخت...'
                        : (method == 'card'
                            ? (receiptUrl.isEmpty ? 'ابتدا تصویر رسید را آپلود کنید' : 'پرداخت ${faFormatInt(total)} تومان')
                            : 'پرداخت آنی ${faFormatInt(total)} تومان'),
                    onTap: (busy || uploading)
                        ? null
                        : () async {
                            if (method == 'card' && receiptUrl.isEmpty) {
                              karaToast(context, 'ابتدا تصویر رسید واریز را آپلود کنید.', error: true);
                              return;
                            }
                            setS(() => busy = true);
                            try {
                              await api.post('/api/classifieds/$adId/pay', {
                                'method': method,
                                'bump': _wantBump,
                                if (method == 'card') 'receipt_url': receiptUrl,
                                if (method == 'card') 'payer_card': payerCtrl.text.trim(),
                              });
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx, true);
                            } catch (e) {
                              if (mounted) karaToast(context, '$e'.replaceFirst('Exception: ', ''), error: true);
                              if (ctx.mounted) setS(() => busy = false);
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    payerCtrl.dispose();
    return paid == true;
  }

  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  final List<String> _images = [];
  String _category = 'digital';
  final Map<String, String> _specValues = {};
  bool _installment = false;
  bool _fixedPrice = false;
  bool _exchangeable = false;
  bool _hidePhone = false;
  bool _enableChat = true;
  DivarLocationResult? _location;

  @override
  void initState() {
    super.initState();
    _loadAdPricing();
    final phone = context.read<AppProvider>().phone ?? '';
    if (phone.isNotEmpty && !phone.contains('@')) {
      _phoneCtrl.text = phone;
    }
    final ex = widget.existingAd;
    if (ex != null) {
      _titleCtrl.text = '${ex['title'] ?? ''}'.trim();
      _descCtrl.text = '${ex['description'] ?? ''}'.trim();
      final cat = '${ex['category'] ?? ''}'.trim();
      if (cat.isNotEmpty) _category = cat;
      final pr = int.tryParse('${ex['price'] ?? 0}') ?? 0;
      if (pr > 0) _priceCtrl.text = faFormatInt(pr);
      final ph = '${ex['contact_phone'] ?? ''}'.trim();
      if (ph.isNotEmpty) _phoneCtrl.text = ph;
      final imgs = ex['images'];
      if (imgs is List) {
        _images.addAll(imgs.map((e) => '$e').where((e) => e.trim().isNotEmpty));
      }
      final sp = (ex['specs'] is Map) ? Map<String, dynamic>.from(ex['specs'] as Map) : const <String, dynamic>{};
      sp.forEach((k, v) {
        if (v == null) return;
        if (k == 'installment') {
          _installment = v == true;
        } else if (k == 'fixed_price') {
          _fixedPrice = v == true;
        } else if (k == 'exchangeable') {
          _exchangeable = v == true;
        } else if (k == 'hide_phone') {
          _hidePhone = v == true;
        } else if (k == 'chat_enabled') {
          _enableChat = v != false;
        } else if (!const {'lat', 'lng', 'loc_exact', 'expires_at', 'renew_count', 'renew_requested_at'}.contains(k)) {
          _specValues[k] = '$v';
        }
      });
      final city = '${ex['city'] ?? ''}'.trim();
      final nb = '${ex['neighborhood'] ?? ''}'.trim();
      final lat = double.tryParse('${sp['lat'] ?? ''}') ?? 36.9022;
      final lng = double.tryParse('${sp['lng'] ?? ''}') ?? 50.6584;
      if (city.isNotEmpty) {
        _location = DivarLocationResult(
          city: city,
          neighborhood: nb,
          lat: lat,
          lng: lng,
          exact: sp['loc_exact'] != false,
        );
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    if (_uploading) return;
    try {
      final picker = ImagePicker();
      List<XFile> picked = [];
      try {
        picked = await picker.pickMultiImage(imageQuality: 85);
      } catch (_) {
        final one = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
        if (one != null) picked = [one];
      }
      if (picked.isEmpty || !mounted) return;
      setState(() => _uploading = true);
      final api = context.read<AppProvider>().api;
      int added = 0;
      String? lastErr;
      for (final x in picked.take(10 - _images.length)) {
        try {
          final bytes = await x.readAsBytes();
          final rawName = x.name.trim();
          final filename = rawName.contains('.') ? rawName : 'ad_${DateTime.now().millisecondsSinceEpoch}.jpg';
          final res = await api.uploadBytes('/api/forms/upload', 'file', bytes, filename: filename);
          final url = '${res['url'] ?? ''}'.trim();
          if (url.isNotEmpty && mounted) {
            setState(() => _images.add(url));
            added++;
          } else {
            lastErr = 'پاسخ سرور برای آپلود نامعتبر بود.';
          }
        } catch (e) {
          lastErr = 'آپلود تصویر ناموفق بود.';
        }
      }
      if (mounted) {
        setState(() => _uploading = false);
        if (added > 0) {
          HapticFeedback.lightImpact();
          karaToast(context, '${faFormatInt(added)} تصویر با موفقیت آپلود شد.');
        } else if (lastErr != null) {
          karaToast(context, lastErr, error: true);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _uploading = false);
        karaToast(context, 'انتخاب عکس ناموفق بود.', error: true);
      }
    }
  }

  Future<void> _openOptionSheet(DivarSpecField field) async {
    final c = KaraColors.of(context);
    if (field.options.isEmpty) {
      final ctrl = TextEditingController(text: _specValues[field.key] ?? '');
      final val = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
            decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 14),
                Text(field.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  keyboardType: field.numeric ? TextInputType.number : TextInputType.text,
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, color: c.textPrimary),
                  decoration: InputDecoration(hintText: field.label),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                  style: FilledButton.styleFrom(backgroundColor: c.danger, minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                  child: const Text('تأیید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      );
      ctrl.dispose();
      if (val != null) setState(() => _specValues[field.key] = val);
      return;
    }

    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.65),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
            const SizedBox(height: 14),
            Text(field.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textSecondary)),
            const SizedBox(height: 10),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: field.options.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                itemBuilder: (_, i) {
                  final opt = field.options[i];
                  final sel = _specValues[field.key] == opt;
                  return ListTile(
                    title: Text(
                      opt,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontFamilyFallback: const ['Shabnam'],
                        fontSize: 14.5,
                        fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                        color: sel ? c.danger : c.textPrimary,
                      ),
                    ),
                    onTap: () => Navigator.pop(ctx, opt),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen != null) setState(() => _specValues[field.key] = chosen);
  }

  Future<void> _openCategorySheet() async {
    final c = KaraColors.of(context);
    final searchCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final q = searchCtrl.text.trim();
          final filtered = q.isEmpty
              ? kDivarCategories
              : kDivarCategories.where((cat) => cat.label.contains(q)).toList();
          return Container(
            height: MediaQuery.of(ctx).size.height * 0.78,
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 28, offset: Offset(0, -6))],
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 4.5,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: c.danger.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.category_rounded, color: c.danger, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('انتخاب دسته‌بندی آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            const SizedBox(height: 2),
                            Text('مشخصات تخصصی دقیق بر اساس انتخاب شما فعال می‌شود', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(color: c.card, shape: BoxShape.circle, border: Border.all(color: c.cardBorder)),
                          child: Icon(Icons.close_rounded, size: 18, color: c.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: TextField(
                    controller: searchCtrl,
                    onChanged: (_) => setS(() {}),
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, color: c.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'جستجو در دسته‌بندی‌ها...',
                      hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary),
                      prefixIcon: Icon(Icons.search_rounded, color: c.danger),
                      filled: true,
                      fillColor: c.card,
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.danger, width: 1.4)),
                    ),
                  ),
                ),
                Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.7)),
                Expanded(
                  child: ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final cat = filtered[i];
                      final sel = _category == cat.id;
                      final specCount = divarSpecsForCategory(cat.id).length;
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          if (_category != cat.id) {
                            setState(() {
                              _category = cat.id;
                              _specValues.clear();
                            });
                          }
                          Navigator.pop(ctx);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            gradient: sel
                                ? LinearGradient(
                                    colors: [cat.color.withValues(alpha: 0.16), cat.color.withValues(alpha: 0.05)],
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                  )
                                : null,
                            color: sel ? null : c.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: sel ? cat.color : c.cardBorder,
                              width: sel ? 1.6 : 1,
                            ),
                            boxShadow: sel
                                ? [BoxShadow(color: cat.color.withValues(alpha: 0.18), blurRadius: 12, offset: const Offset(0, 4))]
                                : const [],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: sel ? cat.color : cat.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(13),
                                  boxShadow: sel
                                      ? [BoxShadow(color: cat.color.withValues(alpha: 0.32), blurRadius: 8, offset: const Offset(0, 3))]
                                      : const [],
                                ),
                                child: Icon(cat.icon, size: 21, color: sel ? Colors.white : cat.color),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat.label,
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontFamilyFallback: const ['Shabnam'],
                                        fontSize: 13.5,
                                        fontWeight: sel ? FontWeight.w900 : FontWeight.w700,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'شامل ${faFormatInt(specCount)} مشخصه تخصصی مرتبط',
                                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                sel ? Icons.check_circle_rounded : Icons.chevron_left_rounded,
                                size: sel ? 23 : 20,
                                color: sel ? cat.color : c.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      )
                          .animate(delay: Duration(milliseconds: (i * 34).clamp(0, 260)))
                          .fadeIn(duration: 220.ms)
                          .slideY(begin: 0.12, end: 0, curve: Curves.easeOutCubic);
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    searchCtrl.dispose();
  }

  Future<void> _openMapPicker() async {
    final res = await Navigator.of(context).push<DivarLocationResult>(
      MaterialPageRoute(
        builder: (_) => DivarMapPickerScreen(
          initialCity: _location?.city,
          initialNeighborhood: _location?.neighborhood,
          initialExact: _location?.exact ?? false,
        ),
      ),
    );
    if (res != null && mounted) setState(() => _location = res);
  }

  void _showValidationAlert(String title, List<String> missing) {
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        duration: const Duration(milliseconds: 3400),
        content: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF7F1D1D), Color(0xFF991B1B)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFFCA5A5).withValues(alpha: 0.45), width: 1.2),
            boxShadow: [
              BoxShadow(color: const Color(0xFF991B1B).withValues(alpha: 0.45), blurRadius: 20, offset: const Offset(0, 8)),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.error_outline_rounded, color: Color(0xFFFEE2E2), size: 22),
              )
                  .animate()
                  .shake(hz: 3, duration: 420.ms),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontFamilyFallback: ['Shabnam'],
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: missing
                          .map((m) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '• $m',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontFamilyFallback: ['Shabnam'],
                                    fontSize: 10.8,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFFEE2E2),
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.25, end: 0, curve: Curves.easeOutBack),
      ),
    );
  }

  void _next() {
    if (_step == 0) {
      final missing = <String>[];
      if (_images.isEmpty) missing.add('حداقل یک تصویر آگهی');
      if (_titleCtrl.text.trim().length < 5) missing.add('عنوان آگهی (حداقل ۵ حرف)');
      if (_descCtrl.text.trim().isEmpty) missing.add('توضیحات آگهی');
      if (missing.isNotEmpty) {
        _showValidationAlert('لطفاً فیلدهای الزامی این مرحله را تکمیل کنید', missing);
        return;
      }
    } else if (_step == 1) {
      final fields = divarSpecsForCategory(_category);
      final missing = fields
          .where((f) => f.required && (_specValues[f.key]?.trim().isEmpty ?? true))
          .map((f) => f.label)
          .toList();
      if (missing.isNotEmpty) {
        _showValidationAlert('تکمیل مشخصات الزامی دسته الزامی است', missing);
        return;
      }
    } else if (_step == 2) {
      if (_location == null || _location!.city.trim().isEmpty) {
        _showValidationAlert('انتخاب موقعیت الزامی است', const ['موقعیت آگهی روی نقشه']);
        return;
      }
    } else if (_step == 3) {
      final digits = _phoneCtrl.text
          .replaceAllMapped(RegExp(r'[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}')
          .replaceAll(RegExp(r'[^0-9]'), '');
      if (!_hidePhone && digits.length < 10) {
        _showValidationAlert(
          'اطلاعات تماس کامل نیست',
          const ['شماره تماس معتبر وارد کنید یا گزینه «فقط چت» را فعال کنید'],
        );
        return;
      }
    }
    if (_step < 3) {
      HapticFeedback.lightImpact();
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final rawPrice = _priceCtrl.text.replaceAll(RegExp(r'[^0-9۰-۹]'), '');
      final asciiPrice = rawPrice.replaceAllMapped(RegExp(r'[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}');
      final price = int.tryParse(asciiPrice) ?? 0;

      final specs = <String, dynamic>{
        ..._specValues,
        'installment': _installment,
        'fixed_price': _fixedPrice,
        'exchangeable': _exchangeable,
        'hide_phone': _hidePhone,
        'chat_enabled': _enableChat,
        if (_location != null) 'lat': _location!.lat,
        if (_location != null) 'lng': _location!.lng,
        if (_location != null) 'loc_exact': _location!.exact,
      };
      final payload = {
        'title': _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'category': _category,
        'price': price,
        'city': _location?.city ?? '',
        'neighborhood': _location?.neighborhood ?? '',
        'contact_phone': _hidePhone ? '' : _phoneCtrl.text.trim(),
        'images': _images,
        'specs': specs,
      };
      final exId = int.tryParse('${widget.existingAd?['id'] ?? ''}');
      final res = exId != null
          ? await context.read<AppProvider>().api.updateClassified(exId, payload)
          : await context.read<AppProvider>().api.createClassified(payload);
      if (!mounted) return;
      final adId = res['id'] ?? exId ?? (res['ad'] is Map ? (res['ad'] as Map)['id'] : null);
      final adIntId = int.tryParse('${adId ?? 0}') ?? 0;
      if (exId == null && adIntId > 0 && _totalPayableFee > 0) {
        final okPaid = await _openAdPaymentSheet(adIntId, _totalPayableFee);
        if (!mounted) return;
        if (okPaid) {
          await _showSubmittedSuccessDialog(adId: adId, isRenew: false);
        }
        if (mounted) Navigator.pop(context, true);
        return;
      }
      await _showSubmittedSuccessDialog(adId: adId, isRenew: exId != null);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      final rawErr = e.toString().replaceFirst('Exception: ', '').trim();
      final msg = (rawErr.isNotEmpty && rawErr.length < 140)
          ? rawErr
          : 'ثبت آگهی ناموفق بود. لطفاً اتصال و اطلاعات را بررسی کنید.';
      _showValidationAlert('خطا در ثبت آگهی', [msg]);
    }
  }

  Future<void> _showSubmittedSuccessDialog({dynamic adId, bool isRenew = false}) async {
    final c = KaraColors.of(context);
    final catObj = divarCategoryById(_category);
    HapticFeedback.heavyImpact();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35), width: 1.4),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 12)),
              BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.16), blurRadius: 20, offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.4), blurRadius: 18, offset: const Offset(0, 6))],
                ),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 38),
              ).animate().scale(begin: const Offset(0.5, 0.5), end: const Offset(1, 1), duration: 420.ms, curve: Curves.easeOutBack),
              const SizedBox(height: 14),
              Text(
                isRenew ? 'درخواست ویرایش و تمدید آگهی ارسال شد' : 'آگهی شما برای مدیریت ارسال شد',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900, color: c.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                isRenew
                    ? 'ویرایش‌ها و درخواست تمدید ۳۰ روزه شما برای مدیریت ارسال شد. پس از تأیید ادمین، آگهی مجدداً با مهلت ۳۰ روزه در اپ نمایش داده می‌شود و اعلان آن برای شما ارسال خواهد شد.'
                    : 'جزئیات آگهی و مشخصات شما هم‌اکنون در پنل مدیریت ثبت شد. پس از بررسی و تأیید ادمین، آگهی بلافاصله با اعتبار ۳۰ روزه منتشر می‌شود و اعلان آن به‌صورت آنی برای شما ارسال خواهد شد.',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.8, height: 1.65, color: c.textSecondary),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Column(
                  children: [
                    _summaryRow(c, 'عنوان آگهی', _titleCtrl.text.trim()),
                    _summaryRow(c, 'دسته‌بندی', catObj.label),
                    if (_location != null && _location!.city.isNotEmpty)
                      _summaryRow(c, 'موقعیت', '${_location!.city}${_location!.neighborhood.isNotEmpty ? ' · ${_location!.neighborhood}' : ''}'),
                    if (adId != null)
                      _summaryRow(c, 'کد پیگیری', '#${faFormatInt(int.tryParse('$adId') ?? 0)}'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text(
                  'متوجه شدم',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 240.ms).scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1), curve: Curves.easeOutBack),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    const titles = ['ثبت آگهی', 'مشخصات آگهی', 'مکان آگهی', 'قیمت و تماس'];

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () {
            if (_step > 0) {
              setState(() => _step--);
            } else {
              Navigator.pop(context);
            }
          },
          icon: Icon(_step > 0 ? Icons.arrow_back_rounded : Icons.close_rounded, color: c.textPrimary),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(titles[_step], style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
            Text(
              'مرحله ${faFormatInt(_step + 1)} از ۴',
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: c.danger),
            ),
          ],
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: (_step + 1) / 4),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            builder: (_, val, __) => LinearProgressIndicator(
              value: val,
              minHeight: 3.5,
              backgroundColor: c.cardBorder,
              valueColor: AlwaysStoppedAnimation<Color>(c.danger),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              child: ListView(
                key: ValueKey('wizard_step_$_step'),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: _step == 0
                    ? _buildStep0(c, baseUrl)
                    : (_step == 1
                        ? _buildStep1(c)
                        : (_step == 2 ? _buildStep2(c) : _buildStep3(c))),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.cardBorder))),
            child: SafeArea(
              top: false,
              child: FilledButton(
                onPressed: _submitting ? null : _next,
                style: FilledButton.styleFrom(
                  backgroundColor: c.danger,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                child: _submitting
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.3, color: Colors.white))
                    : Text(_step < 3 ? 'بعدی' : 'ثبت نهایی آگهی', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStep0(KaraColors c, String baseUrl) {
    final titleLen = _titleCtrl.text.trim().length;
    final descLen = _descCtrl.text.trim().length;
    final titleOk = titleLen >= 5;
    final descOk = descLen >= 10;

    return [
      // Dark smart intro banner
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: c.danger.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.danger.withValues(alpha: 0.45)),
              ),
              child: Icon(Icons.auto_awesome_rounded, color: c.danger, size: 22)
                  .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                  .scale(begin: const Offset(0.95, 0.95), end: const Offset(1.08, 1.08), duration: 1500.ms),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'آگهی حرفه‌ای و پربازدید بسازید',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'تصاویر باکیفیت و عنوان واضح تا ۳ برابر بیشتر دیده می‌شوند.',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: Colors.white.withValues(alpha: 0.72)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

      // Smart Photos Card
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _images.isNotEmpty ? c.danger.withValues(alpha: 0.35) : c.cardBorder),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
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
                    color: c.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(Icons.photo_library_rounded, size: 19, color: c.danger),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('تصاویر آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                      Text('اولین عکس به‌عنوان کاور آگهی نمایش داده می‌شود', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, color: c.textSecondary)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: _images.isNotEmpty ? c.danger.withValues(alpha: 0.12) : c.surface,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: _images.isNotEmpty ? c.danger.withValues(alpha: 0.3) : c.cardBorder),
                  ),
                  child: Text(
                    '${faFormatInt(_images.length)} / ۱۰',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w800, color: _images.isNotEmpty ? c.danger : c.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 110,
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                children: [
                  GestureDetector(
                    onTap: _uploading ? null : _pickPhotos,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [c.danger.withValues(alpha: 0.08), c.surface],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.danger.withValues(alpha: 0.55), width: 1.5),
                      ),
                      child: _uploading
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: c.danger)),
                                const SizedBox(height: 8),
                                Text('در حال آپلود...', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, fontWeight: FontWeight.w700, color: c.danger)),
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: c.danger.withValues(alpha: 0.14),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.add_a_photo_rounded, size: 21, color: c.danger),
                                ),
                                const SizedBox(height: 7),
                                Text('انتخاب عکس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                              ],
                            ),
                    ),
                  ),
                  ..._images.asMap().entries.map((e) => Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Stack(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: e.key == 0 ? c.danger : c.cardBorder, width: e.key == 0 ? 1.8 : 1),
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 3))],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Image.network(
                                  resolveAdImageUrl(baseUrl, e.value),
                                  width: 110,
                                  height: 110,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    width: 110,
                                    height: 110,
                                    color: c.surface,
                                    child: Icon(Icons.broken_image_outlined, color: c.textSecondary),
                                  ),
                                ),
                              ),
                            ),
                            if (e.key == 0)
                              Positioned(
                                bottom: 6,
                                right: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                  decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(8)),
                                  child: const Text('کاور', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.w800)),
                                ),
                              ),
                            Positioned(
                              top: 6,
                              left: 6,
                              child: InkWell(
                                onTap: () => setState(() => _images.removeAt(e.key)),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                  child: const Icon(Icons.close_rounded, color: Colors.white, size: 13),
                                ),
                              ),
                            ),
                          ],
                        ).animate().scale(begin: const Offset(0.88, 0.88), end: const Offset(1, 1), curve: Curves.easeOutBack),
                      )),
                ],
              ),
            ),
          ],
        ),
      ).animate(delay: 60.ms).fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

      const SizedBox(height: 14),

      // Smart Title Card
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: titleOk ? const Color(0xFF10B981).withValues(alpha: 0.5) : c.cardBorder),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: const Color(0xFF3B82F6).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.title_rounded, size: 19, color: Color(0xFF3B82F6)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('عنوان آگهی *', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: titleOk
                      ? const Icon(Icons.check_circle_rounded, key: ValueKey('ok'), size: 18, color: Color(0xFF10B981))
                      : Text(
                          '${faFormatInt(titleLen)} / ۷۰',
                          key: const ValueKey('cnt'),
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textSecondary),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              maxLength: 70,
              onChanged: (_) => setState(() {}),
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary),
              decoration: InputDecoration(
                counterText: '',
                hintText: 'مثلاً: آیفون ۱۵ پرو مکس ۲۵۶ گیگ در حد نو',
                hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary.withValues(alpha: 0.7)),
                filled: true,
                fillColor: c.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.danger, width: 1.5)),
              ),
            ),
          ],
        ),
      ).animate(delay: 120.ms).fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

      const SizedBox(height: 14),

      // Smart Description Card
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: descOk ? const Color(0xFF10B981).withValues(alpha: 0.5) : c.cardBorder),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: const Color(0xFF8B5CF6).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.description_rounded, size: 19, color: Color(0xFF8B5CF6)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('توضیحات آگهی *', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                ),
                Text(
                  '${faFormatInt(descLen)} کاراکتر',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: descOk ? const Color(0xFF10B981) : c.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 5,
              onChanged: (_) => setState(() {}),
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, height: 1.65, color: c.textPrimary),
              decoration: InputDecoration(
                hintText: 'وضعیت کالا، ویژگی‌های مهم، دلیل فروش و شرایط معامله را شفاف بنویسید...',
                hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary.withValues(alpha: 0.7)),
                filled: true,
                fillColor: c.surface,
                contentPadding: const EdgeInsets.all(14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.danger, width: 1.5)),
              ),
            ),
          ],
        ),
      ).animate(delay: 180.ms).fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),
    ];
  }

  List<Widget> _buildStep1(KaraColors c) {
    final fields = divarSpecsForCategory(_category);
    final catObj = divarCategoryById(_category);
    final filledCount = fields.where((f) => (_specValues[f.key]?.isNotEmpty ?? false)).length;
    final isGoods = !const {'jobs', 'services', 'social'}.contains(_category);

    return [
      // Smart active category banner
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: catObj.color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: catObj.color.withValues(alpha: 0.5)),
              ),
              child: Icon(catObj.icon, color: catObj.color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'دسته فعال: ${catObj.label}',
                    style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'مشخصات اختصاصی بر اساس دسته انتخاب‌شده نمایش داده می‌شود',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: Colors.white.withValues(alpha: 0.72)),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: catObj.color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '${faFormatInt(filledCount)}/${faFormatInt(fields.length)}',
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w900, color: catObj.color),
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

      // Sleek tappable category selector card (opens animated modal sheet)
      Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            HapticFeedback.lightImpact();
            _openCategorySheet();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [catObj.color.withValues(alpha: 0.10), c.card],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: catObj.color.withValues(alpha: 0.5), width: 1.5),
              boxShadow: [BoxShadow(color: catObj.color.withValues(alpha: 0.12), blurRadius: 14, offset: const Offset(0, 5))],
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: catObj.color,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [BoxShadow(color: catObj.color.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3))],
                  ),
                  child: Icon(catObj.icon, size: 23, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('دسته‌بندی آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
                      const SizedBox(height: 2),
                      Text(
                        catObj.label,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: catObj.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('تغییر', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: catObj.color)),
                      const SizedBox(width: 2),
                      Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: catObj.color),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ).animate(delay: 60.ms).fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

      const SizedBox(height: 14),

      // Category-specific specs card
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        child: Container(
          key: ValueKey('specs_$_category'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.cardBorder),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.tune_rounded, size: 18, color: catObj.color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'جزئیات تخصصی ${catObj.label}',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                    ),
                  ),
                  Text(
                    '${faFormatInt(fields.length)} مورد',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < fields.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _openOptionSheet(fields[i]);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                      decoration: BoxDecoration(
                        color: (_specValues[fields[i].key]?.isNotEmpty ?? false)
                            ? catObj.color.withValues(alpha: 0.07)
                            : c.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: (_specValues[fields[i].key]?.isNotEmpty ?? false)
                              ? catObj.color.withValues(alpha: 0.45)
                              : c.cardBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            (_specValues[fields[i].key]?.isNotEmpty ?? false)
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            size: 16,
                            color: (_specValues[fields[i].key]?.isNotEmpty ?? false)
                                ? catObj.color
                                : c.textSecondary.withValues(alpha: 0.55),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              '${fields[i].label}${fields[i].required ? ' *' : ''}',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              (_specValues[fields[i].key]?.isNotEmpty ?? false) ? _specValues[fields[i].key]! : 'انتخاب کنید',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontFamilyFallback: const ['Shabnam'],
                                fontSize: 12,
                                fontWeight: (_specValues[fields[i].key]?.isNotEmpty ?? false) ? FontWeight.w800 : FontWeight.w500,
                                color: (_specValues[fields[i].key]?.isNotEmpty ?? false) ? catObj.color : c.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.keyboard_arrow_down_rounded, size: 19, color: (_specValues[fields[i].key]?.isNotEmpty ?? false) ? catObj.color : c.textSecondary),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),

      if (isGoods) ...[
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            children: [
              CheckboxListTile(
                title: Text('امکان فروش به‌صورت قسطی هم وجود دارد', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textPrimary)),
                value: _installment,
                activeColor: catObj.color,
                onChanged: (v) => setState(() => _installment = v ?? false),
              ),
              Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
              CheckboxListTile(
                title: Text('قیمت مقطوع است', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textPrimary)),
                value: _fixedPrice,
                activeColor: catObj.color,
                onChanged: (v) => setState(() => _fixedPrice = v ?? false),
              ),
              Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
              CheckboxListTile(
                title: Text('مایل به معاوضه هستم', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textPrimary)),
                value: _exchangeable,
                activeColor: catObj.color,
                onChanged: (v) => setState(() => _exchangeable = v ?? false),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _buildStep2(KaraColors c) {
    final loc = _location;
    final exact = loc?.exact ?? true;
    return [
      // Dark smart location banner
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: c.danger.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.danger.withValues(alpha: 0.45)),
              ),
              child: Icon(Icons.location_on_rounded, color: c.danger, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'موقعیت دقیق آگهی روی نقشه واقعی',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    loc != null
                        ? '${loc.city}${loc.neighborhood.isNotEmpty ? ' · ${loc.neighborhood}' : ''}'
                        : 'نقشه را جابه‌جا کنید یا دکمه مکان‌یاب (GPS) را بزنید',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: Colors.white.withValues(alpha: 0.75)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

      // Real interactive OpenStreetMap with pinch-zoom + live GPS pulsing dot
      IranOsmMapWidget(
        initialLat: loc?.lat ?? 36.9022,
        initialLng: loc?.lng ?? 50.6584,
        onLocationChanged: (picked) {
          setState(() {
            _location = DivarLocationResult(
              city: picked.city.isNotEmpty ? picked.city : picked.province,
              neighborhood: picked.neighborhood,
              lat: picked.lat,
              lng: picked.lng,
              exact: exact,
            );
          });
        },
      ),

      const SizedBox(height: 14),

      // Exact vs Approximate smart toggle card
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.cardBorder),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 3))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'نحوه نمایش موقعیت برای کاربران',
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _location = DivarLocationResult(
                          city: loc?.city ?? '',
                          neighborhood: loc?.neighborhood ?? '',
                          lat: loc?.lat ?? 36.9022,
                          lng: loc?.lng ?? 50.6584,
                          exact: true,
                        );
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                      decoration: BoxDecoration(
                        gradient: exact
                            ? LinearGradient(colors: [c.danger, c.danger.withValues(alpha: 0.85)])
                            : null,
                        color: exact ? null : c.surface,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: exact ? c.danger : c.cardBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.location_on_rounded, size: 17, color: exact ? Colors.white : c.textSecondary),
                          const SizedBox(width: 6),
                          Text(
                            'موقعیت دقیق',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: exact ? Colors.white : c.textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _location = DivarLocationResult(
                          city: loc?.city ?? '',
                          neighborhood: loc?.neighborhood ?? '',
                          lat: loc?.lat ?? 36.9022,
                          lng: loc?.lng ?? 50.6584,
                          exact: false,
                        );
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                      decoration: BoxDecoration(
                        gradient: !exact
                            ? LinearGradient(colors: [c.danger, c.danger.withValues(alpha: 0.85)])
                            : null,
                        color: !exact ? null : c.surface,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: !exact ? c.danger : c.cardBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.radar_rounded, size: 17, color: !exact ? Colors.white : c.textSecondary),
                          const SizedBox(width: 6),
                          Text(
                            'محدوده حدودی',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: !exact ? Colors.white : c.textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildStep3(KaraColors c) {
    final catObj = divarCategoryById(_category);
    final rawAscii = _priceCtrl.text
        .replaceAllMapped(RegExp(r'[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}')
        .replaceAll(RegExp(r'[^0-9]'), '');
    final priceNum = int.tryParse(rawAscii) ?? 0;
    final isNegotiable = priceNum <= 0;

    return [
      // Dark smart banner
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
              ),
              child: const Icon(Icons.payments_rounded, color: Color(0xFF34D399), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'گام آخر: قیمت‌گذاری و تماس',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'جزئیات نهایی را بررسی و آگهی خود را برای انتشار ارسال کنید',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: Colors.white.withValues(alpha: 0.72)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

      // Smart Ad Registration Fee & Bump Card (only when enabled by admin)
      if (widget.existingAd == null && (_feeEnabled || _bumpEnabled)) ...[
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _totalPayableFee > 0
                  ? const Color(0xFFF59E0B).withValues(alpha: 0.45)
                  : const Color(0xFF10B981).withValues(alpha: 0.35),
            ),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 3))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.payments_rounded, size: 17, color: Color(0xFFF59E0B)),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text('هزینه ثبت و نردبان آگهی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (_currentCategoryFee > 0 ? const Color(0xFFF59E0B) : const Color(0xFF10B981)).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _currentCategoryFee > 0 ? '${faFormatInt(_currentCategoryFee)} ت' : 'رایگان',
                      style: TextStyle(
                        fontFamily: 'Shabnam',
                        fontSize: 10.6,
                        fontWeight: FontWeight.w800,
                        color: _currentCategoryFee > 0 ? const Color(0xFFD97706) : const Color(0xFF10B981),
                      ),
                    ),
                  ),
                ],
              ),
              if (_bumpEnabled) ...[
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _wantBump = !_wantBump),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    decoration: BoxDecoration(
                      color: _wantBump
                          ? const Color(0xFF0EA5E9).withValues(alpha: 0.14)
                          : c.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _wantBump ? const Color(0xFF0EA5E9) : c.cardBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _wantBump ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                          color: _wantBump ? const Color(0xFF0EA5E9) : c.textSecondary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('نردبان کردن هم‌زمان آگهی ⭐', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w800, color: c.textPrimary)),
                              Text('نمایش ویژه در بالای لیست آگهی‌ها پس از تأیید', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: c.textSecondary)),
                            ],
                          ),
                        ),
                        Text(
                          '+${faFormatInt(_bumpFee)} ت',
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF0EA5E9)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (_totalPayableFee > 0) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('جمع قابل پرداخت:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w700, color: c.textPrimary)),
                      Text('${faFormatInt(_totalPayableFee)} تومان', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900, color: Color(0xFF10B981))),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.05, end: 0),
      ],

      // Smart Price Card
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.cardBorder),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.sell_rounded, size: 18, color: Color(0xFF10B981)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('قیمت آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                ),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _priceCtrl.clear());
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isNegotiable ? const Color(0xFF10B981).withValues(alpha: 0.14) : c.surface,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: isNegotiable ? const Color(0xFF10B981) : c.cardBorder),
                    ),
                    child: Text(
                      'توافقی',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontFamilyFallback: const ['Shabnam'],
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isNegotiable ? const Color(0xFF10B981) : c.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _priceCtrl,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              onChanged: (_) => setState(() {}),
              inputFormatters: [_DivarFaPriceFormatter()],
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary),
              decoration: InputDecoration(
                hintText: 'مبلغ را وارد کنید (خالی = توافقی)',
                hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary.withValues(alpha: 0.75)),
                suffixIcon: Container(
                  margin: const EdgeInsets.only(left: 8, top: 6, bottom: 6, right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.textSecondary)),
                    ],
                  ),
                ),
                suffixIconConstraints: const BoxConstraints(minHeight: 32, minWidth: 56),
                filled: true,
                fillColor: c.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.5)),
              ),
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Row(
                key: ValueKey(priceNum),
                children: [
                  Icon(Icons.info_outline_rounded, size: 14, color: isNegotiable ? c.textSecondary : const Color(0xFF10B981)),
                  const SizedBox(width: 5),
                  Text(
                    isNegotiable ? 'در آگهی به‌صورت «توافقی» نمایش داده می‌شود.' : 'نمایش نهایی: ${faFormatInt(priceNum)} تومان',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontFamilyFallback: const ['Shabnam'],
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isNegotiable ? c.textSecondary : const Color(0xFF10B981),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ).animate(delay: 60.ms).fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

      const SizedBox(height: 14),

      // Smart Contact Card
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.cardBorder),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: const Color(0xFF3B82F6).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.phone_in_talk_rounded, size: 18, color: Color(0xFF3B82F6)),
                ),
                const SizedBox(width: 10),
                Text('اطلاعات تماس با آگهی‌دهنده', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
              ],
            ),
            const SizedBox(height: 12),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: _hidePhone ? 0.45 : 1.0,
              child: TextField(
                controller: _phoneCtrl,
                enabled: !_hidePhone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                style: TextStyle(fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary),
                decoration: InputDecoration(
                  hintText: '09xxxxxxxxx',
                  prefixIcon: Icon(Icons.smartphone_rounded, color: c.textSecondary, size: 20),
                  filled: true,
                  fillColor: c.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.5)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _hidePhone ? c.danger.withValues(alpha: 0.08) : c.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: _hidePhone ? c.danger.withValues(alpha: 0.35) : c.cardBorder),
              ),
              child: Row(
                children: [
                  Icon(Icons.chat_bubble_outline_rounded, size: 17, color: _hidePhone ? c.danger : c.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'شماره نمایش داده نشود (فقط چت درون‌برنامه‌ای)',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                    ),
                  ),
                  Switch.adaptive(
                    value: _hidePhone,
                    activeColor: c.danger,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _hidePhone = v;
                        if (v) _enableChat = true;
                      });
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _enableChat ? const Color(0xFF10B981).withValues(alpha: 0.08) : c.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: _enableChat ? const Color(0xFF10B981).withValues(alpha: 0.4) : c.cardBorder),
              ),
              child: Row(
                children: [
                  Icon(
                    _enableChat ? Icons.forum_rounded : Icons.forum_outlined,
                    size: 18,
                    color: _enableChat ? const Color(0xFF10B981) : c.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'فعال‌سازی چت درون‌برنامه‌ای',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.8, fontWeight: FontWeight.w800, color: c.textPrimary),
                        ),
                        Text(
                          _enableChat ? 'کاربران می‌توانند مستقیماً در کارا پیام دهند' : 'فقط از طریق شماره تماس پاسخ می‌دهید',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.8, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _enableChat,
                    activeColor: const Color(0xFF10B981),
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _enableChat = v;
                        if (!v && _hidePhone) {
                          _hidePhone = false;
                          karaToast(context, 'برای غیرفعال‌کردن چت، نمایش شماره تماس فعال شد.');
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ).animate(delay: 120.ms).fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

      const SizedBox(height: 14),

      // Live summary preview card
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: catObj.color.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.preview_rounded, size: 17, color: catObj.color),
                const SizedBox(width: 6),
                Text('خلاصه آگهی شما قبل از ثبت', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
              ],
            ),
            const SizedBox(height: 10),
            _summaryRow(c, 'عنوان', _titleCtrl.text.trim().isEmpty ? '—' : _titleCtrl.text.trim()),
            _summaryRow(c, 'دسته‌بندی', catObj.label),
            _summaryRow(c, 'تصاویر', '${faFormatInt(_images.length)} تصویر'),
            _summaryRow(c, 'موقعیت', _location == null ? '—' : '${_location!.city}${_location!.neighborhood.isNotEmpty ? ' · ${_location!.neighborhood}' : ''}'),
            _summaryRow(c, 'قیمت', isNegotiable ? 'توافقی' : '${faFormatInt(priceNum)} تومان'),
            _summaryRow(
              c,
              'نحوه تماس',
              _enableChat && !_hidePhone
                  ? 'چت + تماس تلفنی'
                  : (_enableChat ? 'فقط چت درون‌برنامه‌ای' : 'فقط تماس تلفنی'),
            ),
          ],
        ),
      ).animate(delay: 180.ms).fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

      const SizedBox(height: 14),

      // Trust notice
      Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFF10B981).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            const Icon(Icons.verified_user_rounded, color: Color(0xFF10B981), size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'آگهی پس از بررسی مدیریت با اعتبار ۳۰ روزه منتشر می‌شود و اعلان آن به‌صورت آنی برای شما ارسال خواهد شد.',
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.2, height: 1.55, fontWeight: FontWeight.w600, color: c.textPrimary),
              ),
            ),
          ],
        ),
      ).animate(delay: 220.ms).fadeIn(duration: 240.ms),
    ];
  }

  Widget _summaryRow(KaraColors c, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.8, fontWeight: FontWeight.w800, color: c.textPrimary),
              ),
            ),
          ],
        ),
      );
}

class _DivarFaPriceFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final ascii = newValue.text
        .replaceAllMapped(RegExp(r'[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}')
        .replaceAll(RegExp(r'[^0-9]'), '');
    if (ascii.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    final buf = StringBuffer();
    for (var i = 0; i < ascii.length; i++) {
      if (i > 0 && (ascii.length - i) % 3 == 0) buf.write(',');
      buf.write(ascii[i]);
    }
    final fa = faDigits(buf.toString());
    return TextEditingValue(text: fa, selection: TextSelection.collapsed(offset: fa.length));
  }
}
