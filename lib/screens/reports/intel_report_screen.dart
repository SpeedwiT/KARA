import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import '../stay/iran_locations.dart';
import '../stay/iran_osm_map.dart';

const _kIntelTargetTypes = <String>['جدید', 'شناسایی‌شده از قبل'];

const _kIntelTopics = <({String label, IconData icon, Color color})>[
  (label: 'سیاسی', icon: Icons.account_balance_rounded, color: Color(0xFF4F46E5)),
  (label: 'جاسوسی', icon: Icons.visibility_rounded, color: Color(0xFF7C3AED)),
  (label: 'اجتماعی', icon: Icons.groups_rounded, color: Color(0xFF0284C7)),
  (label: 'سایبری', icon: Icons.security_rounded, color: Color(0xFF0891B2)),
  (label: 'امنیتی', icon: Icons.shield_rounded, color: Color(0xFFDC2626)),
  (label: 'فرهنگی', icon: Icons.menu_book_rounded, color: Color(0xFF9333EA)),
  (label: 'اقتصادی', icon: Icons.trending_up_rounded, color: Color(0xFF059669)),
  (label: 'دین و روحانیت', icon: Icons.mosque_rounded, color: Color(0xFF0F766E)),
  (label: 'مواد مخدر', icon: Icons.warning_amber_rounded, color: Color(0xFFD97706)),
  (label: 'مشروبات الکلی', icon: Icons.no_drinks_rounded, color: Color(0xFFE11D48)),
  (label: 'سرقت', icon: Icons.report_problem_rounded, color: Color(0xFFEA580C)),
  (label: 'سایر موارد', icon: Icons.more_horiz_rounded, color: Color(0xFF475569)),
];

const _kIntelReportTypes = <String>['رصد و شناسایی', 'گزارش تکمیلی'];
const _kIntelPriorities = <String>['عادی', 'مهم', 'فوری'];
const _kIntelGenders = <String>['آقا', 'خانم', 'نامشخص'];
const _kIntelAges = <String>['زیر ۱۸ سال', '۱۸ تا ۲۵ سال', '۲۵ تا ۳۵ سال', '۳۵ تا ۴۵ سال', '۴۵ تا ۶۰ سال', 'بالای ۶۰ سال', 'نامشخص'];

({String label, Color color, IconData icon}) intelStatusMeta(String status) {
  switch (status) {
    case 'reviewing':
      return (label: 'در حال بررسی', color: const Color(0xFF0EA5E9), icon: Icons.manage_search_rounded);
    case 'following':
      return (label: 'در حال پیگیری', color: const Color(0xFF8B5CF6), icon: Icons.track_changes_rounded);
    case 'done':
      return (label: 'انجام شد', color: const Color(0xFF10B981), icon: Icons.check_circle_rounded);
    default:
      return (label: 'در صف بررسی', color: const Color(0xFFF59E0B), icon: Icons.hourglass_top_rounded);
  }
}

class IntelReportScreen extends StatefulWidget {
  const IntelReportScreen({super.key});

  @override
  State<IntelReportScreen> createState() => _IntelReportScreenState();
}

class _IntelReportScreenState extends State<IntelReportScreen> {
  int _tab = 0; // 0: New Report Wizard, 1: My Reports
  int _step = 0; // 0..3
  bool _loadingMy = true;
  bool _submitting = false;
  bool _enabled = true;
  List<Map<String, dynamic>> _myReports = [];

  // Step 1
  final _titleCtrl = TextEditingController();
  final _timeCtrl = TextEditingController();
  String _targetType = '';
  String _topicType = '';
  String _reportType = '';
  String _priority = 'عادی';

  // Step 2: Person & Vehicle & Location
  bool _hasPerson = false;
  String _personGender = '';
  String _personAge = '';
  final _personNameCtrl = TextEditingController();
  final _personNationalCtrl = TextEditingController();
  final _personPhoneCtrl = TextEditingController();
  String _personPhotoUrl = '';
  Uint8List? _personPhotoBytes;
  bool _uploadingPersonPhoto = false;

  bool _hasVehicle = false;
  final _vehModelCtrl = TextEditingController();
  final _vehColorCtrl = TextEditingController();
  final _vehPlateCtrl = TextEditingController();
  String _vehPhotoUrl = '';
  Uint8List? _vehPhotoBytes;
  bool _uploadingVehPhoto = false;

