import '../../../core/network/member_api.dart';
import 'models/my_page_data.dart';
import 'models/my_profile.dart';

/// 마이페이지 정보를 가져오는 틀. 화면은 이 틀만 알아요.
/// 테스트에서는 가짜 서비스를 넣어서 서버 없이 화면을 확인해요.
abstract class MyPageService {
  Future<MyPageData> load();
}

/// 마이페이지 정보를 불러오지 못했을 때 던지는 오류. message는 화면에 그대로 보여줘요.
class MyPageException implements Exception {
  const MyPageException([this.message = '정보를 불러오지 못했어요.']);

  final String message;

  @override
  String toString() => 'MyPageException: $message';
}

/// 로그인하지 않은 상태(비회원)에서 마이페이지를 열었을 때
class MyPageLoginRequiredException implements Exception {
  const MyPageLoginRequiredException();
}

/// 실제 서버에서 마이페이지 정보를 가져와요.
///
/// 마이페이지 전용 API가 없어서, 있는 API 세 개를 조합해요.
/// - GET /api/v1/members/me        → 닉네임
/// - GET /api/v1/furniture-types   → 가구 종류 번호
/// - GET /api/v1/items/all         → 내 기록 전체 (20개씩, 끝까지 불러와서 세요)
// TODO(api): 기록이 많으면 요청이 여러 번 나가요.
//   태그·가구별 개수를 한 번에 주는 API가 생기면 그걸로 바꾸기.
// TODO(api): 가입일(함께한 지 N일), 프로필 사진은 서버가 아직 주지 않아요.
class ApiMyPageService implements MyPageService {
  ApiMyPageService({MemberApi? api}) : _api = api ?? memberApi;

  final MemberApi _api;

  /// 서버가 한 번에 주는 기록 수
  static const pageSize = 20;

  /// 기록이 아주 많아도 요청이 끝없이 나가지 않게 막는 한도 (20 x 50 = 1000개)
  static const maxPages = 50;

  @override
  Future<MyPageData> load() async {
    if (!await _api.hasSession) throw const MyPageLoginRequiredException();

    try {
      final me = Map<String, dynamic>.from(
        await _api.request('GET', '/api/v1/members/me') as Map,
      );
      final furnitureTypes = _asMaps(
        await _api.request('GET', '/api/v1/furniture-types'),
      );
      final items = await _loadAllItems();

      return MyPageData.fromRecords(
        nickname: me['nickname'] as String? ?? '',
        profileImageUrl: MyProfile.profileImageUrlOf(me),
        furnitureTypes: furnitureTypes,
        items: items,
      );
    } on MemberApiException catch (e) {
      throw MyPageException(e.message);
    }
  }

  /// 내 기록을 20개씩 끝까지 불러와요. 다음 묶음은 마지막 기록의 id를 cursor로 보내요.
  Future<List<Map<String, dynamic>>> _loadAllItems() async {
    final items = <Map<String, dynamic>>[];
    int? cursor;
    for (var page = 0; page < maxPages; page++) {
      final path = cursor == null
          ? '/api/v1/items/all?sort=LATEST'
          : '/api/v1/items/all?sort=LATEST&cursor=$cursor';
      final batch = _asMaps(await _api.request('GET', path));
      items.addAll(batch);
      if (batch.length < pageSize) break; // 마지막 묶음
      final lastId = batch.last['id'];
      if (lastId is! num) break;
      cursor = lastId.toInt();
    }
    return items;
  }

  static List<Map<String, dynamic>> _asMaps(dynamic body) => [
    if (body is List)
      for (final entry in body)
        if (entry is Map) Map<String, dynamic>.from(entry),
  ];
}
