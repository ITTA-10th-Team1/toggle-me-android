import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/auth/data/consent_terms.dart';
import 'package:toggle_me/features/settings/data/policy_documents.dart';

/// 문서의 모든 글자 (제목 + 본문)
String _allText(PolicyDocument doc) => [
  doc.effectiveDate,
  ?doc.intro,
  for (final section in doc.sections) ...[
    section.title,
    for (final line in section.lines) line.text,
  ],
].join('\n');

void main() {
  test('시행일은 2026년 12월 19일이다', () {
    expect(policyEffectiveDate, '2026년 12월 19일');
    expect(termsOfService.effectiveDate, policyEffectiveDate);
    expect(privacyPolicy.effectiveDate, policyEffectiveDate);
  });

  test('이용약관은 15개 조항과 부칙으로 되어 있다', () {
    expect(termsOfService.sections.map((s) => s.title), [
      '제1조 (목적)',
      '제2조 (용어의 정의)',
      '제3조 (약관의 게시와 변경)',
      '제4조 (이용 계약과 가입)',
      '제5조 (비회원 이용)',
      '제6조 (계정 관리)',
      '제7조 (서비스의 내용)',
      '제8조 (AI 분석 결과의 한계)',
      '제9조 (기록의 권리와 책임)',
      '제10조 (금지 콘텐츠와 금지 행위)',
      '제11조 (신고와 이용 제한)',
      '제12조 (서비스의 변경과 중단)',
      '제13조 (탈퇴와 기록 삭제)',
      '제14조 (책임의 제한)',
      '제15조 (분쟁 해결과 관할)',
      '부칙',
    ]);
  });

  test('개인정보 처리방침은 13개 목차로 되어 있다', () {
    expect(privacyPolicy.sections.map((s) => s.title), [
      '1. 처리하는 개인정보 항목과 목적',
      '2. 보유 및 이용 기간',
      '3. 개인정보의 파기 절차와 방법',
      '4. 개인정보의 제3자 제공',
      '5. 개인정보 처리 위탁과 국외 이전',
      '6. 이용자의 권리와 행사 방법',
      '7. 계정과 데이터 삭제',
      '8. 만 18세 미만 이용자의 개인정보',
      '9. 개인정보의 안전성 확보 조치',
      '10. 자동 수집 장치의 설치·운영과 거부',
      '11. 개인정보 보호책임자',
      '12. 권익침해 구제 방법',
      '13. 처리방침의 변경',
    ]);
  });

  test('공개 주소가 본문에 들어가 있다', () {
    expect(_allText(termsOfService), contains(termsOfServiceUrl));
    expect(_allText(privacyPolicy), contains(privacyPolicyUrl));
    expect(_allText(termsOfService), contains('이 약관은 2026년 12월 19일부터 시행합니다.'));
  });

  test('보관 기간이 확정 값으로 들어가 있다', () {
    final text = _allText(privacyPolicy);
    expect(text, contains('서버 백업(디스크·DB 백업)에 최대 7일'));
    expect(text, contains('웹서버 접속 로그는 14일 동안 보관한 뒤 파기합니다.'));
  });

  test('예전 빈칸과 연락처가 남아 있지 않다', () {
    final docs = '${_allText(termsOfService)}\n${_allText(privacyPolicy)}';
    for (final old in [
      'YYYY',
      '확인 후 기재',
      '[약관 웹페이지 URL]',
      '[처리방침 웹페이지 URL]',
      'molza@naver.com',
    ]) {
      expect(docs, isNot(contains(old)), reason: old);
    }
  });

  test('개인정보 수집·이용 동의 상세에 빈칸이 없다', () {
    final values = privacyCollectDetail.rows.map((r) => r.value).join('\n');
    expect(values, isNot(contains('[')));
    expect(values, contains('분석·오류 수집 SDK는 쓰지 않음'));
    expect(values, contains('웹서버 접속 로그는 14일 보관 후 삭제'));
  });
}
