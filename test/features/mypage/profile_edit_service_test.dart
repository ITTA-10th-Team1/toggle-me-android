import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/core/network/member_api.dart';
import 'package:toggle_me/features/auth/data/token_storage.dart';
import 'package:toggle_me/features/mypage/data/profile_edit_service.dart';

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
}

ApiProfileEditService _service(_Adapter adapter) => ApiProfileEditService(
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

  final (int, Object) Function(RequestOptions) reply;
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
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
