import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import 'divar_chat_screen.dart';
import 'divar_data.dart';
import 'divar_map_picker.dart';

class DivarAdDetailScreen extends StatefulWidget {
  final int adId;
  final Map<String, dynamic>? initialAd;
  const DivarAdDetailScreen({super.key, required this.adId, this.initialAd});

  @override
  State<DivarAdDetailScreen> createState() => _DivarAdDetailScreenState();
}

class _DivarAdDetailScreenState extends State<DivarAdDetailScreen> {
  Map<String, dynamic> _ad = const {};
  bool _loading = true;
  bool _fav = false;
  int _imgIndex = 0;
  String _note = '';
  final _pageCtrl = PageController();

  @override
  void initState() {
    super.initState();
    if (widget.initialAd != null) {
      _ad = Map<String, dynamic>.from(widget.initialAd!);
      _fav = _ad['favorite'] == true;
      _loading = false;
    }
    _load();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.getClassified(widget.adId);
      if (!mounted) return;
      setState(() {
        _ad = data;
        _fav = data['favorite'] == true;
        _loading = false;
      });
      if (app.isLoggedIn && !app.isGuest) {
        try {
          final nRes = await app.api.getClassifiedNotes();
          final notes = (nRes['notes'] as Map?) ?? const {};
          final cur = notes['${widget.adId}'];
          if (cur is Map && mounted) {
            setState(() => _note = '${cur['text'] ?? ''}');
          }
        } catch (_) {}
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFav() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      karaToast(context, 'برای نشان کردن آگهی ابتدا وارد حساب شوید.', error: true);
      return;
    }
    final next = !_fav;
    setState(() => _fav = next);
    try {
      await app.api.favoriteClassified(widget.adId, next);
      if (mounted) karaToast(context, next ? 'آگهی نشان شد.' : 'از نشان‌ها حذف شد.');
    } catch (_) {
      if (mounted) setState(() => _fav = !next);
    }
  }

