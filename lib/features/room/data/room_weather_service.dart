import '../../../core/network/member_api.dart';
import '../../auth/data/guest_session.dart';
import '../domain/room_weather.dart';
import 'weather_region_store.dart';

final roomWeatherService = RoomWeatherService();

class RoomWeatherService {
  RoomWeatherService({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const _minimumInterval = Duration(minutes: 30);

  final DateTime Function() _now;
  _AccountWeather? _account;

  Future<RoomWeather?> read({
    required MemberApi api,
    required int memberId,
    required WeatherRegion? region,
    required bool Function() isActive,
  }) => _read(
    owner: (api, memberId),
    region: region,
    isActive: isActive,
    request: (path, active) async {
      final session = await api.captureSession(isActive: active);
      return session.request('GET', path);
    },
  );

  Future<RoomWeather?> readGuest({
    required GuestSession session,
    required WeatherRegion? region,
    required bool Function() isActive,
  }) => _read(
    owner: session,
    region: region,
    isActive: isActive,
    request: (path, active) => session.request(path, isActive: active),
    cacheFailure: false,
  );

  Future<RoomWeather?> _read({
    required Object owner,
    required WeatherRegion? region,
    required bool Function() isActive,
    required Future<Object?> Function(String, bool Function()) request,
    bool cacheFailure = true,
  }) async {
    if (!isActive()) return null;
    if (region == null || !isValidWeatherRegion(region)) {
      _account = null;
      return null;
    }
    final key = (owner, region);
    final current = _account;
    final account = current != null && current.owner == key
        ? current
        : _account = _AccountWeather(key);
    final pending = account.pending;
    if (pending != null) return pending;
    final lastRequest = account.requestedAt;
    if (lastRequest != null &&
        _now().difference(lastRequest) < _minimumInterval) {
      return account.weather;
    }

    final fetch = _fetch(
      account,
      region,
      () => identical(_account, account) && isActive(),
      request,
      cacheFailure: cacheFailure,
    );
    account.pending = fetch;
    try {
      return account.weather = await fetch;
    } finally {
      account.pending = null;
    }
  }

  Future<RoomWeather?> _fetch(
    _AccountWeather account,
    WeatherRegion region,
    bool Function() isActive,
    Future<Object?> Function(String, bool Function()) request, {
    required bool cacheFailure,
  }) async {
    try {
      final path = Uri(
        path: '/api/v1/weather',
        queryParameters: {
          'lat': region.lat.toString(),
          'lon': region.lon.toString(),
        },
      );
      final response = await request(path.toString(), isActive);
      if (isActive()) account.requestedAt = _now();
      return RoomWeather.fromResponse(response);
    } catch (_) {
      if (cacheFailure && isActive()) account.requestedAt = _now();
      // Weather lookup failures never block entry to the room.
      return null;
    }
  }
}

class _AccountWeather {
  _AccountWeather(this.owner);

  final (Object, WeatherRegion) owner;
  DateTime? requestedAt;
  Future<RoomWeather?>? pending;
  RoomWeather? weather;
}
