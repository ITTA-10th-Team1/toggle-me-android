/// 이용약관·개인정보 처리방침 본문 (노션 공개 약관, 시행일 2026년 12월 19일 기준)
/// - 이용약관: [termsOfServiceUrl]
/// - 개인정보 처리방침: [privacyPolicyUrl]
///
/// Google Play 정책: 앱 안 내용과 웹 공개 URL 내용이 같아야 해요.
/// 문서를 고치면 노션 페이지도 같이 고쳐야 해요.
// TODO(policy): 노션에도 아직 빈칸인 [계정 삭제 웹페이지 URL]이 정해지면 같이 교체
library;

/// 약관 문서 하나
class PolicyDocument {
  const PolicyDocument({
    required this.title,
    required this.effectiveDate,
    required this.sections,
    this.intro,
  });

  final String title;
  final String effectiveDate;

  /// 첫 조항 위에 오는 문단 (처리방침만 있어요)
  final String? intro;
  final List<PolicySection> sections;
}

/// 조항 하나: 제목 + 여러 줄
class PolicySection {
  const PolicySection(this.title, this.lines);

  final String title;
  final List<PolicyLine> lines;
}

/// 본문 한 줄. [indent]만큼 들여쓰고, [bold]면 굵게 보여줘요.
class PolicyLine {
  const PolicyLine(this.text, {this.indent = 0, this.bold = false});

  final String text;
  final int indent;
  final bool bold;
}

/// 시행일
const policyEffectiveDate = '2026년 12월 19일';

/// 노션에 공개한 이용약관 주소
const termsOfServiceUrl =
    'https://petal-deer-0e2.notion.site/43a3019bdb4a81dd99c6f308743b1cbf';

/// 노션에 공개한 개인정보 처리방침 주소
const privacyPolicyUrl =
    'https://petal-deer-0e2.notion.site/43a3019bdb4a8149a0c7e495bddbe895';

