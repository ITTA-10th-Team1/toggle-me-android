import 'dart:typed_data';

import '../../../core/network/member_api.dart';

/// 프로필 편집에서 서버와 주고받는 일을 맡아요. 화면은 이 틀만 알아요.
/// 테스트에서는 가짜 서비스를 넣어서 서버 없이 화면을 확인해요.
abstract class ProfileEditService {
  /// 지금 닉네임 (마이페이지에서 넘겨받지 못했을 때만 불러요)
  Future<String> loadNickname();

  /// 닉네임 저장. 실패하면 [ProfileEditException]
  Future<void> saveNickname(String nickname);

  /// 프로필 사진 저장. [photo]가 null이면 기본 이미지로 바꿔요.
  /// 실패하면 [ProfileEditException]
  Future<void> savePhoto(Uint8List? photo);
}

/// 프로필 편집 요청이 실패했을 때. message는 화면에 그대로 보여줘요.
class ProfileEditException implements Exception {
  const ProfileEditException([this.message = '저장하지 못했어요. 잠시 후 다시 시도해 주세요.']);

  final String message;

  @override
  String toString() => message;
}

/// 실제 서버를 쓰는 프로필 편집
/// - GET /api/v1/members/me             → 닉네임
/// - PATCH /api/v1/members/me/nickname  → 닉네임 저장 (온보딩을 마친 회원도 바꿀 수 있어요)
///   (최초 프로필 설정용 /me/profile은 handle도 필요하고 온보딩이 끝나면 거절해서 쓰지 않아요.
///    백엔드 #115에서 추가된 API예요)
class ApiProfileEditService implements ProfileEditService {
  ApiProfileEditService({MemberApi? api}) : _api = api ?? memberApi;

  final MemberApi _api;

  static const nicknamePath = '/api/v1/members/me/nickname';

  @override
  Future<String> loadNickname() async {
    try {
      final me = await _api.request('GET', '/api/v1/members/me');
      if (me case {'nickname': final String nickname}) return nickname;
      throw const ProfileEditException('정보를 불러오지 못했어요.');
    } on MemberApiException catch (e) {
      throw ProfileEditException(e.message);
    }
  }

  @override
  Future<void> saveNickname(String nickname) async {
    try {
      await _api.request('PATCH', nicknamePath, data: {'nickname': nickname});
    } on MemberApiException catch (e) {
      throw ProfileEditException(e.message);
    }
  }

  // TODO(api): 프로필 사진을 저장·조회하는 API가 아직 없어요.
  //   생기면 사진을 /api/v1/images/upload-url로 올리고(ImageUploadService),
  //   받은 imageKey를 프로필에 저장하도록 바꾸기. /members/me도 사진 주소를 줘야 해요.
  @override
  Future<void> savePhoto(Uint8List? photo) async {
    throw const ProfileEditException('프로필 사진 저장은 아직 준비 중이에요.');
  }
}
