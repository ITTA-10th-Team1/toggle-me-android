import 'auth_api_client.dart';
import 'models/auth_error_code.dart';
import 'models/login_method.dart';
import 'models/login_response.dart';
import 'models/onboarding_step.dart';
import 'models/signup_request.dart';
import 'token_storage.dart';

/// 아이디 중복확인 결과
enum LoginIdCheck {
  /// 쓸 수 있는 아이디
  available,

  /// 이미 있는 아이디
  taken,
}

/// 회원가입 담당: 아이디 중복확인, 이메일 인증, 가입
/// 화면은 이 틀만 알아요. 실패하면 [AuthException]을 던져요.
abstract class SignupService {
  Future<LoginIdCheck> checkLoginId(String loginId);

  /// 이메일로 인증번호 6자리를 보내요.
  Future<void> requestEmailCode(String email);

  /// 인증번호가 맞으면 가입용 토큰(verificationToken)을 돌려줘요.
  Future<String> verifyEmailCode({required String email, required String code});

  /// 회원가입. 성공하면 바로 로그인된 상태가 되고, 로그인 응답을 돌려줘요.
  Future<LoginResponse> signup(SignupRequest request);
}

/// 실제 서버에 요청하는 회원가입 서비스
/// 흐름: 인증 코드 발송 → 인증 코드 확인(토큰 받기) → 회원가입(토큰 함께 보내기)
class ApiSignupService implements SignupService {
  ApiSignupService({AuthApiClient? client, TokenStorage? tokenStorage})
    : _client = client ?? AuthApiClient(),
      _tokenStorage = tokenStorage ?? TokenStorage();

  final AuthApiClient _client;
  final TokenStorage _tokenStorage;

  /// 아이디 중복확인 (GET /api/v1/auth/login-id-availability?loginId=...)
  /// 확인한 뒤 다른 사람이 먼저 가입하면, 가입할 때 409로 다시 알려줘요.
  @override
  Future<LoginIdCheck> checkLoginId(String loginId) async {
    final json = await _client.get('/api/v1/auth/login-id-availability', {
      'loginId': loginId,
    });
    return switch (json['available']) {
      true => LoginIdCheck.available,
      false => LoginIdCheck.taken,
      _ => throw const AuthException(AuthErrorCode.unknown, '중복확인 중 문제가 생겼어요.'),
    };
  }

  @override
  Future<void> requestEmailCode(String email) => _client.postWithoutResponse(
    '/api/v1/auth/email-verifications',
    {'email': email},
  );

  @override
  Future<String> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    final json = await _client.post(
      '/api/v1/auth/email-verifications/confirm',
      {
        'email': email,
        'code': code, // 앞자리 0이 사라지지 않게 문자열로 보내요.
      },
    );
    final token = json['verificationToken'];
    if (token is! String || token.isEmpty) {
      throw const AuthException(AuthErrorCode.unknown, '인증 중 문제가 생겼어요.');
    }
    return token;
  }

  /// 가입에 성공하면 서버가 로그인과 같은 형식으로 토큰을 줘요.
  /// 그 토큰을 저장해서 바로 로그인 상태가 돼요. (UT 피드백: 가입 후 다시 로그인해야 함)
  @override
  Future<LoginResponse> signup(SignupRequest request) async {
    final json = await _client.post('/api/v1/auth/signup', request.toJson());
    final response = LoginResponse.fromJson(json);
    await _tokenStorage.saveTokens(
      accessToken: response.accessToken,
      refreshToken: response.refreshToken,
    );
    await _tokenStorage.saveLoginMethod(LoginMethod.local);
    return response;
  }
}

/// 가짜 회원가입 서비스 (테스트·서버 없이 화면 확인용)
class FakeSignupService implements SignupService {
  const FakeSignupService({this.delay = const Duration(milliseconds: 500)});

  /// 서버 응답을 기다리는 것처럼 잠깐 멈추는 시간
  final Duration delay;

  /// 이미 가입된 것으로 칠 아이디
  static const takenLoginIds = {'test1', 'admin', 'toggleme'};

  /// 맞는 것으로 칠 인증번호
  static const validCode = '123456';

  @override
  Future<LoginIdCheck> checkLoginId(String loginId) async {
    await Future<void>.delayed(delay);
    return takenLoginIds.contains(loginId)
        ? LoginIdCheck.taken
        : LoginIdCheck.available;
  }

  @override
  Future<void> requestEmailCode(String email) => Future<void>.delayed(delay);

  @override
  Future<String> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    await Future<void>.delayed(delay);
    if (code != validCode) {
      throw const AuthException(
        AuthErrorCode.emailVerificationCodeInvalid,
        '인증번호가 올바르지 않아요.',
      );
    }
    return 'fake-verification-token';
  }

  /// 가짜 가입 성공 응답 (실제 서버처럼 가입 직후에는 PROFILE)
  static const fakeResponse = LoginResponse(
    accessToken: 'fake-access-token',
    refreshToken: 'fake-refresh-token',
    tokenType: 'Bearer',
    expiresIn: 1800,
    onboardingRequired: true,
    onboardingStep: OnboardingStep.profile,
  );

  @override
  Future<LoginResponse> signup(SignupRequest request) async {
    await Future<void>.delayed(delay);
    if (takenLoginIds.contains(request.loginId)) {
      throw const AuthException(
        AuthErrorCode.loginIdAlreadyExists,
        '이미 사용 중인 아이디예요.',
      );
    }
    return fakeResponse;
  }
}
