import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;
import '../../services/location_service.dart';
import '../../theme/kara/kara_colors.dart';
import 'iran_locations.dart';

class IranPickedLocation {
  final double lat;
  final double lng;
  final String province;
  final String city;
  final String neighborhood;
  const IranPickedLocation({
    required this.lat,
    required this.lng,
    required this.province,
    required this.city,
    required this.neighborhood,
  });
}

/// Canonical coordinates for all 31 Iranian provincial capitals + major cities.
/// Used both for instant offline reverse-geocoding fallback and for flying the
/// map when a user picks a province/city from dropdown selectors.
const List<({String province, String city, double lat, double lng})> kIranCityCoords = [
  // مازندران
  (province: 'مازندران', city: 'ساری', lat: 36.5633, lng: 53.0601),
  (province: 'مازندران', city: 'بابل', lat: 36.5513, lng: 52.6790),
  (province: 'مازندران', city: 'امیرکلا', lat: 36.6012, lng: 52.6650),
  (province: 'مازندران', city: 'آمل', lat: 36.4696, lng: 52.3507),
  (province: 'مازندران', city: 'قائم‌شهر', lat: 36.4631, lng: 52.8601),
  (province: 'مازندران', city: 'بابلسر', lat: 36.7025, lng: 52.6576),
  (province: 'مازندران', city: 'رامسر', lat: 36.9022, lng: 50.6584),
  (province: 'مازندران', city: 'چالوس', lat: 36.6550, lng: 51.4204),
  (province: 'مازندران', city: 'نوشهر', lat: 36.6481, lng: 51.4962),
  (province: 'مازندران', city: 'تنکابن', lat: 36.8163, lng: 50.8738),
  (province: 'مازندران', city: 'بهشهر', lat: 36.6924, lng: 53.5526),
  (province: 'مازندران', city: 'نور', lat: 36.5735, lng: 52.0138),
  (province: 'مازندران', city: 'محمودآباد', lat: 36.6319, lng: 52.2629),
  (province: 'مازندران', city: 'فریدونکنار', lat: 36.6864, lng: 52.5225),
  (province: 'مازندران', city: 'جویبار', lat: 36.6410, lng: 52.9121),
  (province: 'مازندران', city: 'نکا', lat: 36.6508, lng: 53.2990),
  // تهران
  (province: 'تهران', city: 'تهران', lat: 35.6892, lng: 51.3890),
  (province: 'تهران', city: 'شهریار', lat: 35.6598, lng: 51.0593),
  (province: 'تهران', city: 'اسلامشهر', lat: 35.5446, lng: 51.2302),
  (province: 'تهران', city: 'ورامین', lat: 35.3242, lng: 51.6457),
  (province: 'تهران', city: 'دماوند', lat: 35.7178, lng: 52.0650),
  (province: 'تهران', city: 'پردیس', lat: 35.7417, lng: 51.8124),
  (province: 'تهران', city: 'ری', lat: 35.5935, lng: 51.4383),
  // البرز
  (province: 'البرز', city: 'کرج', lat: 35.8400, lng: 50.9391),
  (province: 'البرز', city: 'ساوجبلاغ', lat: 35.9557, lng: 50.6806),
  (province: 'البرز', city: 'فردیس', lat: 35.7244, lng: 50.9884),
  // گیلان
  (province: 'گیلان', city: 'رشت', lat: 37.2808, lng: 49.5832),
  (province: 'گیلان', city: 'بندر انزلی', lat: 37.4732, lng: 49.4576),
  (province: 'گیلان', city: 'لاهیجان', lat: 37.2071, lng: 50.0034),
  (province: 'گیلان', city: 'لنگرود', lat: 37.1970, lng: 50.1535),
  (province: 'گیلان', city: 'رودسر', lat: 37.1376, lng: 50.2880),
  (province: 'گیلان', city: 'آستارا', lat: 38.4291, lng: 48.8720),
  (province: 'گیلان', city: 'ماسال', lat: 37.3632, lng: 49.1329),
  (province: 'گیلان', city: 'فومن', lat: 37.2239, lng: 49.3125),
  // گلستان
  (province: 'گلستان', city: 'گرگان', lat: 36.8427, lng: 54.4439),
  (province: 'گلستان', city: 'گنبد کاووس', lat: 37.2500, lng: 55.1672),
  (province: 'گلستان', city: 'علی‌آباد کتول', lat: 36.9084, lng: 54.8675),
  // خراسان رضوی، شمالی، جنوبی
  (province: 'خراسان رضوی', city: 'مشهد', lat: 36.2605, lng: 59.6168),
  (province: 'خراسان رضوی', city: 'نیشابور', lat: 36.2133, lng: 58.7958),
  (province: 'خراسان رضوی', city: 'سبزوار', lat: 36.2126, lng: 57.6819),
  (province: 'خراسان رضوی', city: 'تربت حیدریه', lat: 35.2740, lng: 59.2195),
  (province: 'خراسان شمالی', city: 'بجنورد', lat: 37.4747, lng: 57.3290),
  (province: 'خراسان جنوبی', city: 'بیرجند', lat: 32.8663, lng: 59.2211),
  // اصفهان
  (province: 'اصفهان', city: 'اصفهان', lat: 32.6546, lng: 51.6680),
  (province: 'اصفهان', city: 'کاشان', lat: 33.9850, lng: 51.4100),
  (province: 'اصفهان', city: 'خمینی‌شهر', lat: 32.6856, lng: 51.5359),
  (province: 'اصفهان', city: 'نجف‌آباد', lat: 32.6344, lng: 51.3668),
  (province: 'اصفهان', city: 'شاهین‌شهر', lat: 32.8579, lng: 51.5529),
  // فارس
  (province: 'فارس', city: 'شیراز', lat: 29.5918, lng: 52.5837),
  (province: 'فارس', city: 'مرودشت', lat: 29.8742, lng: 52.8025),
  (province: 'فارس', city: 'جهرم', lat: 28.5000, lng: 53.5605),
  (province: 'فارس', city: 'کازرون', lat: 29.6195, lng: 51.6541),
  // آذربایجان شرقی، غربی، اردبیل
  (province: 'آذربایجان شرقی', city: 'تبریز', lat: 38.0962, lng: 46.2738),
  (province: 'آذربایجان شرقی', city: 'مراغه', lat: 37.3919, lng: 46.2391),
  (province: 'آذربایجان شرقی', city: 'مرند', lat: 38.4329, lng: 45.7749),
  (province: 'آذربایجان غربی', city: 'ارومیه', lat: 37.5527, lng: 45.0761),
  (province: 'آذربایجان غربی', city: 'خوی', lat: 38.5503, lng: 44.9521),
  (province: 'اردبیل', city: 'اردبیل', lat: 38.2498, lng: 48.2933),
  (province: 'اردبیل', city: 'سرعین', lat: 38.1514, lng: 48.0708),
  // خوزستان
  (province: 'خوزستان', city: 'اهواز', lat: 31.3183, lng: 48.6706),
  (province: 'خوزستان', city: 'آبادان', lat: 30.3392, lng: 48.3043),
  (province: 'خوزستان', city: 'خرمشهر', lat: 30.4397, lng: 48.1664),
  (province: 'خوزستان', city: 'دزفول', lat: 32.3811, lng: 48.4058),
  (province: 'خوزستان', city: 'ماهشهر', lat: 30.5589, lng: 49.1981),
  // هرمزگان
  (province: 'هرمزگان', city: 'بندرعباس', lat: 27.1865, lng: 56.2808),
  (province: 'هرمزگان', city: 'کیش', lat: 26.5325, lng: 53.9868),
  (province: 'هرمزگان', city: 'قشم', lat: 26.9581, lng: 56.2719),
  // سایر استان‌ها
  (province: 'قم', city: 'قم', lat: 34.6416, lng: 50.8746),
  (province: 'قزوین', city: 'قزوین', lat: 36.2688, lng: 50.0041),
  (province: 'زنجان', city: 'زنجان', lat: 36.6736, lng: 48.4787),
  (province: 'همدان', city: 'همدان', lat: 34.7989, lng: 48.5146),
  (province: 'همدان', city: 'ملایر', lat: 34.2969, lng: 48.8235),
  (province: 'کرمانشاه', city: 'کرمانشاه', lat: 34.3142, lng: 47.0650),
  (province: 'کردستان', city: 'سنندج', lat: 35.3144, lng: 46.9923),
  (province: 'مرکزی', city: 'اراک', lat: 34.0917, lng: 49.6892),
  (province: 'مرکزی', city: 'ساوه', lat: 35.0213, lng: 50.3566),
  (province: 'لرستان', city: 'خرم‌آباد', lat: 33.4878, lng: 48.3558),
  (province: 'لرستان', city: 'بروجرد', lat: 33.8973, lng: 48.7516),
  (province: 'ایلام', city: 'ایلام', lat: 33.6374, lng: 46.4227),
  (province: 'یزد', city: 'یزد', lat: 31.8974, lng: 54.3569),
  (province: 'کرمان', city: 'کرمان', lat: 30.2839, lng: 57.0834),
  (province: 'کرمان', city: 'رفسنجان', lat: 30.4067, lng: 55.9939),
  (province: 'سیستان و بلوچستان', city: 'زاهدان', lat: 29.4963, lng: 60.8629),
  (province: 'سیستان و بلوچستان', city: 'چابهار', lat: 25.2919, lng: 60.6430),
  (province: 'بوشهر', city: 'بوشهر', lat: 28.9234, lng: 50.8203),
  (province: 'سمنان', city: 'سمنان', lat: 35.5769, lng: 53.3953),
  (province: 'سمنان', city: 'شاهرود', lat: 36.4182, lng: 54.9763),
  (province: 'چهارمحال و بختیاری', city: 'شهرکرد', lat: 32.3256, lng: 50.8644),
  (province: 'کهگیلویه و بویراحمد', city: 'یاسوج', lat: 30.6684, lng: 51.5876),
];

