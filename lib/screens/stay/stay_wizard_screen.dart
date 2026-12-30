import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import 'iran_locations.dart';
import 'iran_osm_map.dart';
import 'stay_data.dart';

/// True 17-step Jajiga-caliber host wizard (one crisp, focused screen per step).
class StayWizardScreen extends StatefulWidget {
  final Map<String, dynamic>? existingStay;
  final bool isAdminEdit;

  const StayWizardScreen({
    super.key,
    this.existingStay,
    this.isAdminEdit = false,
  });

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
  final Map<String, Uint8List> _imageBytes = {};

  String _resolveImgUrl(String raw) {
    final u = raw.trim();
    if (u.isEmpty) return '';
    if (u.startsWith('http://') || u.startsWith('https://') || u.startsWith('data:')) return u;
    final base = context.read<AppProvider>().api.baseUrl.replaceAll(RegExp(r'/+$'), '');
    return u.startsWith('/') ? '$base$u' : '$base/$u';
  }

  // Step 4: Title & About Stay
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  // Step 5: Space, Kind, Region
  String _spaceType = '';
  String _kind = '';
  String _region = '';

  // Step 6: Capacity & Area
  int _stdGuests = 1;
  int _maxGuests = 1;
  final _landAreaCtrl = TextEditingController();
  final _buildAreaCtrl = TextEditingController();

  // Step 7: Sleeping Spaces
  int _bedrooms = 0;
  final List<Map<String, int>> _rooms = [];
  final Map<String, int> _commonSpace = {'single': 0, 'double': 0, 'traditional': 0, 'sofa': 0};
  int _expandedRoom = -99; // all collapsed initially
  final _sleepNoteCtrl = TextEditingController();

  // Step 8: Amenities
  final Set<String> _amenities = {};
  final Map<String, TextEditingController> _amenityNoteCtrls = {};
  final _otherAmenitiesCtrl = TextEditingController();

  // Step 9: Hygiene
  final Set<String> _hygiene = {};
  final _otherHygieneCtrl = TextEditingController();

  // Step 10: Check-in / Check-out
  int _minNights = 1;
  String _checkInFrom = '۱۴:۰۰';
  String _checkInTo = 'نامحدود';
  String _checkOut = '۱۱ صبح';

  // Step 11: Seasonal Pricing
  final _basePriceCtrl = TextEditingController();
  final _nowruzCtrl = TextEditingController();
  final Map<String, Map<String, TextEditingController>> _seasonCtrls = {
    for (final s in kStaySeasons)
      s: {
        'mid': TextEditingController(),
        'wknd': TextEditingController(),
        'peak': TextEditingController(),
      }
  };

  // Step 12: Multi-night Discounts
  int _midTermDiscount = 0;
  int _longTermDiscount = 0;

  // Step 13: Safety
  final Set<String> _safety = {};

  // Step 14: Rules
  final Map<String, bool> _rules = {'pets': false, 'party': false, 'smoking': false, 'foreign': false};
  final _rulesNoteCtrl = TextEditingController();

  // Step 15: Cancel Policy
  String _cancelPolicy = '';

  // Step 16: Ownership Docs
  String _ownershipType = '';
  String _ownershipDocUrl = '';

  // Step 17: Terms
  bool _instantBook = false;
  bool _acceptTerms = false;
  bool _termsScrolledToEnd = false;
  final _termsScrollCtrl = ScrollController();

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
  void initState() {
    super.initState();
    _termsScrollCtrl.addListener(_onTermsScroll);
    final ex = widget.existingStay;
    if (ex != null) {
      final specs = (ex['specs'] is Map) ? Map<String, dynamic>.from(ex['specs'] as Map) : <String, dynamic>{};
      _titleCtrl.text = '${ex['title'] ?? ''}';
      _descCtrl.text = '${ex['description'] ?? ''}';
      _city = '${ex['city'] ?? _city}'.trim();
      _province = '${specs['province'] ?? ex['province'] ?? _province}'.trim();
      _neighborhoodCtrl.text = '${ex['neighborhood'] ?? ''}';
      _addressCtrl.text = '${ex['address'] ?? ''}';
      _lat = double.tryParse('${specs['lat'] ?? ex['lat'] ?? ''}') ?? _lat;
      _lng = double.tryParse('${specs['lng'] ?? ex['lng'] ?? ''}') ?? _lng;
      if (ex['images'] is List) {
        _images.addAll((ex['images'] as List).map((e) => '$e').where((e) => e.isNotEmpty));
      }
      _spaceType = '${specs['space_type'] ?? ex['space_type'] ?? ''}';
      _kind = '${ex['kind'] ?? ''}';
      _region = '${specs['region'] ?? ex['region'] ?? ''}';
      _stdGuests = int.tryParse('${specs['standard_guests'] ?? ex['standard_guests'] ?? 1}') ?? 1;
      _maxGuests = int.tryParse('${ex['max_guests'] ?? _stdGuests}') ?? _stdGuests;
      final land = int.tryParse('${specs['land_area'] ?? ex['land_area'] ?? 0}') ?? 0;
      final build = int.tryParse('${specs['building_area'] ?? specs['area_sqm'] ?? ex['building_area'] ?? 0}') ?? 0;
      if (land > 0) _landAreaCtrl.text = '$land';
      if (build > 0) _buildAreaCtrl.text = '$build';
      _bedrooms = (int.tryParse('${specs['bedrooms'] ?? ex['bedrooms'] ?? 0}') ?? 0).clamp(0, 8);
      _rooms.clear();
      final sleep = specs['sleeping_spaces'];
      if (sleep is Map) {
        final rawRooms = sleep['rooms'];
        if (rawRooms is List) {
          for (final rr in rawRooms) {
            if (rr is Map) {
              _rooms.add({
                'single': int.tryParse('${rr['single'] ?? 0}') ?? 0,
                'double': int.tryParse('${rr['double'] ?? 0}') ?? 0,
                'traditional': int.tryParse('${rr['traditional'] ?? 0}') ?? 0,
                'sofa': int.tryParse('${rr['sofa'] ?? 0}') ?? 0,
              });
            }
          }
        }
        final rawCommon = sleep['common'];
        if (rawCommon is Map) {
          _commonSpace['single'] = int.tryParse('${rawCommon['single'] ?? 0}') ?? 0;
          _commonSpace['double'] = int.tryParse('${rawCommon['double'] ?? 0}') ?? 0;
          _commonSpace['traditional'] = int.tryParse('${rawCommon['traditional'] ?? 0}') ?? 0;
          _commonSpace['sofa'] = int.tryParse('${rawCommon['sofa'] ?? 0}') ?? 0;
        }
        _sleepNoteCtrl.text = '${sleep['note'] ?? ''}';
      }
      while (_rooms.length < _bedrooms) {
        _rooms.add({'single': 0, 'double': 1, 'traditional': 0, 'sofa': 0});
      }
      if (ex['amenities'] is List) {
        _amenities.addAll((ex['amenities'] as List).map((e) => '$e').where((e) => e.isNotEmpty));
      }
      if (specs['amenity_notes'] is Map) {
        (specs['amenity_notes'] as Map).forEach((k, v) {
          if ('$v'.trim().isNotEmpty) _noteCtrl('$k').text = '$v';
        });
      }
      _otherAmenitiesCtrl.text = '${specs['other_amenities'] ?? ''}';
      if (specs['hygiene_items'] is List) {
        _hygiene.addAll((specs['hygiene_items'] as List).map((e) => '$e').where((e) => e.isNotEmpty));
      }
      _otherHygieneCtrl.text = '${specs['other_hygiene'] ?? ''}';
      _minNights = (int.tryParse('${specs['min_nights'] ?? 1}') ?? 1).clamp(1, 14);
      _checkInFrom = '${specs['check_in_from'] ?? _checkInFrom}';
      _checkInTo = '${specs['check_in_to'] ?? _checkInTo}';
      _checkOut = '${specs['check_out_time'] ?? _checkOut}';
      final bp = int.tryParse('${ex['price_per_night'] ?? 0}') ?? 0;
      if (bp > 0) _basePriceCtrl.text = stayToman(bp).replaceAll(' تومان', '');
      final nw = int.tryParse('${specs['nowruz_rate'] ?? 0}') ?? 0;
      if (nw > 0) _nowruzCtrl.text = stayToman(nw).replaceAll(' تومان', '');
      if (specs['seasonal_rates'] is Map) {
        final sr = specs['seasonal_rates'] as Map;
        for (final s in kStaySeasons) {
          final m = sr[s];
          if (m is Map) {
            for (final k in const ['mid', 'wknd', 'peak']) {
              final val = int.tryParse('${m[k] ?? 0}') ?? 0;
              if (val > 0) _seasonCtrls[s]![k]!.text = stayToman(val).replaceAll(' تومان', '');
            }
          }
        }
      }
      if (specs['discounts'] is Map) {
        _midTermDiscount = (int.tryParse('${specs['discounts']['mid_term_percent'] ?? 0}') ?? 0).clamp(0, 60);
        _longTermDiscount = (int.tryParse('${specs['discounts']['long_term_percent'] ?? 0}') ?? 0).clamp(0, 70);
      }
      if (specs['safety_items'] is List) {
        _safety.addAll((specs['safety_items'] as List).map((e) => '$e').where((e) => e.isNotEmpty));
      }
      if (specs['rules'] is Map) {
        final r = specs['rules'] as Map;
        for (final k in const ['pets', 'party', 'smoking', 'foreign']) {
          _rules[k] = r[k] == true;
        }
        _rulesNoteCtrl.text = '${r['note'] ?? ''}';
      }
      _cancelPolicy = '${specs['cancel_policy'] ?? ex['cancel_policy'] ?? ''}';
      _ownershipType = '${specs['ownership_type'] ?? ''}';
      _ownershipDocUrl = '${specs['ownership_doc'] ?? ''}';
      _instantBook = specs['instant_book'] == true || ex['instant_book'] == true;
      // When editing an existing stay, allow saving directly without forcing re-scroll
      _termsScrolledToEnd = true;
      _acceptTerms = true;
    }
  }

