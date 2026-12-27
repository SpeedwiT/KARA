import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;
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
    _lat = widget.initialLat.clamp(24.5, 40.0);
    _lng = widget.initialLng.clamp(43.5, 63.5);
    _zoom = widget.initialZoom.clamp(5, 18);
    _scheduleReverseGeocode(immediate: true);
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
      _lng = _worldXToLon(cx, _zoom).clamp(43.5, 63.5);
      _lat = _worldYToLat(cy, _zoom).clamp(24.5, 40.0);
    });
  }

  void _setZoom(int next) {
    final clamped = next.clamp(5, 18);
    if (clamped == _zoom) return;
    setState(() => _zoom = clamped);
  }

  void _scheduleReverseGeocode({bool immediate = false}) {
    _debounce?.cancel();
    if (immediate) {
      _reverseGeocode();
    } else {
      _debounce = Timer(const Duration(milliseconds: 520), _reverseGeocode);
    }
  }

  Future<void> _reverseGeocode() async {
    if (!mounted) return;
    setState(() => _geocoding = true);
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?lat=${_lat.toStringAsFixed(6)}&lon=${_lng.toStringAsFixed(6)}&format=json&accept-language=fa&zoom=14',
      );
      final res = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 7));
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final addr = (data['address'] is Map) ? Map<String, dynamic>.from(data['address'] as Map) : <String, dynamic>{};
        final rawProv = '${addr['state'] ?? addr['province'] ?? addr['region'] ?? ''}';
        final rawCity = '${addr['city'] ?? addr['town'] ?? addr['county'] ?? addr['village'] ?? addr['municipality'] ?? ''}';
        final rawNb = '${addr['suburb'] ?? addr['neighbourhood'] ?? addr['quarter'] ?? addr['district'] ?? ''}';
        final prov = normalizeIranProvince(rawProv);
        final city = normalizeIranCity(rawCity, prov);
        if (mounted) {
          setState(() {
            if (prov.isNotEmpty) _detectedProvince = prov;
            if (city.isNotEmpty) _detectedCity = city;
            _detectedNeighborhood = rawNb.trim();
            _geocoding = false;
          });
          widget.onLocationChanged(IranPickedLocation(
            lat: _lat,
            lng: _lng,
            province: _detectedProvince,
            city: _detectedCity,
            neighborhood: _detectedNeighborhood,
          ));
          return;
        }
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _geocoding = false);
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
    return Column(
      children: [
        // Dark sleek status header bar
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.location_on_rounded, color: Color(0xFFF87171), size: 21)
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .moveY(begin: -1.8, end: 1.5, duration: 1200.ms, curve: Curves.easeInOut),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('نقشه تعاملی ایران', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                    Text('با دو انگشت زوم کنید و پین را روی موقعیت دقیق بگذارید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: Colors.white.withValues(alpha: 0.72))),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text('Z$_zoom', style: const TextStyle(fontFamily: 'monospace', fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFFFACC15))),
              ),
            ],
          ),
        ),
        // Real interactive slippy map with smooth pinch-zoom & pan
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Container(
            height: 340,
            decoration: BoxDecoration(
              color: const Color(0xFFE8ECEF),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 16, offset: const Offset(0, 6))],
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                final h = box.maxHeight;
                final centerWorldX = _lonToWorldX(_lng, _zoom);
                final centerWorldY = _latToWorldY(_lat, _zoom);
                final topLeftX = centerWorldX - w / 2;
                final topLeftY = centerWorldY - h / 2;
                final minTx = (topLeftX / _tileSize).floor() - 1;
                final maxTx = ((topLeftX + w) / _tileSize).floor() + 1;
                final minTy = (topLeftY / _tileSize).floor() - 1;
                final maxTy = ((topLeftY + h) / _tileSize).floor() + 1;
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

                return GestureDetector(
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
                        child: Stack(children: tiles),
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
                            _mapBtn(Icons.my_location_rounded, () {
                              setState(() {
                                _lat = 35.6892;
                                _lng = 51.3890;
                                _zoom = 11;
                              });
                              _scheduleReverseGeocode(immediate: true);
                            }),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Auto-detected location card (NO city list below map!)
        AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFECFDF5), Colors.white], begin: Alignment.topRight, end: Alignment.bottomLeft),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF34D399), width: 1.4),
            boxShadow: [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.12), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                child: Center(
                  child: _geocoding
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)))
                      : const Icon(Icons.verified_rounded, color: Color(0xFF059669), size: 21),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _geocoding ? 'در حال تشخیص خودکار موقعیت...' : 'استان: $_detectedProvince  ·  شهر: $_detectedCity',
                      style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF065F46)),
                    ),
                    Text(
                      _detectedNeighborhood.isNotEmpty ? 'محله: $_detectedNeighborhood (تشخیص خودکار از روی نقشه)' : 'تشخیص خودکار و دقیق از روی نقشه ایران',
                      style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10.5, color: Color(0xFF047857)),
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
