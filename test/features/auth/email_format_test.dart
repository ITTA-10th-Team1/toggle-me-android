import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/auth/data/email_format.dart';

void main() {
  test('올바른 이메일은 통과한다', () {
    for (final email in [
      'me@gmail.com',
      'me@naver.com',
      'me@daum.net',
      'me@hanmail.net',
      'me@toggle.com',
      'me@school.ac.kr',
      'me@company.co.kr',
      'Me@Gmail.com', // 대문자도 괜찮아요.
    ]) {
      expect(EmailFormat.isValid(email), isTrue, reason: email);
    }
  });

  test('UT에서 나온 .con 같은 끝자리 오타는 막는다', () {
    for (final email in [
      'me@gmail.con',
      'me@naver.con',
      'me@toggle.cmo',
      'me@daum.nte',
    ]) {
      expect(EmailFormat.isValid(email), isFalse, reason: email);
    }
  });

  test('많이 쓰는 메일은 끝자리까지 정확해야 한다', () {
    for (final email in ['me@naver.co', 'me@gmail.co', 'me@daum.com']) {
      expect(EmailFormat.isValid(email), isFalse, reason: email);
    }
  });

  test('메일 이름 오타도 막는다', () {
    for (final email in ['me@gmial.com', 'me@navr.com']) {
      expect(EmailFormat.isValid(email), isFalse, reason: email);
    }
  });

  test('모양이 덜 갖춰지면 hasShape가 false', () {
    expect(EmailFormat.hasShape('me@'), isFalse);
    expect(EmailFormat.hasShape('me@gmail'), isFalse);
    expect(EmailFormat.hasShape('me@gmail.con'), isTrue);
    expect(EmailFormat.isValid('me@gmail..com'), isFalse);
  });
}
