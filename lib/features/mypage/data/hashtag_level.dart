import 'models/my_page_data.dart';

/// 해시태그 크기 단계 (1 = 가장 작게, 5 = 가장 크게)
///
/// 화면설계: 여러 번 쓴 태그일수록 크고 굵게, 5단계.
/// 가장 적게 쓴 횟수 ~ 가장 많이 쓴 횟수 사이를 5칸으로 나눠요.
abstract final class HashtagLevel {
  static const min = 1;
  static const max = 5;

  /// 모든 태그를 똑같이 썼을 때의 단계 (중간 크기)
  static const even = 3;

  static int of(int count, {required int minCount, required int maxCount}) {
    if (maxCount <= minCount) return even;
    final ratio = (count - minCount) / (maxCount - minCount);
    return (min + (ratio * (max - min)).round()).clamp(min, max);
  }

  /// 태그 목록 전체의 단계를 한 번에 계산해요. (태그 이름 → 단계)
  static Map<String, int> forTags(List<TagCount> tags) {
    if (tags.isEmpty) return const {};
    var minCount = tags.first.count;
    var maxCount = tags.first.count;
    for (final tag in tags) {
      if (tag.count < minCount) minCount = tag.count;
      if (tag.count > maxCount) maxCount = tag.count;
    }
    return {
      for (final tag in tags)
        tag.name: of(tag.count, minCount: minCount, maxCount: maxCount),
    };
  }
}
