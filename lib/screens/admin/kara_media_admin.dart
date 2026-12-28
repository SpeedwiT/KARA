import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

/// Instagram Creator Studio–style Multimedia Admin Panel:
/// - Upload videos directly from Gallery (Web & Android) + Cover thumbnail
/// - Full caption, duration, Free/VIP toggle, and category assignment
/// - Sleek Category manager with live counts & Instagram-style video grid
class KaraMediaAdminPanel extends StatefulWidget {
  const KaraMediaAdminPanel({super.key});

  @override
  State<KaraMediaAdminPanel> createState() => _KaraMediaAdminPanelState();
}

class _KaraMediaAdminPanelState extends State<KaraMediaAdminPanel> {
  static const _igGrad = [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCB045)];
  static const _igPink = Color(0xFFE1306C);

  bool _loading = true;
  int _tab = 0; // 0: Videos, 1: Categories, 2: Subscription Settings
  String _selectedCatFilter = 'all';

  List<Map<String, dynamic>> _cats = [];
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _plans = [];
  bool _globalFree = false;
  int _monthlyPrice = 0;
  String _subDesc = '';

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
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/media');
      if (!mounted) return;
      final settings = res['settings'] is Map ? Map<String, dynamic>.from(res['settings']) : <String, dynamic>{};
      final rawCats = (res['categories'] as List?) ?? const [];
      final rawItems = (res['items'] as List?) ?? const [];
      final rawPlans = (res['plans'] as List?) ?? const [];
      setState(() {
        _cats = rawCats.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _items = rawItems.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _plans = rawPlans.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _globalFree = res['global_free'] == true;
        _monthlyPrice = int.tryParse('${res['monthly_price'] ?? settings['monthly_price'] ?? 0}') ?? 0;
        _subDesc = '${settings['description'] ?? ''}';
      });
    } catch (e) {
      if (mounted) karaToast(context, 'خطا در دریافت اطلاعات مولتی‌مدیا', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _catTitle(String id) {
    final hit = _cats.where((c) => '${c['id']}' == id);
    return hit.isNotEmpty ? '${hit.first['title'] ?? 'بدون دسته'}' : 'بدون دسته';
  }

  Future<void> _deleteCategory(String id, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف دسته‌بندی', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
        content: Text('آیا از حذف دسته «$title» مطمئن هستید؟', style: const TextStyle(fontFamily: 'Shabnam')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.delete('/api/admin/media/category/$id');
      if (mounted) karaToast(context, 'دسته‌بندی حذف شد.');
      if (_selectedCatFilter == id) _selectedCatFilter = 'all';
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف دسته‌بندی ناموفق بود.', error: true);
    }
  }

  Future<void> _deleteItem(String id, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف ویدیو', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
        content: Text('آیا از حذف «$title» مطمئن هستید؟', style: const TextStyle(fontFamily: 'Shabnam')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.delete('/api/admin/media/item/$id');
      if (mounted) karaToast(context, 'ویدیو حذف شد.');
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف ویدیو ناموفق بود.', error: true);
    }
  }

  Future<void> _openCategorySheet([Map<String, dynamic>? existing]) async {
    final titleCtrl = TextEditingController(text: '${existing?['title'] ?? ''}');
    final descCtrl = TextEditingController(text: '${existing?['desc'] ?? existing?['description'] ?? ''}');
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final c = KaraColors.of(ctx);
          return Container(
            padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(ctx).viewInsets.bottom + 22),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 14),
                Text(
                  existing == null ? 'ایجاد دسته‌بندی جدید' : 'ویرایش دسته‌بندی',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'نام دسته‌بندی *',
                    hintText: 'مثلاً: آموزش‌ها، ریلزها، پشت‌صحنه...',
                    prefixIcon: const Icon(Icons.category_rounded, color: _igPink),
                    filled: true,
                    fillColor: c.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'توضیح کوتاه (اختیاری)',
                    prefixIcon: Icon(Icons.short_text_rounded, color: c.textSecondary),
                    filled: true,
                    fillColor: c.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final t = titleCtrl.text.trim();
                          if (t.isEmpty) {
                            karaToast(context, 'نام دسته‌بندی الزامی است.', error: true);
                            return;
                          }
                          setS(() => saving = true);
                          try {
                            await context.read<AppProvider>().api.post('/api/admin/media/category', {
                              if (existing?['id'] != null) 'id': '${existing!['id']}',
                              'title': t,
                              'desc': descCtrl.text.trim(),
                            });
                            if (!mounted) return;
                            Navigator.pop(ctx);
                            karaToast(context, 'دسته‌بندی ذخیره شد.');
                            await _load();
                          } catch (_) {
                            setS(() => saving = false);
                            if (mounted) karaToast(context, 'ذخیره دسته‌بندی ناموفق بود.', error: true);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _igPink,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(saving ? 'در حال ذخیره...' : 'ثبت دسته‌بندی', style: const TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openVideoSheet([Map<String, dynamic>? existing]) async {
    if (_cats.isEmpty) {
      karaToast(context, 'ابتدا حداقل یک دسته‌بندی بسازید.', error: true);
      setState(() => _tab = 1);
      return;
    }

    final titleCtrl = TextEditingController(text: '${existing?['title'] ?? ''}');
    final captionCtrl = TextEditingController(text: '${existing?['desc'] ?? ''}');
    final urlCtrl = TextEditingController(text: '${existing?['url'] ?? ''}');
    final thumbCtrl = TextEditingController(text: '${existing?['thumb_url'] ?? ''}');
    final durationCtrl = TextEditingController(text: '${existing?['duration'] ?? ''}');
    String catId = _cats.any((c) => '${c['id']}' == '${existing?['category_id'] ?? ''}')
        ? '${existing!['category_id']}'
        : '${_cats.first['id']}';
    bool isFree = existing?['is_free'] == true;
    bool uploadingVideo = false;
    bool uploadingThumb = false;
    bool saving = false;
    String pickedVideoName = '';
    String pickedVideoSize = '';
    double uploadProgress = 0.0;
    String uploadError = '';
    Timer? progTimer;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final c = KaraColors.of(ctx);
          final isDark = c.isDark;
          final sheetBg = isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC);
          final cardBg = isDark ? const Color(0xFF131C31) : Colors.white;
          final ink = isDark ? Colors.white : const Color(0xFF0F172A);
          final subInk = isDark ? Colors.white.withValues(alpha: 0.62) : const Color(0xFF64748B);
          final lineCol = isDark ? Colors.white12 : const Color(0xFFE2E8F0);
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.92),
            padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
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
                          gradient: const LinearGradient(colors: _igGrad),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.video_call_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              existing == null ? 'پست ویدیویی جدید' : 'ویرایش ویدیو',
                              style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 15, fontWeight: FontWeight.w900),
                            ),
                            Text('آپلود مستقیم ویدیو بدون محدودیت حجم با کپشن و دسته‌بندی', style: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 10)),
                          ],
                        ),
                      ),
                      IconButton(onPressed: () { progTimer?.cancel(); Navigator.pop(ctx); }, icon: Icon(Icons.close_rounded, color: subInk)),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Gallery Video & Cover Uploaders
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: uploadingVideo
                              ? null
                              : () async {
                                  final picker = ImagePicker();
                                  final x = await picker.pickVideo(source: ImageSource.gallery);
                                  if (x == null) return;
                                  setS(() {
                                    uploadingVideo = true;
                                    uploadProgress = 0.04;
                                    uploadError = '';
                                    pickedVideoName = x.name.isNotEmpty ? x.name : 'video.mp4';
                                  });
                                  try {
                                    final bytes = await x.readAsBytes();
                                    final totalBytes = bytes.length;
                                    final mb = totalBytes / (1024 * 1024);
                                    pickedVideoSize = mb >= 1 ? '${mb.toStringAsFixed(1)} MB' : '${(totalBytes ~/ 1024)} KB';
                                    progTimer?.cancel();
                                    const chunkSize = 2 * 1024 * 1024; // 2 MB chunks (works reliably on web & mobile for any size)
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
                                              'filename': pickedVideoName,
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
                                        throw Exception('آپلود بخش ${idx + 1} از $totalChunks ناموفق بود: $lastErr');
                                      }
                                      finalRes = chunkRes;
                                      if (ctx.mounted) {
                                        final sentMb = end / (1024 * 1024);
                                        setS(() {
                                          uploadProgress = (end / totalBytes).clamp(0.01, 0.99);
                                          pickedVideoSize = '${sentMb.toStringAsFixed(1)} / ${mb.toStringAsFixed(1)} MB';
                                        });
                                      }
                                    }

                                    final rawUrl = '${finalRes['url'] ?? ''}'.trim();
                                    final detectedDur = '${finalRes['duration'] ?? ''}'.trim();
                                    if (rawUrl.isNotEmpty) {
                                      setS(() {
                                        urlCtrl.text = rawUrl;
                                        if (detectedDur.isNotEmpty) durationCtrl.text = detectedDur;
                                        uploadProgress = 1.0;
                                        pickedVideoSize = mb >= 1 ? '${mb.toStringAsFixed(1)} MB' : '${(totalBytes ~/ 1024)} KB';
                                        uploadError = '';
                                      });
                                      final durMsg = detectedDur.isNotEmpty ? ' • مدت: $detectedDur' : '';
                                      if (mounted) karaToast(context, 'ویدیو ($pickedVideoSize$durMsg) با موفقیت ۱۰۰٪ آپلود شد ✓');
                                    } else {
                                      throw Exception('آدرس ویدیو از سرور دریافت نشد.');
                                    }
                                  } catch (e) {
                                    progTimer?.cancel();
                                    final msg = e.toString().replaceFirst('Exception: ', '').trim();
                                    setS(() {
                                      uploadProgress = 0.0;
                                      uploadError = msg.isNotEmpty ? msg : 'خطا در آپلود ویدیو. اتصال اینترنت یا حجم فایل را بررسی کنید.';
                                    });
                                    if (mounted) karaToast(context, 'آپلود ناموفق: $uploadError', error: true);
                                  } finally {
                                    progTimer?.cancel();
                                    if (ctx.mounted) setS(() => uploadingVideo = false);
                                  }
                                },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
                            decoration: BoxDecoration(
                              gradient: urlCtrl.text.trim().isNotEmpty
                                  ? const LinearGradient(colors: [Color(0xFF065F46), Color(0xFF10B981)])
                                  : null,
                              color: urlCtrl.text.trim().isEmpty ? cardBg : null,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: urlCtrl.text.trim().isNotEmpty
                                    ? const Color(0xFF10B981)
                                    : (uploadError.isNotEmpty ? const Color(0xFFEF4444) : _igPink.withValues(alpha: 0.55)),
                                width: 1.3,
                              ),
                            ),
                            child: Column(
                              children: [
                                if (uploadingVideo)
                                  Text(
                                    '${faFormatInt((uploadProgress * 100).round())}٪',
                                    style: TextStyle(fontFamily: 'Shabnam', color: _igPink, fontSize: 18, fontWeight: FontWeight.w900),
                                  )
                                else
                                  Icon(
                                    urlCtrl.text.trim().isNotEmpty ? Icons.check_circle_rounded : Icons.video_library_rounded,
                                    color: urlCtrl.text.trim().isNotEmpty ? Colors.white : _igPink,
                                    size: 27,
                                  ),
                                const SizedBox(height: 5),
                                Text(
                                  uploadingVideo
                                      ? 'در حال ارسال...'
                                      : (urlCtrl.text.trim().isNotEmpty ? 'ویدیو آپلود شد ✓' : 'انتخاب ویدیو از گالری'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    color: urlCtrl.text.trim().isNotEmpty ? Colors.white : ink,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (pickedVideoName.isNotEmpty)
                                  Text(
                                    pickedVideoSize.isNotEmpty ? '$pickedVideoName • $pickedVideoSize' : pickedVideoName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      color: urlCtrl.text.trim().isNotEmpty ? Colors.white70 : subInk,
                                      fontSize: 8.8,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: uploadingThumb
                              ? null
                              : () async {
                                  final picker = ImagePicker();
                                  final x = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1080, imageQuality: 82);
                                  if (x == null) return;
                                  setS(() => uploadingThumb = true);
                                  try {
                                    final bytes = await x.readAsBytes();
                                    final fname = x.name.isNotEmpty ? x.name : 'cover.jpg';
                                    final res = await context.read<AppProvider>().api.uploadBytes('/api/forms/upload', 'file', bytes, filename: fname);
                                    final rawUrl = '${res['url'] ?? ''}'.trim();
                                    if (rawUrl.isNotEmpty) {
                                      setS(() => thumbCtrl.text = rawUrl);
                                      if (mounted) karaToast(context, 'کاور ویدیو آپلود شد.');
                                    }
                                  } catch (_) {
                                    if (mounted) karaToast(context, 'آپلود کاور ناموفق بود.', error: true);
                                  } finally {
                                    if (ctx.mounted) setS(() => uploadingThumb = false);
                                  }
                                },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: thumbCtrl.text.trim().isNotEmpty ? const Color(0xFF0EA5E9) : lineCol,
                                width: 1.2,
                              ),
                            ),
                            child: Column(
                              children: [
                                if (uploadingThumb)
                                  const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: _igPink))
                                else
                                  Icon(
                                    thumbCtrl.text.trim().isNotEmpty ? Icons.image_rounded : Icons.add_photo_alternate_rounded,
                                    color: thumbCtrl.text.trim().isNotEmpty ? const Color(0xFF0EA5E9) : subInk,
                                    size: 27,
                                  ),
                                const SizedBox(height: 5),
                                Text(
                                  uploadingThumb
                                      ? 'در حال آپلود...'
                                      : (thumbCtrl.text.trim().isNotEmpty ? 'کاور انتخاب شد ✓' : 'کاور ویدیو (اختیاری)'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (uploadingVideo || uploadProgress > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: uploadProgress >= 1.0 ? const Color(0xFF10B981) : _igPink.withValues(alpha: 0.4)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(
                                uploadProgress >= 1.0 ? Icons.cloud_done_rounded : Icons.cloud_upload_rounded,
                                color: uploadProgress >= 1.0 ? const Color(0xFF10B981) : _igPink,
                                size: 17,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  uploadProgress >= 1.0
                                      ? 'آپلود ویدیو با موفقیت کامل شد ✓'
                                      : 'در حال آپلود ویدیو ${pickedVideoSize.isNotEmpty ? "($pickedVideoSize)" : ""}',
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: ink),
                                ),
                              ),
                              Text(
                                '${faFormatInt((uploadProgress * 100).round())}٪',
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  fontSize: 11.4,
                                  fontWeight: FontWeight.w900,
                                  color: uploadProgress >= 1.0 ? const Color(0xFF10B981) : _igPink,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: uploadProgress.clamp(0.02, 1.0),
                              minHeight: 7,
                              backgroundColor: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                              valueColor: AlwaysStoppedAnimation<Color>(uploadProgress >= 1.0 ? const Color(0xFF10B981) : _igPink),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (uploadError.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.55)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 19),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              uploadError,
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w700, color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),

                  _darkInput(titleCtrl, 'عنوان ویدیو *', Icons.title_rounded, light: !isDark),
                  const SizedBox(height: 10),
                  _darkInput(captionCtrl, 'کپشن و هشتگ‌ها (مثل اینستاگرام)', Icons.notes_rounded, maxLines: 3, light: !isDark),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Builder(builder: (_) {
                          final selCat = _cats.firstWhere(
                            (e) => '${e['id']}' == catId,
                            orElse: () => _cats.first,
                          );
                          return GestureDetector(
                            onTap: () async {
                              final picked = await showModalBottomSheet<String>(
                                context: ctx,
                                backgroundColor: Colors.transparent,
                                isScrollControlled: true,
                                builder: (pCtx) => Container(
                                  constraints: BoxConstraints(maxHeight: MediaQuery.of(pCtx).size.height * 0.65),
                                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                                  decoration: BoxDecoration(
                                    color: sheetBg,
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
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
                                            color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                                            borderRadius: BorderRadius.circular(99),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Row(
                                        children: [
                                          const Icon(Icons.video_collection_rounded, color: _igPink, size: 20),
                                          const SizedBox(width: 8),
                                          Text(
                                            'انتخاب دسته‌بندی ویدیو',
                                            style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 14.2, fontWeight: FontWeight.w900),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Flexible(
                                        child: ListView.builder(
                                          shrinkWrap: true,
                                          itemCount: _cats.length,
                                          itemBuilder: (_, i) {
                                            final cat = _cats[i];
                                            final id = '${cat['id']}';
                                            final isSel = id == catId;
                                            return GestureDetector(
                                              onTap: () => Navigator.pop(pCtx, id),
                                              child: AnimatedContainer(
                                                duration: const Duration(milliseconds: 200),
                                                margin: const EdgeInsets.only(bottom: 8),
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                                decoration: BoxDecoration(
                                                  color: isSel ? _igPink.withValues(alpha: isDark ? 0.2 : 0.1) : cardBg,
                                                  borderRadius: BorderRadius.circular(14),
                                                  border: Border.all(
                                                    color: isSel ? _igPink : lineCol,
                                                    width: isSel ? 1.4 : 1,
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: 34,
                                                      height: 34,
                                                      decoration: BoxDecoration(
                                                        gradient: const LinearGradient(colors: _igGrad),
                                                        borderRadius: BorderRadius.circular(10),
                                                      ),
                                                      child: const Icon(Icons.folder_rounded, color: Colors.white, size: 17),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Expanded(
                                                      child: Text(
                                                        '${cat['title'] ?? ''}',
                                                        style: TextStyle(
                                                          fontFamily: 'Shabnam',
                                                          color: ink,
                                                          fontSize: 12.6,
                                                          fontWeight: isSel ? FontWeight.w900 : FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                    AnimatedContainer(
                                                      duration: const Duration(milliseconds: 180),
                                                      width: 22,
                                                      height: 22,
                                                      decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        color: isSel ? _igPink : Colors.transparent,
                                                        border: Border.all(color: isSel ? _igPink : subInk),
                                                      ),
                                                      child: isSel
                                                          ? const Icon(Icons.check_rounded, size: 13.5, color: Colors.white)
                                                          : null,
                                                    ),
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
                              if (picked != null) setS(() => catId = picked);
                            },
                            child: Container(
                              height: 48,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: _igPink.withValues(alpha: 0.45), width: 1.2),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(colors: _igGrad),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(Icons.video_collection_rounded, color: Colors.white, size: 15),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('دسته‌بندی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 8.8, color: subInk)),
                                        Text(
                                          '${selCat['title'] ?? ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: ink),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.keyboard_arrow_down_rounded, color: subInk, size: 19),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: durationCtrl,
                          keyboardType: TextInputType.datetime,
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            color: ink,
                            fontSize: 12.6,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: InputDecoration(
                            labelText: 'مدت زمان',
                            hintText: '01:30',
                            labelStyle: TextStyle(fontFamily: 'Shabnam', color: subInk, fontSize: 11),
                            hintStyle: TextStyle(fontFamily: 'Poppins', color: subInk.withValues(alpha: 0.6), fontSize: 11),
                            prefixIcon: Icon(Icons.timer_outlined, color: subInk, size: 18),
                            filled: true,
                            fillColor: cardBg,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: lineCol)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: lineCol)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _darkInput(urlCtrl, 'یا لینک مستقیم ویدیو (URL)', Icons.link_rounded, light: !isDark),
                  const SizedBox(height: 10),
                  // Free / VIP Switch Card
                  GestureDetector(
                    onTap: () => setS(() => isFree = !isFree),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: isFree ? const Color(0xFF10B981) : const Color(0xFFF59E0B)),
                      ),
                      child: Row(
                        children: [
                          Icon(isFree ? Icons.lock_open_rounded : Icons.workspace_premium_rounded, color: isFree ? const Color(0xFF10B981) : const Color(0xFFF59E0B), size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isFree ? 'محتوای رایگان برای همه کاربران' : 'محتوای ویژه (نیازمند اشتراک ماهانه)',
                              style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                          ),
                          Switch(value: isFree, activeColor: const Color(0xFF10B981), onChanged: (v) => setS(() => isFree = v)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: saving
                        ? null
                        : () async {
                            final t = titleCtrl.text.trim();
                            final u = urlCtrl.text.trim();
                            if (t.isEmpty || u.isEmpty) {
                              karaToast(context, 'عنوان و آپلود/لینک ویدیو الزامی است.', error: true);
                              return;
                            }
                            setS(() => saving = true);
                            try {
                              await context.read<AppProvider>().api.post('/api/admin/media/item', {
                                if (existing?['id'] != null) 'id': '${existing!['id']}',
                                'category_id': catId,
                                'title': t,
                                'desc': captionCtrl.text.trim(),
                                'url': u,
                                'thumb_url': thumbCtrl.text.trim(),
                                'duration': durationCtrl.text.trim(),
                                'is_free': isFree,
                              });
                              if (!mounted) return;
                              HapticFeedback.mediumImpact();
                              Navigator.pop(ctx);
                              karaToast(context, existing == null ? 'ویدیو منتشر شد.' : 'ویدیو ویرایش شد.');
                              await _load();
                            } catch (_) {
                              setS(() => saving = false);
                              if (mounted) karaToast(context, 'ذخیره ویدیو ناموفق بود.', error: true);
                            }
                          },
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: _igGrad),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Center(
                        child: Text(
                          saving ? 'در حال انتشار...' : (existing == null ? 'انتشار در مولتی‌مدیا' : 'ذخیره تغییرات'),
                          style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.8, fontWeight: FontWeight.w900),
                        ),
                      ),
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

  Widget _darkInput(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    int maxLines = 1,
    bool isPrice = false,
    bool light = false,
    ValueChanged<String>? onChanged,
  }) {
    final fg = light ? const Color(0xFF0F172A) : Colors.white;
    final hintFg = light ? const Color(0xFF64748B) : Colors.white60;
    final bg = light ? Colors.white : const Color(0xFF131C31);
    final br = light ? const Color(0xFFE2E8F0) : Colors.white12;
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      onChanged: onChanged,
      keyboardType: isPrice ? TextInputType.number : TextInputType.text,
      textDirection: isPrice ? TextDirection.ltr : null,
      textAlign: isPrice ? TextAlign.center : TextAlign.start,
      inputFormatters: isPrice ? [_MediaPriceFormatter()] : null,
      style: TextStyle(
        fontFamily: isPrice ? 'Poppins' : 'Shabnam',
        color: fg,
        fontSize: isPrice ? 13 : 12.2,
        fontWeight: isPrice ? FontWeight.w800 : FontWeight.normal,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontFamily: 'Shabnam', color: hintFg, fontSize: 11),
        prefixIcon: Icon(icon, color: hintFg, size: 18),
        filled: true,
        fillColor: bg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: br)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: br)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final freeCount = _items.where((e) => e['is_free'] == true).length;
    final vipCount = _items.length - freeCount;

    return RefreshIndicator(
      onRefresh: _load,
      color: _igPink,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
        children: [
          // Instagram Creator Studio Hero Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: _igGrad, begin: Alignment.topRight, end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: _igPink.withValues(alpha: 0.34), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(15)),
                      child: const Icon(Icons.movie_filter_rounded, color: Colors.white, size: 25),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('استودیو مولتی‌مدیا', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                          Text('اشتراک ماهانه: ${faFormatInt(_monthlyPrice)} تومان', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.88), fontSize: 10.8)),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _tab == 1 ? () => _openCategorySheet() : () => _openVideoSheet(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF833AB4),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: Icon(_tab == 1 ? Icons.create_new_folder_rounded : Icons.add_rounded, size: 17),
                      label: Text(_tab == 1 ? 'دسته' : 'ویدیو', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _kpi('ویدیوها', faFormatInt(_items.length)),
                    const SizedBox(width: 7),
                    _kpi('دسته‌ها', faFormatInt(_cats.length)),
                    const SizedBox(width: 7),
                    _kpi('رایگان', faFormatInt(freeCount)),
                    const SizedBox(width: 7),
                    _kpi('ویژه', faFormatInt(vipCount)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Sleek Tab Switcher
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
            child: Row(
              children: [
                _tabBtn(c, 0, 'ویدیوها', Icons.grid_on_rounded),
                _tabBtn(c, 1, 'دسته‌بندی‌ها', Icons.folder_rounded),
                _tabBtn(c, 2, 'اشتراک', Icons.workspace_premium_rounded),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: _igPink)))
          else if (_tab == 0)
            _buildVideosTab(c)
          else if (_tab == 1)
            _buildCategoriesTab(c)
          else
            _buildSettingsTab(c),
        ],
      ),
    );
  }

  Widget _kpi(String label, String val) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
          child: Column(
            children: [
              Text(val, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
              Text(label, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 9.8)),
            ],
          ),
        ),
      );

  Widget _tabBtn(KaraColors c, int idx, String label, IconData icon) {
    final sel = _tab == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = idx),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            gradient: sel ? const LinearGradient(colors: _igGrad) : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: sel ? Colors.white : c.textSecondary),
              const SizedBox(width: 5),
              Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideosTab(KaraColors c) {
    final filtered = _selectedCatFilter == 'all'
        ? _items
        : _items.where((it) => '${it['category_id']}' == _selectedCatFilter).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Story-like Category Filter Strip
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _catChip(c, 'همه (${faFormatInt(_items.length)})', _selectedCatFilter == 'all', () => setState(() => _selectedCatFilter = 'all')),
              ..._cats.map((cat) {
                final id = '${cat['id']}';
                final cnt = _items.where((it) => '${it['category_id']}' == id).length;
                return _catChip(c, '${cat['title']} (${faFormatInt(cnt)})', _selectedCatFilter == id, () => setState(() => _selectedCatFilter = id));
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          KaraEmpty(
            icon: Icons.video_library_outlined,
            title: 'ویدیویی ثبت نشده است',
            message: 'با دکمه «+ ویدیو» مستقیماً از گالری خود ویدیو با کپشن و دسته‌بندی آپلود کنید.',
          )
        else
          ...filtered.map((it) {
            final thumb = _resolveUrl('${it['thumb_url'] ?? ''}');
            final free = it['is_free'] == true;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Container(
                      width: 82,
                      height: 82,
                      color: const Color(0xFF0F172A),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (thumb.isNotEmpty)
                            Image.network(thumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.play_circle_fill_rounded, color: Colors.white54, size: 34))
                          else
                            const Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 36),
                          if ('${it['duration'] ?? ''}'.isNotEmpty)
                            Positioned(
                              bottom: 4,
                              left: 4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(5)),
                                child: Text('${it['duration']}', style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 9)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: _igPink.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
                              child: Text(_catTitle('${it['category_id']}'), style: const TextStyle(fontFamily: 'Shabnam', color: _igPink, fontSize: 9.2, fontWeight: FontWeight.w800)),
                            ),
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: (free ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
                              child: Text(free ? 'رایگان' : 'VIP', style: TextStyle(fontFamily: 'Shabnam', color: free ? const Color(0xFF10B981) : const Color(0xFFD97706), fontSize: 9, fontWeight: FontWeight.w800)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text('${it['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                        if ('${it['desc'] ?? ''}'.isNotEmpty)
                          Text('${it['desc']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            InkWell(
                              onTap: () => _openVideoSheet(it),
                              child: const Row(children: [Icon(Icons.edit_rounded, size: 15, color: Color(0xFF0EA5E9)), SizedBox(width: 3), Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF0EA5E9)))]),
                            ),
                            const SizedBox(width: 14),
                            InkWell(
                              onTap: () => _deleteItem('${it['id']}', '${it['title'] ?? ''}'),
                              child: const Row(children: [Icon(Icons.delete_outline_rounded, size: 15, color: Color(0xFFEF4444)), SizedBox(width: 3), Text('حذف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFFEF4444)))]),
                            ),
                          ],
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

  Widget _catChip(KaraColors c, String label, bool sel, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(left: 7),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            gradient: sel ? const LinearGradient(colors: _igGrad) : null,
            color: sel ? null : c.card,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: sel ? Colors.transparent : c.cardBorder),
          ),
          child: Center(
            child: Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textPrimary)),
          ),
        ),
      );

  Widget _buildCategoriesTab(KaraColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: () => _openCategorySheet(),
          style: OutlinedButton.styleFrom(
            foregroundColor: _igPink,
            side: BorderSide(color: _igPink.withValues(alpha: 0.45)),
            minimumSize: const Size.fromHeight(44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.create_new_folder_rounded),
          label: const Text('افزودن دسته‌بندی جدید', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
        ),
        const SizedBox(height: 12),
        if (_cats.isEmpty)
          const KaraEmpty(icon: Icons.folder_open_rounded, title: 'دسته‌بندی وجود ندارد', message: 'برای مرتب‌سازی ویدیوها یک دسته‌بندی بسازید.')
        else
          ..._cats.map((cat) {
            final id = '${cat['id']}';
            final count = _items.where((it) => '${it['category_id']}' == id).length;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(gradient: const LinearGradient(colors: _igGrad), borderRadius: BorderRadius.circular(13)),
                    child: const Icon(Icons.video_collection_rounded, color: Colors.white, size: 21),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${cat['title']}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                        Text('${faFormatInt(count)} ویدیو', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.edit_rounded, color: Color(0xFF0EA5E9), size: 20), onPressed: () => _openCategorySheet(cat)),
                  IconButton(icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20), onPressed: () => _deleteCategory(id, '${cat['title']}')),
                ],
              ),
            );
          }),
      ],
    );
  }

  Color _hex(String raw, Color fallback) {
    final s = raw.replaceAll('#', '').trim();
    if (s.length == 6) {
      final v = int.tryParse('FF$s', radix: 16);
      if (v != null) return Color(v);
    }
    return fallback;
  }

  Future<void> _openPlanSheet([Map<String, dynamic>? existing]) async {
    final titleCtrl = TextEditingController(text: '${existing?['title'] ?? ''}');
    final daysCtrl = TextEditingController(text: '${existing?['duration_days'] ?? 30}');
    final priceCtrl = TextEditingController(text: _mFormatPriceRaw('${existing?['price'] ?? ''}'));
    final badgeCtrl = TextEditingController(text: '${existing?['badge'] ?? ''}');
    final featsCtrl = TextEditingController(
      text: (existing?['features'] is List) ? (existing!['features'] as List).join('\n') : '',
    );
    String c1 = '${existing?['color'] ?? '#833AB4'}';
    String c2 = '${existing?['color2'] ?? '#E1306C'}';
    String fxStyle = '${existing?['style'] ?? 'aurora'}';
    bool saving = false;
    const grads = [
      ('اینستاگرامی', '#833AB4', '#E1306C'),
      ('طلایی VIP', '#0F172A', '#D97706'),
      ('اقیانوسی', '#1E3A8A', '#0EA5E9'),
      ('زمردی لوکس', '#065F46', '#10B981'),
      ('یاقوتی', '#7F1D1D', '#EF4444'),
      ('بنفش نئون', '#4C1D95', '#A855F7'),
      ('شفق شبانه', '#0F172A', '#6366F1'),
      ('غروب نارنجی', '#9A3412', '#FB923C'),
      ('رزگلد سلطنتی', '#881337', '#FB7185'),
      ('سایبری آبی', '#0C4A6E', '#06B6D4'),
      ('کربن طلایی', '#18181B', '#EAB308'),
      ('آمتیست', '#3B0764', '#EC4899'),
      ('فیروزه‌ای', '#134E4A', '#2DD4BF'),
      ('کبالت برقی', '#1E1B4B', '#3B82F6'),
      ('آتشین انبه', '#C2410C', '#FACC15'),
      ('بری پالس', '#701A75', '#F43F5E'),
      ('گرافیتی نقره‌ای', '#1E293B', '#64748B'),
      ('نعنایی درخشان', '#064E3B', '#34D399'),
      ('مرجانی', '#9F1239', '#FB923C'),
      ('ابسیـدیان ویولت', '#09090B', '#8B5CF6'),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final col1 = _hex(c1, const Color(0xFF833AB4));
          final col2 = _hex(c2, _igPink);
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
            padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
            decoration: const BoxDecoration(
              color: Color(0xFF0B1120),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 12),
                  Text(
                    existing == null ? 'ساخت پلن اشتراک جدید' : 'ویرایش پلن اشتراک',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 12),
                  // Live animated card preview
                  _MediaFxPreviewBox(
                    c1: col1,
                    c2: col2,
                    style: fxStyle,
                    borderRadius: 18,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (badgeCtrl.text.trim().isNotEmpty)
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)),
                                    child: Text(badgeCtrl.text.trim(), style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                                  ),
                                Text(titleCtrl.text.trim().isEmpty ? 'عنوان پلن اشتراک' : titleCtrl.text.trim(), style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                                Text('${faFormatInt(_mParseInt(daysCtrl.text) > 0 ? _mParseInt(daysCtrl.text) : 30)} روز دسترسی کامل', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.85), fontSize: 10.5)),
                              ],
                            ),
                          ),
                          Text(
                            '${faFormatInt(_mParseInt(priceCtrl.text))} ت',
                            style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _darkInput(titleCtrl, 'عنوان پلن * (مثلاً: اشتراک ۳ ماهه VIP)', Icons.workspace_premium_rounded, onChanged: (_) => setS(() {})),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(child: _darkInput(daysCtrl, 'مدت (روز)', Icons.calendar_today_rounded, onChanged: (_) => setS(() {}))),
                      const SizedBox(width: 9),
                      Expanded(child: _darkInput(priceCtrl, 'قیمت (تومان)', Icons.payments_rounded, isPrice: true, onChanged: (_) => setS(() {}))),
                    ],
                  ),
                  const SizedBox(height: 9),
                  _darkInput(badgeCtrl, 'برچسب ویژه (مثلاً: پرفروش‌ترین)', Icons.local_offer_rounded, onChanged: (_) => setS(() {})),
                  const SizedBox(height: 9),
                  _darkInput(featsCtrl, 'ویژگی‌ها (هر ویژگی در یک خط)', Icons.check_circle_outline_rounded, maxLines: 3),
                  const SizedBox(height: 10),
                  // Sleek Dropdown Pickers: Theme Gradient & Live FX Style
                  Builder(builder: (_) {
                    final curGrad = grads.firstWhere(
                      (g) => g.$2 == c1 && g.$3 == c2,
                      orElse: () => grads.first,
                    );
                    final curFx = kKaraBannerStyles.firstWhere(
                      (s) => s.key == fxStyle,
                      orElse: () => kKaraBannerStyles.first,
                    );
                    return Column(
                      children: [
                        // 1. Gradient Color Picker
                        GestureDetector(
                          onTap: () async {
                            final picked = await showModalBottomSheet<(String, String, String)>(
                              context: ctx,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (pCtx) => Container(
                                constraints: BoxConstraints(maxHeight: MediaQuery.of(pCtx).size.height * 0.72),
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF0F172A),
                                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                                  border: Border(top: BorderSide(color: Colors.white12)),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99))),
                                    const SizedBox(height: 12),
                                    const Row(
                                      children: [
                                        Icon(Icons.palette_rounded, color: Color(0xFFF472B6), size: 20),
                                        SizedBox(width: 8),
                                        Text('انتخاب رنگ و تم گرادیانت (۲۰ تم)', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Flexible(
                                      child: GridView.builder(
                                        shrinkWrap: true,
                                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 2,
                                          crossAxisSpacing: 9,
                                          mainAxisSpacing: 9,
                                          childAspectRatio: 2.75,
                                        ),
                                        itemCount: grads.length,
                                        itemBuilder: (_, i) {
                                          final g = grads[i];
                                          final isSel = g.$2 == c1 && g.$3 == c2;
                                          return GestureDetector(
                                            onTap: () => Navigator.pop(pCtx, g),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10),
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [_hex(g.$2, Colors.purple), _hex(g.$3, Colors.pink)],
                                                  begin: Alignment.topRight,
                                                  end: Alignment.bottomLeft,
                                                ),
                                                borderRadius: BorderRadius.circular(13),
                                                border: Border.all(color: isSel ? Colors.white : Colors.white24, width: isSel ? 2.2 : 1),
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      g.$1,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.2, fontWeight: FontWeight.w900),
                                                    ),
                                                  ),
                                                  if (isSel) const Icon(Icons.check_circle_rounded, color: Colors.white, size: 17),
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
                            if (picked != null) {
                              setS(() {
                                c1 = picked.$2;
                                c2 = picked.$3;
                              });
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF131C31),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: col2.withValues(alpha: 0.55), width: 1.2),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: [col1, col2]),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.white30),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('رنگ و تم گرادیانت', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white54, fontSize: 9.6)),
                                      Text(curGrad.$1, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2, fontWeight: FontWeight.w800)),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white70, size: 22),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        // 2. Live FX Animation Picker
                        GestureDetector(
                          onTap: () async {
                            final picked = await showModalBottomSheet<String>(
                              context: ctx,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (pCtx) => Container(
                                constraints: BoxConstraints(maxHeight: MediaQuery.of(pCtx).size.height * 0.74),
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF0F172A),
                                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                                  border: Border(top: BorderSide(color: Colors.white12)),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99))),
                                    const SizedBox(height: 12),
                                    const Row(
                                      children: [
                                        Icon(Icons.auto_awesome_rounded, color: Color(0xFFA78BFA), size: 20),
                                        SizedBox(width: 8),
                                        Text('انتخاب افکت انیمیشنی لایو (۱۲ افکت)', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Flexible(
                                      child: ListView.builder(
                                        shrinkWrap: true,
                                        itemCount: kKaraBannerStyles.length,
                                        itemBuilder: (_, i) {
                                          final st = kKaraBannerStyles[i];
                                          final isSel = st.key == fxStyle;
                                          return GestureDetector(
                                            onTap: () => Navigator.pop(pCtx, st.key),
                                            child: Container(
                                              margin: const EdgeInsets.only(bottom: 8),
                                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                                              decoration: BoxDecoration(
                                                color: isSel ? col1.withValues(alpha: 0.25) : const Color(0xFF131C31),
                                                borderRadius: BorderRadius.circular(14),
                                                border: Border.all(color: isSel ? col2 : Colors.white.withValues(alpha: 0.08), width: isSel ? 1.4 : 1),
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 36,
                                                    height: 36,
                                                    decoration: BoxDecoration(
                                                      gradient: LinearGradient(colors: [col1, col2]),
                                                      borderRadius: BorderRadius.circular(10),
                                                    ),
                                                    child: Icon(st.icon, color: Colors.white, size: 18),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(st.label, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.2, fontWeight: isSel ? FontWeight.w900 : FontWeight.w700)),
                                                        Text(st.desc, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.55), fontSize: 9.8)),
                                                      ],
                                                    ),
                                                  ),
                                                  if (isSel) Icon(Icons.check_circle_rounded, color: col2, size: 20),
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
                            if (picked != null) setS(() => fxStyle = picked);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF131C31),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFA78BFA).withValues(alpha: 0.5), width: 1.2),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF7C3AED).withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(curFx.icon, color: const Color(0xFFA78BFA), size: 18),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('افکت انیمیشنی لایو', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white54, fontSize: 9.6)),
                                      Text('${curFx.label} • ${curFx.desc}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.8, fontWeight: FontWeight.w800)),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white70, size: 22),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final t = titleCtrl.text.trim();
                            if (t.isEmpty) {
                              karaToast(context, 'عنوان پلن الزامی است.', error: true);
                              return;
                            }
                            setS(() => saving = true);
                            try {
                              await context.read<AppProvider>().api.post('/api/admin/media/plan', {
                                if (existing?['id'] != null) 'id': '${existing!['id']}',
                                'title': t,
                                'duration_days': _mParseInt(daysCtrl.text) > 0 ? _mParseInt(daysCtrl.text) : 30,
                                'price': _mParseInt(priceCtrl.text),
                                'badge': badgeCtrl.text.trim(),
                                'color': c1,
                                'color2': c2,
                                'style': fxStyle,
                                'features': featsCtrl.text.trim(),
                                'active': true,
                              });
                              if (!mounted) return;
                              Navigator.pop(ctx);
                              karaToast(context, 'پلن اشتراک ذخیره شد.');
                              await _load();
                            } catch (_) {
                              setS(() => saving = false);
                              if (mounted) karaToast(context, 'خطا در ذخیره پلن.', error: true);
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _igPink,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(saving ? 'در حال ذخیره...' : 'ثبت پلن اشتراک', style: const TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSettingsTab(KaraColors c) {
    final priceCtrl = TextEditingController(text: _mFormatPriceRaw('$_monthlyPrice'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Master Free Switch Card
        AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: _globalFree
                ? const LinearGradient(colors: [Color(0xFF065F46), Color(0xFF10B981)])
                : null,
            color: _globalFree ? null : c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _globalFree ? const Color(0xFF34D399) : c.cardBorder),
          ),
          child: Row(
            children: [
              Icon(_globalFree ? Icons.lock_open_rounded : Icons.workspace_premium_rounded, color: _globalFree ? Colors.white : _igPink, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'رایگان بودن کل بخش مولتی‌مدیا',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900, color: _globalFree ? Colors.white : c.textPrimary),
                    ),
                    Text(
                      _globalFree ? 'فعال — همه کاربران بدون پرداخت دسترسی دارند' : 'غیرفعال — دسترسی از طریق پلن‌های اشتراک',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: _globalFree ? Colors.white70 : c.textSecondary),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _globalFree,
                activeColor: Colors.white,
                activeTrackColor: const Color(0xFF047857),
                onChanged: (v) async {
                  setState(() => _globalFree = v);
                  try {
                    await context.read<AppProvider>().api.post('/api/admin/media/settings', {'global_free': v});
                    if (mounted) karaToast(context, v ? 'کل بخش مولتی‌مدیا رایگان شد.' : 'حالت اشتراکی فعال شد.');
                  } catch (_) {}
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Multi-plan add button
        GestureDetector(
          onTap: () => _openPlanSheet(),
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: _igGrad),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [BoxShadow(color: _igPink.withValues(alpha: 0.30), blurRadius: 12, offset: const Offset(0, 4))],
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_circle_rounded, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('افزودن پلن اشتراک جدید', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13.2, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        if (_plans.isEmpty)
          const KaraEmpty(
            icon: Icons.workspace_premium_outlined,
            title: 'هنوز پلن اشتراکی ثبت نشده',
            message: 'با دکمه «افزودن پلن اشتراک جدید» اولین پلن اختصاصی خود را بسازید.',
          )
        else
          ..._plans.map((p) {
            final col1 = _hex('${p['color'] ?? '#833AB4'}', const Color(0xFF833AB4));
            final col2 = _hex('${p['color2'] ?? '#E1306C'}', _igPink);
            final fx = '${p['style'] ?? 'aurora'}';
            final feats = (p['features'] is List) ? (p['features'] as List).map((e) => '$e').toList() : <String>[];
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _MediaFxPreviewBox(
                c1: col1,
                c2: col2,
                style: fx,
                borderRadius: 20,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if ('${p['badge'] ?? ''}'.trim().isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)),
                                child: Text('${p['badge']}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                              ),
                            Text('${p['title']}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w900)),
                            Text('${faFormatInt(int.tryParse('${p['duration_days'] ?? 30}') ?? 30)} روز دسترسی کامل', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.85), fontSize: 10.5)),
                          ],
                        ),
                      ),
                      Text('${faFormatInt(int.tryParse('${p['price'] ?? 0}') ?? 0)} ت', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                    ],
                  ),
                  if (feats.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ...feats.map((f) => Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 13.5),
                              const SizedBox(width: 5),
                              Expanded(child: Text(f, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.92), fontSize: 10.8))),
                            ],
                          ),
                        )),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () => _openPlanSheet(p),
                        style: TextButton.styleFrom(foregroundColor: Colors.white, backgroundColor: Colors.black26, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
                        icon: const Icon(Icons.edit_rounded, size: 14),
                        label: const Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(width: 6),
                      TextButton.icon(
                        onPressed: () async {
                          await context.read<AppProvider>().api.delete('/api/admin/media/plan/${p['id']}');
                          await _load();
                        },
                        style: TextButton.styleFrom(foregroundColor: Colors.white, backgroundColor: Colors.red.withValues(alpha: 0.45), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
                        icon: const Icon(Icons.delete_outline_rounded, size: 14),
                        label: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w800)),
                      ),
                    ],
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
}

