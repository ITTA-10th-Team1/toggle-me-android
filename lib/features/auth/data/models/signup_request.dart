/// 서버에 보낼 회원가입 정보 (POST /api/v1/auth/signup)
class SignupRequest {
  const SignupRequest({
    required this.nickname,
    required this.loginId,
    required this.password,
    required this.email,
    required this.emailVerificationToken,
  });

  final String nickname;
  final String loginId;
  final String password;
  final String email;

  /// 이메일 인증 코드 확인에서 받은 가입용 토큰 (30분 유효, 1회용)
  final String emailVerificationToken;

  Map<String, dynamic> toJson() => {
    'loginId': loginId,
    'email': email,
    'emailVerificationToken': emailVerificationToken,
    'password': password,
    'nickname': nickname,
  };
}
