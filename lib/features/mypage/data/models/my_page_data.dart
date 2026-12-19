/// 해시태그 하나와 그 태그를 쓴 횟수
class TagCount {
  const TagCount(this.name, this.count);

  /// '#' 없는 태그 이름
  final String name;
  final int count;
}

/// 마이페이지 '내 기록'의 가구 한 칸
class FurnitureRecordCount {
  const FurnitureRecordCount({
    required this.label,
    required this.count,
    this.furnitureTypeId,
  });

  /// 화면에 보이는 이름 (예: 냉장고)
  final String label;
  final int count;

  /// 서버의 가구 종류 번호. 서버에 아직 없는 가구면 null이에요.
  final int? furnitureTypeId;
}

/// 마이페이지에 필요한 정보 묶음
class MyPageData {
  const MyPageData({
    required this.nickname,
    required this.tags,
    required this.categories,
    required this.totalRecords,
    this.profileImageUrl,
  });

  final String nickname;

  /// 프로필 사진 주소. 사진이 없으면(기본 이미지) null이에요.
  final String? profileImageUrl;

  /// 많이 쓴 순서로 정렬된 해시태그
  final List<TagCount> tags;

  /// 가구별 기록 수 (화면 순서대로 6칸)
  final List<FurnitureRecordCount> categories;
  final int totalRecords;

  /// 마이페이지 첫 화면에 보여줄 해시태그 개수
  static const previewTagCount = 10;

  List<TagCount> get previewTags => tags.take(previewTagCount).toList();

  /// 화면에 보이는 가구 6칸 (디자인 순서).
  /// 서버 코드가 여러 개인 건, 서버가 지금 책상을 bookshelf로 보내기 때문이에요.
  static const _categoryCodes = <(String, List<String>)>[
    ('냉장고', ['fridge']),
    ('거울', ['mirror']),
    ('책상', ['desk', 'bookshelf']),
    ('화장대', ['vanity', 'dresser']),
    ('TV', ['tv']),
    ('상자', ['box']),
  ];

  /// 서버에서 받은 값들로 마이페이지 정보를 만들어요.
  /// - [furnitureTypes]: GET /api/v1/furniture-types 응답 ({id, code, ...})
  /// - [items]: GET /api/v1/items/all 응답을 전부 이어 붙인 것
  ///   ({furnitureTypeId, tags, ...})
  factory MyPageData.fromRecords({
    required String nickname,
    String? profileImageUrl,
    required List<Map<String, dynamic>> furnitureTypes,
    required List<Map<String, dynamic>> items,
  }) {
    final idByCode = <String, int>{
      for (final type in furnitureTypes)
        if (type['code'] is String && type['id'] is num)
          type['code'] as String: (type['id'] as num).toInt(),
    };

    // 태그별 횟수, 가구별 기록 수 세기
    final tagCounts = <String, int>{}; // 처음 나온 순서가 유지돼요.
    final countByTypeId = <int, int>{};
    for (final item in items) {
      final typeId = item['furnitureTypeId'];
      if (typeId is num) {
        countByTypeId.update(typeId.toInt(), (n) => n + 1, ifAbsent: () => 1);
      }
      final tags = item['tags'];
      if (tags is List) {
        for (final tag in tags) {
          final name = tag.toString().trim();
          if (name.isEmpty) continue;
          tagCounts.update(name, (n) => n + 1, ifAbsent: () => 1);
        }
      }
    }

    // 많이 쓴 순서로 정렬. 횟수가 같으면 최근 기록에 나온 태그가 먼저예요.
    final order = tagCounts.keys.toList();
    final tags = [for (final name in order) TagCount(name, tagCounts[name]!)];
    final position = {for (var i = 0; i < order.length; i++) order[i]: i};
    tags.sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0
          ? byCount
          : position[a.name]!.compareTo(position[b.name]!);
    });

    final categories = [
      for (final (label, codes) in _categoryCodes)
        () {
          final ids = [
            for (final code in codes)
              if (idByCode[code] != null) idByCode[code]!,
          ];
          return FurnitureRecordCount(
            label: label,
            furnitureTypeId: ids.firstOrNull,
            count: ids.fold(0, (sum, id) => sum + (countByTypeId[id] ?? 0)),
          );
        }(),
    ];

    return MyPageData(
      nickname: nickname,
      profileImageUrl: profileImageUrl,
      tags: tags,
      categories: categories,
      totalRecords: items.length,
    );
  }
}
