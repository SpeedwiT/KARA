import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../screens/stay/iran_locations.dart';

enum KaraLocationStatus {
  success,
  serviceDisabled,
  denied,
  deniedForever,
  error,
}

class KaraGeoResult {
  final KaraLocationStatus status;
  final double? lat;
  final double? lng;
  final double? accuracyMeters;
  final String province;
  final String city;
  final String neighborhood;
  final String? message;

  const KaraGeoResult({
    required this.status,
    this.lat,
    this.lng,
    this.accuracyMeters,
    this.province = '',
    this.city = '',
    this.neighborhood = '',
    this.message,
  });

  bool get isOk => status == KaraLocationStatus.success && lat != null && lng != null;
}

/// Centralized GPS + Reverse-Geocoding service for KARA (Android, iOS, and Web).
/// - Requests phone/browser location permission cleanly on first entry
/// - Caches the last exact coordinates in memory + SharedPreferences
/// - Resolves coordinates to canonical Iranian province & city via Nominatim
class KaraLocationService {
  KaraLocationService._();
  static final KaraLocationService instance = KaraLocationService._();

  static const _kLatKey = 'kara_last_lat';
  static const _kLngKey = 'kara_last_lng';
  static const _kProvKey = 'kara_last_province';
  static const _kCityKey = 'kara_last_city';
  static const _kNbKey = 'kara_last_neighborhood';

  double? lastLat;
  double? lastLng;
  double? lastAccuracy;
  String lastProvince = '';
  String lastCity = '';
  String lastNeighborhood = '';

  bool _loadedPrefs = false;
  bool _startupPrompted = false;
  Future<KaraGeoResult>? _inFlight;

  bool get hasLocation => lastLat != null && lastLng != null;

  Future<void> _ensurePrefsLoaded() async {
    if (_loadedPrefs) return;
    _loadedPrefs = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      lastLat ??= prefs.getDouble(_kLatKey);
      lastLng ??= prefs.getDouble(_kLngKey);
      if (lastProvince.isEmpty) lastProvince = prefs.getString(_kProvKey) ?? '';
      if (lastCity.isEmpty) lastCity = prefs.getString(_kCityKey) ?? '';
      if (lastNeighborhood.isEmpty) lastNeighborhood = prefs.getString(_kNbKey) ?? '';
    } catch (_) {}
  }

  Future<void> _saveCache() async {
    if (lastLat == null || lastLng == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_kLatKey, lastLat!);
      await prefs.setDouble(_kLngKey, lastLng!);
      if (lastProvince.isNotEmpty) await prefs.setString(_kProvKey, lastProvince);
      if (lastCity.isNotEmpty) await prefs.setString(_kCityKey, lastCity);
      await prefs.setString(_kNbKey, lastNeighborhood);
    } catch (_) {}
  }

  /// Called once automatically right after entering the main app shell.
  Future<KaraGeoResult> requestOnStartup() async {
    await _ensurePrefsLoaded();
    if (_startupPrompted) {
      if (hasLocation) {
        return KaraGeoResult(
          status: KaraLocationStatus.success,
          lat: lastLat,
          lng: lastLng,
          accuracyMeters: lastAccuracy,
          province: lastProvince,
          city: lastCity,
          neighborhood: lastNeighborhood,
        );
      }
      return const KaraGeoResult(status: KaraLocationStatus.denied);
    }
    _startupPrompted = true;
    return ensurePermissionAndFetch(promptIfNeeded: true, forceRefresh: false);
  }

  /// Checks location services & permission, optionally prompts the user,
  /// fetches high-accuracy GPS coordinates, and caches them.
  Future<KaraGeoResult> ensurePermissionAndFetch({
    bool promptIfNeeded = true,
    bool forceRefresh = false,
  }) async {
    await _ensurePrefsLoaded();

    if (!forceRefresh && hasLocation && !promptIfNeeded) {
      return KaraGeoResult(
        status: KaraLocationStatus.success,
        lat: lastLat,
        lng: lastLng,
        accuracyMeters: lastAccuracy,
        province: lastProvince,
        city: lastCity,
        neighborhood: lastNeighborhood,
      );
    }

    if (_inFlight != null) return _inFlight!;
    final future = _fetchInternal(promptIfNeeded: promptIfNeeded);
    _inFlight = future;
    try {
      return await future;
    } finally {
      _inFlight = null;
    }
  }

  Future<KaraGeoResult> _fetchInternal({required bool promptIfNeeded}) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const KaraGeoResult(
          status: KaraLocationStatus.serviceDisabled,
          message: 'مکان‌یاب (GPS) گوشی خاموش است. لطفاً آن را روشن کنید.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        if (!promptIfNeeded) {
          return const KaraGeoResult(
            status: KaraLocationStatus.denied,
            message: 'برای نمایش موقعیت دقیق، دسترسی به مکان را فعال کنید.',
          );
        }
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const KaraGeoResult(
          status: KaraLocationStatus.denied,
          message: 'دسترسی به موقعیت مکانی رد شد.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        return const KaraGeoResult(
          status: KaraLocationStatus.deniedForever,
          message: 'دسترسی مکان مسدود است. از تنظیمات گوشی اجازه دهید.',
        );
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 12),
          ),
        );
      } catch (_) {
        if (!kIsWeb) {
          try {
            pos = await Geolocator.getLastKnownPosition();
          } catch (_) {}
        }
      }

      if (pos == null) {
        return const KaraGeoResult(
          status: KaraLocationStatus.error,
          message: 'دریافت موقعیت دقیق زمان‌بر شد. دوباره تلاش کنید.',
        );
      }

      lastLat = pos.latitude;
      lastLng = pos.longitude;
      lastAccuracy = pos.accuracy;

      // Reverse geocode in background (best effort, never blocks coordinates)
      final geo = await reverseGeocode(pos.latitude, pos.longitude);
      if (geo.province.isNotEmpty) lastProvince = geo.province;
      if (geo.city.isNotEmpty) lastCity = geo.city;
      lastNeighborhood = geo.neighborhood;

      await _saveCache();

      return KaraGeoResult(
        status: KaraLocationStatus.success,
        lat: lastLat,
        lng: lastLng,
        accuracyMeters: lastAccuracy,
        province: lastProvince,
        city: lastCity,
        neighborhood: lastNeighborhood,
      );
    } catch (_) {
      return const KaraGeoResult(
        status: KaraLocationStatus.error,
        message: 'خطا در دریافت موقعیت مکانی. لطفاً مجدداً تلاش کنید.',
      );
    }
  }

  Future<({String province, String city, String neighborhood})> reverseGeocode(double lat, double lng) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?lat=${lat.toStringAsFixed(6)}&lon=${lng.toStringAsFixed(6)}&format=json&accept-language=fa&zoom=14',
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
        return (province: prov, city: city, neighborhood: rawNb.trim());
      }
    } catch (_) {}
    return (province: '', city: '', neighborhood: '');
  }

  Future<void> openLocationSettings() async {
    if (kIsWeb) return;
    try {
      await Geolocator.openLocationSettings();
    } catch (_) {}
  }

  Future<void> openAppSettings() async {
    if (kIsWeb) return;
    try {
      await Geolocator.openAppSettings();
    } catch (_) {}
  }
}
