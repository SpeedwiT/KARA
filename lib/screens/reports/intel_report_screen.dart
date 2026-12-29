import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
    case 'approved':
      return (label: 'تأیید شده', color: const Color(0xFF059669), icon: Icons.verified_rounded);
    case 'rejected':
      return (label: 'رد شده', color: const Color(0xFFEF4444), icon: Icons.gpp_bad_rounded);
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
  int? _editingReportId;
  String _editingCode = '';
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
  final _plateLeftCtrl = TextEditingController();
  final _plateMidCtrl = TextEditingController();
  final _plateCityCtrl = TextEditingController();
  final _plateMidFocus = FocusNode();
  final _plateCityFocus = FocusNode();
  String _plateLetter = 'د';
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
    _plateLeftCtrl.dispose();
    _plateMidCtrl.dispose();
    _plateCityCtrl.dispose();
    _plateMidFocus.dispose();
    _plateCityFocus.dispose();
    _addressCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  static const _jMonths = <String>[
    'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور',
    'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند',
  ];

  // Exact Gregorian -> Jalali (Solar Hijri) converter
  (int y, int m, int d) _gToJ(int gy, int gm, int gd) {
    const gdm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    final gy2 = gm > 2 ? gy + 1 : gy;
    var days = 355666 + (365 * gy) + ((gy2 + 3) ~/ 4) - ((gy2 + 99) ~/ 100) + ((gy2 + 399) ~/ 400) + gd + gdm[gm - 1];
    var jy = -1595 + (33 * (days ~/ 12053));
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    int jm, jd;
    if (days < 186) {
      jm = 1 + (days ~/ 31);
      jd = 1 + (days % 31);
    } else {
      jm = 7 + ((days - 186) ~/ 30);
      jd = 1 + ((days - 186) % 30);
    }
    return (jy, jm, jd);
  }

  // Exact Jalali -> Gregorian converter (used for weekday alignment)
  DateTime _jToG(int jy, int jm, int jd) {
    jy += 1595;
    var days = -355668 + (365 * jy) + ((jy ~/ 33) * 8) + (((jy % 33) + 3) ~/ 4) + jd + (jm < 7 ? (jm - 1) * 31 : ((jm - 7) * 30) + 186);
    var gy = 400 * (days ~/ 146097);
    days %= 146097;
    if (days > 36524) {
      gy += 100 * (--days ~/ 36524);
      days %= 36524;
      if (days >= 365) days++;
    }
    gy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      gy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    var gd = days + 1;
    final salA = [0, 31, ((gy % 4 == 0 && gy % 100 != 0) || (gy % 400 == 0)) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    var gm = 0;
    while (gm < 13 && gd > salA[gm]) {
      gd -= salA[gm];
      gm++;
    }
    return DateTime(gy, gm, gd);
  }

  bool _isJLeap(int jy) => (((jy + 38) * 31) % 128) < 31;

  int _jDaysInMonth(int jy, int jm) {
    if (jm <= 6) return 31;
    if (jm <= 11) return 30;
    return _isJLeap(jy) ? 30 : 29;
  }

  String _fmtJalaliDateTime(int jy, int jm, int jd, int hour, int minute) {
    final y = jy.toString();
    final mo = jm.toString().padLeft(2, '0');
    final d = jd.toString().padLeft(2, '0');
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');
    return faDigits('$y/$mo/$d - $hh:$mm');
  }

  void _fillNowTime() {
    final now = DateTime.now();
    final j = _gToJ(now.year, now.month, now.day);
    _timeCtrl.text = _fmtJalaliDateTime(j.$1, j.$2, j.$3, now.hour, now.minute);
  }

  Future<void> _openJalaliPicker() async {
    final c = KaraColors.of(context);
    final now = DateTime.now();
    final today = _gToJ(now.year, now.month, now.day);
    int viewY = today.$1;
    int viewM = today.$2;
    int selY = today.$1;
    int selM = today.$2;
    int selD = today.$3;
    int selH = now.hour;
    int selMin = now.minute;

    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final daysInM = _jDaysInMonth(viewY, viewM);
          // DateTime.weekday: Mon=1..Sat=6, Sun=7 -> Persian offset (Sat=0..Fri=6)
          final firstG = _jToG(viewY, viewM, 1);
          final startOffset = (firstG.weekday + 1) % 7;
          final totalCells = startOffset + daysInM;

          void stepMonth(int delta) {
            setS(() {
              viewM += delta;
              if (viewM > 12) {
                viewM = 1;
                viewY++;
              } else if (viewM < 1) {
                viewM = 12;
                viewY--;
              }
            });
          }

          return Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 12),
                // Header with live Jalali preview
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF312E81), Color(0xFF4F46E5)]),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('تقویم شمسی و انتخاب زمان', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10.2, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                              '${faDigits('$selD')} ${_jMonths[selM - 1]} ${faDigits('$selY')}  •  ${faDigits(selH.toString().padLeft(2, '0'))}:${faDigits(selMin.toString().padLeft(2, '0'))}',
                              style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          final n = DateTime.now();
                          final t = _gToJ(n.year, n.month, n.day);
                          setS(() {
                            viewY = selY = t.$1;
                            viewM = selM = t.$2;
                            selD = t.$3;
                            selH = n.hour;
                            selMin = n.minute;
                          });
                        },
                        child: const Text('امروز', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Month & Year Switcher
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: Icon(Icons.chevron_right_rounded, color: c.textPrimary),
                        onPressed: () => stepMonth(-1),
                      ),
                      Text(
                        '${_jMonths[viewM - 1]} ${faDigits('$viewY')}',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary),
                      ),
                      IconButton(
                        icon: Icon(Icons.chevron_left_rounded, color: c.textPrimary),
                        onPressed: () => stepMonth(1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Iranian Weekday Header
                Row(
                  children: ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج']
                      .map((w) => Expanded(
                            child: Center(
                              child: Text(
                                w,
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  fontSize: 11.2,
                                  fontWeight: FontWeight.w900,
                                  color: w == 'ج' ? const Color(0xFFEF4444) : c.textSecondary,
                                ),
                              ),
                            ),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 6),

                // Calendar Grid
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: totalCells,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 5,
                    crossAxisSpacing: 5,
                    childAspectRatio: 1.08,
                  ),
                  itemBuilder: (_, idx) {
                    if (idx < startOffset) return const SizedBox.shrink();
                    final day = idx - startOffset + 1;
                    final isSelected = viewY == selY && viewM == selM && day == selD;
                    final isToday = viewY == today.$1 && viewM == today.$2 && day == today.$3;
                    final isFriday = idx % 7 == 6;
                    return GestureDetector(
                      onTap: () => setS(() {
                        selY = viewY;
                        selM = viewM;
                        selD = day;
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        decoration: BoxDecoration(
                          gradient: isSelected ? const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]) : null,
                          color: isSelected ? null : (isToday ? const Color(0xFF4F46E5).withValues(alpha: 0.12) : c.surface),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF4F46E5)
                                : (isToday ? const Color(0xFF4F46E5).withValues(alpha: 0.6) : c.cardBorder),
                            width: isToday && !isSelected ? 1.4 : 1,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            faDigits('$day'),
                            style: TextStyle(
                              fontFamily: 'Shabnam',
                              fontSize: 12,
                              fontWeight: (isSelected || isToday) ? FontWeight.w900 : FontWeight.w700,
                              color: isSelected
                                  ? Colors.white
                                  : (isFriday ? const Color(0xFFEF4444) : c.textPrimary),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),

                // Time Picker Card
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.access_time_filled_rounded, color: Color(0xFF4F46E5), size: 20),
                      const SizedBox(width: 8),
                      Text('ساعت:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900, color: c.textPrimary)),
                      const Spacer(),
                      // Minute controls (right side in RTL -> visually after colon in LTR)
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _miniTimeStep(c, Icons.remove_rounded, () => setS(() => selH = (selH + 23) % 24)),
                            Container(
                              width: 40,
                              alignment: Alignment.center,
                              child: Text(faDigits(selH.toString().padLeft(2, '0')), style: TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            ),
                            _miniTimeStep(c, Icons.add_rounded, () => setS(() => selH = (selH + 1) % 24)),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(':', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: c.primary)),
                            ),
                            _miniTimeStep(c, Icons.remove_rounded, () => setS(() => selMin = (selMin + 59) % 60)),
                            Container(
                              width: 40,
                              alignment: Alignment.center,
                              child: Text(faDigits(selMin.toString().padLeft(2, '0')), style: TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            ),
                            _miniTimeStep(c, Icons.add_rounded, () => setS(() => selMin = (selMin + 1) % 60)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.check_circle_rounded, size: 19),
                  label: const Text('تأیید تاریخ و زمان شمسی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900)),
                  onPressed: () => Navigator.pop(ctx, _fmtJalaliDateTime(selY, selM, selD, selH, selMin)),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _timeCtrl.text = picked);
    }
  }

  static const _kPlateLetters = <String>[
    'الف', 'ب', 'پ', 'ت', 'ث', 'ج', 'د', 'ز', 'س', 'ش', 'ص', 'ط', 'ع', 'ف', 'ق', 'ک', 'گ', 'ل', 'م', 'ن', 'و', 'ه', 'ی', 'معلولین',
  ];

  void _syncPlateText() {
    final l = _plateLeftCtrl.text.trim();
    final m = _plateMidCtrl.text.trim();
    final ct = _plateCityCtrl.text.trim();
    if (l.isEmpty && m.isEmpty && ct.isEmpty) {
      _vehPlateCtrl.text = '';
      return;
    }
    _vehPlateCtrl.text = faDigits('$l $_plateLetter $m ایران $ct').trim();
  }

  Future<void> _pickPlateLetter() async {
    final c = KaraColors.of(context);
    final res = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: c.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 42, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
            const SizedBox(height: 12),
            Text('انتخاب حرف وسط پلاک', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _kPlateLetters.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 6,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1.05,
              ),
              itemBuilder: (_, i) {
                final letter = _kPlateLetters[i];
                final sel = letter == _plateLetter;
                final isYellow = letter == 'ت' || letter == 'ع';
                final isRed = letter == 'الف' || letter == 'ث';
                return GestureDetector(
                  onTap: () => Navigator.pop(ctx, letter),
                  child: Container(
                    decoration: BoxDecoration(
                      color: sel
                          ? const Color(0xFF1E3A8A)
                          : (isYellow
                              ? const Color(0xFFFEF08A)
                              : (isRed ? const Color(0xFFFECACA) : c.surface)),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: sel ? const Color(0xFF1E3A8A) : c.cardBorder, width: sel ? 1.5 : 1),
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Text(
                            letter,
                            style: TextStyle(
                              fontFamily: 'Shabnam',
                              fontSize: letter.length > 2 ? 10.5 : 16,
                              fontWeight: FontWeight.w900,
                              color: sel ? Colors.white : (isYellow || isRed ? const Color(0xFF0F172A) : c.textPrimary),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
    if (res != null) {
      setState(() {
        _plateLetter = res;
        _syncPlateText();
      });
      _plateMidFocus.requestFocus();
    }
  }

  Widget _buildIranPlateInput(KaraColors c) {
    final isYellow = _plateLetter == 'ت' || _plateLetter == 'ع';
    final isRed = _plateLetter == 'الف' || _plateLetter == 'ث';
    final plateBg = isYellow
        ? const Color(0xFFFDE047)
        : (isRed ? const Color(0xFFDC2626) : const Color(0xFFFFFFFF));
    final ink = isRed ? Colors.white : const Color(0xFF0F172A);
    final hintCol = isRed ? Colors.white54 : const Color(0xFF94A3B8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: Container(
            height: 66,
            decoration: BoxDecoration(
              color: plateBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF1E293B), width: 2.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.35 : 0.10),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                // Authentic Blue I.R. IRAN Strip with Flag
                Container(
                  width: 34,
                  color: const Color(0xFF1E3A8A),
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Mini Iran Flag
                      Container(
                        width: 22,
                        height: 14,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          border: Border.all(color: Colors.white24, width: 0.5),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            Expanded(child: Container(color: const Color(0xFF239F40))),
                            Expanded(child: Container(color: Colors.white)),
                            Expanded(child: Container(color: const Color(0xFFDA0000))),
                          ],
                        ),
                      ),
                      const Text(
                        'I.R.\nIRAN',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          color: Colors.white,
                          fontSize: 7.4,
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                // Left 2 Digits
                Expanded(
                  flex: 24,
                  child: TextField(
                    controller: _plateLeftCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 2,
                    textAlign: TextAlign.center,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 23, fontWeight: FontWeight.w900, color: ink),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '۴۵',
                      hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 22, fontWeight: FontWeight.w700, color: hintCol),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (v) {
                      _syncPlateText();
                      if (v.length == 2) _pickPlateLetter();
                    },
                  ),
                ),
                // Interactive Middle Persian Letter Picker
                GestureDetector(
                  onTap: _pickPlateLetter,
                  child: Container(
                    width: _plateLetter.length > 2 ? 52 : 42,
                    height: 44,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: isRed ? Colors.white.withValues(alpha: 0.16) : Colors.black.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: isRed ? Colors.white38 : Colors.black26, width: 1),
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _plateLetter,
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: _plateLetter.length > 2 ? 12 : 22,
                            fontWeight: FontWeight.w900,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Middle 3 Digits
                Expanded(
                  flex: 32,
                  child: TextField(
                    controller: _plateMidCtrl,
                    focusNode: _plateMidFocus,
                    keyboardType: TextInputType.number,
                    maxLength: 3,
                    textAlign: TextAlign.center,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 23, fontWeight: FontWeight.w900, color: ink),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '۶۴۵',
                      hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 22, fontWeight: FontWeight.w700, color: hintCol),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (v) {
                      _syncPlateText();
                      if (v.length == 3) _plateCityFocus.requestFocus();
                    },
                  ),
                ),
                // Vertical Divider
                Container(width: 2, height: double.infinity, color: isRed ? Colors.white54 : const Color(0xFF1E293B)),
                // Right Iran City Code (2 Digits)
                SizedBox(
                  width: 58,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'ایران',
                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, height: 1.0, fontWeight: FontWeight.w900, color: ink),
                      ),
                      SizedBox(
                        height: 36,
                        child: TextField(
                          controller: _plateCityCtrl,
                          focusNode: _plateCityFocus,
                          keyboardType: TextInputType.number,
                          maxLength: 2,
                          textAlign: TextAlign.center,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 20, fontWeight: FontWeight.w900, color: ink),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: '۷۲',
                            hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 19, fontWeight: FontWeight.w700, color: hintCol),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onChanged: (_) => _syncPlateText(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'برای تغییر حرف وسط (یا نوع پلاک مثل تاکسی/عمومی) روی کادر حرف وسط بزنید.',
          style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: c.textSecondary),
        ),
      ],
    );
  }

  Widget _miniTimeStep(KaraColors c, IconData icon, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: c.cardBorder),
          ),
          child: Icon(icon, size: 16, color: const Color(0xFF4F46E5)),
        ),
      );

  Future<void> _loadMyReports() async {
    setState(() => _loadingMy = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/intel-reports/my');
      if (!mounted) return;
      final list = ((res['items'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      setState(() {
        _enabled = res['enabled'] != false;
        _myReports = list;
      });
      // Smart status-change notification banner
      try {
        final prefs = await SharedPreferences.getInstance();
        final rawOld = prefs.getString('kara_intel_status_map') ?? '{}';
        final oldMap = Map<String, dynamic>.from((jsonDecode(rawOld) as Map?) ?? const {});
        final newMap = <String, String>{};
        Map<String, dynamic>? changed;
        for (final r in list) {
          final idStr = '${r['id'] ?? ''}';
          if (idStr.isEmpty) continue;
          final st = '${r['status'] ?? 'queued'}';
          final sig = '$st|${('${r['admin_reply'] ?? ''}').trim().length}';
          newMap[idStr] = sig;
          if (oldMap.isNotEmpty && oldMap.containsKey(idStr) && '${oldMap[idStr]}' != sig) {
            changed ??= r;
          }
        }
        await prefs.setString('kara_intel_status_map', jsonEncode(newMap));
        if (changed != null && mounted) {
          final sm = intelStatusMeta('${changed['status'] ?? 'queued'}');
          final code = '${changed['code'] ?? ''}';
          final reply = '${changed['admin_reply'] ?? ''}'.trim();
          HapticFeedback.mediumImpact();
          karaToast(
            context,
            reply.isNotEmpty
                ? 'گزارش $code به «${sm.label}» تغییر کرد و پاسخ جدید مدیریت ثبت شد.'
                : 'وضعیت گزارش $code به «${sm.label}» تغییر یافت.',
          );
        }
      } catch (_) {}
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
      final payload = {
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
      };
      final isEdit = _editingReportId != null;
      final endpoint = isEdit ? '/api/intel-reports/$_editingReportId/edit' : '/api/intel-reports';
      final res = await context.read<AppProvider>().api.post(endpoint, payload);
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
              Text(isEdit ? 'تغییرات گزارش ذخیره شد' : 'گزارش با موفقیت ثبت شد', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900)),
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
    _editingReportId = null;
    _editingCode = '';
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
    _plateLeftCtrl.clear();
    _plateMidCtrl.clear();
    _plateCityCtrl.clear();
    _plateLetter = 'د';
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
        _fieldLabel(c, 'تاریخ و زمان گزارش (شمسی)', required: true),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _timeCtrl,
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w800, color: c.textPrimary),
                decoration: InputDecoration(
                  hintText: '۱۴۰۵/۱۰/۰۸ - ۲۰:۰۰',
                  hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, color: c.textSecondary.withValues(alpha: 0.7)),
                  prefixIcon: const Icon(Icons.event_note_rounded, size: 19, color: Color(0xFF4F46E5)),
                  suffixIcon: IconButton(
                    tooltip: 'باز کردن تقویم شمسی',
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(Icons.calendar_month_rounded, size: 18, color: Color(0xFF4F46E5)),
                    ),
                    onPressed: _openJalaliPicker,
                  ),
                  filled: true,
                  fillColor: c.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.4)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(_fillNowTime);
                karaToast(context, 'تاریخ و ساعت فعلی شمسی ثبت شد.');
              },
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4F46E5).withValues(alpha: 0.30),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  children: [
                    Icon(Icons.access_time_filled_rounded, color: Colors.white, size: 17),
                    SizedBox(width: 5),
                    Text('الان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w900, color: Colors.white)),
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
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(c, 'نام و مدل وسیله نقلیه'),
                        TextField(controller: _vehModelCtrl, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary), decoration: _dec(c, 'مثال: پژو ۴۰۵', icon: Icons.directions_car_filled_rounded)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 118,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(c, 'رنگ'),
                        TextField(controller: _vehColorCtrl, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary), decoration: _dec(c, 'مشکی', icon: Icons.color_lens_rounded)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _fieldLabel(c, 'شماره پلاک (طرح استاندارد ایران)'),
              _buildIranPlateInput(c),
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
                      final nextCity = cities.isNotEmpty ? cities.first : v;
                      final coords = iranCoordsFor(v, nextCity);
                      setState(() {
                        _province = v;
                        _city = nextCity;
                        if (coords != null) {
                          _lat = coords.lat;
                          _lng = coords.lng;
                        }
                      });
                    }
                  }),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _selectRow(c, 'شهر', _city, 'انتخاب شهر', Icons.location_city_rounded, () async {
                    final cities = iranCitiesFor(_province);
                    final v = await _pickOptionSheet('انتخاب شهر', cities.isEmpty ? [_province] : cities, _city);
                    if (v != null) {
                      final coords = iranCoordsFor(_province, v);
                      setState(() {
                        _city = v;
                        if (coords != null) {
                          _lat = coords.lat;
                          _lng = coords.lng;
                        }
                      });
                    }
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            IranOsmMapWidget(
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

  Widget _buildStep3(KaraColors c) {
    final uploadedCount = _reportImageUrls.where((e) => e.trim().isNotEmpty).length;
    return _sectionBox(c, 'تصاویر و مستندات گزارش', Icons.photo_library_rounded, [
      // Framed toggle bar with live attachment counter
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hasImages ? const Color(0xFF10B981).withValues(alpha: 0.45) : c.cardBorder,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: (_hasImages ? const Color(0xFF10B981) : c.textSecondary).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                _hasImages ? Icons.collections_rounded : Icons.hide_image_outlined,
                color: _hasImages ? const Color(0xFF10B981) : c.textSecondary,
                size: 18,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ارسال تصاویر گزارش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: c.textPrimary)),
                  Text(
                    _hasImages ? '${faFormatInt(uploadedCount)} از ۳ تصویر پیوست شده' : 'بدون پیوست تصویر',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, color: _hasImages ? const Color(0xFF10B981) : c.textSecondary, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Switch(
              value: _hasImages,
              activeColor: const Color(0xFF10B981),
              onChanged: (v) => setState(() => _hasImages = v),
            ),
          ],
        ),
      ),
      if (_hasImages) ...[
        const SizedBox(height: 12),
        // Crisp engineering guideline banner
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: const Color(0xFF4F46E5).withValues(alpha: c.isDark ? 0.14 : 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF4F46E5).withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(Icons.verified_user_rounded, color: Color(0xFF4F46E5), size: 17),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'حداکثر ۳ تصویر واضح (تا ۱۵ مگابایت)',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w900, color: c.textPrimary),
                    ),
                    Text(
                      'فرمت‌های مجاز: JPG • PNG • WEBP — مستندات در PDF رسمی گزارش درج می‌شوند.',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Sleek 3-Slot Visual Evidence Grid
        Row(
          children: List.generate(3, (i) {
            final bytes = _reportImageBytes[i];
            final url = _reportImageUrls[i];
            final uploading = _uploadingSlot[i];
            final has = bytes != null || url.isNotEmpty;

            Future<void> pickSlot() async {
              if (uploading) return;
              setState(() => _uploadingSlot[i] = true);
              try {
                final u = await _pickAndUploadImage((b) => setState(() => _reportImageBytes[i] = b));
                if (u != null && mounted) setState(() => _reportImageUrls[i] = u);
              } catch (_) {
                if (mounted) karaToast(context, 'آپلود تصویر ناموفق بود', error: true);
              } finally {
                if (mounted) setState(() => _uploadingSlot[i] = false);
              }
            }

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: i < 2 ? 8 : 0),
                child: GestureDetector(
                  onTap: pickSlot,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 132,
                    decoration: BoxDecoration(
                      color: has
                          ? Colors.black
                          : (c.isDark ? const Color(0xFF131C31) : const Color(0xFFF8FAFC)),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: has
                            ? const Color(0xFF10B981)
                            : const Color(0xFF4F46E5).withValues(alpha: 0.35),
                        width: has ? 1.6 : 1.1,
                      ),
                      boxShadow: has
                          ? [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.20), blurRadius: 10, offset: const Offset(0, 4))]
                          : const [],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: has
                        ? Stack(
                            fit: StackFit.expand,
                            children: [
                              if (bytes != null)
                                Image.memory(bytes, fit: BoxFit.cover)
                              else
                                Image.network(context.read<AppProvider>().resolveMediaUrl(url), fit: BoxFit.cover),
                              if (uploading)
                                Container(
                                  color: Colors.black54,
                                  child: const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))),
                                ),
                              // Verified check pill
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle),
                                  child: const Icon(Icons.check_rounded, color: Colors.white, size: 14),
                                ),
                              ),
                              // Bottom overlay actions
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                      colors: [Colors.black.withValues(alpha: 0.78), Colors.transparent],
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      InkWell(
                                        onTap: pickSlot,
                                        child: Container(
                                          padding: const EdgeInsets.all(5),
                                          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(7)),
                                          child: const Icon(Icons.edit_rounded, color: Colors.white, size: 13),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () => setState(() {
                                          _reportImageBytes[i] = null;
                                          _reportImageUrls[i] = '';
                                        }),
                                        child: Container(
                                          padding: const EdgeInsets.all(5),
                                          decoration: BoxDecoration(color: const Color(0xFFEF4444).withValues(alpha: 0.85), borderRadius: BorderRadius.circular(7)),
                                          child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 13),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                margin: const EdgeInsets.only(bottom: 7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  'تصویر ${faFormatInt(i + 1)}',
                                  style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5)),
                                ),
                              ),
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]),
                                  borderRadius: BorderRadius.circular(13),
                                  boxShadow: [BoxShadow(color: const Color(0xFF4F46E5).withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 3))],
                                ),
                                child: uploading
                                    ? const Padding(
                                        padding: EdgeInsets.all(10),
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : const Icon(Icons.add_a_photo_rounded, color: Colors.white, size: 19),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                uploading ? 'در حال آپلود' : 'افزودن عکس',
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: c.textSecondary),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        // Slim upload progress indicator bar
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: uploadedCount / 3.0,
            minHeight: 5,
            backgroundColor: c.cardBorder,
            valueColor: AlwaysStoppedAnimation<Color>(
              uploadedCount == 3 ? const Color(0xFF10B981) : const Color(0xFF4F46E5),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('وضعیت پیوست‌ها', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: c.textSecondary)),
            Text(
              '${faFormatInt(uploadedCount)} / ۳ تصویر آماده ارسال',
              style: TextStyle(
                fontFamily: 'Shabnam',
                fontSize: 9.8,
                fontWeight: FontWeight.w900,
                color: uploadedCount == 3 ? const Color(0xFF10B981) : const Color(0xFF4F46E5),
              ),
            ),
          ],
        ),
      ],
    ]);
  }

  Widget _buildStep4(KaraColors c) {
    final imgIndices = _hasImages
        ? List.generate(3, (i) => i).where((i) => _reportImageUrls[i].isNotEmpty || _reportImageBytes[i] != null).toList()
        : <int>[];
    final imgCount = imgIndices.length;
    final prCol = _priority == 'فوری'
        ? const Color(0xFFEF4444)
        : (_priority == 'مهم' ? const Color(0xFFF59E0B) : const Color(0xFF10B981));
    final descLen = _descCtrl.text.trim().length;
    final ready = descLen > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionBox(c, 'توضیحات تکمیلی گزارش', Icons.notes_rounded, [
          Row(
            children: [
              _fieldLabel(c, 'شرح کامل گزارش', required: true),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                decoration: BoxDecoration(
                  color: (ready ? const Color(0xFF10B981) : c.textSecondary).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '${faFormatInt(descLen)} کاراکتر',
                  style: TextStyle(
                    fontFamily: 'Shabnam',
                    fontSize: 9.6,
                    fontWeight: FontWeight.w800,
                    color: ready ? const Color(0xFF10B981) : c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          TextField(
            controller: _descCtrl,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, height: 1.55, color: c.textPrimary),
            decoration: _dec(c, 'تمام جزئیات، مشاهدات، ساعت دقیق و نکات مهم را بنویسید...'),
          ),
          const SizedBox(height: 9),
          // Smart quick-insert chips
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              'مشاهده حضوری',
              'مستندات تصویری پیوست شد',
              'نیاز به پیگیری فوری',
              'موقعیت دقیق روی نقشه ثبت شد',
            ].map((chip) => GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    final cur = _descCtrl.text.trim();
                    setState(() {
                      _descCtrl.text = cur.isEmpty ? chip : '$cur — $chip';
                      _descCtrl.selection = TextSelection.collapsed(offset: _descCtrl.text.length);
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: const Color(0xFF4F46E5).withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add_rounded, size: 13, color: Color(0xFF4F46E5)),
                        const SizedBox(width: 3),
                        Text(chip, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: Color(0xFF4F46E5))),
                      ],
                    ),
                  ),
                )).toList(),
          ),
        ]),

        // Executive Pre-Submit Summary Dossier Card
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF4F46E5).withValues(alpha: 0.34), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: c.isDark ? 0.24 : 0.05),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Dossier Header Strip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF312E81), Color(0xFF4F46E5)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.fact_check_rounded, color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('خلاصه هوشمند گزارش پیش از ارسال', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 12.8, fontWeight: FontWeight.w900)),
                          Text('لطفاً صحت اطلاعات را پیش از ثبت نهایی بررسی کنید', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 9.6)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: (ready ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: ready ? const Color(0xFF6EE7B7) : const Color(0xFFFCD34D)),
                      ),
                      child: Text(
                        ready ? 'آماده ثبت' : 'ناقص',
                        style: TextStyle(
                          fontFamily: 'Shabnam',
                          fontSize: 9.6,
                          fontWeight: FontWeight.w900,
                          color: ready ? const Color(0xFFD1FAE5) : const Color(0xFFFEF3C7),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Title full-width box
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.title_rounded, color: Color(0xFF4F46E5), size: 17),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('عنوان گزارش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, color: c.textSecondary)),
                                Text(
                                  _titleCtrl.text.trim().isEmpty ? '—' : _titleCtrl.text.trim(),
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900, color: c.textPrimary),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            onTap: () => setState(() => _step = 0),
                            child: const Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5))),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // 2x2 Framed Grid
                    Row(
                      children: [
                        Expanded(child: _sumTile(c, 'زمان شمسی', _timeCtrl.text.trim(), Icons.calendar_month_rounded, const Color(0xFF4F46E5))),
                        const SizedBox(width: 8),
                        Expanded(child: _sumTile(c, 'اولویت', _priority, Icons.flag_rounded, prCol)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _sumTile(c, 'موضوع / هدف', '$_topicType • $_targetType', Icons.category_rounded, const Color(0xFF0EA5E9))),
                        const SizedBox(width: 8),
                        Expanded(child: _sumTile(c, 'نوع گزارش', _reportType, Icons.description_rounded, const Color(0xFF8B5CF6))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _sumTile(
                      c,
                      'موقعیت جغرافیایی',
                      '$_province — $_city  (${_lat.toStringAsFixed(3)}, ${_lng.toStringAsFixed(3)})',
                      Icons.pin_drop_rounded,
                      const Color(0xFF10B981),
                      onEdit: () => setState(() => _step = 1),
                    ),
                    if (_hasPerson && _personNameCtrl.text.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _sumTile(c, 'فرد هدف', '${_personNameCtrl.text.trim()} ${_personGender.isNotEmpty ? '• $_personGender' : ''}', Icons.person_search_rounded, const Color(0xFF7C3AED)),
                    ],
                    if (_hasVehicle && (_vehModelCtrl.text.trim().isNotEmpty || _vehPlateCtrl.text.trim().isNotEmpty)) ...[
                      const SizedBox(height: 8),
                      _sumTile(
                        c,
                        'وسیله نقلیه و پلاک',
                        [_vehModelCtrl.text.trim(), _vehPlateCtrl.text.trim()].where((e) => e.isNotEmpty).join(' • '),
                        Icons.directions_car_rounded,
                        const Color(0xFF0284C7),
                      ),
                    ],
                    const SizedBox(height: 8),
                    // Evidence thumbnail strip
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.photo_library_rounded, size: 15, color: Color(0xFFF59E0B)),
                              const SizedBox(width: 6),
                              Text('تصاویر پیوست‌شده: ${faFormatInt(imgCount)} مورد', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: c.textPrimary)),
                              const Spacer(),
                              InkWell(
                                onTap: () => setState(() => _step = 2),
                                child: const Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5))),
                              ),
                            ],
                          ),
                          if (imgIndices.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: imgIndices.map((idx) {
                                final b = _reportImageBytes[idx];
                                final u = _reportImageUrls[idx];
                                return Container(
                                  width: 54,
                                  height: 54,
                                  margin: const EdgeInsets.only(left: 7),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFF10B981), width: 1.4),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: b != null
                                      ? Image.memory(b, fit: BoxFit.cover)
                                      : Image.network(context.read<AppProvider>().resolveMediaUrl(u), fit: BoxFit.cover),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    // PDF assurance badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.30)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.picture_as_pdf_rounded, color: Color(0xFF10B981), size: 17),
                          SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'پس از ثبت، کد پیگیری یکتا و خروجی رسمی PDF بلافاصله صادر می‌شود.',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w800, color: Color(0xFF059669)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sumTile(KaraColors c, String label, String value, IconData icon, Color accent, {VoidCallback? onEdit}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, size: 15, color: accent),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, color: c.textSecondary)),
                  Text(
                    value.trim().isEmpty ? '—' : value.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w900, color: c.textPrimary),
                  ),
                ],
              ),
            ),
            if (onEdit != null)
              InkWell(
                onTap: onEdit,
                child: const Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5))),
              ),
          ],
        ),
      );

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

  void _startEditReport(Map<String, dynamic> r) {
    final p = r['person'] is Map ? Map<String, dynamic>.from(r['person'] as Map) : <String, dynamic>{};
    final v = r['vehicle'] is Map ? Map<String, dynamic>.from(r['vehicle'] as Map) : <String, dynamic>{};
    final imgs = (r['images'] is List) ? (r['images'] as List).map((e) => '$e').where((e) => e.trim().isNotEmpty).toList() : <String>[];
    setState(() {
      _editingReportId = int.tryParse('${r['id'] ?? 0}');
      _editingCode = '${r['code'] ?? ''}';
      _titleCtrl.text = '${r['title'] ?? ''}';
      _timeCtrl.text = '${r['report_time'] ?? ''}';
      _targetType = '${r['target_type'] ?? ''}';
      _topicType = '${r['topic_type'] ?? ''}';
      _reportType = '${r['report_type'] ?? ''}';
      _priority = '${r['priority'] ?? 'عادی'}';
      _hasPerson = r['has_person'] == true;
      _personGender = '${p['gender'] ?? ''}';
      _personAge = '${p['age_range'] ?? ''}';
      _personNameCtrl.text = '${p['full_name'] ?? ''}';
      _personNationalCtrl.text = '${p['national_code'] ?? ''}';
      _personPhoneCtrl.text = '${p['phone'] ?? ''}';
      _personPhotoUrl = '${p['photo_url'] ?? ''}';
      _personPhotoBytes = null;
      _hasVehicle = r['has_vehicle'] == true;
      _vehModelCtrl.text = '${v['model'] ?? ''}';
      _vehColorCtrl.text = '${v['color'] ?? ''}';
      _vehPlateCtrl.text = '${v['plate'] ?? ''}';
      _vehPhotoUrl = '${v['photo_url'] ?? ''}';
      _vehPhotoBytes = null;
      _province = '${r['province'] ?? 'تهران'}';
      _city = '${r['city'] ?? 'تهران'}';
      _addressCtrl.text = '${r['address'] ?? ''}';
      if (r['lat'] != null) _lat = double.tryParse('${r['lat']}') ?? _lat;
      if (r['lng'] != null) _lng = double.tryParse('${r['lng']}') ?? _lng;
      _hasImages = imgs.isNotEmpty;
      for (var i = 0; i < 3; i++) {
        _reportImageUrls[i] = i < imgs.length ? imgs[i] : '';
        _reportImageBytes[i] = null;
      }
      _descCtrl.text = '${r['description'] ?? ''}';
      _step = 0;
      _tab = 0;
    });
    karaToast(context, 'گزارش $_editingCode برای ویرایش بارگذاری شد.');
  }

  Future<void> _deleteMyReport(Map<String, dynamic> r) async {
    final rid = int.tryParse('${r['id'] ?? 0}') ?? 0;
    if (rid <= 0) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('حذف گزارش اطلاعاتی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900)),
        content: Text(
          'آیا از حذف گزارش «${r['title'] ?? ''}» (${r['code'] ?? ''}) مطمئن هستید؟ این عملیات قابل بازگشت نیست.',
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
      await context.read<AppProvider>().api.delete('/api/intel-reports/$rid');
      if (!mounted) return;
      karaToast(context, 'گزارش با موفقیت حذف شد.');
      await _loadMyReports();
    } catch (e) {
      if (!mounted) return;
      karaToast(context, e is KaraApiException ? e.message : 'حذف گزارش ناموفق بود.', error: true);
    }
  }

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

    int stageIdx(String st) {
      switch (st) {
        case 'reviewing': return 1;
        case 'following': return 2;
        case 'approved':
        case 'rejected':
        case 'done': return 3;
        default: return 0;
      }
    }

    return Column(
      children: _myReports.map((r) {
        final st = '${r['status'] ?? 'queued'}';
        final sm = intelStatusMeta(st);
        final reply = '${r['admin_reply'] ?? ''}'.trim();
        final isClosed = r['closed'] == true;
        final canModify = (st == 'queued' || st == 'reviewing') && !isClosed;
        final curStage = stageIdx(st);
        final pr = '${r['priority'] ?? 'عادی'}';
        final prCol = pr == 'فوری' ? const Color(0xFFEF4444) : (pr == 'مهم' ? const Color(0xFFF59E0B) : const Color(0xFF10B981));
        final imgsCount = (r['images'] is List) ? (r['images'] as List).where((e) => '$e'.trim().isNotEmpty).length : 0;
        final veh = r['vehicle'] is Map ? r['vehicle'] as Map : const {};
        final plate = '${veh['plate'] ?? ''}'.trim();
        final desc = '${r['description'] ?? ''}'.trim();

        return Container(
          margin: const EdgeInsets.only(bottom: 13),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: sm.color.withValues(alpha: 0.36), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: c.isDark ? 0.24 : 0.045),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top colored status stripe
              Container(height: 3.5, decoration: BoxDecoration(gradient: LinearGradient(colors: [sm.color, sm.color.withValues(alpha: 0.3)]))),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header row: code + priority + status
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.cardBorder)),
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text('${r['code'] ?? ''}', style: const TextStyle(fontFamily: 'Poppins', fontSize: 10.4, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5))),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(color: prCol.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                          child: Text(pr, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w900, color: prCol)),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: sm.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: sm.color.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(sm.icon, size: 12.5, color: sm.color),
                              const SizedBox(width: 4),
                              Text(sm.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w900, color: sm.color)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text('${r['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary)),
                    const SizedBox(height: 4),
                    Text('${r['created_jalali'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                    const SizedBox(height: 10),

                    // 4-Stage Mini Tracking Progress Bar
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Row(
                        children: List.generate(4, (i) {
                          const labels = ['در صف', 'در بررسی', 'پیگیری', 'انجام شد'];
                          final done = i <= curStage;
                          final active = i == curStage;
                          return Expanded(
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    if (i > 0) Expanded(child: Container(height: 2, color: i <= curStage ? sm.color : c.cardBorder)) else const Spacer(),
                                    Container(
                                      width: active ? 11 : 8,
                                      height: active ? 11 : 8,
                                      decoration: BoxDecoration(
                                        color: done ? sm.color : c.cardBorder,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    if (i < 3) Expanded(child: Container(height: 2, color: i < curStage ? sm.color : c.cardBorder)) else const Spacer(),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  labels[i],
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    fontSize: 8.6,
                                    fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                                    color: done ? sm.color : c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),

                    if (desc.isNotEmpty) ...[
                      const SizedBox(height: 9),
                      Text(desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, height: 1.5, color: c.textSecondary)),
                    ],
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        _rptChip(c, '${r['topic_type'] ?? ''}', const Color(0xFF4F46E5), Icons.category_rounded),
                        _rptChip(c, '${r['target_type'] ?? ''}', const Color(0xFF0EA5E9), Icons.gps_fixed_rounded),
                        if ('${r['province'] ?? ''}'.isNotEmpty)
                          _rptChip(c, '${r['province']} - ${r['city'] ?? ''}', const Color(0xFF10B981), Icons.location_on_rounded),
                        if (imgsCount > 0)
                          _rptChip(c, '${faFormatInt(imgsCount)} تصویر', const Color(0xFFF59E0B), Icons.photo_library_rounded),
                        if (plate.isNotEmpty)
                          _rptChip(c, plate, const Color(0xFF334155), Icons.directions_car_rounded),
                      ],
                    ),
                    if (reply.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(13),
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
                    const SizedBox(height: 11),
                    // Smart Footer: PDF + conditional Edit/Delete (hidden automatically when done/following/closed!)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: (st == 'done' || reply.isNotEmpty) ? const Color(0xFF10B981) : const Color(0xFF4F46E5),
                              side: BorderSide(color: ((st == 'done' || reply.isNotEmpty) ? const Color(0xFF10B981) : const Color(0xFF4F46E5)).withValues(alpha: 0.48)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              minimumSize: const Size.fromHeight(42),
                            ),
                            icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                (st == 'done' || reply.isNotEmpty)
                                    ? 'دانلود PDF نهایی (با پاسخ ادمین)'
                                    : 'خروجی PDF',
                                style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900),
                              ),
                            ),
                            onPressed: () {
                              final rid = int.tryParse('${r['id'] ?? 0}') ?? 0;
                              if (rid > 0) _openPdf(rid);
                            },
                          ),
                        ),
                        if (canModify) ...[
                          const SizedBox(width: 7),
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _startEditReport(r),
                            child: Container(
                              height: 42,
                              padding: const EdgeInsets.symmetric(horizontal: 11),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0EA5E9).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.4)),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.edit_rounded, size: 16, color: Color(0xFF0EA5E9)),
                                  SizedBox(width: 4),
                                  Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w900, color: Color(0xFF0EA5E9))),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _deleteMyReport(r),
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                              ),
                              child: const Icon(Icons.delete_outline_rounded, size: 19, color: Color(0xFFEF4444)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _rptChip(KaraColors c, String text, Color col, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: col.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: col.withValues(alpha: 0.24)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11.5, color: col),
            const SizedBox(width: 4),
            Text(text, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w800, color: col)),
          ],
        ),
      );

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
                  if (_editingReportId != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0EA5E9).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.edit_note_rounded, color: Color(0xFF0EA5E9), size: 20),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'در حال ویرایش گزارش $_editingCode',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w900, color: c.textPrimary),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444), padding: const EdgeInsets.symmetric(horizontal: 8)),
                            onPressed: () => setState(_resetForm),
                            child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900)),
                          ),
                        ],
                      ),
                    ),
                  _stepperBar(c),
                  if (_step == 0) _buildStep1(c),
                  if (_step == 1) _buildStep2(c),
                  if (_step == 2) _buildStep3(c),
                  if (_step == 3) _buildStep4(c),
                  const SizedBox(height: 10),
                  // Sleek Framed Wizard Navigation Dock
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: c.cardBorder),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: c.isDark ? 0.28 : 0.055),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        if (_step > 0) ...[
                          Expanded(
                            flex: 2,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _step--);
                                },
                                child: Container(
                                  height: 50,
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: c.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: c.cardBorder, width: 1.2),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 26,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(Icons.chevron_right_rounded, color: Color(0xFF4F46E5), size: 19),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            'مرحله قبل',
                                            maxLines: 1,
                                            softWrap: false,
                                            style: TextStyle(
                                              fontFamily: 'Shabnam',
                                              fontSize: 12.2,
                                              fontWeight: FontWeight.w900,
                                              color: c.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          flex: 3,
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: _submitting
                                  ? null
                                  : () {
                                      HapticFeedback.mediumImpact();
                                      if (_step < 3) {
                                        if (!_validateStep(_step)) return;
                                        setState(() => _step++);
                                      } else {
                                        _submit();
                                      }
                                    },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                height: 50,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: _step == 3
                                        ? const [Color(0xFF059669), Color(0xFF10B981)]
                                        : const [Color(0xFF4338CA), Color(0xFF7C3AED)],
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (_step == 3 ? const Color(0xFF10B981) : const Color(0xFF4F46E5))
                                          .withValues(alpha: 0.34),
                                      blurRadius: 12,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          _step == 3
                                              ? (_submitting ? 'در حال ارسال...' : 'ثبت نهایی گزارش')
                                              : 'مرحله بعد',
                                          maxLines: 1,
                                          softWrap: false,
                                          style: const TextStyle(
                                            fontFamily: 'Shabnam',
                                            fontSize: 13.2,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.20),
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: _submitting
                                          ? const Padding(
                                              padding: EdgeInsets.all(6),
                                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                            )
                                          : Icon(
                                              _step == 3 ? Icons.send_rounded : Icons.chevron_left_rounded,
                                              color: Colors.white,
                                              size: 19,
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
              ],
            ),
    );
  }
}