({String province, String city}) resolveNearestIranCity(double lat, double lng) {
  var best = kIranCityCoords.first;
  var bestDist = double.infinity;
  for (final c in kIranCityCoords) {
    final dLat = lat - c.lat;
    final dLng = (lng - c.lng) * math.cos(lat * math.pi / 180.0);
    final d2 = dLat * dLat + dLng * dLng;
    if (d2 < bestDist) {
      bestDist = d2;
      best = c;
    }
  }
  return (province: best.province, city: best.city);
}

({double lat, double lng})? iranCoordsFor(String province, String city) {
  final cNorm = city.trim();
  final pNorm = province.trim();
  for (final e in kIranCityCoords) {
    if (e.city == cNorm) return (lat: e.lat, lng: e.lng);
  }
  for (final e in kIranCityCoords) {
    if (e.province == pNorm) return (lat: e.lat, lng: e.lng);
  }
  return null;
}

/// Smooth, fast, interactive OpenStreetMap slippy tile map of Iran featuring:
/// - 1-finger pan + 2-finger pinch-to-zoom + double-tap zoom
/// - Live animated pin lift while dragging & drop bounce on release
/// - Street / Satellite layer toggle
/// - Automatic Nominatim reverse-geocoding into canonical Iran province & city
/// - Zero city list clutter below the map
class IranOsmMapWidget extends StatefulWidget {
  final double initialLat;
  final double initialLng;
  final int initialZoom;
  final ValueChanged<IranPickedLocation> onLocationChanged;

