import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../../../core/network/image_upload_service.dart';
import '../../../core/network/member_api.dart';
import '../../../core/network/request_error_message.dart';
import 'models/my_profile.dart';

/// 프로필 편집에서 서버와 주고받는 일을 맡아요. 화면은 이 틀만 알아요.
/// 테스트에서는 가짜 서비스를 넣어서 서버 없이 화면을 확인해요.
abstract class ProfileEditService {
  /// 지금 닉네임과 사진 (마이페이지에서 넘겨받지 못했을 때만 불러요)
  Future<MyProfile> loadProfile();

  /// 닉네임 저장. 실패하면 [ProfileEditException]
  Future<void> saveNickname(String nickname);

  /// 앨범에서 고른 사진을 프로필 사진으로 저장하고, 저장된 사진 주소를 돌려줘요.
  /// 실패하면 [ProfileEditException]
  Future<String?> savePhoto(Uint8List photo);

  /// 프로필 사진을 지우고 기본 이미지로 돌아가요. 실패하면 [ProfileEditException]
  Future<void> deletePhoto();
}

/// 프로필 편집 요청이 실패했을 때. message는 화면에 그대로 보여줘요.
class ProfileEditException implements Exception {
  const ProfileEditException([this.message = '저장하지 못했어요. 잠시 후 다시 시도해 주세요.']);

  final String message;

  @override
  String toString() => message;
}

/// 사진 파일을 서버 저장소에 올리고 imageKey를 돌려주는 일
typedef ProfileImageUploader = Future<String> Function(Uint8List photo);

/// 실제 서버를 쓰는 프로필 편집
/// - GET /api/v1/members/me                    → 닉네임, 사진 주소(profileImageUrl)
/// - PATCH /api/v1/members/me/nickname         → 닉네임 저장 (온보딩을 마친 회원도 바꿀 수 있어요)
///   (최초 프로필 설정용 /me/profile은 handle도 필요하고 온보딩이 끝나면 거절해서 쓰지 않아요.
///    백엔드 #115에서 추가된 API예요)
/// - 사진 저장: 사진 업로드(POST /api/v1/images/upload-url → S3) 후
///   PUT /api/v1/members/me/profile-image { imageKey }
/// - 기본 이미지로: DELETE /api/v1/members/me/profile-image (사진이 없어도 204)
class ApiProfileEditService implements ProfileEditService {
  /// [uploadImage]는 테스트에서 실제 업로드 대신 넣어요.
  ApiProfileEditService({MemberApi? api, this.uploadImage})
    : _api = api ?? memberApi;

  final MemberApi _api;
  final ProfileImageUploader? uploadImage;

  static const mePath = '/api/v1/members/me';
  static const nicknamePath = '/api/v1/members/me/nickname';
  static const profileImagePath = '/api/v1/members/me/profile-image';

  @override
  Future<MyProfile> loadProfile() async {
    try {
      final me = await _api.request('GET', mePath);
      if (me case {'nickname': String _}) return MyProfile.fromJson(me);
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

  @override
  Future<String?> savePhoto(Uint8List photo) async {
    // 1. 사진을 올리고 imageKey를 받아요. (기록 사진 올리기와 같은 방식)
    final String imageKey;
    try {
      imageKey = await (uploadImage ?? _uploadWithMemberToken)(photo);
    } catch (e) {
      // 10MB 초과 같은 안내, 서버가 준 문장은 그대로 보여줘요.
      throw ProfileEditException(requestErrorMessage(e));
    }

    // 2. 받은 imageKey를 내 프로필 사진으로 저장해요.
    try {
      final me = await _api.request(
        'PUT',
        profileImagePath,
        data: {'imageKey': imageKey},
      );
      return MyProfile.profileImageUrlOf(me);
    } on MemberApiException catch (e) {
      throw ProfileEditException(e.message);
    }
  }

  @override
  Future<void> deletePhoto() async {
    try {
      await _api.request('DELETE', profileImagePath);
    } on MemberApiException catch (e) {
      throw ProfileEditException(e.message);
    }
  }

  /// 로그인 토큰을 붙여 사진을 올려요. 토큰이 만료되면 한 번 갱신해요.
  Future<String> _uploadWithMemberToken(Uint8List photo) async {
    final client = ApiClient(
      readAccessToken: _api.accessToken,
      refreshAccessToken: _api.refreshAccessToken,
    );
    try {
      return await ImageUploadService(client).upload(photo);
    } finally {
      client.dio.close();
    }
  }
}