const termsOfService = PolicyDocument(
  title: '이용약관',
  effectiveDate: policyEffectiveDate,
  sections: [
    PolicySection('제1조 (목적)', [
      PolicyLine(
        '이 약관은 토글토글(이하 "운영자")이 제공하는 모바일 앱 토글미(toggle me, 이하 "서비스")를 이용할 때 운영자와 이용자 사이의 권리, 의무, 책임 사항과 이용 조건을 정하는 것을 목적으로 합니다.',
      ),
    ]),
    PolicySection('제2조 (용어의 정의)', [
      PolicyLine('1. "이용자"란 이 약관에 따라 서비스를 이용하는 회원과 비회원을 말합니다.'),
      PolicyLine(
        '2. "회원"이란 자체 계정(아이디·이메일) 또는 카카오·구글 계정으로 가입하여 계정을 가진 이용자를 말합니다.',
      ),
      PolicyLine('3. "비회원"이란 가입하지 않고 서비스를 이용하는 이용자를 말합니다.'),
      PolicyLine(
        '4. "기록"이란 이용자가 서비스에 올린 사진, 유튜브 링크, 메모와 이에 딸린 카테고리·태그·기록 날짜 정보를 말합니다.',
      ),
      PolicyLine('5. "방"이란 이용자의 기록이 가구 형태로 배치되어 보이는 서비스 내 공간을 말합니다.'),
      PolicyLine(
        '6. "AI 분석 결과"란 이용자의 기록을 바탕으로 인공지능이 자동으로 만든 카테고리, 태그 추천 등을 말합니다.',
      ),
    ]),
    PolicySection('제3조 (약관의 게시와 변경)', [
      PolicyLine('1. 운영자는 이 약관을 앱 안의 [설정 > 이용약관]과 $termsOfServiceUrl에 게시합니다.'),
      PolicyLine('2. 운영자는 관련 법령을 위반하지 않는 범위에서 약관을 변경할 수 있습니다.'),
      PolicyLine(
        '3. 약관을 변경할 때는 시행일과 변경 이유를 시행일 7일 전부터 앱 안에 공지합니다. 이용자에게 불리한 변경은 시행일 30일 전부터 공지하고, 회원에게는 앱 알림 또는 이메일로 따로 알립니다.',
      ),
      PolicyLine('4. 이용자가 변경된 약관에 동의하지 않으면 서비스 이용을 멈추고 탈퇴할 수 있습니다.'),
    ]),
    PolicySection('제4조 (이용 계약과 가입)', [
      PolicyLine('1. 이용 계약은 이용자가 이 약관에 동의하고 가입을 신청한 뒤, 운영자가 이를 승낙하면 성립합니다.'),
      PolicyLine('2. 서비스는 만 18세 이상만 이용할 수 있습니다. 만 18세 미만은 가입할 수 없습니다.'),
      PolicyLine('3. 운영자는 다음 경우 가입을 승낙하지 않거나 나중에 이용 계약을 해지할 수 있습니다.'),
      PolicyLine('· 다른 사람의 정보를 도용한 경우', indent: 1),
      PolicyLine('· 만 18세 미만인 경우', indent: 1),
      PolicyLine('· 이 약관 위반으로 이용이 제한된 적이 있는 경우', indent: 1),
    ]),
    PolicySection('제5조 (비회원 이용)', [
      PolicyLine('1. 비회원도 이 약관에 동의하면 서비스의 기본 기능을 이용할 수 있습니다.'),
      PolicyLine(
        '2. 비회원의 기록은 서버에 저장되지만, 로그인 정보는 이용 중인 기기에만 저장됩니다. 그래서 앱을 지우거나 기기를 바꾸면 기록을 다시 볼 수 없습니다.',
      ),
      PolicyLine(
        '3. 비회원은 언제든지 자체 계정 또는 카카오 계정으로 가입하여 기존 기록을 그대로 이어 쓸 수 있습니다. 다만 이미 가입된 카카오 계정과는 기록을 합칠 수 없습니다.',
      ),
      PolicyLine('4. 비회원의 기록은 비회원이 앱 안에서 직접 탈퇴하기 전까지 보관됩니다.'),
    ]),
    PolicySection('제6조 (계정 관리)', [
      PolicyLine('1. 회원은 자신의 계정과 비밀번호를 직접 관리해야 하며, 다른 사람에게 빌려주거나 넘길 수 없습니다.'),
      PolicyLine('2. 계정이 도용된 사실을 알게 되면 바로 운영자에게 알려야 합니다.'),
    ]),
    PolicySection('제7조 (서비스의 내용)', [
      PolicyLine('운영자는 다음 서비스를 무료로 제공합니다.'),
      PolicyLine('1. 기록하기: 사진을 올리거나 찍고, 유튜브 링크와 메모를 함께 저장하는 기능'),
      PolicyLine('2. AI 분석: 올린 기록의 카테고리를 자동으로 고르고 태그를 추천하는 기능'),
      PolicyLine(
        '3. 비슷한 콘텐츠 추천: 기록의 태그를 바탕으로 AI가 책, 음식 사진 등 비슷한 콘텐츠를 찾아 보여주는 기능',
      ),
      PolicyLine('4. 방 꾸미기: 기록이 담긴 가구를 방 안에서 옮기고, 돌리고, 넣고 빼는 기능'),
      PolicyLine('5. 날씨 맞춤 배경: 이용자가 직접 고른 지역(시·군·구)의 날씨에 맞춰 홈 배경과 효과를 바꾸는 기능'),
      PolicyLine('6. 해시태그 공유하기: 태그를 5개 이상 모은 이용자가 자신의 취향 해시태그를 원하는 곳에 공유하는 기능'),
      PolicyLine('7. 그 밖에 운영자가 추가로 개발하여 제공하는 기능'),
      PolicyLine('이용자의 방과 기록은 이용자 본인만 볼 수 있으며, 다른 이용자에게 공개되지 않습니다.'),
    ]),
    PolicySection('제8조 (AI 분석 결과의 한계)', [
      PolicyLine('1. AI 분석 결과는 자동으로 만들어지므로 정확하지 않거나 이용자의 의도와 다를 수 있습니다.'),
      PolicyLine('2. 이용자는 AI가 고른 카테고리를 언제든지 직접 바꿀 수 있습니다.'),
      PolicyLine('3. 부적절한 AI 분석 결과를 발견하면 앱 안의 [신고하기] 기능으로 운영자에게 알릴 수 있습니다.'),
      PolicyLine(
        '4. 운영자는 AI 분석 결과를 근거로 이용자가 한 판단이나 행동에 대해, 운영자의 고의 또는 중대한 과실이 없는 한 책임지지 않습니다.',
      ),
    ]),
    PolicySection('제9조 (기록의 권리와 책임)', [
      PolicyLine('1. 이용자가 올린 기록의 저작권은 이용자에게 있습니다.'),
      PolicyLine(
        '2. 이용자는 서비스를 제공하고 개선하는 데 필요한 범위에서만 운영자가 기록을 저장, 복제, 화면 표시, AI 분석에 이용하는 것을 허락합니다. 이 허락은 탈퇴하거나 기록을 지우면 끝납니다.',
      ),
      PolicyLine(
        '3. 이용자는 다른 사람의 저작권, 초상권, 개인정보를 침해하는 기록을 올리면 안 되며, 이를 어겨 생긴 문제의 책임은 기록을 올린 이용자에게 있습니다.',
      ),
    ]),
    PolicySection('제10조 (금지 콘텐츠와 금지 행위)', [
      PolicyLine('이용자는 다음 콘텐츠를 올리거나 공유하면 안 되고, 다음 행위를 하면 안 됩니다.'),
      PolicyLine('1. 아동·청소년을 성적으로 착취하거나 학대하는 콘텐츠'),
      PolicyLine('2. 음란하거나 성적인 노출이 있는 콘텐츠'),
      PolicyLine('3. 특정 개인이나 집단을 괴롭히거나, 비방하거나, 혐오를 부추기는 콘텐츠'),
      PolicyLine('4. 폭력, 자해, 불법 행위를 조장하는 콘텐츠'),
      PolicyLine('5. 다른 사람의 저작권, 상표권, 초상권, 개인정보를 침해하는 콘텐츠'),
      PolicyLine('6. 다른 사람의 정보를 도용하거나 운영자를 사칭하는 행위'),
      PolicyLine('7. 서비스의 정상적인 운영을 방해하는 행위(해킹, 자동화 프로그램 사용, 비정상적인 대량 요청 등)'),
      PolicyLine('8. 그 밖에 관련 법령이나 Google Play 개발자 정책을 위반하는 행위'),
    ]),
    PolicySection('제11조 (신고와 이용 제한)', [
      PolicyLine(
        '1. 이용자는 부적절한 AI 분석 결과나 서비스 이용 중 발견한 문제를 앱 안의 [신고하기] 기능 또는 toggleme.app@gmail.com으로 신고할 수 있습니다.',
      ),
      PolicyLine(
        '2. 운영자는 신고를 받으면 3일 이내에 확인합니다. 아동 안전이나 성적 콘텐츠와 관련된 신고는 24시간 이내에 확인합니다.',
      ),
      PolicyLine(
        '3. 제10조 위반이 확인되면 해당 콘텐츠를 지우거나 숨길 수 있고, 위반 정도에 따라 경고, 일시 이용 정지, 영구 이용 정지를 할 수 있습니다. 아동 성착취 콘텐츠는 바로 삭제하고 관계 기관에 신고합니다.',
      ),
      PolicyLine('4. 이용 제한에 이의가 있으면 toggleme.app@gmail.com으로 이의를 신청할 수 있습니다.'),
    ]),
    PolicySection('제12조 (서비스의 변경과 중단)', [
      PolicyLine('1. 운영자는 서비스의 내용이나 기능을 바꿀 수 있으며, 중요한 변경은 미리 앱 안에 공지합니다.'),
      PolicyLine('2. 설비 점검, 고장, 통신 장애, 천재지변 등이 있으면 서비스를 일시적으로 멈출 수 있습니다.'),
      PolicyLine('3. 서비스를 완전히 종료할 때는 종료일 30일 전까지 앱 안에 공지합니다.'),
    ]),
    PolicySection('제13조 (탈퇴와 기록 삭제)', [
      PolicyLine(
        '1. 회원은 언제든지 앱 안의 [설정 > 회원 탈퇴] 또는 [계정 삭제 웹페이지 URL]에서 탈퇴할 수 있습니다. 비회원은 앱 안의 [설정 > 회원 탈퇴]에서만 탈퇴할 수 있습니다.',
      ),
      PolicyLine('2. 탈퇴하면 회원의 기록과 계정 정보는 개인정보 처리방침에 따라 지체 없이 삭제되며 되돌릴 수 없습니다.'),
    ]),
    PolicySection('제14조 (책임의 제한)', [
      PolicyLine(
        '1. 서비스는 무료로 제공되며, 운영자는 고의 또는 중대한 과실이 없는 한 서비스 이용으로 생긴 손해를 책임지지 않습니다.',
      ),
      PolicyLine('2. 운영자는 이용자의 잘못으로 생긴 서비스 이용 장애에 대해 책임지지 않습니다.'),
    ]),
    PolicySection('제15조 (분쟁 해결과 관할)', [
      PolicyLine(
        '1. 서비스 이용과 관련한 문의나 불만은 toggleme.app@gmail.com으로 받으며, 운영자는 성실하게 답변합니다.',
      ),
      PolicyLine('2. 분쟁이 생기면 대한민국 법을 따르며, 소송은 민사소송법에 따른 관할 법원에 제기합니다.'),
    ]),
    PolicySection('부칙', [PolicyLine('이 약관은 $policyEffectiveDate부터 시행합니다.')]),
  ],
);

