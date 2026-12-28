import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../classifieds/divar_map_picker.dart';
import 'stay_chat_screen.dart';
import 'stay_data.dart';

class StayDetailScreen extends StatefulWidget {
  final int listingId;
  final Map<String, dynamic>? initialData;

  const StayDetailScreen({super.key, required this.listingId, this.initialData});

  @override
  State<StayDetailScreen> createState() => _StayDetailScreenState();
}

class _StayDetailScreenState extends State<StayDetailScreen> {
  final _scroll = ScrollController();
  final _pageCtrl = PageController();
  final _keys = List.generate(6, (_) => GlobalKey());
  int _activeTab = 0;
  int _photoIdx = 0;
  bool _loading = true;
  bool _descExpanded = false;
  bool _amenitiesExpanded = false;
  bool _fav = false;
  Map<String, dynamic> _data = {};

  // Booking selection
  DateTime _checkIn = DateTime.now().add(const Duration(days: 1));
  DateTime _checkOut = DateTime.now().add(const Duration(days: 3));
  int _guests = 2;

  static const _tabs = ['تصاویر', 'مشخصات', 'نرخ', 'نقشه', 'نظرات', 'میزبان'];

  @override
  void initState() {
    super.initState();
    if (widget.initialData != null) {
      _data = Map<String, dynamic>.from(widget.initialData!);
      _fav = _data['favorite'] == true;
      _loading = false;
    }
    _fetch();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    try {
      final api = context.read<AppProvider>().api;
      final res = await api.getHotel(widget.listingId);
      if (!mounted) return;
      setState(() {
        _data = res;
        _fav = res['favorite'] == true;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _jumpTo(int i) {
    setState(() => _activeTab = i);
    final ctx = _keys[i].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 360), curve: Curves.easeOutCubic, alignment: 0.08);
    }
  }

  Future<void> _toggleFav() async {
    setState(() => _fav = !_fav);
    try {
      await context.read<AppProvider>().api.toggleStayFavorite(widget.listingId);
    } catch (_) {
      if (mounted) setState(() => _fav = !_fav);
    }
  }

  Future<void> _openChat() async {
    try {
      final api = context.read<AppProvider>().api;
      final res = await api.openStayChat(widget.listingId);
      if (!mounted) return;
      final th = Map<String, dynamic>.from((res['thread'] as Map?) ?? {});
      final msgs = (res['messages'] is List)
          ? (res['messages'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StayChatScreen(
            threadId: '${th['id'] ?? ''}',
            threadMeta: th,
            initialMessages: msgs,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('امکان شروع گفتگو با میزبان وجود ندارد.')),
      );
    }
  }

  void _openBookingSheet() {
    final c = KaraColors.of(context);
    final price = num.tryParse('${_data['price_per_night'] ?? 0}') ?? 0;
    final maxGuests = int.tryParse('${_data['max_guests'] ?? 6}') ?? 6;
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    bool submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final nights = _checkOut.difference(_checkIn).inDays.clamp(1, 30);
          final total = price * nights;
          final jIn = Jalali.fromDateTime(_checkIn);
          final jOut = Jalali.fromDateTime(_checkOut);
          return Container(
            padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(ctx).viewInsets.bottom + 22),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border.all(color: c.cardBorder),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 14),
                  Text('درخواست رزرو (رایگان)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900, color: c.textPrimary)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(context: ctx, initialDate: _checkIn, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                            if (picked != null) {
                              setS(() {
                                _checkIn = picked;
                                if (!_checkOut.isAfter(_checkIn)) _checkOut = _checkIn.add(const Duration(days: 1));
                              });
                            }
                          },
                          icon: const Icon(Icons.login_rounded, size: 16),
                          label: Text('ورود: ${stayFaNum(jIn.month)}/${stayFaNum(jIn.day)}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(context: ctx, initialDate: _checkOut, firstDate: _checkIn.add(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 365)));
                            if (picked != null) setS(() => _checkOut = picked);
                          },
                          icon: const Icon(Icons.logout_rounded, size: 16),
                          label: Text('خروج: ${stayFaNum(jOut.month)}/${stayFaNum(jOut.day)}', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
                    child: Row(
                      children: [
                        Text('تعداد نفرات (حداکثر ${stayFaNum(maxGuests)})', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary)),
                        const Spacer(),
                        IconButton(onPressed: () => setS(() => _guests = (_guests - 1).clamp(1, maxGuests)), icon: const Icon(Icons.remove_circle_outline_rounded)),
                        Text(stayFaNum(_guests), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w900, color: c.textPrimary)),
                        IconButton(onPressed: () => setS(() => _guests = (_guests + 1).clamp(1, maxGuests)), icon: const Icon(Icons.add_circle_outline_rounded)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(labelText: 'نام و نام خانوادگی مهمان', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(labelText: 'شماره تماس', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: [
                        Text('جمع تخمینی (${stayFaNum(nights)} شب):', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary)),
                        const Spacer(),
                        Text(stayToman(total), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.primary)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.verified_user_rounded, color: Color(0xFF10B981), size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('ضمانت تحویل کارا: وجه شما تا زمان تحویل اقامتگاه نزد کارا محفوظ است.',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              setS(() => submitting = true);
                              try {
                                final res = await context.read<AppProvider>().api.bookHotel({
                                  'listing_id': widget.listingId,
                                  'check_in': '${_checkIn.year}-${_checkIn.month.toString().padLeft(2, '0')}-${_checkIn.day.toString().padLeft(2, '0')}',
                                  'check_out': '${_checkOut.year}-${_checkOut.month.toString().padLeft(2, '0')}-${_checkOut.day.toString().padLeft(2, '0')}',
                                  'guests': _guests,
                                  'guest_name': nameCtrl.text.trim(),
                                  'guest_phone': phoneCtrl.text.trim(),
                                });
                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                                _showVoucher('${res['voucher_code'] ?? ''}', status: '${res['status'] ?? 'pending'}');
                              } catch (_) {
                                setS(() => submitting = false);
                                if (!ctx.mounted) return;
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(content: Text('ثبت رزرو ناموفق بود. لطفاً دوباره تلاش کنید.')),
                                );
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: c.primary,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: submitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('ثبت درخواست رزرو', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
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

  void _showVoucher(String code, {String status = 'pending'}) {
    final isConfirmed = status == 'confirmed';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Icon(
              isConfirmed ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
              color: isConfirmed ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
              size: 28,
            ),
            const SizedBox(width: 8),
            Text(
              isConfirmed ? 'رزرو قطعی شد!' : 'درخواست رزرو ثبت شد',
              style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w900, fontSize: 15.5),
            ),
          ],
        ),
        content: Text(
          isConfirmed
              ? 'کد واچر رزرو شما: $code\nآدرس دقیق اقامتگاه اکنون در جزئیات و بخش «رزروهای من» قابل مشاهده است.'
              : 'کد پیگیری شما: $code\n\nدرخواست شما برای مدیریت ارسال شد. پس از بررسی و تأیید میزبان، اعلان تأیید و آدرس دقیق اقامتگاه برای شما ارسال می‌شود.',
          style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, height: 1.6),
        ),
        actions: [
          FilledButton(onPressed: () {
            Navigator.pop(ctx);
            _fetch();
          }, child: const Text('متوجه شدم')),
        ],
      ),
    );
  }

  void _openReviewSheet() {
    final c = KaraColors.of(context);
    final commentCtrl = TextEditingController();
    int acc = 5, hst = 5, cln = 5, loc = 5;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Container(
          padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
          decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ثبت نظر و امتیاز', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
              const SizedBox(height: 10),
              _starRow(c, 'صحت مطالب', acc, (v) => setS(() => acc = v)),
              _starRow(c, 'رفتار میزبان', hst, (v) => setS(() => hst = v)),
              _starRow(c, 'نظافت', cln, (v) => setS(() => cln = v)),
              _starRow(c, 'موقعیت مکانی', loc, (v) => setS(() => loc = v)),
              const SizedBox(height: 8),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: InputDecoration(hintText: 'تجربه خود از اقامت را بنویسید...', filled: true, fillColor: c.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    if (commentCtrl.text.trim().isEmpty) return;
                    try {
                      await context.read<AppProvider>().api.addStayReview(widget.listingId, {
                        'accuracy': acc,
                        'host': hst,
                        'cleanliness': cln,
                        'location': loc,
                        'comment': commentCtrl.text.trim(),
                      });
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      _fetch();
                    } catch (_) {}
                  },
                  child: const Text('ارسال نظر', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _starRow(KaraColors c, String label, int val, ValueChanged<int> onTap) => Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary))),
          ...List.generate(5, (i) => IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => onTap(i + 1),
                icon: Icon(i < val ? Icons.star_rounded : Icons.star_border_rounded, color: const Color(0xFFF59E0B), size: 22),
              )),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading && _data.isEmpty) {
      return Scaffold(backgroundColor: c.bg, body: Center(child: CircularProgressIndicator(color: c.primary)));
    }
    final images = (_data['images'] is List) ? (_data['images'] as List).map((e) => '$e').where((e) => e.isNotEmpty).toList() : <String>[];
    final specs = (_data['specs'] is Map) ? Map<String, dynamic>.from(_data['specs'] as Map) : <String, dynamic>{};
    final amenities = (_data['amenities'] is List) ? (_data['amenities'] as List).map((e) => '$e').toList() : <String>[];
    final amenityLabels = (_data['amenity_labels'] is Map) ? Map<String, dynamic>.from(_data['amenity_labels'] as Map) : <String, dynamic>{};
    final reviews = (_data['reviews'] is List) ? (_data['reviews'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
    final bd = (_data['ratings_breakdown'] is Map) ? Map<String, dynamic>.from(_data['ratings_breakdown'] as Map) : <String, dynamic>{};
    final price = num.tryParse('${_data['price_per_night'] ?? 0}') ?? 0;
    final oldPrice = num.tryParse('${_data['old_price'] ?? 0}') ?? 0;
    final disc = int.tryParse('${_data['discount_percent'] ?? 0}') ?? 0;
    final rating = double.tryParse('${_data['rating'] ?? 0}') ?? 0;
    final premium = _data['premium'] == true;
    final instant = _data['instant_book'] == true;
    final title = '${_data['title'] ?? 'اقامتگاه'}';
    final city = '${_data['city'] ?? ''}';
    final nb = '${_data['neighborhood'] ?? ''}';
    final exactMap = _data['exact_map'] == true;
    final lat = double.tryParse('${_data['lat'] ?? ''}') ?? 36.9022;
    final lng = double.tryParse('${_data['lng'] ?? ''}') ?? 50.6584;

    return Scaffold(
      backgroundColor: c.bg,
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: c.surface,
            actions: [
              IconButton(
                onPressed: _toggleFav,
                icon: Icon(_fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: _fav ? const Color(0xFFEF4444) : Colors.white),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                key: _keys[0],
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    images.isEmpty
                        ? Container(color: c.card, child: Icon(Icons.villa_rounded, size: 72, color: c.textSecondary))
                        : PageView.builder(
                            controller: _pageCtrl,
                            onPageChanged: (i) => setState(() => _photoIdx = i),
                            itemCount: images.length,
                            itemBuilder: (_, i) => Hero(
                              tag: 'stay-${widget.listingId}-$i',
                              child: CachedNetworkImage(imageUrl: images[i], fit: BoxFit.cover),
                            ),
                          ),
                    Positioned(
                      bottom: 14,
                      left: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(99)),
                        child: Text('${stayFaNum(_photoIdx + 1)} از ${stayFaNum(images.isEmpty ? 1 : images.length)}',
                            style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Colors.white)),
                      ),
                    ),
                    if (images.length > 1)
                      Positioned(
                        bottom: 18,
                        right: 0,
                        left: 0,
                        child: Center(
                          child: SmoothPageIndicator(
                            controller: _pageCtrl,
                            count: images.length,
                            effect: const ExpandingDotsEffect(dotHeight: 6, dotWidth: 6, activeDotColor: Colors.white, dotColor: Colors.white54),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 90,
                      right: 14,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (premium) _badge('ممتاز', const Color(0xFFF59E0B), Icons.auto_awesome_rounded),
                          if (instant) ...[const SizedBox(height: 6), _badge('رزرو فوری', const Color(0xFF10B981), Icons.bolt_rounded)],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Sticky anchor tab bar
          SliverPersistentHeader(
            pinned: true,
            delegate: _AnchorHeader(
              height: 46,
              child: Container(
                color: c.surface,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  itemCount: _tabs.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final sel = _activeTab == i;
                    return GestureDetector(
                      onTap: () => _jumpTo(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: sel ? c.primary : c.card,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: sel ? c.primary : c.cardBorder),
                        ),
                        child: Text(_tabs[i], style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: sel ? Colors.white : c.textPrimary)),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title & rating
                  Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 19, fontWeight: FontWeight.w900, color: c.textPrimary)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined, size: 15, color: c.textSecondary),
                      const SizedBox(width: 4),
                      Text('$city${nb.isNotEmpty ? '، $nb' : ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary)),
                      const Spacer(),
                      const Icon(Icons.star_rounded, size: 17, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 3),
                      Text('${stayFaNum(rating)} (${stayFaNum(reviews.length)} نظر)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Quick specs
                  Container(
                    key: _keys[1],
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        _specPill(c, Icons.villa_rounded, stayKindLabel('${_data['kind'] ?? 'villa'}')),
                        _specPill(c, Icons.people_rounded, 'تا ${stayFaNum(_data['max_guests'] ?? 6)} مهمان'),
                        _specPill(c, Icons.bed_rounded, '${stayFaNum(_data['bedrooms'] ?? 1)} اتاق خواب'),
                        if ((int.tryParse('${_data['building_area'] ?? 0}') ?? 0) > 0)
                          _specPill(c, Icons.square_foot_rounded, '${stayFaNum(_data['building_area'])} متر'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Description
                  _sectionTitle(c, 'درباره اقامتگاه'),
                  Text(
                    '${_data['description'] ?? 'اقامتگاهی دنج، تمیز و آماده پذیرایی از شما و همراهانتان.'}',
                    maxLines: _descExpanded ? 50 : 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, height: 1.7, color: c.textSecondary),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _descExpanded = !_descExpanded),
                    child: Text(_descExpanded ? 'نمایش کمتر' : 'مشاهده کامل', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700, color: c.primary)),
                  ),
                  // Amenities
                  _sectionTitle(c, 'امکانات اقامتگاه'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: (_amenitiesExpanded ? amenities : amenities.take(6).toList()).map((a) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.cardBorder)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(stayAmenityIcon(a), size: 16, color: c.primary),
                              const SizedBox(width: 6),
                              Text(stayAmenityLabel(a, amenityLabels), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textPrimary)),
                            ],
                          ),
                        )).toList(),
                  ),
                  if (amenities.length > 6)
                    TextButton(
                      onPressed: () => setState(() => _amenitiesExpanded = !_amenitiesExpanded),
                      child: Text(_amenitiesExpanded ? 'بستن' : 'مشاهده همه (${stayFaNum(amenities.length)})', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700, color: c.primary)),
                    ),
                  const SizedBox(height: 16),
                  // Jalali Pricing Calendar
                  Container(
                    key: _keys[2],
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(c, 'تقویم نرخ شمسی'),
                        SizedBox(
                          height: 82,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: 14,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final d = DateTime.now().add(Duration(days: i));
                              final j = Jalali.fromDateTime(d);
                              final isWknd = d.weekday == DateTime.thursday || d.weekday == DateTime.friday;
                              final dayPrice = isWknd ? (price * 1.25).round() : price.round();
                              return Container(
                                width: 84,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: isWknd ? const Color(0xFFF59E0B).withValues(alpha: 0.12) : c.card,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: isWknd ? const Color(0xFFF59E0B).withValues(alpha: 0.45) : c.cardBorder),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text('${stayFaNum(j.day)} ${j.formatter.mN}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                    const SizedBox(height: 4),
                                    Text('${stayFaNum((dayPrice / 1000).round())} هزار', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: isWknd ? const Color(0xFFD97706) : c.primary)),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Cancel Policy & Rules
                  _sectionTitle(c, 'مقررات لغو و تحویل'),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('سیاست ${stayCancelLabel('${_data['cancel_policy'] ?? 'balanced'}')}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.primary)),
                        const SizedBox(height: 4),
                        Text(stayCancelDesc('${_data['cancel_policy'] ?? 'balanced'}'), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)),
                        const Divider(height: 20),
                        Text('ورود: ${specs['check_in_from'] ?? '۱۴:۰۰'}  ·  خروج: ${specs['check_out_time'] ?? '۱۱ صبح'}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Map
                  Container(
                    key: _keys[3],
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(c, exactMap ? 'موقعیت دقیق روی نقشه' : 'محدوده تقریبی اقامتگاه'),
                        DivarMapPreviewCard(city: city, neighborhood: nb, lat: lat, lng: lng, exact: exactMap),
                        if (!exactMap)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('آدرس و لوکیشن دقیق پس از تأیید رزرو برای شما نمایش داده می‌شود.',
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Ratings & Reviews
                  Container(
                    key: _keys[4],
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: _sectionTitle(c, 'امتیازات و نظرات')),
                            TextButton.icon(
                              onPressed: _openReviewSheet,
                              icon: const Icon(Icons.rate_review_outlined, size: 16),
                              label: const Text('ثبت نظر', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                          child: Column(
                            children: [
                              _ratingBar(c, 'صحت مطالب', double.tryParse('${bd['accuracy'] ?? rating}') ?? 4.8),
                              _ratingBar(c, 'رفتار میزبان', double.tryParse('${bd['host'] ?? rating}') ?? 4.9),
                              _ratingBar(c, 'نظافت', double.tryParse('${bd['cleanliness'] ?? rating}') ?? 4.8),
                              _ratingBar(c, 'مکان', double.tryParse('${bd['location'] ?? rating}') ?? 4.7),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...reviews.map((rv) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text('${rv['author'] ?? 'مهمان کارا'}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                                      const Spacer(),
                                      const Icon(Icons.star_rounded, size: 14, color: Color(0xFFF59E0B)),
                                      Text(' ${stayFaNum(rv['rating'] ?? 5)}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textPrimary)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text('${rv['comment'] ?? rv['text'] ?? ''}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, height: 1.55, color: c.textSecondary)),
                                ],
                              ),
                            )),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Host Card
                  Container(
                    key: _keys[5],
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                    child: Row(
                      children: [
                        CircleAvatar(radius: 26, backgroundColor: c.primary.withValues(alpha: 0.14), child: Icon(Icons.person_rounded, color: c.primary, size: 28)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${_data['host_name'] ?? 'میزبان کارا'}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary)),
                              Text('کد میزبان: ${_data['host_kara_id'] ?? 'K-1000'} · +${stayFaNum(_data['host_bookings'] ?? 20)} رزرو موفق',
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.cardBorder))),
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (oldPrice > price && disc > 0)
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(6)),
                          child: Text('${stayFaNum(disc)}٪', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                        const SizedBox(width: 4),
                        Text(stayToman(oldPrice), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, decoration: TextDecoration.lineThrough, color: c.textSecondary)),
                      ],
                    ),
                  Text('شبی ${stayToman(price)}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary)),
                ],
              ),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                onPressed: _openChat,
                tooltip: 'چت با میزبان',
                icon: Icon(Icons.chat_bubble_outline_rounded, color: c.primary),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: FilledButton(
                  onPressed: _openBookingSheet,
                  style: FilledButton.styleFrom(
                    backgroundColor: c.primary,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('درخواست رزرو', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ).animate().slideY(begin: 0.2, end: 0, duration: 240.ms),
      ),
    );
  }

  Widget _badge(String text, Color color, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 4),
            Text(text, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
          ],
        ),
      );

  Widget _specPill(KaraColors c, IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.cardBorder)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: c.primary),
            const SizedBox(width: 5),
            Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
      );

  Widget _sectionTitle(KaraColors c, String title) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
      );

  Widget _ratingBar(KaraColors c, String label, double val) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(width: 90, child: Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: (val / 5.0).clamp(0, 1), minHeight: 7, backgroundColor: c.cardBorder, valueColor: const AlwaysStoppedAnimation(Color(0xFFF59E0B))),
              ),
            ),
            const SizedBox(width: 8),
            Text(stayFaNum(val.toStringAsFixed(1)), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary)),
          ],
        ),
      );
}

class _AnchorHeader extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;
  _AnchorHeader({required this.height, required this.child});
  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;
  @override
  bool shouldRebuild(covariant _AnchorHeader oldDelegate) => oldDelegate.child != child;
}
