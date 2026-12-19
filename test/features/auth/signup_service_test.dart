import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/auth/data/auth_api_client.dart';
import 'package:toggle_me/features/auth/data/models/auth_error_code.dart';
import 'package:toggle_me/features/auth/data/models/signup_request.dart';
import 'package:toggle_me/features/auth/data/signup_service.dart';
import 'package:toggle_me/features/auth/data/models/login_method.dart';
import 'package:toggle_me/features/auth/data/token_storage.dart';
import 'package:toggle_me/features/auth/data/models/onboarding_step.dart';

/// 기기 저장소 대신 메모리에 저장하는 가짜
class _FakeTokenStorage extends TokenStorage {
  String? accessToken;
  String? refreshToken;
  LoginMethod? loginMethod;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<void> saveLoginMethod(LoginMethod method) async {
    loginMethod = method;
  }
}

final _tokens = _FakeTokenStorage();

/// 실제 서버 대신 정해진 응답을 돌려주고, 보낸 요청을 기록하는 가짜 통신 장치
class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.statusCode, this.body);

  final int statusCode;
  final String body;

  String? path;
  Map<String, dynamic>? query;
  Map<String, dynamic>? sentBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    path = options.path;
    query = options.queryParameters;
    final data = options.data;
    sentBody = data is String
        ? jsonDecode(data) as Map<String, dynamic>
        : data as Map<String, dynamic>?; // GET 요청은 본문이 없어요.
    return ResponseBody.fromString(
      body,
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

(ApiSignupService, _RecordingAdapter) _service(int status, [Object? body]) {
  final adapter = _RecordingAdapter(
    status,
    body == null ? '' : jsonEncode(body),
  );
  final dio = Dio(BaseOptions(baseUrl: 'https://test.example'))
    ..httpClientAdapter = adapter;
  return (
    ApiSignupService(
      client: AuthApiClient(dio: dio),
      tokenStorage: _tokens,
    ),
    adapter,
  );
}

const _request = SignupRequest(
  nickname: '토글러',
  loginId: 'toggle01',
  password: 'abcd123!',
  email: 'toggle01@example.com',
  emailVerificationToken: 'token-abc',
);

void main() {
  test('인증 코드 발송: 204(본문 없음)이면 성공, 이메일을 보낸다', () async {
    final (service, adapter) = _service(204);

    await service.requestEmailCode('toggle01@example.com');

    expect(adapter.path, '/api/v1/auth/email-verifications');
    expect(adapter.sentBody, {'email': 'toggle01@example.com'});
  });

  test('인증 코드 발송: 429면 서버 code와 문장을 그대로 던진다', () async {
    final (service, _) = _service(429, {
      'code': AuthErrorCode.emailVerificationTooManyRequests,
      'message': '잠시 후 다시 요청해 주세요.',
    });

    expect(
      service.requestEmailCode('toggle01@example.com'),
      throwsA(
        isA<AuthException>()
            .having(
              (e) => e.code,
              'code',
              AuthErrorCode.emailVerificationTooManyRequests,
            )
            .having((e) => e.message, 'message', '잠시 후 다시 요청해 주세요.'),
      ),
    );
  });

  test('인증 코드 확인: 코드는 문자열로 보내고 verificationToken을 돌려준다', () async {
    final (service, adapter) = _service(200, {'verificationToken': 'tok-1'});

    final token = await service.verifyEmailCode(
      email: 'toggle01@example.com',
      code: '012345',
    );

    expect(token, 'tok-1');
    expect(adapter.path, '/api/v1/auth/email-verifications/confirm');
    expect(adapter.sentBody, {
      'email': 'toggle01@example.com',
      'code': '012345', // 앞자리 0 유지
    });
  });

  test('인증 코드 확인: 400 EMAIL_VERIFICATION_CODE_INVALID', () async {
    final (service, _) = _service(400, {
      'code': AuthErrorCode.emailVerificationCodeInvalid,
      'message': '인증 코드가 올바르지 않습니다.',
    });

    expect(
      service.verifyEmailCode(email: 'a@b.com', code: '111111'),
      throwsA(
        isA<AuthException>().having(
          (e) => e.code,
          'code',
          AuthErrorCode.emailVerificationCodeInvalid,
        ),
      ),
    );
  });

  test('회원가입: 명세대로 loginId·email·토큰·password·nickname을 보낸다', () async {
    final (service, adapter) = _service(201, {
      'accessToken': 'a',
      'refreshToken': 'r',
      'tokenType': 'Bearer',
      'expiresIn': 1800,
      'onboardingRequired': true,
      'onboardingStep': 'PROFILE',
    });

    final response = await service.signup(_request);

    // 가입하면 받은 토큰을 저장해서 바로 로그인 상태가 돼요.
    expect(response.onboardingStep, OnboardingStep.profile);
    expect(_tokens.accessToken, 'a');
    expect(_tokens.refreshToken, 'r');
    expect(_tokens.loginMethod, LoginMethod.local);
    expect(adapter.path, '/api/v1/auth/signup');
    expect(adapter.sentBody, {
      'loginId': 'toggle01',
      'email': 'toggle01@example.com',
      'emailVerificationToken': 'token-abc',
      'password': 'abcd123!',
      'nickname': '토글러',
    });
  });

  test('회원가입: 409 LOGIN_ID_ALREADY_EXISTS', () async {
    final (service, _) = _service(409, {
      'code': AuthErrorCode.loginIdAlreadyExists,
      'message': '이미 사용 중인 아이디입니다.',
    });

    expect(
      service.signup(_request),
      throwsA(
        isA<AuthException>().having(
          (e) => e.code,
          'code',
          AuthErrorCode.loginIdAlreadyExists,
        ),
      ),
    );
  });

  test('아이디 중복확인: 서버가 알려준 대로 사용 가능 / 사용 중', () async {
    final (free, adapter) = _service(200, {'available': true});
    expect(await free.checkLoginId('toggle01'), LoginIdCheck.available);
    expect(adapter.path, '/api/v1/auth/login-id-availability');
    expect(adapter.query, {'loginId': 'toggle01'});

    final (used, _) = _service(200, {'available': false});
    expect(await used.checkLoginId('toggle01'), LoginIdCheck.taken);
  });

  test('아이디 중복확인: 응답이 이상하면 사용 가능으로 치지 않고 오류', () async {
    final (service, _) = _service(200, {});
    expect(service.checkLoginId('toggle01'), throwsA(isA<AuthException>()));
  });
}
