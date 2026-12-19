import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/features/auth/data/auth_api_client.dart';
import 'package:toggle_me/features/auth/data/auth_service.dart';
import 'package:toggle_me/features/auth/data/consent_store.dart';
import 'package:toggle_me/features/auth/data/google_auth_client.dart';
import 'package:toggle_me/features/auth/data/kakao_auth_client.dart';
import 'package:toggle_me/features/auth/data/models/auth_error_code.dart';
import 'package:toggle_me/features/auth/data/models/onboarding_step.dart';
import 'package:toggle_me/features/auth/data/models/login_method.dart';
import 'package:toggle_me/features/auth/data/token_storage.dart';

/// 실제 카카오 SDK 대신 쓰는 가짜. [token]이 null이면 '사용자가 취소'한 상황이에요.
class _FakeKakaoAuthClient extends KakaoAuthClient {
  _FakeKakaoAuthClient(this.token);

  final String? token;

  @override
  Future<String?> login() async => token;
}

/// 실제 구글 SDK 대신 쓰는 가짜. [token]이 null이면 '사용자가 취소'한 상황이에요.
class _FakeGoogleAuthClient extends GoogleAuthClient {
  _FakeGoogleAuthClient(this.token);

  final String? token;

  @override
  Future<String?> login() async => token;
}

/// 실제 서버 대신 정해진 응답을 돌려주는 가짜. 보낸 요청을 기록해요.
class _FakeAuthApiClient extends AuthApiClient {
  _FakeAuthApiClient({this.response, this.error});

  final Map<String, dynamic>? response;
  final AuthException? error;

  final requests = <({String path, Map<String, dynamic> body})>[];

  @override
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body,
  ) async {
    requests.add((path: path, body: body));
    if (error != null) throw error!;
    return response!;
  }
}

/// 기기 저장소 대신 메모리에 저장하는 가짜
class _FakeTokenStorage extends TokenStorage {
  _FakeTokenStorage([this.log]);

  /// 넣으면 저장한 순서를 기록해요.
  final List<String>? log;

  String? accessToken;
  String? refreshToken;
  LoginMethod? loginMethod;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    log?.add('tokens');
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<void> saveLoginMethod(LoginMethod method) async {
    loginMethod = method;
  }
}

/// 동의 표시 대신 쓰는 가짜. [fail]이면 지우기에 실패해요.
class _FakeConsentStore extends ConsentStore {
  _FakeConsentStore(this.log, {this.fail = false});

  final List<String> log;
  final bool fail;

  @override
  Future<void> revoke() async {
    if (fail) throw const ConsentStoreException();
    log.add('revoke');
  }
}

// 백엔드 API 명세 성공 응답 예시와 같은 모양
const _doneResponse = {
  'accessToken': 'access-1',
  'refreshToken': 'refresh-1',
  'tokenType': 'Bearer',
  'expiresIn': 1800,
  'onboardingRequired': false,
  'onboardingStep': 'DONE',
};

