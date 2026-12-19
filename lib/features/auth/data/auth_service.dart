import 'auth_api_client.dart';
import 'consent_store.dart';
import 'google_auth_client.dart';
import 'kakao_auth_client.dart';
import 'models/login_method.dart';
import 'models/login_response.dart';
import 'token_storage.dart';

/// 로그인 담당. 서버에 로그인 요청을 보내고, 성공하면 토큰을 저장해요.
/// 실패하면 AuthException을 던져요. (메시지는 화면에 그대로 보여주면 돼요)
class AuthService {
  AuthService({
    KakaoAuthClient? kakaoAuthClient,
    GoogleAuthClient? googleAuthClient,
    AuthApiClient? apiClient,
    TokenStorage? tokenStorage,
    ConsentStore? consentStore,
  }) : _consentStore = consentStore ?? const ConsentStore(),
       _kakaoAuthClient = kakaoAuthClient ?? KakaoAuthClient(),
       _googleAuthClient = googleAuthClient ?? GoogleAuthClient(),
       _apiClient = apiClient ?? AuthApiClient(),
       _tokenStorage = tokenStorage ?? TokenStorage();

  static const loginPath = '/api/v1/auth/login';
  static const kakaoLoginPath = '/api/v1/auth/oauth/kakao';
  static const googleLoginPath = '/api/v1/auth/oauth/google';

  final KakaoAuthClient _kakaoAuthClient;
  final GoogleAuthClient _googleAuthClient;
  final AuthApiClient _apiClient;
  final TokenStorage _tokenStorage;
  final ConsentStore _consentStore;

  /// 자체 로그인 (POST /api/v1/auth/login)
  Future<LoginResponse> login({
    required String id,
    required String password,
  }) async {
    // 요청 본문 필드 이름은 백엔드 API 명세 그대로
    final json = await _apiClient.post(loginPath, {
      'loginId': id,
      'password': password,
    });
    return _saveAndReturn(json, LoginMethod.local);
  }

  /// 카카오 로그인 (POST /api/v1/auth/oauth/kakao)
  /// 사용자가 카카오 로그인을 취소하면 서버 요청 없이 null을 돌려줘요. (설계서 상태 5)
  Future<LoginResponse?> loginWithKakao() async {
    final kakaoAccessToken = await _kakaoAuthClient.login();
    if (kakaoAccessToken == null) return null; // 취소

    // 카카오 SDK로 받은 카카오 Access Token을 보내면 서버가 우리 토큰을 줘요.
    final json = await _apiClient.post(kakaoLoginPath, {
      'accessToken': kakaoAccessToken,
    });
    return _saveAndReturn(json, LoginMethod.kakao);
  }

  Future<void> loginWithNaver() async {
    // TODO: 네이버 로그인 연결 (MVP 이후)
    throw UnimplementedError('네이버 로그인은 아직 준비 중이에요.');
  }

  /// 구글 로그인 (POST /api/v1/auth/oauth/google)
  /// 첫 로그인이면 서버가 자동으로 가입시켜요. 취소하면 null을 돌려줘요.
  Future<LoginResponse?> loginWithGoogle() async {
    final idToken = await _googleAuthClient.login();
    if (idToken == null) return null; // 취소

    final json = await _apiClient.post(googleLoginPath, {'idToken': idToken});
    return _saveAndReturn(json, LoginMethod.google);
  }

  /// 응답을 읽고, 받은 토큰과 로그인 방식을 기기에 저장해요.
  Future<LoginResponse> _saveAndReturn(
    Map<String, dynamic> json,
    LoginMethod method,
  ) async {
    final response = LoginResponse.fromJson(json);
    // 토큰보다 먼저 지워요. 토큰 저장과 동의 확인 사이에 앱이 꺼져도
    // 다음 실행 때 '동의 안 함'으로 보여서 약관 화면을 건너뛰지 못해요.
    await _consentStore.revoke();
    await _tokenStorage.saveTokens(
      accessToken: response.accessToken,
      refreshToken: response.refreshToken,
    );
    await _tokenStorage.saveLoginMethod(method);
    return response;
  }
}
