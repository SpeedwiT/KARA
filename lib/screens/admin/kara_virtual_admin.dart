import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/any_file_picker.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';
import '../virtual/virtual_products_screen.dart';

/// Icon registry for virtual product categories & subcategories.
const _kVirtCatIcons = <({String key, IconData icon})>[
  (key: 'auto_awesome', icon: Icons.auto_awesome_rounded),
  (key: 'send', icon: Icons.send_rounded),
  (key: 'sports_esports', icon: Icons.sports_esports_rounded),
  (key: 'laptop_mac', icon: Icons.laptop_mac_rounded),
  (key: 'card_giftcard', icon: Icons.card_giftcard_rounded),
  (key: 'view_in_ar', icon: Icons.view_in_ar_rounded),
  (key: 'smart_toy', icon: Icons.smart_toy_rounded),
  (key: 'diamond', icon: Icons.diamond_rounded),
  (key: 'bolt', icon: Icons.bolt_rounded),
  (key: 'shield', icon: Icons.shield_rounded),
  (key: 'music_note', icon: Icons.music_note_rounded),
  (key: 'movie', icon: Icons.movie_rounded),
  (key: 'school', icon: Icons.school_rounded),
  (key: 'palette', icon: Icons.palette_rounded),
  (key: 'cloud', icon: Icons.cloud_rounded),
  (key: 'code', icon: Icons.code_rounded),
  (key: 'verified', icon: Icons.verified_rounded),
  (key: 'widgets', icon: Icons.widgets_rounded),
];

const _kVirtCatColors = <String>[
  '#7C3AED',
  '#4F46E5',
  '#0284C7',
  '#0F766E',
  '#10B981',
  '#EA580C',
  '#BE123C',
  '#475569',
];

IconData _virtIconByKey(String key) {
  for (final e in _kVirtCatIcons) {
    if (e.key == key) return e.icon;
  }
  return Icons.view_in_ar_rounded;
}

Color _virtColorFromHex(String hex) {
  final h = hex.replaceAll('#', '').trim();
  if (h.length == 6) {
    final v = int.tryParse('FF$h', radix: 16);
    if (v != null) return Color(v);
  }
  return const Color(0xFF6366F1);
}

/// Admin Manager for Virtual Products (AI, Telegram, Gaming, Software, Gift Cards).
class KaraVirtualAdminPanel extends StatefulWidget {
  const KaraVirtualAdminPanel({super.key});

  @override
  State<KaraVirtualAdminPanel> createState() => _KaraVirtualAdminPanelState();
}

class _KaraVirtualAdminPanelState extends State<KaraVirtualAdminPanel> {
  bool _loading = true;
  int _tab = 0; // 0: Products, 1: Categories, 2: Orders
  String _orderFilter = 'all';
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _orders = [];

  List<Map<String, dynamic>> get _mainCats =>
      _categories.where((c) => (int.tryParse('${c['parent_id'] ?? 0}') ?? 0) == 0).toList();

  List<Map<String, dynamic>> _subsOf(int parentId) =>
      _categories.where((c) => (int.tryParse('${c['parent_id'] ?? 0}') ?? 0) == parentId).toList();