const _profileResponse = {
  'accessToken': 'access-2',
  'refreshToken': 'refresh-2',
  'tokenType': 'Bearer',
  'expiresIn': 1800,
  'onboardingRequired': true,
  'onboardingStep': 'PROFILE',
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('약관 동의 표시', () {
    test('토큰을 저장하기 전에 동의 표시를 먼저 지운다', () async {
      final log = <String>[];
      final service = AuthService(
        apiClient: _FakeAuthApiClient(response: _profileResponse),
        tokenStorage: _FakeTokenStorage(log),
        consentStore: _FakeConsentStore(log),
      );

      await service.login(id: 'toggle01', password: 'pw1234');

      // 이 순서라서 그 사이 앱이 꺼져도 '동의 안 함'으로 남아요.
      expect(log, ['revoke', 'tokens']);
    });

    test('동의 표시를 지우지 못하면 토큰을 저장하지 않고 실패한다', () async {
      final log = <String>[];
      final storage = _FakeTokenStorage(log);
      final service = AuthService(
        apiClient: _FakeAuthApiClient(response: _profileResponse),
        tokenStorage: storage,
        consentStore: _FakeConsentStore(log, fail: true),
      );

      await expectLater(
        service.login(id: 'toggle01', password: 'pw1234'),
        throwsA(isA<ConsentStoreException>()),
      );
      expect(storage.accessToken, isNull);
    });

    test('이전 계정이 남긴 동의 표시는 새 로그인에서 지워진다', () async {
      const consent = ConsentStore();
      await consent.markAgreed();
      final service = AuthService(
        apiClient: _FakeAuthApiClient(response: _profileResponse),
        tokenStorage: _FakeTokenStorage(),
      );

      await service.login(id: 'other01', password: 'pw1234');

      expect(await consent.isAgreed(), isFalse);
    });
  });

  group('자체 로그인', () {
    test('명세대로 요청을 보내고, 성공하면 토큰을 저장한다', () async {
      final api = _FakeAuthApiClient(response: _doneResponse);
      final storage = _FakeTokenStorage();
      final service = AuthService(apiClient: api, tokenStorage: storage);

      final response = await service.login(id: 'toggle01', password: 'pw1234');

      expect(api.requests.single.path, '/api/v1/auth/login');
      expect(api.requests.single.body, {
        'loginId': 'toggle01',
        'password': 'pw1234',
      });
      expect(response.onboardingStep, OnboardingStep.done);
      expect(storage.accessToken, 'access-1');
      expect(storage.refreshToken, 'refresh-1');
      // 설정 화면에서 쓰려고 로그인 방식도 저장해요.
      expect(storage.loginMethod, LoginMethod.local);
    });

    test('실패하면 오류를 그대로 전달하고 토큰은 저장하지 않는다', () async {
      final storage = _FakeTokenStorage();
      final service = AuthService(
        apiClient: _FakeAuthApiClient(
          error: const AuthException(
            AuthErrorCode.credentialsInvalid,
            '아이디 또는 비밀번호가 올바르지 않습니다.',
          ),
        ),
        tokenStorage: storage,
      );

      await expectLater(
        service.login(id: 'toggle01', password: 'wrong'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'CREDENTIALS_INVALID',
          ),
        ),
      );
      expect(storage.accessToken, isNull);
    });
  });

  group('카카오 로그인', () {
    test('카카오 토큰을 서버로 보내고, 성공하면 토큰을 저장한다', () async {
      final api = _FakeAuthApiClient(response: _profileResponse);
      final storage = _FakeTokenStorage();
      final service = AuthService(
        kakaoAuthClient: _FakeKakaoAuthClient('kakao-token'),
        apiClient: api,
        tokenStorage: storage,
      );

      final response = await service.loginWithKakao();

      expect(api.requests.single.path, '/api/v1/auth/oauth/kakao');
      expect(api.requests.single.body, {'accessToken': 'kakao-token'});
      expect(response!.onboardingStep, OnboardingStep.profile);
      expect(storage.accessToken, 'access-2');
      expect(storage.refreshToken, 'refresh-2');
      expect(storage.loginMethod, LoginMethod.kakao);
    });

    test('사용자가 취소하면 서버 요청 없이 null을 돌려준다', () async {
      final api = _FakeAuthApiClient(response: _profileResponse);
      final service = AuthService(
        kakaoAuthClient: _FakeKakaoAuthClient(null),
        apiClient: api,
        tokenStorage: _FakeTokenStorage(),
      );

      expect(await service.loginWithKakao(), isNull);
      expect(api.requests, isEmpty);
    });
  });

  group('구글 로그인', () {
    test('구글 ID 토큰을 서버로 보내고, 성공하면 토큰을 저장한다', () async {
      final api = _FakeAuthApiClient(response: _profileResponse);
      final storage = _FakeTokenStorage();
      final service = AuthService(
        googleAuthClient: _FakeGoogleAuthClient('google-id-token'),
        apiClient: api,
        tokenStorage: storage,
      );

      final response = await service.loginWithGoogle();

      expect(api.requests.single.path, '/api/v1/auth/oauth/google');
      expect(api.requests.single.body, {'idToken': 'google-id-token'});
      expect(response!.onboardingStep, OnboardingStep.profile);
      expect(storage.accessToken, 'access-2');
      expect(storage.refreshToken, 'refresh-2');
      expect(storage.loginMethod, LoginMethod.google);
    });

    test('사용자가 취소하면 서버 요청 없이 null을 돌려준다', () async {
      final api = _FakeAuthApiClient(response: _profileResponse);
      final service = AuthService(
        googleAuthClient: _FakeGoogleAuthClient(null),
        apiClient: api,
        tokenStorage: _FakeTokenStorage(),
      );

      expect(await service.loginWithGoogle(), isNull);
      expect(api.requests, isEmpty);
    });
  });
}
