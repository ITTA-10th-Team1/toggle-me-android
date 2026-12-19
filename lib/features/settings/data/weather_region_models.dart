import '../../room/data/weather_region_store.dart';

/// 시·도 하나와 그 안의 시·군·구 목록
class WeatherProvince {
  const WeatherProvince(this.name, this.districts);

  final String name;
  final List<WeatherDistrict> districts;
}

/// 시·군·구 하나와 날씨를 물어볼 대표 위치(위도·경도)
class WeatherDistrict {
  const WeatherDistrict(this.name, this.lat, this.lon);

  final String name;
  final double lat;
  final double lon;

  /// 방 화면이 쓰는 저장 형태로 바꿔요. (WeatherRegionStore가 기기에 저장)
  WeatherRegion toRegion(WeatherProvince province) =>
      (province: province.name, district: name, lat: lat, lon: lon);
}

/// 화면에 보여줄 지역 이름 (예: 서울특별시 강남구)
/// 세종처럼 시·도와 시·군·구 이름이 같으면 한 번만 써요.
String weatherRegionLabel(WeatherRegion region) =>
    region.province == region.district
    ? region.province
    : '${region.province} ${region.district}';
