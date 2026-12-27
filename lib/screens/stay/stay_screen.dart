import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../classifieds/divar_map_picker.dart';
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
  String _city = '';
  String _selectedKind = '';
  String _selectedTag = '';
  String _lastMinuteCity = '';
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;

  // Live countdown timer for Last-Minute Deals
  Timer? _countdownTimer;
  Duration _remaining = const Duration(hours: 3, minutes: 29, seconds: 45);

  @override
  void initState() {
    super.initState();
    _load();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_remaining.inSeconds > 1) {
          _remaining = Duration(seconds: _remaining.inSeconds - 1);
        } else {
          _remaining = const Duration(hours: 4);
        }
      });
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _toList(dynamic v) {
    if (v is List) return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    return [];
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'دریافت اقامتگاه‌ها ممکن نشد. اتصال اینترنت را بررسی کنید.';
      });
    }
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
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.cardBorder)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              _navBtn(c, 0, Icons.home_rounded, 'خانه'),
              _navBtn(c, 1, Icons.favorite_rounded, 'علاقه‌مندی'),
              _navBtn(c, 2, Icons.add_home_work_rounded, 'میزبان شوید', accent: true),
              _navBtn(c, 3, Icons.luggage_rounded, 'رزرو و چت'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navBtn(KaraColors c, int idx, IconData icon, String label, {bool accent = false}) {
    final sel = _nav == idx;
    const activeRed = Color(0xFFEF4444);
    final tint = sel ? activeRed : (accent ? const Color(0xFFD97706) : c.textSecondary);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (idx == 2) {
            _openWizard();
          } else {
            setState(() => _nav = idx);
            if (idx == 1 || idx == 3) _loadExtras();
          }
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 3,
              width: sel ? 34 : 0,
              margin: const EdgeInsets.only(bottom: 5),
              decoration: BoxDecoration(
                color: activeRed,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Icon(icon, size: 22, color: tint),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontFamilyFallback: const ['Shabnam'],
                fontSize: 10.5,
                fontWeight: sel || accent ? FontWeight.w800 : FontWeight.w500,
                color: tint,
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
    final premium = _items.where((x) => x['premium'] == true).toList();
    final lastMin = _items.where((x) {
      final hasDeal = (x['last_minute'] == true) || ((int.tryParse('${x['discount_percent'] ?? 0}') ?? 0) > 0);
      if (!hasDeal) return false;
      if (_lastMinuteCity.isNotEmpty) return '${x['city']}' == _lastMinuteCity;
      return true;
    }).toList();
    final special = _items.where((x) => x['special'] == true).toList();
    final economy = [..._items]..sort((a, b) => (num.tryParse('${a['price_per_night']}') ?? 0).compareTo(num.tryParse('${b['price_per_night']}') ?? 0));

    final hh = _remaining.inHours.toString().padLeft(2, '0');
    final mm = (_remaining.inMinutes % 60).toString().padLeft(2, '0');
    final ss = (_remaining.inSeconds % 60).toString().padLeft(2, '0');

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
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
                      suffixIcon: (_city.isNotEmpty || _selectedKind.isNotEmpty || _selectedTag.isNotEmpty || _searchCtrl.text.isNotEmpty)
                          ? IconButton(
                              onPressed: () {
                                setState(() {
                                  _city = '';
                                  _selectedKind = '';
                                  _selectedTag = '';
                                  _searchCtrl.clear();
                                });
                                _load();
                              },
                              icon: const Icon(Icons.close_rounded, color: Colors.black54),
                            )
                          : null,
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
          // Category carousel
          SizedBox(
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: kStayCategories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final cat = kStayCategories[i];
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
              itemCount: kStayDestinations.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final d = kStayDestinations[i];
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
                        if (d.assetPath.isNotEmpty)
                          Image.asset(
                            d.assetPath,
                            fit: BoxFit.cover,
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
          const SizedBox(height: 18),
          // Nearby map card
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () async {
                final res = await Navigator.push<DivarLocationResult>(
                  context,
                  MaterialPageRoute(builder: (_) => const DivarMapPickerScreen(initialExact: false)),
                );
                if (res != null) {
                  setState(() => _city = res.city);
                  _load();
                }
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(color: const Color(0xFF0EA5E9).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)),
                      child: const Icon(Icons.map_rounded, color: Color(0xFF0EA5E9), size: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('اقامتگاه‌های دوروبر', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary)),
                          Text('اقامتگاه‌های نزدیک رو روی نقشه پیدا کن', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(color: c.textPrimary, borderRadius: BorderRadius.circular(99)),
                      child: Text('بزن بریم', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.bg)),
                    ),
                  ],
                ),
              ),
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
                        Row(
                          children: [
                            _tickBox(ss),
                            const Text(' : ', style: TextStyle(fontWeight: FontWeight.w900)),
                            _tickBox(mm),
                            const Text(' : ', style: TextStyle(fontWeight: FontWeight.w900)),
                            _tickBox(hh),
                          ],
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
          _header(c, _items.isEmpty ? 'نتیجه‌ای یافت نشد' : 'همه اقامتگاه‌ها (${stayFaNum(_items.length)})'),
          if (_items.isEmpty)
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

  Widget _buildFavorites(KaraColors c) => Scaffold(
        backgroundColor: c.bg,
        appBar: AppBar(
          backgroundColor: c.surface,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          title: const Text('علاقه‌مندی‌های من', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800)),
        ),
        body: _favs.isEmpty
            ? Center(child: Text('هنوز اقامتگاهی را نشان نکرده‌اید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], color: c.textSecondary)))
            : ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: _favs.length,
                itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(bottom: 12), child: _stayCard(c, _favs[i], fullWidth: true)),
              ),
      );

  Widget _buildBookingsAndChats(KaraColors c) => DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: c.bg,
          appBar: AppBar(
            backgroundColor: c.surface,
            surfaceTintColor: Colors.transparent,
            centerTitle: true,
            title: const Text('رزروها و پیام‌ها', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800)),
            bottom: TabBar(
              labelColor: c.primary,
              unselectedLabelColor: c.textSecondary,
              indicatorColor: c.primary,
              tabs: const [Tab(text: 'رزروهای من'), Tab(text: 'چت با میزبان‌ها')],
            ),
          ),
          body: TabBarView(
            children: [
              _bookings.isEmpty
                  ? Center(child: Text('هنوز رزروی ثبت نکرده‌اید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], color: c.textSecondary)))
                  : ListView.builder(
                      padding: const EdgeInsets.all(14),
                      itemCount: _bookings.length,
                      itemBuilder: (_, i) {
                        final b = _bookings[i];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text('${b['title'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary))),
                                  _pill('${b['status'] == 'confirmed' ? 'تأیید شده' : b['status'] == 'cancelled' ? 'لغو شده' : 'ثبت شده'}', const Color(0xFF10B981)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text('کد واچر: ${b['code'] ?? ''} · ${stayFaNum(b['nights'] ?? 1)} شب · ${stayFaNum(b['guests'] ?? 1)} مهمان',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
                              const SizedBox(height: 4),
                              Text('مبلغ کل: ${stayToman(num.tryParse('${b['total'] ?? 0}') ?? 0)}',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.primary)),
                            ],
                          ),
                        );
                      },
                    ),
              _chats.isEmpty
                  ? Center(child: Text('هنوز گفتگویی با میزبان ندارید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], color: c.textSecondary)))
                  : ListView.builder(
                      padding: const EdgeInsets.all(14),
                      itemCount: _chats.length,
                      itemBuilder: (_, i) {
                        final ch = _chats[i];
                        return ListTile(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => StayChatScreen(threadId: '${ch['id']}', threadMeta: ch),
                            ),
                          ),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          tileColor: c.card,
                          leading: CircleAvatar(backgroundColor: c.primary.withValues(alpha: 0.14), child: Icon(Icons.home_work_rounded, color: c.primary)),
                          title: Text('${ch['title'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          subtitle: Text('${ch['last_message'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
                          trailing: Text('${ch['last_time'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, color: c.textSecondary)),
                        );
                      },
                    ),
            ],
          ),
        ),
      );
}
