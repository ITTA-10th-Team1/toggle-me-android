import '../../../core/network/api_client.dart';
import '../../room/domain/room_furniture_catalog.dart';
import 'calendar_models.dart';

/// 무드캘린더 조회. furnitureTypeId와 floorNumber를 보내지 않아
/// 모든 가구, 모든 층(1·2층)의 기록을 합쳐서 받는다.
class CalendarRepository {
  CalendarRepository(this._apiClient);

  final ApiClient _apiClient;

  /// 월간 달력
  Future<List<CalendarDay>> getDays(DateTime month) async {
    final data = await _getList('/api/v1/items/calendar', {
      'month': _month(month),
    });
    return data.map(CalendarDay.fromJson).toList();
  }

  /// 이번 달 요약
  Future<CalendarSummary> getSummary(DateTime month) async {
    final response = await _apiClient.dio.get(
      '/api/v1/items/calendar/summary',
      queryParameters: {'month': _month(month)},
    );
    return CalendarSummary.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  /// 하루 기록. 올린 순서라 첫 번째가 대표 기록이다.
  Future<List<CalendarItem>> getItems(DateTime date) async {
    final data = await _getList('/api/v1/items', {
      'date': '${_month(date)}-${_twoDigits(date.day)}',
    });
    return data.map(CalendarItem.fromJson).toList();
  }

  /// 가구 ID별 이름. 앱의 다른 화면과 같은 이름을 쓴다.
  Future<Map<int, String>> getFurnitureNames() async {
    final data = await _getList('/api/v1/furniture-types');
    return {
      for (final type in data)
        (type['id'] as num).toInt(): _furnitureName(type),
    };
  }

  Future<List<Map<String, dynamic>>> _getList(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await _apiClient.dio.get(path, queryParameters: query);
    return (response.data as List<dynamic>)
        .map((json) => Map<String, dynamic>.from(json as Map))
        .toList();
  }

  // 서버는 책상을 bookshelf(책장)로 내려준다.
  static String _furnitureName(Map<String, dynamic> type) {
    final code = type['code'] == 'bookshelf' ? 'desk' : type['code'];
    return RoomFurnitureCatalog.byCode[code]?.label ?? type['name'] as String;
  }

  static String _month(DateTime date) =>
      '${date.year}-${_twoDigits(date.month)}';

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');
}
