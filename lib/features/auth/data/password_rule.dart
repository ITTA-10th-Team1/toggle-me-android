/// 비밀번호 규칙: 영문·숫자·특수문자를 모두 포함한 8~16자 (공백 불가)
/// 회원가입과 비밀번호 변경이 같이 써요.
abstract final class PasswordRule {
  static final pattern = RegExp(
    r'^(?=.*[A-Za-z])(?=.*\d)(?=.*[^A-Za-z0-9])\S{8,16}$',
  );

  static const maxLength = 16;
  static const guide = '영문, 숫자, 특수문자 포함 8~16자';

  static bool isValid(String password) => pattern.hasMatch(password);
}
