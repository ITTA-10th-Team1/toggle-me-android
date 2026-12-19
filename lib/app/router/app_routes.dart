class AppRoutes {
  AppRoutes._();

  static const onboarding = '/onboarding';
  static const guestIntro = '/guest-intro';
  static const memberSetup = '/member-setup';

  static const login = '/login';
  static const signup = '/signup';

  /// 첫 가입 전 약관 동의. 자체 가입은 동의 후 회원가입 화면으로 가요.
  static const termsAgreement = '/terms-agreement';

  /// 로그인했는데 프로필 설정 전인 계정(주로 카카오·구글 첫 로그인)의 약관 동의.
  /// 동의 후 회원 설정으로 가요.
  static const loginTermsAgreement = '/terms-agreement?after=login';

  /// 가입 마지막 단계: 날씨 지역 선택. 끝나면 회원 설정으로 가요.
  static const weatherRegion = '/weather-region';

  /// 비회원 시작 때 날씨 지역 선택. 끝나면 비회원 방으로 가요.
  static const guestWeatherRegion = '/weather-region?for=guest';

  static const room = '/room';
  static const items = '/items';
  static const itemCreate = '/items/create';
  static const itemDetail = '/items/:itemId';

  static const pinboard = '/pinboard';
  static const guestbook = '/guestbook';
  static const shop = '/shop';
  static const calendar = '/calendar';
  static const social = '/social';

  static const mypage = '/mypage';
  static const mypageHashtags = '/mypage/hashtags';

  /// 프로필 편집 (마이페이지 [편집])
  static const mypageProfile = '/mypage/profile';

  /// 마이페이지를 설정에서 열 때: 마이페이지의 설정 버튼을 숨기고, 뒤로가기는 설정으로
  static const mypageFromSettings = '/mypage?from=settings';

  static const settings = '/settings';
  static const settingsPassword = '/settings/password';
  static const settingsTerms = '/settings/terms';
  static const settingsPrivacy = '/settings/privacy';
  static const notifications = '/notifications';

  /// 웹 회원 탈퇴 (앱 없이 탈퇴, 스토어 정책). 주소: www.toggleme.site/#/delete-account
  static const accountDelete = '/delete-account';
}
