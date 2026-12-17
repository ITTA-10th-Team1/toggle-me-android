import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A manually selected district and its representative coordinates.
typedef WeatherRegion = ({
  String province,
  String district,
  double lat,
  double lon,
});

bool isValidWeatherRegion(WeatherRegion region) =>
    region.province.trim().isNotEmpty &&
    region.district.trim().isNotEmpty &&
    region.lat.isFinite &&
    region.lon.isFinite &&
    region.lat >= 33 &&
    region.lat <= 39 &&
    region.lon >= 124 &&
    region.lon <= 132;

class WeatherRegionStore {
  const WeatherRegionStore();

  // Guest selection has its own slot so accounts do not inherit it implicitly.
  String _key(int? memberId) => 'weather.region.v1.${memberId ?? 'guest'}';

  Future<WeatherRegion?> read({required int? memberId}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(memberId));
      if (raw == null) return null;
      if (jsonDecode(raw) case {
        'province': final String province,
        'district': final String district,
        'lat': final num lat,
        'lon': final num lon,
      }) {
        final region = (
          province: province,
          district: district,
          lat: lat.toDouble(),
          lon: lon.toDouble(),
        );
        if (isValidWeatherRegion(region)) return region;
      }
    } catch (_) {
      // Unreadable preferences leave the room without a weather effect.
    }
    return null;
  }

  Future<void> save(WeatherRegion? region, {required int? memberId}) async {
    if (region != null && !isValidWeatherRegion(region)) {
      throw ArgumentError('Invalid weather region');
    }
    final prefs = await SharedPreferences.getInstance();
    final key = _key(memberId);
    final saved = region == null
        ? await prefs.remove(key)
        : await prefs.setString(
            key,
            jsonEncode({
              'province': region.province,
              'district': region.district,
              'lat': region.lat,
              'lon': region.lon,
            }),
          );
    if (!saved) throw StateError('Could not save the weather region');
  }
}
