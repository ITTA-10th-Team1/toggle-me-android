import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/core/network/member_api.dart';
import 'package:toggle_me/features/auth/data/token_storage.dart';
import 'package:toggle_me/features/mypage/data/profile_edit_service.dart';

/// 업로드할 사진 (내용은 상관없어요)
final _photo = Uint8List.fromList([1, 2, 3]);

void main() {
  test(
    '닉네임 저장은 PATCH /members/me/nickname에 nickname만 보내요 (PR #20 리뷰)',
    () async {
      final adapter = _Adapter(
        (_) => (200, {'memberId': 1, 'nickname': '새닉네임'}),
      );
      await _service(adapter).saveNickname('새닉네임');

      final request = adapter.requests.single;
      expect(request.method, 'PATCH');
      expect(request.path, '/api/v1/members/me/nickname');
      expect(request.data, {'nickname': '새닉네임'});
      expect(request.headers['Authorization'], 'Bearer access');
    },
  );

  test('서버가 거절하면 서버 문장을 그대로 보여줘요', () async {
    final adapter = _Adapter(
      (_) =>
          (400, {'code': 'INVALID_INPUT_VALUE', 'message': '사용할 수 없는 닉네임이에요.'}),
    );

    await expectLater(
      _service(adapter).saveNickname('나쁜말'),
      throwsA(
        isA<ProfileEditException>().having(
          (e) => e.message,
          'message',
          '사용할 수 없는 닉네임이에요.',
        ),
      ),
    );
  });

  group('프로필 사진', () {
    test('불러올 때 닉네임과 사진 주소를 함께 받아요', () async {
      final adapter = _Adapter(
        (_) => (
          200,
          {
            'memberId': 1,
            'nickname': '토글이',
            'profileImageUrl': 'https://cdn.test/p.jpg',
          },
        ),
      );
      final profile = await _service(adapter).loadProfile();

      expect(profile.nickname, '토글이');
      expect(profile.profileImageUrl, 'https://cdn.test/p.jpg');
      expect(adapter.requests.single.path, '/api/v1/members/me');
    });

    test('사진이 없으면(null) 기본 이미지예요', () async {
      final adapter = _Adapter(
        (_) => (200, {'nickname': '토글이', 'profileImageUrl': null}),
      );
      final profile = await _service(adapter).loadProfile();

      expect(profile.profileImageUrl, isNull);
    });

    test('저장: 사진을 올린 뒤 받은 imageKey로 PUT /members/me/profile-image', () async {
      final uploaded = <Uint8List>[];
      final adapter = _Adapter(
        (_) => (
          200,
          {'nickname': '토글이', 'profileImageUrl': 'https://cdn.test/new.jpg'},
        ),
      );
      final service = _service(
        adapter,
        uploadImage: (photo) async {
          uploaded.add(photo);
          return 'images/abc.jpg';
        },
      );

      final url = await service.savePhoto(_photo);

      expect(uploaded, [_photo]);
      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/api/v1/members/me/profile-image');
      expect(request.data, {'imageKey': 'images/abc.jpg'});
      expect(request.headers['Authorization'], 'Bearer access');
      expect(url, 'https://cdn.test/new.jpg');
    });

    test('업로드가 실패하면 저장 요청을 보내지 않고 안내 문장을 보여줘요', () async {
      final adapter = _Adapter((_) => (200, {}));
      final service = _service(
        adapter,
        uploadImage: (_) async =>
            throw const FormatException('사진이 10MB를 초과해요. 더 작은 사진을 선택해 주세요.'),
      );

      await expectLater(
        service.savePhoto(_photo),
        throwsA(
          isA<ProfileEditException>().having(
            (e) => e.message,
            'message',
            '사진이 10MB를 초과해요. 더 작은 사진을 선택해 주세요.',
          ),
        ),
      );
      expect(adapter.requests, isEmpty);
    });

    test('서버가 사진 키를 거절하면 서버 문장을 그대로 보여줘요', () async {
      final adapter = _Adapter(
        (_) => (
          400,
          {
            'code': 'MEMBER_PROFILE_IMAGE_INVALID',
            'message': '사용할 수 없는 사진이에요.',
          },
        ),
      );
      final service = _service(adapter, uploadImage: (_) async => 'images/x');

      await expectLater(
        service.savePhoto(_photo),
        throwsA(
          isA<ProfileEditException>().having(
            (e) => e.message,
            'message',
            '사용할 수 없는 사진이에요.',
          ),
        ),
      );
    });

    test('기본 이미지로: DELETE /members/me/profile-image (204)', () async {
      final adapter = _Adapter((_) => (204, null));
      await _service(adapter).deletePhoto();

      final request = adapter.requests.single;
      expect(request.method, 'DELETE');
      expect(request.path, '/api/v1/members/me/profile-image');
      expect(request.headers['Authorization'], 'Bearer access');
    });
  });
}

ApiProfileEditService _service(
  _Adapter adapter, {
  ProfileImageUploader? uploadImage,
}) => ApiProfileEditService(
  uploadImage: uploadImage,
  api: MemberApi(
    tokens: _Tokens(),
    dio: Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter,
  ),
);

class _Tokens extends TokenStorage {
  @override
  Future<String?> getAccessToken() async => 'access';

  @override
  Future<String?> getRefreshToken() async => 'refresh';
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);

  /// (상태 코드, 응답 본문). 본문이 null이면 빈 응답이에요. (204)
  final (int, Object?) Function(RequestOptions) reply;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(o);
    final (status, body) = reply(o);
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
