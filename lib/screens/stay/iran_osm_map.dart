import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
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

/// Real interactive OpenStreetMap slippy tile map of Iran with pan, zoom,
/// satellite toggle, fixed center red pin, and automatic Nominatim reverse-geocoding
/// that detects province & city automatically with NO city list below the map.
class IranOsmMapWidget extends StatefulWidget {
  final double initialLat;
  final double initialLng;
  final int initialZoom;
  final ValueChanged<IranPickedLocation> onLocationChanged;

  const IranOsmMapWidget({
    super.key,
    this.initialLat = 36.9022, // Ramsar, Mazandaran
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
  bool _geocoding = false;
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
    _zoom = widget.initialZoom.clamp(5, 17);
    _scheduleReverseGeocode(immediate: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  // Web Mercator conversions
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
    setState(() => _zoom = next.clamp(5, 17));
  }

  void _scheduleReverseGeocode({bool immediate = false}) {
    _debounce?.cancel();
    if (immediate) {
      _reverseGeocode();
    } else {
      _debounce = Timer(const Duration(milliseconds: 650), _reverseGeocode);
    }
  }

  Future<void> _reverseGeocode() async {
    if (!mounted) return;
    setState(() => _geocoding = true);
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?lat=${_lat.toStringAsFixed(6)}&lon=${_lng.toStringAsFixed(6)}&format=json&accept-language=fa&zoom=14',
      );
      final res = await http.get(uri, headers: {
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 7));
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
    } catch (_) {
      // Fallback gracefully without throwing
    }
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
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            height: 310,
            decoration: BoxDecoration(
              color: const Color(0xFFE8ECEF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFCBD5E1)),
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
                          errorBuilder: (_, __, ___) => Container(color: const Color(0xFFE2E8F0)),
                        ),
                      ),
                    );
                  }
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => _panBy(d.delta),
                  onPanEnd: (_) => _scheduleReverseGeocode(),
                  child: Stack(
                    children: [
                      ...tiles,
                      // Fixed center red pin
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 4)),
                                  ],
                                ),
                                child: const Icon(Icons.location_on_rounded, color: Color(0xFFDC2626), size: 46),
                              ),
                              Container(
                                width: 8,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.black26,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Map attribution badge
                      Positioned(
                        bottom: 6,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(6)),
                          child: const Text('© OpenStreetMap', style: TextStyle(fontSize: 9, color: Colors.black87, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      // Right-side floating controls (+, -, satellite, reset)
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
        // Auto-detected location pill card (NO city list under map!)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF10B981).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              _geocoding
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)))
                  : const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _geocoding
                          ? 'در حال تشخیص خودکار موقعیت...'
                          : 'استان: $_detectedProvince  ·  شهر: $_detectedCity',
                      style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF065F46)),
                    ),
                    Text(
                      _detectedNeighborhood.isNotEmpty
                          ? 'محله: $_detectedNeighborhood (تشخیص خودکار از روی نقشه)'
                          : 'تشخیص خودکار از روی نقشه ایران',
                      style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11, color: Color(0xFF047857)),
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
        elevation: 3,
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
