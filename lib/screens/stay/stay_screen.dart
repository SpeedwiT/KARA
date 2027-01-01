import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import 'stay_chat_screen.dart';
import 'stay_data.dart';
import 'stay_detail_screen.dart';
import 'stay_wizard_screen.dart';

/// KARA Stays — standalone Jajiga-inspired accommodation hub with 4 animated tabs:
/// خانه · علاقه‌مندی‌ها · میزبان شوید · رزروهای من
class StayScreen extends StatefulWidget {
  const StayScreen({super.key});

  @override
  State<StayScreen> createState() => _StayScreenState();
}

class _StayScreenState extends State<StayScreen> {
  int _nav = 0; // 0: home, 1: favs, 2: host wizard shortcut, 3: bookings/chats
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _favs = [];
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _chats = [];
  List<String> _cities = [];
  List<StayCategory> _categories = List<StayCategory>.from(kStayCategories);
  List<StayDestination> _destinations = List<StayDestination>.from(kStayDestinations);
  String _city = '';
  String _selectedKind = '';
  String _selectedTag = '';
  String _lastMinuteCity = '';
  // Smart Jabama-style filters
  num? _minPrice;
  num? _maxPrice;
  int _minGuests = 0;
  String _sortMode = 'recommended'; // 'recommended' | 'cheapest' | 'expensive' | 'rating'
  bool _onlyInstantBook = false;
  bool _onlyDiscounted = false;
  final Set<String> _selectedAmenities = <String>{};
  String _favFilter = 'all';
  int _bookSub = 0; // 0: bookings, 1: chats
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;

  // Live countdown timer for Last-Minute Deals
  Timer? _countdownTimer;
  Duration _remaining = const Duration(hours: 3, minutes: 29, seconds: 45);
  late final ValueNotifier<Duration> _remainingN = ValueNotifier<Duration>(_remaining);

