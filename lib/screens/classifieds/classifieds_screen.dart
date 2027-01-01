import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import 'divar_ad_detail.dart';
import 'divar_ad_wizard.dart';
import 'divar_chat_screen.dart';
import 'divar_data.dart';
import '../stay/iran_locations.dart';

class ClassifiedsScreen extends StatefulWidget {
  const ClassifiedsScreen({super.key});

  @override
  State<ClassifiedsScreen> createState() => _ClassifiedsScreenState();
}

class _ClassifiedsScreenState extends State<ClassifiedsScreen> {
  int _tab = 0; // 0: آگهی‌ها, 1: نشان‌ها, 2: (wizard button), 3: چت و تماس, 4: مدیریت
  final _searchCtrl = TextEditingController();
  final _chatSearchCtrl = TextEditingController();
  String _chatQuery = '';
  bool _chatUnreadOnly = false;
  String _selectedCity = '';
  String _selectedCategory = '';
  // Smart Divar-style filters
  num? _minPrice;
  num? _maxPrice;
  String _sortMode = 'newest'; // 'newest' | 'cheapest' | 'expensive'
  bool _onlyWithPhoto = false;
  String _priceType = 'all'; // 'all' | 'fixed' | 'negotiable'
  String _conditionFilter = ''; // '' | 'نو' | 'در حد نو' | 'کارکرده'
  bool _loading = true;
  List<Map<String, dynamic>> _ads = [];
  List<Map<String, dynamic>> _favorites = [];
  List<Map<String, dynamic>> _chats = [];
  List<Map<String, dynamic>> _myAds = [];
  Timer? _chatSyncTimer;