  void _onTermsScroll() {
    if (_termsScrolledToEnd || !_termsScrollCtrl.hasClients) return;
    if (_termsScrollCtrl.offset >= _termsScrollCtrl.position.maxScrollExtent - 16) {
      setState(() => _termsScrolledToEnd = true);
    }
  }

  @override
  void dispose() {
    _termsScrollCtrl.removeListener(_onTermsScroll);
    _termsScrollCtrl.dispose();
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
          final bytes = await x.readAsBytes();
          final fname = x.name.isNotEmpty ? x.name : 'doc.jpg';
          final res = await api.uploadBytes('/api/forms/upload', 'file', bytes, filename: fname);
          final rawUrl = '${res['url'] ?? ''}'.trim();
          if (rawUrl.isNotEmpty && mounted) {
            final fullUrl = _resolveImgUrl(rawUrl);
            setState(() {
              _ownershipDocUrl = fullUrl;
              _imageBytes[fullUrl] = bytes;
            });
          }
        }
      } else {
        final xs = await picker.pickMultiImage(maxWidth: 1400, imageQuality: 78);
        for (final x in xs.take(15 - _images.length)) {
          final bytes = await x.readAsBytes();
          final fname = x.name.isNotEmpty ? x.name : 'stay.jpg';
          final res = await api.uploadBytes('/api/forms/upload', 'file', bytes, filename: fname);
          final rawUrl = '${res['url'] ?? ''}'.trim();
          if (rawUrl.isNotEmpty && mounted) {
            final fullUrl = _resolveImgUrl(rawUrl);
            setState(() {
              _images.add(fullUrl);
              _imageBytes[fullUrl] = bytes;
            });
          }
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
                    physics: const BouncingScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final it = filtered[i];
                      final isSel = it == selected;
                      return GestureDetector(
                        onTap: () {
                          onSelected(it);
                          Navigator.pop(ctx);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          decoration: BoxDecoration(
                            color: isSel ? const Color(0xFFFFFBEB) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSel ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                              width: isSel ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  it,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontFamilyFallback: const ['Shabnam'],
                                    fontSize: 13.5,
                                    fontWeight: isSel ? FontWeight.w900 : FontWeight.w600,
                                    color: isSel ? const Color(0xFFB45309) : const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              if (isSel)
                                const Icon(Icons.check_circle_rounded, color: Color(0xFFF59E0B), size: 20)
                              else
                                const Icon(Icons.radio_button_unchecked_rounded, color: Color(0xFFCBD5E1), size: 19),
                            ],
                          ),
                        ),
                      ).animate(delay: (i * 22).clamp(0, 260).ms).fadeIn(duration: 180.ms).slideY(begin: 0.08, end: 0);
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
      final basePrice = _parseFaInt(_basePriceCtrl.text);
      final seasonal = <String, dynamic>{};
      for (final s in kStaySeasons) {
        seasonal[s] = {
          'mid': _parseFaInt(_seasonCtrls[s]!['mid']!.text, fallback: basePrice),
          'wknd': _parseFaInt(_seasonCtrls[s]!['wknd']!.text, fallback: basePrice),
          'peak': _parseFaInt(_seasonCtrls[s]!['peak']!.text, fallback: basePrice),
        };
      }
      final amenityNotes = <String, String>{};
      for (final k in _amenities) {
        final t = _amenityNoteCtrls[k]?.text.trim() ?? '';
        if (t.isNotEmpty) amenityNotes[k] = t;
      }
      final payload = {
        if (widget.existingStay != null && widget.existingStay!['id'] != null)
          'id': int.tryParse('${widget.existingStay!['id']}'),
        'title': _titleCtrl.text.trim(),
        'kind': _kind.isEmpty ? 'villa' : _kind,
        'city': _city,
        'neighborhood': _neighborhoodCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'price_per_night': basePrice,
        'max_guests': _maxGuests,
        'amenities': _amenities.toList(),
        'images': _images,
        if (widget.isAdminEdit) 'active': '${widget.existingStay?['status'] ?? 'active'}' == 'active',
        if (widget.isAdminEdit) 'featured': widget.existingStay?['featured'] == true,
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
          'nowruz_rate': _parseFaInt(_nowruzCtrl.text, fallback: basePrice),
          'seasonal_rates': seasonal,
          'discounts': {'mid_term_percent': _midTermDiscount, 'long_term_percent': _longTermDiscount},
          'safety_items': _safety.toList(),
          'rules': {..._rules, 'note': _rulesNoteCtrl.text.trim()},
          'cancel_policy': _cancelPolicy.isEmpty ? 'balanced' : _cancelPolicy,
          'ownership_type': _ownershipType,
          'ownership_doc': _ownershipDocUrl,
          'instant_book': _instantBook,
        },
      };
      if (widget.isAdminEdit) {
        await api.post('/api/admin/stays', payload);
      } else {
        await api.submitStay(payload);
      }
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
    } on KaraApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message.isNotEmpty ? e.message : 'ثبت اقامتگاه انجام نشد.')),
      );
    } catch (e) {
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
                          final missing = _validateStep(_step);
                          if (missing.isNotEmpty) {
                            _showMissingFieldsAlert(missing);
                            return;
                          }
                          if (_step < _stepTitles.length - 1) {
                            setState(() => _step++);
                          } else {
                            _submit();
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _step == _stepTitles.length - 1
                        ? (_acceptTerms ? const Color(0xFF10B981) : const Color(0xFF94A3B8))
                        : const Color(0xFFFACC15),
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

  List<String> _validateStep(int step) {
    final missing = <String>[];
    int parseNum(String s) {
      const fa = '۰۱۲۳۴۵۶۷۸۹';
      const ar = '٠١٢٣٤٥٦٧٨٩';
      final buf = StringBuffer();
      for (final ch in s.split('')) {
        final fi = fa.indexOf(ch);
        final ai = ar.indexOf(ch);
        if (fi >= 0) {
          buf.write(fi);
        } else if (ai >= 0) {
          buf.write(ai);
        } else if (RegExp(r'[0-9]').hasMatch(ch)) {
          buf.write(ch);
        }
      }
      return int.tryParse(buf.toString()) ?? 0;
    }

    switch (step) {
      case 1: // Address
        if (_province.trim().isEmpty) missing.add('انتخاب استان');
        if (_city.trim().isEmpty) missing.add('انتخاب شهر');
        if (_neighborhoodCtrl.text.trim().isEmpty) missing.add('وارد کردن محله / منطقه');
        if (_addressCtrl.text.trim().length < 5) missing.add('وارد کردن آدرس دقیق (حداقل ۵ کاراکتر)');
        break;
      case 2: // Photos
        if (_images.isEmpty) missing.add('آپلود حداقل ۱ تصویر از اقامتگاه');
        break;
      case 3: // Title & About
        if (_titleCtrl.text.trim().length < 3) missing.add('عنوان اقامتگاه (حداقل ۳ کاراکتر)');
        if (_descCtrl.text.trim().length < 10) missing.add('توضیحات اقامتگاه (حداقل ۱۰ کاراکتر)');
        break;
      case 4: // Space / Kind / Region
        if (_spaceType.trim().isEmpty) missing.add('انتخاب نوع فضا (دربست، نیمه‌دربست...)');
        if (_kind.trim().isEmpty) missing.add('انتخاب نوع اقامتگاه (ویلا، آپارتمان...)');
        if (_region.trim().isEmpty) missing.add('انتخاب منطقه / بافت');
        break;
      case 5: // Capacity & Area
        if (parseNum(_buildAreaCtrl.text) <= 0) missing.add('وارد کردن متراژ زیربنا (متر مربع)');
        if (_stdGuests < 1) missing.add('تعیین ظرفیت استاندارد مهمان');
        if (_maxGuests < _stdGuests) missing.add('حداکثر ظرفیت نباید کمتر از ظرفیت استاندارد باشد');
        break;
      case 10: // Seasonal Pricing
        if (parseNum(_basePriceCtrl.text) <= 0) missing.add('وارد کردن نرخ پایه شبانه اقامتگاه (تومان)');
        break;
      case 14: // Cancel Policy
        if (_cancelPolicy.trim().isEmpty) missing.add('انتخاب مقررات لغو رزرو');
        break;
      case 15: // Ownership Docs (image upload stays optional per user request)
        if (_ownershipType.trim().isEmpty) missing.add('انتخاب نوع مدرک مالکیت');
        break;
      case 16: // Final terms
        if (!_termsScrolledToEnd) missing.add('اسکرول و مطالعه کامل قوانین تا انتها');
        if (!_acceptTerms) missing.add('تأیید و پذیرش قوانین میزبانی کارا');
        break;
    }
    return missing;
  }

  Future<void> _showMissingFieldsAlert(List<String> missing) async {
    HapticFeedback.heavyImpact();
    final stepTitle = _stepTitles[_step.clamp(0, _stepTitles.length - 1)];
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'stay_validation',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (ctx, _, __) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 326,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.6), width: 1.5),
                boxShadow: [
                  BoxShadow(color: const Color(0xFFF59E0B).withValues(alpha: 0.28), blurRadius: 28, offset: const Offset(0, 10)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFEF4444)]),
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: const Color(0xFFF59E0B).withValues(alpha: 0.45), blurRadius: 16)],
                      ),
                      child: const Icon(Icons.edit_note_rounded, color: Colors.white, size: 32),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'تکمیل اطلاعات الزامی است',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'برای رفتن به مرحله بعد از «$stepTitle»، موارد زیر را تکمیل کنید:',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.72), fontSize: 11.2, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < missing.length; i++) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                margin: const EdgeInsets.only(top: 2),
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(Icons.priority_high_rounded, size: 12, color: Color(0xFFFBBF24)),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  missing[i],
                                  style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.8, fontWeight: FontWeight.w700, height: 1.4),
                                ),
                              ),
                            ],
                          ),
                          if (i < missing.length - 1)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFACC15),
                      foregroundColor: const Color(0xFF0F172A),
                      elevation: 0,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                    child: const Text('متوجه شدم، تکمیل می‌کنم', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(scale: Tween<double>(begin: 0.86, end: 1.0).animate(curved), child: child),
        );
      },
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
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.lock_outline_rounded, color: Color(0xFF34D399), size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_province.isEmpty ? 'استان' : _province}  ·  ${_city.isEmpty ? 'شهر' : _city}',
                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'آدرس دقیق فقط پس از تأیید نهایی رزرو برای مهمان ارسال می‌شود.',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _selectTile('استان', _province, Icons.map_outlined, () {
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
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('محله / منطقه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
                const SizedBox(height: 8),
                TextField(
                  controller: _neighborhoodCtrl,
                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, color: Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'مثال: بلوار کازینو / منطقه ۵',
                    hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.5)),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('آدرس دقیق', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
                const SizedBox(height: 8),
                TextField(
                  controller: _addressCtrl,
                  maxLines: 3,
                  maxLength: 250,
                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, height: 1.55, color: Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'پلاک، کوچه، طبقه و توضیحات دقیق دسترسی...',
                    hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.5)),
                  ),
                ),
              ],
            ),
          ),
        ];

      case 2: // Step 3: Photos
        final imgRatio = (_images.length / 10.0).clamp(0.0, 1.0);
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.photo_library_rounded, color: Color(0xFFFACC15), size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('گالری تصاویر اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                    Text('${stayFaNum(_images.length)} از ۱۰', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFFFACC15))),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: imgRatio),
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(Color(0xFFFACC15)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _card(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                (Icons.crop_landscape_rounded, 'تصاویر افقی'),
                (Icons.wb_sunny_outlined, 'نور مناسب'),
                (Icons.no_photography_outlined, 'بدون اسکرین‌شات'),
                (Icons.star_outline_rounded, 'عکس اول = کاور اصلی'),
              ].map((t) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(t.$1, size: 15, color: const Color(0xFFD97706)),
                        const SizedBox(width: 5),
                        Text(t.$2, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                      ],
                    ),
                  )).toList(),
            ),
          ),
          InkWell(
            onTap: _uploading ? null : () => _pickImages(),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 28),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFFFBEB), Colors.white], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFF59E0B), width: 1.6),
                boxShadow: [BoxShadow(color: const Color(0xFFF59E0B).withValues(alpha: 0.12), blurRadius: 14, offset: const Offset(0, 4))],
              ),
              child: Column(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: _uploading
                        ? const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: Color(0xFFF59E0B), strokeWidth: 2.5))
                        : const Icon(Icons.add_a_photo_rounded, size: 30, color: Color(0xFFD97706))
                            .animate(onPlay: (c) => c.repeat(reverse: true))
                            .scale(begin: const Offset(0.94, 0.94), end: const Offset(1.08, 1.08), duration: 1500.ms, curve: Curves.easeInOut),
                  ),
                  const SizedBox(height: 10),
                  const Text('انتخاب عکس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                  const SizedBox(height: 3),
                  const Text('می‌توانید چند عکس را همزمان انتخاب کنید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Color(0xFF64748B))),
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
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      color: const Color(0xFFF1F5F9),
                      child: _imageBytes.containsKey(_images[i])
                          ? Image.memory(_imageBytes[_images[i]]!, fit: BoxFit.cover)
                          : Image.network(
                              _resolveImgUrl(_images[i]),
                              fit: BoxFit.cover,
                              loadingBuilder: (_, child, prog) => prog == null
                                  ? child
                                  : const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFF59E0B)))),
                              errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_rounded, color: Color(0xFF94A3B8), size: 28)),
                            ),
                    ),
                  ),
                  if (i == 0)
                    Positioned(
                      bottom: 5,
                      right: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFFFACC15), borderRadius: BorderRadius.circular(7)),
                        child: const Text('عکس اصلی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9, fontWeight: FontWeight.w900)),
                      ),
                    ),
                  Positioned(
                    top: 5,
                    left: 5,
                    child: InkWell(
                      onTap: () => setState(() => _images.removeAt(i)),
                      child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close_rounded, size: 13, color: Colors.white)),
                    ),
                  ),
                ],
              ).animate().fadeIn(duration: 200.ms).scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1)),
            ),
          ],
        ];

      case 3: // Step 4: Title & About
        final titleLen = _titleCtrl.text.trim().length;
        final descLen = _descCtrl.text.trim().length;
        final score = ((titleLen >= 8 ? 0.4 : (titleLen / 20.0)) + (descLen >= 80 ? 0.6 : (descLen / 133.0))).clamp(0.0, 1.0);
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.edit_note_rounded, color: Color(0xFFFACC15), size: 22),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('معرفی حرفه‌ای اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                    Text('${stayFaNum((score * 100).round())}٪', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFFFACC15))),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: score),
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(Color(0xFFFACC15)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('عنوان اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
                const SizedBox(height: 8),
                TextField(
                  controller: _titleCtrl,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'مثال: ویلا دوبلکس استخردار در رامسر',
                    hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.5)),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ['استخردار', 'جنگلی', 'ساحلی', 'دوبلکس', 'جکوزی‌دار', 'لوکس'].map((tag) {
                    return GestureDetector(
                      onTap: () {
                        final cur = _titleCtrl.text.trim();
                        if (!cur.contains(tag)) {
                          _titleCtrl.text = cur.isEmpty ? tag : '$cur $tag';
                          _titleCtrl.selection = TextSelection.collapsed(offset: _titleCtrl.text.length);
                          setState(() {});
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: const Color(0xFFFCD34D)),
                        ),
                        child: Text('+ $tag', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFB45309))),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('درباره اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
                const SizedBox(height: 4),
                const Text('نقاط قوت، چشم‌انداز، فاصله تا ساحل/جنگل و دسترسی محلی را بنویسید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF64748B))),
                const SizedBox(height: 8),
                TextField(
                  controller: _descCtrl,
                  onChanged: (_) => setState(() {}),
                  maxLines: 7,
                  maxLength: 1000,
                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, height: 1.6, color: Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'اقامتگاه در منطقه‌ای دنج و خوش‌آب‌وهوا قرار دارد...',
                    hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.5)),
                  ),
                ),
              ],
            ),
          ),
        ];

      case 4: // Step 5: Space / Kind / Region
        final kindLabel = _kind.isEmpty ? '' : stayKindLabel(_kind);
        final summaryParts = [
          if (_spaceType.isNotEmpty) _spaceType,
          if (kindLabel.isNotEmpty) kindLabel,
          if (_region.isNotEmpty) _region,
        ];
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFACC15).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.holiday_village_rounded, color: Color(0xFFFACC15), size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'هویت و سبک اقامتگاه',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        summaryParts.isEmpty ? 'گزینه‌های زیر را متناسب با اقامتگاه خود انتخاب کنید.' : summaryParts.join('  ·  '),
                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _modalSelectorCard(
            title: 'فضای اقامتگاه',
            subtitle: 'میزان دسترسی مهمان به کل فضا یا بخشی از آن',
            icon: Icons.roofing_rounded,
            color: const Color(0xFFF59E0B),
            items: kStaySpaceTypes,
            itemSubtitles: const {
              'دربست': 'کل فضای اقامتگاه منحصراً در اختیار مهمان است',
              'نیمه دربست': 'بخش اصلی اختصاصی و حیاط یا ورودی مشترک',
              'اتاق خصوصی': 'اتاق اختصاصی با برخی فضاهای عمومی مشترک',
              'اتاق مشترک': 'اتاق اشتراکی مشابه هاستل یا اقامتگاه گروهی',
            },
            itemIcons: const {
              'دربست': Icons.home_rounded,
              'نیمه دربست': Icons.meeting_room_rounded,
              'اتاق خصوصی': Icons.bed_rounded,
              'اتاق مشترک': Icons.group_rounded,
            },
            selected: _spaceType,
            onSelected: (v) => setState(() => _spaceType = v),
          ),
          _modalSelectorCard(
            title: 'نوع اقامتگاه',
            subtitle: 'از ۱۳ نوع اقامتگاه انتخاب کنید',
            icon: Icons.villa_rounded,
            color: const Color(0xFF8B5CF6),
            items: kStayKinds.map((e) => e['label']!).toList(),
            itemIcons: const {
              'ویلایی': Icons.villa_rounded,
              'آپارتمان': Icons.apartment_rounded,
              'سوئیت': Icons.single_bed_rounded,
              'خانه روستایی': Icons.cottage_rounded,
              'کلبه': Icons.cabin_rounded,
              'اقامتگاه بومگردی': Icons.eco_rounded,
              'هتل آپارتمان': Icons.hotel_rounded,
              'مهمان‌خانه': Icons.house_rounded,
              'چادر / خیمه': Icons.holiday_village_rounded,
              'هاستل': Icons.groups_rounded,
            },
            selected: kindLabel,
            onSelected: (lbl) {
              final found = kStayKinds.firstWhere((e) => e['label'] == lbl, orElse: () => kStayKinds.first);
              setState(() => _kind = found['key']!);
            },
          ),
          _modalSelectorCard(
            title: 'منطقه اقامتگاه',
            subtitle: 'بافت و آب‌وهوای محیط اطراف اقامتگاه',
            icon: Icons.terrain_rounded,
            color: const Color(0xFF10B981),
            items: kStayRegions,
            itemIcons: const {
              'ساحلی': Icons.beach_access_rounded,
              'جنگلی': Icons.forest_rounded,
              'ییلاقی': Icons.landscape_rounded,
              'بیابانی': Icons.wb_sunny_rounded,
              'شهری': Icons.location_city_rounded,
              'حومه شهر': Icons.home_work_rounded,
              'روستایی': Icons.agriculture_rounded,
            },
            selected: _region,
            onSelected: (v) => setState(() => _region = v),
          ),
        ];

      case 5: // Step 6: Capacity & Area
        final extraGuests = (_maxGuests - _stdGuests).clamp(0, 30);
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.groups_rounded, color: Color(0xFF38BDF8), size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'خلاصه ظرفیت و فضای اقامتگاه',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'استاندارد: ${stayFaNum(_stdGuests)} نفر  ·  حداکثر: ${stayFaNum(_maxGuests)} نفر${extraGuests > 0 ? ' (${stayFaNum(extraGuests)} اضافه)' : ''}',
                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _capacityCard(
            title: 'ظرفیت استاندارد',
            subtitle: 'تعداد نفراتی که با نرخ پایه پذیرش می‌شوند',
            icon: Icons.person_rounded,
            color: const Color(0xFFF59E0B),
            value: _stdGuests,
            presets: const [2, 4, 6, 8],
            onChanged: (v) => setState(() {
              _stdGuests = v.clamp(1, 25);
              if (_maxGuests < _stdGuests) _maxGuests = _stdGuests;
            }),
          ),
          _capacityCard(
            title: 'حداکثر ظرفیت',
            subtitle: 'بیشترین تعداد مهمان قابل پذیرش (با نفرات اضافه)',
            icon: Icons.groups_rounded,
            color: const Color(0xFF10B981),
            value: _maxGuests,
            presets: const [4, 6, 8, 12],
            onChanged: (v) => setState(() => _maxGuests = v.clamp(_stdGuests, 30)),
          ),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.square_foot_rounded, color: Color(0xFF6366F1), size: 19),
                    SizedBox(width: 6),
                    Text('متراژ اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                  ],
                ),
                const SizedBox(height: 12),
                _unitNumberInput('متراژ زمین', _landAreaCtrl, 'متر مربع', 'مثال: 250'),
                const SizedBox(height: 10),
                _unitNumberInput('متراژ زیربنا', _buildAreaCtrl, 'متر مربع', 'مثال: 120'),
              ],
            ),
          ),
        ];

      case 6: // Step 7: Sleeping Spaces
        final totalBeds = _rooms.fold<int>(0, (s, r) => s + r.values.fold<int>(0, (a, b) => a + b)) +
            _commonSpace.values.fold<int>(0, (a, b) => a + b);
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFACC15).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.king_bed_rounded, color: Color(0xFFFACC15), size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'خلاصه فضای خواب اقامتگاه',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${stayFaNum(_bedrooms)} اتاق خواب  ·  ${stayFaNum(totalBeds)} مورد تخت / رختخواب',
                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('تعداد اتاق خواب', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                    ),
                    IconButton(onPressed: () => _syncBedrooms(_bedrooms - 1), icon: const Icon(Icons.remove_circle_outline_rounded, color: Color(0xFFD97706))),
                    Text(stayFaNum(_bedrooms), style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900)),
                    IconButton(onPressed: () => _syncBedrooms(_bedrooms + 1), icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFFD97706))),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [0, 1, 2, 3, 4].map((n) {
                    final sel = _bedrooms == n;
                    return GestureDetector(
                      onTap: () => _syncBedrooms(n),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: sel ? const Color(0xFFF59E0B) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: sel ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1)),
                        ),
                        child: Text(
                          n == 0 ? 'بدون اتاق' : '${stayFaNum(n)} اتاق',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: sel ? Colors.white : const Color(0xFF334155)),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          ...List.generate(_rooms.length, (i) => _bedAccordionCard('اتاق ${stayFaNum(i + 1)}', _rooms[i], i)),
          _bedAccordionCard('فضای مشترک (پذیرایی)', _commonSpace, -1),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'توضیحات فضای خواب',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _sleepNoteCtrl,
                  maxLines: 3,
                  maxLength: 250,
                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, color: Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'مثال: رختخواب سنتی شامل پتو، تشک و بالش اضافی است...',
                    hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.5)),
                  ),
                ),
              ],
            ),
          ),
        ];

      case 7: // Step 8: Amenities
        final aRatio = kStayAmenities.isEmpty ? 0.0 : _amenities.length / kStayAmenities.length;
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.widgets_rounded, color: Color(0xFFFACC15), size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('امکانات انتخاب‌شده', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                    Text('${stayFaNum(_amenities.length)} از ${stayFaNum(kStayAmenities.length)}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFFFACC15))),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: aRatio),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(Color(0xFFFACC15)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...kStayAmenities.map((a) {
            final k = a['key'] as String;
            final label = a['label'] as String;
            final icon = a['icon'] as IconData;
            final on = _amenities.contains(k);
            return GestureDetector(
              onTap: () => setState(() => on ? _amenities.remove(k) : _amenities.add(k)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: on ? [const Color(0xFFFEF3C7), Colors.white] : [Colors.white, Colors.white],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: on ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                    width: on ? 1.5 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: on ? const Color(0xFFF59E0B).withValues(alpha: 0.14) : Colors.black.withValues(alpha: 0.03),
                      blurRadius: on ? 12 : 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: on ? const Color(0xFFF59E0B).withValues(alpha: 0.2) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(icon, size: 20, color: on ? const Color(0xFFD97706) : const Color(0xFF64748B)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontFamilyFallback: const ['Shabnam'],
                              fontSize: 13.5,
                              fontWeight: on ? FontWeight.w900 : FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutBack,
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: on ? const Color(0xFFF59E0B) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: on ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1), width: 1.5),
                          ),
                          child: on ? const Icon(Icons.check_rounded, size: 17, color: Colors.white) : null,
                        ),
                      ],
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: on
                          ? Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: TextField(
                                controller: _noteCtrl(k),
                                style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, color: Color(0xFF0F172A)),
                                decoration: InputDecoration(
                                  isDense: true,
                                  hintText: 'توضیحات اختیاری درباره $label...',
                                  hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, color: Color(0xFF94A3B8)),
                                  filled: true,
                                  fillColor: Colors.white,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: Color(0xFFFCD34D))),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: Color(0xFFFCD34D))),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.5)),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            );
          }),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'سایر امکانات',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _otherAmenitiesCtrl,
                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, color: Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'مثال: میز پینگ‌پنگ، آلاچیق، تاب...',
                    hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.5)),
                  ),
                ),
              ],
            ),
          ),
        ];

      case 8: // Step 9: Hygiene
        final hygieneMeta = <({String key, String desc, IconData icon, Color color})>[
          (key: 'تعویض روبالشتی و روتختی (برای هر مهمان جدید)', desc: 'شست‌وشوی کامل و تعویض قبل از ورود مهمان', icon: Icons.bed_rounded, color: const Color(0xFF0EA5E9)),
          (key: 'تعویض ملحفه (برای هر مهمان جدید)', desc: 'ملحفه تمیز، اتوکشیده و ضدعفونی‌شده', icon: Icons.dry_cleaning_rounded, color: const Color(0xFF6366F1)),
          (key: 'شارژ کاغذ توالت', desc: 'موجود و شارژشده در تمامی سرویس‌های بهداشتی', icon: Icons.cleaning_services_rounded, color: const Color(0xFF10B981)),
          (key: 'مایع ظرفشویی', desc: 'همراه با اسکاچ تمیز در آشپزخانه', icon: Icons.kitchen_rounded, color: const Color(0xFFF59E0B)),
          (key: 'شارژ مایع دستشویی یا صابون', desc: 'قرارداده‌شده در روشویی‌ها و حمام', icon: Icons.soap_rounded, color: const Color(0xFFEC4899)),
          (key: 'مواد ضدعفونی‌کننده', desc: 'اسپری یا ژل ضدعفونی در دسترس مهمان', icon: Icons.sanitizer_rounded, color: const Color(0xFF14B8A6)),
        ];
        final hRatio = _hygiene.length / hygieneMeta.length;
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.clean_hands_rounded, color: Color(0xFF38BDF8), size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('سطح بهداشت و نظافت اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                    Text('${stayFaNum(_hygiene.length)} از ${stayFaNum(hygieneMeta.length)}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF38BDF8))),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: hRatio),
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(Color(0xFF38BDF8)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...hygieneMeta.map((it) {
            final on = _hygiene.contains(it.key);
            return GestureDetector(
              onTap: () => setState(() => on ? _hygiene.remove(it.key) : _hygiene.add(it.key)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: on ? [it.color.withValues(alpha: 0.12), Colors.white] : [Colors.white, Colors.white],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: on ? it.color.withValues(alpha: 0.55) : const Color(0xFFE2E8F0),
                    width: on ? 1.5 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: on ? it.color.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.03),
                      blurRadius: on ? 12 : 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: it.color.withValues(alpha: on ? 0.18 : 0.09),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(it.icon, size: 21, color: it.color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(it.key, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                          const SizedBox(height: 2),
                          Text(it.desc, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF64748B))),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: on ? it.color : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: on ? it.color : const Color(0xFFCBD5E1), width: 1.5),
                      ),
                      child: on ? const Icon(Icons.check_rounded, size: 17, color: Colors.white) : null,
                    ),
                  ],
                ),
              ),
            );
          }),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'سایر موارد بهداشتی',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _otherHygieneCtrl,
                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, color: Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'مثال: مسواک یک‌بارمصرف، شامپو، حوله...',
                    hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF0EA5E9), width: 1.5)),
                  ),
                ),
              ],
            ),
          ),
        ];

      case 9: // Step 10: Check-in / Check-out
        final is24h = _checkInTo == 'نامحدود';
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, color: Color(0xFFFACC15), size: 20)
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .rotate(begin: -0.08, end: 0.08, duration: 1600.ms, curve: Curves.easeInOut),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('زمان‌بندی تحویل و تخلیه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                    if (is24h)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0EA5E9).withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.55)),
                        ),
                        child: const Text('۲۴ ساعته', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF7DD3FC))),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('ورود مهمان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9.5, color: Colors.white60)),
                            Text('$_checkInFrom تا $_checkInTo', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(Icons.arrow_back_rounded, size: 16, color: Color(0xFFFACC15)),
                    ),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('تخلیه مهمان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9.5, color: Colors.white60)),
                            Text(_checkOut, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('حداقل مدت رزرو', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                    ),
                    IconButton(onPressed: () => setState(() => _minNights = (_minNights - 1).clamp(1, 14)), icon: const Icon(Icons.remove_circle_outline_rounded, color: Color(0xFFD97706))),
                    Text('${stayFaNum(_minNights)} شب', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w900)),
                    IconButton(onPressed: () => setState(() => _minNights = (_minNights + 1).clamp(1, 14)), icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFFD97706))),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [1, 2, 3, 7].map((n) {
                    final sel = _minNights == n;
                    return GestureDetector(
                      onTap: () => setState(() => _minNights = n),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: sel ? const Color(0xFFF59E0B) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: sel ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1)),
                        ),
                        child: Text(
                          '${stayFaNum(n)} شب',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: sel ? Colors.white : const Color(0xFF334155)),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('بازه تحویل به مهمان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _cleanTimePicker('از ساعت', _checkInFrom, kStayCheckInTimes.skip(1).toList(), (v) => setState(() => _checkInFrom = v)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _cleanTimePicker('تا ساعت', _checkInTo, kStayCheckInTimes, (v) => setState(() => _checkInTo = v)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (is24h)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFE0F2FE), Color(0xFFF0F9FF)]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF38BDF8)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.bolt_rounded, color: Color(0xFF0284C7), size: 22),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'تحویل ۲۴ ساعته فعال شد! مهمانان می‌توانند حتی در رزرو شبانگاهی (نیمه‌شب تا ۴ صبح) مراجعه کنند.',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, height: 1.55, color: Color(0xFF0369A1), fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _cleanTimePicker('زمان تخلیه مهمان', _checkOut, kStayCheckOutTimes, (v) => setState(() => _checkOut = v)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: ['۱۰ صبح', '۱۱ صبح', '۱۲ ظهر'].map((t) {
                    final sel = _checkOut == t;
                    return GestureDetector(
                      onTap: () => setState(() => _checkOut = t),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: sel ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: sel ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1)),
                        ),
                        child: Text(t, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: sel ? Colors.white : const Color(0xFF334155))),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ];

      case 10: // Step 11: Seasonal Pricing
        return [
          _card(
            bg: const Color(0xFFFFFBEB),
            border: const Color(0xFFF59E0B),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, size: 17, color: Color(0xFFD97706))
                          .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                          .scale(begin: const Offset(0.9, 0.9), end: const Offset(1.14, 1.14), duration: 1400.ms, curve: Curves.easeInOut),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'نرخ ویژه ایام نوروز',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF92400E)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _priceInput('مبلغ هر شب در نوروز', _nowruzCtrl),
              ],
            ),
          ),
          _card(child: _priceInput('نرخ پایه هر شب', _basePriceCtrl)),
          ...kStaySeasons.asMap().entries.map((e) {
            final s = e.value;
            return _card(
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  initiallyExpanded: e.key == 0,
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(top: 10, bottom: 4),
                  title: Row(
                    children: [
                      _seasonAnimatedBadge(s),
                      const SizedBox(width: 10),
                      Text(
                        'نرخ فصل $s',
                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                      ),
                    ],
                  ),
                  children: [
                    _priceInput('وسط هفته', _seasonCtrls[s]!['mid']!),
                    const SizedBox(height: 10),
                    _priceInput('آخر هفته و تعطیلات عادی', _seasonCtrls[s]!['wknd']!),
                    const SizedBox(height: 10),
                    _priceInput('ایام پیک', _seasonCtrls[s]!['peak']!),
                  ],
                ),
              ),
            );
          }),
        ];

      case 11: // Step 12: Multi-night Discounts
        final baseNum = _parseFaInt(_basePriceCtrl.text);
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFACC15).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.local_offer_rounded, color: Color(0xFFFACC15), size: 21)
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .rotate(begin: -0.08, end: 0.08, duration: 1800.ms, curve: Curves.easeInOut),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'تخفیف هوشمند برای اقامت‌های طولانی‌تر',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        baseNum > 0
                            ? 'نرخ پس از تخفیف میان‌مدت: ${stayToman((baseNum * (100 - _midTermDiscount)) / 100)}'
                            : 'ارائه تخفیف چندشبه باعث افزایش چشمگیر رزروهای شما می‌شود.',
                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _discountTicketCard(
            title: 'تخفیف میان‌مدت',
            subtitle: 'برای رزروهای بیشتر از ۳ شب',
            icon: Icons.calendar_view_week_rounded,
            color: const Color(0xFFF59E0B),
            value: _midTermDiscount,
            maxVal: 60,
            presets: const [0, 5, 10, 15, 20, 25],
            onChanged: (v) => setState(() => _midTermDiscount = v),
          ),
          _discountTicketCard(
            title: 'تخفیف بلندمدت',
            subtitle: 'برای رزروهای بیشتر از ۷ شب',
            icon: Icons.date_range_rounded,
            color: const Color(0xFF10B981),
            value: _longTermDiscount,
            maxVal: 70,
            presets: const [0, 10, 15, 20, 30, 40],
            onChanged: (v) => setState(() => _longTermDiscount = v),
          ),
        ];

      case 12: // Step 13: Safety
        final safetyMeta = <({String key, String desc, IconData icon, Color color})>[
          (key: 'کپسول آتش‌نشانی', desc: 'دسترسی سریع در آشپزخانه یا راهرو اصلی', icon: Icons.fire_extinguisher_rounded, color: const Color(0xFFEF4444)),
          (key: 'جعبه کمک‌های اولیه', desc: 'شامل بانداژ، ضدعفونی‌کننده و ملزومات ضروری', icon: Icons.medical_services_rounded, color: const Color(0xFF10B981)),
          (key: 'حفاظ پله و بالکن', desc: 'مناسب و ایمن برای کودکان و سالمندان', icon: Icons.fence_rounded, color: const Color(0xFF0EA5E9)),
          (key: 'دوربین مداربسته در ورودی (خارج از فضا)', desc: 'فقط محوطه بیرونی و جهت امنیت بیشتر', icon: Icons.videocam_rounded, color: const Color(0xFF6366F1)),
          (key: 'سنسور دود / مونوکسید کربن', desc: 'هشداردهنده فعال در فضاهای بسته و اتاق‌ها', icon: Icons.sensors_rounded, color: const Color(0xFFF59E0B)),
          (key: 'قفل ایمن درب ورودی', desc: 'قفل مطمئن، دزدگیر یا درب ضدسرقت', icon: Icons.lock_rounded, color: const Color(0xFF8B5CF6)),
        ];
        final sRatio = _safety.length / safetyMeta.length;
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified_user_rounded, color: Color(0xFF34D399), size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('امتیاز ایمنی اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                    Text('${stayFaNum(_safety.length)} از ${stayFaNum(safetyMeta.length)}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF34D399))),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: sRatio),
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(Color(0xFF34D399)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...safetyMeta.map((it) {
            final on = _safety.contains(it.key);
            return GestureDetector(
              onTap: () => setState(() => on ? _safety.remove(it.key) : _safety.add(it.key)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: on
                        ? [it.color.withValues(alpha: 0.12), Colors.white]
                        : [Colors.white, Colors.white],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: on ? it.color.withValues(alpha: 0.55) : const Color(0xFFE2E8F0),
                    width: on ? 1.5 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: on ? it.color.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.03),
                      blurRadius: on ? 12 : 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: it.color.withValues(alpha: on ? 0.18 : 0.09),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(it.icon, size: 21, color: it.color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(it.key, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                          const SizedBox(height: 2),
                          Text(it.desc, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF64748B))),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: on ? it.color : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: on ? it.color : const Color(0xFFCBD5E1), width: 1.5),
                      ),
                      child: on
                          ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                          : null,
                    ),
                  ],
                ),
              ),
            );
          }),
        ];

      case 13: // Step 14: Rules
        return [
          _ruleCard('ورود حیوان خانگی', 'آوردن حیوان خانگی (سگ/گربه) داخل اقامتگاه', Icons.pets_rounded, const Color(0xFF8B5CF6), 'pets'),
          _ruleCard('برگزاری مهمانی و مراسم', 'جشن تولد، دورهمی و مراسم با صدای بلند', Icons.celebration_rounded, const Color(0xFFEC4899), 'party'),
          _ruleCard('استعمال دخانیات', 'سیگار، قلیان و ویپ در فضای داخلی اقامتگاه', Icons.smoking_rooms_rounded, const Color(0xFFF59E0B), 'smoking'),
          _ruleCard('پذیرش مهمان خارجی', 'امکان میزبانی از مسافران و گردشگران غیرایرانی', Icons.public_rounded, const Color(0xFF0EA5E9), 'foreign'),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'توضیحات تکمیلی مقررات',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _rulesNoteCtrl,
                  maxLines: 3,
                  style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, color: Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    hintText: 'مثال: ارائه کارت ملی هوشمند هنگام تحویل الزامی است...',
                    hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.5)),
                  ),
                ),
              ],
            ),
          ),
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
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.verified_user_rounded, color: Color(0xFF34D399), size: 21),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('احراز مالکیت اقامتگاه (اختیاری)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                      SizedBox(height: 3),
                      Text('مدارک شما فقط برای بررسی مدیریت کارا محفوظ می‌ماند و نمایش عمومی ندارد.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Colors.white70)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _modalSelectorCard(
            title: 'نوع مدرک مالکیت',
            subtitle: 'ابتدا نوع مدرک خود را انتخاب کنید (اختیاری)',
            icon: Icons.badge_rounded,
            color: const Color(0xFFF59E0B),
            items: const ['سند مالکیت', 'قولنامه معتبر', 'اجاره‌نامه با حق واگذاری', 'وکالت‌نامه'],
            itemIcons: const {
              'سند مالکیت': Icons.verified_user_rounded,
              'قولنامه معتبر': Icons.description_rounded,
              'اجاره‌نامه با حق واگذاری': Icons.assignment_rounded,
              'وکالت‌نامه': Icons.gavel_rounded,
            },
            itemSubtitles: const {
              'سند مالکیت': 'سند رسمی تک‌برگ یا منگوله‌دار به نام مالک',
              'قولنامه معتبر': 'مبایعه‌نامه یا قولنامه با کد رهگیری',
              'اجاره‌نامه با حق واگذاری': 'اجاره‌نامه رسمی همراه با اجازه اجاره به غیر',
              'وکالت‌نامه': 'وکالت‌نامه محضری معتبر از مالک',
            },
            selected: _ownershipType,
            onSelected: (v) => setState(() => _ownershipType = _ownershipType == v ? '' : v),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: _ownershipType.isEmpty
                ? const SizedBox.shrink()
                : InkWell(
                    onTap: _uploading ? null : () => _pickImages(ownershipDoc: true),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: _ownershipDocUrl.isNotEmpty
                              ? [const Color(0xFFECFDF5), Colors.white]
                              : [const Color(0xFFFFFBEB), Colors.white],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _ownershipDocUrl.isNotEmpty ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        children: [
                          if (_ownershipDocUrl.isNotEmpty) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: CachedNetworkImage(imageUrl: _ownershipDocUrl, height: 140, width: double.infinity, fit: BoxFit.cover),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 18),
                                const SizedBox(width: 6),
                                Text('تصویر $_ownershipType بارگذاری شد', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF065F46))),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                TextButton.icon(
                                  onPressed: () => _pickImages(ownershipDoc: true),
                                  icon: const Icon(Icons.refresh_rounded, size: 16),
                                  label: const Text('تغییر تصویر', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w700)),
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
                                  onPressed: () => setState(() => _ownershipDocUrl = ''),
                                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                                  label: const Text('حذف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w700)),
                                ),
                              ],
                            ),
                          ] else ...[
                            Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                              ),
                              child: _uploading
                                  ? const Padding(padding: EdgeInsets.all(14), child: CircularProgressIndicator(color: Color(0xFFF59E0B), strokeWidth: 2.5))
                                  : const Icon(Icons.upload_file_rounded, size: 28, color: Color(0xFFD97706)),
                            ),
                            const SizedBox(height: 10),
                            Text('انتخاب تصویر $_ownershipType (اختیاری)', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                            const SizedBox(height: 3),
                            const Text('تصویر واضح و خوانا آپلود کنید یا مستقیم به مرحله بعد بروید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Color(0xFF64748B))),
                          ],
                        ],
                      ),
                    ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.06, end: 0),
                  ),
          ),
        ];

      default: // Step 17: Terms & Final Submit
        const clauses = <(String, String)>[
          ('۱. صحت اطلاعات و تصاویر', 'میزبان متعهد است تمامی مشخصات، متراژ، امکانات و تصاویر بارگذاری‌شده کاملاً واقعی، به‌روز و متعلق به همین اقامتگاه باشند.'),
          ('۲. تحویل به‌موقع و نظافت', 'اقامتگاه باید در ساعت تعیین‌شده، تمیز و آماده با تعویض کامل ملحفه و روبالشتی برای مهمان جدید تحویل داده شود.'),
          ('۳. شفافیت نرخ و عدم دریافت وجه خارج از پلتفرم', 'تمامی مبالغ اقامت مطابق تقویم نرخ کارا محاسبه می‌شود و هرگونه درخواست وجه خارج از اپلیکیشن ممنوع است.'),
          ('۴. احترام به حریم خصوصی مهمان', 'استفاده از دوربین یا شنود داخل فضای خصوصی اقامتگاه مطلقاً ممنوع و موجب لغو فوری همکاری خواهد بود.'),
          ('۵. رعایت استانداردهای ایمنی', 'میزبان موظف است سیستم‌های گرمایشی/سرمایشی، برق، گاز و موارد ایمنی ثبت‌شده را سالم و آماده نگه دارد.'),
          ('۶. پایبندی به سیاست لغو رزرو', 'لغو یک‌طرفه رزرو تأییدشده توسط میزبان بدون عذر موجه ممکن است باعث جریمه یا کاهش رتبه اقامتگاه شود.'),
          ('۷. قوانین کشور و احراز هویت', 'پذیرش مهمان مطابق قوانین جاری کشور و ارائه مدارک هویتی معتبر هنگام تحویل اقامتگاه الزامی است.'),
          ('۸. پشتیبانی و داوری کارا', 'در صورت بروز هرگونه اختلاف یا مشکل در تحویل، تیم پشتیبانی کارا بر اساس مستندات و قوانین پلتفرم میانجی‌گری خواهد کرد.'),
        ];
        return [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFACC15).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.gavel_rounded, color: Color(0xFFFACC15), size: 21),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('قوانین و تأیید نهایی انتشار', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                      SizedBox(height: 3),
                      Text('برای فعال شدن گزینه پذیرش، قوانین زیر را تا انتها مطالعه کنید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Colors.white70)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Animated Instant Book card
          GestureDetector(
            onTap: () => setState(() => _instantBook = !_instantBook),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _instantBook ? [const Color(0xFF10B981).withValues(alpha: 0.12), Colors.white] : [Colors.white, Colors.white],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _instantBook ? const Color(0xFF10B981) : const Color(0xFFE2E8F0), width: _instantBook ? 1.5 : 1),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)),
                    child: const Icon(Icons.bolt_rounded, color: Color(0xFF059669), size: 22),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('فعال‌سازی رزرو فوری', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                        Text('مهمان بدون انتظار برای تأیید شما رزرو کند', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF64748B))),
                      ],
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutBack,
                    width: 54,
                    height: 30,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: _instantBook ? const Color(0xFF10B981) : const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutBack,
                      alignment: _instantBook ? Alignment.centerLeft : Alignment.centerRight,
                      child: Container(width: 24, height: 24, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Scrollable Terms & Conditions box
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.description_rounded, size: 18, color: Color(0xFFD97706)),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text('قوانین و مقررات جامع میزبانی کارا', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (_termsScrolledToEnd ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        _termsScrolledToEnd ? 'مطالعه شد ✓' : 'اسکرول کنید ↓',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10, fontWeight: FontWeight.w800, color: _termsScrolledToEnd ? const Color(0xFF059669) : const Color(0xFFB45309)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  height: 230,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Scrollbar(
                    controller: _termsScrollCtrl,
                    thumbVisibility: true,
                    child: ListView.separated(
                      controller: _termsScrollCtrl,
                      itemCount: clauses.length,
                      separatorBuilder: (_, __) => const Divider(height: 16),
                      itemBuilder: (_, i) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(clauses[i].$1, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                          const SizedBox(height: 3),
                          Text(clauses[i].$2, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, height: 1.6, color: Color(0xFF475569))),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Scroll-gated acceptance card
          GestureDetector(
            onTap: _termsScrolledToEnd
                ? () => setState(() => _acceptTerms = !_acceptTerms)
                : () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('لطفاً ابتدا کادر قوانین را تا انتها اسکرول کنید.')),
                    ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: !_termsScrolledToEnd
                    ? const Color(0xFFF1F5F9)
                    : (_acceptTerms ? const Color(0xFFECFDF5) : Colors.white),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: !_termsScrolledToEnd
                      ? const Color(0xFFCBD5E1)
                      : (_acceptTerms ? const Color(0xFF10B981) : const Color(0xFFF59E0B)),
                  width: _acceptTerms ? 1.6 : 1.2,
                ),
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: !_termsScrolledToEnd
                          ? const Color(0xFFE2E8F0)
                          : (_acceptTerms ? const Color(0xFF10B981) : Colors.white),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: _acceptTerms ? const Color(0xFF10B981) : const Color(0xFF94A3B8), width: 1.5),
                    ),
                    child: _acceptTerms
                        ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                        : (!_termsScrolledToEnd ? const Icon(Icons.lock_rounded, size: 14, color: Color(0xFF64748B)) : null),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _termsScrolledToEnd
                          ? 'قوانین و مقررات جامع میزبانی کارا را مطالعه کرده و می‌پذیرم.'
                          : 'برای فعال شدن این گزینه، قوانین بالا را تا پایین اسکرول کنید.',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontFamilyFallback: const ['Shabnam'],
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _termsScrolledToEnd ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ];
    }
  }

  Widget _bedAccordionCard(String title, Map<String, int> data, int idx) {
    final total = data.values.fold<int>(0, (s, v) => s + v);
    final expanded = _expandedRoom == idx;
    const labels = {'single': 'تخت یک نفره', 'double': 'تخت دو نفره', 'traditional': 'رختخواب سنتی', 'sofa': 'مبل تخت‌خواب‌شو'};
    const icons = {
      'single': Icons.single_bed_rounded,
      'double': Icons.king_bed_rounded,
      'traditional': Icons.airline_seat_flat_rounded,
      'sofa': Icons.weekend_rounded,
    };
    final accent = idx == -1 ? const Color(0xFF0EA5E9) : const Color(0xFFF59E0B);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: expanded ? accent : const Color(0xFFE2E8F0), width: expanded ? 1.5 : 1),
        boxShadow: [
          BoxShadow(color: (expanded ? accent : Colors.black).withValues(alpha: expanded ? 0.12 : 0.03), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                child: Icon(idx == -1 ? Icons.weekend_rounded : Icons.bed_rounded, size: 20, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                    Text(
                      total == 0 ? 'تخت خواب ندارد' : '${stayFaNum(total)} مورد تخت / رختخواب',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: total > 0 ? FontWeight.w700 : FontWeight.w500, color: total > 0 ? accent : const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: expanded ? const Color(0xFFE2E8F0) : const Color(0xFFFACC15),
                  foregroundColor: const Color(0xFF0F172A),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                ),
                onPressed: () => setState(() => _expandedRoom = expanded ? -99 : idx),
                child: Text(expanded ? 'بستن' : 'افزودن تخت', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: expanded
                ? Column(
                    children: [
                      const Divider(height: 18),
                      ...labels.entries.map((e) {
                        final count = data[e.key] ?? 0;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: count > 0 ? accent.withValues(alpha: 0.08) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(icons[e.key] ?? Icons.bed_rounded, size: 18, color: count > 0 ? accent : const Color(0xFF64748B)),
                              const SizedBox(width: 8),
                              Expanded(child: Text(e.value, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700))),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => setState(() => data[e.key] = (count - 1).clamp(0, 12)),
                                icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
                              ),
                              SizedBox(
                                width: 22,
                                child: Text(stayFaNum(count), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w900)),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => setState(() => data[e.key] = (count + 1).clamp(0, 12)),
                                icon: Icon(Icons.add_circle_outline_rounded, size: 20, color: accent),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _cleanTimePicker(String label, String value, List<String> items, ValueChanged<String> onChanged) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _pickFromList(title: label, items: items, selected: value, onSelected: onChanged),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(value, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 19, color: Color(0xFF64748B)),
                ],
              ),
            ),
          ),
        ],
      );

  Future<void> _showAnimatedOptionsSheet({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required List<String> items,
    required String selected,
    required ValueChanged<String> onSelected,
    Map<String, String>? itemSubtitles,
    Map<String, IconData>? itemIcons,
  }) async {
    final searchCtrl = TextEditingController();
    final showSearch = items.length > 7;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final q = searchCtrl.text.trim();
          final filtered = q.isEmpty ? items : items.where((e) => e.contains(q)).toList();
          final maxH = MediaQuery.of(ctx).size.height * (showSearch ? 0.78 : 0.62);
          return Container(
            constraints: BoxConstraints(maxHeight: maxH),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 28, offset: Offset(0, -6))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 4.5,
                  decoration: BoxDecoration(color: const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(99)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(icon, color: color, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                            const SizedBox(height: 2),
                            Text(subtitle, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Color(0xFF64748B))),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(color: Color(0xFFF1F5F9), shape: BoxShape.circle),
                          child: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF475569)),
                        ),
                      ),
                    ],
                  ),
                ),
                if (showSearch)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setS(() {}),
                      decoration: InputDecoration(
                        hintText: 'جستجو در گزینه‌ها...',
                        hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, color: Color(0xFF94A3B8)),
                        prefixIcon: Icon(Icons.search_rounded, color: color),
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final it = filtered[i];
                      final isSel = it == selected;
                      final sub = itemSubtitles?[it];
                      final itIcon = itemIcons?[it] ?? icon;
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onSelected(it);
                          Navigator.pop(ctx);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          decoration: BoxDecoration(
                            gradient: isSel
                                ? LinearGradient(
                                    colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0.04)],
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                  )
                                : null,
                            color: isSel ? null : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSel ? color : const Color(0xFFE2E8F0),
                              width: isSel ? 1.6 : 1,
                            ),
                            boxShadow: isSel
                                ? [BoxShadow(color: color.withValues(alpha: 0.18), blurRadius: 12, offset: const Offset(0, 4))]
                                : const [],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: isSel ? color : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: isSel ? color : const Color(0xFFE2E8F0)),
                                ),
                                child: Icon(itIcon, size: 19, color: isSel ? Colors.white : color),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      it,
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontFamilyFallback: const ['Shabnam'],
                                        fontSize: 13.5,
                                        fontWeight: isSel ? FontWeight.w900 : FontWeight.w700,
                                        color: const Color(0xFF0F172A),
                                      ),
                                    ),
                                    if (sub != null && sub.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        sub,
                                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF64748B)),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              AnimatedScale(
                                duration: const Duration(milliseconds: 220),
                                scale: isSel ? 1.0 : 0.85,
                                child: isSel
                                    ? Icon(Icons.check_circle_rounded, color: color, size: 24)
                                    : const Icon(Icons.radio_button_unchecked_rounded, color: Color(0xFFCBD5E1), size: 22),
                              ),
                            ],
                          ),
                        ),
                      )
                          .animate(delay: Duration(milliseconds: (i * 38).clamp(0, 280)))
                          .fadeIn(duration: 240.ms)
                          .slideY(begin: 0.14, end: 0, curve: Curves.easeOutCubic);
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _modalSelectorCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required List<String> items,
    required String selected,
    required ValueChanged<String> onSelected,
    Map<String, String>? itemSubtitles,
    Map<String, IconData>? itemIcons,
  }) {
    final hasValue = selected.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            HapticFeedback.lightImpact();
            _showAnimatedOptionsSheet(
              title: title,
              subtitle: subtitle,
              icon: icon,
              color: color,
              items: items,
              selected: selected,
              onSelected: onSelected,
              itemSubtitles: itemSubtitles,
              itemIcons: itemIcons,
            );
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: hasValue
                  ? LinearGradient(
                      colors: [color.withValues(alpha: 0.08), Colors.white],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    )
                  : null,
              color: hasValue ? null : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: hasValue ? color.withValues(alpha: 0.55) : const Color(0xFFE2E8F0),
                width: hasValue ? 1.5 : 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: hasValue ? color.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: hasValue ? color : color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: hasValue
                        ? [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3))]
                        : const [],
                  ),
                  child: Icon(
                    hasValue ? (itemIcons?[selected] ?? icon) : icon,
                    size: 22,
                    color: hasValue ? Colors.white : color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 3),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: hasValue
                            ? Row(
                                key: ValueKey(selected),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle_rounded, size: 13.5, color: color),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      selected,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: color),
                                    ),
                                  ),
                                ],
                              )
                            : Text(
                                subtitle,
                                key: const ValueKey('empty'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF64748B)),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: hasValue ? color.withValues(alpha: 0.14) : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: hasValue ? color : const Color(0xFF475569)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chipPickerCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required List<String> items,
    required String selected,
    required ValueChanged<String> onSelected,
  }) =>
      _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, size: 20, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                      Text(selected.isEmpty ? subtitle : 'انتخاب‌شده: $selected', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF64748B))),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: items.map((it) {
                final sel = selected == it;
                return GestureDetector(
                  onTap: () => onSelected(it),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: sel ? color : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: sel ? color : const Color(0xFFCBD5E1)),
                      boxShadow: sel
                          ? [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 2))]
                          : const [],
                    ),
                    child: Text(
                      it,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: sel ? Colors.white : const Color(0xFF334155)),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      );

  Widget _capacityCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required int value,
    required List<int> presets,
    required ValueChanged<int> onChanged,
  }) =>
      _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, size: 20, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                      Text(subtitle, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF64748B))),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: presets.map((p) {
                      final sel = value == p;
                      return GestureDetector(
                        onTap: () => onChanged(p),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: sel ? color : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: sel ? color : const Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            '${stayFaNum(p)} نفر',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: sel ? Colors.white : const Color(0xFF334155)),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                IconButton(onPressed: () => onChanged(value - 1), icon: Icon(Icons.remove_circle_outline_rounded, color: color)),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                  child: Text(
                    stayFaNum(value),
                    key: ValueKey(value),
                    style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(onPressed: () => onChanged(value + 1), icon: Icon(Icons.add_circle_outline_rounded, color: color)),
              ],
            ),
          ],
        ),
      );

  Widget _unitNumberInput(String label, TextEditingController ctrl, String unit, String hint) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
          const SizedBox(height: 6),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, color: Color(0xFF94A3B8)),
              suffixText: unit,
              suffixStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF6366F1), width: 1.5)),
            ),
          ),
        ],
      );

  Widget _discountTicketCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required int value,
    required int maxVal,
    required List<int> presets,
    required ValueChanged<int> onChanged,
  }) {
    final active = value > 0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: active ? [color.withValues(alpha: 0.11), Colors.white] : [Colors.white, Colors.white],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: active ? color.withValues(alpha: 0.55) : const Color(0xFFE2E8F0), width: active ? 1.5 : 1),
        boxShadow: [
          BoxShadow(color: (active ? color : Colors.black).withValues(alpha: active ? 0.12 : 0.03), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                    Text(subtitle, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                child: Container(
                  key: ValueKey(value),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: active ? color : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${stayFaNum(value)}٪',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontFamilyFallback: const ['Shabnam'],
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: active ? Colors.white : const Color(0xFF64748B),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: color,
              inactiveTrackColor: color.withValues(alpha: 0.18),
              thumbColor: color,
              overlayColor: color.withValues(alpha: 0.14),
            ),
            child: Slider(
              value: value.toDouble(),
              min: 0,
              max: maxVal.toDouble(),
              divisions: maxVal,
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: presets.map((p) {
              final sel = value == p;
              return GestureDetector(
                onTap: () => onChanged(p),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: sel ? color : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: sel ? color : const Color(0xFFCBD5E1)),
                  ),
                  child: Text(
                    p == 0 ? 'بدون تخفیف' : '${stayFaNum(p)}٪',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontFamilyFallback: const ['Shabnam'],
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: sel ? Colors.white : const Color(0xFF334155),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _seasonAnimatedBadge(String season) {
    final (Color color, Color bg, Widget animIcon) = switch (season) {
      'بهار' => (
          const Color(0xFFEC4899),
          const Color(0xFFFCE7F3),
          const Icon(Icons.local_florist_rounded, size: 18, color: Color(0xFFEC4899))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.08, end: 0.08, duration: 1600.ms, curve: Curves.easeInOut)
              .scale(begin: const Offset(0.95, 0.95), end: const Offset(1.08, 1.08), duration: 1600.ms),
        ),
      'تابستان' => (
          const Color(0xFFF59E0B),
          const Color(0xFFFEF3C7),
          const Icon(Icons.wb_sunny_rounded, size: 18, color: Color(0xFFF59E0B))
              .animate(onPlay: (c) => c.repeat())
              .rotate(duration: 6000.ms, curve: Curves.linear),
        ),
      'پاییز' => (
          const Color(0xFFEA580C),
          const Color(0xFFFFEDD5),
          const Icon(Icons.eco_rounded, size: 18, color: Color(0xFFEA580C))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: -1.8, end: 1.8, duration: 1800.ms, curve: Curves.easeInOut)
              .rotate(begin: -0.1, end: 0.12, duration: 1800.ms, curve: Curves.easeInOut),
        ),
      _ => (
          const Color(0xFF0EA5E9),
          const Color(0xFFE0F2FE),
          const Icon(Icons.ac_unit_rounded, size: 18, color: Color(0xFF0EA5E9))
              .animate(onPlay: (c) => c.repeat())
              .rotate(duration: 7500.ms, curve: Curves.linear)
              .fade(begin: 0.78, end: 1.0, duration: 1800.ms),
        ),
    };
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Center(child: animIcon),
    );
  }

  Widget _priceInput(String label, TextEditingController ctrl) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontFamilyFallback: ['Shabnam'],
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            inputFormatters: [_StayThousandsFormatter()],
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontFamilyFallback: ['Shabnam'],
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: 0.4,
            ),
            decoration: InputDecoration(
              hintText: 'مبلغ را وارد کنید',
              hintStyle: const TextStyle(
                fontFamily: 'Poppins',
                fontFamilyFallback: ['Shabnam'],
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF94A3B8),
              ),
              suffixIcon: Container(
                margin: const EdgeInsets.only(left: 8, top: 6, bottom: 6, right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'تومان',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontFamilyFallback: ['Shabnam'],
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
              suffixIconConstraints: const BoxConstraints(minHeight: 32, minWidth: 56),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.6)),
            ),
          ),
        ],
      );

  Widget _ruleCard(String title, String subtitle, IconData icon, Color accent, String key) {
    final on = _rules[key] ?? false;
    final activeColor = const Color(0xFF10B981);
    return GestureDetector(
      onTap: () => setState(() => _rules[key] = !on),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: on
                ? [activeColor.withValues(alpha: 0.12), Colors.white]
                : [accent.withValues(alpha: 0.04), Colors.white],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: on ? activeColor.withValues(alpha: 0.55) : const Color(0xFFE2E8F0),
            width: on ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: on ? activeColor.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.03),
              blurRadius: on ? 14 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: (on ? activeColor : accent).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: (on ? activeColor : accent).withValues(alpha: 0.3)),
              ),
              child: Icon(icon, size: 22, color: on ? activeColor : accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontFamilyFallback: ['Shabnam'],
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontFamilyFallback: ['Shabnam'],
                      fontSize: 10.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(
                      on ? '✓ مجاز است' : '✕ ممنوع است',
                      key: ValueKey(on),
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontFamilyFallback: ['Shabnam'],
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: on ? const Color(0xFF059669) : const Color(0xFFEF4444),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Silky-smooth animated custom toggle
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              width: 56,
              height: 32,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: on
                      ? [const Color(0xFF10B981), const Color(0xFF059669)]
                      : [const Color(0xFFCBD5E1), const Color(0xFF94A3B8)],
                ),
                borderRadius: BorderRadius.circular(99),
                boxShadow: [
                  BoxShadow(
                    color: (on ? activeColor : Colors.black).withValues(alpha: on ? 0.35 : 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                alignment: on ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 1))],
                  ),
                  child: Icon(
                    on ? Icons.check_rounded : Icons.close_rounded,
                    size: 14,
                    color: on ? const Color(0xFF059669) : const Color(0xFF64748B),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

int _parseFaInt(String raw, {int fallback = 0}) {
  final ascii = raw
      .replaceAll('۰', '0')
      .replaceAll('۱', '1')
      .replaceAll('۲', '2')
      .replaceAll('۳', '3')
      .replaceAll('۴', '4')
      .replaceAll('۵', '5')
      .replaceAll('۶', '6')
      .replaceAll('۷', '7')
      .replaceAll('۸', '8')
      .replaceAll('۹', '9')
      .replaceAll(RegExp(r'[^0-9]'), '');
  if (ascii.isEmpty) return fallback;
  return int.tryParse(ascii) ?? fallback;
}

String _toFaDigits(String s) {
  const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  var out = s;
  for (var i = 0; i < 10; i++) {
    out = out.replaceAll(en[i], fa[i]);
  }
  return out;
}

class _StayThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final normalized = newValue.text
        .replaceAll('۰', '0')
        .replaceAll('۱', '1')
        .replaceAll('۲', '2')
        .replaceAll('۳', '3')
        .replaceAll('۴', '4')
        .replaceAll('۵', '5')
        .replaceAll('۶', '6')
        .replaceAll('۷', '7')
        .replaceAll('۸', '8')
        .replaceAll('۹', '9')
        .replaceAll(RegExp(r'[^0-9]'), '');
    if (normalized.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    final buf = StringBuffer();
    for (var i = 0; i < normalized.length; i++) {
      if (i > 0 && (normalized.length - i) % 3 == 0) buf.write(',');
      buf.write(normalized[i]);
    }
    final formatted = _toFaDigits(buf.toString());
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