  List<({String key, String label, IconData icon, List<Color> grad, String imageUrl, int id})> _allCatsForPicker() {
    final out = <({String key, String label, IconData icon, List<Color> grad, String imageUrl, int id})>[];
    final seen = <String>{};
    for (final c in _mainCats) {
      final k = '${c['key'] ?? ''}'.trim();
      if (k.isEmpty || seen.contains(k)) continue;
      seen.add(k);
      final col = _virtColorFromHex('${c['color'] ?? '#6366F1'}');
      out.add((
        key: k,
        label: '${c['title'] ?? k}',
        icon: _virtIconByKey('${c['icon'] ?? 'view_in_ar'}'),
        grad: [col, Color.lerp(col, const Color(0xFF0F172A), 0.25) ?? col],
        imageUrl: '${c['image_url'] ?? ''}'.trim(),
        id: int.tryParse('${c['id'] ?? 0}') ?? 0,
      ));
    }
    for (final d in kVirtualCategories) {
      if (d.key == 'all' || seen.contains(d.key)) continue;
      seen.add(d.key);
      out.add((key: d.key, label: d.label, icon: d.icon, grad: d.grad, imageUrl: '', id: 0));
    }
    return out;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _resolveUrl(String raw) {
    final u = raw.trim();
    if (u.isEmpty) return '';
    if (u.startsWith('http://') || u.startsWith('https://')) return u;
    final base = context.read<AppProvider>().api.baseUrl.replaceAll(RegExp(r'/+$'), '');
    return u.startsWith('/') ? '$base$u' : '$base/$u';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = context.read<AppProvider>().api;
    try {
      final pRes = await api.get('/api/admin/virtual/products');
      final oRes = await api.get('/api/admin/virtual/orders');
      List<Map<String, dynamic>> cats = _categories;
      try {
        final cRes = await api.get('/api/admin/virtual/categories');
        cats = ((cRes['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _products = ((pRes['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _categories = cats;
        _orders = ((oRes['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      });
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در دریافت محصولات مجازی', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? existing]) async {
    final titleCtrl = TextEditingController(text: '${existing?['title'] ?? ''}');
    final subCtrl = TextEditingController(text: '${existing?['subtitle'] ?? ''}');
    final descCtrl = TextEditingController(text: '${existing?['desc'] ?? ''}');
    final priceCtrl = TextEditingController(text: _formatPriceRaw('${existing?['price'] ?? ''}'));
    final oldCtrl = TextEditingController(text: _formatPriceRaw('${existing?['old_price'] ?? ''}'));
    final badgeCtrl = TextEditingController(text: '${existing?['badge'] ?? ''}');
    final deliveryCtrl = TextEditingController(text: '${existing?['delivery_time'] ?? 'تحویل آنی'}');
    final custLabelCtrl = TextEditingController(text: '${existing?['customer_field_label'] ?? ''}');
    final imgCtrl = TextEditingController(text: '${existing?['image_url'] ?? ''}');
    final fileUrlCtrl = TextEditingController(text: '${existing?['delivery_file_url'] ?? ''}');
    final fileNameCtrl = TextEditingController(text: '${existing?['delivery_file_name'] ?? ''}');
    final fileSizeCtrl = TextEditingController(text: '${existing?['delivery_file_size'] ?? ''}');
    final featsCtrl = TextEditingController(
      text: existing?['features'] is List ? (existing!['features'] as List).join('\n') : '',
    );
    String cat = '${existing?['category'] ?? 'ai'}';
    String subCat = '${existing?['subcategory'] ?? ''}';
    bool custRequired = existing?['customer_field_required'] == true;
    bool active = existing?['active'] != false;
    bool uploading = false;
    bool uploadingFile = false;
    double fileUploadProgress = 0.0;
    String fileUploadSizeLabel = '';
    String fileUploadError = '';
    bool saving = false;
    bool aiGenerating = false;
    Uint8List? previewBytes;
    final _tc = KaraColors.of(context);
    final isDark = _tc.isDark;
    final sheetBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
    final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
    final innerBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9);
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final subInk = isDark ? Colors.white.withValues(alpha: 0.62) : const Color(0xFF64748B);
    final lineCol = isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0);

    final editableCats = _allCatsForPicker();
    const custPresets = [
      'آیدی تلگرام (@username)',
      'ایمیل اکانت',
      'آیدی بازی (Player ID)',
      'شماره موبایل',
    ];

    Widget sectionCard(String title, IconData icon, Color accent, List<Widget> children) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: lineCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(color: accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
                    child: Icon(icon, size: 14.5, color: accent),
                  ),
                  const SizedBox(width: 8),
                  Text(title, style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12, fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.92),
          padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: lineCol)),
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF9333EA)]),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        existing == null ? 'افزودن محصول مجازی جدید' : 'ویرایش محصول مجازی',
                        style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 15, fontWeight: FontWeight.w900),
                      ),
                    ),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: Icon(Icons.close_rounded, color: subInk)),
                  ],
                ),
                const SizedBox(height: 12),

                // Section 1: Image & Main Info
                sectionCard('تصویر و مشخصات اصلی', Icons.inventory_2_rounded, const Color(0xFFA78BFA), [
                  Builder(builder: (_) {
                    final hasLocal = previewBytes != null;
                    final resolvedNet = _resolveUrl(imgCtrl.text);
                    final hasImg = hasLocal || resolvedNet.isNotEmpty;

                    Future<void> pickAndUpload() async {
                      if (uploading) return;
                      final x = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        maxWidth: 1080,
                        imageQuality: 84,
                      );
                      if (x == null) return;
                      final bytes = await x.readAsBytes();
                      setS(() {
                        previewBytes = bytes;
                        uploading = true;
                      });
                      try {
                        final res = await context.read<AppProvider>().api.uploadBytes(
                              '/api/forms/upload',
                              'file',
                              bytes,
                              filename: x.name.isNotEmpty ? x.name : 'product.jpg',
                            );
                        final u = '${res['url'] ?? ''}'.trim();
                        if (u.isNotEmpty) {
                          setS(() => imgCtrl.text = u);
                        }
                      } catch (_) {
                        if (mounted) karaToast(context, 'آپلود تصویر ناموفق بود', error: true);
                      } finally {
                        setS(() => uploading = false);
                      }
                    }

                    if (!hasImg) {
                      return GestureDetector(
                        onTap: pickAndUpload,
                        child: Container(
                          height: 112,
                          decoration: BoxDecoration(
                            color: innerBg,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: const Color(0xFFA78BFA).withValues(alpha: 0.42),
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFA78BFA).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Icon(Icons.add_photo_alternate_rounded, color: Color(0xFFA78BFA), size: 22),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'انتخاب عکس محصول از گالری',
                                style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12, fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'پیش‌نمایش کامل بلافاصله پس از انتخاب نمایش داده می‌شود',
                                style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.8),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Container(
                      height: 185,
                      decoration: BoxDecoration(
                        color: innerBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: uploading
                              ? const Color(0xFFA78BFA).withValues(alpha: 0.7)
                              : const Color(0xFF10B981).withValues(alpha: 0.7),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14.5),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (hasLocal)
                              Image.memory(previewBytes!, fit: BoxFit.cover)
                            else
                              Image.network(
                                resolvedNet,
                                fit: BoxFit.cover,
                                loadingBuilder: (_, child, prog) => prog == null
                                    ? child
                                    : const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFA78BFA))),
                                errorBuilder: (_, __, ___) => const Center(
                                  child: Icon(Icons.broken_image_rounded, color: Colors.white38, size: 42),
                                ),
                              ),
                            if (uploading)
                              Container(
                                color: Colors.black.withValues(alpha: 0.52),
                                child: const Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                                      SizedBox(height: 8),
                                      Text('در حال آپلود تصویر...', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
                                    ],
                                  ),
                                ),
                              ),
                            // Bottom action bar overlay
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(10, 22, 10, 9),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.82)],
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: uploading
                                            ? const Color(0xFF7C3AED).withValues(alpha: 0.9)
                                            : const Color(0xFF10B981).withValues(alpha: 0.92),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(uploading ? Icons.cloud_upload_rounded : Icons.check_circle_rounded, color: Colors.white, size: 13),
                                          const SizedBox(width: 4),
                                          Text(
                                            uploading ? 'در حال ارسال' : 'تصویر ثبت شد',
                                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: pickAndUpload,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(9),
                                          border: Border.all(color: Colors.white24),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.edit_rounded, color: Colors.white, size: 13),
                                            SizedBox(width: 4),
                                            Text('تغییر', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    GestureDetector(
                                      onTap: () => setS(() {
                                        previewBytes = null;
                                        imgCtrl.clear();
                                      }),
                                      child: Container(
                                        padding: const EdgeInsets.all(5.5),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEF4444).withValues(alpha: 0.85),
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 15),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  _inp(titleCtrl, 'عنوان محصول * (مثلاً: تلگرام پریمیوم ۳ ماهه)'),
                  const SizedBox(height: 9),
                  _inp(subCtrl, 'زیرعنوان کوتاه'),
                  const SizedBox(height: 9),
                  Builder(builder: (cCtx) {
                    final selCat = editableCats.firstWhere(
                      (e) => e.key == cat,
                      orElse: () => editableCats.first,
                    );
                    return GestureDetector(
                      onTap: () async {
                        final picked = await showModalBottomSheet<String>(
                          context: ctx,
                          backgroundColor: Colors.transparent,
                          isScrollControlled: true,
                          builder: (pCtx) => Container(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                            decoration: BoxDecoration(
                              color: sheetBg,
                              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                              border: Border(top: BorderSide(color: lineCol)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Center(
                                  child: Container(
                                    width: 42,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: Colors.white24,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    const Icon(Icons.category_rounded, color: Color(0xFF7C3AED), size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'انتخاب دسته‌بندی محصول',
                                      style: TextStyle(
                                        fontFamily: 'Shabnam',
                                        color: ink,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                ...editableCats.map((e) {
                                  final isSel = e.key == selCat.key;
                                  return GestureDetector(
                                    onTap: () => Navigator.pop(pCtx, e.key),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      margin: const EdgeInsets.only(bottom: 9),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                      decoration: BoxDecoration(
                                        color: isSel
                                            ? e.grad.first.withValues(alpha: 0.16)
                                            : cardBg,
                                        borderRadius: BorderRadius.circular(15),
                                        border: Border.all(
                                          color: isSel
                                              ? e.grad.last.withValues(alpha: 0.8)
                                              : lineCol,
                                          width: isSel ? 1.4 : 1,
                                        ),
                                        boxShadow: isSel
                                            ? [
                                                BoxShadow(
                                                  color: e.grad.first.withValues(alpha: 0.25),
                                                  blurRadius: 12,
                                                  offset: const Offset(0, 4),
                                                ),
                                              ]
                                            : const [],
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 38,
                                            height: 38,
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: e.grad,
                                                begin: Alignment.topRight,
                                                end: Alignment.bottomLeft,
                                              ),
                                              borderRadius: BorderRadius.circular(11),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: e.imageUrl.isNotEmpty
                                                ? Image.network(_resolveUrl(e.imageUrl), fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(e.icon, color: Colors.white, size: 19))
                                                : Icon(e.icon, color: Colors.white, size: 19),
                                          ),
                                          const SizedBox(width: 11),
                                          Expanded(
                                            child: Text(
                                              e.label,
                                              style: TextStyle(
                                                fontFamily: 'Shabnam',
                                                color: ink,
                                                fontSize: 13,
                                                fontWeight: isSel ? FontWeight.w900 : FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          AnimatedContainer(
                                            duration: const Duration(milliseconds: 180),
                                            width: 24,
                                            height: 24,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isSel
                                                  ? e.grad.first
                                                  : (isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFF1F5F9)),
                                              border: Border.all(
                                                color: isSel
                                                    ? Colors.white.withValues(alpha: 0.7)
                                                    : (isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
                                              ),
                                            ),
                                            child: isSel
                                                ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                                                : null,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        );
                        if (picked != null) {
                          setS(() {
                            cat = picked;
                            subCat = '';
                          });
                        }
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: innerBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selCat.grad.first.withValues(alpha: 0.5),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: selCat.grad,
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: selCat.imageUrl.isNotEmpty
                                  ? Image.network(_resolveUrl(selCat.imageUrl), fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(selCat.icon, color: Colors.white, size: 18))
                                  : Icon(selCat.icon, color: Colors.white, size: 18),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'دسته‌بندی محصول',
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      color: subInk,
                                      fontSize: 9.8,
                                    ),
                                  ),
                                  Text(
                                    selCat.label,
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      color: ink,
                                      fontSize: 12.6,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(Icons.keyboard_arrow_down_rounded, color: subInk, size: 20),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  Builder(builder: (_) {
                    final parentObj = editableCats.firstWhere((e) => e.key == cat, orElse: () => editableCats.first);
                    final subs = parentObj.id > 0 ? _subsOf(parentObj.id) : const <Map<String, dynamic>>[];
                    if (subs.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'زیردسته (اختیاری)',
                            style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.2, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              GestureDetector(
                                onTap: () => setS(() => subCat = ''),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: subCat.isEmpty ? const Color(0xFF7C3AED).withValues(alpha: 0.16) : innerBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: subCat.isEmpty ? const Color(0xFF7C3AED) : lineCol),
                                  ),
                                  child: Text('بدون زیردسته', style: TextStyle(fontFamily: 'Shabnam', color: subCat.isEmpty ? const Color(0xFF7C3AED) : subInk, fontSize: 10.6, fontWeight: FontWeight.w800)),
                                ),
                              ),
                              ...subs.map((sc) {
                                final sKey = '${sc['key'] ?? ''}'.trim();
                                final sCol = _virtColorFromHex('${sc['color'] ?? '#7C3AED'}');
                                final isSel = subCat == sKey;
                                return GestureDetector(
                                  onTap: () => setS(() => subCat = sKey),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: isSel ? sCol.withValues(alpha: 0.18) : innerBg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: isSel ? sCol : lineCol, width: isSel ? 1.3 : 1),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(_virtIconByKey('${sc['icon'] ?? 'view_in_ar'}'), size: 13, color: isSel ? sCol : subInk),
                                        const SizedBox(width: 4),
                                        Text('${sc['title'] ?? sKey}', style: TextStyle(fontFamily: 'Shabnam', color: isSel ? sCol : ink, fontSize: 10.6, fontWeight: isSel ? FontWeight.w900 : FontWeight.w700)),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ]),

                // Section 2: Pricing & Delivery
                sectionCard('قیمت‌گذاری و زمان تحویل', Icons.payments_rounded, const Color(0xFF10B981), [
                  Row(
                    children: [
                      Expanded(child: _inp(priceCtrl, 'قیمت (تومان)', isPrice: true)),
                      const SizedBox(width: 9),
                      Expanded(child: _inp(oldCtrl, 'قیمت قبلی (اختیاری)', isPrice: true)),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(child: _inp(deliveryCtrl, 'زمان تحویل (مثلاً آنی)')),
                      const SizedBox(width: 9),
                      Expanded(child: _inp(badgeCtrl, 'برچسب (مثلاً پرفروش)')),
                    ],
                  ),
                ]),

                // Section 3: Smart Customer Input Requirement
                sectionCard('اطلاعات دریافتی از مشتری هنگام خرید', Icons.assignment_ind_rounded, const Color(0xFF38BDF8), [
                  Builder(builder: (_) {
                    final options = <({String key, String label, String sub, IconData icon, Color color})>[
                      (key: '', label: 'بدون نیاز به دریافت اطلاعات', sub: 'خرید مستقیم و آنی بدون فرم اضافی', icon: Icons.flash_on_rounded, color: const Color(0xFF64748B)),
                      (key: 'آیدی تلگرام (@username)', label: 'آیدی تلگرام (@username)', sub: 'مناسب تلگرام پریمیوم و استارز', icon: Icons.send_rounded, color: const Color(0xFF0EA5E9)),
                      (key: 'ایمیل اکانت', label: 'ایمیل اکانت', sub: 'مناسب هوش مصنوعی و اشتراک‌ها', icon: Icons.alternate_email_rounded, color: const Color(0xFF8B5CF6)),
                      (key: 'آیدی بازی (Player ID)', label: 'آیدی بازی (Player ID)', sub: 'مناسب جم، CP و آیتم‌های گیمینگ', icon: Icons.sports_esports_rounded, color: const Color(0xFFF97316)),
                      (key: 'شماره موبایل', label: 'شماره موبایل', sub: 'مناسب شارژ، پیامک و احراز هویت', icon: Icons.phone_iphone_rounded, color: const Color(0xFF10B981)),
                      (key: 'لینک پیج / کانال', label: 'لینک پیج / کانال', sub: 'مناسب خدمات شبکه‌های اجتماعی', icon: Icons.link_rounded, color: const Color(0xFFEC4899)),
                      (key: '__custom__', label: 'عنوان دلخواه...', sub: 'نوشتن عنوان اختصاصی برای این محصول', icon: Icons.edit_note_rounded, color: const Color(0xFFF59E0B)),
                    ];
                    final curText = custLabelCtrl.text.trim();
                    final matched = curText.isEmpty
                        ? options.first
                        : options.firstWhere(
                            (o) => o.key == curText,
                            orElse: () => options.last,
                          );

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GestureDetector(
                          onTap: () async {
                            final picked = await showModalBottomSheet<String>(
                              context: ctx,
                              backgroundColor: Colors.transparent,
                              isScrollControlled: true,
                              builder: (pCtx) => Container(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                                decoration: BoxDecoration(
                                  color: sheetBg,
                                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                                  border: Border(top: BorderSide(color: lineCol)),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Center(
                                      child: Container(
                                        width: 42,
                                        height: 4,
                                        decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(99)),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        const Icon(Icons.assignment_ind_rounded, color: Color(0xFF38BDF8), size: 20),
                                        const SizedBox(width: 8),
                                        Text(
                                          'انتخاب نوع اطلاعات دریافتی از مشتری',
                                          style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 13.8, fontWeight: FontWeight.w900),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    ...options.map((o) {
                                      final isSel = o.key == matched.key;
                                      return GestureDetector(
                                        onTap: () => Navigator.pop(pCtx, o.key),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          margin: const EdgeInsets.only(bottom: 8),
                                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                                          decoration: BoxDecoration(
                                            color: isSel ? o.color.withValues(alpha: 0.16) : cardBg,
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: isSel ? o.color.withValues(alpha: 0.85) : lineCol,
                                              width: isSel ? 1.3 : 1,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 36,
                                                height: 36,
                                                decoration: BoxDecoration(
                                                  color: o.color.withValues(alpha: 0.2),
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                child: Icon(o.icon, color: o.color, size: 18),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      o.label,
                                                      style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.2, fontWeight: isSel ? FontWeight.w900 : FontWeight.w700),
                                                    ),
                                                    Text(
                                                      o.sub,
                                                      style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.8),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              AnimatedContainer(
                                                duration: const Duration(milliseconds: 180),
                                                width: 22,
                                                height: 22,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: isSel ? o.color : Colors.white.withValues(alpha: 0.06),
                                                  border: Border.all(color: isSel ? Colors.white.withValues(alpha: 0.7) : Colors.white24),
                                                ),
                                                child: isSel ? const Icon(Icons.check_rounded, size: 13, color: Colors.white) : null,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            );
                            if (picked != null) {
                              setS(() {
                                if (picked == '__custom__') {
                                  if (options.any((o) => o.key == custLabelCtrl.text.trim())) {
                                    custLabelCtrl.clear();
                                  }
                                } else {
                                  custLabelCtrl.text = picked;
                                }
                              });
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: innerBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: matched.color.withValues(alpha: 0.55), width: 1.2),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: matched.color.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(matched.icon, color: matched.color, size: 18),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('نوع اطلاعات دریافتی', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.6)),
                                      Text(
                                        matched.key == '__custom__' && curText.isNotEmpty ? curText : matched.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.2, fontWeight: FontWeight.w800),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.06),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Icon(Icons.keyboard_arrow_down_rounded, color: subInk, size: 20),
                                ),
                              ],
                            ),
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          child: matched.key == ''
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      _inp(custLabelCtrl, 'عنوان فیلد نمایشی برای مشتری'),
                                      const SizedBox(height: 10),
                                      GestureDetector(
                                        onTap: () => setS(() => custRequired = !custRequired),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 240),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                          decoration: BoxDecoration(
                                            gradient: custRequired
                                                ? LinearGradient(
                                                    colors: isDark ? [const Color(0xFF0C4A6E).withValues(alpha: 0.9), const Color(0xFF0B1120)] : [const Color(0xFFE0F2FE), Colors.white],
                                                    begin: Alignment.topRight,
                                                    end: Alignment.bottomLeft,
                                                  )
                                                : LinearGradient(colors: isDark ? const [Color(0xFF1E293B), Color(0xFF0B1120)] : const [Color(0xFFF1F5F9), Colors.white]),
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: custRequired ? const Color(0xFF0EA5E9).withValues(alpha: 0.72) : lineCol,
                                              width: custRequired ? 1.25 : 1,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 9,
                                                height: 9,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: custRequired ? const Color(0xFF38BDF8) : Colors.white38,
                                                  boxShadow: custRequired
                                                      ? [BoxShadow(color: const Color(0xFF38BDF8).withValues(alpha: 0.8), blurRadius: 8)]
                                                      : const [],
                                                ),
                                              ),
                                              const SizedBox(width: 9),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'تکمیل این فیلد توسط مشتری الزامی باشد',
                                                      style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.4, fontWeight: FontWeight.w800),
                                                    ),
                                                    Text(
                                                      custRequired
                                                          ? 'مشتری بدون وارد کردن این فیلد نمی‌تواند خرید را نهایی کند'
                                                          : 'به‌صورت اختیاری در فرم خرید نمایش داده می‌شود',
                                                      style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.5),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              AnimatedContainer(
                                                duration: const Duration(milliseconds: 220),
                                                width: 44,
                                                height: 24,
                                                padding: const EdgeInsets.all(2.5),
                                                decoration: BoxDecoration(
                                                  color: custRequired ? const Color(0xFF0EA5E9) : (isDark ? Colors.white.withValues(alpha: 0.16) : const Color(0xFFCBD5E1)),
                                                  borderRadius: BorderRadius.circular(99),
                                                ),
                                                child: AnimatedAlign(
                                                  duration: const Duration(milliseconds: 220),
                                                  curve: Curves.easeOutBack,
                                                  alignment: custRequired ? Alignment.centerLeft : Alignment.centerRight,
                                                  child: Container(
                                                    width: 19,
                                                    height: 19,
                                                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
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
                        ),
                      ],
                    );
                  }),
                ]),

                // Section 4: Description & Features
                sectionCard('توضیحات و ویژگی‌ها', Icons.description_rounded, const Color(0xFFF59E0B), [
                  GestureDetector(
                    onTap: aiGenerating
                        ? null
                        : () async {
                            final title = titleCtrl.text.trim();
                            if (title.isEmpty) {
                              karaToast(context, 'ابتدا عنوان محصول را وارد کنید تا هوش مصنوعی متن را بسازد.', error: true);
                              return;
                            }
                            final catObj = editableCats.firstWhere((e) => e.key == cat, orElse: () => editableCats.first);
                            final priceTxt = priceCtrl.text.trim();
                            final deliveryTxt = deliveryCtrl.text.trim().isEmpty ? 'تحویل آنی' : deliveryCtrl.text.trim();
                            final badgeTxt = badgeCtrl.text.trim();
                            final custTxt = custLabelCtrl.text.trim();

                            setS(() => aiGenerating = true);
                            String genDesc = '';
                            String genFeats = '';

                            try {
                              final prompt =
                                  'برای یک محصول فروشگاه مجازی با این مشخصات، یک توضیح کوتاه و جذاب و ۵ ویژگی کلیدی به فارسی بنویس.\n'
                                  'عنوان: $title\n'
                                  'زیرعنوان: ${subCtrl.text.trim()}\n'
                                  'دسته‌بندی: ${catObj.label}\n'
                                  'قیمت: ${priceTxt.isEmpty ? "تعیین نشده" : "$priceTxt تومان"}\n'
                                  'زمان تحویل: $deliveryTxt\n'
                                  '${badgeTxt.isNotEmpty ? "برچسب: $badgeTxt\n" : ""}'
                                  '${custTxt.isNotEmpty ? "اطلاعات مورد نیاز از مشتری: $custTxt\n" : ""}'
                                  'دقیقاً با این قالب بدون هیچ ستاره یا ایموجی پاسخ بده:\n'
                                  'توضیحات: (۲ تا ۳ جمله حرفه‌ای و ترغیب‌کننده)\n'
                                  'ویژگی‌ها:\n'
                                  '(۵ ویژگی کوتاه، هر کدام در یک خط مستقل بدون خط تیره و شماره)';
                              final res = await context.read<AppProvider>().api.post('/api/ai/chat', {'message': prompt});
                              final reply = '${res['reply'] ?? ''}'.replaceAll('**', '').replaceAll('*', '').trim();
                              if (reply.isNotEmpty) {
                                final parts = reply.split(RegExp(r'ویژگی[‌\s]*ها\s*:?'));
                                if (parts.length >= 2) {
                                  genDesc = parts[0].replaceAll(RegExp(r'^توضیحات\s*:?\s*'), '').trim();
                                  genFeats = parts[1]
                                      .split('\n')
                                      .map((l) => l.replaceFirst(RegExp(r'^[\s\-•·\d\.\)]+'), '').trim())
                                      .where((l) => l.length > 2)
                                      .take(6)
                                      .join('\n');
                                } else {
                                  genDesc = reply.replaceAll(RegExp(r'^توضیحات\s*:?\s*'), '').trim();
                                }
                              }
                            } catch (_) {
                              // Fallback below handles offline/disabled AI gracefully
                            }

                            if (genDesc.isEmpty) {
                              genDesc =
                                  '$title یکی از محبوب‌ترین سرویس‌های دسته ${catObj.label} در کارا است که با $deliveryTxt و پشتیبانی اختصاصی ارائه می‌شود.'
                                  '${custTxt.isNotEmpty ? " پس از ثبت سفارش، فعال‌سازی بر اساس «$custTxt» به‌صورت دقیق انجام خواهد شد." : " بلافاصله پس از پرداخت می‌توانید از سرویس خود استفاده کنید."}';
                            }
                            if (genFeats.isEmpty) {
                              genFeats = [
                                '$deliveryTxt پس از تایید سفارش',
                                'گارانتی و پشتیبانی اختصاصی تیم کارا',
                                'کیفیت تضمینی و بدون افت سرویس',
                                if (custTxt.isNotEmpty) 'فعال‌سازی امن روی $custTxt مشتری' else 'تحویل مستقیم و بدون نیاز به اطلاعات اضافه',
                                'امکان خرید آنی با کیف‌پول یا درگاه بانکی',
                              ].join('\n');
                            }

                            setS(() {
                              descCtrl.text = genDesc;
                              featsCtrl.text = genFeats;
                              aiGenerating = false;
                            });
                            if (mounted) karaToast(context, 'توضیحات و ویژگی‌ها با هوش مصنوعی تکمیل شد ✨');
                          },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFFEC4899)],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF7C3AED).withValues(alpha: 0.42),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (aiGenerating)
                            const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                            )
                          else
                            const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 19),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              aiGenerating ? 'در حال نگارش هوشمند با AI...' : 'تکمیل خودکار با هوش مصنوعی کارا',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Shabnam',
                                color: Colors.white,
                                fontSize: 12.2,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _inp(descCtrl, 'توضیحات کامل محصول', maxLines: 3),
                  const SizedBox(height: 9),
                  _inp(featsCtrl, 'ویژگی‌ها (هر ویژگی در یک خط)', maxLines: 4),
                ]),

                // Section 5: Instant Automatic Digital File Delivery
                sectionCard('تحویل خودکار فایل (اختیاری)', Icons.cloud_download_rounded, const Color(0xFF06B6D4), [
                  Text(
                    'اگر لینک یا فایل محصول (APK، ZIP، PDF و...) را اینجا ثبت کنید، بلافاصله پس از خرید به‌صورت آنی تحویل کاربر می‌شود.',
                    style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.1, height: 1.45),
                  ),
                  const SizedBox(height: 9),
                  GestureDetector(
                    onTap: uploadingFile
                        ? null
                        : () async {
                            final picked = await pickAnyFile();
                            if (picked == null) return;
                            setS(() {
                              uploadingFile = true;
                              fileUploadProgress = 0.02;
                              fileUploadSizeLabel = '';
                              fileUploadError = '';
                            });
                            try {
                              final bytes = picked.bytes;
                              final totalBytes = bytes.length;
                              final mb = totalBytes / (1024 * 1024);
                              final totalLabel = mb >= 1 ? '${mb.toStringAsFixed(1)} MB' : '${(totalBytes ~/ 1024)} KB';
                              setS(() => fileUploadSizeLabel = '0.0 / $totalLabel');
                              final fname = picked.name.isNotEmpty ? picked.name : 'product.bin';
                              const chunkSize = 2 * 1024 * 1024;
                              final totalChunks = (totalBytes / chunkSize).ceil().clamp(1, 100000);
                              final uploadId = '${DateTime.now().millisecondsSinceEpoch}_${totalBytes % 99991}';
                              final api = context.read<AppProvider>().api;
                              Map<String, dynamic> finalRes = const {};
                              for (var idx = 0; idx < totalChunks; idx++) {
                                final start = idx * chunkSize;
                                final end = (start + chunkSize) > totalBytes ? totalBytes : (start + chunkSize);
                                final slice = bytes.sublist(start, end);
                                Map<String, dynamic>? chunkRes;
                                Object? lastErr;
                                for (var attempt = 0; attempt < 3; attempt++) {
                                  try {
                                    chunkRes = await api.uploadBytes(
                                      '/api/admin/virtual/upload-chunk',
                                      'file',
                                      slice,
                                      filename: 'chunk_$idx.part',
                                      fields: {
                                        'upload_id': uploadId,
                                        'chunk_index': '$idx',
                                        'total_chunks': '$totalChunks',
                                        'filename': fname,
                                      },
                                    );
                                    lastErr = null;
                                    break;
                                  } catch (err) {
                                    lastErr = err;
                                    await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
                                  }
                                }
                                if (lastErr != null || chunkRes == null) {
                                  throw Exception('آپلود بخش ${idx + 1} از $totalChunks ناموفق بود');
                                }
                                finalRes = chunkRes;
                                if (ctx.mounted) {
                                  final sentMb = end / (1024 * 1024);
                                  final sentLabel = sentMb >= 1 ? '${sentMb.toStringAsFixed(1)} MB' : '${(end ~/ 1024)} KB';
                                  setS(() {
                                    fileUploadProgress = (end / totalBytes).clamp(0.02, 0.99);
                                    fileUploadSizeLabel = '$sentLabel / $totalLabel';
                                  });
                                }
                              }
                              final u = '${finalRes['url'] ?? ''}'.trim();
                              if (u.isNotEmpty) {
                                setS(() {
                                  fileUrlCtrl.text = u;
                                  if (fileNameCtrl.text.trim().isEmpty) fileNameCtrl.text = '${finalRes['filename'] ?? fname}';
                                  fileSizeCtrl.text = '${finalRes['size'] ?? totalLabel}';
                                  fileUploadProgress = 1.0;
                                  fileUploadSizeLabel = totalLabel;
                                  fileUploadError = '';
                                });
                                if (mounted) karaToast(context, 'فایل «$fname» ($totalLabel) با موفقیت ۱۰۰٪ آپلود شد ✓');
                              } else {
                                throw Exception('لینک فایل دریافت نشد');
                              }
                            } catch (e) {
                              final msg = e.toString().replaceFirst('Exception: ', '').trim();
                              setS(() {
                                fileUploadProgress = 0.0;
                                fileUploadError = msg.isNotEmpty ? msg : 'خطا در آپلود فایل';
                              });
                              if (mounted) karaToast(context, 'آپلود فایل ناموفق بود: $fileUploadError', error: true);
                            } finally {
                              if (ctx.mounted) setS(() => uploadingFile = false);
                            }
                          },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                      decoration: BoxDecoration(
                        color: innerBg,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: fileUrlCtrl.text.trim().isNotEmpty
                              ? const Color(0xFF10B981).withValues(alpha: 0.7)
                              : const Color(0xFF06B6D4).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (uploadingFile)
                            SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: ink))
                          else
                            Icon(
                              fileUrlCtrl.text.trim().isNotEmpty ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                              color: fileUrlCtrl.text.trim().isNotEmpty ? const Color(0xFF10B981) : const Color(0xFF0EA5E9),
                              size: 19,
                            ),
                          const SizedBox(width: 7),
                          Text(
                            uploadingFile
                                ? 'در حال آپلود فایل... ${faFormatInt((fileUploadProgress * 100).round())}٪'
                                : (fileUrlCtrl.text.trim().isNotEmpty ? 'فایل آماده تحویل آنی ✓' : 'آپلود هر نوع فایل (.exe .apk .zip .pdf ...)'),
                            style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.4, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (uploadingFile || fileUploadProgress >= 1.0) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: innerBg,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: (fileUploadProgress >= 1.0 ? const Color(0xFF10B981) : const Color(0xFF0EA5E9)).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                fileUploadProgress >= 1.0 ? 'آپلود تکمیل شد ✓' : 'در حال ارسال تکه‌تکه فایل...',
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  color: fileUploadProgress >= 1.0 ? const Color(0xFF10B981) : const Color(0xFF0284C7),
                                  fontSize: 10.4,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${faFormatInt((fileUploadProgress * 100).round())}٪${fileUploadSizeLabel.isNotEmpty ? '  •  $fileUploadSizeLabel' : ''}',
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  color: ink,
                                  fontSize: 10.2,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: fileUploadProgress.clamp(0.0, 1.0),
                              minHeight: 7,
                              backgroundColor: lineCol,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                fileUploadProgress >= 1.0 ? const Color(0xFF10B981) : const Color(0xFF0EA5E9),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (fileUploadError.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.16 : 0.10),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 16),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              fileUploadError,
                              style: TextStyle(
                                fontFamily: 'Shabnam',
                                color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                                fontSize: 10.4,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 9),
                  _inp(fileUrlCtrl, 'لینک مستقیم فایل (هر پسوندی: .apk .zip .pdf .exe)'),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(flex: 3, child: _inp(fileNameCtrl, 'نام فایل (مثلاً App-Pro.apk)')),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: _inp(fileSizeCtrl, 'حجم (مثلاً 24 MB)')),
                    ],
                  ),
                ]),

                GestureDetector(
                  onTap: () => setS(() => active = !active),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: active
                          ? LinearGradient(colors: isDark ? const [Color(0xFF064E3B), Color(0xFF0F172A)] : const [Color(0xFFD1FAE5), Colors.white], begin: Alignment.topRight, end: Alignment.bottomLeft)
                          : LinearGradient(colors: isDark ? const [Color(0xFF1E293B), Color(0xFF0F172A)] : const [Color(0xFFF1F5F9), Colors.white]),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: active ? const Color(0xFF10B981).withValues(alpha: 0.65) : lineCol,
                        width: active ? 1.3 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: active ? const Color(0xFF34D399) : Colors.white38,
                            boxShadow: active ? [BoxShadow(color: const Color(0xFF34D399).withValues(alpha: 0.75), blurRadius: 8)] : const [],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('فعال و قابل خرید', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.8, fontWeight: FontWeight.w800)),
                              Text(
                                active ? 'بلافاصله برای کاربران قابل مشاهده و خرید است' : 'به‌صورت پیش‌نویس و مخفی ذخیره می‌شود',
                                style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10),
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
                            color: active ? const Color(0xFF10B981) : (isDark ? Colors.white.withValues(alpha: 0.16) : const Color(0xFFCBD5E1)),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: AnimatedAlign(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutBack,
                            alignment: active ? Alignment.centerLeft : Alignment.centerRight,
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
                const SizedBox(height: 10),
                KaraGlowPayButton(
                  loading: saving || uploading || uploadingFile,
                  icon: uploading || uploadingFile
                      ? Icons.cloud_upload_rounded
                      : (existing != null ? Icons.save_rounded : Icons.rocket_launch_rounded),
                  colors: uploading || uploadingFile
                      ? const [Color(0xFF475569), Color(0xFF334155)]
                      : (existing != null
                          ? const [Color(0xFF059669), Color(0xFF0D9488)]
                          : const [Color(0xFF6D28D9), Color(0xFF9333EA), Color(0xFFDB2777)]),
                  label: uploadingFile
                      ? 'در حال آپلود فایل... ${faFormatInt((fileUploadProgress * 100).round())}٪'
                      : (uploading
                          ? 'در حال آپلود تصویر...'
                          : (saving
                              ? 'در حال ذخیره محصول...'
                              : (existing != null
                                  ? 'ذخیره تغییرات محصول ✓'
                                  : (titleCtrl.text.trim().isEmpty
                                      ? 'ثبت و انتشار محصول مجازی'
                                      : 'ثبت «${titleCtrl.text.trim().length > 22 ? '${titleCtrl.text.trim().substring(0, 22)}…' : titleCtrl.text.trim()}»')))),
                  onTap: (saving || uploading || uploadingFile)
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().isEmpty) {
                            karaToast(context, 'عنوان محصول الزامی است.', error: true);
                            return;
                          }
                          HapticFeedback.mediumImpact();
                          setS(() => saving = true);
                          try {
                            await context.read<AppProvider>().api.post('/api/admin/virtual/products', {
                              if (existing?['id'] != null) 'id': existing!['id'],
                              'title': titleCtrl.text.trim(),
                              'subtitle': subCtrl.text.trim(),
                              'desc': descCtrl.text.trim(),
                              'category': cat,
                              'subcategory': subCat,
                              'price': _parsePrice(priceCtrl.text),
                              'old_price': _parsePrice(oldCtrl.text),
                              'badge': badgeCtrl.text.trim(),
                              'delivery_time': deliveryCtrl.text.trim(),
                              'customer_field_label': custLabelCtrl.text.trim(),
                              'customer_field_required': custRequired,
                              'image_url': imgCtrl.text.trim(),
                              'delivery_file_url': fileUrlCtrl.text.trim(),
                              'delivery_file_name': fileNameCtrl.text.trim(),
                              'delivery_file_size': fileSizeCtrl.text.trim(),
                              'features': featsCtrl.text.trim(),
                              'active': active,
                            });
                            if (!mounted) return;
                            Navigator.pop(ctx);
                            karaToast(context, existing != null ? 'تغییرات محصول ذخیره شد ✓' : 'محصول مجازی با موفقیت منتشر شد ✓');
                            await _load();
                          } catch (_) {
                            setS(() => saving = false);
                            if (mounted) karaToast(context, 'ذخیره ناموفق بود.', error: true);
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _inp(TextEditingController c, String label, {int maxLines = 1, bool isPrice = false}) {
    final fc = KaraColors.of(context);
    final isDark = fc.isDark;
    final fInk = isDark ? Colors.white : const Color(0xFF0F172A);
    final fSub = isDark ? Colors.white60 : const Color(0xFF64748B);
    final fBg = isDark ? const Color(0xFF131C31) : const Color(0xFFF1F5F9);
    final fLine = isDark ? Colors.white12 : const Color(0xFFE2E8F0);
    return TextField(
      controller: c,
      maxLines: maxLines,
      keyboardType: isPrice ? TextInputType.number : TextInputType.text,
      textDirection: isPrice ? TextDirection.ltr : null,
      textAlign: isPrice ? TextAlign.center : TextAlign.start,
      inputFormatters: isPrice ? [_KaraPriceFormatter()] : null,
      style: TextStyle(
        fontFamily: isPrice ? 'Poppins' : 'Shabnam',
        color: fInk,
        fontSize: isPrice ? 13 : 12.2,
        fontWeight: isPrice ? FontWeight.w800 : FontWeight.normal,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontFamily: 'Shabnam', color: fSub, fontSize: 11),
        filled: true,
        fillColor: fBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: fLine)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: fLine)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFF7C3AED), width: 1.3)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final activeCount = _products.where((e) => e['active'] != false).length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1E1B4B), Color(0xFF4F46E5), Color(0xFF7C3AED)], begin: Alignment.topRight, end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withValues(alpha: 0.34), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مدیریت محصولات مجازی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                          SizedBox(height: 2),
                          Text('هوش مصنوعی • تلگرام • گیمینگ • لایسنس', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10.2)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _kpi('محصولات', faFormatInt(_products.length)),
                    const SizedBox(width: 6),
                    _kpi('دسته‌ها', faFormatInt(_mainCats.length)),
                    const SizedBox(width: 6),
                    _kpi('فعال', faFormatInt(activeCount)),
                    const SizedBox(width: 6),
                    _kpi('سفارش‌ها', faFormatInt(_orders.length)),
                  ],
                ),
                const SizedBox(height: 12),
                // Crisp full-width framed CTA button
                GestureDetector(
                  onTap: () => _openEditor(),
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 10, offset: const Offset(0, 4))],
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_circle_rounded, color: Color(0xFF4F46E5), size: 20),
                        SizedBox(width: 7),
                        Text('افزودن محصول مجازی جدید', style: TextStyle(fontFamily: 'Shabnam', color: Color(0xFF312E81), fontSize: 13, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Sleek Animated Sliding Segmented Bar (محصولات | سفارش‌ها)
          Container(
            height: 58,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.cardBorder, width: 1.1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.26 : 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: c.isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(15),
              ),
              child: LayoutBuilder(builder: (context, box) {
                final segW = box.maxWidth / 3;
                final segH = box.maxHeight;
                return SizedBox(
                  width: box.maxWidth,
                  height: segH,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        top: 0,
                        bottom: 0,
                        right: _tab * segW,
                        width: segW,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF4F46E5), Color(0xFF9333EA)],
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF7C3AED).withValues(alpha: 0.36),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final item in [
                              (idx: 0, label: 'محصولات', icon: Icons.auto_awesome_rounded, count: _products.length),
                              (idx: 1, label: 'دسته‌بندی‌ها', icon: Icons.category_rounded, count: _categories.length),
                              (idx: 2, label: 'سفارش‌ها', icon: Icons.inventory_2_rounded, count: _orders.length),
                            ])
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() => _tab = item.idx),
                                  child: Center(
                                    child: AnimatedScale(
                                      duration: const Duration(milliseconds: 180),
                                      scale: _tab == item.idx ? 1.02 : 0.96,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            item.icon,
                                            size: 14.5,
                                            color: _tab == item.idx ? Colors.white : c.textSecondary,
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                item.label,
                                                style: TextStyle(
                                                  fontFamily: 'Shabnam',
                                                  fontSize: 11.4,
                                                  fontWeight: FontWeight.w900,
                                                  color: _tab == item.idx ? Colors.white : c.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                                            decoration: BoxDecoration(
                                              color: _tab == item.idx
                                                  ? Colors.white.withValues(alpha: 0.24)
                                                  : const Color(0xFF7C3AED).withValues(alpha: 0.14),
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              faFormatInt(item.count),
                                              style: TextStyle(
                                                fontFamily: 'Shabnam',
                                                fontSize: 9.5,
                                                height: 1.1,
                                                fontWeight: FontWeight.w900,
                                                color: _tab == item.idx ? Colors.white : const Color(0xFF7C3AED),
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
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (_tab == 0) ...[
            if (_products.isEmpty)
              const KaraEmpty(icon: Icons.auto_awesome_outlined, title: 'محصول مجازی ثبت نشده', message: 'با دکمه «افزودن محصول مجازی جدید» اولین محصول خود را اضافه کنید.')
            else
              ..._products.map((p) {
                final img = _resolveUrl('${p['image_url'] ?? ''}');
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: Container(
                          width: 56,
                          height: 56,
                          color: const Color(0xFF4F46E5).withValues(alpha: 0.14),
                          child: img.isNotEmpty
                              ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7C3AED)))
                              : const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7C3AED)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${p['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            Text('${faFormatInt(int.tryParse('${p['price'] ?? 0}') ?? 0)} تومان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w700, color: c.success)),
                          ],
                        ),
                      ),
                      IconButton(icon: const Icon(Icons.edit_rounded, color: Color(0xFF0EA5E9), size: 20), onPressed: () => _openEditor(p)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
                        onPressed: () async {
                          await context.read<AppProvider>().api.delete('/api/admin/virtual/products/${p['id']}');
                          await _load();
                        },
                      ),
                    ],
                  ),
                );
              }),
          ] else if (_tab == 1) ..._buildCategoriesTab(c)
          else ...[
            Builder(builder: (_) {
              ({String label, Color color, IconData icon}) stMeta(String st) {
                switch (st) {
                  case 'review':
                    return (label: 'تأیید رسید', color: const Color(0xFF8B5CF6), icon: Icons.receipt_long_rounded);
                  case 'processing':
                    return (label: 'در حال انجام', color: const Color(0xFF0EA5E9), icon: Icons.autorenew_rounded);
                  case 'delivered':
                    return (label: 'انجام شد ✓', color: const Color(0xFF10B981), icon: Icons.check_circle_rounded);
                  case 'issue':
                    return (label: 'دارای مشکل', color: const Color(0xFFF97316), icon: Icons.report_problem_rounded);
                  case 'cancelled':
                    return (label: 'لغو شد', color: const Color(0xFFEF4444), icon: Icons.cancel_rounded);
                  default:
                    return (label: 'در انتظار', color: const Color(0xFFF59E0B), icon: Icons.schedule_rounded);
                }
              }

              Future<void> openStatusSheet(Map<String, dynamic> o, String target) async {
                final m = stMeta(target);
                final noteCtrl = TextEditingController(text: '${o['delivery_note'] ?? ''}');
                bool sending = false;
                await showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (ctx) => StatefulBuilder(
                    builder: (ctx, setS) => Container(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 22),
                      decoration: const BoxDecoration(
                        color: Color(0xFF0B1120),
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
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(color: m.color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(11)),
                                child: Icon(m.icon, color: m.color, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('تغییر وضعیت به «${m.label}»', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.8, fontWeight: FontWeight.w900)),
                                    Text('${o['code'] ?? ''} • ${o['product_title'] ?? ''}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 10.4)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: noteCtrl,
                            maxLines: 3,
                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12),
                            decoration: InputDecoration(
                              labelText: target == 'issue'
                                  ? 'شرح مشکل برای کاربر (در نوتیف ارسال می‌شود)'
                                  : (target == 'cancelled' ? 'دلیل لغو سفارش (اختیاری)' : 'پیام یا اطلاعات تحویل برای کاربر (اختیاری)'),
                              labelStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white60, fontSize: 11),
                              hintText: target == 'issue'
                                  ? 'مثلاً: آیدی واردشده صحیح نیست، لطفاً در تیکت ارسال کنید...'
                                  : 'مثلاً: سرویس با موفقیت فعال شد ✓',
                              hintStyle: const TextStyle(fontFamily: 'Shabnam', color: Colors.white30, fontSize: 10.5),
                              filled: true,
                              fillColor: const Color(0xFF131C31),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.white12)),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: m.color.withValues(alpha: 0.45))),
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: sending
                                ? null
                                : () async {
                                    setS(() => sending = true);
                                    try {
                                      await context.read<AppProvider>().api.post(
                                        '/api/admin/virtual/orders/${o['id']}/status',
                                        {
                                          'status': target,
                                          'delivery_note': noteCtrl.text.trim(),
                                        },
                                      );
                                      if (!mounted) return;
                                      Navigator.pop(ctx);
                                      karaToast(context, 'وضعیت سفارش به «${m.label}» تغییر کرد و اعلان برای کاربر ارسال شد.');
                                      await _load();
                                    } catch (_) {
                                      setS(() => sending = false);
                                      if (mounted) karaToast(context, 'خطا در ثبت وضعیت سفارش', error: true);
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: m.color,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            icon: Icon(m.icon, size: 18),
                            label: Text(sending ? 'در حال ارسال...' : 'ثبت وضعیت و ارسال اعلان به کاربر', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900)),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              final filters = [
                ('all', 'همه'),
                ('review', 'تأیید رسید'),
                ('pending', 'در انتظار'),
                ('processing', 'در حال انجام'),
                ('delivered', 'انجام شد'),
                ('issue', 'مشکل'),
                ('cancelled', 'لغو شد'),
              ];
              final shown = _orders.where((o) => _orderFilter == 'all' || '${o['status'] ?? 'pending'}' == _orderFilter).toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: filters.map((f) {
                        final sel = _orderFilter == f.$1;
                        final cnt = f.$1 == 'all' ? _orders.length : _orders.where((o) => '${o['status'] ?? 'pending'}' == f.$1).length;
                        final col = f.$1 == 'all' ? const Color(0xFF7C3AED) : stMeta(f.$1).color;
                        return GestureDetector(
                          onTap: () => setState(() => _orderFilter = f.$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.only(left: 7, bottom: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                            decoration: BoxDecoration(
                              color: sel ? col : c.card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: sel ? col : c.cardBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(f.$2, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textPrimary)),
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1),
                                  decoration: BoxDecoration(color: sel ? Colors.white24 : col.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
                                  child: Text(faFormatInt(cnt), style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w900, color: sel ? Colors.white : col)),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  if (shown.isEmpty)
                    const KaraEmpty(icon: Icons.inventory_2_outlined, title: 'سفارشی در این بخش نیست', message: 'سفارش‌های کاربران در اینجا نمایش داده می‌شوند.')
                  else
                    ...shown.map((o) {
                      final st = '${o['status'] ?? 'pending'}';
                      final sm = stMeta(st);
                      final acc = '${o['account_info'] ?? ''}'.trim();
                      final note = '${o['delivery_note'] ?? ''}'.trim();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: sm.color.withValues(alpha: 0.36), width: 1.15),
                          boxShadow: [BoxShadow(color: sm.color.withValues(alpha: 0.08), blurRadius: 12, offset: const Offset(0, 4))],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.cardBorder)),
                                  child: Text('${o['code'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', color: c.primary, fontWeight: FontWeight.w800, fontSize: 10.5)),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
                                  decoration: BoxDecoration(color: sm.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99), border: Border.all(color: sm.color.withValues(alpha: 0.4))),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(sm.icon, size: 12.5, color: sm.color),
                                      const SizedBox(width: 4),
                                      Text(sm.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w900, color: sm.color)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text('${o['product_title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: c.surface,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: c.cardBorder),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.person_rounded, size: 15, color: c.primary),
                                      const SizedBox(width: 6),
                                      Text('خریدار:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          '${o['user_name'] ?? ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.textPrimary),
                                        ),
                                      ),
                                      if ('${o['user_kara_id'] ?? ''}'.isNotEmpty)
                                        GestureDetector(
                                          onTap: () {
                                            Clipboard.setData(ClipboardData(text: '${o['user_kara_id']}'));
                                            karaToast(context, 'شناسه کارا کپی شد');
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: c.primary.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(7),
                                              border: Border.all(color: c.primary.withValues(alpha: 0.28)),
                                            ),
                                            child: Text(
                                              '${o['user_kara_id']}',
                                              textDirection: TextDirection.ltr,
                                              style: TextStyle(fontFamily: 'Poppins', fontSize: 9.8, fontWeight: FontWeight.w800, color: c.primary),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  Divider(height: 12, color: c.cardBorder.withValues(alpha: 0.7)),
                                  Row(
                                    children: [
                                      Icon(Icons.payments_rounded, size: 15, color: c.success),
                                      const SizedBox(width: 6),
                                      Text('مبلغ سفارش:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                        decoration: BoxDecoration(
                                          color: c.success.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(7),
                                        ),
                                        child: Text(
                                          '${faFormatInt(int.tryParse('${o['price'] ?? 0}') ?? 0)} تومان',
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w900, color: c.success),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if ('${o['created_jalali'] ?? ''}'.isNotEmpty) ...[
                                    Divider(height: 12, color: c.cardBorder.withValues(alpha: 0.7)),
                                    Row(
                                      children: [
                                        const Icon(Icons.schedule_rounded, size: 15, color: Color(0xFF6366F1)),
                                        const SizedBox(width: 6),
                                        Text('تاریخ و ساعت:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                                        const Spacer(),
                                        Text(
                                          '${o['created_jalali']}',
                                          textDirection: TextDirection.ltr,
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, fontWeight: FontWeight.w800, color: c.textPrimary),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (acc.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(color: const Color(0xFF0EA5E9).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(11), border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.3))),
                                child: Row(
                                  children: [
                                    const Icon(Icons.assignment_ind_rounded, color: Color(0xFF0EA5E9), size: 16),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        acc,
                                        textDirection: RegExp(r'[A-Za-z@]').hasMatch(acc) ? TextDirection.ltr : TextDirection.rtl,
                                        textAlign: RegExp(r'[A-Za-z@]').hasMatch(acc) ? TextAlign.left : TextAlign.right,
                                        style: const TextStyle(fontFamily: 'Poppins', fontSize: 11.8, color: Color(0xFF0284C7), fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () {
                                        Clipboard.setData(ClipboardData(text: acc));
                                        karaToast(context, 'اطلاعات مشتری کپی شد');
                                      },
                                      child: const Icon(Icons.copy_rounded, size: 16, color: Color(0xFF0EA5E9)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (note.isNotEmpty) ...[
                              const SizedBox(height: 7),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(color: sm.color.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(10)),
                                child: Text('پیام ثبت‌شده: $note', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textPrimary, fontWeight: FontWeight.w700)),
                              ),
                            ],
                            const SizedBox(height: 11),
                            if (st == 'delivered' || st == 'cancelled')
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: st == 'delivered'
                                        ? [const Color(0xFF065F46), const Color(0xFF10B981)]
                                        : [const Color(0xFF991B1B), const Color(0xFFEF4444)],
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                  ),
                                  borderRadius: BorderRadius.circular(13),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (st == 'delivered' ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withValues(alpha: 0.28),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), shape: BoxShape.circle),
                                      child: Icon(
                                        st == 'delivered' ? Icons.verified_rounded : Icons.cancel_rounded,
                                        color: Colors.white,
                                        size: 16.5,
                                      ),
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            st == 'delivered' ? 'این سفارش انجام و تحویل شده است ✓' : 'این سفارش لغو شده است',
                                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.4, fontWeight: FontWeight.w900),
                                          ),
                                          if ('${o['updated_jalali'] ?? ''}'.isNotEmpty)
                                            Text(
                                              'ثبت نهایی: ${o['updated_jalali']}',
                                              style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.85), fontSize: 9.4),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Column(
                                children: [
                                  for (final row in [
                                    [
                                      ('processing', 'در حال انجام', Icons.autorenew_rounded, const Color(0xFF0EA5E9), const Color(0xFF0284C7)),
                                      ('delivered', 'انجام شد', Icons.check_circle_rounded, const Color(0xFF10B981), const Color(0xFF059669)),
                                    ],
                                    [
                                      ('issue', 'اعلام مشکل', Icons.report_problem_rounded, const Color(0xFFF97316), const Color(0xFFEA580C)),
                                      ('cancelled', 'لغو سفارش', Icons.cancel_rounded, const Color(0xFFEF4444), const Color(0xFFDC2626)),
                                    ],
                                  ]) ...[
                                    Row(
                                      children: [
                                        for (var idx = 0; idx < row.length; idx++) ...[
                                          if (idx > 0) const SizedBox(width: 8),
                                          Expanded(
                                            child: GestureDetector(
                                              onTap: () => openStatusSheet(o, row[idx].$1),
                                              child: AnimatedContainer(
                                                duration: const Duration(milliseconds: 200),
                                                height: 40,
                                                decoration: BoxDecoration(
                                                  gradient: st == row[idx].$1
                                                      ? LinearGradient(colors: [row[idx].$4, row[idx].$5], begin: Alignment.topRight, end: Alignment.bottomLeft)
                                                      : null,
                                                  color: st == row[idx].$1 ? null : row[idx].$4.withValues(alpha: 0.11),
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: st == row[idx].$1 ? row[idx].$4 : row[idx].$4.withValues(alpha: 0.42),
                                                    width: st == row[idx].$1 ? 1.4 : 1,
                                                  ),
                                                  boxShadow: st == row[idx].$1
                                                      ? [BoxShadow(color: row[idx].$4.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 3))]
                                                      : const [],
                                                ),
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    Icon(row[idx].$3, size: 15.5, color: st == row[idx].$1 ? Colors.white : row[idx].$4),
                                                    const SizedBox(width: 5),
                                                    Text(
                                                      row[idx].$2,
                                                      style: TextStyle(
                                                        fontFamily: 'Shabnam',
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w900,
                                                        color: st == row[idx].$1 ? Colors.white : row[idx].$4,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 7),
                                  ],
                                ],
                              ),
                          ],
                        ),
                      );
                    }),
                ],
              );
            }),
          ],
        ],
      ),
    );
  }

  Future<void> _openCategoryEditor({Map<String, dynamic>? existing, int? defaultParentId}) async {
    final titleCtrl = TextEditingController(text: '${existing?['title'] ?? ''}');
    final subCtrl = TextEditingController(text: '${existing?['subtitle'] ?? ''}');
    final slugCtrl = TextEditingController(text: '${existing?['key'] ?? ''}');
    final imgCtrl = TextEditingController(text: '${existing?['image_url'] ?? ''}');
    final sortCtrl = TextEditingController(text: '${existing?['sort_order'] ?? 0}');
    int parentId = existing != null
        ? (int.tryParse('${existing['parent_id'] ?? 0}') ?? 0)
        : (defaultParentId ?? 0);
    String iconKey = '${existing?['icon'] ?? 'auto_awesome'}';
    String colorHex = '${existing?['color'] ?? '#7C3AED'}';
    bool active = existing?['active'] != false;
    bool uploading = false;
    bool saving = false;
    Uint8List? previewBytes;

    final tc = KaraColors.of(context);
    final isDark = tc.isDark;
    final sheetBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
    final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
    final innerBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9);
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final subInk = isDark ? Colors.white.withValues(alpha: 0.62) : const Color(0xFF64748B);
    final lineCol = isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0);
    final availableParents = _mainCats.where((c) => int.tryParse('${c['id'] ?? 0}') != int.tryParse('${existing?['id'] ?? -1}')).toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final accent = _virtColorFromHex(colorHex);
          final resolvedImg = _resolveUrl(imgCtrl.text);
          final hasImg = previewBytes != null || resolvedImg.isNotEmpty;

          Future<void> pickImage() async {
            if (uploading) return;
            final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1080, imageQuality: 85);
            if (x == null) return;
            final bytes = await x.readAsBytes();
            setS(() {
              previewBytes = bytes;
              uploading = true;
            });
            try {
              final res = await context.read<AppProvider>().api.uploadBytes(
                    '/api/forms/upload',
                    'file',
                    bytes,
                    filename: x.name.isNotEmpty ? x.name : 'vcat.jpg',
                  );
              final u = '${res['url'] ?? ''}'.trim();
              if (u.isNotEmpty) setS(() => imgCtrl.text = u);
            } catch (_) {
              if (mounted) karaToast(context, 'آپلود تصویر ناموفق بود', error: true);
            } finally {
              setS(() => uploading = false);
            }
          }

          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.92),
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: lineCol)),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [accent, Color.lerp(accent, const Color(0xFF0F172A), 0.25) ?? accent]),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(_virtIconByKey(iconKey), color: Colors.white, size: 21),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              existing == null
                                  ? (parentId > 0 ? 'ایجاد زیردسته جدید' : 'ایجاد دسته اصلی جدید')
                                  : 'ویرایش ${parentId > 0 ? 'زیردسته' : 'دسته'}',
                              style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 14.5, fontWeight: FontWeight.w900),
                            ),
                            Text('با قابلیت آپلود عکس، انتخاب آیکون و رنگ اختصاصی', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 9.8)),
                          ],
                        ),
                      ),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: Icon(Icons.close_rounded, color: subInk)),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Live preview banner card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [accent, Color.lerp(accent, const Color(0xFF0F172A), 0.3) ?? accent]),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: hasImg
                              ? (previewBytes != null
                                  ? Image.memory(previewBytes!, fit: BoxFit.cover)
                                  : Image.network(resolvedImg, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(_virtIconByKey(iconKey), color: Colors.white, size: 26)))
                              : Icon(_virtIconByKey(iconKey), color: Colors.white, size: 26),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                titleCtrl.text.trim().isEmpty ? 'عنوان دسته / زیردسته' : titleCtrl.text.trim(),
                                style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 13.5, fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                subCtrl.text.trim().isEmpty ? 'پیش‌نمایش زنده ظاهر دسته' : subCtrl.text.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10.6),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: (parentId > 0 ? const Color(0xFF0EA5E9) : accent).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            parentId > 0 ? 'زیردسته' : 'دسته اصلی',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, fontWeight: FontWeight.w900, color: parentId > 0 ? const Color(0xFF0EA5E9) : accent),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Image Upload Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: lineCol)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('تصویر دسته / زیردسته (اختیاری)', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.8, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: pickImage,
                                child: Container(
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: accent.withValues(alpha: 0.45)),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (uploading)
                                        SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: accent))
                                      else
                                        Icon(Icons.add_photo_alternate_rounded, color: accent, size: 19),
                                      const SizedBox(width: 6),
                                      Text(
                                        uploading ? 'در حال آپلود...' : (hasImg ? 'تعویض تصویر از گالری' : 'انتخاب تصویر از گالری'),
                                        style: TextStyle(fontFamily: 'Shabnam', color: accent, fontSize: 11.4, fontWeight: FontWeight.w900),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (hasImg) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                style: IconButton.styleFrom(backgroundColor: const Color(0xFFEF4444).withValues(alpha: 0.12)),
                                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
                                onPressed: () => setS(() {
                                  previewBytes = null;
                                  imgCtrl.clear();
                                }),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        _inp(imgCtrl, 'یا لینک مستقیم عکس (https://...)'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Main Info & Parent Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: lineCol)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('مشخصات و ساختار سلسله‌مراتبی', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.8, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 10),
                        if (availableParents.isNotEmpty) ...[
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setS(() => parentId = 0),
                                  child: Container(
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: parentId == 0 ? accent : innerBg,
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(color: parentId == 0 ? accent : lineCol),
                                    ),
                                    child: Center(
                                      child: Text('دسته اصلی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w900, color: parentId == 0 ? Colors.white : subInk)),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setS(() => parentId = int.tryParse('${availableParents.first['id'] ?? 0}') ?? 0),
                                  child: Container(
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: parentId > 0 ? const Color(0xFF0EA5E9) : innerBg,
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(color: parentId > 0 ? const Color(0xFF0EA5E9) : lineCol),
                                    ),
                                    child: Center(
                                      child: Text('زیردسته', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w900, color: parentId > 0 ? Colors.white : subInk)),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (parentId > 0) ...[
                            const SizedBox(height: 9),
                            DropdownButtonFormField<int>(
                              value: availableParents.any((p) => int.tryParse('${p['id']}') == parentId)
                                  ? parentId
                                  : int.tryParse('${availableParents.first['id']}'),
                              dropdownColor: cardBg,
                              style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12),
                              decoration: InputDecoration(
                                labelText: 'انتخاب دسته والد',
                                labelStyle: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 11),
                                filled: true,
                                fillColor: innerBg,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: lineCol)),
                              ),
                              items: availableParents
                                  .map((p) => DropdownMenuItem<int>(
                                        value: int.tryParse('${p['id'] ?? 0}') ?? 0,
                                        child: Text('${p['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12)),
                                      ))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setS(() => parentId = v);
                              },
                            ),
                          ],
                          const SizedBox(height: 10),
                        ],
                        _inp(titleCtrl, 'عنوان دسته / زیردسته (مثلاً هوش مصنوعی)'),
                        const SizedBox(height: 8),
                        _inp(subCtrl, 'توضیح کوتاه (اختیاری)'),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(flex: 3, child: _inp(slugCtrl, 'شناسه انگلیسی (اختیاری: ai)')),
                            const SizedBox(width: 8),
                            Expanded(flex: 2, child: _inp(sortCtrl, 'ترتیب نمایش (۰, ۱, ۲)')),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Color & Icon Picker Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: lineCol)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('رنگ و آیکون اختصاصی', style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11.8, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 9),
                        Wrap(
                          spacing: 9,
                          runSpacing: 9,
                          children: _kVirtCatColors.map((hex) {
                            final col = _virtColorFromHex(hex);
                            final sel = colorHex.toUpperCase() == hex.toUpperCase();
                            return GestureDetector(
                              onTap: () => setS(() => colorHex = hex),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: col,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: sel ? Colors.white : Colors.transparent, width: 2.5),
                                  boxShadow: sel ? [BoxShadow(color: col.withValues(alpha: 0.6), blurRadius: 8)] : const [],
                                ),
                                child: sel ? const Icon(Icons.check_rounded, color: Colors.white, size: 16) : null,
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: _kVirtCatIcons.map((ic) {
                            final sel = iconKey == ic.key;
                            return GestureDetector(
                              onTap: () => setS(() => iconKey = ic.key),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: sel ? accent : innerBg,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: sel ? accent : lineCol),
                                ),
                                child: Icon(ic.icon, size: 20, color: sel ? Colors.white : subInk),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Active Toggle
                  GestureDetector(
                    onTap: () => setS(() => active = !active),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: active ? const Color(0xFF10B981).withValues(alpha: 0.6) : lineCol),
                      ),
                      child: Row(
                        children: [
                          Icon(active ? Icons.visibility_rounded : Icons.visibility_off_rounded, color: active ? const Color(0xFF10B981) : subInk, size: 20),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              active ? 'فعال و قابل نمایش برای کاربران' : 'مخفی (فقط در پنل ادمین)',
                              style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                          ),
                          Switch(
                            value: active,
                            activeColor: const Color(0xFF10B981),
                            onChanged: (v) => setS(() => active = v),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  KaraGlowPayButton(
                    loading: saving || uploading,
                    colors: const [Color(0xFF4F46E5), Color(0xFF9333EA)],
                    label: existing == null ? 'ثبت و ایجاد دسته' : 'ذخیره تغییرات دسته',
                    icon: Icons.check_circle_rounded,
                    onTap: (saving || uploading)
                        ? null
                        : () async {
                            if (titleCtrl.text.trim().isEmpty) {
                              karaToast(context, 'عنوان دسته الزامی است.', error: true);
                              return;
                            }
                            setS(() => saving = true);
                            try {
                              await context.read<AppProvider>().api.post('/api/admin/virtual/categories', {
                                if (existing?['id'] != null) 'id': existing!['id'],
                                'title': titleCtrl.text.trim(),
                                'subtitle': subCtrl.text.trim(),
                                'key': slugCtrl.text.trim(),
                                'parent_id': parentId,
                                'icon': iconKey,
                                'color': colorHex,
                                'image_url': imgCtrl.text.trim(),
                                'sort_order': int.tryParse(_toEnDigits(sortCtrl.text)) ?? 0,
                                'active': active,
                              });
                              if (!mounted) return;
                              Navigator.pop(ctx);
                              karaToast(context, existing == null ? 'دسته با موفقیت ایجاد شد' : 'تغییرات دسته ذخیره شد');
                              await _load();
                            } catch (_) {
                              setS(() => saving = false);
                              if (mounted) karaToast(context, 'ذخیره دسته ناموفق بود', error: true);
                            }
                          },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _deleteCategory(Map<String, dynamic> cat, int childCount) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('حذف دسته‌بندی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900)),
        content: Text(
          childCount > 0
              ? 'آیا از حذف «${cat['title'] ?? ''}» و ${faFormatInt(childCount)} زیردسته زیرمجموعه آن مطمئن هستید؟'
              : 'آیا از حذف «${cat['title'] ?? ''}» مطمئن هستید؟',
          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12.2),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dCtx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('حذف قطعی', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.delete('/api/admin/virtual/categories/${cat['id']}');
      if (mounted) karaToast(context, 'دسته حذف شد');
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف دسته ناموفق بود', error: true);
    }
  }

  List<Widget> _buildCategoriesTab(KaraColors c) {
    final mains = _mainCats;
    return [
      Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _openCategoryEditor(),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [BoxShadow(color: const Color(0xFF7C3AED).withValues(alpha: 0.28), blurRadius: 10, offset: const Offset(0, 4))],
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.create_new_folder_rounded, color: Colors.white, size: 18),
                    SizedBox(width: 6),
                    Text('دسته اصلی جدید', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
            ),
          ),
          if (mains.isNotEmpty) ...[
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () => _openCategoryEditor(defaultParentId: int.tryParse('${mains.first['id'] ?? 0}') ?? 0),
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.55), width: 1.2),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.account_tree_rounded, color: Color(0xFF0EA5E9), size: 18),
                      SizedBox(width: 6),
                      Text('زیردسته جدید', style: TextStyle(fontFamily: 'Shabnam', color: Color(0xFF0EA5E9), fontSize: 12, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 12),
      if (mains.isEmpty)
        const KaraEmpty(
          icon: Icons.category_outlined,
          title: 'هنوز دسته اختصاصی ثبت نشده',
          message: 'با دکمه «دسته اصلی جدید» اولین دسته را با عکس، رنگ و آیکون دلخواه بسازید و سپس زیردسته‌های آن را اضافه کنید.',
        )
      else
        ...mains.map((cat) {
          final cid = int.tryParse('${cat['id'] ?? 0}') ?? 0;
          final cKey = '${cat['key'] ?? ''}';
          final subs = _subsOf(cid);
          final prodCount = _products.where((p) => '${p['category'] ?? ''}' == cKey).length;
          final col = _virtColorFromHex('${cat['color'] ?? '#7C3AED'}');
          final img = _resolveUrl('${cat['image_url'] ?? ''}');
          final isActive = cat['active'] != false;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: col.withValues(alpha: isActive ? 0.38 : 0.16), width: 1.15),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.2 : 0.04), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [col, Color.lerp(col, const Color(0xFF0F172A), 0.28) ?? col]),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: img.isNotEmpty
                          ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(_virtIconByKey('${cat['icon'] ?? 'view_in_ar'}'), color: Colors.white, size: 24))
                          : Icon(_virtIconByKey('${cat['icon'] ?? 'view_in_ar'}'), color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '${cat['title'] ?? ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (isActive ? const Color(0xFF10B981) : const Color(0xFF64748B)).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  isActive ? 'فعال' : 'مخفی',
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 9, fontWeight: FontWeight.w900, color: isActive ? const Color(0xFF10B981) : const Color(0xFF64748B)),
                                ),
                              ),
                            ],
                          ),
                          if ('${cat['subtitle'] ?? ''}'.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text('${cat['subtitle']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary)),
                          ],
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(color: col.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(7)),
                                child: Text('${faFormatInt(subs.length)} زیردسته', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, fontWeight: FontWeight.w800, color: col)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(7), border: Border.all(color: c.cardBorder)),
                                child: Text('${faFormatInt(prodCount)} محصول', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'افزودن زیردسته',
                      icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFF0EA5E9), size: 21),
                      onPressed: () => _openCategoryEditor(defaultParentId: cid),
                    ),
                    IconButton(
                      tooltip: 'ویرایش',
                      icon: Icon(Icons.edit_rounded, color: col, size: 20),
                      onPressed: () => _openCategoryEditor(existing: cat),
                    ),
                    IconButton(
                      tooltip: 'حذف',
                      icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
                      onPressed: () => _deleteCategory(cat, subs.length),
                    ),
                  ],
                ),
                if (subs.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: subs.map((sc) {
                        final sCol = _virtColorFromHex('${sc['color'] ?? '#0EA5E9'}');
                        final sImg = _resolveUrl('${sc['image_url'] ?? ''}');
                        final sAct = sc['active'] != false;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: sCol.withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(color: sCol.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(9)),
                                clipBehavior: Clip.antiAlias,
                                child: sImg.isNotEmpty
                                    ? Image.network(sImg, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(_virtIconByKey('${sc['icon'] ?? 'widgets'}'), color: sCol, size: 17))
                                    : Icon(_virtIconByKey('${sc['icon'] ?? 'widgets'}'), color: sCol, size: 17),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${sc['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                    if (!sAct)
                                      const Text('مخفی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, color: Color(0xFF64748B))),
                                  ],
                                ),
                              ),
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(6),
                                icon: Icon(Icons.edit_rounded, color: sCol, size: 17),
                                onPressed: () => _openCategoryEditor(existing: sc),
                              ),
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(6),
                                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 17),
                                onPressed: () => _deleteCategory(sc, 0),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
    ];
  }

  Widget _kpi(String label, String val) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(val, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
            Text(label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 9.8)),
          ]),
        ),
      );

  Widget _tabBtn(KaraColors c, int idx, String label) {
    final sel = _tab == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = idx),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: sel ? const Color(0xFF7C3AED) : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(child: Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textSecondary))),
        ),
      ),
    );
  }
}

String _toEnDigits(String s) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    final fi = fa.indexOf(ch);
    final ai = ar.indexOf(ch);
    if (fi >= 0) {
      buf.write(fi);
    } else if (ai >= 0) {
      buf.write(ai);
    } else {
      buf.write(ch);
    }
  }
  return buf.toString();
}

String _formatPriceRaw(String raw) {
  final digits = _toEnDigits(raw).replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty || digits == '0') return '';
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return buf.toString();
}

int _parsePrice(String raw) {
  final digits = _toEnDigits(raw).replaceAll(RegExp(r'[^0-9]'), '');
  return int.tryParse(digits) ?? 0;
}

class _KaraPriceFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = _toEnDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    final trimmed = digits.replaceFirst(RegExp(r'^0+'), '');
    if (trimmed.isEmpty) {
      return const TextEditingValue(text: '0', selection: TextSelection.collapsed(offset: 1));
    }
    final buf = StringBuffer();
    for (var i = 0; i < trimmed.length; i++) {
      if (i > 0 && (trimmed.length - i) % 3 == 0) buf.write(',');
      buf.write(trimmed[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
