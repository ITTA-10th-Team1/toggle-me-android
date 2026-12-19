import 'kakao_web_auth.dart';

/// 앱(Android·iOS)과 테스트용: 웹 탈퇴 화면은 웹에서만 카카오 페이지에 다녀와요.
class PlatformKakaoWebAuth implements KakaoWebAuth {
  @override
  bool get isAvailable => false;

  @override
  String get redirectUri => '';

  @override
  void authorize(KakaoDeleteStep step) {}

  @override
  KakaoDeleteStep? consumeState(String? state) => null;

  @override
  void keepAccessToken(String accessToken) {}

  @override
  String? takeAccessToken() => null;

  @override
  Map<String, String>? takeReturn() => null;

  @override
  void clear() {}
}
