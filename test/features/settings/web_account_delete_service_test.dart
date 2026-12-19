import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/auth/data/auth_api_client.dart';
import 'package:toggle_me/features/auth/data/models/auth_error_code.dart';
import 'package:toggle_me/features/settings/data/web_account_delete_service.dart';

void main() {
  const loginOk = (
    200,
    {'accessToken': 'acc', 'refreshToken': 'ref', 'onboardingStep': 'DONE'},
  );

  test('아이디 계정: 로그인 → 받은 토큰과 비밀번호로 탈퇴', () async {
    final adapter = _Adapter((o) => o.method == 'POST' ? loginOk : (204, null));
    await _service(adapter)
        .deleteWithPassword(loginId: 'toggle01', password: 'pw1234!');

    expect(adapter.requests.map((o) => '${o.method} ${o.path}'), [
      'POST /api/v1/auth/login',
      'DELETE /api/v1/members/me',
    ]);
    expect(adapter.requests[0].data, {
      'loginId': 'toggle01',
      'password': 'pw1234!',
    });
    final delete = adapter.requests[1];
    expect(delete.headers['Authorization'], 'Bearer acc');
    expect(delete.data, {'password': 'pw1234!'});
  });

  test('구글 계정: 같은 ID 토큰으로 로그인하고 본인 확인', () async {
    final adapter = _Adapter((o) => o.method == 'POST' ? loginOk : (204, null));
    await _service(adapter).deleteWithGoogle('google-id-token');

    expect(adapter.requests[0].path, '/api/v1/auth/oauth/google');
    expect(adapter.requests[0].data, {'idToken': 'google-id-token'});
    expect(adapter.requests[1].data, {'googleIdToken': 'google-id-token'});
    expect(adapter.requests[1].headers['Authorization'], 'Bearer acc');
  });

  test('카카오: 인가 코드로 로그인하고, 새 인가 코드로 본인 확인해서 탈퇴', () async {
    final adapter = _Adapter((o) => o.method == 'POST' ? loginOk : (204, null));
    final service = _service(adapter);

    final token = await service.loginWithKakaoCode(
      code: 'code-1',
      redirectUri: 'https://toggle.test/delete-account',
    );
    await service.deleteWithKakaoCode(
      accessToken: token,
      code: 'code-2',
      redirectUri: 'https://toggle.test/delete-account',
    );

    expect(token, 'acc');
    expect(adapter.requests[0].path, '/api/v1/auth/oauth/kakao/code');
    expect(adapter.requests[0].data, {
      'code': 'code-1',
      'redirectUri': 'https://toggle.test/delete-account',
    });
    expect(adapter.requests[1].method, 'DELETE');
    expect(adapter.requests[1].headers['Authorization'], 'Bearer acc');
    expect(adapter.requests[1].data, {
      'kakaoCode': 'code-2',
      'redirectUri': 'https://toggle.test/delete-account',
    });
  });

  test('비밀번호가 틀리면 탈퇴 요청을 보내지 않아요', () async {
    final adapter = _Adapter(
      (_) => (401, {'code': 'CREDENTIALS_INVALID', 'message': 'x'}),
    );

    await expectLater(
      _service(adapter).deleteWithPassword(loginId: 'a', password: 'b'),
      throwsA(
        isA<AuthException>().having(
          (e) => e.code,
          'code',
          AuthErrorCode.credentialsInvalid,
        ),
      ),
    );
    expect(adapter.requests, hasLength(1));
  });

  test('탈퇴 실패는 서버 문장을 그대로 보여줘요', () async {
    final adapter = _Adapter(
      (o) => o.method == 'POST'
          ? loginOk
          : (400, {'code': 'WITHDRAWAL_REAUTH_FAILED', 'message': '본인 확인 실패'}),
    );

    await expectLater(
      _service(adapter).deleteWithGoogle('t'),
      throwsA(
        isA<AuthException>().having((e) => e.message, 'message', '본인 확인 실패'),
      ),
    );
  });
}

ApiWebAccountDeleteService _service(_Adapter adapter) =>
    ApiWebAccountDeleteService(
      api: AuthApiClient(
        dio: Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = adapter,
      ),
    );

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);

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
