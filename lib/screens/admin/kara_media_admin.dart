import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

/// پنل مدیریت حرفه‌ای و انیمیشنی بخش مولتی‌مدیا (آرشیو فیلم، کلیپ و اشتراک ماهانه)
class KaraMediaAdminPanel extends StatefulWidget {
  const KaraMediaAdminPanel({super.key});

  @override
  State<KaraMediaAdminPanel> createState() => _KaraMediaAdminPanelState();
}

class _KaraMediaAdminPanelState extends State<KaraMediaAdminPanel> {
  static const _mediaPink = Color(0xFFEC4899);
  static const _mediaPurple = Color(0xFF8B5CF6);

  int _tab = 0; // 0: videos/clips, 1: categories, 2: subscription settings
  bool _loading = true;
  bool _savingSettings = false;
  bool _globalFree = false;
  String _selectedCatFilter = 'all';

  final _globalPriceCtrl = TextEditingController();
  List<Map<String, dynamic>> _cats = [];
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _globalPriceCtrl.dispose();
    super.dispose();
  }

  int _parseDigits(String raw) {
    final norm = raw
        .replaceAll('۰', '0').replaceAll('۱', '1').replaceAll('۲', '2').replaceAll('۳', '3').replaceAll('۴', '4')
        .replaceAll('۵', '5').replaceAll('۶', '6').replaceAll('۷', '7').replaceAll('۸', '8').replaceAll('۹', '9')
        .replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(norm) ?? 0;
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/media');
      if (!mounted) return;
      final mp = int.tryParse('${res['monthly_price'] ?? 0}') ?? 0;
      setState(() {
        _globalFree = res['global_free'] == true;
        _globalPriceCtrl.text = mp > 0 ? faFormatInt(mp) : '0';
        _cats = ((res['categories'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _items = ((res['items'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _savingSettings = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/media/settings', {
        'global_free': _globalFree,
        'monthly_price': _parseDigits(_globalPriceCtrl.text),
      });
      if (!mounted) return;
      karaToast(context, 'تنظیمات اشتراک مولتی‌مدیا ذخیره شد.');
    } catch (e) {
      if (!mounted) return;
      karaToast(context, e is KaraApiException ? e.message : 'ذخیره تنظیمات ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _savingSettings = false);
    }
  }

  Future<void> _deleteCategory(String id) async {
    try {
      await context.read<AppProvider>().api.delete('/api/admin/media/category/$id');
      if (!mounted) return;
      karaToast(context, 'دسته‌بندی حذف شد.');
      if (_selectedCatFilter == id) _selectedCatFilter = 'all';
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف دسته‌بندی ناموفق بود.', error: true);
    }
  }

  Future<void> _deleteItem(String id) async {
    try {
      await context.read<AppProvider>().api.delete('/api/admin/media/item/$id');
      if (!mounted) return;
      karaToast(context, 'ویدیو / کلیپ حذف شد.');
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف ویدیو ناموفق بود.', error: true);
    }
  }

  String _catTitle(String cid) {
    for (final cat in _cats) {
      if ('${cat['id']}' == cid) return '${cat['title'] ?? ''}';
    }
    return 'بدون دسته‌بندی';
  }

  Widget _field(KaraColors c, String label, TextEditingController ctrl, {String? hint, int maxLines = 1, TextInputType? keyboard, bool ltr = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          maxLines: maxLines,
          keyboardType: keyboard,
          textDirection: ltr ? TextDirection.ltr : null,
          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
            filled: true,
            fillColor: c.card,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _mediaPink, width: 1.4)),
          ),
        ),
      ],
    );
  }

  void _openCategorySheet([Map<String, dynamic>? existing]) {
    final titleCtrl = TextEditingController(text: '${existing?['title'] ?? ''}');
    final descCtrl = TextEditingController(text: '${existing?['desc'] ?? ''}');
    final coverCtrl = TextEditingController(text: '${existing?['cover_url'] ?? ''}');
    final monthlyCtrl = TextEditingController(text: (int.tryParse('${existing?['monthly_price'] ?? 0}') ?? 0) > 0 ? '${existing?['monthly_price']}' : '0');
    bool isFree = existing?['is_free'] == true;
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final c = KaraColors.of(ctx);
          return Container(
            padding: EdgeInsets.fromLTRB(18, 12, 18, 22 + MediaQuery.of(ctx).viewInsets.bottom),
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
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 14),
                  Text(
                    existing == null ? 'افزودن دسته‌بندی مولتی‌مدیا' : 'ویرایش دسته‌بندی',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary),
                  ),
                  const SizedBox(height: 12),
                  _field(c, 'عنوان دسته‌بندی *', titleCtrl, hint: 'مثلاً آموزش‌های ویژه، کلیپ‌های اختصاصی'),
                  const SizedBox(height: 10),
                  _field(c, 'توضیحات', descCtrl, hint: 'معرفی کوتاه این آرشیو...', maxLines: 2),
                  const SizedBox(height: 10),
                  _field(c, 'لینک تصویر کاور (اختیاری)', coverCtrl, hint: 'https://...', ltr: true),
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text('دسترسی رایگان برای همه کاربران', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
                    value: isFree,
                    activeColor: c.success,
                    onChanged: (v) => setS(() => isFree = v),
                  ),
                  if (!isFree) ...[
                    _field(c, 'قیمت اشتراک ماهانه این دسته (تومان)', monthlyCtrl, keyboard: TextInputType.number, ltr: true),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: _mediaPink, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: saving
                        ? null
                        : () async {
                            final t = titleCtrl.text.trim();
                            if (t.isEmpty) {
                              karaToast(ctx, 'عنوان دسته‌بندی الزامی است.', error: true);
                              return;
                            }
                            setS(() => saving = true);
                            try {
                              await context.read<AppProvider>().api.post('/api/admin/media/category', {
                                if (existing != null) 'id': existing['id'],
                                'title': t,
                                'desc': descCtrl.text.trim(),
                                'cover_url': coverCtrl.text.trim(),
                                'is_free': isFree,
                                'monthly_price': isFree ? 0 : _parseDigits(monthlyCtrl.text),
                              });
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              karaToast(context, 'دسته‌بندی ذخیره شد.');
                              await _load();
                            } catch (_) {
                              setS(() => saving = false);
                              if (ctx.mounted) karaToast(ctx, 'ذخیره دسته‌بندی ناموفق بود.', error: true);
                            }
                          },
                    icon: const Icon(Icons.save_rounded, size: 19),
                    label: Text(saving ? 'در حال ذخیره...' : 'ذخیره دسته‌بندی', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openItemSheet([Map<String, dynamic>? existing]) {
    if (_cats.isEmpty) {
      karaToast(context, 'ابتدا یک دسته‌بندی برای ویدیوها بسازید.', error: true);
      setState(() => _tab = 1);
      return;
    }
    final titleCtrl = TextEditingController(text: '${existing?['title'] ?? ''}');
    final descCtrl = TextEditingController(text: '${existing?['desc'] ?? ''}');
    final urlCtrl = TextEditingController(text: '${existing?['url'] ?? ''}');
    final thumbCtrl = TextEditingController(text: '${existing?['thumb_url'] ?? ''}');
    final durCtrl = TextEditingController(text: '${existing?['duration'] ?? ''}');
    String catId = '${existing?['category_id'] ?? _cats.first['id']}';
    bool isFree = existing?['is_free'] == true;
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final c = KaraColors.of(ctx);
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.90),
            padding: EdgeInsets.fromLTRB(18, 12, 18, 22 + MediaQuery.of(ctx).viewInsets.bottom),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border.all(color: c.cardBorder),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [_mediaPink, _mediaPurple]),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.video_call_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          existing == null ? 'افزودن ویدیو / کلیپ جدید' : 'ویرایش ویدیو / کلیپ',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary),
                        ),
                      ),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: Icon(Icons.close_rounded, color: c.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _field(c, 'عنوان ویدیو / کلیپ *', titleCtrl, hint: 'مثلاً قسمت اول آموزش جامع'),
                  const SizedBox(height: 10),
                  Text('انتخاب دسته‌بندی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _cats.map((cat) {
                      final id = '${cat['id']}';
                      final sel = catId == id;
                      return ChoiceChip(
                        label: Text('${cat['title'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: sel ? Colors.white : c.textPrimary)),
                        selected: sel,
                        selectedColor: _mediaPink,
                        backgroundColor: c.card,
                        onSelected: (_) => setS(() => catId = id),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  _field(c, 'لینک پخش / فایل ویدیو *', urlCtrl, hint: 'https://.../video.mp4 یا لینک استریم HLS', ltr: true),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(flex: 2, child: _field(c, 'لینک تصویر بندانگشتی (کاور)', thumbCtrl, hint: 'https://...', ltr: true)),
                      const SizedBox(width: 8),
                      Expanded(child: _field(c, 'مدت زمان', durCtrl, hint: '12:45', ltr: true)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _field(c, 'توضیحات کامل ویدیو', descCtrl, hint: 'جزئیات، سرفصل‌ها و توضیحات نمایش‌داده‌شده به کاربر...', maxLines: 3),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text('نمایش رایگان (پیش‌نمایش برای همه)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
                    value: isFree,
                    activeColor: c.success,
                    onChanged: (v) => setS(() => isFree = v),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _mediaPink,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            final t = titleCtrl.text.trim();
                            final u = urlCtrl.text.trim();
                            if (t.isEmpty || u.isEmpty) {
                              karaToast(ctx, 'عنوان و لینک ویدیو الزامی هستند.', error: true);
                              return;
                            }
                            setS(() => saving = true);
                            try {
                              await context.read<AppProvider>().api.post('/api/admin/media/item', {
                                if (existing != null) 'id': existing['id'],
                                'category_id': catId,
                                'title': t,
                                'desc': descCtrl.text.trim(),
                                'url': u,
                                'thumb_url': thumbCtrl.text.trim(),
                                'duration': durCtrl.text.trim(),
                                'is_free': isFree,
                              });
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              karaToast(context, 'ویدیو / کلیپ با موفقیت منتشر شد.');
                              await _load();
                            } catch (e) {
                              setS(() => saving = false);
                              if (ctx.mounted) karaToast(ctx, e is KaraApiException ? e.message : 'ثبت ویدیو ناموفق بود.', error: true);
                            }
                          },
                    icon: const Icon(Icons.publish_rounded, size: 20),
                    label: Text(saving ? 'در حال انتشار...' : 'انتشار ویدیو / کلیپ', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: _mediaPink));

    final tabs = <({String label, IconData icon})>[
      (label: 'ویدیوها (${faFormatInt(_items.length)})', icon: Icons.play_circle_rounded),
      (label: 'دسته‌ها (${faFormatInt(_cats.length)})', icon: Icons.folder_rounded),
      (label: 'اشتراک', icon: Icons.workspace_premium_rounded),
    ];

    return Column(
      children: [
        // Cinematic Header Banner
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_mediaPink, _mediaPurple],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: _mediaPink.withValues(alpha: 0.28), blurRadius: 16, offset: const Offset(0, 6))],
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(13)),
                  child: const Icon(Icons.movie_creation_rounded, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('مدیریت مولتی‌مدیا و آرشیو', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                      Text(
                        _globalFree ? 'وضعیت: کل آرشیو رایگان' : 'اشتراک ماهانه: ${_globalPriceCtrl.text} تومان',
                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _mediaPink,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                  onPressed: () => _tab == 1 ? _openCategorySheet() : _openItemSheet(),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: Text(
                    _tab == 1 ? 'دسته' : 'ویدیو',
                    style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Sliding 3-tab bar
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(15), border: Border.all(color: c.cardBorder)),
            child: Row(
              children: List.generate(tabs.length, (idx) {
                final sel = _tab == idx;
                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: () => setState(() => _tab = idx),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        gradient: sel ? const LinearGradient(colors: [_mediaPink, _mediaPurple]) : null,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(tabs[idx].icon, size: 14, color: sel ? Colors.white : c.textSecondary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              tabs[idx].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: sel ? Colors.white : c.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _tab == 0
                ? _buildItemsTab(c)
                : (_tab == 1 ? _buildCatsTab(c) : _buildSettingsTab(c)),
          ),
        ),
      ],
    );
  }

  Widget _buildItemsTab(KaraColors c) {
    final visible = _selectedCatFilter == 'all'
        ? _items
        : _items.where((it) => '${it['category_id']}' == _selectedCatFilter).toList();
    return RefreshIndicator(
      key: const ValueKey('media_items'),
      onRefresh: _load,
      color: _mediaPink,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (_cats.isNotEmpty) ...[
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ChoiceChip(
                    label: Text('همه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: _selectedCatFilter == 'all' ? Colors.white : c.textSecondary)),
                    selected: _selectedCatFilter == 'all',
                    selectedColor: _mediaPink,
                    backgroundColor: c.card,
                    onSelected: (_) => setState(() => _selectedCatFilter = 'all'),
                  ),
                  const SizedBox(width: 6),
                  ..._cats.map((cat) {
                    final id = '${cat['id']}';
                    final sel = _selectedCatFilter == id;
                    return Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text('${cat['title'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: sel ? Colors.white : c.textSecondary)),
                        selected: sel,
                        selectedColor: _mediaPink,
                        backgroundColor: c.card,
                        onSelected: (_) => setState(() => _selectedCatFilter = id),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (visible.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: KaraEmpty(
                icon: Icons.video_library_outlined,
                title: 'ویدیو یا کلیپی ثبت نشده است',
                message: 'ابتدا یک دسته‌بندی بسازید و سپس با دکمه «+ ویدیو» کلیپ‌های خود را با توضیحات کامل اضافه کنید.',
              ),
            )
          else
            ...visible.asMap().entries.map((entry) {
              final it = entry.value;
              final thumb = '${it['thumb_url'] ?? ''}'.trim();
              final isFree = it['is_free'] == true;
              final dur = '${it['duration'] ?? ''}'.trim();
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        children: [
                          Container(
                            width: 82,
                            height: 64,
                            color: c.surface,
                            child: thumb.isNotEmpty
                                ? Image.network(thumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.play_circle_filled_rounded, color: _mediaPink, size: 30))
                                : const Icon(Icons.play_circle_filled_rounded, color: _mediaPink, size: 30),
                          ),
                          if (dur.isNotEmpty)
                            Positioned(
                              bottom: 3,
                              right: 3,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(5)),
                                child: Text(dur, style: const TextStyle(fontFamily: 'Poppins', fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white)),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${it['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          const SizedBox(height: 3),
                          Text(_catTitle('${it['category_id']}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: (isFree ? c.success : _mediaPurple).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(isFree ? 'رایگان' : 'اشتراکی (VIP)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.5, fontWeight: FontWeight.w800, color: isFree ? c.success : _mediaPurple)),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        IconButton(icon: Icon(Icons.edit_rounded, size: 18, color: c.primary), onPressed: () => _openItemSheet(it)),
                        IconButton(icon: Icon(Icons.delete_outline_rounded, size: 18, color: c.danger), onPressed: () => _deleteItem('${it['id']}')),
                      ],
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: (entry.key.clamp(0, 6) * 35).ms, duration: 220.ms);
            }),
        ],
      ),
    );
  }

  Widget _buildCatsTab(KaraColors c) {
    return ListView(
      key: const ValueKey('media_cats'),
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      children: [
        if (_cats.isEmpty)
          const KaraEmpty(icon: Icons.folder_open_rounded, title: 'دسته‌بندی مولتی‌مدیا ثبت نشده', message: 'با دکمه «+ دسته» اولین دسته‌بندی ویدیو و کلیپ را ایجاد کنید.')
        else
          ..._cats.map((cat) {
            final isFree = cat['is_free'] == true;
            final mp = int.tryParse('${cat['monthly_price'] ?? 0}') ?? 0;
            final count = _items.where((it) => '${it['category_id']}' == '${cat['id']}').length;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [_mediaPink, _mediaPurple]),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.folder_special_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${cat['title'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                        const SizedBox(height: 3),
                        Text(
                          '${faFormatInt(count)} ویدیو • ${isFree ? 'رایگان' : '${faFormatInt(mp)} تومان/ماه'}',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(icon: Icon(Icons.edit_rounded, size: 18, color: c.primary), onPressed: () => _openCategorySheet(cat)),
                  IconButton(icon: Icon(Icons.delete_outline_rounded, size: 18, color: c.danger), onPressed: () => _deleteCategory('${cat['id']}')),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildSettingsTab(KaraColors c) {
    return ListView(
      key: const ValueKey('media_settings'),
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: _mediaPurple.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
                    child: const Icon(Icons.workspace_premium_rounded, color: _mediaPurple, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('اشتراک ماهانه کل آرشیو', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                        Text('دسترسی آنی پس از پرداخت کیف پول کاربر', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text('رایگان بودن کل بخش مولتی‌مدیا', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                  subtitle: Text('در صورت فعال بودن، همه کاربران بدون پرداخت دسترسی دارند', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                  value: _globalFree,
                  activeColor: c.success,
                  onChanged: (v) => setState(() => _globalFree = v),
                ),
              ),
              const SizedBox(height: 12),
              _field(c, 'قیمت اشتراک ماهانه کل آرشیو (تومان)', _globalPriceCtrl, keyboard: TextInputType.number, ltr: true),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _mediaPink,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _savingSettings ? null : _saveSettings,
                icon: _savingSettings ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_rounded, size: 19),
                label: Text(_savingSettings ? 'در حال ذخیره...' : 'ذخیره تنظیمات اشتراک', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
