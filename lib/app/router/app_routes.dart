class AppRoutes {
  AppRoutes._();

  static const onboarding = '/onboarding';
  static const guestIntro = '/guest-intro';
  static const memberSetup = '/member-setup';

  static const login = '/login';
  static const signup = '/signup';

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