String _mToEnDigits(String s) {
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

String _mFormatPriceRaw(String raw) {
  final digits = _mToEnDigits(raw).replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty || digits == '0') return '';
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return buf.toString();
}

int _mParseInt(String raw) {
  final digits = _mToEnDigits(raw).replaceAll(RegExp(r'[^0-9]'), '');
  return int.tryParse(digits) ?? 0;
}

class _MediaPriceFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = _mToEnDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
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

class _MediaFxPreviewBox extends StatefulWidget {
  final Color c1;
  final Color c2;
  final String style;
  final double borderRadius;
  final Widget child;

  const _MediaFxPreviewBox({
    required this.c1,
    required this.c2,
    required this.style,
    required this.borderRadius,
    required this.child,
  });

  @override
  State<_MediaFxPreviewBox> createState() => _MediaFxPreviewBoxState();
}

class _MediaFxPreviewBoxState extends State<_MediaFxPreviewBox> with SingleTickerProviderStateMixin {
  late final AnimationController _ac;

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..repeat();
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [widget.c1, widget.c2], begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(widget.borderRadius),
        boxShadow: [BoxShadow(color: widget.c2.withValues(alpha: 0.34), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _ac,
                builder: (_, __) => KaraBannerFxLayer(
                  style: widget.style,
                  progress: _ac.value,
                  c1: widget.c1,
                  c2: widget.c2,
                ),
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}
