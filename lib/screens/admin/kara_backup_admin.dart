import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/any_file_picker.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

/// مرکز هوشمند پشتیبان‌گیری، دانلود، آپلود و بازگردانی کامل اپلیکیشن کارا.
class KaraBackupAdminPanel extends StatefulWidget {
  const KaraBackupAdminPanel({super.key});

  @override
  State<KaraBackupAdminPanel> createState() => _KaraBackupAdminPanelState();
}

class _KaraBackupAdminPanelState extends State<KaraBackupAdminPanel> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _busy = false;
  bool _uploading = false;
  int _totalSize = 0;
  String _latestJalali = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _fmtSize(num bytes) {
    if (bytes >= 1024 * 1024) {
      return '${faDigits((bytes / (1024 * 1024)).toStringAsFixed(2))} MB';
    }
    return '${faFormatInt((bytes / 1024).ceil())} KB';
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminBackupsList();
      final raw = data['items'];
      final list = raw is List
          ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _items = list;
        _totalSize = int.tryParse('${data['total_size'] ?? 0}') ?? 0;
        _latestJalali = '${data['latest_jalali'] ?? ''}';
        _loading = false;
        _error = null;
      });
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'دریافت لیست بکاپ‌ها ناموفق بود.';
      });
    }
  }

  Future<void> _createNow() async {
    setState(() => _busy = true);
    try {
      await context.read<AppProvider>().api.adminBackupCreate();
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      karaToast(context, 'بکاپ کامل جدید با موفقیت ایجاد شد ✅');
      await _load();
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در ایجاد بکاپ.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download(String name) async {
    final urlStr = context.read<AppProvider>().api.adminBackupDownloadUrl(name);
    final uri = Uri.tryParse(urlStr);
    if (uri == null) return;
    HapticFeedback.selectionClick();
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      karaToast(context, 'شروع دانلود ناموفق بود.', error: true);
    }
  }

  Future<void> _uploadAndMaybeApply() async {
    final picked = await pickAnyFile();
    if (picked == null || !mounted) return;
    if (!picked.name.toLowerCase().endsWith('.json')) {
      karaToast(context, 'لطفاً فایل بکاپ با پسوند .json انتخاب کنید.', error: true);
      return;
    }
    final c = KaraColors.of(context);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'آپلود و اعمال بکاپ',
          style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontWeight: FontWeight.w900, fontSize: 15),
        ),
        content: Text(
          'فایل «${picked.name}» (${_fmtSize(picked.bytes.length)}) انتخاب شد.\nمی‌خواهید فقط ذخیره شود یا بلافاصله روی کل اپلیکیشن اعمال گردد؟',
          style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontSize: 12.2, height: 1.7),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('انصراف', style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary)),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF0EA5E9),
              side: const BorderSide(color: Color(0xFF0EA5E9)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('فقط ذخیره', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w700)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, 'apply'),
            child: const Text('آپلود و اعمال کامل', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final res = await context.read<AppProvider>().api.adminBackupUpload(
        picked.bytes,
        picked.name,
        apply: choice == 'apply',
      );
      if (!mounted) return;
      final rep = (res['report'] as Map?)?.cast<String, dynamic>() ?? {};
      final secs = (rep['restored_sections'] as List?)?.map((e) => '$e').toList() ?? [];
      karaToast(
        context,
        choice == 'apply'
            ? 'بکاپ آپلود و روی کل اپ اعمال شد ✅ ${secs.isNotEmpty ? '(${secs.join('، ')})' : ''}'
            : 'فایل بکاپ با موفقیت آپلود و ذخیره شد ✓',
      );
      await _load();
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
    } catch (_) {
      if (mounted) karaToast(context, 'آپلود یا اعمال بکاپ ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _restore(String name, Map<String, dynamic> summary) async {
    final c = KaraColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'بازگردانی و اعمال کامل بکاپ',
          style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontWeight: FontWeight.w900, fontSize: 15),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'آیا از بازگردانی فایل زیر روی کل بخش‌های اپلیکیشن مطمئن هستید؟',
              style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontSize: 12, height: 1.6),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.cardBorder),
              ),
              child: Text(
                name,
                textDirection: TextDirection.ltr,
                style: TextStyle(fontFamily: 'Poppins', fontSize: 11.2, fontWeight: FontWeight.w700, color: c.textPrimary),
              ),
            ),
            if (summary.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'شامل: کاربران (${faFormatInt(summary['users'] ?? 0)})، تنظیمات (${faFormatInt(summary['settings'] ?? 0)})، مولتی‌مدیا (${faFormatInt(summary['media_items'] ?? 0)})، مجازی (${faFormatInt(summary['virtual_products'] ?? 0)})، کارت‌ها (${faFormatInt(summary['cards'] ?? 0)})',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary, height: 1.6),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('انصراف', style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary)),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.restore_rounded, size: 17, color: Colors.white),
            label: const Text('بازگردانی کامل', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final res = await context.read<AppProvider>().api.adminBackupRestore(name);
      if (!mounted) return;
      final secs = (res['restored_sections'] as List?)?.map((e) => '$e').toList() ?? [];
      karaToast(context, 'بازگردانی انجام شد ✅ ${secs.isNotEmpty ? secs.join('، ') : ''}');
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
    } catch (_) {
      if (mounted) karaToast(context, 'بازگردانی ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(String name) async {
    final c = KaraColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('حذف نسخه بکاپ', style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontWeight: FontWeight.w800)),
        content: Text('فایل «$name» به‌طور دائمی حذف می‌شود.', style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontSize: 12)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await context.read<AppProvider>().api.adminBackupDelete(name);
      if (!mounted) return;
      karaToast(context, 'نسخه بکاپ حذف شد.');
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف بکاپ ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final ink = c.textPrimary;
    final subInk = c.textSecondary;

    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));

    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          // Hero Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: isDark
                    ? [const Color(0xFF0F766E).withValues(alpha: 0.30), c.card]
                    : [const Color(0xFFECFDF5), Colors.white],
              ),
              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.32), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.18 : 0.10),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF059669), Color(0xFF10B981)],
                        ),
                      ),
                      child: const Icon(Icons.cloud_done_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مرکز پشتیبان‌گیری هوشمند', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900, color: ink)),
                          const SizedBox(height: 2),
                          Text(
                            'بکاپ خودکار هر ۶ ساعت از کاربران، تنظیمات، دامنه، کارت‌ها، فرم‌ها، مولتی‌مدیا، محصولات مجازی و بنرها',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, height: 1.5, color: subInk),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _kpiBox('نسخه‌ها', faFormatInt(_items.length), const Color(0xFF0EA5E9), isDark, ink, subInk),
                    const SizedBox(width: 8),
                    _kpiBox('حجم کل', _fmtSize(_totalSize), const Color(0xFF8B5CF6), isDark, ink, subInk),
                    const SizedBox(width: 8),
                    _kpiBox('آخرین نسخه', _latestJalali.isEmpty ? '—' : faDigits(_latestJalali.split(' ').first), const Color(0xFF10B981), isDark, ink, subInk),
                  ],
                ),
                const SizedBox(height: 14),
                KaraGlowPayButton(
                  loading: _busy,
                  icon: Icons.backup_rounded,
                  colors: const [Color(0xFFFF6B00), Color(0xFFEA580C)],
                  label: _busy ? 'در حال ایجاد بکاپ...' : 'ایجاد بکاپ کامل فوری',
                  onTap: (_busy || _uploading) ? null : _createNow,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0EA5E9),
                    side: const BorderSide(color: Color(0xFF0EA5E9)),
                    minimumSize: const Size.fromHeight(42),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                  onPressed: (_busy || _uploading) ? null : _uploadAndMaybeApply,
                  icon: _uploading
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0EA5E9)))
                      : const Icon(Icons.upload_file_rounded, size: 19),
                  label: Text(
                    _uploading ? 'در حال آپلود و اعمال...' : 'آپلود و اعمال فایل بکاپ (.json)',
                    style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 300.ms).slideY(begin: -0.04, end: 0),

          if (_error != null) ...[
            const SizedBox(height: 12),
            KaraErrorBanner(message: _error!, onRetry: _load),
          ],

          const SizedBox(height: 18),
          KaraSectionTitle(title: 'نسخه‌های موجود (${faFormatInt(_items.length)})', icon: Icons.folder_zip_rounded),
          const SizedBox(height: 8),

          if (_items.isEmpty)
            KaraCard(
              child: Text(
                'هنوز نسخه پشتیبانی ایجاد نشده است.',
                style: TextStyle(fontFamily: 'Shabnam', color: subInk),
              ),
            )
          else
            for (int i = 0; i < _items.length; i++)
              _buildBackupCard(_items[i], i, isDark, c),
        ],
      ),
    );
  }

  Widget _kpiBox(String label, String val, Color accent, bool isDark, Color ink, Color subInk) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(val, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: ink)),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: subInk, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Widget _buildBackupCard(Map<String, dynamic> it, int idx, bool isDark, KaraColors c) {
    final name = '${it['name'] ?? ''}';
    final kind = '${it['kind'] ?? (it['auto'] == true ? 'auto' : 'manual')}';
    final size = num.tryParse('${it['size'] ?? 0}') ?? 0;
    final ver = int.tryParse('${it['schema_version'] ?? 1}') ?? 1;
    final summary = (it['summary'] as Map?)?.cast<String, dynamic>() ?? {};
    final (String kindLabel, Color kindColor) = switch (kind) {
      'uploaded' => ('آپلودی', const Color(0xFF8B5CF6)),
      'manual' => ('دستی', const Color(0xFFFF6B00)),
      _ => ('خودکار', const Color(0xFF0EA5E9)),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.cardBorder),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: kindColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(Icons.inventory_2_rounded, color: kindColor, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        name,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(fontFamily: 'Poppins', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${faDigits('${it['created_jalali'] ?? ''}')}  •  ${_fmtSize(size)}',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _miniTag(kindLabel, kindColor),
                    const SizedBox(height: 3),
                    _miniTag(ver >= 2 ? 'کامل V2' : 'V1', ver >= 2 ? const Color(0xFF10B981) : c.textSecondary),
                  ],
                ),
              ],
            ),
            if (summary.isNotEmpty) ...[
              const SizedBox(height: 9),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  if ((summary['users'] ?? 0) > 0) _statChip('کاربر', summary['users'], const Color(0xFF3B82F6)),
                  if ((summary['settings'] ?? 0) > 0) _statChip('تنظیمات', summary['settings'], const Color(0xFF0EA5E9)),
                  if ((summary['media_items'] ?? 0) > 0) _statChip('ویدیو', summary['media_items'], const Color(0xFFE1306C)),
                  if ((summary['virtual_products'] ?? 0) > 0) _statChip('محصول مجازی', summary['virtual_products'], const Color(0xFF7C3AED)),
                  if ((summary['cards'] ?? 0) > 0) _statChip('کارت', summary['cards'], const Color(0xFF10B981)),
                  if ((summary['forms'] ?? 0) > 0) _statChip('فرم', summary['forms'], const Color(0xFFF59E0B)),
                  if ((summary['banners'] ?? 0) > 0) _statChip('بنر', summary['banners'], const Color(0xFFF43F5E)),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      minimumSize: const Size.fromHeight(36),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: _busy ? null : () => _restore(name, summary),
                    icon: const Icon(Icons.restore_rounded, size: 16, color: Colors.white),
                    label: const Text('بازگردانی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0EA5E9),
                      side: const BorderSide(color: Color(0xFF0EA5E9)),
                      minimumSize: const Size.fromHeight(36),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => _download(name),
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text('دانلود', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(width: 7),
                IconButton(
                  tooltip: 'حذف نسخه',
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444).withValues(alpha: 0.10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _busy ? null : () => _delete(name),
                  icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 19),
                ),
              ],
            ),
          ],
        ),
      ),
    ).animate(delay: (40 * idx).ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0);
  }

  Widget _miniTag(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.4, fontWeight: FontWeight.w800, color: color)),
      );

  Widget _statChip(String label, dynamic count, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: color.withValues(alpha: 0.22), width: 0.7),
        ),
        child: Text(
          '$label: ${faFormatInt(int.tryParse('$count') ?? 0)}',
          style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w700, color: color),
        ),
      );
}