  @override
  void initState() {
    super.initState();
    _load();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining.inSeconds > 1) {
        _remaining = Duration(seconds: _remaining.inSeconds - 1);
      } else {
        _remaining = const Duration(hours: 4);
      }
      // Update ONLY the 3 countdown boxes — never rebuild the whole 1,450-line StayScreen!
      _remainingN.value = _remaining;
    });
  }

  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      precacheImage(const AssetImage('assets/stays/hero_banner.jpg'), context);
      for (final d in kStayDestinations) {
        if (d.assetPath.isNotEmpty) {
          precacheImage(AssetImage(d.assetPath), context);
        }
      }
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _remainingN.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _toList(dynamic v) {
    if (v is List) return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    return [];
  }

  num? _parseStayNum(String raw) {
    final cleaned = raw
        .replaceAll(',', '')
        .replaceAll('٬', '')
        .replaceAll(' ', '')
        .replaceAll('۰', '0')
        .replaceAll('۱', '1')
        .replaceAll('۲', '2')
        .replaceAll('۳', '3')
        .replaceAll('۴', '4')
        .replaceAll('۵', '5')
        .replaceAll('۶', '6')
        .replaceAll('۷', '7')
        .replaceAll('۸', '8')
        .replaceAll('۹', '9');
    if (cleaned.isEmpty) return null;
    return num.tryParse(cleaned);
  }

  int get _activeStayFilterCount {
    var count = 0;
    if (_minPrice != null || _maxPrice != null) count++;
    if (_minGuests > 0) count++;
    if (_sortMode != 'recommended') count++;
    if (_onlyInstantBook) count++;
    if (_onlyDiscounted) count++;
    if (_selectedAmenities.isNotEmpty) count += _selectedAmenities.length;
    return count;
  }

  List<Map<String, dynamic>> _applyStayFilters(
    List<Map<String, dynamic>> source, {
    num? minPrice,
    num? maxPrice,
    int? minGuests,
    String? sortMode,
    bool? onlyInstantBook,
    bool? onlyDiscounted,
    Set<String>? amenities,
  }) {
    final minP = minPrice;
    final maxP = maxPrice;
    final guests = minGuests ?? _minGuests;
    final sort = sortMode ?? _sortMode;
    final instant = onlyInstantBook ?? _onlyInstantBook;
    final disc = onlyDiscounted ?? _onlyDiscounted;
    final ams = amenities ?? _selectedAmenities;
    final out = source.where((x) {
      final price = num.tryParse('${x['price_per_night'] ?? 0}') ?? 0;
      if (minP != null && price < minP) return false;
      if (maxP != null && price > maxP) return false;
      if (guests > 0) {
        final cap = int.tryParse('${x['max_guests'] ?? x['capacity'] ?? 0}') ?? 0;
        if (cap > 0 && cap < guests) return false;
      }
      if (instant && x['instant_book'] != true) return false;
      if (disc) {
        final hasDeal = x['last_minute'] == true || (int.tryParse('${x['discount_percent'] ?? 0}') ?? 0) > 0;
        if (!hasDeal) return false;
      }
      if (ams.isNotEmpty) {
        final rawAm = x['amenities'];
        final amList = rawAm is List ? rawAm.map((e) => '$e'.toLowerCase()).toSet() : <String>{};
        for (final key in ams) {
          final hasDirect = x[key] == true;
          final hasInList = amList.any((s) => s.contains(key));
          if (!hasDirect && !hasInList) return false;
        }
      }
      return true;
    }).toList();
    if (sort == 'cheapest') {
      out.sort((a, b) => (num.tryParse('${a['price_per_night']}') ?? 0).compareTo(num.tryParse('${b['price_per_night']}') ?? 0));
    } else if (sort == 'expensive') {
      out.sort((a, b) => (num.tryParse('${b['price_per_night']}') ?? 0).compareTo(num.tryParse('${a['price_per_night']}') ?? 0));
    } else if (sort == 'rating') {
      out.sort((a, b) => (num.tryParse('${b['rating'] ?? 0}') ?? 0).compareTo(num.tryParse('${a['rating'] ?? 0}') ?? 0));
    }
    return out;
  }

  void _clearStayFilters() {
    setState(() {
      _minPrice = null;
      _maxPrice = null;
      _minGuests = 0;
      _sortMode = 'recommended';
      _onlyInstantBook = false;
      _onlyDiscounted = false;
      _selectedAmenities.clear();
    });
  }

  void _openStayFilterSheet() {
    final c = KaraColors.of(context);
    final minCtrl = TextEditingController(text: _minPrice != null ? '${_minPrice!.round()}' : '');
    final maxCtrl = TextEditingController(text: _maxPrice != null ? '${_maxPrice!.round()}' : '');
    int localGuests = _minGuests;
    String localSort = _sortMode;
    bool localInstant = _onlyInstantBook;
    bool localDisc = _onlyDiscounted;
    final localAm = Set<String>.from(_selectedAmenities);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final minP = _parseStayNum(minCtrl.text);
          final maxP = _parseStayNum(maxCtrl.text);
          final previewCount = _applyStayFilters(
            _items,
            minPrice: minP,
            maxPrice: maxP,
            minGuests: localGuests,
            sortMode: localSort,
            onlyInstantBook: localInstant,
            onlyDiscounted: localDisc,
            amenities: localAm,
          ).length;

          Widget box(String title, IconData icon, Widget child) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 17, color: const Color(0xFFF59E0B)),
                        const SizedBox(width: 7),
                        Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    child,
                  ],
                ),
              );

          Widget pill(String label, bool sel, VoidCallback onTap) => InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: sel ? const Color(0xFFF59E0B).withValues(alpha: 0.18) : c.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: sel ? const Color(0xFFF59E0B) : c.cardBorder, width: sel ? 1.4 : 1),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: sel ? FontWeight.w900 : FontWeight.w600, color: sel ? const Color(0xFFD97706) : c.textPrimary),
                  ),
                ),
              );

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                border: Border(top: BorderSide(color: c.cardBorder)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(color: const Color(0xFFFACC15).withValues(alpha: 0.22), borderRadius: BorderRadius.circular(11)),
                          child: const Icon(Icons.tune_rounded, color: Color(0xFFD97706), size: 18),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('فیلترهای هوشمند اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
                        ),
                        TextButton(
                          onPressed: () {
                            setS(() {
                              minCtrl.clear();
                              maxCtrl.clear();
                              localGuests = 0;
                              localSort = 'recommended';
                              localInstant = false;
                              localDisc = false;
                              localAm.clear();
                            });
                          },
                          child: const Text('پاک کردن همه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFD97706))),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: c.cardBorder),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                      child: Column(
                        children: [
                          box(
                            'مرتب‌سازی نتایج',
                            Icons.sort_rounded,
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                pill('پیشنهادی', localSort == 'recommended', () => setS(() => localSort = 'recommended')),
                                pill('ارزان‌ترین', localSort == 'cheapest', () => setS(() => localSort = 'cheapest')),
                                pill('گران‌ترین', localSort == 'expensive', () => setS(() => localSort = 'expensive')),
                                pill('بیشترین امتیاز', localSort == 'rating', () => setS(() => localSort = 'rating')),
                              ],
                            ),
                          ),
                          box(
                            'قیمت هر شب (تومان)',
                            Icons.payments_outlined,
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: minCtrl,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setS(() {}),
                                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
                                        decoration: InputDecoration(
                                          labelText: 'از مبلغ',
                                          hintText: 'مثلاً 1000000',
                                          isDense: true,
                                          filled: true,
                                          fillColor: c.surface,
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                                        ),
                                      ),
                                    ),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 8),
                                      child: Text('تا', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800)),
                                    ),
                                    Expanded(
                                      child: TextField(
                                        controller: maxCtrl,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setS(() {}),
                                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
                                        decoration: InputDecoration(
                                          labelText: 'تا مبلغ',
                                          hintText: 'مثلاً 5000000',
                                          isDense: true,
                                          filled: true,
                                          fillColor: c.surface,
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: [
                                    pill('زیر ۱.۵ میلیون', minP == null && maxP == 1500000, () {
                                      setS(() {
                                        minCtrl.clear();
                                        maxCtrl.text = '1500000';
                                      });
                                    }),
                                    pill('۱.۵ تا ۳ میلیون', minP == 1500000 && maxP == 3000000, () {
                                      setS(() {
                                        minCtrl.text = '1500000';
                                        maxCtrl.text = '3000000';
                                      });
                                    }),
                                    pill('۳ تا ۶ میلیون', minP == 3000000 && maxP == 6000000, () {
                                      setS(() {
                                        minCtrl.text = '3000000';
                                        maxCtrl.text = '6000000';
                                      });
                                    }),
                                    pill('بالای ۶ میلیون', minP == 6000000 && maxP == null, () {
                                      setS(() {
                                        minCtrl.text = '6000000';
                                        maxCtrl.clear();
                                      });
                                    }),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          box(
                            'تعداد نفرات',
                            Icons.groups_rounded,
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    localGuests == 0 ? 'مهم نیست' : 'حداقل ${stayFaNum(localGuests)} نفر',
                                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary),
                                  ),
                                ),
                                IconButton(
                                  onPressed: localGuests > 0 ? () => setS(() => localGuests--) : null,
                                  icon: const Icon(Icons.remove_circle_outline_rounded),
                                ),
                                Text(stayFaNum(localGuests), style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w900, fontSize: 15)),
                                IconButton(
                                  onPressed: () => setS(() => localGuests++),
                                  icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFFD97706)),
                                ),
                              ],
                            ),
                          ),
                          box(
                            'امکانات محبوب',
                            Icons.pool_rounded,
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final am in const [
                                  ('pool', 'استخر'),
                                  ('wifi', 'اینترنت WiFi'),
                                  ('parking', 'پارکینگ'),
                                  ('bbq', 'باربیکیو'),
                                  ('jacuzzi', 'جکوزی'),
                                ])
                                  pill(am.$2, localAm.contains(am.$1), () {
                                    setS(() {
                                      if (!localAm.add(am.$1)) localAm.remove(am.$1);
                                    });
                                  }),
                              ],
                            ),
                          ),
                          box(
                            'گزینه‌های ویژه رزرو',
                            Icons.bolt_rounded,
                            Column(
                              children: [
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  activeColor: const Color(0xFFD97706),
                                  title: Text('فقط رزرو فوری (تأیید آنی)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                  value: localInstant,
                                  onChanged: (v) => setS(() => localInstant = v),
                                ),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  activeColor: const Color(0xFFD97706),
                                  title: Text('فقط تخفیف‌دار و لحظه آخری', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                  value: localDisc,
                                  onChanged: (v) => setS(() => localDisc = v),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A),
                            foregroundColor: const Color(0xFFFDE047),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () {
                            setState(() {
                              _minPrice = _parseStayNum(minCtrl.text);
                              _maxPrice = _parseStayNum(maxCtrl.text);
                              _minGuests = localGuests;
                              _sortMode = localSort;
                              _onlyInstantBook = localInstant;
                              _onlyDiscounted = localDisc;
                              _selectedAmenities
                                ..clear()
                                ..addAll(localAm);
                            });
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.check_rounded, size: 20),
                          label: Text(
                            'مشاهده ${stayFaNum(previewCount)} اقامتگاه',
                            style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900),
                          ),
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
    ).whenComplete(() {
      minCtrl.dispose();
      maxCtrl.dispose();
    });
  }

  Widget _activeStayFilterChips(KaraColors c) {
    final chips = <Widget>[];
    Widget chip(String label, VoidCallback onRemove) => Padding(
          padding: const EdgeInsets.only(left: 6),
          child: InputChip(
            label: Text(label, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFB45309))),
            backgroundColor: const Color(0xFFFACC15).withValues(alpha: 0.16),
            side: const BorderSide(color: Color(0xFFF59E0B)),
            deleteIconColor: const Color(0xFFB45309),
            onDeleted: onRemove,
            visualDensity: VisualDensity.compact,
          ),
        );
    if (_sortMode == 'cheapest') chips.add(chip('ارزان‌ترین', () => setState(() => _sortMode = 'recommended')));
    if (_sortMode == 'expensive') chips.add(chip('گران‌ترین', () => setState(() => _sortMode = 'recommended')));
    if (_sortMode == 'rating') chips.add(chip('بیشترین امتیاز', () => setState(() => _sortMode = 'recommended')));
    if (_minPrice != null || _maxPrice != null) {
      final f = _minPrice != null ? 'از ${stayFaNum(_minPrice!.round())}' : '';
      final t = _maxPrice != null ? 'تا ${stayFaNum(_maxPrice!.round())}' : '';
      chips.add(chip('قیمت $f $t'.trim(), () => setState(() {
            _minPrice = null;
            _maxPrice = null;
          })));
    }
    if (_minGuests > 0) chips.add(chip('حداقل ${stayFaNum(_minGuests)} نفر', () => setState(() => _minGuests = 0)));
    if (_onlyInstantBook) chips.add(chip('رزرو فوری', () => setState(() => _onlyInstantBook = false)));
    if (_onlyDiscounted) chips.add(chip('تخفیف‌دار', () => setState(() => _onlyDiscounted = false)));
    const amLabels = <String, String>{
      'pool': 'استخر',
      'wifi': 'اینترنت WiFi',
      'parking': 'پارکینگ',
      'bbq': 'باربیکیو',
      'jacuzzi': 'جکوزی',
    };
    for (final key in _selectedAmenities) {
      chips.add(chip(amLabels[key] ?? key, () => setState(() => _selectedAmenities.remove(key))));
    }
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            ...chips,
            TextButton(
              onPressed: _clearStayFilters,
              child: Text('پاک کردن همه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      setState(() {
        _loading = false;
        _error = 'برای دیدن اقامتگاه‌ها و رزرو، ابتدا وارد حساب خود شوید.';
      });
      return;
    }
    try {
      final data = await app.api.getHotels(
        city: _city.isEmpty ? null : _city,
        kind: _selectedKind.isEmpty ? null : _selectedKind,
        tag: _selectedTag.isEmpty ? null : _selectedTag,
        q: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _items = _toList(data['items']);
        _cities = (data['cities'] is List) ? (data['cities'] as List).map((e) => '$e').toList() : [];
        _error = null;
        _loading = false;
      });
      _loadExtras();
      _loadShowcase();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'دریافت اقامتگاه‌ها ممکن نشد. اتصال اینترنت را بررسی کنید.';
      });
    }
  }

  Future<void> _loadShowcase() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/stays/showcase');
      if (!mounted) return;
      final rawCats = res['categories'];
      final rawDests = res['destinations'];
      final nextCats = <StayCategory>[];
      if (rawCats is List && rawCats.isNotEmpty) {
        for (final item in rawCats) {
          if (item is! Map) continue;
          final label = '${item['label'] ?? ''}'.trim();
          if (label.isEmpty) continue;
          nextCats.add(StayCategory(
            key: '${item['key'] ?? label}'.trim(),
            label: label,
            icon: stayIconFromKey('${item['icon'] ?? 'cabin'}'),
            color: stayColorFromHex('${item['color'] ?? '#F59E0B'}', const Color(0xFFF59E0B)),
            isTag: item['is_tag'] == true,
          ));
        }
      }
      final nextDests = <StayDestination>[];
      if (rawDests is List && rawDests.isNotEmpty) {
        for (final item in rawDests) {
          if (item is! Map) continue;
          final city = '${item['city'] ?? ''}'.trim();
          if (city.isEmpty) continue;
          final col = stayColorFromHex('${item['color'] ?? '#0EA5E9'}');
          nextDests.add(StayDestination(
            city,
            '${item['subtitle'] ?? 'اجاره ویلا در'}'.trim(),
            col,
            col.withValues(alpha: 0.72),
            stayIconFromKey('${item['icon'] ?? 'location_city'}'),
            assetPath: '${item['asset_path'] ?? ''}'.trim(),
            imageUrl: '${item['image_url'] ?? ''}'.trim(),
          ));
        }
      }
      setState(() {
        if (nextCats.isNotEmpty) _categories = nextCats;
        if (nextDests.isNotEmpty) _destinations = nextDests;
      });
    } catch (_) {}
  }

  Future<void> _loadExtras() async {
    final api = context.read<AppProvider>().api;
    try {
      final b = await api.getBookings();
      if (mounted) setState(() => _bookings = _toList(b['items']));
    } catch (_) {}
    try {
      final f = await api.getStayFavorites();
      if (mounted) setState(() => _favs = _toList(f['items']));
    } catch (_) {}
    try {
      final ch = await api.getStayChats();
      if (mounted) setState(() => _chats = _toList(ch['items']));
    } catch (_) {}
  }

  Future<void> _toggleFav(Map<String, dynamic> item) async {
    final id = int.tryParse('${item['id']}') ?? 0;
    if (id <= 0) return;
    final next = !(item['favorite'] == true);
    setState(() => item['favorite'] = next);
    try {
      await context.read<AppProvider>().api.toggleStayFavorite(id);
      _loadExtras();
      _loadShowcase();
    } catch (_) {
      if (mounted) setState(() => item['favorite'] = !next);
    }
  }

  void _openDetail(Map<String, dynamic> item) async {
    final id = int.tryParse('${item['id']}') ?? 0;
    if (id <= 0) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StayDetailScreen(listingId: id, initialData: item)),
    );
    _load();
  }

  void _openWizard() async {
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const StayWizardScreen()),
    );
    if (added == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : _error != null
              ? _errorView(c)
              : IndexedStack(
                  index: _nav == 2 ? 0 : (_nav == 3 ? 2 : _nav),
                  children: [
                    _buildHome(c),
                    _buildFavorites(c),
                    _buildBookingsAndChats(c),
                  ],
                ),
      extendBody: true,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                height: 66,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: c.surface.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: c.cardBorder.withValues(alpha: 0.9), width: 1.2),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 22, offset: const Offset(0, 8)),
                    BoxShadow(color: c.primary.withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 2)),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final segW = box.maxWidth / 4;
                    final pillIdx = _nav.clamp(0, 3);
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutBack,
                          top: 0,
                          bottom: 0,
                          right: pillIdx * segW,
                          width: segW,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 10, offset: const Offset(0, 3)),
                              ],
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Row(
                            children: [
                              _navBtn(c, 0, Icons.home_rounded, 'خانه'),
                              _navBtn(c, 1, Icons.favorite_rounded, 'علاقه‌مندی'),
                              _navBtn(c, 2, Icons.add_home_work_rounded, 'میزبان شوید', accent: true),
                              _navBtn(c, 3, Icons.luggage_rounded, 'رزرو و چت'),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navBtn(KaraColors c, int idx, IconData icon, String label, {bool accent = false}) {
    final sel = _nav == idx;
    final tint = sel ? const Color(0xFFFACC15) : (accent ? const Color(0xFFD97706) : c.textSecondary);
    final unread = idx == 3 ? _chats.fold<int>(0, (s, ch) => s + (int.tryParse('${ch['unread'] ?? 0}') ?? 0)) : 0;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (idx == 2) {
            _openWizard();
          } else {
            setState(() => _nav = idx);
            if (idx == 1 || idx == 3) _loadExtras();
          }
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: sel ? 1.12 : 1.0,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutBack,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 22, color: tint),
                  if (unread > 0)
                    Positioned(
                      top: -3,
                      left: -5,
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontFamilyFallback: const ['Shabnam'],
                fontSize: 10,
                fontWeight: sel || accent ? FontWeight.w800 : FontWeight.w600,
                color: sel ? Colors.white : tint,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorView(KaraColors c) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 52, color: c.textSecondary),
              const SizedBox(height: 10),
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], color: c.textSecondary)),
              const SizedBox(height: 14),
              FilledButton(onPressed: _load, child: const Text('تلاش مجدد')),
            ],
          ),
        ),
      );

  Widget _buildHome(KaraColors c) {
    final filtered = _applyStayFilters(_items);
    final premium = filtered.where((x) => x['premium'] == true).toList();
    final lastMin = filtered.where((x) {
      final hasDeal = (x['last_minute'] == true) || ((int.tryParse('${x['discount_percent'] ?? 0}') ?? 0) > 0);
      if (!hasDeal) return false;
      if (_lastMinuteCity.isNotEmpty) return '${x['city']}' == _lastMinuteCity;
      return true;
    }).toList();
    final special = filtered.where((x) => x['special'] == true).toList();
    final economy = _sortMode == 'recommended'
        ? ([...filtered]..sort((a, b) => (num.tryParse('${a['price_per_night']}') ?? 0).compareTo(num.tryParse('${b['price_per_night']}') ?? 0)))
        : filtered;

    final hh = _remaining.inHours.toString().padLeft(2, '0');
    final mm = (_remaining.inMinutes % 60).toString().padLeft(2, '0');
    final ss = (_remaining.inSeconds % 60).toString().padLeft(2, '0');

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          // Scenic Hero Header with real forest villa photo & KARA slogan
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 228,
                width: double.infinity,
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/stays/hero_banner.jpg',
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      cacheWidth: 960,
                      errorBuilder: (_, __, ___) => const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF312E81)],
                          ),
                        ),
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x880F172A), Color(0x550F172A), Color(0xCC0F172A)],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 42, 12, 34),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                onPressed: () => Navigator.maybePop(context),
                                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                              ),
                              const Expanded(
                                child: Text(
                                  'اقامتگاه‌های کارا',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white),
                                ),
                              ),
                              IconButton(
                                onPressed: _openWizard,
                                tooltip: 'ثبت اقامتگاه',
                                icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFFFACC15)),
                              ),
                            ],
                          ),
                          const Spacer(),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'با کارا، هر جایی خونه‌ی توئه ✨',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontFamilyFallback: ['Shabnam'],
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFFDE047),
                                shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                              ),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.fromLTRB(10, 3, 10, 0),
                            child: Text(
                              'اجاره ویلا، کلبه سوئیسی و بومگردی در سراسر ایران',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: -24,
                child: Material(
                  elevation: 8,
                  shadowColor: Colors.black.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                  child: TextField(
                    controller: _searchCtrl,
                    onSubmitted: (_) => _load(),
                    style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'میخوای کجا بری؟ (شهر، ویلا، کلبه...)',
                      hintStyle: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, color: Colors.black54),
                      prefixIcon: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(color: Color(0xFFFACC15), shape: BoxShape.circle),
                          child: const Icon(Icons.search_rounded, color: Color(0xFF0F172A), size: 19),
                        ),
                      ),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_city.isNotEmpty || _selectedKind.isNotEmpty || _selectedTag.isNotEmpty || _searchCtrl.text.isNotEmpty)
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _city = '';
                                  _selectedKind = '';
                                  _selectedTag = '';
                                  _searchCtrl.clear();
                                });
                                _load();
                              },
                              icon: const Icon(Icons.close_rounded, color: Colors.black54, size: 19),
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(6),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(99),
                              onTap: _openStayFilterSheet,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: _activeStayFilterCount > 0 ? const Color(0xFF0F172A) : const Color(0xFFFACC15).withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.tune_rounded, size: 15, color: _activeStayFilterCount > 0 ? const Color(0xFFFDE047) : const Color(0xFF0F172A)),
                                    const SizedBox(width: 4),
                                    Text(
                                      _activeStayFilterCount > 0 ? 'فیلتر (${stayFaNum(_activeStayFilterCount)})' : 'فیلتر',
                                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w900, color: _activeStayFilterCount > 0 ? const Color(0xFFFDE047) : const Color(0xFF0F172A)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
                    ),
                  ),
                ),
              ),
            ],
          ).animate().fadeIn(duration: 280.ms),
          const SizedBox(height: 38),
          _activeStayFilterChips(c),
          // Category carousel
          SizedBox(
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final cat = _categories[i];
                final sel = (cat.isTag ? _selectedTag == cat.key : _selectedKind == cat.key);
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (cat.isTag) {
                        _selectedTag = sel ? '' : cat.key;
                        _selectedKind = '';
                      } else {
                        _selectedKind = sel ? '' : cat.key;
                        _selectedTag = '';
                      }
                    });
                    _load();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 82,
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                    decoration: BoxDecoration(
                      color: sel ? cat.color.withValues(alpha: 0.16) : c.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: sel ? cat.color : c.cardBorder, width: sel ? 1.8 : 1),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(cat.icon, color: cat.color, size: 26),
                        const SizedBox(height: 5),
                        Text(cat.label, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
          // Popular destinations with real city landmark photography
          _header(c, 'مقاصد پرطرفدار'),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: _destinations.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final d = _destinations[i];
                final sel = _city == d.city;
                return GestureDetector(
                  onTap: () {
                    setState(() => _city = sel ? '' : d.city);
                    _load();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 124,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: sel ? const Color(0xFFFACC15) : c.cardBorder, width: sel ? 2.5 : 1),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4)),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (d.imageUrl.isNotEmpty)
                          CachedNetworkImage(
                            imageUrl: context.read<AppProvider>().resolveMediaUrl(d.imageUrl),
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => DecoratedBox(
                              decoration: BoxDecoration(gradient: LinearGradient(colors: [d.start, d.end])),
                              child: Center(child: Icon(d.icon, color: Colors.white.withValues(alpha: 0.35), size: 54)),
                            ),
                          )
                        else if (d.assetPath.isNotEmpty)
                          Image.asset(
                            d.assetPath,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            cacheWidth: 360,
                            errorBuilder: (_, __, ___) => DecoratedBox(
                              decoration: BoxDecoration(gradient: LinearGradient(colors: [d.start, d.end])),
                            ),
                          )
                        else
                          DecoratedBox(
                            decoration: BoxDecoration(gradient: LinearGradient(colors: [d.start, d.end])),
                            child: Center(child: Icon(d.icon, color: Colors.white.withValues(alpha: 0.35), size: 54)),
                          ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Color(0xBB0F172A)],
                            ),
                          ),
                        ),
                        Positioned(
                          right: 10,
                          left: 10,
                          bottom: 10,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(d.subtitle, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9.5, color: Colors.white70)),
                              Text(d.city, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          // Last-minute deals with live countdown
          if (lastMin.isNotEmpty) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [const Color(0xFFF59E0B).withValues(alpha: 0.22), const Color(0xFFF97316).withValues(alpha: 0.12)]),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('تخفیف لحظه آخری', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900, color: c.textPrimary)),
                              Text('برای امروز و فردا با تخفیف ویژه رزرو کن', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                            ],
                          ),
                        ),
                        RepaintBoundary(
                          child: ValueListenableBuilder<Duration>(
                            valueListenable: _remainingN,
                            builder: (_, d, __) {
                              final h = d.inHours.toString().padLeft(2, '0');
                              final m = (d.inMinutes % 60).toString().padLeft(2, '0');
                              final s = (d.inSeconds % 60).toString().padLeft(2, '0');
                              return Row(
                                children: [
                                  _tickBox(s),
                                  const Text(' : ', style: TextStyle(fontWeight: FontWeight.w900)),
                                  _tickBox(m),
                                  const Text(' : ', style: TextStyle(fontWeight: FontWeight.w900)),
                                  _tickBox(h),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_cities.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 32,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        children: [
                          _dealChip(c, 'همه شهرها', _lastMinuteCity.isEmpty, () => setState(() => _lastMinuteCity = '')),
                          ..._cities.map((ct) => _dealChip(c, ct, _lastMinuteCity == ct, () => setState(() => _lastMinuteCity = ct))),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _horizontalStayList(c, lastMin),
                ],
              ),
            ),
          ],
          if (premium.isNotEmpty) ...[
            const SizedBox(height: 18),
            _header(c, 'اقامتگاه‌های ممتاز'),
            _horizontalStayList(c, premium),
          ],
          if (special.isNotEmpty) ...[
            const SizedBox(height: 18),
            _header(c, 'اقامتگاه‌های خاص'),
            _horizontalStayList(c, special),
          ],
          const SizedBox(height: 18),
          _header(c, filtered.isEmpty ? 'نتیجه‌ای یافت نشد' : 'همه اقامتگاه‌ها (${stayFaNum(filtered.length)})'),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.villa_outlined, size: 48, color: c.textSecondary.withValues(alpha: 0.5)),
                    const SizedBox(height: 8),
                    Text('اقامتگاهی با این فیلتر پیدا نشد.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], color: c.textSecondary)),
                  ],
                ),
              ),
            )
          else
            ...economy.map((item) => Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: _stayCard(c, item, fullWidth: true),
                )),
        ],
      ),
    );
  }

  Widget _tickBox(String val) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(6)),
        child: Text(stayFaNum(val), style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white)),
      );

  Widget _dealChip(KaraColors c, String label, bool sel, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: ChoiceChip(
          selected: sel,
          onSelected: (_) => onTap(),
          selectedColor: const Color(0xFF0F172A),
          label: Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: sel ? Colors.white : c.textPrimary)),
        ),
      );

  Widget _header(KaraColors c, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
      );

  Widget _horizontalStayList(KaraColors c, List<Map<String, dynamic>> list) => SizedBox(
        height: 248,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) => _stayCard(c, list[i], fullWidth: false),
        ),
      );

  Widget _stayCard(KaraColors c, Map<String, dynamic> item, {required bool fullWidth}) {
    final images = (item['images'] is List) ? (item['images'] as List).map((e) => '$e').where((e) => e.isNotEmpty).toList() : <String>[];
    final cover = images.isNotEmpty ? images.first : '';
    final price = num.tryParse('${item['price_per_night'] ?? 0}') ?? 0;
    final oldPrice = num.tryParse('${item['old_price'] ?? 0}') ?? 0;
    final disc = int.tryParse('${item['discount_percent'] ?? 0}') ?? 0;
    final rating = double.tryParse('${item['rating'] ?? 0}') ?? 0;
    final fav = item['favorite'] == true;
    final premium = item['premium'] == true;
    final instant = item['instant_book'] == true;

    return GestureDetector(
      onTap: () => _openDetail(item),
      child: Container(
        width: fullWidth ? double.infinity : 250,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: fullWidth ? 180 : 144,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  cover.isNotEmpty
                      ? Hero(
                          tag: 'stay-${item['id']}-0',
                          child: CachedNetworkImage(imageUrl: cover, fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Container(color: c.surface, child: Icon(Icons.villa_rounded, size: 42, color: c.textSecondary))),
                        )
                      : Container(color: c.surface, child: Icon(Icons.villa_rounded, size: 42, color: c.textSecondary)),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: InkWell(
                      onTap: () => _toggleFav(item),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                        child: Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 18, color: fav ? const Color(0xFFEF4444) : Colors.white),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (premium) _pill('ممتاز', const Color(0xFFF59E0B)),
                        if (instant) ...[const SizedBox(height: 4), _pill('رزرو فوری', const Color(0xFF10B981))],
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (oldPrice > price && disc > 0)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(5)),
                                  child: Text('${stayFaNum(disc)}٪', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white)),
                                ),
                                const SizedBox(width: 4),
                                Text(stayToman(oldPrice), style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9.5, decoration: TextDecoration.lineThrough, color: Colors.white70)),
                              ],
                            ),
                          Text('از ${stayToman(price)}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${item['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${stayFaNum(item['bedrooms'] ?? 1)} خوابه · تا ${stayFaNum(item['max_guests'] ?? 4)} مهمان · ${item['city'] ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                        ),
                      ),
                      const Icon(Icons.star_rounded, size: 14, color: Color(0xFFF59E0B)),
                      Text(stayFaNum(rating), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pill(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
        child: Text(label, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white)),
      );

  Widget _buildFavorites(KaraColors c) {
    final filteredFavs = _favs.where((item) {
      if (_favFilter == 'premium') return item['premium'] == true || item['featured'] == true;
      if (_favFilter == 'instant') return item['instant_book'] == true;
      if (_favFilter == 'discount') return (int.tryParse('${item['discount_percent'] ?? 0}') ?? 0) > 0;
      return true;
    }).toList();
    final chips = <({String id, String label})>[
      (id: 'all', label: 'همه (${stayFaNum(_favs.length)})'),
      (id: 'premium', label: 'ممتاز'),
      (id: 'instant', label: 'رزرو فوری'),
      (id: 'discount', label: 'تخفیف‌دار'),
    ];
    return Scaffold(
      backgroundColor: c.bg,
      body: Column(
        children: [
          // Sleek animated header banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 48, 16, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFFBE123C), Color(0xFFEF4444), Color(0xFFF97316)],
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => setState(() => _nav = 0),
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                ),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 22)
                      .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                      .scale(begin: const Offset(0.92, 0.92), end: const Offset(1.12, 1.12), duration: 1200.ms, curve: Curves.easeInOut),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('علاقه‌مندی‌های من', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                      Text('اقامتگاه‌های نشان‌شده برای سفر بعدی شما', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Colors.white70)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text('${stayFaNum(_favs.length)} مورد', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 240.ms),
          if (_favs.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: chips.length,
                separatorBuilder: (_, __) => const SizedBox(width: 7),
                itemBuilder: (_, i) {
                  final ch = chips[i];
                  final sel = _favFilter == ch.id;
                  return GestureDetector(
                    onTap: () => setState(() => _favFilter = ch.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFFEF4444) : c.card,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: sel ? const Color(0xFFEF4444) : c.cardBorder),
                      ),
                      child: Text(
                        ch.label,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: sel ? Colors.white : c.textPrimary),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          Expanded(
            child: _favs.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.25)),
                            ),
                            child: const Icon(Icons.favorite_border_rounded, size: 46, color: Color(0xFFEF4444))
                                .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                                .scale(begin: const Offset(0.94, 0.94), end: const Offset(1.06, 1.06), duration: 1500.ms),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'هنوز اقامتگاهی را نشان نکرده‌اید',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'روی قلب هر اقامتگاه بزنید تا برای بررسی و رزرو سریع در اینجا ذخیره شود.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, height: 1.6, color: c.textSecondary),
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFEF4444),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () => setState(() => _nav = 0),
                            icon: const Icon(Icons.explore_rounded, size: 19),
                            label: const Text('کشف اقامتگاه‌های جدید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.06, end: 0),
                  )
                : RefreshIndicator(
                    onRefresh: _loadExtras,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
                      itemCount: filteredFavs.length,
                      itemBuilder: (_, i) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _stayCard(c, filteredFavs[i], fullWidth: true),
                      ).animate(delay: (i * 45).clamp(0, 260).ms).fadeIn(duration: 220.ms).slideY(begin: 0.06, end: 0),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingsAndChats(KaraColors c) {
    final tabs = <({String label, IconData icon, int count})>[
      (label: 'رزروهای من', icon: Icons.luggage_rounded, count: _bookings.length),
      (label: 'چت با میزبان‌ها', icon: Icons.forum_rounded, count: _chats.length),
    ];
    return Scaffold(
      backgroundColor: c.bg,
      body: Column(
        children: [
          // Sleek animated header banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 48, 16, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF334155)],
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => setState(() => _nav = 0),
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                ),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFACC15).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.luggage_rounded, color: Color(0xFFFACC15), size: 22)
                      .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                      .moveY(begin: -1.5, end: 1.5, duration: 1500.ms, curve: Curves.easeInOut),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('رزروها و پیام‌ها', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                      Text('پیگیری واچرهای اقامت و گفتگو با میزبان‌ها', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Colors.white70)),
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 240.ms),
          // Animated sliding pill bar
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Container(
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.cardBorder),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 3))],
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth / 2;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        top: 0,
                        bottom: 0,
                        right: _bookSub * w,
                        width: w,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFEF4444)]),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [BoxShadow(color: const Color(0xFFEF4444).withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 2))],
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Row(
                          children: List.generate(2, (i) {
                            final sel = _bookSub == i;
                            return Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => setState(() => _bookSub = i),
                                child: Center(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(tabs[i].icon, size: 16, color: sel ? Colors.white : c.textSecondary),
                                      const SizedBox(width: 5),
                                      Text(
                                        '${tabs[i].label} (${stayFaNum(tabs[i].count)})',
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontFamilyFallback: const ['Shabnam'],
                                          fontSize: 11.5,
                                          fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                                          color: sel ? Colors.white : c.textSecondary,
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
                    ],
                  );
                },
              ),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              child: _bookSub == 0 ? _bookingsListBody(c) : _chatsListBody(c),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingsListBody(KaraColors c) {
    if (_bookings.isEmpty) {
      return Center(
        key: const ValueKey('book_empty'),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                  border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
                ),
                child: const Icon(Icons.event_available_rounded, size: 46, color: Color(0xFFD97706))
                    .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                    .scale(begin: const Offset(0.94, 0.94), end: const Offset(1.06, 1.06), duration: 1600.ms),
              ),
              const SizedBox(height: 16),
              Text('هنوز رزروی ثبت نکرده‌اید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
              const SizedBox(height: 6),
              Text(
                'پس از ثبت درخواست رزرو، کد واچر، تاریخ ورود/خروج و آدرس دقیق اقامتگاه در این بخش نمایش داده می‌شود.',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, height: 1.6, color: c.textSecondary),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: const Color(0xFF0F172A),
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => setState(() => _nav = 0),
                icon: const Icon(Icons.search_rounded, size: 19),
                label: const Text('جستجو و رزرو اقامتگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 260.ms).slideY(begin: 0.05, end: 0),
      );
    }
    return RefreshIndicator(
      key: const ValueKey('book_list'),
      onRefresh: _loadExtras,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
        itemCount: _bookings.length,
        itemBuilder: (_, i) {
          final b = _bookings[i];
          final st = '${b['status'] ?? 'confirmed'}';
          final (String stLabel, Color stColor) = switch (st) {
            'confirmed' => ('تأیید شده', const Color(0xFF10B981)),
            'completed' => ('تکمیل شده', const Color(0xFF0EA5E9)),
            'cancelled' => ('لغو شده', const Color(0xFFEF4444)),
            _ => ('در انتظار تأیید', const Color(0xFFF59E0B)),
          };
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: stColor.withValues(alpha: 0.35)),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(color: stColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                      child: Icon(Icons.villa_rounded, color: stColor, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${b['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                          Text('${b['city'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                        ],
                      ),
                    ),
                    _pill(stLabel, stColor),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.cardBorder)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('ورود: ${b['check_in_jalali'] ?? b['check_in'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: c.textPrimary)),
                      ),
                      const Icon(Icons.arrow_back_rounded, size: 14, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('خروج: ${b['check_out_jalali'] ?? b['check_out'] ?? ''}', textAlign: TextAlign.left, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: c.textPrimary)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('کد واچر: ${b['code'] ?? ''}', style: TextStyle(fontFamily: 'monospace', fontSize: 11, fontWeight: FontWeight.w800, color: c.textSecondary)),
                    const Spacer(),
                    Text('${stayFaNum(b['nights'] ?? 1)} شب · ${stayFaNum(b['guests'] ?? 1)} مهمان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                  ],
                ),
                const Divider(height: 16),
                Row(
                  children: [
                    Text('مبلغ کل:', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)),
                    const Spacer(),
                    Text(stayToman(num.tryParse('${b['total'] ?? 0}') ?? 0), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900, color: c.primary)),
                  ],
                ),
              ],
            ),
          ).animate(delay: (i * 45).clamp(0, 260).ms).fadeIn(duration: 220.ms).slideY(begin: 0.05, end: 0);
        },
      ),
    );
  }

  Widget _chatsListBody(KaraColors c) {
    if (_chats.isEmpty) {
      return Center(
        key: const ValueKey('chat_empty'),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF0EA5E9).withValues(alpha: 0.12),
                  border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.3)),
                ),
                child: const Icon(Icons.forum_outlined, size: 46, color: Color(0xFF0284C7))
                    .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                    .scale(begin: const Offset(0.94, 0.94), end: const Offset(1.06, 1.06), duration: 1600.ms),
              ),
              const SizedBox(height: 16),
              Text('هنوز گفتگویی با میزبان ندارید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
              const SizedBox(height: 6),
              Text(
                'قبل از رزرو می‌توانید مستقیماً با میزبان هر اقامتگاه چت کرده و درباره تاریخ و شرایط سؤال بپرسید.',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, height: 1.6, color: c.textSecondary),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 260.ms).slideY(begin: 0.05, end: 0),
      );
    }
    return RefreshIndicator(
      key: const ValueKey('chat_list'),
      onRefresh: _loadExtras,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
        itemCount: _chats.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final ch = _chats[i];
          final unread = int.tryParse('${ch['unread'] ?? 0}') ?? 0;
          return Material(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => StayChatScreen(threadId: '${ch['id']}', threadMeta: ch),
                ),
              ),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: unread > 0 ? c.primary.withValues(alpha: 0.45) : c.cardBorder),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 23,
                      backgroundColor: c.primary.withValues(alpha: 0.14),
                      child: Icon(Icons.home_work_rounded, color: c.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${ch['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          const SizedBox(height: 3),
                          Text('${ch['last_message'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${ch['last_time'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, color: c.textSecondary)),
                        if (unread > 0) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(99)),
                            child: Text(stayFaNum(unread), style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ).animate(delay: (i * 40).clamp(0, 240).ms).fadeIn(duration: 200.ms).slideY(begin: 0.04, end: 0);
        },
      ),
    );
  }
}
