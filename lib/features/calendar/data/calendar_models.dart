/// 월간 달력의 하루 (기록이 있는 날짜만 서버가 내려준다)
class CalendarDay {
  const CalendarDay({
    required this.date,
    required this.count,
    this.thumbnailUrl,
  });

  final DateTime date;
  final int count;

  /// 그날 첫 기록의 사진. 사진 없는 TV 링크 기록이면 null일 수 있다.
  final String? thumbnailUrl;

  factory CalendarDay.fromJson(Map<String, dynamic> json) {
    return CalendarDay(
      date: DateTime.parse(json['date'] as String),
      count: (json['count'] as num).toInt(),
      thumbnailUrl: json['thumbnailUrl'] as String?,
    );
  }
}

/// 이번 달 요약
class CalendarSummary {
  const CalendarSummary({
    required this.itemCount,
    this.topFurnitureTypeId,
    this.topFurnitureName,
    this.topTags = const [],
  });

  final int itemCount;
  final int? topFurnitureTypeId;
  final String? topFurnitureName;
  final List<String> topTags;

  factory CalendarSummary.fromJson(Map<String, dynamic> json) {
    final furniture = json['topFurniture'] as Map?;
    return CalendarSummary(
      itemCount: (json['itemCount'] as num).toInt(),
      topFurnitureTypeId: (furniture?['furnitureTypeId'] as num?)?.toInt(),
      topFurnitureName: furniture?['name'] as String?,
      topTags: (json['topTags'] as List<dynamic>? ?? [])
          .map((tag) => tag.toString())
          .toList(),
    );
  }
}

/// 화면 한 달치 데이터 (달력 + 요약)
class CalendarMonth {
  const CalendarMonth({required this.days, required this.summary});

  /// key는 일(1~31)
  final Map<int, CalendarDay> days;
  final CalendarSummary summary;
}

/// 바텀시트에 보이는 기록 하나
class CalendarItem {
  const CalendarItem({
    required this.id,
    required this.furnitureTypeId,
    this.imageUrl,
    this.tags = const [],
  });

  final int id;
  final int furnitureTypeId;
  final String? imageUrl;
  final List<String> tags;

  factory CalendarItem.fromJson(Map<String, dynamic> json) {
    return CalendarItem(
      id: (json['id'] as num).toInt(),
      furnitureTypeId: (json['furnitureTypeId'] as num).toInt(),
      imageUrl: json['imageUrl'] as String?,
      tags: (json['tags'] as List<dynamic>? ?? [])
          .map((tag) => tag.toString())
          .toList(),
    );
  }
}
