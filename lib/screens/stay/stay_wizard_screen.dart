import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../classifieds/divar_map_picker.dart';
import 'stay_data.dart';

/// 17-step host registration wizard grouped into 5 smooth, animated stages.
class StayWizardScreen extends StatefulWidget {
  const StayWizardScreen({super.key});

  @override
  State<StayWizardScreen> createState() => _StayWizardScreenState();
}

class _StayWizardScreenState extends State<StayWizardScreen> {
  int _stage = 0; // 0..4 (covering all 17 Jajiga steps)
  bool _submitting = false;
  bool _uploading = false;

  // Stage 1: Steps 1–4 (Map, Address, Photos, About)
  final _titleCtrl = TextEditingController();
  final _provinceCtrl = TextEditingController(text: 'مازندران');
  final _cityCtrl = TextEditingController(text: 'رامسر');
  final _neighborhoodCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  double _lat = 36.9022;
  double _lng = 50.6584;
  final List<String> _images = [];

  // Stage 2: Steps 5–7 (Space, Kind, Region, Capacity, Sleeping Spaces)
  String _spaceType = kStaySpaceTypes.first;
  String _kind = 'villa';
  String _region = 'جنگلی';
  int _stdGuests = 4;
  int _maxGuests = 6;
  final _landAreaCtrl = TextEditingController(text: '250');
  final _buildAreaCtrl = TextEditingController(text: '120');
  int _bedrooms = 2;
  final List<Map<String, int>> _rooms = [
    {'single': 0, 'double': 1, 'traditional': 0, 'sofa': 0},
    {'single': 1, 'double': 0, 'traditional': 1, 'sofa': 0},
  ];
  final Map<String, int> _commonSpace = {'single': 0, 'double': 0, 'traditional': 2, 'sofa': 1};
  final _sleepNoteCtrl = TextEditingController();

  // Stage 3: Steps 8–9 (Amenities w/ conditional notes, Hygiene)
  final Set<String> _amenities = {'wifi', 'cooling', 'heating', 'parking'};
  final Map<String, TextEditingController> _amenityNoteCtrls = {};
  final _otherAmenitiesCtrl = TextEditingController();
  final Set<String> _hygiene = {'تعویض ملحفه (برای هر مهمان جدید)', 'شارژ مایع دستشویی یا صابون'};
  final _otherHygieneCtrl = TextEditingController();

  // Stage 4: Steps 10–12 (Check-in/out + 24h notice, Seasonal Rates, Discounts)
  int _minNights = 1;
  String _checkInFrom = '۱۴:۰۰';
  String _checkInTo = 'نامحدود';
  String _checkOut = '۱۱ صبح';
  final _nowruzCtrl = TextEditingController(text: '4500000');
  final _basePriceCtrl = TextEditingController(text: '2500000');
  final Map<String, Map<String, TextEditingController>> _seasonCtrls = {
    for (final s in kStaySeasons)
      s: {
        'mid': TextEditingController(text: '2500000'),
        'wknd': TextEditingController(text: '3500000'),
        'peak': TextEditingController(text: '4200000'),
      }
  };
  int _midTermDiscount = 10;
  int _longTermDiscount = 20;

  // Stage 5: Steps 13–17 (Safety, Rules, Cancel Policy, Ownership Docs, Terms)
  final Set<String> _safety = {'کپسول آتش‌نشانی', 'قفل ایمن درب ورودی'};
  final Map<String, bool> _rules = {
    'pets': false,
    'party': false,
    'smoking': false,
    'foreign': true,
  };
  final _rulesNoteCtrl = TextEditingController();
  String _cancelPolicy = 'balanced';
  String _ownershipType = 'سند مالکیت';
  String _ownershipDocUrl = '';
  bool _instantBook = false;
  bool _acceptTerms = false;

