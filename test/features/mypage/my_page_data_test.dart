import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/mypage/data/hashtag_level.dart';
import 'package:toggle_me/features/mypage/data/models/my_page_data.dart';

const _furnitureTypes = [
  {'id': 1, 'code': 'mirror', 'name': '거울'},
  {'id': 2, 'code': 'fridge', 'name': '냉장고'},
  {'id': 3, 'code': 'bookshelf', 'name': '책장'},
];

Map<String, dynamic> _item(int typeId, List<String> tags) => {
  'furnitureTypeId': typeId,
  'tags': tags,
};

void main() {
  group('MyPageData.fromRecords', () {
    test('태그를 많이 쓴 순서로 정렬하고, 같으면 최근 기록의 태그가 먼저다', () {
      final data = MyPageData.fromRecords(
        nickname: '토글이',
        furnitureTypes: _furnitureTypes,
        items: [
          _item(2, ['커피', '빈티지']),
          _item(2, ['라떼', '커피']),
          _item(1, ['빈티지', '커피']),
        ],
      );

      expect(data.tags.map((t) => '${t.name}:${t.count}'), [
        '커피:3',
        '빈티지:2',
        '라떼:1',
      ]);
    });

    test('가구별 기록 수를 디자인 순서 6칸으로 센다', () {
      final data = MyPageData.fromRecords(
        nickname: '토글이',
        furnitureTypes: _furnitureTypes,
        items: [
          _item(2, []),
          _item(2, []),
          _item(1, []),
          _item(3, []),
          _item(99, []), // 화면에 없는 가구도 전체 개수에는 들어가요.
        ],
      );

      expect(data.categories.map((c) => '${c.label}:${c.count}'), [
        '냉장고:2',
        '거울:1',
        '책상:1', // 서버는 책상을 bookshelf로 보내요.
        '화장대:0',
        'TV:0',
        '상자:0',
      ]);
      expect(data.totalRecords, 5);
    });

    test('서버에 없는 가구는 번호가 없다', () {
      final data = MyPageData.fromRecords(
        nickname: '토글이',
        furnitureTypes: _furnitureTypes,
        items: const [],
      );

      final byLabel = {for (final c in data.categories) c.label: c};
      expect(byLabel['냉장고']!.furnitureTypeId, 2);
      expect(byLabel['책상']!.furnitureTypeId, 3);
      expect(byLabel['화장대']!.furnitureTypeId, isNull);
    });

    test('첫 화면에는 해시태그를 최대 10개만 보여준다', () {
      final data = MyPageData.fromRecords(
        nickname: '토글이',
        furnitureTypes: _furnitureTypes,
        items: [
          for (var i = 0; i < 12; i++) _item(1, ['태그$i']),
        ],
      );

      expect(data.tags, hasLength(12));
      expect(data.previewTags, hasLength(10));
    });

    test('빈 태그는 세지 않는다', () {
      final data = MyPageData.fromRecords(
        nickname: '토글이',
        furnitureTypes: _furnitureTypes,
        items: [
          _item(1, ['', '  ', '추리']),
        ],
      );

      expect(data.tags.map((t) => t.name), ['추리']);
    });
  });

  group('HashtagLevel', () {
    test('가장 적게 쓴 태그는 1단계, 가장 많이 쓴 태그는 5단계', () {
      final levels = HashtagLevel.forTags(const [
        TagCount('커피', 9),
        TagCount('데님', 5),
        TagCount('재즈', 1),
      ]);

      expect(levels, {'커피': 5, '데님': 3, '재즈': 1});
    });

    test('모두 같은 횟수면 중간 단계', () {
      final levels = HashtagLevel.forTags(const [
        TagCount('커피', 2),
        TagCount('데님', 2),
      ]);

      expect(levels.values.toSet(), {HashtagLevel.even});
    });

    test('태그가 없으면 빈 결과', () {
      expect(HashtagLevel.forTags(const []), isEmpty);
    });
  });
}
