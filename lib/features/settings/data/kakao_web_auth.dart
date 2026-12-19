import 'kakao_web_auth_stub.dart'
    if (dart.library.js_interop) 'kakao_web_auth_web.dart'
    as platform;

/// 웹 카카오 탈퇴의 어느 단계에서 카카오에 다녀왔는지
enum KakaoDeleteStep {
  /// 1단계: 우리 서비스에 로그인할 인가 코드 받기
  login,

  /// 2단계: 탈퇴 본인 확인용 인가 코드 받기 (인가 코드는 한 번만 쓸 수 있어서 한 번 더 받아요)
  delete,
}

/// 웹 회원 탈퇴에서 카카오 본인 확인을 하는 담당.
///
/// 웹에서는 카카오 SDK가 토큰을 주지 않아서, 카카오 로그인 페이지에 다녀와
/// '인가 코드'를 받아요. 페이지를 떠났다 돌아오므로 필요한 값은 이 탭에만 잠깐 남겨요.
/// (sessionStorage: 탭을 닫으면 사라져요)
/// 앱·테스트에서는 아무것도 하지 않는 버전이 쓰여요.
abstract class KakaoWebAuth {
  factory KakaoWebAuth() = platform.PlatformKakaoWebAuth;

  /// 카카오 본인 확인을 할 수 있는지 (웹 + 카카오 REST API 키 설정됨)
  bool get isAvailable;

  /// 카카오가 인가 코드를 붙여 돌려보내는 주소 (카카오 콘솔에 등록한 값과 같아야 해요)
  String get redirectUri;

  /// 카카오 로그인 페이지로 이동해요. (지금 페이지를 떠나요)
  void authorize(KakaoDeleteStep step);

  /// 돌아온 주소의 state가 내가 보낸 값이면 그 단계를, 아니면 null을 돌려줘요.
  /// 한 번 확인하면 지워서 같은 주소로 다시 들어와도 쓰이지 않아요.
  KakaoDeleteStep? consumeState(String? state);

  /// 1단계에서 받은 우리 서비스 Access Token을 2단계까지 잠깐 보관해요.
  void keepAccessToken(String accessToken);

  /// 보관한 Access Token을 꺼내고 지워요.
  String? takeAccessToken();

  /// 카카오에서 돌아왔으면 돌아온 값(code, state, error)을 꺼내고 지워요. 아니면 null
  /// (web/delete-account/index.html이 주소 대신 이 탭에 잠깐 남겨둬요.
  ///  그래서 인가 코드가 주소창·방문 기록에 남지 않아요)
  Map<String, String>? takeReturn();

  /// 보관한 값을 모두 지워요. (취소·실패)
  void clear();
}
