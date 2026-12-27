import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import 'iran_locations.dart';
import 'iran_osm_map.dart';
import 'stay_data.dart';

/// True 17-step Jajiga-caliber host wizard (one crisp, focused screen per step).
class StayWizardScreen extends StatefulWidget {
  const StayWizardScreen({super.key});

  @override
  State<StayWizardScreen> createState() => _StayWizardScreenState();
}

class _StayWizardScreenState extends State<StayWizardScreen> {
  int _step = 0; // 0..16 => Steps 1..17
  bool _submitting = false;
  bool _uploading = false;

  // Step 1: Real Iran OSM Map
  double _lat = 36.9022;
  double _lng = 50.6584;

  // Step 2: Address (31 provinces + cities, auto-filled from Step 1)
  String _province = 'مازندران';
  String _city = 'رامسر';
  final _neighborhoodCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  // Step 3: Photos
  final List<String> _images = [];

  // Step 4: Title & About Stay
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  // Step 5: Space, Kind, Region
  String _spaceType = kStaySpaceTypes.first;
  String _kind = 'villa';
  String _region = 'جنگلی';

  // Step 6: Capacity & Area
  int _stdGuests = 4;
  int _maxGuests = 6;
  final _landAreaCtrl = TextEditingController(text: '250');
  final _buildAreaCtrl = TextEditingController(text: '120');

  // Step 7: Sleeping Spaces
  int _bedrooms = 2;
  final List<Map<String, int>> _rooms = [
    {'single': 0, 'double': 1, 'traditional': 0, 'sofa': 0},
    {'single': 1, 'double': 0, 'traditional': 1, 'sofa': 0},
  ];
  final Map<String, int> _commonSpace = {'single': 0, 'double': 0, 'traditional': 2, 'sofa': 1};
  int _expandedRoom = -1; // -1 = common expanded, 0..n = room index
  final _sleepNoteCtrl = TextEditingController();

  // Step 8: Amenities
  final Set<String> _amenities = {'wifi', 'cooling', 'heating', 'parking'};
  final Map<String, TextEditingController> _amenityNoteCtrls = {};
  final _otherAmenitiesCtrl = TextEditingController();

  // Step 9: Hygiene
  final Set<String> _hygiene = {'تعویض ملحفه (برای هر مهمان جدید)', 'شارژ مایع دستشویی یا صابون'};
  final _otherHygieneCtrl = TextEditingController();

  // Step 10: Check-in / Check-out
  int _minNights = 1;
  String _checkInFrom = '۱۴:۰۰';
  String _checkInTo = 'نامحدود';
  String _checkOut = '۱۱ صبح';

  // Step 11: Seasonal Pricing
  final _basePriceCtrl = TextEditingController(text: '2500000');
  final _nowruzCtrl = TextEditingController(text: '4500000');
  final Map<String, Map<String, TextEditingController>> _seasonCtrls = {
    for (final s in kStaySeasons)
      s: {
        'mid': TextEditingController(text: '2500000'),
        'wknd': TextEditingController(text: '3500000'),
        'peak': TextEditingController(text: '4200000'),
      }
  };

  // Step 12: Multi-night Discounts
  int _midTermDiscount = 10;
  int _longTermDiscount = 20;

  // Step 13: Safety
  final Set<String> _safety = {'کپسول آتش‌نشانی', 'قفل ایمن درب ورودی'};

  // Step 14: Rules
  final Map<String, bool> _rules = {'pets': false, 'party': false, 'smoking': false, 'foreign': true};
  final _rulesNoteCtrl = TextEditingController();

  // Step 15: Cancel Policy
  String _cancelPolicy = 'balanced';

  // Step 16: Ownership Docs
  String _ownershipType = 'سند مالکیت';
  String _ownershipDocUrl = '';

  // Step 17: Terms
  bool _instantBook = false;
  bool _acceptTerms = false;

  static const _stepTitles = <String>[
    'نقشه و موقعیت مکانی',
    'آدرس دقیق',
    'تصاویر اقامتگاه',
    'عنوان و درباره اقامتگاه',
    'فضای اقامتگاه',
    'ظرفیت و متراژ',
    'فضای خواب',
    'امکانات',
    'اقلام بهداشتی',
    'ساعات تحویل و تخلیه',
    'اجاره‌بها و نرخ فصلی',
    'تخفیف رزرو چندروزه',
    'ایمنی اقامتگاه',
    'مقررات اقامتگاه',
    'مقررات لغو رزرو',
    'مدارک مالکیت',
    'قوانین و تأیید نهایی',
  ];

