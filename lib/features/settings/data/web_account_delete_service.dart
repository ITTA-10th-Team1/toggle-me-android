import '../../auth/data/auth_api_client.dart';
import '../../auth/data/auth_service.dart';
import '../../auth/data/models/auth_error_code.dart';
import 'settings_service.dart';

/// 웹 회원 탈퇴 (앱이 없는 사람도 탈퇴할 수 있게, 스토어 정책)
///
/// 탈퇴할 때만 잠깐 로그인해요. 받은 토큰은 기기에 저장하지 않아서
/// 웹 앱의 로그인 상태는 바뀌지 않아요.
/// 실패하면 [AuthException]을 던져요. (문장은 화면에 그대로 보여줘요)
abstract class WebAccountDeleteService {
  /// 아이디로 가입한 계정: 아이디·비밀번호로 로그인 → 비밀번호로 본인 확인 후 탈퇴
  Future<void> deleteWithPassword({
    required String loginId,
    required String password,
  });

  /// 구글로 가입한 계정: 구글 ID 토큰으로 로그인 → 같은 토큰으로 본인 확인 후 탈퇴
  Future<void> deleteWithGoogle(String idToken);

  /// 카카오로 가입한 계정 1단계: 카카오 인가 코드로 로그인해서 Access Token을 받아요.
  Future<String> loginWithKakaoCode({
    required String code,
    required String redirectUri,
  });

  /// 카카오로 가입한 계정 2단계: 새로 받은 인가 코드로 본인 확인 후 탈퇴
  /// (인가 코드는 한 번만 쓸 수 있어서 1단계 코드와 달라요)
  Future<void> deleteWithKakaoCode({
    required String accessToken,
    required String code,
    required String redirectUri,
  });
}

/// 실제 서버를 쓰는 웹 탈퇴 서비스
class ApiWebAccountDeleteService implements WebAccountDeleteService {
  ApiWebAccountDeleteService({AuthApiClient? api})
    : _api = api ?? AuthApiClient();

  final AuthApiClient _api;

  @override
  Future<void> deleteWithPassword({
    required String loginId,
    required String password,
  }) async {
    final accessToken = await _login(AuthService.loginPath, {
      'loginId': loginId,
      'password': password,
    });
    await _delete(accessToken, {'password': password});
  }

  @override
  Future<void> deleteWithGoogle(String idToken) async {
    final accessToken = await _login(AuthService.googleLoginPath, {
      'idToken': idToken,
    });
    await _delete(accessToken, {'googleIdToken': idToken});
  }

  @override
  Future<String> loginWithKakaoCode({
    required String code,
    required String redirectUri,
  }) => _login(kakaoCodeLoginPath, {'code': code, 'redirectUri': redirectUri});

  @override
  Future<void> deleteWithKakaoCode({
    required String accessToken,
    required String code,
    required String redirectUri,
  }) => _delete(accessToken, {'kakaoCode': code, 'redirectUri': redirectUri});

  /// 웹 카카오 로그인 (인가 코드를 서버가 카카오 토큰으로 바꿔요)
  static const kakaoCodeLoginPath = '/api/v1/auth/oauth/kakao/code';

  /// 로그인해서 우리 서비스의 Access Token을 받아요. (저장하지 않음)
  Future<String> _login(String path, Map<String, dynamic> body) async {
    final response = await _api.post(path, body);
    final accessToken = response['accessToken'];
    if (accessToken is! String || accessToken.isEmpty) {
      throw const AuthException(AuthErrorCode.unknown, '탈퇴 중 문제가 생겼어요.');
    }
    return accessToken;
  }

  /// DELETE /api/v1/members/me (본인 확인 값과 함께)
  Future<void> _delete(String accessToken, Map<String, dynamic> proof) =>
      _api.deleteWithToken(
        ApiSettingsService.mePath,
        proof,
        accessToken: accessToken,
      );
}
