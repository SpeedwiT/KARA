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
                  // Complete framed specs section
                  _buildFullSpecsSection(c, specs, instant),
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
                  // Amenities (Persian labels + notes + other amenities)
                  _buildAmenitiesSection(c, amenities, amenityLabels, specs),
                  // Hygiene & Safety checklists (if registered)
                  _buildHygieneAndSafety(c, specs),
                  const SizedBox(height: 16),
                  // Jalali Pricing Calendar + Seasonal rates + Discounts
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
                        _buildSeasonalAndDiscounts(c, specs, price),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Cancel Policy & Rules (complete check-in window + rules pills + note)
                  _buildRulesSection(c, specs),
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
                  Text('شبی ${stayFaNum(stayToman(price))}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary)),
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

  Widget _buildFullSpecsSection(KaraColors c, Map<String, dynamic> specs, bool instant) {
    final kindLabel = stayKindLabel('${_data['kind'] ?? 'villa'}');
    final spaceType = '${specs['space_type'] ?? _data['space_type'] ?? ''}'.trim();
    final region = '${specs['region'] ?? _data['region'] ?? ''}'.trim();
    final province = '${specs['province'] ?? _data['province'] ?? ''}'.trim();
    final stdGuests = int.tryParse('${specs['standard_guests'] ?? _data['standard_guests'] ?? 0}') ?? 0;
    final maxGuests = int.tryParse('${_data['max_guests'] ?? 0}') ?? 0;
    final bedrooms = int.tryParse('${specs['bedrooms'] ?? _data['bedrooms'] ?? 0}') ?? 0;
    final buildingArea = int.tryParse('${specs['building_area'] ?? _data['building_area'] ?? 0}') ?? 0;
    final landArea = int.tryParse('${specs['land_area'] ?? _data['land_area'] ?? 0}') ?? 0;
    final minNights = int.tryParse('${specs['min_nights'] ?? 0}') ?? 0;
    final ownershipType = '${specs['ownership_type'] ?? ''}'.trim();

    final items = <({IconData icon, String label, String value})>[
      (icon: Icons.villa_rounded, label: 'نوع اقامتگاه', value: kindLabel),
      if (spaceType.isNotEmpty) (icon: Icons.meeting_room_outlined, label: 'نوع فضا', value: spaceType),
      if (region.isNotEmpty) (icon: Icons.landscape_rounded, label: 'بافت منطقه', value: region),
      if (province.isNotEmpty) (icon: Icons.map_outlined, label: 'استان', value: province),
      if (stdGuests > 0) (icon: Icons.group_outlined, label: 'ظرفیت استاندارد', value: '${stayFaNum(stdGuests)} نفر'),
      if (maxGuests > 0) (icon: Icons.groups_rounded, label: 'حداکثر ظرفیت', value: '${stayFaNum(maxGuests)} نفر'),
      if (bedrooms >= 0) (icon: Icons.bed_rounded, label: 'اتاق خواب', value: bedrooms == 0 ? 'بدون اتاق (سوئیت)' : '${stayFaNum(bedrooms)} اتاق'),
      if (buildingArea > 0) (icon: Icons.square_foot_rounded, label: 'زیربنا', value: '${stayFaNum(buildingArea)} متر'),
      if (landArea > 0) (icon: Icons.straighten_rounded, label: 'مساحت زمین', value: '${stayFaNum(landArea)} متر'),
      if (minNights > 0) (icon: Icons.nights_stay_outlined, label: 'حداقل اقامت', value: '${stayFaNum(minNights)} شب'),
      (icon: instant ? Icons.bolt_rounded : Icons.verified_user_outlined, label: 'نوع رزرو', value: instant ? 'رزرو فوری' : 'تأیید میزبان'),
      if (ownershipType.isNotEmpty) (icon: Icons.badge_outlined, label: 'نوع مالکیت', value: ownershipType),
    ];

    // Sleeping spaces
    final sleepMap = specs['sleeping_spaces'] is Map ? Map<String, dynamic>.from(specs['sleeping_spaces'] as Map) : const <String, dynamic>{};
    final sleepRooms = sleepMap['rooms'] is List ? (sleepMap['rooms'] as List).whereType<Map>().toList() : const <Map>[];
    final commonMap = sleepMap['common'] is Map ? Map<String, dynamic>.from(sleepMap['common'] as Map) : const <String, dynamic>{};
    final sleepNote = '${sleepMap['note'] ?? ''}'.trim();

    String formatBeds(Map m) {
      final parts = <String>[];
      final d = int.tryParse('${m['double'] ?? 0}') ?? 0;
      final s = int.tryParse('${m['single'] ?? 0}') ?? 0;
      final t = int.tryParse('${m['traditional'] ?? 0}') ?? 0;
      final f = int.tryParse('${m['sofa'] ?? 0}') ?? 0;
      if (d > 0) parts.add('${stayFaNum(d)} تخت دونفره');
      if (s > 0) parts.add('${stayFaNum(s)} تخت تک‌نفره');
      if (t > 0) parts.add('${stayFaNum(t)} رختخواب سنتی');
      if (f > 0) parts.add('${stayFaNum(f)} مبل تخت‌خواب‌شو');
      return parts.join(' · ');
    }

    final roomLines = <({String title, String detail})>[];
    for (var i = 0; i < sleepRooms.length; i++) {
      final detail = formatBeds(sleepRooms[i]);
      if (detail.isNotEmpty) {
        roomLines.add((title: 'اتاق ${stayFaNum(i + 1)}', detail: detail));
      }
    }
    final commonDetail = formatBeds(commonMap);
    if (commonDetail.isNotEmpty) {
      roomLines.add((title: 'فضای مشترک', detail: commonDetail));
    }

    return Container(
      key: _keys[1],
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
              Icon(Icons.fact_check_outlined, size: 17, color: c.primary),
              const SizedBox(width: 6),
              Text(
                'مشخصات اصلی اقامتگاه',
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (ctx, box) {
              final tileW = (box.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: items
                    .map((it) => SizedBox(
                          width: tileW,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: c.primary.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Icon(it.icon, size: 16, color: c.primary),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        it.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, color: c.textSecondary),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        it.value,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ))
                    .toList(),
              );
            },
          ),
          if (roomLines.isNotEmpty || sleepNote.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.king_bed_outlined, size: 16, color: c.primary),
                      const SizedBox(width: 6),
                      Text(
                        'فضای خواب و تخت‌ها',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...roomLines.map((rl) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${rl.title}: ',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                            ),
                            Expanded(
                              child: Text(
                                rl.detail,
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      )),
                  if (sleepNote.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      sleepNote,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary, height: 1.5),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAmenitiesSection(
    KaraColors c,
    List<String> amenities,
    Map<String, dynamic> amenityLabels,
    Map<String, dynamic> specs,
  ) {
    final notesMap = specs['amenity_notes'] is Map ? Map<String, dynamic>.from(specs['amenity_notes'] as Map) : const <String, dynamic>{};
    final otherAmenities = '${specs['other_amenities'] ?? ''}'.trim();
    final validNotes = notesMap.entries.where((e) => '${e.value}'.trim().isNotEmpty).toList();
    if (amenities.isEmpty && otherAmenities.isEmpty && validNotes.isEmpty) {
      return const SizedBox.shrink();
    }
    final shownAmenities = _amenitiesExpanded ? amenities : amenities.take(10).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(c, 'امکانات اقامتگاه'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (shownAmenities.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: shownAmenities
                      .map((a) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(stayAmenityIcon(a), size: 16, color: c.primary),
                                const SizedBox(width: 6),
                                Text(
                                  stayAmenityLabel(a, amenityLabels),
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                                ),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              if (amenities.length > 10)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setState(() => _amenitiesExpanded = !_amenitiesExpanded),
                    child: Text(
                      _amenitiesExpanded ? 'بستن' : 'مشاهده همه (${stayFaNum(amenities.length)})',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700, color: c.primary),
                    ),
                  ),
                ),
              if (validNotes.isNotEmpty) ...[
                const Divider(height: 20),
                ...validNotes.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(stayAmenityIcon(e.key), size: 14, color: c.primary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${stayAmenityLabel(e.key, amenityLabels)}: ${'${e.value}'.trim()}',
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary, height: 1.45),
                            ),
                          ),
                        ],
                      ),
                    )),
              ],
              if (otherAmenities.isNotEmpty) ...[
                const Divider(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.add_circle_outline_rounded, size: 15, color: c.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'سایر امکانات: $otherAmenities',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHygieneAndSafety(KaraColors c, Map<String, dynamic> specs) {
    final hygiene = specs['hygiene_items'] is List
        ? (specs['hygiene_items'] as List).map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList()
        : <String>[];
    final otherHygiene = '${specs['other_hygiene'] ?? ''}'.trim();
    final safety = specs['safety_items'] is List
        ? (specs['safety_items'] as List).map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList()
        : <String>[];
    if (hygiene.isEmpty && otherHygiene.isEmpty && safety.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hygiene.isNotEmpty || otherHygiene.isNotEmpty) ...[
          const SizedBox(height: 16),
          _sectionTitle(c, 'اقلام و موارد بهداشتی'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...hygiene.map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF10B981)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(item, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textPrimary)),
                          ),
                        ],
                      ),
                    )),
                if (otherHygiene.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'توضیحات بهداشتی: $otherHygiene',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary, height: 1.5),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (safety.isNotEmpty) ...[
          const SizedBox(height: 16),
          _sectionTitle(c, 'تجهیزات ایمنی'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.cardBorder),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: safety
                  .map((item) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0EA5E9).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.shield_outlined, size: 15, color: Color(0xFF0EA5E9)),
                            const SizedBox(width: 6),
                            Text(item, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSeasonalAndDiscounts(KaraColors c, Map<String, dynamic> specs, num basePrice) {
    final nowruz = int.tryParse('${specs['nowruz_rate'] ?? 0}') ?? 0;
    final seasonal = specs['seasonal_rates'] is Map ? Map<String, dynamic>.from(specs['seasonal_rates'] as Map) : const <String, dynamic>{};
    final discounts = specs['discounts'] is Map ? Map<String, dynamic>.from(specs['discounts'] as Map) : const <String, dynamic>{};
    final midDisc = int.tryParse('${discounts['mid_term_percent'] ?? 0}') ?? 0;
    final longDisc = int.tryParse('${discounts['long_term_percent'] ?? 0}') ?? 0;

    final seasonRows = <({String season, int mid, int wknd, int peak})>[];
    for (final s in kStaySeasons) {
      final m = seasonal[s];
      if (m is Map) {
        final mid = int.tryParse('${m['mid'] ?? 0}') ?? 0;
        final wknd = int.tryParse('${m['wknd'] ?? 0}') ?? 0;
        final peak = int.tryParse('${m['peak'] ?? 0}') ?? 0;
        if (mid > 0 || wknd > 0 || peak > 0) {
          seasonRows.add((season: s, mid: mid, wknd: wknd, peak: peak));
        }
      }
    }

    if (seasonRows.isEmpty && midDisc <= 0 && longDisc <= 0 && (nowruz <= 0 || nowruz == basePrice.round())) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (midDisc > 0 || longDisc > 0) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (midDisc > 0)
                    _discountPill(c, 'تخفیف میان‌مدت (هفتگی)', '${stayFaNum(midDisc)}٪'),
                  if (longDisc > 0)
                    _discountPill(c, 'تخفیف بلندمدت (ماهانه)', '${stayFaNum(longDisc)}٪'),
                ],
              ),
              if (seasonRows.isNotEmpty || nowruz > 0) const Divider(height: 20),
            ],
            if (nowruz > 0 && nowruz != basePrice.round())
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    const Icon(Icons.celebration_outlined, size: 16, color: Color(0xFFF59E0B)),
                    const SizedBox(width: 6),
                    Text('نرخ نوروز:', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: c.textSecondary)),
                    const Spacer(),
                    Text(stayFaNum(stayToman(nowruz)), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                  ],
                ),
              ),
            ...seasonRows.map((r) => Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('نرخ فصل ${r.season}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: c.primary)),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            if (r.mid > 0) Text('عادی: ${stayFaNum(stayToman(r.mid))}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                            if (r.wknd > 0) Text('آخر هفته: ${stayFaNum(stayToman(r.wknd))}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                            if (r.peak > 0) Text('ایام اوج: ${stayFaNum(stayToman(r.peak))}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                          ],
                        ),
                      ],
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _discountPill(KaraColors c, String title, String percent) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF10B981).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
        ),
        child: Text(
          '$title: $percent',
          style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF10B981)),
        ),
      );

  Widget _buildRulesSection(KaraColors c, Map<String, dynamic> specs) {
    final checkInFrom = '${specs['check_in_from'] ?? '۱۴:۰۰'}'.trim();
    final checkInTo = specs['check_in_24h'] == true ? 'نامحدود (۲۴ ساعته)' : '${specs['check_in_to'] ?? ''}'.trim();
    final checkOut = '${specs['check_out_time'] ?? '۱۱ صبح'}'.trim();
    final rules = specs['rules'] is Map ? Map<String, dynamic>.from(specs['rules'] as Map) : const <String, dynamic>{};
    final ruleNote = '${rules['note'] ?? ''}'.trim();
    final ruleDefs = <({String key, String label, IconData icon})>[
      (key: 'pets', label: 'حیوان خانگی', icon: Icons.pets_rounded),
      (key: 'party', label: 'مهمانی و دورهمی', icon: Icons.celebration_rounded),
      (key: 'smoking', label: 'استعمال دخانیات', icon: Icons.smoke_free_rounded),
      (key: 'foreign', label: 'پذیرش اتباع خارجی', icon: Icons.public_rounded),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(c, 'مقررات لغو و تحویل'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('سیاست ${stayCancelLabel('${_data['cancel_policy'] ?? 'balanced'}')}', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.primary)),
              const SizedBox(height: 4),
              Text(stayCancelDesc('${_data['cancel_policy'] ?? 'balanced'}'), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)),
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(11), border: Border.all(color: c.cardBorder)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('ساعت ورود', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                          const SizedBox(height: 2),
                          Text(
                            checkInTo.isNotEmpty ? '$checkInFrom تا $checkInTo' : checkInFrom,
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(11), border: Border.all(color: c.cardBorder)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('ساعت خروج', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                          const SizedBox(height: 2),
                          Text(checkOut, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (rules.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ruleDefs.where((r) => rules.containsKey(r.key)).map((r) {
                    final allowed = rules[r.key] == true;
                    final col = allowed ? const Color(0xFF10B981) : const Color(0xFFEF4444);
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: col.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: col.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(r.icon, size: 14, color: col),
                          const SizedBox(width: 5),
                          Text(
                            '${r.label}: ${allowed ? 'مجاز' : 'غیرمجاز'}',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: col),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (ruleNote.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'توضیحات قوانین: $ruleNote',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary, height: 1.5),
                ),
              ],
            ],
          ),
        ),
      ],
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