  Future<void> _editNote() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      karaToast(context, 'برای ثبت یادداشت ابتدا وارد حساب شوید.', error: true);
      return;
    }
    final c = KaraColors.of(context);
    final ctrl = TextEditingController(text: _note);
    final res = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
              const SizedBox(height: 14),
              Text('یادداشت شخصی برای این آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
              const SizedBox(height: 6),
              Text('این یادداشت فقط برای خودتان نمایش داده می‌شود.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 3,
                autofocus: true,
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, color: c.textPrimary),
                decoration: InputDecoration(hintText: 'مثلاً قیمت توافق‌شده یا ساعت بازدید...'),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                style: FilledButton.styleFrom(backgroundColor: c.primary, minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: const Text('ذخیره یادداشت', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
    ctrl.dispose();
    if (res == null || !mounted) return;
    try {
      await app.api.saveClassifiedNote(widget.adId, res);
      if (mounted) {
        setState(() => _note = res);
        karaToast(context, res.isEmpty ? 'یادداشت حذف شد.' : 'یادداشت ذخیره شد.');
      }
    } catch (_) {}
  }

  void _openContactSheet() {
    final c = KaraColors.of(context);
    final phone = '${_ad['contact_phone'] ?? (_ad['seller'] is Map ? (_ad['seller'] as Map)['phone'] : '') ?? ''}'.trim();
    final sellerName = '${(_ad['seller'] is Map ? (_ad['seller'] as Map)['name'] : '') ?? 'فروشنده'}'.trim();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF2563EB).withValues(alpha: 0.25)),
                ),
                child: Text(
                  'برای هر نوع پرداخت (بیعانه یا کل مبلغ)، توصیه می‌کنیم از «پرداخت امن کارا» استفاده کنید.',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, height: 1.55, color: c.textPrimary),
                ),
              ),
              const SizedBox(height: 14),
              Text('اطلاعات تماس — $sellerName', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textSecondary)),
              const SizedBox(height: 10),
              if (phone.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
                  child: Text(
                    'فروشنده شماره تماس را مخفی کرده است. می‌توانید از طریق دکمه «چت» پیام بفرستید.',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary),
                  ),
                )
              else ...[
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  tileColor: c.card,
                  leading: Icon(Icons.call_rounded, color: c.success),
                  title: Text('تماس تلفنی با ${faDigits(phone)}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                  onTap: () => launchUrl(Uri.parse('tel:$phone')),
                ),
                const SizedBox(height: 8),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  tileColor: c.card,
                  leading: Icon(Icons.sms_rounded, color: c.primary),
                  title: Text('ارسال پیامک به ${faDigits(phone)}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                  onTap: () => launchUrl(Uri.parse('sms:$phone')),
                ),
                const SizedBox(height: 8),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  tileColor: c.card,
                  leading: Icon(Icons.copy_rounded, color: c.textSecondary),
                  title: Text('کپی شماره تماس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary)),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: phone));
                    Navigator.pop(ctx);
                    karaToast(context, 'شماره تماس کپی شد.');
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openReportDialog() {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      karaToast(context, 'برای گزارش آگهی ابتدا وارد حساب شوید.', error: true);
      return;
    }
    final c = KaraColors.of(context);
    const reasons = ['کلاهبرداری یا مشکوک', 'اطلاعات نادرست', 'قیمت غیرواقعی', 'محتوای نامناسب', 'آگهی تکراری'];
    String chosen = reasons.first;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: c.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('گزارش تخلف آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: reasons
                .map((r) => RadioListTile<String>(
                      dense: true,
                      title: Text(r, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary)),
                      value: r,
                      groupValue: chosen,
                      activeColor: c.danger,
                      onChanged: (v) => setS(() => chosen = v ?? r),
                    ))
                .toList(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam']))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: c.danger),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  final res = await app.api.reportClassified(widget.adId, chosen);
                  if (mounted) karaToast(context, '${res['message'] ?? 'گزارش شما ثبت شد.'}');
                } catch (_) {}
              },
              child: const Text('ثبت گزارش', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  void _openChat() {
    final specs = (_ad['specs'] is Map) ? Map<String, dynamic>.from(_ad['specs'] as Map) : const <String, dynamic>{};
    if (specs['chat_enabled'] == false) {
      karaToast(context, 'چت برای این آگهی غیرفعال است. از طریق تماس تلفنی ارتباط بگیرید.', error: true);
      return;
    }
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      karaToast(context, 'برای چت با فروشنده ابتدا وارد حساب شوید.', error: true);
      return;
    }
    final imgs = ((_ad['images'] as List?) ?? const []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
    final sellerName = '${(_ad['seller'] is Map ? (_ad['seller'] as Map)['name'] : '') ?? 'فروشنده'}'.trim();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DivarChatScreen(
          adId: widget.adId,
          adTitle: '${_ad['title'] ?? 'آگهی'}',
          adPrice: int.tryParse('${_ad['price'] ?? 0}') ?? 0,
          adImage: imgs.isNotEmpty ? imgs.first : '',
          peerName: sellerName,
        ),
      ),
    );
  }

  void _openImageLightbox(List<String> urls, int startIdx) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.95),
      builder: (ctx) => Stack(
        children: [
          PageView.builder(
            controller: PageController(initialPage: startIdx),
            itemCount: urls.length,
            itemBuilder: (_, i) => Center(
              child: InteractiveViewer(minScale: 0.8, maxScale: 4.5, child: Image.network(urls[i], fit: BoxFit.contain)),
            ),
          ),
          Positioned(
            top: 28,
            left: 16,
            child: IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    if (_loading && _ad.isEmpty) {
      return Scaffold(backgroundColor: c.bg, body: Center(child: CircularProgressIndicator(color: c.danger)));
    }
    final cat = divarCategoryById('${_ad['category'] ?? ''}');
    final rawImgs = ((_ad['images'] as List?) ?? const []).map((e) => resolveAdImageUrl(baseUrl, '$e')).where((e) => e.isNotEmpty).toList();
    final specs = (_ad['specs'] as Map?)?.map((k, v) => MapEntry('$k', v)) ?? const <String, dynamic>{};
    final title = '${_ad['title'] ?? ''}';
    final city = '${_ad['city'] ?? ''}'.trim();
    final nb = '${_ad['neighborhood'] ?? ''}'.trim();
    final price = num.tryParse('${_ad['price'] ?? 0}') ?? 0;
    final desc = '${_ad['description'] ?? ''}'.trim();
    final timeStr = relativeAdTime('${_ad['created_at'] ?? ''}', '${_ad['created_jalali'] ?? ''}');
    final lat = (specs['lat'] as num?)?.toDouble();
    final lng = (specs['lng'] as num?)?.toDouble();
    final locExact = specs['loc_exact'] == true;

    // 3-column key stats based on category specs
    final statTriples = <({String label, String value})>[];
    if ('${specs['mileage'] ?? ''}'.isNotEmpty) statTriples.add((label: 'کارکرد', value: faFormatInt(num.tryParse('${specs['mileage']}') ?? 0)));
    if (cat.id != 'real_estate' && '${specs['storage'] ?? ''}'.isNotEmpty) statTriples.add((label: 'حافظه', value: '${specs['storage']}'));
    if ('${specs['area'] ?? ''}'.isNotEmpty) statTriples.add((label: 'متراژ', value: '${faFormatInt(num.tryParse('${specs['area']}') ?? 0)} م'));
    if ('${specs['year'] ?? ''}'.isNotEmpty) statTriples.add((label: 'مدل / ساخت', value: '${specs['year']}'));
    if ('${specs['ram'] ?? ''}'.isNotEmpty) statTriples.add((label: 'رم', value: '${specs['ram']}'));
    if ('${specs['rooms'] ?? ''}'.isNotEmpty) statTriples.add((label: 'اتاق', value: '${specs['rooms']}'));
    if ('${specs['color'] ?? ''}'.isNotEmpty) statTriples.add((label: 'رنگ', value: '${specs['color']}'));
    if ('${specs['condition'] ?? ''}'.isNotEmpty && statTriples.length < 3) statTriples.add((label: 'وضعیت', value: '${specs['condition']}'));
    final topStats = statTriples.take(3).toList();

    // Seller evaluation checklist (vehicles)
    final evalRows = <({String label, String value})>[
      if ('${specs['engine'] ?? ''}'.isNotEmpty) (label: 'موتور', value: '${specs['engine']}'),
      if ('${specs['chassis'] ?? ''}'.isNotEmpty) (label: 'وضعیت شاسی‌ها', value: '${specs['chassis']}'),
      if ('${specs['body'] ?? ''}'.isNotEmpty) (label: 'بدنه', value: '${specs['body']}'),
      if ('${specs['gearbox'] ?? ''}'.isNotEmpty) (label: 'گیربکس', value: '${specs['gearbox']}'),
    ];
    final evalKeys = <String>{
      if ('${specs['engine'] ?? ''}'.isNotEmpty) 'engine',
      if ('${specs['chassis'] ?? ''}'.isNotEmpty) 'chassis',
      if ('${specs['body'] ?? ''}'.isNotEmpty) 'body',
      if ('${specs['gearbox'] ?? ''}'.isNotEmpty) 'gearbox',
    };

    // Show ALL registered spec fields in order, using exact category labels + fallback map
    const skipMetaKeys = <String>{
      'lat',
      'lng',
      'loc_exact',
      'chat_enabled',
      'call_enabled',
      'hide_phone',
      'images',
      'contact_phone',
      'fixed_price',
      'installment',
      'exchangeable',
    };
    final catFields = divarSpecsForCategory(cat.id);
    final fallbackLabels = <String, String>{};
    for (final dc in kDivarCategories) {
      for (final f in divarSpecsForCategory(dc.id)) {
        fallbackLabels.putIfAbsent(f.key, () => f.label);
      }
    }
    fallbackLabels.putIfAbsent('authenticity', () => 'اصالت کالا');

    String formatSpecValue(String key, dynamic raw) {
      if (raw == null) return '';
      if (raw is bool) return raw ? 'بله' : 'خیر';
      final s = '$raw'.trim();
      if (s.isEmpty) return '';
      if (key == 'area') {
        final n = num.tryParse(s);
        return n != null ? '${faFormatInt(n)} متر مربع' : s;
      }
      if (key == 'mileage') {
        final n = num.tryParse(s);
        return n != null ? '${faFormatInt(n)} کیلومتر' : s;
      }
      return s;
    }

    final detailRows = <({String label, String value})>[];
    final shownKeys = <String>{...evalKeys};
    for (final f in catFields) {
      if (shownKeys.contains(f.key)) continue;
      final val = formatSpecValue(f.key, specs[f.key]);
      if (val.isNotEmpty) {
        final cleanLabel = f.label.replaceAll(' (متر مربع)', '').replaceAll(' (کیلومتر)', '');
        detailRows.add((label: cleanLabel, value: val));
        shownKeys.add(f.key);
      }
    }
    for (final e in specs.entries) {
      if (skipMetaKeys.contains(e.key) || shownKeys.contains(e.key)) continue;
      if (e.value is Map || e.value is List) continue;
      final val = formatSpecValue(e.key, e.value);
      if (val.isEmpty) continue;
      final label = (fallbackLabels[e.key] ?? e.key)
          .replaceAll(' (متر مربع)', '')
          .replaceAll(' (کیلومتر)', '');
      detailRows.add((label: label, value: val));
      shownKeys.add(e.key);
    }
    if (specs['installment'] == true) detailRows.add((label: 'شرایط فروش', value: 'امکان فروش قسطی'));
    if (specs['fixed_price'] == true) detailRows.add((label: 'نوع قیمت', value: 'مقطوع'));
    if (specs['exchangeable'] == true) detailRows.add((label: 'معاوضه', value: 'مایل به معاوضه'));

    return Scaffold(
      backgroundColor: c.bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: rawImgs.isNotEmpty ? 300 : 80,
            pinned: true,
            backgroundColor: c.surface,
            surfaceTintColor: Colors.transparent,
            title: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, color: c.textPrimary),
            ),
            actions: [
              IconButton(
                onPressed: _toggleFav,
                icon: Icon(_fav ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: _fav ? c.danger : c.textPrimary),
              ),
              IconButton(
                onPressed: _editNote,
                icon: Icon(_note.isNotEmpty ? Icons.note_alt_rounded : Icons.note_add_outlined, color: _note.isNotEmpty ? c.primary : c.textPrimary),
              ),
              IconButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '$title — ${formatAdPriceFa(price)}'));
                  karaToast(context, 'لینک و مشخصات آگهی کپی شد.');
                },
                icon: Icon(Icons.share_rounded, color: c.textPrimary),
              ),
            ],
            flexibleSpace: rawImgs.isNotEmpty
                ? FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        PageView.builder(
                          controller: _pageCtrl,
                          itemCount: rawImgs.length,
                          onPageChanged: (i) => setState(() => _imgIndex = i),
                          itemBuilder: (_, i) => GestureDetector(
                            onTap: () => _openImageLightbox(rawImgs, i),
                            child: Hero(
                              tag: i == 0 ? 'ad_img_${widget.adId}' : 'ad_img_${widget.adId}_$i',
                              child: Image.network(rawImgs[i], fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: c.card, child: Icon(Icons.broken_image_rounded, size: 48, color: c.textSecondary))),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 14,
                          right: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(10)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.photo_library_outlined, color: Colors.white, size: 14),
                                const SizedBox(width: 5),
                                Text('${faFormatInt(_imgIndex + 1)} / ${faFormatInt(rawImgs.length)}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Colors.white, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : null,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Breadcrumb + Price
                  Row(
                    children: [
                      Icon(cat.icon, size: 15, color: cat.color),
                      const SizedBox(width: 5),
                      Text(cat.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: cat.color)),
                      const Spacer(),
                      Text(formatAdPriceFa(price), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900, color: c.danger)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 19, fontWeight: FontWeight.w900, color: c.textPrimary)),
                  const SizedBox(height: 6),
                  Text(
                    '$timeStr در ${city.isNotEmpty ? city : 'نامشخص'}${nb.isNotEmpty ? ' ($nb)' : ''}',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary),
                  ),
                  if (_note.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: c.primary.withValues(alpha: 0.3))),
                      child: Row(
                        children: [
                          Icon(Icons.note_alt_rounded, size: 17, color: c.primary),
                          const SizedBox(width: 8),
                          Expanded(child: Text('یادداشت شما: $_note', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textPrimary))),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  // Safety warning card
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => karaToast(context, 'هرگز پیش از بازدید حضوری و اطمینان کامل، بیعانه واریز نکنید.'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: c.warning, size: 20),
                          const SizedBox(width: 10),
                          Expanded(child: Text('زنگ خطرهای قبل از معامله', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700, color: c.textPrimary))),
                          Icon(Icons.chevron_left_rounded, color: c.textSecondary),
                        ],
                      ),
                    ),
                  ),
                  // 3-column key stats strip
                  if (topStats.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                      child: Row(
                        children: [
                          for (var i = 0; i < topStats.length; i++) ...[
                            if (i > 0) Container(width: 1, height: 32, color: c.cardBorder),
                            Expanded(
                              child: Column(
                                children: [
                                  Text(topStats[i].label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                                  const SizedBox(height: 4),
                                  Text(topStats[i].value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  // Spec table
                  if (detailRows.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                      child: Column(
                        children: [
                          for (var i = 0; i < detailRows.length; i++) ...[
                            if (i > 0) Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              child: Row(
                                children: [
                                  Text(detailRows[i].label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary)),
                                  const Spacer(),
                                  Text(detailRows[i].value, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  // Seller evaluation green checklist
                  if (evalRows.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text('ارزیابی فروشنده', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                      child: Column(
                        children: [
                          for (var i = 0; i < evalRows.length; i++) ...[
                            if (i > 0) Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  Icon(Icons.check_circle_outline_rounded, color: c.success, size: 20),
                                  const SizedBox(width: 8),
                                  Text(evalRows[i].label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                  const Spacer(),
                                  Text(evalRows[i].value, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  // Description
                  if (desc.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text('توضیحات', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
                    const SizedBox(height: 8),
                    Text(desc, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, height: 1.85, color: c.textPrimary)),
                  ],
                  // Map preview card
                  const SizedBox(height: 20),
                  DivarMapPreviewCard(city: city, neighborhood: nb, lat: lat, lng: lng, exact: locExact),
                  const SizedBox(height: 14),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _openReportDialog,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline_rounded, color: c.textSecondary, size: 20),
                          const SizedBox(width: 8),
                          Text('گزارش آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w600, color: c.textSecondary)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      // Sticky Bottom Actions: اطلاعات تماس + چت
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.cardBorder)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 12, offset: const Offset(0, -3))],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _openContactSheet,
                  style: FilledButton.styleFrom(
                    backgroundColor: c.danger,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('اطلاعات تماس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: _openChat,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.danger,
                    side: BorderSide(color: c.danger, width: 1.3),
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('چت', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
