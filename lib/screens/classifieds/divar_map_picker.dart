import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';
import '../../services/location_service.dart';
import 'divar_data.dart';

class DivarLocationResult {
  final String city;
  final String neighborhood;
  final double lat;
  final double lng;
  final bool exact; // true: exact pin, false: approximate circle
  const DivarLocationResult({
    required this.city,
    required this.neighborhood,
    required this.lat,
    required this.lng,
    required this.exact,
  });
}

/// Interactive Divar-style map location picker screen with Exact vs Approximate confirmation sheet.
class DivarMapPickerScreen extends StatefulWidget {
  final String? initialCity;
  final String? initialNeighborhood;
  final bool initialExact;
  const DivarMapPickerScreen({
    super.key,
    this.initialCity,
    this.initialNeighborhood,
    this.initialExact = false,
  });

  @override
  State<DivarMapPickerScreen> createState() => _DivarMapPickerScreenState();
}

class _DivarMapPickerScreenState extends State<DivarMapPickerScreen> {
  final _searchCtrl = TextEditingController();
  late DivarCity _city;
  String _neighborhood = '';
  double _pinX = 0.5;
  double _pinY = 0.48;
  bool _exact = true;
  bool _locating = false;
  double? _overrideLat;
  double? _overrideLng;

  @override
  void initState() {
    super.initState();
    _city = kDivarCities.firstWhere(
      (c) => c.name == widget.initialCity,
      orElse: () => kDivarCities[1],
    );
    _neighborhood = widget.initialNeighborhood ?? (_city.neighborhoods.isNotEmpty ? _city.neighborhoods.first : '');
    _exact = widget.initialExact;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  double get _computedLat => _overrideLat ?? (_city.lat + (0.5 - _pinY) * 0.08);
  double get _computedLng => _overrideLng ?? (_city.lng + (_pinX - 0.5) * 0.08);

  Future<void> _useCurrentGps() async {
    if (_locating || !mounted) return;
    setState(() => _locating = true);
    final res = await KaraLocationService.instance.ensurePermissionAndFetch(
      promptIfNeeded: true,
      forceRefresh: true,
    );
    if (!mounted) return;
    setState(() => _locating = false);
    if (res.isOk) {
      setState(() {
        _overrideLat = res.lat;
        _overrideLng = res.lng;
        _pinX = 0.5;
        _pinY = 0.5;
        if (res.city.isNotEmpty) {
          final match = kDivarCities.where((c) => c.name == res.city).toList();
          if (match.isNotEmpty) _city = match.first;
        }
        if (res.neighborhood.isNotEmpty) _neighborhood = res.neighborhood;
      });
      karaToast(context, 'موقعیت دقیق شما دریافت شد${res.city.isNotEmpty ? ' (${res.city})' : ''}.');
    } else if (res.message != null) {
      karaToast(context, res.message!);
    }
  }

  void _confirmModal() {
    final c = KaraColors.of(context);
    bool tempExact = _exact;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border.all(color: c.cardBorder),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
                const SizedBox(height: 14),
                Text('تأیید مکان آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
                const SizedBox(height: 10),
                Text(
                  '${_city.name}${_neighborhood.isNotEmpty ? '، $_neighborhood' : ''}',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900, color: c.textPrimary),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _modeCard(
                        c,
                        label: 'نمایش موقعیت دقیق',
                        selected: tempExact,
                        exact: true,
                        onTap: () => setS(() => tempExact = true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _modeCard(
                        c,
                        label: 'نمایش موقعیت حدودی',
                        selected: !tempExact,
                        exact: false,
                        onTap: () => setS(() => tempExact = false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'در حالت موقعیت حدودی، فقط محدوده تقریبی روی نقشه نمایش داده می‌شود تا حریم خصوصی شما حفظ شود.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, height: 1.55, color: c.textSecondary),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.textPrimary,
                          side: BorderSide(color: c.cardBorder),
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        child: const Text('انصراف', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.pop(
                            context,
                            DivarLocationResult(
                              city: _city.name,
                              neighborhood: _neighborhood,
                              lat: _computedLat,
                              lng: _computedLng,
                              exact: tempExact,
                            ),
                          );
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: c.danger,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        child: const Text('تأیید موقعیت', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _modeCard(KaraColors c, {required String label, required bool selected, required bool exact, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? c.danger.withValues(alpha: 0.08) : c.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? c.danger : c.cardBorder, width: selected ? 2 : 1),
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: SizedBox(
                height: 88,
                width: double.infinity,
                child: CustomPaint(
                  painter: _StreetMapPainter(isDark: c.isDark, exact: exact, pinX: 0.5, pinY: 0.5),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontFamilyFallback: const ['Shabnam'],
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? c.danger : c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final q = _searchCtrl.text.trim();
    final filteredCities = q.isEmpty
        ? kDivarCities
        : kDivarCities.where((ct) => ct.name.contains(q) || ct.province.contains(q) || ct.neighborhoods.any((n) => n.contains(q))).toList();

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text('مکان آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800)),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Interactive vector map canvas
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => GestureDetector(
                onTapDown: (d) {
                  setState(() {
                    _pinX = (d.localPosition.dx / box.maxWidth).clamp(0.12, 0.88);
                    _pinY = (d.localPosition.dy / box.maxHeight).clamp(0.12, 0.88);
                  });
                },
                onPanUpdate: (d) {
                  setState(() {
                    _pinX = (d.localPosition.dx / box.maxWidth).clamp(0.12, 0.88);
                    _pinY = (d.localPosition.dy / box.maxHeight).clamp(0.12, 0.88);
                  });
                },
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _StreetMapPainter(isDark: c.isDark, exact: true, pinX: _pinX, pinY: _pinY),
                      ),
                    ),
                    // Floating city badge above pin
                    Positioned(
                      left: (_pinX * box.maxWidth - 65).clamp(10, box.maxWidth - 140),
                      top: (_pinY * box.maxHeight - 66).clamp(10, box.maxHeight - 80),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 8)],
                        ),
                        child: Text(
                          '${_city.name}${_neighborhood.isNotEmpty ? ' • $_neighborhood' : ''}',
                          style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      ),
                    ),
                    // My location button
                    Positioned(
                      bottom: 16,
                      right: 16,
                      child: Material(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(14),
                        elevation: 4,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: _useCurrentGps,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_locating)
                                  SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: c.textPrimary))
                                else
                                  Icon(Icons.my_location_rounded, size: 17, color: c.textPrimary),
                                const SizedBox(width: 6),
                                Text(_locating ? 'در حال مکان‌یابی...' : 'مکان فعلی من', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w700, color: c.textPrimary)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Bottom search & city/neighborhood selector
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(top: BorderSide(color: c.cardBorder)),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 16, offset: const Offset(0, -4))],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, color: c.textPrimary),
                      decoration: InputDecoration(
                        icon: Icon(Icons.search_rounded, color: c.textSecondary, size: 20),
                        hintText: 'جستجوی شهر، محله، خیابان...',
                        hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: filteredCities.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, i) {
                        final ct = filteredCities[i];
                        final sel = ct.name == _city.name;
                        return ChoiceChip(
                          label: Text(ct.name, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: sel ? Colors.white : c.textPrimary)),
                          selected: sel,
                          selectedColor: c.danger,
                          backgroundColor: c.card,
                          side: BorderSide(color: sel ? c.danger : c.cardBorder),
                          onSelected: (_) => setState(() {
                            _city = ct;
                            _neighborhood = ct.neighborhoods.isNotEmpty ? ct.neighborhoods.first : '';
                          }),
                        );
                      },
                    ),
                  ),
                  if (_city.neighborhoods.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 32,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _city.neighborhoods.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, i) {
                          final nb = _city.neighborhoods[i];
                          final sel = nb == _neighborhood;
                          return GestureDetector(
                            onTap: () => setState(() => _neighborhood = nb),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: sel ? c.primary.withValues(alpha: 0.14) : c.card,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: sel ? c.primary : c.cardBorder),
                              ),
                              child: Text(nb, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w600, color: sel ? c.primary : c.textSecondary)),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _confirmModal,
                    style: FilledButton.styleFrom(
                      backgroundColor: c.danger,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('تأیید و انتخاب نوع نمایش', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Static map preview card used inside Ad Detail page.
class DivarMapPreviewCard extends StatelessWidget {
  final String city;
  final String neighborhood;
  final double? lat;
  final double? lng;
  final bool exact;
  const DivarMapPreviewCard({
    super.key,
    required this.city,
    required this.neighborhood,
    this.lat,
    this.lng,
    this.exact = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return GestureDetector(
      onTap: () async {
        final ct = kDivarCities.firstWhere((e) => e.name == city, orElse: () => kDivarCities.first);
        final la = lat ?? ct.lat;
        final ln = lng ?? ct.lng;
        final url = Uri.parse('https://www.openstreetmap.org/?mlat=$la&mlon=$ln#map=${exact ? 16 : 13}/$la/$ln');
        await launchUrl(url, mode: LaunchMode.externalApplication);
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 155,
          width: double.infinity,
          decoration: BoxDecoration(border: Border.all(color: c.cardBorder), borderRadius: BorderRadius.circular(18)),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _StreetMapPainter(isDark: c.isDark, exact: exact, pinX: 0.5, pinY: 0.5)),
              ),
              Positioned(
                bottom: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(exact ? Icons.location_on_rounded : Icons.radar_rounded, size: 15, color: c.danger),
                      const SizedBox(width: 5),
                      Text(
                        '${city.isNotEmpty ? city : 'مکان آگهی'}${neighborhood.isNotEmpty ? ' • $neighborhood' : ''} (${exact ? 'موقعیت دقیق' : 'حدودی'})',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.open_in_new_rounded, color: Colors.white, size: 12),
                      SizedBox(width: 4),
                      Text('باز کردن نقشه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 240.ms);
  }
}

class _StreetMapPainter extends CustomPainter {
  final bool isDark;
  final bool exact;
  final double pinX;
  final double pinY;
  const _StreetMapPainter({required this.isDark, required this.exact, required this.pinX, required this.pinY});

  @override
  void paint(Canvas canvas, Size size) {
    // Background base
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = isDark ? const Color(0xFF1A222D) : const Color(0xFFF0F2EC),
    );
    // Green park block
    final parkPaint = Paint()..color = isDark ? const Color(0xFF1D3328) : const Color(0xFFCDE9C9);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(size.width * 0.58, size.height * 0.08, size.width * 0.36, size.height * 0.52), const Radius.circular(18)),
      parkPaint,
    );
    // Secondary park
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(size.width * 0.06, size.height * 0.62, size.width * 0.28, size.height * 0.30), const Radius.circular(14)),
      parkPaint,
    );
    // Road grid
    final minorRoad = Paint()
      ..color = isDark ? const Color(0xFF283342) : Colors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final majorRoad = Paint()
      ..color = isDark ? const Color(0xFF334155) : const Color(0xFFFFFDF7)
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke;

    for (var i = 1; i <= 6; i++) {
      final y = size.height * (i / 7);
      canvas.drawLine(Offset(0, y), Offset(size.width, y + (i.isEven ? 8 : -6)), minorRoad);
    }
    for (var i = 1; i <= 6; i++) {
      final x = size.width * (i / 7);
      canvas.drawLine(Offset(x, 0), Offset(x + (i.isEven ? -10 : 12), size.height), minorRoad);
    }
    // Major avenues
    final p1 = Path()
      ..moveTo(0, size.height * 0.25)
      ..quadraticBezierTo(size.width * 0.45, size.height * 0.42, size.width, size.height * 0.85);
    canvas.drawPath(p1, majorRoad);
    final p2 = Path()
      ..moveTo(size.width * 0.18, 0)
      ..quadraticBezierTo(size.width * 0.35, size.height * 0.55, size.width * 0.65, size.height);
    canvas.drawPath(p2, majorRoad);

    final center = Offset(size.width * pinX, size.height * pinY);
    if (exact) {
      // Exact red pin marker
      canvas.drawCircle(center.translate(0, 2), 9, Paint()..color = Colors.black.withValues(alpha: 0.18));
      final pinPaint = Paint()..color = const Color(0xFFDC2626);
      canvas.drawCircle(center.translate(0, -14), 11, pinPaint);
      final tri = Path()
        ..moveTo(center.dx - 8, center.dy - 9)
        ..lineTo(center.dx + 8, center.dy - 9)
        ..lineTo(center.dx, center.dy + 2)
        ..close();
      canvas.drawPath(tri, pinPaint);
      canvas.drawCircle(center.translate(0, -14), 4.2, Paint()..color = Colors.white);
    } else {
      // Approximate translucent red circle
      final r = math.min(size.width, size.height) * 0.32;
      canvas.drawCircle(center, r, Paint()..color = const Color(0xFFDC2626).withValues(alpha: 0.16));
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = const Color(0xFFDC2626).withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StreetMapPainter old) =>
      old.isDark != isDark || old.exact != exact || old.pinX != pinX || old.pinY != pinY;
}
