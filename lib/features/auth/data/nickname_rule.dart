/// 닉네임 규칙: 한글, 영문, 숫자 2~10자 (회원가입·프로필 편집 공통)
// TODO(refactor): 회원가입 폼(signup_form.dart)도 이 규칙을 쓰게 바꾸기.
//   설정 PR(#16)이 같은 부분을 고치고 있어서, 그 PR이 머지된 뒤에 정리해요.
abstract final class NicknameRule {
  static const minLength = 2;
  static const maxLength = 10;

  /// 입력칸 아래 안내 문구
  static const guide = '한글, 영문, 숫자 2~10자';

  static final _pattern = RegExp(r'^[가-힣a-zA-Z0-9]{2,10}$');

  /// 입력 중에는 한글 자음·모음(ㄱ, ㅏ)도 잠깐 생겨서 함께 허용해요.
  static final allowedChars = RegExp(r'[가-힣ㄱ-ㅎㅏ-ㅣa-zA-Z0-9]');

  static bool isValid(String nickname) => _pattern.hasMatch(nickname);
}