  @override
  void initState() {
    super.initState();
    _loadFeed();
    _chatSyncTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || _tab != 3) return;
      _loadChats();
    });
  }

  @override
  void dispose() {
    _chatSyncTimer?.cancel();
    _searchCtrl.dispose();
    _chatSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFeed() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.getClassifieds(
        category: _selectedCategory.isEmpty ? null : _selectedCategory,
        query: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
        city: _selectedCity.isEmpty ? null : _selectedCity,
      );
      if (!mounted) return;
      setState(() {
        _ads = _list(res['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadFavorites() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) return;
    try {
      final res = await app.api.getClassifiedFavorites();
      if (mounted) setState(() => _favorites = _list(res['items']));
    } catch (_) {}
  }

  Future<void> _loadChats() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) return;
    try {
      final res = await app.api.getClassifiedChats();
      if (mounted) setState(() => _chats = _list(res['items']));
    } catch (_) {}
  }

  Future<void> _loadMyAds() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) return;
    try {
      final res = await app.api.get('/api/classifieds?mine=true');
      if (mounted) setState(() => _myAds = _list(res['items']));
    } catch (_) {}
  }

  List<Map<String, dynamic>> _list(dynamic raw) {
    if (raw is! List) return [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  num? _parseFaNum(String raw) {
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
        .replaceAll('۹', '9')
        .replaceAll('٠', '0')
        .replaceAll('١', '1')
        .replaceAll('٢', '2')
        .replaceAll('٣', '3')
        .replaceAll('٤', '4')
        .replaceAll('٥', '5')
        .replaceAll('٦', '6')
        .replaceAll('٧', '7')
        .replaceAll('٨', '8')
        .replaceAll('٩', '9');
    if (cleaned.isEmpty) return null;
    return num.tryParse(cleaned);
  }

  int get _activeFilterCount {
    var count = 0;
    if (_minPrice != null || _maxPrice != null) count++;
    if (_sortMode != 'newest') count++;
    if (_onlyWithPhoto) count++;
    if (_priceType != 'all') count++;
    if (_conditionFilter.isNotEmpty) count++;
    return count;
  }

  List<Map<String, dynamic>> _applyAdFilters(
    List<Map<String, dynamic>> source, {
    num? minPrice,
    num? maxPrice,
    String? sortMode,
    bool? onlyWithPhoto,
    String? priceType,
    String? conditionFilter,
  }) {
    final minP = minPrice;
    final maxP = maxPrice;
    final sort = sortMode ?? _sortMode;
    final withPhoto = onlyWithPhoto ?? _onlyWithPhoto;
    final pType = priceType ?? _priceType;
    final cond = conditionFilter ?? _conditionFilter;
    final out = source.where((ad) {
      final price = num.tryParse('${ad['price'] ?? 0}') ?? 0;
      if (pType == 'fixed' && price <= 0) return false;
      if (pType == 'negotiable' && price > 0) return false;
      if (minP != null && (price <= 0 || price < minP)) return false;
      if (maxP != null && (price <= 0 || price > maxP)) return false;
      if (withPhoto) {
        final imgs = ad['images'];
        if (imgs is! List || imgs.where((e) => '$e'.trim().isNotEmpty).isEmpty) return false;
      }
      if (cond.isNotEmpty) {
        final specs = ad['specs'];
        final specCond = specs is Map ? '${specs['condition'] ?? ''}' : '';
        final rawCond = '${ad['condition'] ?? specCond}'.trim();
        if (!rawCond.contains(cond)) return false;
      }
      return true;
    }).toList();
    if (sort == 'cheapest') {
      out.sort((a, b) {
        final pa = num.tryParse('${a['price'] ?? 0}') ?? 0;
        final pb = num.tryParse('${b['price'] ?? 0}') ?? 0;
        if (pa <= 0 && pb > 0) return 1;
        if (pb <= 0 && pa > 0) return -1;
        return pa.compareTo(pb);
      });
    } else if (sort == 'expensive') {
      out.sort((a, b) {
        final pa = num.tryParse('${a['price'] ?? 0}') ?? 0;
        final pb = num.tryParse('${b['price'] ?? 0}') ?? 0;
        return pb.compareTo(pa);
      });
    }
    return out;
  }

  void _clearAllAdFilters() {
    setState(() {
      _minPrice = null;
      _maxPrice = null;
      _sortMode = 'newest';
      _onlyWithPhoto = false;
      _priceType = 'all';
      _conditionFilter = '';
    });
  }

  void _openAdFilterSheet() {
    final c = KaraColors.of(context);
    final minCtrl = TextEditingController(text: _minPrice != null ? '${_minPrice!.round()}' : '');
    final maxCtrl = TextEditingController(text: _maxPrice != null ? '${_maxPrice!.round()}' : '');
    String localSort = _sortMode;
    bool localPhoto = _onlyWithPhoto;
    String localPriceType = _priceType;
    String localCond = _conditionFilter;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final minP = _parseFaNum(minCtrl.text);
          final maxP = _parseFaNum(maxCtrl.text);
          final previewCount = _applyAdFilters(
            _ads,
            minPrice: minP,
            maxPrice: maxP,
            sortMode: localSort,
            onlyWithPhoto: localPhoto,
            priceType: localPriceType,
            conditionFilter: localCond,
          ).length;

          Widget sectionBox(String title, IconData icon, Widget child) => Container(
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
                        Icon(icon, size: 17, color: c.danger),
                        const SizedBox(width: 7),
                        Text(
                          title,
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary),
                        ),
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
                    color: sel ? c.danger.withValues(alpha: 0.14) : c.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: sel ? c.danger : c.cardBorder, width: sel ? 1.4 : 1),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: sel ? FontWeight.w900 : FontWeight.w600, color: sel ? c.danger : c.textPrimary),
                  ),
                ),
              );

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.84),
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
                          decoration: BoxDecoration(color: c.danger.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
                          child: Icon(Icons.tune_rounded, color: c.danger, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'فیلترهای هوشمند آگهی‌ها',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setS(() {
                              minCtrl.clear();
                              maxCtrl.clear();
                              localSort = 'newest';
                              localPhoto = false;
                              localPriceType = 'all';
                              localCond = '';
                            });
                          },
                          child: Text('پاک کردن همه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.danger)),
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
                          sectionBox(
                            'مرتب‌سازی نتایج',
                            Icons.sort_rounded,
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                pill('جدیدترین', localSort == 'newest', () => setS(() => localSort = 'newest')),
                                pill('ارزان‌ترین', localSort == 'cheapest', () => setS(() => localSort = 'cheapest')),
                                pill('گران‌ترین', localSort == 'expensive', () => setS(() => localSort = 'expensive')),
                              ],
                            ),
                          ),
                          sectionBox(
                            'محدوده قیمت (تومان)',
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
                                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.danger, width: 1.4)),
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
                                          hintText: 'مثلاً 50000000',
                                          isDense: true,
                                          filled: true,
                                          fillColor: c.surface,
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.danger, width: 1.4)),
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
                                    pill('زیر ۱ میلیون', minP == null && maxP == 1000000, () {
                                      setS(() {
                                        minCtrl.clear();
                                        maxCtrl.text = '1000000';
                                      });
                                    }),
                                    pill('۱ تا ۱۰ میلیون', minP == 1000000 && maxP == 10000000, () {
                                      setS(() {
                                        minCtrl.text = '1000000';
                                        maxCtrl.text = '10000000';
                                      });
                                    }),
                                    pill('۱۰ تا ۱۰۰ میلیون', minP == 10000000 && maxP == 100000000, () {
                                      setS(() {
                                        minCtrl.text = '10000000';
                                        maxCtrl.text = '100000000';
                                      });
                                    }),
                                    pill('بالای ۱۰۰ میلیون', minP == 100000000 && maxP == null, () {
                                      setS(() {
                                        minCtrl.text = '100000000';
                                        maxCtrl.clear();
                                      });
                                    }),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          sectionBox(
                            'نوع قیمت و وضعیت کالا',
                            Icons.sell_outlined,
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    pill('همه', localPriceType == 'all', () => setS(() => localPriceType = 'all')),
                                    pill('فقط قیمت‌دار', localPriceType == 'fixed', () => setS(() => localPriceType = 'fixed')),
                                    pill('فقط توافقی', localPriceType == 'negotiable', () => setS(() => localPriceType = 'negotiable')),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final it in const [('', 'همه وضعیت‌ها'), ('نو', 'نو'), ('در حد نو', 'در حد نو'), ('کارکرده', 'کارکرده')])
                                      pill(it.$2, localCond == it.$1, () => setS(() => localCond = it.$1)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          sectionBox(
                            'فیلترهای سریع',
                            Icons.bolt_rounded,
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              activeColor: c.danger,
                              title: Text('فقط آگهی‌های عکس‌دار', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                              value: localPhoto,
                              onChanged: (v) => setS(() => localPhoto = v),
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
                            backgroundColor: c.danger,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () {
                            setState(() {
                              _minPrice = _parseFaNum(minCtrl.text);
                              _maxPrice = _parseFaNum(maxCtrl.text);
                              _sortMode = localSort;
                              _onlyWithPhoto = localPhoto;
                              _priceType = localPriceType;
                              _conditionFilter = localCond;
                            });
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.check_rounded, size: 20),
                          label: Text(
                            'نمایش ${faFormatInt(previewCount)} آگهی',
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

  Widget _activeAdFilterChips(KaraColors c) {
    final chips = <Widget>[];
    Widget chip(String label, VoidCallback onRemove) => Padding(
          padding: const EdgeInsets.only(left: 6),
          child: InputChip(
            label: Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: c.danger)),
            backgroundColor: c.danger.withValues(alpha: 0.10),
            side: BorderSide(color: c.danger.withValues(alpha: 0.35)),
            deleteIconColor: c.danger,
            onDeleted: onRemove,
            visualDensity: VisualDensity.compact,
          ),
        );
    if (_sortMode == 'cheapest') chips.add(chip('ارزان‌ترین', () => setState(() => _sortMode = 'newest')));
    if (_sortMode == 'expensive') chips.add(chip('گران‌ترین', () => setState(() => _sortMode = 'newest')));
    if (_minPrice != null || _maxPrice != null) {
      final fromTxt = _minPrice != null ? 'از ${faFormatInt(_minPrice!)}' : '';
      final toTxt = _maxPrice != null ? 'تا ${faFormatInt(_maxPrice!)}' : '';
      chips.add(chip('قیمت $fromTxt $toTxt'.trim(), () => setState(() {
            _minPrice = null;
            _maxPrice = null;
          })));
    }
    if (_priceType == 'fixed') chips.add(chip('فقط قیمت‌دار', () => setState(() => _priceType = 'all')));
    if (_priceType == 'negotiable') chips.add(chip('فقط توافقی', () => setState(() => _priceType = 'all')));
    if (_conditionFilter.isNotEmpty) chips.add(chip('وضعیت: $_conditionFilter', () => setState(() => _conditionFilter = '')));
    if (_onlyWithPhoto) chips.add(chip('فقط عکس‌دار', () => setState(() => _onlyWithPhoto = false)));
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            ...chips,
            TextButton(
              onPressed: _clearAllAdFilters,
              child: Text('پاک کردن همه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openWizard() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      karaToast(context, 'برای ثبت آگهی ابتدا وارد حساب کاربری شوید.', error: true);
      return;
    }
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const DivarAdWizardScreen()),
    );
    if (created == true && mounted) {
      _loadFeed();
      _loadMyAds();
    }
  }

  void _openCitySheet() {
    final c = KaraColors.of(context);
    final searchCtrl = TextEditingController();
    String selectedProv = '';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final q = searchCtrl.text.trim();
          final allCities = <({String city, String prov})>[];
          if (q.isNotEmpty) {
            kIranProvincesCities.forEach((prov, cities) {
              for (final ct in cities) {
                if (ct.contains(q) || prov.contains(q)) {
                  allCities.add((city: ct, prov: prov));
                }
              }
            });
          }
          final provCities = selectedProv.isEmpty ? const <String>[] : iranCitiesFor(selectedProv);
          return Container(
            height: MediaQuery.of(ctx).size.height * 0.72,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
            child: Column(
              children: [
                Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (selectedProv.isNotEmpty && q.isEmpty)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setS(() => selectedProv = ''),
                        icon: Icon(Icons.arrow_forward_rounded, color: c.textPrimary),
                      ),
                    Expanded(
                      child: Text(
                        selectedProv.isNotEmpty && q.isEmpty ? 'شهرهای استان $selectedProv' : 'انتخاب موقعیت مکانی',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary),
                      ),
                    ),
                    if (selectedProv.isNotEmpty && q.isEmpty) const SizedBox(width: 40),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: searchCtrl,
                  onChanged: (_) => setS(() {}),
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, color: c.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'جستجو در استان‌ها و شهرهای ایران...',
                    hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary),
                    prefixIcon: Icon(Icons.search_rounded, color: c.danger, size: 20),
                    suffixIcon: q.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () => setS(() => searchCtrl.clear()),
                          )
                        : null,
                    filled: true,
                    fillColor: c.card,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: q.isNotEmpty
                      ? ListView.separated(
                          physics: const BouncingScrollPhysics(),
                          itemCount: allCities.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final it = allCities[i];
                            final sel = _selectedCity == it.city;
                            return ListTile(
                              leading: Icon(Icons.location_on_outlined, color: sel ? c.danger : c.textSecondary),
                              title: Text(it.city, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: sel ? c.danger : c.textPrimary)),
                              subtitle: Text(it.prov, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                              onTap: () {
                                Navigator.pop(ctx);
                                setState(() => _selectedCity = it.city);
                                _loadFeed();
                              },
                            );
                          },
                        )
                      : selectedProv.isEmpty
                          ? ListView(
                              physics: const BouncingScrollPhysics(),
                              children: [
                                ListTile(
                                  leading: Icon(Icons.public_rounded, color: _selectedCity.isEmpty ? c.danger : c.textSecondary),
                                  title: Text('همه شهرهای ایران', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: _selectedCity.isEmpty ? FontWeight.w800 : FontWeight.w600, color: _selectedCity.isEmpty ? c.danger : c.textPrimary)),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    setState(() => _selectedCity = '');
                                    _loadFeed();
                                  },
                                ),
                                const Divider(height: 1),
                                ...kIranProvinces.map((prov) => ListTile(
                                      leading: Icon(Icons.map_outlined, color: c.textSecondary, size: 20),
                                      title: Text(prov, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700, color: c.textPrimary)),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text('${faFormatInt(iranCitiesFor(prov).length)} شهر', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                                          const SizedBox(width: 4),
                                          Icon(Icons.chevron_left_rounded, color: c.textSecondary, size: 19),
                                        ],
                                      ),
                                      onTap: () => setS(() => selectedProv = prov),
                                    )),
                              ],
                            )
                          : ListView.separated(
                              physics: const BouncingScrollPhysics(),
                              itemCount: provCities.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final ct = provCities[i];
                                final sel = _selectedCity == ct;
                                return ListTile(
                                  leading: Icon(Icons.location_on_outlined, color: sel ? c.danger : c.textSecondary),
                                  title: Text(ct, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: sel ? c.danger : c.textPrimary)),
                                  trailing: sel ? Icon(Icons.check_circle_rounded, color: c.danger, size: 19) : null,
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    setState(() => _selectedCity = ct);
                                    _loadFeed();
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
    ).whenComplete(searchCtrl.dispose);
  }

  void _openDetail(Map<String, dynamic> ad) {
    final id = int.tryParse('${ad['id']}') ?? 0;
    if (id == 0) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DivarAdDetailScreen(adId: id, initialAd: ad)),
    ).then((_) {
      if (_tab == 1) _loadFavorites();
      if (_tab == 4) _loadMyAds();
    });
  }

  void _switchTab(int t) {
    if (t == 2) {
      _openWizard();
      return;
    }
    setState(() => _tab = t);
    if (t == 0) _loadFeed();
    if (t == 1) _loadFavorites();
    if (t == 3) _loadChats();
    if (t == 4) _loadMyAds();
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final unreadChats = _chats.fold<int>(0, (sum, ch) => sum + (int.tryParse('${ch['unread'] ?? 0}') ?? 0));

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _tab == 0
              ? _buildFeedTab(c)
              : (_tab == 1
                  ? _buildFavoritesTab(c)
                  : (_tab == 3 ? _buildChatsTab(c) : _buildMyAdsTab(c))),
        ),
      ),
      // Dedicated 3D floating glassmorphic Divar dock (Telegram-style animated sliding pill)
      extendBody: true,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                height: 66,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: c.surface.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: c.cardBorder.withValues(alpha: 0.95), width: 1.2),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 22, offset: const Offset(0, 8)),
                    BoxShadow(color: c.danger.withValues(alpha: 0.08), blurRadius: 12, offset: const Offset(0, 2)),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final segW = box.maxWidth / 5;
                    final pillIdx = _tab.clamp(0, 4);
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
                                colors: [Color(0xFFBE123C), Color(0xFFEF4444)],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(color: const Color(0xFFEF4444).withValues(alpha: 0.34), blurRadius: 10, offset: const Offset(0, 3)),
                              ],
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Row(
                            children: [
                              _dockItem(c, idx: 0, icon: Icons.storefront_outlined, activeIcon: Icons.storefront_rounded, label: 'آگهی‌ها'),
                              _dockItem(c, idx: 1, icon: Icons.bookmark_border_rounded, activeIcon: Icons.bookmark_rounded, label: 'نشان‌ها'),
                              _dockItem(c, idx: 2, icon: Icons.add_circle_outline_rounded, label: 'ثبت آگهی', accent: true),
                              _dockItem(c, idx: 3, icon: Icons.chat_bubble_outline_rounded, activeIcon: Icons.chat_bubble_rounded, label: 'چت و تماس', badge: unreadChats),
                              _dockItem(c, idx: 4, icon: Icons.manage_accounts_outlined, activeIcon: Icons.manage_accounts_rounded, label: 'مدیریت'),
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

  Widget _dockItem(KaraColors c, {required int idx, required IconData icon, IconData? activeIcon, required String label, bool accent = false, int badge = 0}) {
    final sel = _tab == idx;
    final col = sel ? Colors.white : (accent ? const Color(0xFFDC2626) : c.textSecondary);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _switchTab(idx),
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
                  Icon(sel ? (activeIcon ?? icon) : icon, color: col, size: accent ? 25 : 21),
                  if (badge > 0)
                    Positioned(
                      top: -4,
                      left: -6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(color: sel ? const Color(0xFFFACC15) : c.danger, borderRadius: BorderRadius.circular(99)),
                        child: Text(faFormatInt(badge), style: TextStyle(color: sel ? const Color(0xFF0F172A) : Colors.white, fontSize: 8.5, fontWeight: FontWeight.w800)),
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
                fontSize: 9.5,
                fontWeight: sel || accent ? FontWeight.w800 : FontWeight.w600,
                color: col,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedTab(KaraColors c) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    return RefreshIndicator(
      key: const ValueKey('divar_feed'),
      onRefresh: _loadFeed,
      color: c.danger,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          // Sleek Framed Search & Integrated Location Header
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: c.cardBorder, width: 1.2),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, 5)),
                  BoxShadow(color: c.danger.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 2)),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      // Quick back to main app home
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => context.read<AppProvider>().goTab(0),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Icon(Icons.home_outlined, size: 20, color: c.textPrimary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Framed smart search field
                      Expanded(
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(colors: [Color(0xFFBE123C), Color(0xFFEF4444)]),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.search_rounded, color: Colors.white, size: 17),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _searchCtrl,
                                  onChanged: (_) => setState(() {}),
                                  onSubmitted: (_) => _loadFeed(),
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, color: c.textPrimary),
                                  decoration: InputDecoration(
                                    hintText: 'جستجو در همهٔ آگهی‌ها...',
                                    hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary),
                                    border: InputBorder.none,
                                    isDense: true,
                                  ),
                                ),
                              ),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: _searchCtrl.text.isNotEmpty
                                    ? IconButton(
                                        key: const ValueKey('clr'),
                                        onPressed: () {
                                          _searchCtrl.clear();
                                          setState(() {});
                                          _loadFeed();
                                        },
                                        icon: Icon(Icons.close_rounded, color: c.danger, size: 18),
                                        constraints: const BoxConstraints(),
                                        padding: const EdgeInsets.all(6),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: _openAdFilterSheet,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: _activeFilterCount > 0 ? c.danger : c.danger.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.tune_rounded, size: 15, color: _activeFilterCount > 0 ? Colors.white : c.danger),
                                      const SizedBox(width: 4),
                                      Text(
                                        _activeFilterCount > 0 ? 'فیلتر (${faFormatInt(_activeFilterCount)})' : 'فیلتر',
                                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: _activeFilterCount > 0 ? Colors.white : c.danger),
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
                  ),
                  _activeAdFilterChips(c),
                  const SizedBox(height: 8),
                  // Integrated Location Selector Pill
                  InkWell(
                    borderRadius: BorderRadius.circular(13),
                    onTap: _openCitySheet,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [c.danger.withValues(alpha: 0.10), c.danger.withValues(alpha: 0.04)],
                        ),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: c.danger.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.location_on_rounded, size: 16, color: c.danger)
                              .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                              .moveY(begin: -1, end: 1, duration: 1500.ms),
                          const SizedBox(width: 6),
                          Text(
                            'موقعیت انتخابی:',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _selectedCity.isEmpty ? 'همه شهرهای ایران' : _selectedCity,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w900, color: c.danger),
                            ),
                          ),
                          Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: c.danger),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 240.ms).slideY(begin: -0.04, end: 0),
          ),
          // 10-Category Dual-tone Grid
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: kDivarCategories.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.96,
                ),
                itemBuilder: (_, i) {
                  final cat = kDivarCategories[i];
                  final sel = _selectedCategory == cat.id;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _selectedCategory = sel ? '' : cat.id);
                      _loadFeed();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                      decoration: BoxDecoration(
                        color: sel ? cat.color.withValues(alpha: 0.14) : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: sel ? Border.all(color: cat.color.withValues(alpha: 0.5)) : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: cat.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(cat.icon, color: cat.color, size: 22),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            cat.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontFamilyFallback: const ['Shabnam'],
                              fontSize: 10,
                              fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                              color: sel ? cat.color : c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          // Divider
          SliverToBoxAdapter(child: Divider(height: 1, color: c.cardBorder)),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
          else ...[
            Builder(builder: (context) {
              final visibleAds = _applyAdFilters(_ads);
              if (visibleAds.isEmpty) {
                return const SliverFillRemaining(
                  child: KaraEmpty(icon: Icons.search_off_rounded, title: 'آگهی‌ای پیدا نشد', message: 'فیلترها یا موقعیت مکانی را تغییر دهید.'),
                );
              }
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) => _DivarAdRowCard(
                    ad: visibleAds[i],
                    baseUrl: baseUrl,
                    onTap: () => _openDetail(visibleAds[i]),
                  ).animate().fadeIn(delay: (i.clamp(0, 6) * 30).ms, duration: 220.ms).slideY(begin: 0.04, end: 0),
                  childCount: visibleAds.length,
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildFavoritesTab(KaraColors c) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    return Column(
      key: const ValueKey('divar_favs'),
      children: [
        AppBar(backgroundColor: c.surface, title: const Text('نشان‌های من', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800)), centerTitle: true, automaticallyImplyLeading: false),
        Expanded(
          child: _favorites.isEmpty
              ? const KaraEmpty(icon: Icons.bookmark_border_rounded, title: 'هنوز آگهی‌ای نشان نکرده‌اید', message: 'با لمس آیکون نشان در صفحه آگهی، آن را اینجا نگه دارید.')
              : ListView.builder(
                  itemCount: _favorites.length,
                  itemBuilder: (_, i) => _DivarAdRowCard(ad: _favorites[i], baseUrl: baseUrl, onTap: () => _openDetail(_favorites[i])),
                ),
        ),
      ],
    );
  }

  Widget _buildChatsTab(KaraColors c) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    final totalUnread = _chats.fold<int>(0, (sum, ch) => sum + (int.tryParse('${ch['unread'] ?? 0}') ?? 0));
    final q = _chatQuery.trim().toLowerCase();
    final filtered = _chats.where((ch) {
      final unread = int.tryParse('${ch['unread'] ?? 0}') ?? 0;
      if (_chatUnreadOnly && unread <= 0) return false;
      if (q.isEmpty) return true;
      final hay = '${ch['ad_title'] ?? ''} ${ch['peer_name'] ?? ''} ${ch['last_message'] ?? ''}'.toLowerCase();
      return hay.contains(q);
    }).toList();

    return Column(
      key: const ValueKey('divar_chats'),
      children: [
        AppBar(
          backgroundColor: c.surface,
          title: const Text('چت و تماس', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15.5, fontWeight: FontWeight.w900)),
          centerTitle: true,
          automaticallyImplyLeading: false,
          actions: [
            IconButton(
              onPressed: _loadChats,
              icon: Icon(Icons.refresh_rounded, color: c.textSecondary, size: 21),
            ),
          ],
        ),
        // Smart Summary + Search + Filter Card
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.035),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFEF4444), Color(0xFFF97316)],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.forum_rounded, color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'مرکز پیام‌های آگهی',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900, color: c.textPrimary),
                          ),
                          const SizedBox(height: 1.5),
                          Text(
                            '${faFormatInt(_chats.length)} گفتگو' + (totalUnread > 0 ? ' • ${faFormatInt(totalUnread)} خوانده‌نشده' : ' • همه خوانده‌شده'),
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: c.textSecondary, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _chatSearchCtrl,
                  onChanged: (v) => setState(() => _chatQuery = v),
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, color: c.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'جستجو در عنوان آگهی، نام مخاطب یا پیام...',
                    hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary),
                    prefixIcon: Icon(Icons.search_rounded, size: 19, color: c.textSecondary),
                    suffixIcon: _chatQuery.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.close_rounded, size: 17, color: c.textSecondary),
                            onPressed: () {
                              _chatSearchCtrl.clear();
                              setState(() => _chatQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: c.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.danger, width: 1.2)),
                  ),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _chatUnreadOnly = false),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          decoration: BoxDecoration(
                            color: !_chatUnreadOnly ? c.danger : c.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: !_chatUnreadOnly ? c.danger : c.cardBorder),
                          ),
                          child: Center(
                            child: Text(
                              'همه گفتگوها (${faFormatInt(_chats.length)})',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: !_chatUnreadOnly ? Colors.white : c.textPrimary),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _chatUnreadOnly = true),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          decoration: BoxDecoration(
                            color: _chatUnreadOnly ? c.danger : c.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _chatUnreadOnly ? c.danger : c.cardBorder),
                          ),
                          child: Center(
                            child: Text(
                              'خوانده‌نشده (${faFormatInt(totalUnread)})',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: _chatUnreadOnly ? Colors.white : c.textPrimary),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? KaraEmpty(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: _chats.isEmpty ? 'هنوز گفتگویی ندارید' : 'گفتگویی مطابق فیلتر یافت نشد',
                  message: _chats.isEmpty
                      ? 'از صفحه هر آگهی روی دکمه «چت» بزنید تا گفتگو اینجا نمایش داده شود.'
                      : 'عبارت جستجو یا فیلتر خوانده‌نشده را تغییر دهید.',
                )
              : RefreshIndicator(
                  onRefresh: _loadChats,
                  color: c.danger,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 100),
                    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final ch = filtered[i];
                      final img = resolveAdImageUrl(baseUrl, '${ch['ad_image'] ?? ''}');
                      final unread = int.tryParse('${ch['unread'] ?? 0}') ?? 0;
                      final adPrice = int.tryParse('${ch['ad_price'] ?? 0}') ?? 0;
                      final peerName = '${ch['peer_name'] ?? 'کاربر'}'.trim();
                      final lastMsg = '${ch['last_message'] ?? ''}'.trim();
                      final lastTime = faDigits('${ch['last_time'] ?? ''}'.trim());

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => DivarChatScreen(
                                  threadId: '${ch['id']}',
                                  adId: int.tryParse('${ch['ad_id']}') ?? 0,
                                  adTitle: '${ch['ad_title'] ?? ''}',
                                  adPrice: adPrice,
                                  adImage: '${ch['ad_image'] ?? ''}',
                                  peerName: peerName,
                                ),
                              ),
                            ).then((_) => _loadChats()),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: c.card,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: unread > 0 ? c.danger.withValues(alpha: 0.48) : c.cardBorder,
                                  width: unread > 0 ? 1.3 : 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.036),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: Container(
                                          width: 58,
                                          height: 58,
                                          decoration: BoxDecoration(
                                            color: c.surface,
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(color: c.cardBorder),
                                          ),
                                          child: img.isNotEmpty
                                              ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.storefront_rounded, color: c.textSecondary))
                                              : Icon(Icons.storefront_rounded, color: c.textSecondary),
                                        ),
                                      ),
                                      if (unread > 0)
                                        Positioned(
                                          top: -4,
                                          right: -4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: c.danger,
                                              borderRadius: BorderRadius.circular(99),
                                              border: Border.all(color: c.card, width: 1.8),
                                            ),
                                            child: Text(
                                              faFormatInt(unread),
                                              style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.2, fontWeight: FontWeight.w900),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${ch['ad_title'] ?? 'گفتگوی آگهی'}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.2, fontWeight: FontWeight.w900, color: c.textPrimary),
                                              ),
                                            ),
                                            if (lastTime.isNotEmpty) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: c.surface,
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(color: c.cardBorder),
                                                ),
                                                child: Text(
                                                  lastTime,
                                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w700, color: c.textSecondary),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 5),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: c.surface,
                                                borderRadius: BorderRadius.circular(7),
                                                border: Border.all(color: c.cardBorder),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.person_outline_rounded, size: 12, color: c.textSecondary),
                                                  const SizedBox(width: 3.5),
                                                  Text(
                                                    peerName.isNotEmpty ? peerName : 'کاربر',
                                                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: c.textPrimary),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF10B981).withValues(alpha: 0.11),
                                                borderRadius: BorderRadius.circular(7),
                                              ),
                                              child: Text(
                                                adPrice > 0 ? '${faFormatInt(adPrice)} تومان' : 'توافقی',
                                                style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w800, color: Color(0xFF10B981)),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                lastMsg.isNotEmpty ? lastMsg : 'شروع گفتگو درباره این آگهی...',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'Shabnam',
                                                  fontSize: 11,
                                                  fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w500,
                                                  color: unread > 0 ? c.textPrimary : c.textSecondary,
                                                ),
                                              ),
                                            ),
                                            Icon(Icons.chevron_left_rounded, size: 17, color: c.textSecondary.withValues(alpha: 0.7)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildMyAdsTab(KaraColors c) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    return Column(
      key: const ValueKey('divar_mine'),
      children: [
        AppBar(
          backgroundColor: c.surface,
          title: const Text('مدیریت', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800)),
          centerTitle: true,
          automaticallyImplyLeading: false,
          actions: [
            IconButton(onPressed: _openWizard, icon: Icon(Icons.add_rounded, color: c.danger)),
          ],
        ),
        Expanded(
          child: _myAds.isEmpty
              ? KaraEmpty(
                  icon: Icons.storefront_outlined,
                  title: 'هنوز آگهی‌ای ثبت نکرده‌اید',
                  message: 'با دکمه «ثبت آگهی» اولین آگهی خود را در چند ثانیه منتشر کنید.',
                )
              : ListView.builder(
                  itemCount: _myAds.length,
                  itemBuilder: (_, i) {
                    final ad = _myAds[i];
                    return _DivarAdRowCard(
                      ad: ad,
                      baseUrl: baseUrl,
                      showStatus: true,
                      onTap: () => _openDetail(ad),
                      onEditRenew: () => _openAdManageSheet(ad),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _openAdManageSheet(Map<String, dynamic> ad) async {
    final c = KaraColors.of(context);
    final adId = int.tryParse('${ad['id'] ?? 0}') ?? 0;
    if (adId <= 0) return;
    final title = '${ad['title'] ?? 'آگهی'}'.trim();
    final isPaused = '${ad['status'] ?? ''}' == 'paused';
    bool urgent = ad['urgent'] == true;
    bool busy = false;

    Future<void> runAction(BuildContext ctx, void Function(void Function()) setS, String action) async {
      if (busy) return;
      setS(() => busy = true);
      try {
        final res = await context.read<AppProvider>().api.post('/api/classifieds/$adId/manage', {'action': action});
        if (!mounted) return;
        final msg = '${res['message'] ?? 'عملیات انجام شد.'}';
        karaToast(context, msg);
        if (action == 'toggle_urgent') {
          setS(() => urgent = res['urgent'] == true);
        } else {
          if (ctx.mounted) Navigator.pop(ctx);
        }
        _loadMyAds();
        _loadFeed();
      } catch (e) {
        if (mounted) karaToast(context, 'خطا در اجرای عملیات: $e', error: true);
      } finally {
        if (ctx.mounted) setS(() => busy = false);
      }
    }

    Widget actionRow({
      required IconData icon,
      required String label,
      required String subtitle,
      required Color color,
      required VoidCallback onTap,
    }) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: busy ? null : onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: c.isDark ? 0.14 : 0.08),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: color.withValues(alpha: 0.30)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(11)),
                      child: Icon(icon, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                          Text(subtitle, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: c.textSecondary)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_left_rounded, color: color, size: 20),
                  ],
                ),
              ),
            ),
          ),
        );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Container(
          padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).padding.bottom + 16),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(top: BorderSide(color: c.cardBorder)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('استودیو مدیریت آگهی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, color: c.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: Icon(Icons.close_rounded, color: c.textSecondary)),
                ],
              ),
              const SizedBox(height: 12),
              actionRow(
                icon: Icons.rocket_launch_rounded,
                label: 'نردبان آگهی (بالای لیست)',
                subtitle: 'انتقال فوری آگهی به صدر نتایج جستجو و شهر',
                color: const Color(0xFFFF6B00),
                onTap: () => runAction(ctx, setS, 'bump'),
              ),
              actionRow(
                icon: Icons.local_fire_department_rounded,
                label: urgent ? 'حذف نشان فوری' : 'افزودن نشان فوری',
                subtitle: urgent ? 'در حال حاضر به‌صورت فوری نمایش داده می‌شود' : 'برجسته‌سازی آگهی برای فروش سریع‌تر',
                color: const Color(0xFFEF4444),
                onTap: () => runAction(ctx, setS, 'toggle_urgent'),
              ),
              actionRow(
                icon: Icons.autorenew_rounded,
                label: 'تمدید اعتبار آگهی (۳۰ روز)',
                subtitle: 'تمدید و فعال‌سازی مجدد آگهی برای یک ماه',
                color: const Color(0xFF10B981),
                onTap: () => runAction(ctx, setS, 'renew'),
              ),
              actionRow(
                icon: Icons.edit_rounded,
                label: 'ویرایش کامل آگهی',
                subtitle: 'تغییر عنوان، قیمت، توضیحات، تصاویر و موقعیت',
                color: const Color(0xFF3B82F6),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => DivarAdWizardScreen(existingAd: ad)),
                  );
                  if (ok == true && mounted) {
                    _loadMyAds();
                    _loadFeed();
                  }
                },
              ),
              actionRow(
                icon: isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                label: isPaused ? 'انتشار مجدد آگهی' : 'توقف موقت نمایش',
                subtitle: isPaused ? 'بازگرداندن آگهی به لیست عمومی' : 'مخفی کردن موقت بدون حذف اطلاعات',
                color: const Color(0xFFF59E0B),
                onTap: () => runAction(ctx, setS, 'toggle_pause'),
              ),
              actionRow(
                icon: Icons.delete_outline_rounded,
                label: 'حذف کامل آگهی',
                subtitle: 'حذف دائمی آگهی و تصاویر ثبت‌شده',
                color: const Color(0xFF64748B),
                onTap: () async {
                  final confirm = await showDialog<bool>(
                    context: ctx,
                    builder: (dctx) => AlertDialog(
                      title: const Text('حذف آگهی', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
                      content: const Text('آیا از حذف دائمی این آگهی مطمئن هستید؟', style: TextStyle(fontFamily: 'Shabnam')),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(dctx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam'))),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white),
                          onPressed: () => Navigator.pop(dctx, true),
                          child: const Text('حذف شود', style: TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true && ctx.mounted) {
                    await runAction(ctx, setS, 'delete');
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DivarAdRowCard extends StatelessWidget {
  final Map<String, dynamic> ad;
  final String baseUrl;
  final bool showStatus;
  final VoidCallback onTap;
  final VoidCallback? onEditRenew;
  const _DivarAdRowCard({
    required this.ad,
    required this.baseUrl,
    this.showStatus = false,
    required this.onTap,
    this.onEditRenew,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final imgs = ((ad['images'] as List?) ?? const []).map((e) => resolveAdImageUrl(baseUrl, '$e')).where((e) => e.isNotEmpty).toList();
    final price = num.tryParse('${ad['price'] ?? 0}') ?? 0;
    final city = '${ad['city'] ?? ''}'.trim();
    final timeStr = relativeAdTime('${ad['created_at'] ?? ''}', '${ad['created_jalali'] ?? ''}');
    final isExpired = ad['is_expired'] == true || '${ad['status'] ?? ''}' == 'expired';
    final rawSt = '${ad['status'] ?? 'approved'}';
    final st = (rawSt == 'approved' && isExpired) ? 'expired' : rawSt;
    final daysLeft = int.tryParse('${ad['days_left'] ?? 0}') ?? 0;
    final badgeColor = st == 'approved'
        ? c.success
        : (st == 'expired'
            ? const Color(0xFF64748B)
            : (st == 'rejected' ? c.danger : c.warning));
    final badgeLabel = st == 'approved'
        ? 'منتشرشده (${faFormatInt(daysLeft)} روز مانده)'
        : (st == 'expired'
            ? 'منقضی‌شده (حذف از اپ)'
            : (st == 'rejected' ? 'ردشده' : 'در انتظار تأیید'));

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.cardBorder))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Details (right side in RTL)
            Expanded(
              child: SizedBox(
                height: 112,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${ad['title'] ?? ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, height: 1.45, color: c.textPrimary),
                    ),
                    const Spacer(),
                    if (showStatus)
                      Row(
                        children: [
                          Flexible(
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                badgeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.5, fontWeight: FontWeight.w800, color: badgeColor),
                              ),
                            ),
                          ),
                          if (onEditRenew != null) ...[
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: onEditRenew,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: (st == 'expired' || st == 'rejected') ? c.primary : c.surface,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(color: (st == 'expired' || st == 'rejected') ? c.primary : c.cardBorder),
                                ),
                                child: Text(
                                  (st == 'expired' || st == 'rejected') ? 'ویرایش و تمدید' : 'ویرایش',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontFamilyFallback: const ['Shabnam'],
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: (st == 'expired' || st == 'rejected') ? Colors.white : c.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    Text(
                      formatAdPriceFa(price),
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700, color: c.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$timeStr${city.isNotEmpty ? ' در $city' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Thumbnail with camera count badge (left side in RTL)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 118,
                height: 112,
                color: c.card,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imgs.isNotEmpty)
                      Hero(
                        tag: 'ad_img_${ad['id']}',
                        child: Image.network(imgs.first, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.storefront_rounded, size: 32, color: c.textSecondary)),
                      )
                    else
                      Icon(Icons.storefront_outlined, size: 34, color: c.textSecondary.withValues(alpha: 0.5)),
                    if (imgs.isNotEmpty)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(6)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 11),
                              const SizedBox(width: 3),
                              Text(faFormatInt(imgs.length), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                            ],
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
    );
  }
}