  static const _stageTitles = [
    'موقعیت، تصاویر و معرفی (۱–۴)',
    'مشخصات، ظرفیت و فضای خواب (۵–۷)',
    'امکانات و اقلام بهداشتی (۸–۹)',
    'ساعت تحویل، نرخ فصلی و تخفیف (۱۰–۱۲)',
    'ایمنی، مقررات، مدارک و تأیید (۱۳–۱۷)',
  ];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _provinceCtrl.dispose();
    _cityCtrl.dispose();
    _neighborhoodCtrl.dispose();
    _addressCtrl.dispose();
    _descCtrl.dispose();
    _landAreaCtrl.dispose();
    _buildAreaCtrl.dispose();
    _sleepNoteCtrl.dispose();
    _otherAmenitiesCtrl.dispose();
    _otherHygieneCtrl.dispose();
    _nowruzCtrl.dispose();
    _basePriceCtrl.dispose();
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

  Future<void> _openMapPicker() async {
    final res = await Navigator.push<DivarLocationResult>(
      context,
      MaterialPageRoute(
        builder: (_) => DivarMapPickerScreen(
          initialCity: _cityCtrl.text.trim(),
          initialNeighborhood: _neighborhoodCtrl.text.trim(),
          initialExact: true,
        ),
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _cityCtrl.text = res.city;
        _neighborhoodCtrl.text = res.neighborhood;
        _lat = res.lat;
        _lng = res.lng;
      });
    }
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
    if (_titleCtrl.text.trim().isEmpty || _cityCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('عنوان اقامتگاه و نام شهر الزامی است.')),
      );
      setState(() => _stage = 0);
      return;
    }
    if (!_acceptTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً قوانین و مقررات میزبانی کارا را تأیید کنید.')),
      );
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
      final payload = {
        'title': _titleCtrl.text.trim(),
        'kind': _kind,
        'city': _cityCtrl.text.trim(),
        'neighborhood': _neighborhoodCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'price_per_night': basePrice,
        'max_guests': _maxGuests,
        'amenities': _amenities.toList(),
        'images': _images,
        'specs': {
          'province': _provinceCtrl.text.trim(),
          'lat': _lat,
          'lng': _lng,
          'space_type': _spaceType,
          'region': _region,
          'standard_guests': _stdGuests,
          'land_area': int.tryParse(_landAreaCtrl.text.trim()) ?? 0,
          'building_area': int.tryParse(_buildAreaCtrl.text.trim()) ?? 0,
          'bedrooms': _bedrooms,
          'sleeping_spaces': {
            'rooms': _rooms,
            'common': _commonSpace,
            'note': _sleepNoteCtrl.text.trim(),
          },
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
          'discounts': {
            'mid_term_percent': _midTermDiscount,
            'long_term_percent': _longTermDiscount,
          },
          'safety_items': _safety.toList(),
          'rules': {
            ..._rules,
            'note': _rulesNoteCtrl.text.trim(),
          },
          'cancel_policy': _cancelPolicy,
          'ownership_type': _ownershipType,
          'ownership_doc': _ownershipDocUrl,
          'instant_book': _instantBook,
        },
      };
      await api.submitStay(payload);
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
              Text('ثبت موفق اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w800)),
            ],
          ),
          content: const Text(
            'اقامتگاه شما با موفقیت ثبت شد و پس از بررسی سریع مدیریت کارا منتشر می‌شود. نتیجه از طریق اعلان به شما اطلاع داده خواهد شد.',
            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, height: 1.6),
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, true);
              },
              child: const Text('متوجه شدم', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ثبت اقامتگاه انجام نشد. لطفاً دوباره تلاش کنید.')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final progress = (_stage + 1) / _stageTitles.length;

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text('ثبت اقامتگاه جدید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800)),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(_stageTitles[_stage],
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.primary)),
                    ),
                    Text('${stayFaNum(_stage + 1)} از ${stayFaNum(_stageTitles.length)}',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: c.cardBorder,
                      valueColor: AlwaysStoppedAnimation(c.primary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        child: ListView(
          key: ValueKey(_stage),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: switch (_stage) {
            0 => _buildStage1(c),
            1 => _buildStage2(c),
            2 => _buildStage3(c),
            3 => _buildStage4(c),
            _ => _buildStage5(c),
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.cardBorder)),
          ),
          child: Row(
            children: [
              if (_stage > 0) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _stage--),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.textPrimary,
                      side: BorderSide(color: c.cardBorder),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('قبلی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _submitting
                      ? null
                      : () {
                          if (_stage < _stageTitles.length - 1) {
                            setState(() => _stage++);
                          } else {
                            _submit();
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: _stage == _stageTitles.length - 1 ? const Color(0xFF10B981) : c.primary,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _submitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(
                          _stage == _stageTitles.length - 1 ? 'ثبت نهایی و ارسال برای تأیید' : 'مرحله بعدی',
                          style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(KaraColors c, String label, TextEditingController ctrl, {String hint = '', int maxLines = 1, int? maxLen, TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        maxLines: maxLines,
        maxLength: maxLen,
        keyboardType: type,
        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, color: c.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          labelStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], color: c.textSecondary, fontSize: 12.5),
          filled: true,
          fillColor: c.card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
        ),
      ),
    );
  }

  Widget _section(KaraColors c, String title, IconData icon) => Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 6),
        child: Row(
          children: [
            Icon(icon, size: 18, color: c.primary),
            const SizedBox(width: 6),
            Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, color: c.textPrimary)),
          ],
        ),
      );

  List<Widget> _buildStage1(KaraColors c) => [
        _section(c, 'عنوان و موقعیت روی نقشه (مرحله ۱)', Icons.location_on_rounded),
        _field(c, 'عنوان اقامتگاه', _titleCtrl, hint: 'مثال: ویلا دوبلکس استخردار در رامسر'),
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFEF4444).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.25)),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline_rounded, color: Color(0xFFEF4444), size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text('لوکیشن ثبت‌شده فقط پس از قطعی شدن رزرو برای مهمان ارسال می‌شود.',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: Color(0xFFEF4444))),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: _openMapPicker,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.primary.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(Icons.map_rounded, color: c.primary, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('انتخاب موقعیت دقیق روی نقشه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                      Text('${_cityCtrl.text}${_neighborhoodCtrl.text.isNotEmpty ? '، ${_neighborhoodCtrl.text}' : ''}  (${_lat.toStringAsFixed(3)}, ${_lng.toStringAsFixed(3)})',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, color: c.primary),
              ],
            ),
          ),
        ),
        _section(c, 'آدرس دقیق (مرحله ۲)', Icons.home_outlined),
        Row(
          children: [
            Expanded(child: _field(c, 'استان', _provinceCtrl)),
            const SizedBox(width: 10),
            Expanded(child: _field(c, 'شهر', _cityCtrl)),
          ],
        ),
        _field(c, 'محله / منطقه', _neighborhoodCtrl),
        _field(c, 'آدرس دقیق (فقط پس از رزرو نمایش داده می‌شود)', _addressCtrl, maxLines: 2, maxLen: 250),
        _section(c, 'تصاویر اقامتگاه (مرحله ۳)', Icons.photo_library_rounded),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ترجیحاً تصاویر افقی و باکیفیت از پذیرایی، اتاق‌ها، آشپزخانه و حیاط انتخاب کنید.',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
              const SizedBox(height: 10),
              if (_images.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(_images.length, (i) {
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: CachedNetworkImage(imageUrl: _images[i], width: 78, height: 78, fit: BoxFit.cover),
                        ),
                        Positioned(
                          top: 2,
                          left: 2,
                          child: InkWell(
                            onTap: () => setState(() => _images.removeAt(i)),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                              child: const Icon(Icons.close_rounded, color: Colors.white, size: 14),
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _uploading ? null : () => _pickImages(),
                  icon: _uploading
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.add_a_photo_rounded),
                  label: const Text('انتخاب عکس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _section(c, 'درباره اقامتگاه (مرحله ۴)', Icons.description_outlined),
        _field(c, 'توضیحات کامل، چشم‌انداز و فاصله تا جاذبه‌ها', _descCtrl, maxLines: 5, maxLen: 1000),
      ];

  List<Widget> _buildStage2(KaraColors c) => [
        _section(c, 'فضای اقامتگاه (مرحله ۵)', Icons.roofing_rounded),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kStaySpaceTypes.map((s) {
            final sel = _spaceType == s;
            return ChoiceChip(
              selected: sel,
              label: Text(s, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12)),
              onSelected: (_) => setState(() => _spaceType = s),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        _section(c, 'نوع اقامتگاه', Icons.villa_rounded),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kStayKinds.map((k) {
            final sel = _kind == k['key'];
            return ChoiceChip(
              selected: sel,
              label: Text(k['label']!, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12)),
              onSelected: (_) => setState(() => _kind = k['key']!),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        _section(c, 'منطقه اقامتگاه', Icons.terrain_rounded),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kStayRegions.map((r) {
            final sel = _region == r;
            return ChoiceChip(
              selected: sel,
              label: Text(r, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12)),
              onSelected: (_) => setState(() => _region = r),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        _section(c, 'ظرفیت و متراژ (مرحله ۶)', Icons.people_outline_rounded),
        _stepperTile(c, 'ظرفیت استاندارد', _stdGuests, (v) => setState(() {
              _stdGuests = v.clamp(1, 25);
              if (_maxGuests < _stdGuests) _maxGuests = _stdGuests;
            })),
        _stepperTile(c, 'حداکثر ظرفیت', _maxGuests, (v) => setState(() => _maxGuests = v.clamp(_stdGuests, 30))),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _field(c, 'متراژ زمین (متر)', _landAreaCtrl, type: TextInputType.number)),
            const SizedBox(width: 10),
            Expanded(child: _field(c, 'متراژ زیربنا (متر)', _buildAreaCtrl, type: TextInputType.number)),
          ],
        ),
        _section(c, 'فضای خواب و تخت‌ها (مرحله ۷)', Icons.bed_rounded),
        _stepperTile(c, 'تعداد اتاق خواب', _bedrooms, _syncBedrooms),
        const SizedBox(height: 8),
        ...List.generate(_rooms.length, (i) => _bedCard(c, 'اتاق ${stayFaNum(i + 1)}', _rooms[i])),
        _bedCard(c, 'فضای مشترک (پذیرایی)', _commonSpace),
        const SizedBox(height: 8),
        _field(c, 'توضیحات فضای خواب', _sleepNoteCtrl, maxLines: 2, maxLen: 250),
      ];

  Widget _stepperTile(KaraColors c, String label, int val, ValueChanged<int> onChanged) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
        child: Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700, color: c.textPrimary))),
            IconButton(onPressed: () => onChanged(val - 1), icon: Icon(Icons.remove_circle_outline_rounded, color: c.primary)),
            Text(stayFaNum(val), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
            IconButton(onPressed: () => onChanged(val + 1), icon: Icon(Icons.add_circle_outline_rounded, color: c.primary)),
          ],
        ),
      );

  Widget _bedCard(KaraColors c, String title, Map<String, int> data) {
    const labels = {'single': 'تخت یک نفره', 'double': 'تخت دو نفره', 'traditional': 'رختخواب سنتی', 'sofa': 'مبل تخت‌خواب‌شو'};
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.primary)),
          const SizedBox(height: 6),
          ...labels.entries.map((e) => Row(
                children: [
                  Expanded(child: Text(e.value, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary))),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => data[e.key] = ((data[e.key] ?? 0) - 1).clamp(0, 12)),
                    icon: const Icon(Icons.remove_rounded, size: 18),
                  ),
                  Text(stayFaNum(data[e.key] ?? 0), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800, color: c.textPrimary)),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => data[e.key] = ((data[e.key] ?? 0) + 1).clamp(0, 12)),
                    icon: const Icon(Icons.add_rounded, size: 18),
                  ),
                ],
              )),
        ],
      ),
    );
  }

  List<Widget> _buildStage3(KaraColors c) => [
        _section(c, 'امکانات اقامتگاه (مرحله ۸)', Icons.widgets_rounded),
        ...kStayAmenities.map((a) {
          final k = a['key'] as String;
          final on = _amenities.contains(k);
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? c.primary.withValues(alpha: 0.45) : c.cardBorder)),
            child: Column(
              children: [
                CheckboxListTile(
                  value: on,
                  activeColor: c.primary,
                  secondary: Icon(a['icon'] as IconData, color: on ? c.primary : c.textSecondary, size: 20),
                  title: Text(a['label'] as String, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: c.textPrimary)),
                  onChanged: (v) => setState(() => v == true ? _amenities.add(k) : _amenities.remove(k)),
                ),
                if (on)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: TextField(
                      controller: _noteCtrl(k),
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'توضیحات اختیاری درباره ${a['label']}',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
        const SizedBox(height: 8),
        _field(c, 'سایر امکانات', _otherAmenitiesCtrl),
        _section(c, 'اقلام بهداشتی (مرحله ۹)', Icons.clean_hands_rounded),
        ...kStayHygieneItems.map((h) => CheckboxListTile(
              value: _hygiene.contains(h),
              activeColor: c.primary,
              contentPadding: EdgeInsets.zero,
              title: Text(h, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary)),
              onChanged: (v) => setState(() => v == true ? _hygiene.add(h) : _hygiene.remove(h)),
            )),
        _field(c, 'سایر اقلام بهداشتی', _otherHygieneCtrl),
      ];

  List<Widget> _buildStage4(KaraColors c) => [
        _section(c, 'ساعات تحویل و تخلیه (مرحله ۱۰)', Icons.schedule_rounded),
        _stepperTile(c, 'حداقل مدت رزرو (شب)', _minNights, (v) => setState(() => _minNights = v.clamp(1, 14))),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _checkInFrom,
                decoration: InputDecoration(labelText: 'تحویل از', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                items: kStayCheckInTimes.skip(1).map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5)))).toList(),
                onChanged: (v) => setState(() => _checkInFrom = v ?? _checkInFrom),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _checkInTo,
                decoration: InputDecoration(labelText: 'تا', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                items: kStayCheckInTimes.map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5)))).toList(),
                onChanged: (v) => setState(() => _checkInTo = v ?? _checkInTo),
              ),
            ),
          ],
        ),
        if (_checkInTo == 'نامحدود')
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0EA5E9).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.35)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_rounded, color: Color(0xFF0EA5E9)),
                SizedBox(width: 8),
                Expanded(
                  child: Text('تحویل ۲۴ ساعته فعال شد. مهمانان می‌توانند حتی در رزرو شبانگاهی (نیمه‌شب تا ۴ صبح) مراجعه کنند.',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, height: 1.5, color: Color(0xFF0369A1))),
                ),
              ],
            ),
          ).animate().fadeIn(),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _checkOut,
          decoration: InputDecoration(labelText: 'زمان تخلیه', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
          items: kStayCheckOutTimes.map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5)))).toList(),
          onChanged: (v) => setState(() => _checkOut = v ?? _checkOut),
        ),
        const SizedBox(height: 14),
        _section(c, 'اجاره‌بها و نرخ فصلی (مرحله ۱۱)', Icons.payments_rounded),
        _field(c, 'نرخ پایه هر شب (تومان)', _basePriceCtrl, type: TextInputType.number),
        _field(c, 'نرخ ایام نوروز (تومان)', _nowruzCtrl, type: TextInputType.number),
        ...kStaySeasons.map((s) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
              child: ExpansionTile(
                title: Text('نرخ فصل $s', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                children: [
                  _field(c, 'وسط هفته (تومان)', _seasonCtrls[s]!['mid']!, type: TextInputType.number),
                  _field(c, 'آخر هفته و تعطیلات عادی (تومان)', _seasonCtrls[s]!['wknd']!, type: TextInputType.number),
                  _field(c, 'ایام پیک (تومان)', _seasonCtrls[s]!['peak']!, type: TextInputType.number),
                ],
              ),
            )),
        const SizedBox(height: 10),
        _section(c, 'تخفیف رزرو چندروزه (مرحله ۱۲)', Icons.discount_rounded),
        _stepperTile(c, 'تخفیف میان‌مدت (بیش از ۳ شب - درصد)', _midTermDiscount, (v) => setState(() => _midTermDiscount = v.clamp(0, 60))),
        _stepperTile(c, 'تخفیف بلندمدت (بیش از ۷ شب - درصد)', _longTermDiscount, (v) => setState(() => _longTermDiscount = v.clamp(0, 70))),
      ];

  List<Widget> _buildStage5(KaraColors c) => [
        _section(c, 'ایمنی اقامتگاه (مرحله ۱۳)', Icons.shield_rounded),
        ...kStaySafetyItems.map((s) => CheckboxListTile(
              value: _safety.contains(s),
              activeColor: c.primary,
              contentPadding: EdgeInsets.zero,
              title: Text(s, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary)),
              onChanged: (v) => setState(() => v == true ? _safety.add(s) : _safety.remove(s)),
            )),
        _section(c, 'مقررات اقامتگاه (مرحله ۱۴)', Icons.rule_rounded),
        _ruleSwitch(c, 'ورود حیوان خانگی مجاز است', 'pets'),
        _ruleSwitch(c, 'برگزاری مهمانی و مراسم مجاز است', 'party'),
        _ruleSwitch(c, 'استعمال دخانیات در فضا مجاز است', 'smoking'),
        _ruleSwitch(c, 'پذیرش مهمان خارجی مجاز است', 'foreign'),
        _field(c, 'توضیحات تکمیلی مقررات', _rulesNoteCtrl, maxLines: 2),
        _section(c, 'مقررات لغو رزرو (مرحله ۱۵)', Icons.event_busy_rounded),
        ...kStayCancelPolicies.map((p) {
          final sel = _cancelPolicy == p['key'];
          return GestureDetector(
            onTap: () => setState(() => _cancelPolicy = p['key']!),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: sel ? c.primary.withValues(alpha: 0.1) : c.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: sel ? c.primary : c.cardBorder, width: sel ? 1.8 : 1),
              ),
              child: Row(
                children: [
                  Icon(sel ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: sel ? c.primary : c.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('سیاست ${p['label']}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                        Text(p['desc']!, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 10),
        _section(c, 'مدارک مالکیت (مرحله ۱۶)', Icons.badge_rounded),
        DropdownButtonFormField<String>(
          initialValue: _ownershipType,
          decoration: InputDecoration(labelText: 'نوع مدرک', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
          items: const ['سند مالکیت', 'قولنامه معتبر', 'اجاره‌نامه با حق واگذاری', 'وکالت‌نامه']
              .map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5))))
              .toList(),
          onChanged: (v) => setState(() => _ownershipType = v ?? _ownershipType),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _uploading ? null : () => _pickImages(ownershipDoc: true),
          icon: const Icon(Icons.upload_file_rounded),
          label: Text(_ownershipDocUrl.isEmpty ? 'انتخاب تصویر مدرک مالکیت' : 'مدرک آپلود شد (تغییر تصویر)',
              style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          value: _instantBook,
          activeThumbColor: c.primary,
          contentPadding: EdgeInsets.zero,
          title: Text('فعال‌سازی رزرو فوری', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700, color: c.textPrimary)),
          subtitle: Text('مهمان بدون انتظار برای تأیید شما رزرو کند.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
          onChanged: (v) => setState(() => _instantBook = v),
        ),
        CheckboxListTile(
          value: _acceptTerms,
          activeColor: const Color(0xFF10B981),
          contentPadding: EdgeInsets.zero,
          title: Text('قوانین و مقررات میزبانی کارا را مطالعه کرده و می‌پذیرم (مرحله ۱۷).',
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
          onChanged: (v) => setState(() => _acceptTerms = v == true),
        ),
      ];

  Widget _ruleSwitch(KaraColors c, String label, String key) => SwitchListTile(
        value: _rules[key] ?? false,
        activeThumbColor: const Color(0xFF10B981),
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary)),
        onChanged: (v) => setState(() => _rules[key] = v),
      );
}
