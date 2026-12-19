/// 어떤 방식으로 로그인했는지. 설정 화면에서 계정 정보 문구, 비밀번호 변경,
/// 탈퇴할 때 본인 확인 방법을 고를 때 써요.
///
/// 서버(GET /members/me)가 아직 알려주지 않아서, 로그인에 성공할 때 기기에 같이 저장해요.
// TODO(api): 서버가 /members/me에 로그인 방식을 주면 그 값으로 바꾸기
enum LoginMethod {
  local('local', '자체 로그인'),
  kakao('kakao', '카카오 로그인'),
  google('google', '구글 로그인');

  const LoginMethod(this.storageValue, this.label);

  /// 기기 저장소에 넣는 값
  final String storageValue;

  /// 설정 화면 계정 정보에 보여줄 문구
  final String label;

  /// 저장된 값을 다시 읽어요. 모르는 값이면 null이에요.
  static LoginMethod? fromStorage(String? value) {
    for (final method in values) {
      if (method.storageValue == value) return method;
    }
    return null;
  }
}