  const IranOsmMapWidget({
    super.key,
    this.initialLat = 36.9022,
    this.initialLng = 50.6584,
    this.initialZoom = 11,
    required this.onLocationChanged,
  });

  @override
  State<IranOsmMapWidget> createState() => _IranOsmMapWidgetState();
}

class _IranOsmMapWidgetState extends State<IranOsmMapWidget> {
  late double _lat;
  late double _lng;
  late int _zoom;
  bool _satellite = false;
  bool _dragging = false;
  bool _geocoding = false;
  bool _locating = false;
  double? _gpsLat;
  double? _gpsLng;
  double _pinchScale = 1.0;
  double _lastScale = 1.0;
  Offset _lastFocal = Offset.zero;
  String _detectedProvince = 'مازندران';
  String _detectedCity = 'رامسر';
  String _detectedNeighborhood = '';
  Timer? _debounce;

  static const double _tileSize = 256.0;

  @override
  void initState() {
    super.initState();
    final locSvc = KaraLocationService.instance;
    final isDefaultRamsar = (widget.initialLat - 36.9022).abs() < 0.001 &&
        (widget.initialLng - 50.6584).abs() < 0.001;
    if (isDefaultRamsar && locSvc.hasLocation) {
      _lat = locSvc.lastLat!;
      _lng = locSvc.lastLng!;
      _gpsLat = locSvc.lastLat;
      _gpsLng = locSvc.lastLng;
      _zoom = 15;
      if (locSvc.lastProvince.isNotEmpty) _detectedProvince = locSvc.lastProvince;
      if (locSvc.lastCity.isNotEmpty) _detectedCity = locSvc.lastCity;
      _detectedNeighborhood = locSvc.lastNeighborhood;
      _scheduleReverseGeocode(immediate: true);
    } else {
      _lat = widget.initialLat.clamp(-80.0, 80.0);
      _lng = widget.initialLng.clamp(-180.0, 180.0);
      _zoom = widget.initialZoom.clamp(5, 18);
      final nearest = resolveNearestIranCity(_lat, _lng);
      _detectedProvince = nearest.province;
      _detectedCity = nearest.city;
      if (locSvc.hasLocation) {
        _gpsLat = locSvc.lastLat;
        _gpsLng = locSvc.lastLng;
      }
      _scheduleReverseGeocode(immediate: true);
      if (isDefaultRamsar) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _goToMyLocation(silent: true));
      }
    }
  }

  @override
  void didUpdateWidget(covariant IranOsmMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final movedByParent = (widget.initialLat - oldWidget.initialLat).abs() > 0.002 ||
        (widget.initialLng - oldWidget.initialLng).abs() > 0.002;
    final differsFromCurrent = (widget.initialLat - _lat).abs() > 0.002 ||
        (widget.initialLng - _lng).abs() > 0.002;
    if (movedByParent && differsFromCurrent) {
      final nearest = resolveNearestIranCity(widget.initialLat, widget.initialLng);
      setState(() {
        _lat = widget.initialLat.clamp(-80.0, 80.0);
        _lng = widget.initialLng.clamp(-180.0, 180.0);
        _detectedProvince = nearest.province;
        _detectedCity = nearest.city;
      });
      _scheduleReverseGeocode(immediate: true);
    }
  }

  Future<void> _goToMyLocation({bool silent = false}) async {
    if (_locating || !mounted) return;
    setState(() => _locating = true);
    final res = await KaraLocationService.instance.ensurePermissionAndFetch(
      promptIfNeeded: true,
      forceRefresh: !silent,
    );
    if (!mounted) return;
    setState(() => _locating = false);

    if (res.isOk) {
      setState(() {
        _gpsLat = res.lat;
        _gpsLng = res.lng;
        _lat = res.lat!;
        _lng = res.lng!;
        _zoom = 15;
        if (res.province.isNotEmpty) _detectedProvince = res.province;
        if (res.city.isNotEmpty) _detectedCity = res.city;
        if (res.neighborhood.isNotEmpty) _detectedNeighborhood = res.neighborhood;
      });
      widget.onLocationChanged(IranPickedLocation(
        lat: _lat,
        lng: _lng,
        province: _detectedProvince,
        city: _detectedCity,
        neighborhood: _detectedNeighborhood,
      ));
      _scheduleReverseGeocode(immediate: true);
      if (!silent) {
        _showLocNotice(
          title: 'موقعیت دقیق شما پیدا شد',
          body: _detectedCity.isNotEmpty
              ? 'نقشه روی $_detectedCity${_detectedNeighborhood.isNotEmpty ? ' · $_detectedNeighborhood' : ''} تنظیم شد.'
              : 'پین نقشه روی موقعیت فعلی شما قرار گرفت.',
          isError: false,
        );
      }
      return;
    }

    if (!silent && res.message != null) {
      final isInsecureWeb = kIsWeb &&
          Uri.base.scheme != 'https' &&
          Uri.base.host != 'localhost' &&
          Uri.base.host != '127.0.0.1';
      final canOpenSettings = !kIsWeb &&
          (res.status == KaraLocationStatus.serviceDisabled ||
              res.status == KaraLocationStatus.deniedForever);
      _showLocNotice(
        title: isInsecureWeb
            ? 'محدودیت مرورگر در حالت HTTP'
            : (res.status == KaraLocationStatus.serviceDisabled
                ? 'مکان‌یاب گوشی خاموش است'
                : 'نیاز به اجازه دسترسی مکان'),
        body: isInsecureWeb
            ? 'مرورگرها فقط روی HTTPS پنجره اجازه GPS را باز می‌کنند. در نسخه اپلیکیشن موبایل (APK) درخواست مجوز گوشی خودکار نمایش داده می‌شود.'
            : res.message!,
        isError: true,
        actionLabel: canOpenSettings ? 'تنظیمات' : null,
        onAction: canOpenSettings
            ? () {
                if (res.status == KaraLocationStatus.serviceDisabled) {
                  KaraLocationService.instance.openLocationSettings();
                } else {
                  KaraLocationService.instance.openAppSettings();
                }
              }
            : null,
      );
    }
  }

  void _showLocNotice({
    required String title,
    required String body,
    required bool isError,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!mounted) return;
    HapticFeedback.lightImpact();
    final accent = isError ? const Color(0xFFEF4444) : const Color(0xFF10B981);
    final gradA = isError ? const Color(0xFF1E1B2E) : const Color(0xFF064E3B);
    final gradB = isError ? const Color(0xFF3B1D2E) : const Color(0xFF065F46);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        duration: const Duration(milliseconds: 4200),
        content: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [gradA, gradB], begin: Alignment.topRight, end: Alignment.bottomLeft),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.2),
            boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.32), blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isError ? Icons.location_off_rounded : Icons.my_location_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ).animate().scale(begin: const Offset(0.85, 0.85), end: const Offset(1.05, 1.05), duration: 400.ms, curve: Curves.easeOutBack),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.8, fontWeight: FontWeight.w900, color: Colors.white)),
                    const SizedBox(height: 2),
                    Text(body, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.8, height: 1.5, color: Colors.white.withValues(alpha: 0.86))),
                  ],
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    onAction();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                    ),
                    child: Text(actionLabel, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ],
            ],
          ),
        ).animate().fadeIn(duration: 220.ms).slideY(begin: 0.24, end: 0, curve: Curves.easeOutBack),
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  double _lonToWorldX(double lon, int z) => ((lon + 180.0) / 360.0) * math.pow(2, z) * _tileSize;
  double _latToWorldY(double lat, int z) {
    final rad = lat * math.pi / 180.0;
    final n = math.log(math.tan(rad) + 1.0 / math.cos(rad));
    return (1.0 - n / math.pi) / 2.0 * math.pow(2, z) * _tileSize;
  }

  double _worldXToLon(double x, int z) => (x / (math.pow(2, z) * _tileSize)) * 360.0 - 180.0;
  double _worldYToLat(double y, int z) {
    final n = math.pi - 2.0 * math.pi * y / (math.pow(2, z) * _tileSize);
    return (180.0 / math.pi) * math.atan(0.5 * (math.exp(n) - math.exp(-n)));
  }

  void _panBy(Offset delta) {
    final cx = _lonToWorldX(_lng, _zoom) - delta.dx;
    final cy = _latToWorldY(_lat, _zoom) - delta.dy;
    setState(() {
      _lng = _worldXToLon(cx, _zoom).clamp(-180.0, 180.0);
      _lat = _worldYToLat(cy, _zoom).clamp(-80.0, 80.0);
    });
  }

  void _setZoom(int next) {
    final clamped = next.clamp(5, 18);
    if (clamped == _zoom) return;
    setState(() => _zoom = clamped);
  }

  void _scheduleReverseGeocode({bool immediate = false}) {
    _debounce?.cancel();
    // Immediately update with accurate offline nearest-city match so the badge never shows a stale city
    final nearest = resolveNearestIranCity(_lat, _lng);
    if (mounted) {
      setState(() {
        _detectedProvince = nearest.province;
        _detectedCity = nearest.city;
      });
    }
    if (immediate) {
      _reverseGeocode();
    } else {
      _debounce = Timer(const Duration(milliseconds: 420), _reverseGeocode);
    }
  }

  Future<void> _reverseGeocode() async {
    if (!mounted) return;
    setState(() => _geocoding = true);
    final reqLat = _lat;
    final reqLng = _lng;
    String foundProv = '';
    String foundCity = '';
    String foundNb = '';

    // 1. Primary: Nominatim OpenStreetMap (Persian)
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?lat=${reqLat.toStringAsFixed(6)}&lon=${reqLng.toStringAsFixed(6)}&format=json&accept-language=fa&zoom=14',
      );
      final res = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final addr = (data['address'] is Map) ? Map<String, dynamic>.from(data['address'] as Map) : <String, dynamic>{};
        final rawProv = '${addr['state'] ?? addr['province'] ?? addr['region'] ?? ''}';
        final rawCity = '${addr['city'] ?? addr['town'] ?? addr['county'] ?? addr['village'] ?? addr['municipality'] ?? ''}';
        final rawNb = '${addr['suburb'] ?? addr['neighbourhood'] ?? addr['quarter'] ?? addr['district'] ?? ''}';
        final p = normalizeIranProvince(rawProv);
        final c = normalizeIranCity(rawCity, p);
        if (p.isNotEmpty) foundProv = p;
        if (c.isNotEmpty) foundCity = c;
        foundNb = rawNb.trim();
      }
    } catch (_) {}

    // 2. Fallback: BigDataCloud CORS-friendly reverse geocode (works seamlessly in browsers)
    if (foundProv.isEmpty || foundCity.isEmpty) {
      try {
        final bdcUri = Uri.parse(
          'https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=${reqLat.toStringAsFixed(6)}&longitude=${reqLng.toStringAsFixed(6)}&localityLanguage=fa',
        );
        final res = await http.get(bdcUri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) {
          final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
          final rawProv = '${data['principalSubdivision'] ?? ''}';
          final rawCity = '${data['city'] ?? data['locality'] ?? ''}';
          final p = normalizeIranProvince(rawProv);
          final c = normalizeIranCity(rawCity, p);
          if (foundProv.isEmpty && p.isNotEmpty) foundProv = p;
          if (foundCity.isEmpty && c.isNotEmpty) foundCity = c;
        }
      } catch (_) {}
    }

    // 3. Guaranteed accurate offline fallback so badge NEVER stays stuck on Tehran/Ramsar
    final nearest = resolveNearestIranCity(reqLat, reqLng);
    if (foundProv.isEmpty) foundProv = nearest.province;
    if (foundCity.isEmpty) foundCity = nearest.city;

    if (!mounted) return;
    // Ignore stale responses if the user already moved the pin further
    if ((reqLat - _lat).abs() > 0.0005 || (reqLng - _lng).abs() > 0.0005) return;

    setState(() {
      _detectedProvince = foundProv;
      _detectedCity = foundCity;
      _detectedNeighborhood = foundNb;
      _geocoding = false;
    });
    widget.onLocationChanged(IranPickedLocation(
      lat: _lat,
      lng: _lng,
      province: _detectedProvince,
      city: _detectedCity,
      neighborhood: _detectedNeighborhood,
    ));
  }

  String _tileUrl(int z, int x, int y) {
    if (_satellite) {
      return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/$z/$y/$x';
    }
    return 'https://tile.openstreetmap.org/$z/$x/$y.png';
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Theme-adaptive sleek status header bar (White in Light Mode, Matte Black in Dark Mode)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.25)),
                ),
                child: const Icon(Icons.location_on_rounded, color: Color(0xFFEF4444), size: 22)
                    .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                    .moveY(begin: -1.8, end: 1.5, duration: 1200.ms, curve: Curves.easeInOut),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'نقشه تعاملی ایران',
                      style: TextStyle(
                        fontFamily: 'Shabnam',
                        fontSize: 13.2,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'جابه‌جایی، زوم با دو انگشت یا دکمه‌های + و −',
                      style: TextStyle(
                        fontFamily: 'Shabnam',
                        fontSize: 10.2,
                        color: isDark ? Colors.white70 : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFC7D2FE)),
                ),
                child: Text(
                  'Z$_zoom',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.6,
                    fontWeight: FontWeight.w900,
                    color: isDark ? const Color(0xFFFACC15) : const Color(0xFF4F46E5),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Real interactive slippy map with smooth pan, pinch-zoom & mouse-wheel zoom
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            height: 310,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE8ECEF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? Colors.white.withValues(alpha: 0.14) : const Color(0xFFCBD5E1),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                final h = box.maxHeight;
                final centerWorldX = _lonToWorldX(_lng, _zoom);
                final centerWorldY = _latToWorldY(_lat, _zoom);
                final topLeftX = centerWorldX - w / 2;
                final topLeftY = centerWorldY - h / 2;
                final minTx = (topLeftX / _tileSize).floor();
                final maxTx = ((topLeftX + w) / _tileSize).floor();
                final minTy = (topLeftY / _tileSize).floor();
                final maxTy = ((topLeftY + h) / _tileSize).floor();
                final maxIndex = (1 << _zoom);

                final tiles = <Widget>[];
                for (var ty = minTy; ty <= maxTy; ty++) {
                  if (ty < 0 || ty >= maxIndex) continue;
                  for (var tx = minTx; tx <= maxTx; tx++) {
                    final wrappedX = ((tx % maxIndex) + maxIndex) % maxIndex;
                    tiles.add(
                      Positioned(
                        left: tx * _tileSize - topLeftX,
                        top: ty * _tileSize - topLeftY,
                        width: _tileSize,
                        height: _tileSize,
                        child: Image.network(
                          _tileUrl(_zoom, wrappedX, ty),
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.low,
                          errorBuilder: (_, __, ___) => Container(color: const Color(0xFFE2E8F0)),
                        ),
                      ),
                    );
                  }
                }

                return Listener(
                  onPointerSignal: (event) {
                    if (event is PointerScrollEvent) {
                      if (event.scrollDelta.dy < 0) {
                        _setZoom(_zoom + 1);
                      } else if (event.scrollDelta.dy > 0) {
                        _setZoom(_zoom - 1);
                      }
                    }
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onDoubleTap: () => _setZoom(_zoom + 1),
                    onScaleStart: (d) {
                      _lastScale = 1.0;
                      _lastFocal = d.localFocalPoint;
                      setState(() => _dragging = true);
                    },
                    onScaleUpdate: (d) {
                      final delta = d.localFocalPoint - _lastFocal;
                      _lastFocal = d.localFocalPoint;
                      if ((d.scale - 1.0).abs() > 0.04) {
                        setState(() {
                          _pinchScale = d.scale.clamp(0.55, 2.2);
                        });
                      } else if (delta.distance > 0) {
                        _panBy(delta);
                      }
                      _lastScale = d.scale;
                    },
                    onScaleEnd: (_) {
                      if (_lastScale > 1.25) {
                        _setZoom(_zoom + 1);
                      } else if (_lastScale < 0.78) {
                        _setZoom(_zoom - 1);
                      }
                      setState(() {
                        _dragging = false;
                        _pinchScale = 1.0;
                      });
                      _scheduleReverseGeocode();
                    },
                    child: Stack(
                    children: [
                      Transform.scale(
                        scale: _pinchScale,
                        child: Stack(
                          children: [
                            ...tiles,
                            if (_gpsLat != null && _gpsLng != null)
                              Positioned(
                                left: _lonToWorldX(_gpsLng!, _zoom) - topLeftX - 16,
                                top: _latToWorldY(_gpsLat!, _zoom) - topLeftY - 16,
                                width: 32,
                                height: 32,
                                child: IgnorePointer(
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Container(
                                        width: 30,
                                        height: 30,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: const Color(0xFF2563EB).withValues(alpha: 0.22),
                                        ),
                                      )
                                          .animate(onPlay: (c) => c.repeat())
                                          .scale(begin: const Offset(0.7, 0.7), end: const Offset(1.35, 1.35), duration: 1400.ms)
                                          .fadeOut(duration: 1400.ms),
                                      Container(
                                        width: 14,
                                        height: 14,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: const Color(0xFF2563EB),
                                          border: Border.all(color: Colors.white, width: 2.5),
                                          boxShadow: [BoxShadow(color: const Color(0xFF2563EB).withValues(alpha: 0.55), blurRadius: 8)],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      // Animated center red pin (lifts when dragging, bounces on drop)
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutBack,
                              transform: Matrix4.translationValues(0, _dragging ? -34 : -22, 0),
                              child: Icon(
                                Icons.location_on_rounded,
                                color: const Color(0xFFDC2626),
                                size: _dragging ? 50 : 46,
                                shadows: [
                                  Shadow(color: Colors.black.withValues(alpha: _dragging ? 0.35 : 0.25), blurRadius: _dragging ? 12 : 6, offset: const Offset(0, 4)),
                                ],
                              ),
                            ),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: _dragging ? 14 : 9,
                              height: _dragging ? 5 : 4,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: _dragging ? 0.2 : 0.35),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Attribution badge
                      Positioned(
                        bottom: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.88), borderRadius: BorderRadius.circular(7)),
                          child: const Text('© OpenStreetMap', style: TextStyle(fontSize: 9, color: Colors.black87, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      // Right-side floating controls (+, -, layer, Tehran reset)
                      Positioned(
                        right: 10,
                        bottom: 12,
                        child: Column(
                          children: [
                            _mapBtn(Icons.add_rounded, () => _setZoom(_zoom + 1)),
                            const SizedBox(height: 6),
                            _mapBtn(Icons.remove_rounded, () => _setZoom(_zoom - 1)),
                            const SizedBox(height: 6),
                            _mapBtn(
                              _satellite ? Icons.map_rounded : Icons.satellite_alt_rounded,
                              () => setState(() => _satellite = !_satellite),
                              active: _satellite,
                            ),
                            const SizedBox(height: 6),
                            _mapBtn(
                              _locating ? Icons.hourglass_top_rounded : Icons.my_location_rounded,
                              () => _goToMyLocation(silent: false),
                              active: _gpsLat != null,
                            ),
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
        ),
        const SizedBox(height: 10),
        // Auto-detected location card (theme-adaptive Light/Dark)
        AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF064E3B).withValues(alpha: 0.35) : const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF10B981).withValues(alpha: 0.5) : const Color(0xFF34D399),
              width: 1.3,
            ),
            boxShadow: [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.10), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                child: Center(
                  child: _geocoding
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)))
                      : const Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 21),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _geocoding ? 'در حال تشخیص خودکار موقعیت...' : 'استان: $_detectedProvince  ·  شهر: $_detectedCity',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w900, color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46)),
                    ),
                    Text(
                      _detectedNeighborhood.isNotEmpty ? 'محله: $_detectedNeighborhood (تشخیص خودکار از روی نقشه)' : 'تشخیص خودکار و دقیق از روی نقشه ایران',
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: isDark ? const Color(0xFFA7F3D0) : const Color(0xFF047857)),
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

  Widget _mapBtn(IconData icon, VoidCallback onTap, {bool active = false}) => Material(
        color: active ? const Color(0xFF0F172A) : Colors.white,
        elevation: 4,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 19, color: active ? Colors.white : const Color(0xFF1E293B)),
          ),
        ),
      );
}