  static const _stepTips = <String>[
    'نقشه ایران را بکشید تا پین قرمز دقیقاً روی موقعیت اقامتگاه قرار گیرد. استان و شهر به‌صورت خودکار تشخیص داده می‌شوند.',
    'آدرس دقیق فقط پس از تأیید نهایی رزرو برای مهمان نمایش داده می‌شود.',
    'تصاویر افقی، روشن و باکیفیت از پذیرایی، اتاق‌ها، آشپزخانه و حیاط آپلود کنید. اولین عکس به عنوان کاور اصلی نمایش داده می‌شود.',
    'نقاط قوت، چشم‌انداز، فاصله تا جاذبه‌ها و شرایط دسترسی را شفاف بنویسید.',
    'انتخاب دقیق نوع فضا، نوع اقامتگاه و منطقه باعث نمایش هدفمند در جستجوی مهمان‌ها می‌شود.',
    'ظرفیت استاندارد و حداکثر مهمانان و متراژ زمین/بنا را دقیق وارد کنید.',
    'برای هر اتاق خواب و فضای مشترک تعداد تخت‌ها و رختخواب سنتی را مشخص کنید.',
    'امکانات موجود را تیک بزنید؛ برای هر مورد می‌توانید توضیح کوتاه اختیاری اضافه کنید.',
    'اطلاعات اقلام بهداشتی اعتماد مهمان‌ها را برای رزرو افزایش می‌دهد.',
    'با انتخاب «نامحدود» برای زمان تحویل تا، تحویل ۲۴ ساعته به‌صورت خودکار فعال می‌شود.',
    'نرخ نوروز و ۴ فصل (وسط هفته، آخر هفته و ایام پیک) را با دقت تنظیم کنید.',
    'تخفیف میان‌مدت و بلندمدت باعث افزایش رزروهای چندشبه می‌شود.',
    'موارد ایمنی موجود در اقامتگاه را انتخاب کنید.',
    'قوانین حیوان خانگی، مهمانی، دخانیات و مهمان خارجی را مشخص کنید.',
    'یکی از ۳ سیاست لغو رزرو را انتخاب کنید.',
    'تصویر مدرک مالکیت فقط برای احراز هویت مدیریت کارا محفوظ می‌ماند.',
    'پس از تأیید قوانین، اقامتگاه شما برای بررسی سریع مدیریت ارسال می‌شود.',
  ];

  @override
  void dispose() {
    _neighborhoodCtrl.dispose();
    _addressCtrl.dispose();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _landAreaCtrl.dispose();
    _buildAreaCtrl.dispose();
    _sleepNoteCtrl.dispose();
    _otherAmenitiesCtrl.dispose();
    _otherHygieneCtrl.dispose();
    _basePriceCtrl.dispose();
    _nowruzCtrl.dispose();
    _rulesNoteCtrl.dispose();
    for (final c in _amenityNoteCtrls.values) {
      c.dispose();
    }
    for (final m in _seasonCtrls.values) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    super.dispose();
  }

  TextEditingController _noteCtrl(String key) =>
      _amenityNoteCtrls.putIfAbsent(key, () => TextEditingController());

