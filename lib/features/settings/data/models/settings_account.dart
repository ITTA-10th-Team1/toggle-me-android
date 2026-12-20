import '../../../auth/data/models/login_method.dart';

/// 설정 화면에 보여줄 내 계정 정보
class SettingsAccount {
  const SettingsAccount.member({
    required this.nickname,
    this.loginMethod,
    this.memberId,
    this.profileImageUrl,
    this.aiPhotoConsented,
  }) : isGuest = false;

  const SettingsAccount.guest()
    : nickname = '비회원',
      loginMethod = null,
      memberId = null,
      profileImageUrl = null,
      aiPhotoConsented = null,
      isGuest = true;

  /// 프로필 카드에 보여줄 이름. 비회원은 '비회원'
  final String nickname;

  /// 로그인 방식. 비회원이거나, 이 기능이 생기기 전에 로그인했으면 null
  final LoginMethod? loginMethod;

  final bool isGuest;

  /// 회원 번호. 날씨 지역을 계정별로 기기에 저장할 때 써요. 비회원은 null
  final int? memberId;

  /// 프로필 사진 주소. 사진이 없거나 비회원이면 null (기본 이미지)
  final String? profileImageUrl;

  /// AI 사진 분석에 동의했는지. 비회원이거나 서버에 동의 기능이 없으면 null (스위치를 숨겨요)
  final bool? aiPhotoConsented;

  /// 비밀번호 변경은 아이디·비밀번호로 가입한 계정만 할 수 있어요.
  bool get canChangePassword => loginMethod == LoginMethod.local;

  /// 비회원은 로그인 정보가 기기에만 있어서, 로그아웃하면 기록에 다시 못 들어와요.
  bool get canLogout => !isGuest;
}