const privacyPolicy = PolicyDocument(
  title: '개인정보 처리방침',
  effectiveDate: policyEffectiveDate,
  intro: '토글토글(이하 "운영자")은 모바일 앱 토글미(toggle me)를 운영하면서 「개인정보 보호법」 제30조에 따라 이용자의 개인정보를 어떻게 처리하는지 알리고, 관련 고충을 빠르게 처리하기 위해 이 처리방침을 공개합니다.',
  sections: [
    PolicySection('1. 처리하는 개인정보 항목과 목적', [
      PolicyLine('· 자체 계정 가입(필수)', bold: true),
      PolicyLine('항목: 아이디, 이메일, 비밀번호(암호화 저장)', indent: 1),
      PolicyLine('목적: 회원 식별, 로그인, 인증 메일 발송, 문의 대응', indent: 1),
      PolicyLine('· 카카오 로그인(필수)', bold: true),
      PolicyLine('항목: 카카오 회원번호', indent: 1),
      PolicyLine('목적: 회원 식별, 로그인', indent: 1),
      PolicyLine('· 구글 로그인(필수)', bold: true),
      PolicyLine('항목: 구글 계정 고유번호, 이름', indent: 1),
      PolicyLine('목적: 회원 식별, 로그인', indent: 1),
      PolicyLine('· 비회원 이용', bold: true),
      PolicyLine('항목: 비회원 여부 (기록은 서버에, 로그인 정보는 기기에 저장)', indent: 1),
      PolicyLine('목적: 비회원 기록 저장, 가입 전환 시 기록 이어 쓰기', indent: 1),
      PolicyLine('· 온보딩(필수)', bold: true),
      PolicyLine('항목: 닉네임, 고유 ID', indent: 1),
      PolicyLine('목적: 서비스 내 이용자 표시', indent: 1),
      PolicyLine('· 서비스 이용(필수)', bold: true),
      PolicyLine(
        '항목: 기록 사진, 메모, 태그, 기록 날짜, 유튜브 링크, 방 꾸미기 상태, AI 분석 결과, 신고 기록',
        indent: 1,
      ),
      PolicyLine('목적: 기록 저장·표시, AI 카테고리·태그 추천, 비슷한 콘텐츠 추천, 신고 처리', indent: 1),
      PolicyLine('· 자동 수집', bold: true),
      PolicyLine(
        '항목: 서비스 이용 기록(가입·기록·수정 일시), 로그인 세션 정보(세션 ID, 토큰 해시값, 발급·만료 일시), 접속 로그(IP 주소, 접속 일시, 요청 경로, 브라우저·앱 정보)',
        indent: 1,
      ),
      PolicyLine('목적: 로그인 유지, 서비스 안정성 확보, 오류 분석', indent: 1),
      PolicyLine('· 문의·신고', bold: true),
      PolicyLine('항목: 이메일, 문의·신고 내용', indent: 1),
      PolicyLine('목적: 문의 답변, 신고 처리', indent: 1),
      PolicyLine(
        '운영자는 생년월일, 성별, 주민등록번호 등 고유식별정보와 민감정보, 기기의 GPS 위치 정보를 수집하지 않습니다. 날씨 맞춤 배경에 쓰는 지역(시·군·구)은 서버에 저장하지 않습니다. 카메라는 이용자가 [바로 촬영]을 누를 때만 사용하며, 사진은 이용자가 직접 고른 것만 불러옵니다. 사진에 담긴 촬영 위치 정보(EXIF)는 서버로 올리기 전에 지웁니다.',
      ),
    ]),
    PolicySection('2. 보유 및 이용 기간', [
      PolicyLine('1. 회원 정보와 기록은 회원 탈퇴 시 지체 없이 파기합니다.'),
      PolicyLine('2. 비회원 정보와 기록도 비회원이 탈퇴하기 전까지 보관하며, 탈퇴 시 지체 없이 파기합니다.'),
      PolicyLine('3. 로그인 세션 정보는 탈퇴 시 삭제하며, 만료 후 7일이 지난 세션은 매일 자동으로 삭제합니다.'),
      PolicyLine(
        '4. 탈퇴한 회원을 대상으로 다른 이용자가 접수한 신고 내역은 분쟁 대응을 위해 1년 동안 보관한 뒤 파기합니다.',
      ),
      PolicyLine('5. 삭제된 정보는 서버 백업(디스크·DB 백업)에 최대 7일 남았다가 지워집니다.'),
      PolicyLine('6. 웹서버 접속 로그는 14일 동안 보관한 뒤 파기합니다.'),
    ]),
    PolicySection('3. 개인정보의 파기 절차와 방법', [
      PolicyLine('1. 보유 기간이 끝나거나 처리 목적이 달성되면 지체 없이 파기합니다.'),
      PolicyLine('2. 전자 파일은 복구할 수 없는 방법으로 지우며, 종이 문서는 만들지 않습니다.'),
      PolicyLine('3. 탈퇴 시 카카오 계정 연결 해제도 함께 요청합니다.'),
    ]),
    PolicySection('4. 개인정보의 제3자 제공', [
      PolicyLine(
        '운영자는 이용자의 개인정보를 제3자에게 제공하지 않습니다. 다만 이용자가 동의하거나 법령에 근거가 있는 경우에는 예외로 합니다. 해시태그 공유하기는 이용자가 직접 고른 곳에, 이용자가 직접 공유합니다.',
      ),
    ]),
    PolicySection('5. 개인정보 처리 위탁과 국외 이전', [
      PolicyLine('국외 이전 (근거: 이용자 동의)', bold: true),
      PolicyLine('· Google LLC (Gemini)', bold: true),
      PolicyLine('이전 국가: 미국 등 Google 데이터센터 소재 국가', indent: 1),
      PolicyLine('이전 항목: 기록 사진, 태그, 유튜브 영상 제목·설명', indent: 1),
      PolicyLine('목적: AI 카테고리·태그 추천', indent: 1),
      PolicyLine('이전 시기·방법: 해당 기능 이용 시 네트워크를 통해 API로 전송', indent: 1),
      PolicyLine(
        '보유 기간: 처리 완료 후 Google의 부정 이용 탐지 및 법적 의무 이행 목적으로 제한된 기간 보관 후 삭제 (Google 정책에 따름)',
        indent: 1,
      ),
      PolicyLine('· Google LLC (Gmail)', bold: true),
      PolicyLine('이전 국가: 미국 등 Google 데이터센터 소재 국가', indent: 1),
      PolicyLine('이전 항목: 이메일 주소', indent: 1),
      PolicyLine('목적: 인증 메일 발송', indent: 1),
      PolicyLine('이전 시기·방법: 인증 메일 발송 시 전송', indent: 1),
      PolicyLine('보유 기간: Google 정책에 따름', indent: 1),
      PolicyLine('· Google LLC (YouTube)', bold: true),
      PolicyLine('이전 국가: 미국 등 Google 데이터센터 소재 국가', indent: 1),
      PolicyLine('이전 항목: 유튜브 링크', indent: 1),
      PolicyLine('목적: 영상 제목·썸네일 조회', indent: 1),
      PolicyLine('이전 시기·방법: 링크 기록 시 전송', indent: 1),
      PolicyLine('보유 기간: Google 정책에 따름', indent: 1),
      PolicyLine('· 연락처: googlekrsupport@google.com'),
      PolicyLine('· 거부 방법과 효과: 국외 이전 동의를 거부할 수 있으나, 거부하면 서비스를 이용할 수 없습니다.'),
      PolicyLine('국내 처리 위탁', bold: true),
      PolicyLine('· AWS (서울 리전)', bold: true),
      PolicyLine('맡기는 업무: 서버·DB 운영, 사진 저장', indent: 1),
      PolicyLine('처리 항목: 회원 정보, 기록 데이터, 사진', indent: 1),
      PolicyLine('· 카카오', bold: true),
      PolicyLine('맡기는 업무: 카카오 로그인, 카카오톡 공유, 책 추천 검색', indent: 1),
      PolicyLine(
        '처리 항목: 카카오 로그인 정보, 태그, 카카오 SDK 요청에 포함되는 기기 정보(Android OS 버전, 기기 모델명, 앱 버전)',
        indent: 1,
      ),
      PolicyLine('· 네이버', bold: true),
      PolicyLine('맡기는 업무: 음식 사진 추천 검색', indent: 1),
      PolicyLine('처리 항목: 태그', indent: 1),
      PolicyLine('· 기상청', bold: true),
      PolicyLine('맡기는 업무: 날씨 조회', indent: 1),
      PolicyLine('처리 항목: 이용자가 고른 지역의 5km 격자 좌표 (회원 정보와 연결하지 않음)', indent: 1),
    ]),
    PolicySection('6. 이용자의 권리와 행사 방법', [
      PolicyLine(
        '1. 이용자는 언제든지 자신의 개인정보를 열람, 정정, 삭제, 처리 정지하도록 요구할 수 있고, 동의를 철회할 수 있습니다.',
      ),
      PolicyLine(
        '2. 앱 안의 [설정]과 [마이페이지 > 프로필 편집]에서 직접 하거나 toggleme.app@gmail.com으로 요청하면, 운영자는 지체 없이(최대 10일 이내) 조치합니다.',
      ),
      PolicyLine('3. 날씨 맞춤 배경을 끄면 날씨 조회를 하지 않습니다.'),
    ]),
    PolicySection('7. 계정과 데이터 삭제', [
      PolicyLine('1. 앱 안: [설정 > 회원 탈퇴] (회원·비회원 모두)'),
      PolicyLine(
        '2. 앱 밖(앱을 지운 경우): [계정 삭제 웹페이지 URL]에서 계정과 데이터를 삭제할 수 있습니다. 비회원은 웹에서 본인 확인이 되지 않으므로 앱 안에서 탈퇴해야 합니다.',
      ),
      PolicyLine(
        '3. 탈퇴하면 회원 정보, 소셜 로그인 연결, 로그인 세션, 방, 기록(사진 파일·메모·태그), AI 분석 결과, 본인이 한 신고 기록이 모두 삭제되며 되돌릴 수 없습니다. 2번 항목에 적은 정보는 해당 기간 동안 따로 보관한 뒤 파기합니다.',
      ),
    ]),
    PolicySection('8. 만 18세 미만 이용자의 개인정보', [
      PolicyLine(
        '토글미는 만 18세 이상만 가입하고 이용할 수 있으며, 만 18세 미만의 개인정보를 수집하지 않습니다. 만 18세 미만의 정보가 수집된 사실을 알게 되면 바로 삭제합니다.',
      ),
    ]),
    PolicySection('9. 개인정보의 안전성 확보 조치', [
      PolicyLine('1. 비밀번호는 일방향 암호화(BCrypt)하여 저장하고, 로그인 토큰은 해시값으로만 저장합니다.'),
      PolicyLine('2. 모든 데이터는 암호화된 통신(HTTPS)으로 전송합니다.'),
      PolicyLine('3. 접근 토큰은 30분이 지나면 만료되며, 사진은 30분 동안만 유효한 임시 링크로만 볼 수 있습니다.'),
      PolicyLine('4. 관리자 페이지와 API 문서는 관리자 계정으로만 접근할 수 있습니다.'),
      PolicyLine('5. 로그인 관련 요청은 횟수를 제한하여 무단 접근을 막습니다.'),
    ]),
    PolicySection('10. 자동 수집 장치의 설치·운영과 거부', [
      PolicyLine(
        '운영자는 분석·오류 수집 SDK를 사용하지 않으며, 광고 식별자(ADID)와 기기 고유번호를 수집하지 않습니다. 다만 카카오 로그인과 카카오톡 공유를 이용할 때 카카오 SDK가 Android OS 버전, 기기 모델명, 앱 버전을 카카오에 전송합니다.',
      ),
    ]),
    PolicySection('11. 개인정보 보호책임자', [
      PolicyLine('· 성명: 조채은'),
      PolicyLine('· 이메일: toggleme.app@gmail.com'),
      PolicyLine('개인정보와 관련된 문의, 불만, 피해 구제는 위 연락처로 보내주세요.'),
    ]),
    PolicySection('12. 권익침해 구제 방법', [
      PolicyLine('개인정보 침해에 대한 상담이나 신고가 필요하면 다음 기관에 문의할 수 있습니다.'),
      PolicyLine('· 개인정보분쟁조정위원회: 1833-6972 (www.kopico.go.kr)'),
      PolicyLine('· 개인정보침해신고센터: 국번 없이 118 (privacy.kisa.or.kr)'),
      PolicyLine('· 대검찰청: 국번 없이 1301 (www.spo.go.kr)'),
      PolicyLine('· 경찰청: 국번 없이 182 (ecrm.police.go.kr)'),
    ]),
    PolicySection('13. 처리방침의 변경', [
      PolicyLine(
        '이 처리방침이 바뀌면 시행 7일 전부터 앱 안과 $privacyPolicyUrl에 공지합니다. 이용자 권리에 중요한 변경은 30일 전부터 공지합니다.',
      ),
      PolicyLine('· 공고일: $policyEffectiveDate'),
      PolicyLine('· 시행일: $policyEffectiveDate'),
    ]),
  ],
);