  Future<void> _pickImages({bool ownershipDoc = false}) async {
    final picker = ImagePicker();
    setState(() => _uploading = true);
    try {
      final api = context.read<AppProvider>().api;
      if (ownershipDoc) {
        final x = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1400, imageQuality: 80);
        if (x != null) {
          final res = await api.uploadFile('/api/forms/upload', 'file', x.path);
          final url = '${res['url'] ?? ''}';
          if (url.isNotEmpty && mounted) setState(() => _ownershipDocUrl = url);
        }
      } else {
        final xs = await picker.pickMultiImage(maxWidth: 1400, imageQuality: 78);
        for (final x in xs.take(15 - _images.length)) {
          final res = await api.uploadFile('/api/forms/upload', 'file', x.path);
          final url = '${res['url'] ?? ''}';
          if (url.isNotEmpty && mounted) setState(() => _images.add(url));
        }
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('آپلود تصویر با خطا مواجه شد.')),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _pickFromList({
    required String title,
    required List<String> items,
    required String selected,
    required ValueChanged<String> onSelected,
  }) async {
    final search = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final q = search.text.trim();
          final filtered = q.isEmpty ? items : items.where((e) => e.contains(q)).toList();
          return Container(
            height: MediaQuery.of(ctx).size.height * 0.72,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Column(
              children: [
                Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(99))),
                const SizedBox(height: 12),
                Text(title, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                TextField(
                  controller: search,
                  onChanged: (_) => setS(() {}),
                  decoration: InputDecoration(
                    hintText: 'جستجو...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final it = filtered[i];
                      final isSel = it == selected;
                      return ListTile(
                        title: Text(it, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: isSel ? FontWeight.w900 : FontWeight.w500, color: isSel ? const Color(0xFFD97706) : Colors.black87)),
                        trailing: isSel ? const Icon(Icons.check_circle_rounded, color: Color(0xFFD97706)) : null,
                        onTap: () {
                          onSelected(it);
                          Navigator.pop(ctx);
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

  void _openStepJumpSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.72,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        child: Column(
          children: [
            Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(99))),
            const SizedBox(height: 12),
            const Text('انتخاب مرحله ثبت اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                itemCount: _stepTitles.length,
                itemBuilder: (_, i) {
                  final sel = i == _step;
                  return ListTile(
                    leading: CircleAvatar(
                      radius: 15,
                      backgroundColor: sel ? const Color(0xFF0F172A) : (i < _step ? const Color(0xFF10B981) : const Color(0xFFFDE68A)),
                      child: Text(stayFaNum(i + 1), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w900, color: sel || i < _step ? Colors.white : const Color(0xFF0F172A))),
                    ),
                    title: Text(_stepTitles[i], style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: sel ? FontWeight.w900 : FontWeight.w600)),
                    onTap: () {
                      setState(() => _step = i);
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTip() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(backgroundColor: Color(0xFFFACC15), child: Text('؟', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.black))),
                const SizedBox(width: 10),
                Expanded(child: Text('راهنمای مرحله ${stayFaNum(_step + 1)}: ${_stepTitles[_step]}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900))),
              ],
            ),
            const SizedBox(height: 12),
            Text(_stepTips[_step], style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, height: 1.7, color: Colors.black87)),
          ],
        ),
      ),
    );
  }

  void _syncBedrooms(int target) {
    final v = target.clamp(0, 8);
    setState(() {
      _bedrooms = v;
      while (_rooms.length < v) {
        _rooms.add({'single': 0, 'double': 1, 'traditional': 0, 'sofa': 0});
      }
      while (_rooms.length > v) {
        _rooms.removeLast();
      }
    });
  }

  Future<void> _submit() async {
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لطفاً عنوان اقامتگاه را در مرحله ۴ وارد کنید.')));
      setState(() => _step = 3);
      return;
    }
    if (!_acceptTerms) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لطفاً قوانین و مقررات میزبانی کارا را تأیید کنید.')));
      return;
    }
    setState(() => _submitting = true);
    try {
      final api = context.read<AppProvider>().api;
      final basePrice = int.tryParse(_basePriceCtrl.text.replaceAll(',', '').trim()) ?? 0;
      final seasonal = <String, dynamic>{};
      for (final s in kStaySeasons) {
        seasonal[s] = {
          'mid': int.tryParse(_seasonCtrls[s]!['mid']!.text.replaceAll(',', '').trim()) ?? basePrice,
          'wknd': int.tryParse(_seasonCtrls[s]!['wknd']!.text.replaceAll(',', '').trim()) ?? basePrice,
          'peak': int.tryParse(_seasonCtrls[s]!['peak']!.text.replaceAll(',', '').trim()) ?? basePrice,
        };
      }
      final amenityNotes = <String, String>{};
      for (final k in _amenities) {
        final t = _amenityNoteCtrls[k]?.text.trim() ?? '';
        if (t.isNotEmpty) amenityNotes[k] = t;
      }
      await api.submitStay({
        'title': _titleCtrl.text.trim(),
        'kind': _kind,
        'city': _city,
        'neighborhood': _neighborhoodCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'price_per_night': basePrice,
        'max_guests': _maxGuests,
        'amenities': _amenities.toList(),
        'images': _images,
        'specs': {
          'province': _province,
          'lat': _lat,
          'lng': _lng,
          'space_type': _spaceType,
          'region': _region,
          'standard_guests': _stdGuests,
          'land_area': int.tryParse(_landAreaCtrl.text.trim()) ?? 0,
          'building_area': int.tryParse(_buildAreaCtrl.text.trim()) ?? 0,
          'bedrooms': _bedrooms,
          'sleeping_spaces': {'rooms': _rooms, 'common': _commonSpace, 'note': _sleepNoteCtrl.text.trim()},
          'amenity_notes': amenityNotes,
          'other_amenities': _otherAmenitiesCtrl.text.trim(),
          'hygiene_items': _hygiene.toList(),
          'other_hygiene': _otherHygieneCtrl.text.trim(),
          'min_nights': _minNights,
          'check_in_from': _checkInFrom,
          'check_in_to': _checkInTo,
          'check_in_24h': _checkInTo == 'نامحدود',
          'check_out_time': _checkOut,
          'nowruz_rate': int.tryParse(_nowruzCtrl.text.replaceAll(',', '').trim()) ?? basePrice,
          'seasonal_rates': seasonal,
          'discounts': {'mid_term_percent': _midTermDiscount, 'long_term_percent': _longTermDiscount},
          'safety_items': _safety.toList(),
          'rules': {..._rules, 'note': _rulesNoteCtrl.text.trim()},
          'cancel_policy': _cancelPolicy,
          'ownership_type': _ownershipType,
          'ownership_doc': _ownershipDocUrl,
          'instant_book': _instantBook,
        },
      });
      if (!mounted) return;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 28),
              SizedBox(width: 8),
              Text('ثبت موفق اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900)),
            ],
          ),
          content: const Text(
            'اقامتگاه شما با موفقیت ثبت شد و پس از بررسی سریع مدیریت کارا منتشر می‌شود.',
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, height: 1.6),
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, true);
              },
              child: const Text('متوجه شدم'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ثبت اقامتگاه انجام نشد.')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          Column(
            children: [
              // Golden-amber patterned Jajiga step header banner
              Container(
                padding: const EdgeInsets.fromLTRB(12, 42, 12, 14),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFFACC15), Color(0xFFF59E0B)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF0F172A)),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: _openStepJumpSheet,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.42),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 13,
                                    backgroundColor: const Color(0xFF0F172A),
                                    child: Text(stayFaNum(_step + 1), style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white)),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _stepTitles[_step],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                                    ),
                                  ),
                                  const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF0F172A)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: (_step + 1) / _stepTitles.length,
                        minHeight: 5,
                        backgroundColor: Colors.white.withValues(alpha: 0.45),
                        valueColor: const AlwaysStoppedAnimation(Color(0xFF0F172A)),
                      ),
                    ),
                  ],
                ),
              ),
              // Step body
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  child: ListView(
                    key: ValueKey(_step),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                    children: _buildStep(c, _step),
                  ),
                ),
              ),
            ],
          ),
          // Floating golden "?" help button
          Positioned(
            right: 16,
            bottom: 78,
            child: FloatingActionButton.small(
              heroTag: 'stay_wiz_help',
              backgroundColor: const Color(0xFFFACC15),
              foregroundColor: const Color(0xFF0F172A),
              onPressed: _showTip,
              child: const Text('؟', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: Color(0xFF475569),
            boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, -2))],
          ),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _step == 0 ? null : () => setState(() => _step--),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0F172A),
                    disabledBackgroundColor: Colors.white54,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('قبلی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _submitting
                      ? null
                      : () {
                          if (_step < _stepTitles.length - 1) {
                            setState(() => _step++);
                          } else {
                            _submit();
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _step == _stepTitles.length - 1 ? const Color(0xFF10B981) : const Color(0xFFFACC15),
                    foregroundColor: _step == _stepTitles.length - 1 ? Colors.white : const Color(0xFF0F172A),
                    elevation: 0,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _submitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(
                          _step == _stepTitles.length - 1 ? 'ثبت نهایی' : 'بعدی',
                          style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w900),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card({required Widget child, Color bg = Colors.white, Color border = const Color(0xFFE2E8F0)}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: child,
      );

  Widget _selectTile(String label, String value, IconData icon, VoidCallback onTap) => _card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFFD97706)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Color(0xFF64748B))),
                    Text(value.isEmpty ? 'انتخاب کنید' : value, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                  ],
                ),
              ),
              const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF64748B)),
            ],
          ),
        ),
      );

  Widget _textField(String label, TextEditingController ctrl, {String hint = '', int maxLines = 1, int? maxLen, TextInputType? type}) => _card(
        child: TextField(
          controller: ctrl,
          maxLines: maxLines,
          maxLength: maxLen,
          keyboardType: type,
          style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, color: Color(0xFF0F172A)),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: InputBorder.none,
            labelStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], color: Color(0xFF64748B), fontSize: 12.5),
          ),
        ),
      );

  Widget _stepperCard(String label, int val, ValueChanged<int> onChanged) => _card(
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)))),
            IconButton(onPressed: () => onChanged(val - 1), icon: const Icon(Icons.remove_circle_outline_rounded, color: Color(0xFFD97706))),
            Text(stayFaNum(val), style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900)),
            IconButton(onPressed: () => onChanged(val + 1), icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFFD97706))),
          ],
        ),
      );

  List<Widget> _buildStep(KaraColors c, int step) {
    switch (step) {
      case 0: // Step 1: Real Interactive Iran OSM Map
        return [
          _card(
            bg: const Color(0xFFFEF2F2),
            border: const Color(0xFFFECACA),
            child: const Row(
              children: [
                Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626)),
                SizedBox(width: 8),
                Expanded(
                  child: Text('لوکیشن را به دقت وارد کنید! موقعیت ثبت‌شده پس از قطعی شدن رزرو برای مهمان ارسال می‌شود.',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, height: 1.5, color: Color(0xFF991B1B))),
                ),
              ],
            ),
          ),
          IranOsmMapWidget(
            initialLat: _lat,
            initialLng: _lng,
            onLocationChanged: (loc) {
              setState(() {
                _lat = loc.lat;
                _lng = loc.lng;
                if (loc.province.isNotEmpty) _province = loc.province;
                if (loc.city.isNotEmpty) _city = loc.city;
                if (loc.neighborhood.isNotEmpty) _neighborhoodCtrl.text = loc.neighborhood;
              });
            },
          ),
        ];

      case 1: // Step 2: Province (all 31) & City + Exact Address
        final cities = iranCitiesFor(_province);
        return [
          _selectTile('استان (۳۱ استان ایران)', _province, Icons.map_outlined, () {
            _pickFromList(
              title: 'انتخاب استان',
              items: kIranProvinces,
              selected: _province,
              onSelected: (p) => setState(() {
                _province = p;
                final list = iranCitiesFor(p);
                _city = list.isNotEmpty ? list.first : '';
              }),
            );
          }),
          _selectTile('شهر', _city, Icons.location_city_rounded, () {
            _pickFromList(
              title: 'انتخاب شهر از استان $_province',
              items: cities.isEmpty ? [_city] : cities,
              selected: _city,
              onSelected: (ct) => setState(() => _city = ct),
            );
          }),
          _textField('محله / منطقه', _neighborhoodCtrl, hint: 'مثال: بلوار کازینو'),
          _textField('آدرس دقیق', _addressCtrl, hint: 'پلاک، کوچه، طبقه و توضیحات دسترسی...', maxLines: 3, maxLen: 250),
        ];

      case 2: // Step 3: Photos
        return [
          _card(
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('• حداقل ۱۰ عکس باکیفیت از پذیرایی، اتاق‌ها، آشپزخانه و حیاط آپلود کنید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, height: 1.7)),
                Text('• ترجیحاً از تصاویر افقی (Landscape) استفاده کنید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, height: 1.7)),
                Text('• از آپلود اسکرین‌شات خودداری کنید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, height: 1.7)),
              ],
            ),
          ),
          InkWell(
            onTap: _uploading ? null : () => _pickImages(),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 26),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFF59E0B), width: 1.6),
              ),
              child: Column(
                children: [
                  _uploading
                      ? const CircularProgressIndicator(color: Color(0xFFF59E0B))
                      : const Icon(Icons.add_a_photo_rounded, size: 38, color: Color(0xFFD97706)),
                  const SizedBox(height: 8),
                  const Text('انتخاب عکس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                ],
              ),
            ),
          ),
          if (_images.isNotEmpty) ...[
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8),
              itemCount: _images.length,
              itemBuilder: (_, i) => Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(borderRadius: BorderRadius.circular(12), child: CachedNetworkImage(imageUrl: _images[i], fit: BoxFit.cover)),
                  if (i == 0)
                    Positioned(
                      bottom: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFFFACC15), borderRadius: BorderRadius.circular(6)),
                        child: const Text('عکس اصلی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9, fontWeight: FontWeight.w900)),
                      ),
                    ),
                  Positioned(
                    top: 4,
                    left: 4,
                    child: InkWell(
                      onTap: () => setState(() => _images.removeAt(i)),
                      child: const CircleAvatar(radius: 10, backgroundColor: Colors.black54, child: Icon(Icons.close_rounded, size: 13, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ];

      case 3: // Step 4: Title & About
        return [
          _textField('عنوان اقامتگاه', _titleCtrl, hint: 'مثال: ویلا دوبلکس استخردار در رامسر'),
          _textField('درباره اقامتگاه', _descCtrl, hint: 'نقاط قوت، چشم‌انداز، فاصله تا ساحل/جنگل و دسترسی محلی...', maxLines: 7, maxLen: 1000),
        ];

      case 4: // Step 5: Space / Kind / Region
        return [
          _selectTile('فضای اقامتگاه', _spaceType, Icons.roofing_rounded, () => _pickFromList(title: 'فضای اقامتگاه', items: kStaySpaceTypes, selected: _spaceType, onSelected: (v) => setState(() => _spaceType = v))),
          _selectTile('نوع اقامتگاه', stayKindLabel(_kind), Icons.villa_rounded, () {
            final labels = kStayKinds.map((e) => e['label']!).toList();
            _pickFromList(
              title: 'نوع اقامتگاه',
              items: labels,
              selected: stayKindLabel(_kind),
              onSelected: (lbl) {
                final found = kStayKinds.firstWhere((e) => e['label'] == lbl, orElse: () => kStayKinds.first);
                setState(() => _kind = found['key']!);
              },
            );
          }),
          _selectTile('منطقه اقامتگاه', _region, Icons.terrain_rounded, () => _pickFromList(title: 'منطقه اقامتگاه', items: kStayRegions, selected: _region, onSelected: (v) => setState(() => _region = v))),
        ];

      case 5: // Step 6: Capacity & Area
        return [
          _stepperCard('ظرفیت استاندارد (نفر)', _stdGuests, (v) => setState(() {
            _stdGuests = v.clamp(1, 25);
            if (_maxGuests < _stdGuests) _maxGuests = _stdGuests;
          })),
          _stepperCard('حداکثر ظرفیت (نفر)', _maxGuests, (v) => setState(() => _maxGuests = v.clamp(_stdGuests, 30))),
          _textField('متراژ زمین (متر مربع)', _landAreaCtrl, type: TextInputType.number),
          _textField('متراژ زیربنا (متر مربع)', _buildAreaCtrl, type: TextInputType.number),
        ];

      case 6: // Step 7: Sleeping Spaces
        return [
          _stepperCard('تعداد اتاق خواب', _bedrooms, _syncBedrooms),
          ...List.generate(_rooms.length, (i) => _bedAccordionCard('اتاق ${stayFaNum(i + 1)}', _rooms[i], i)),
          _bedAccordionCard('فضای مشترک', _commonSpace, -1),
          _textField('توضیحات فضای خواب', _sleepNoteCtrl, maxLines: 3, maxLen: 250),
        ];

      case 7: // Step 8: Amenities
        return [
          ...kStayAmenities.map((a) {
            final k = a['key'] as String;
            final on = _amenities.contains(k);
            return _card(
              bg: on ? const Color(0xFFFFFBEB) : Colors.white,
              border: on ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
              child: Column(
                children: [
                  CheckboxListTile(
                    value: on,
                    activeColor: const Color(0xFF0F172A),
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(a['icon'] as IconData, color: on ? const Color(0xFFD97706) : Colors.black45),
                    title: Text(a['label'] as String, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700)),
                    onChanged: (v) => setState(() => v == true ? _amenities.add(k) : _amenities.remove(k)),
                  ),
                  if (on)
                    TextField(
                      controller: _noteCtrl(k),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'توضیحات اختیاری درباره ${a['label']}',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                ],
              ),
            );
          }),
          _textField('سایر امکانات', _otherAmenitiesCtrl),
        ];

      case 8: // Step 9: Hygiene
        return [
          ...kStayHygieneItems.map((h) => _card(
                child: CheckboxListTile(
                  value: _hygiene.contains(h),
                  activeColor: const Color(0xFF0F172A),
                  contentPadding: EdgeInsets.zero,
                  title: Text(h, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13)),
                  onChanged: (v) => setState(() => v == true ? _hygiene.add(h) : _hygiene.remove(h)),
                ),
              )),
          _textField('سایر موارد بهداشتی', _otherHygieneCtrl),
        ];

      case 9: // Step 10: Check-in / Check-out
        return [
          _stepperCard('حداقل مدت رزرو (شب)', _minNights, (v) => setState(() => _minNights = v.clamp(1, 14))),
          _card(
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _checkInFrom,
                    decoration: const InputDecoration(labelText: 'زمان تحویل از', border: InputBorder.none),
                    items: kStayCheckInTimes.skip(1).map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                    onChanged: (v) => setState(() => _checkInFrom = v ?? _checkInFrom),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _checkInTo,
                    decoration: const InputDecoration(labelText: 'تا', border: InputBorder.none),
                    items: kStayCheckInTimes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                    onChanged: (v) => setState(() => _checkInTo = v ?? _checkInTo),
                  ),
                ),
              ],
            ),
          ),
          if (_checkInTo == 'نامحدود')
            _card(
              bg: const Color(0xFFE0F2FE),
              border: const Color(0xFF7DD3FC),
              child: const Row(
                children: [
                  Icon(Icons.info_rounded, color: Color(0xFF0284C7)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('تحویل ۲۴ ساعته فعال شد. مهمانان می‌توانند حتی در رزرو شبانگاهی (نیمه‌شب تا ۴ صبح) مراجعه کنند.',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, height: 1.6, color: Color(0xFF0369A1))),
                  ),
                ],
              ),
            ).animate().fadeIn(),
          _card(
            child: DropdownButtonFormField<String>(
              value: _checkOut,
              decoration: const InputDecoration(labelText: 'زمان تخلیه', border: InputBorder.none),
              items: kStayCheckOutTimes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) => setState(() => _checkOut = v ?? _checkOut),
            ),
          ),
        ];

      case 10: // Step 11: Seasonal Pricing
        return [
          _card(
            bg: const Color(0xFFFFFBEB),
            border: const Color(0xFFF59E0B),
            child: TextField(
              controller: _nowruzCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'نرخ ایام نوروز (تومان)', border: InputBorder.none),
            ),
          ),
          _textField('نرخ پایه هر شب (تومان)', _basePriceCtrl, type: TextInputType.number),
          ...kStaySeasons.asMap().entries.map((e) {
            final s = e.value;
            return _card(
              child: ExpansionTile(
                initiallyExpanded: e.key == 0,
                tilePadding: EdgeInsets.zero,
                title: Text('نرخ فصل $s', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900)),
                children: [
                  TextField(controller: _seasonCtrls[s]!['mid'], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'وسط هفته (تومان)')),
                  TextField(controller: _seasonCtrls[s]!['wknd'], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'آخر هفته و تعطیلات عادی (تومان)')),
                  TextField(controller: _seasonCtrls[s]!['peak'], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ایام پیک (تومان)')),
                ],
              ),
            );
          }),
        ];

      case 11: // Step 12: Multi-night Discounts
        return [
          _stepperCard('تخفیف میان‌مدت (بیش از ۳ شب - درصد)', _midTermDiscount, (v) => setState(() => _midTermDiscount = v.clamp(0, 60))),
          _stepperCard('تخفیف بلندمدت (بیش از ۷ شب - درصد)', _longTermDiscount, (v) => setState(() => _longTermDiscount = v.clamp(0, 70))),
        ];

      case 12: // Step 13: Safety
        return [
          ...kStaySafetyItems.map((s) => _card(
                child: CheckboxListTile(
                  value: _safety.contains(s),
                  activeColor: const Color(0xFF0F172A),
                  contentPadding: EdgeInsets.zero,
                  title: Text(s, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13)),
                  onChanged: (v) => setState(() => v == true ? _safety.add(s) : _safety.remove(s)),
                ),
              )),
        ];

      case 13: // Step 14: Rules
        return [
          _ruleCard('ورود حیوان خانگی مجاز است', 'pets'),
          _ruleCard('برگزاری مهمانی و مراسم مجاز است', 'party'),
          _ruleCard('استعمال دخانیات مجاز است', 'smoking'),
          _ruleCard('پذیرش مهمان خارجی مجاز است', 'foreign'),
          _textField('توضیحات تکمیلی مقررات', _rulesNoteCtrl, maxLines: 3),
        ];

      case 14: // Step 15: Cancel Policy
        return [
          ...kStayCancelPolicies.map((p) {
            final sel = _cancelPolicy == p['key'];
            return _card(
              bg: sel ? const Color(0xFFFFFBEB) : Colors.white,
              border: sel ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
              child: InkWell(
                onTap: () => setState(() => _cancelPolicy = p['key']!),
                child: Row(
                  children: [
                    Icon(sel ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: sel ? const Color(0xFFD97706) : Colors.black38),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('سیاست ${p['label']}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900)),
                          Text(p['desc']!, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, color: Color(0xFF475569))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ];

      case 15: // Step 16: Ownership Docs
        return [
          _card(
            child: DropdownButtonFormField<String>(
              value: _ownershipType,
              decoration: const InputDecoration(labelText: 'نوع مدرک مالکیت', border: InputBorder.none),
              items: const ['سند مالکیت', 'قولنامه معتبر', 'اجاره‌نامه با حق واگذاری', 'وکالت‌نامه']
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) => setState(() => _ownershipType = v ?? _ownershipType),
            ),
          ),
          _card(
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _uploading ? null : () => _pickImages(ownershipDoc: true),
                icon: const Icon(Icons.upload_file_rounded),
                label: Text(_ownershipDocUrl.isEmpty ? 'انتخاب تصویر مدرک مالکیت' : 'مدرک آپلود شد (تغییر تصویر)'),
              ),
            ),
          ),
        ];

      default: // Step 17: Terms & Final Submit
        return [
          _card(
            child: SwitchListTile(
              value: _instantBook,
              activeColor: const Color(0xFF10B981),
              contentPadding: EdgeInsets.zero,
              title: const Text('فعال‌سازی رزرو فوری', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800)),
              subtitle: const Text('مهمان بدون انتظار برای تأیید شما رزرو کند.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5)),
              onChanged: (v) => setState(() => _instantBook = v),
            ),
          ),
          _card(
            bg: const Color(0xFFF0FDF4),
            border: const Color(0xFFBBF7D0),
            child: CheckboxListTile(
              value: _acceptTerms,
              activeColor: const Color(0xFF10B981),
              contentPadding: EdgeInsets.zero,
              title: const Text('قوانین و مقررات میزبانی کارا را مطالعه کرده و می‌پذیرم.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800)),
              onChanged: (v) => setState(() => _acceptTerms = v == true),
            ),
          ),
        ];
    }
  }

  Widget _bedAccordionCard(String title, Map<String, int> data, int idx) {
    final total = data.values.fold<int>(0, (s, v) => s + v);
    final expanded = _expandedRoom == idx;
    const labels = {'single': 'تخت یک نفره', 'double': 'تخت دو نفره', 'traditional': 'رختخواب سنتی', 'sofa': 'مبل تخت‌خواب‌شو'};
    return _card(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900)),
                    Text(total == 0 ? 'تخت خواب ندارد' : '${stayFaNum(total)} مورد تخت / رختخواب', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: expanded ? const Color(0xFFE2E8F0) : const Color(0xFFFACC15),
                  foregroundColor: const Color(0xFF0F172A),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => setState(() => _expandedRoom = expanded ? -99 : idx),
                child: Text(expanded ? 'بستن' : 'افزودن تخت', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          if (expanded) ...[
            const Divider(height: 18),
            ...labels.entries.map((e) => Row(
                  children: [
                    Expanded(child: Text(e.value, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13))),
                    IconButton(onPressed: () => setState(() => data[e.key] = ((data[e.key] ?? 0) - 1).clamp(0, 12)), icon: const Icon(Icons.remove_circle_outline_rounded)),
                    Text(stayFaNum(data[e.key] ?? 0), style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w900)),
                    IconButton(onPressed: () => setState(() => data[e.key] = ((data[e.key] ?? 0) + 1).clamp(0, 12)), icon: const Icon(Icons.add_circle_outline_rounded)),
                  ],
                )),
          ],
        ],
      ),
    );
  }

  Widget _ruleCard(String label, String key) => _card(
        child: SwitchListTile(
          value: _rules[key] ?? false,
          activeColor: const Color(0xFF10B981),
          contentPadding: EdgeInsets.zero,
          title: Text(label, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700)),
          onChanged: (v) => setState(() => _rules[key] = v),
        ),
      );
}