  String _province = 'تهران';
  String _city = 'تهران';
  double _lat = 35.6892;
  double _lng = 51.3890;
  final _addressCtrl = TextEditingController();

  // Step 3: Report Images (up to 3)
  bool _hasImages = true;
  final List<String> _reportImageUrls = ['', '', ''];
  final List<Uint8List?> _reportImageBytes = [null, null, null];
  final List<bool> _uploadingSlot = [false, false, false];

  // Step 4: Final description
  final _descCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fillNowTime();
    _loadMyReports();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _timeCtrl.dispose();
    _personNameCtrl.dispose();
    _personNationalCtrl.dispose();
    _personPhoneCtrl.dispose();
    _vehModelCtrl.dispose();
    _vehColorCtrl.dispose();
    _vehPlateCtrl.dispose();
    _addressCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _fillNowTime() {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final y = now.year;
    final mo = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    _timeCtrl.text = '$y/$mo/$d - $hh:$mm';
  }

  Future<void> _loadMyReports() async {
    setState(() => _loadingMy = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/intel-reports/my');
      if (!mounted) return;
      setState(() {
        _enabled = res['enabled'] != false;
        _myReports = ((res['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingMy = false);
    }
  }

  Future<String?> _pickAndUploadImage(void Function(Uint8List bytes) onBytes) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 84);
    if (x == null) return null;
    final bytes = await x.readAsBytes();
    onBytes(bytes);
    final res = await context.read<AppProvider>().api.uploadBytes(
          '/api/forms/upload',
          'file',
          bytes,
          filename: x.name.isNotEmpty ? x.name : 'report.jpg',
        );
    final url = '${res['url'] ?? ''}'.trim();
    return url.isEmpty ? null : url;
  }

  bool _validateStep(int step) {
    if (step == 0) {
      if (_titleCtrl.text.trim().isEmpty) {
        karaToast(context, 'عنوان گزارش را وارد کنید.', error: true);
        return false;
      }
      if (_timeCtrl.text.trim().isEmpty) {
        karaToast(context, 'تاریخ و زمان گزارش الزامی است.', error: true);
        return false;
      }
      if (_targetType.isEmpty) {
        karaToast(context, 'نوع هدف را انتخاب کنید.', error: true);
        return false;
      }
      if (_topicType.isEmpty) {
        karaToast(context, 'نوع موضوع را انتخاب کنید.', error: true);
        return false;
      }
      if (_reportType.isEmpty) {
        karaToast(context, 'نوع گزارش را انتخاب کنید.', error: true);
        return false;
      }
    } else if (step == 3) {
      if (_descCtrl.text.trim().isEmpty) {
        karaToast(context, 'توضیحات گزارش را وارد کنید.', error: true);
        return false;
      }
    }
    return true;
  }

  Future<void> _openPdf(int reportId) async {
    final app = context.read<AppProvider>();
    final tok = app.api.token ?? '';
    if (tok.isEmpty) {
      karaToast(context, 'ابتدا وارد حساب کاربری شوید.', error: true);
      return;
    }
    final base = app.api.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final url = Uri.parse('$base/api/intel-reports/$reportId/pdf?token=${Uri.encodeComponent(tok)}&auto=1');
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) karaToast(context, 'باز کردن خروجی PDF ناموفق بود.', error: true);
    }
  }

  Future<void> _submit() async {
    if (!_validateStep(0) || !_validateStep(3)) return;
    if (_uploadingPersonPhoto || _uploadingVehPhoto || _uploadingSlot.any((e) => e)) {
      karaToast(context, 'لطفاً تا پایان آپلود تصاویر صبر کنید.', error: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      final images = _hasImages ? _reportImageUrls.where((e) => e.trim().isNotEmpty).toList() : <String>[];
      final res = await context.read<AppProvider>().api.post('/api/intel-reports', {
        'title': _titleCtrl.text.trim(),
        'report_time': _timeCtrl.text.trim(),
        'target_type': _targetType,
        'topic_type': _topicType,
        'report_type': _reportType,
        'priority': _priority,
        'has_person': _hasPerson,
        'person': _hasPerson
            ? {
                'gender': _personGender,
                'age_range': _personAge,
                'full_name': _personNameCtrl.text.trim(),
                'national_code': _personNationalCtrl.text.trim(),
                'phone': _personPhoneCtrl.text.trim(),
                'photo_url': _personPhotoUrl,
              }
            : {},
        'has_vehicle': _hasVehicle,
        'vehicle': _hasVehicle
            ? {
                'model': _vehModelCtrl.text.trim(),
                'color': _vehColorCtrl.text.trim(),
                'plate': _vehPlateCtrl.text.trim(),
                'photo_url': _vehPhotoUrl,
              }
            : {},
        'province': _province,
        'city': _city,
        'address': _addressCtrl.text.trim(),
        'lat': _lat,
        'lng': _lng,
        'images': images,
        'description': _descCtrl.text.trim(),
      });
      if (!mounted) return;
      final code = '${res['code'] ?? ''}'.trim();
      HapticFeedback.heavyImpact();
      await showDialog<void>(
        context: context,
        builder: (dCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Row(
            children: [
              const Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 26),
              const SizedBox(width: 8),
              const Text('گزارش با موفقیت ثبت شد', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('گزارش شما در صف بررسی مدیریت قرار گرفت و وضعیت آن از بخش «گزارش‌های من» قابل پیگیری است.', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12)),
              if (code.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4F46E5).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF4F46E5).withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('کد پیگیری:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w700)),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(code, style: const TextStyle(fontFamily: 'Poppins', fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5))),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            OutlinedButton.icon(
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: const Text('دانلود PDF گزارش', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800)),
              onPressed: () {
                final rid = int.tryParse('${(res['item'] is Map ? (res['item'] as Map)['id'] : null) ?? 0}') ?? 0;
                if (rid > 0) _openPdf(rid);
              },
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('مشاهده گزارش‌های من', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
      _resetForm();
      setState(() {
        _submitting = false;
        _tab = 1;
      });
      await _loadMyReports();
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      karaToast(context, e is KaraApiException ? e.message : 'ثبت گزارش ناموفق بود.', error: true);
    }
  }

  void _resetForm() {
    _step = 0;
    _titleCtrl.clear();
    _fillNowTime();
    _targetType = '';
    _topicType = '';
    _reportType = '';
    _priority = 'عادی';
    _hasPerson = false;
    _personGender = '';
    _personAge = '';
    _personNameCtrl.clear();
    _personNationalCtrl.clear();
    _personPhoneCtrl.clear();
    _personPhotoUrl = '';
    _personPhotoBytes = null;
    _hasVehicle = false;
    _vehModelCtrl.clear();
    _vehColorCtrl.clear();
    _vehPlateCtrl.clear();
    _vehPhotoUrl = '';
    _vehPhotoBytes = null;
    _addressCtrl.clear();
    _descCtrl.clear();
    for (var i = 0; i < 3; i++) {
      _reportImageUrls[i] = '';
      _reportImageBytes[i] = null;
    }
  }

  InputDecoration _dec(KaraColors c, String hint, {IconData? icon}) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, color: c.textSecondary.withValues(alpha: 0.7)),
        prefixIcon: icon == null ? null : Icon(icon, size: 19, color: const Color(0xFF4F46E5)),
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.4)),
      );

  Widget _sectionBox(KaraColors c, String title, IconData icon, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.cardBorder),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.2 : 0.035), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4F46E5).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: const Color(0xFF4F46E5), size: 17),
                ),
                const SizedBox(width: 8),
                Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      );

  Widget _fieldLabel(KaraColors c, String text, {bool required = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Text(text, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w800, color: c.textPrimary)),
            if (required)
              const Text(' *', style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w900, fontSize: 13)),
          ],
        ),
      );

  Widget _selectRow(KaraColors c, String label, String value, String placeholder, IconData icon, VoidCallback onTap, {bool required = false}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel(c, label, required: required),
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: value.isNotEmpty ? const Color(0xFF4F46E5).withValues(alpha: 0.55) : c.cardBorder),
              ),
              child: Row(
                children: [
                  Icon(icon, size: 19, color: const Color(0xFF4F46E5)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      value.isEmpty ? placeholder : value,
                      style: TextStyle(
                        fontFamily: 'Shabnam',
                        fontSize: 12.2,
                        fontWeight: value.isEmpty ? FontWeight.w500 : FontWeight.w800,
                        color: value.isEmpty ? c.textSecondary : c.textPrimary,
                      ),
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down_rounded, color: c.textSecondary, size: 20),
                ],
              ),
            ),
          ),
        ],
      );

  Future<String?> _pickOptionSheet(String title, List<String> options, String current) {
    final c = KaraColors.of(context);
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: c.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: options.length > 6 ? 0.65 : 0.42,
        maxChildSize: 0.85,
        minChildSize: 0.3,
        builder: (ctx, sc) => Column(
          children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: sc,
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
                itemCount: options.length,
                itemBuilder: (ctx, i) {
                  final opt = options[i];
                  final sel = opt == current;
                  return ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    tileColor: sel ? const Color(0xFF4F46E5).withValues(alpha: 0.12) : null,
                    leading: Icon(sel ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: sel ? const Color(0xFF4F46E5) : c.textSecondary),
                    title: Text(opt, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: sel ? FontWeight.w900 : FontWeight.w600, color: c.textPrimary)),
                    onTap: () => Navigator.pop(ctx, opt),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTopicSheet() async {
    final c = KaraColors.of(context);
    final res = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: c.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.9,
        builder: (ctx, sc) => Column(
          children: [
            const SizedBox(height: 10),
            Container(width: 42, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text('انتخاب نوع موضوع گزارش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: sc,
                padding: const EdgeInsets.all(12),
                itemCount: _kIntelTopics.length,
                itemBuilder: (ctx, i) {
                  final t = _kIntelTopics[i];
                  final sel = t.label == _topicType;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 7),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: sel ? t.color : c.cardBorder, width: sel ? 1.4 : 1),
                      ),
                      tileColor: sel ? t.color.withValues(alpha: 0.12) : c.surface,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: t.color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
                        child: Icon(t.icon, color: t.color, size: 19),
                      ),
                      title: Text(t.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                      trailing: sel ? Icon(Icons.check_circle_rounded, color: t.color) : null,
                      onTap: () => Navigator.pop(ctx, t.label),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (res != null) setState(() => _topicType = res);
  }

  Widget _stepperBar(KaraColors c) {
    const labels = ['اطلاعات پایه', 'مشخصات و نقشه', 'تصاویر', 'توضیحات و ثبت'];
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        children: List.generate(4, (i) {
          final done = i < _step;
          final active = i == _step;
          final col = done ? const Color(0xFF10B981) : (active ? const Color(0xFF4F46E5) : c.cardBorder);
          return Expanded(
            child: GestureDetector(
              onTap: () {
                if (i <= _step) setState(() => _step = i);
              },
              child: Column(
                children: [
                  Row(
                    children: [
                      if (i > 0) Expanded(child: Container(height: 2, color: i <= _step ? const Color(0xFF10B981) : c.cardBorder)) else const Spacer(),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: (done || active) ? col : c.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: col, width: 1.5),
                        ),
                        child: Center(
                          child: done
                              ? const Icon(Icons.check_rounded, color: Colors.white, size: 15)
                              : Text(faFormatInt(i + 1), style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w900, color: active ? Colors.white : c.textSecondary)),
                        ),
                      ),
                      if (i < 3) Expanded(child: Container(height: 2, color: i < _step ? const Color(0xFF10B981) : c.cardBorder)) else const Spacer(),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: active ? FontWeight.w900 : FontWeight.w600, color: active ? const Color(0xFF4F46E5) : c.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildStep1(KaraColors c) => _sectionBox(c, 'ثبت اطلاعات پایه گزارش', Icons.assignment_rounded, [
        _fieldLabel(c, 'عنوان گزارش', required: true),
        TextField(
          controller: _titleCtrl,
          style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, color: c.textPrimary),
          decoration: _dec(c, 'مثال: مشاهده مورد مشکوک در ...', icon: Icons.title_rounded),
        ),
        const SizedBox(height: 12),
        _fieldLabel(c, 'تاریخ و زمان گزارش', required: true),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _timeCtrl,
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.4, color: c.textPrimary),
                decoration: _dec(c, '۱۴۰۵/۱۰/۰۸ - ۲۰:۰۰', icon: Icons.schedule_rounded),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: () {
                setState(_fillNowTime);
                karaToast(context, 'زمان فعلی ثبت شد.');
              },
              child: Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: const Color(0xFF4F46E5).withValues(alpha: 0.35)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.my_location_rounded, color: Color(0xFF4F46E5), size: 17),
                    SizedBox(width: 4),
                    Text('الان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5))),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _selectRow(c, 'نوع هدف', _targetType, 'انتخاب کنید (جدید / شناسایی‌شده)', Icons.gps_fixed_rounded, () async {
          final v = await _pickOptionSheet('نوع هدف', _kIntelTargetTypes, _targetType);
          if (v != null) setState(() => _targetType = v);
        }, required: true),
        const SizedBox(height: 12),
        _selectRow(c, 'نوع موضوع', _topicType, 'انتخاب موضوع گزارش', Icons.category_rounded, _pickTopicSheet, required: true),
        const SizedBox(height: 12),
        _selectRow(c, 'نوع گزارش', _reportType, 'انتخاب کنید (رصد / تکمیلی)', Icons.description_rounded, () async {
          final v = await _pickOptionSheet('نوع گزارش', _kIntelReportTypes, _reportType);
          if (v != null) setState(() => _reportType = v);
        }, required: true),
        const SizedBox(height: 12),
        _fieldLabel(c, 'اولویت گزارش', required: true),
        Row(
          children: _kIntelPriorities.map((pr) {
            final sel = _priority == pr;
            final col = pr == 'فوری' ? const Color(0xFFEF4444) : (pr == 'مهم' ? const Color(0xFFF59E0B) : const Color(0xFF10B981));
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _priority = pr),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: sel ? col : c.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: sel ? col : c.cardBorder),
                  ),
                  child: Center(
                    child: Text(pr, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, fontWeight: FontWeight.w900, color: sel ? Colors.white : c.textPrimary)),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ]);

  Widget _buildStep2(KaraColors c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Person toggle card
          _sectionBox(c, 'مشخصات فرد (اختیاری)', Icons.person_search_rounded, [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('ثبت مشخصات فرد هدف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800, color: c.textPrimary)),
              value: _hasPerson,
              activeColor: const Color(0xFF10B981),
              onChanged: (v) => setState(() => _hasPerson = v),
            ),
            if (_hasPerson) ...[
              const Divider(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _selectRow(c, 'جنسیت هدف', _personGender, 'انتخاب', Icons.wc_rounded, () async {
                      final v = await _pickOptionSheet('جنسیت هدف', _kIntelGenders, _personGender);
                      if (v != null) setState(() => _personGender = v);
                    }),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _selectRow(c, 'حدود سنی', _personAge, 'انتخاب', Icons.cake_rounded, () async {
                      final v = await _pickOptionSheet('حدود سنی', _kIntelAges, _personAge);
                      if (v != null) setState(() => _personAge = v);
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _fieldLabel(c, 'نام و نام خانوادگی'),
              TextField(controller: _personNameCtrl, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary), decoration: _dec(c, 'مثال: علیرضایی', icon: Icons.badge_rounded)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(c, 'کد ملی'),
                        TextField(controller: _personNationalCtrl, keyboardType: TextInputType.number, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary), decoration: _dec(c, '۱۰ رقم')),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(c, 'شماره تماس'),
                        TextField(controller: _personPhoneCtrl, keyboardType: TextInputType.phone, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary), decoration: _dec(c, '09xxxxxxxxx')),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _fieldLabel(c, 'تصویر هدف'),
              _singlePhotoBox(
                c,
                bytes: _personPhotoBytes,
                url: _personPhotoUrl,
                uploading: _uploadingPersonPhoto,
                label: 'انتخاب تصویر فرد هدف',
                onPick: () async {
                  setState(() => _uploadingPersonPhoto = true);
                  try {
                    final u = await _pickAndUploadImage((b) => setState(() => _personPhotoBytes = b));
                    if (u != null && mounted) setState(() => _personPhotoUrl = u);
                  } catch (_) {
                    if (mounted) karaToast(context, 'آپلود ناموفق بود', error: true);
                  } finally {
                    if (mounted) setState(() => _uploadingPersonPhoto = false);
                  }
                },
                onClear: () => setState(() {
                  _personPhotoBytes = null;
                  _personPhotoUrl = '';
                }),
              ),
            ],
          ]),

          // Vehicle toggle card
          _sectionBox(c, 'مشخصات وسیله نقلیه (اختیاری)', Icons.directions_car_rounded, [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('ثبت مشخصات وسیله نقلیه', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800, color: c.textPrimary)),
              value: _hasVehicle,
              activeColor: const Color(0xFF10B981),
              onChanged: (v) => setState(() => _hasVehicle = v),
            ),
            if (_hasVehicle) ...[
              const Divider(height: 16),
              _fieldLabel(c, 'نام و مدل وسیله نقلیه'),
              TextField(controller: _vehModelCtrl, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary), decoration: _dec(c, 'مثال: پژو ۴۰۵', icon: Icons.directions_car_filled_rounded)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(c, 'رنگ'),
                        TextField(controller: _vehColorCtrl, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary), decoration: _dec(c, 'مشکی', icon: Icons.color_lens_rounded)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(c, 'شماره پلاک'),
                        TextField(controller: _vehPlateCtrl, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary), decoration: _dec(c, '۴۵ د ۶۴۵ ایران ۷۲')),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _fieldLabel(c, 'تصویر وسیله نقلیه'),
              _singlePhotoBox(
                c,
                bytes: _vehPhotoBytes,
                url: _vehPhotoUrl,
                uploading: _uploadingVehPhoto,
                label: 'انتخاب تصویر وسیله نقلیه',
                onPick: () async {
                  setState(() => _uploadingVehPhoto = true);
                  try {
                    final u = await _pickAndUploadImage((b) => setState(() => _vehPhotoBytes = b));
                    if (u != null && mounted) setState(() => _vehPhotoUrl = u);
                  } catch (_) {
                    if (mounted) karaToast(context, 'آپلود ناموفق بود', error: true);
                  } finally {
                    if (mounted) setState(() => _uploadingVehPhoto = false);
                  }
                },
                onClear: () => setState(() {
                  _vehPhotoBytes = null;
                  _vehPhotoUrl = '';
                }),
              ),
            ],
          ]),

          // Location & Iran Interactive Map
          _sectionBox(c, 'موقعیت و لوکیشن هدف (نقشه ایران)', Icons.map_rounded, [
            Row(
              children: [
                Expanded(
                  child: _selectRow(c, 'استان', _province, 'انتخاب استان', Icons.location_on_rounded, () async {
                    final v = await _pickOptionSheet('انتخاب استان', kIranProvinces, _province);
                    if (v != null) {
                      final cities = iranCitiesFor(v);
                      setState(() {
                        _province = v;
                        _city = cities.isNotEmpty ? cities.first : v;
                      });
                    }
                  }),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _selectRow(c, 'شهر', _city, 'انتخاب شهر', Icons.location_city_rounded, () async {
                    final cities = iranCitiesFor(_province);
                    final v = await _pickOptionSheet('انتخاب شهر', cities.isEmpty ? [_province] : cities, _city);
                    if (v != null) setState(() => _city = v);
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 270,
                child: IranOsmMapWidget(
                  initialLat: _lat,
                  initialLng: _lng,
                  initialZoom: 11,
                  onLocationChanged: (loc) {
                    setState(() {
                      _lat = loc.lat;
                      _lng = loc.lng;
                      if (loc.province.isNotEmpty) _province = loc.province;
                      if (loc.city.isNotEmpty) _city = loc.city;
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.cardBorder)),
              child: Row(
                children: [
                  const Icon(Icons.pin_drop_rounded, size: 15, color: Color(0xFF4F46E5)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '$_province — $_city  •  ${_lat.toStringAsFixed(4)}, ${_lng.toStringAsFixed(4)}',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w700, color: c.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _fieldLabel(c, 'آدرس کامل محل سکونت یا محل کسب'),
            TextField(
              controller: _addressCtrl,
              maxLines: 2,
              style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary),
              decoration: _dec(c, 'مثال: تهران، خیابان امیری، کوچه بهار، پلاک ۱۱۴', icon: Icons.home_work_rounded),
            ),
          ]),
        ],
      );

  Widget _singlePhotoBox(
    KaraColors c, {
    required Uint8List? bytes,
    required String url,
    required bool uploading,
    required String label,
    required VoidCallback onPick,
    required VoidCallback onClear,
  }) {
    final has = bytes != null || url.isNotEmpty;
    if (!has) {
      return GestureDetector(
        onTap: uploading ? null : onPick,
        child: Container(
          height: 88,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF4F46E5).withValues(alpha: 0.45), style: BorderStyle.solid),
          ),
          child: Center(
            child: uploading
                ? const CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF4F46E5))
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_upload_rounded, color: Color(0xFF4F46E5), size: 28),
                      const SizedBox(height: 4),
                      Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w800, color: c.textPrimary)),
                    ],
                  ),
          ),
        ),
      );
    }
    return Container(
      height: 138,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF10B981))),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (bytes != null)
            Image.memory(bytes, fit: BoxFit.cover)
          else
            Image.network(context.read<AppProvider>().resolveMediaUrl(url), fit: BoxFit.cover),
          if (uploading)
            Container(color: Colors.black45, child: const Center(child: CircularProgressIndicator(color: Colors.white))),
          Positioned(
            top: 6,
            left: 6,
            child: IconButton(
              style: IconButton.styleFrom(backgroundColor: Colors.black54),
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 18),
              onPressed: onClear,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep3(KaraColors c) => _sectionBox(c, 'تصاویر و مستندات گزارش', Icons.photo_library_rounded, [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('ارسال تصاویر گزارش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w800, color: c.textPrimary)),
          value: _hasImages,
          activeColor: const Color(0xFF10B981),
          onChanged: (v) => setState(() => _hasImages = v),
        ),
        if (_hasImages) ...[
          Container(
            padding: const EdgeInsets.all(11),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.38)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_rounded, color: Color(0xFFF59E0B), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'حداکثر ۳ تصویر واضح (تا مجموع ۱۵ مگابایت) می‌توانید از گالری یا فایل‌منیجر پیوست کنید.',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, color: c.textPrimary, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < 3; i++) ...[
            _fieldLabel(c, 'تصویر ${faFormatInt(i + 1)}'),
            _singlePhotoBox(
              c,
              bytes: _reportImageBytes[i],
              url: _reportImageUrls[i],
              uploading: _uploadingSlot[i],
              label: 'بارگذاری تصویر ${faFormatInt(i + 1)}',
              onPick: () async {
                setState(() => _uploadingSlot[i] = true);
                try {
                  final u = await _pickAndUploadImage((b) => setState(() => _reportImageBytes[i] = b));
                  if (u != null && mounted) setState(() => _reportImageUrls[i] = u);
                } catch (_) {
                  if (mounted) karaToast(context, 'آپلود تصویر ناموفق بود', error: true);
                } finally {
                  if (mounted) setState(() => _uploadingSlot[i] = false);
                }
              },
              onClear: () => setState(() {
                _reportImageBytes[i] = null;
                _reportImageUrls[i] = '';
              }),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ]);

  Widget _buildStep4(KaraColors c) {
    final imgCount = _hasImages ? _reportImageUrls.where((e) => e.isNotEmpty).length : 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionBox(c, 'توضیحات تکمیلی گزارش', Icons.notes_rounded, [
          _fieldLabel(c, 'شرح کامل گزارش', required: true),
          TextField(
            controller: _descCtrl,
            maxLines: 6,
            style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, color: c.textPrimary),
            decoration: _dec(c, 'تمام جزئیات، مشاهدات، ساعت دقیق و نکات مهم را بنویسید...'),
          ),
        ]),
        _sectionBox(c, 'خلاصه گزارش پیش از ارسال', Icons.fact_check_rounded, [
          _sumRow(c, 'عنوان', _titleCtrl.text.trim()),
          _sumRow(c, 'موضوع / هدف', '$_topicType • $_targetType'),
          _sumRow(c, 'نوع / اولویت', '$_reportType • $_priority'),
          _sumRow(c, 'موقعیت', '$_province، $_city'),
          _sumRow(c, 'تصاویر پیوست‌شده', '${faFormatInt(imgCount)} تصویر'),
        ]),
      ],
    );
  }

  Widget _sumRow(KaraColors c, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Text('$k:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, color: c.textSecondary)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(v.isEmpty ? '—' : v, textAlign: TextAlign.left, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, fontWeight: FontWeight.w800, color: c.textPrimary)),
            ),
          ],
        ),
      );

  Widget _buildMyReports(KaraColors c) {
    if (_loadingMy) {
      return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    }
    if (_myReports.isEmpty) {
      return const KaraEmpty(
        icon: Icons.assignment_outlined,
        title: 'گزارشی ثبت نکرده‌اید',
        message: 'از تب «ثبت گزارش جدید» اولین گزارش اطلاعاتی خود را ارسال کنید.',
      );
    }
    return Column(
      children: _myReports.map((r) {
        final st = '${r['status'] ?? 'queued'}';
        final sm = intelStatusMeta(st);
        final reply = '${r['admin_reply'] ?? ''}'.trim();
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: sm.color.withValues(alpha: 0.4), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.cardBorder)),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text('${r['code'] ?? ''}', style: const TextStyle(fontFamily: 'Poppins', fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5))),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: sm.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99), border: Border.all(color: sm.color.withValues(alpha: 0.4))),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(sm.icon, size: 13, color: sm.color),
                        const SizedBox(width: 4),
                        Text(sm.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w900, color: sm.color)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text('${r['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
              const SizedBox(height: 4),
              Text(
                '${r['topic_type'] ?? ''} • ${r['target_type'] ?? ''} • ${r['province'] ?? ''} - ${r['city'] ?? ''}',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, color: c.textSecondary),
              ),
              const SizedBox(height: 6),
              Text('${r['created_jalali'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
              if (reply.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.support_agent_rounded, size: 15, color: Color(0xFF10B981)),
                          SizedBox(width: 5),
                          Text('پاسخ مدیریت:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w900, color: Color(0xFF10B981))),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(reply, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, color: c.textPrimary, height: 1.45)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: (st == 'done' || reply.isNotEmpty) ? const Color(0xFF10B981) : const Color(0xFF4F46E5),
                  side: BorderSide(color: ((st == 'done' || reply.isNotEmpty) ? const Color(0xFF10B981) : const Color(0xFF4F46E5)).withValues(alpha: 0.45)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  minimumSize: const Size.fromHeight(40),
                ),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: Text(
                  (st == 'done' || reply.isNotEmpty)
                      ? 'دانلود PDF نهایی (به‌همراه پاسخ ادمین)'
                      : 'خروجی و دانلود PDF گزارش',
                  style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, fontWeight: FontWeight.w900),
                ),
                onPressed: () {
                  final rid = int.tryParse('${r['id'] ?? 0}') ?? 0;
                  if (rid > 0) _openPdf(rid);
                },
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: const Text('گزارش اطلاعاتی', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
        centerTitle: true,
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadMyReports),
        ],
      ),
      body: !_enabled && !_loadingMy
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: KaraEmpty(
                  icon: Icons.lock_rounded,
                  title: 'دسترسی غیرفعال است',
                  message: 'بخش گزارش اطلاعاتی برای حساب شما توسط مدیریت فعال نشده است.',
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 34),
              children: [
                // Tab switcher
                Container(
                  padding: const EdgeInsets.all(4),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Row(
                    children: [
                      for (final t in [(0, 'ثبت گزارش جدید', Icons.add_box_rounded), (1, 'گزارش‌های من (${faFormatInt(_myReports.length)})', Icons.history_rounded)])
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _tab = t.$1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _tab == t.$1 ? const Color(0xFF4F46E5) : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(t.$3, size: 16, color: _tab == t.$1 ? Colors.white : c.textSecondary),
                                  const SizedBox(width: 5),
                                  Text(t.$2, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, fontWeight: FontWeight.w900, color: _tab == t.$1 ? Colors.white : c.textPrimary)),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_tab == 1)
                  _buildMyReports(c)
                else ...[
                  _stepperBar(c),
                  if (_step == 0) _buildStep1(c),
                  if (_step == 1) _buildStep2(c),
                  if (_step == 2) _buildStep3(c),
                  if (_step == 3) _buildStep4(c),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (_step > 0) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                            label: const Text('مرحله قبل', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800)),
                            onPressed: () => setState(() => _step--),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _step == 3 ? const Color(0xFF10B981) : const Color(0xFF4F46E5),
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: _submitting
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : Icon(_step == 3 ? Icons.send_rounded : Icons.arrow_back_rounded, size: 18),
                          label: Text(
                            _step == 3 ? (_submitting ? 'در حال ارسال...' : 'ثبت نهایی گزارش') : 'مرحله بعد',
                            style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900),
                          ),
                          onPressed: _submitting
                              ? null
                              : () {
                                  if (_step < 3) {
                                    if (!_validateStep(_step)) return;
                                    setState(() => _step++);
                                  } else {
                                    _submit();
                                  }
                                },
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}
