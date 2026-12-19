/// 첫 가입 때 받는 약관 동의 항목과 상세 내용 (피그마 '약관 동의', '약관 상세')
///
/// 표 내용은 개인정보 처리방침(policy_documents.dart)을 줄여 쓴 거예요.
/// 처리방침을 고치면 여기도 같이 고쳐야 해요.
// TODO(policy): 확정 문서가 나오면 [ ] 안의 빈칸(백업 기간, 로그 보관 기간 등) 교체
library;

import '../../settings/data/policy_documents.dart';

/// 표 한 줄: 왼쪽 제목 + 오른쪽 내용
class ConsentRow {
  const ConsentRow(this.label, this.value);

  final String label;
  final String value;
}

/// 동의 항목 하나의 상세 화면 내용
class ConsentDetail {
  const ConsentDetail({
    required this.title,
    this.description,
    this.document,
    this.rows = const [],
    this.notes = const [],
  });

  /// 화면 제목 (예: 서비스 이용약관 (필수))
  final String title;

  /// 제목 아래 짧은 설명
  final String? description;

  /// 조항으로 된 문서 (서비스 이용약관). 표 대신 이걸 보여줘요.
  final PolicyDocument? document;

  /// 표로 보여줄 내용 (개인정보 수집·이용, 국외 이전)
  final List<ConsentRow> rows;

  /// 표 아래 회색 안내 문구
  final List<String> notes;
}

/// 동의를 거부하면 가입할 수 없다는 안내 (두 개인정보 화면 공통)
const consentRefusalNote = '동의를 거부할 수 있지만, 거부하면\n토글미를 이용할 수 없어요.';

/// 동의 항목. 모두 필수예요.
enum ConsentItem {
  age('만 18세 이상입니다'),
  service('서비스 이용약관 동의', detail: serviceTermsDetail),
  privacyCollect('개인정보 수집·이용 동의', detail: privacyCollectDetail),
  privacyAbroad('개인정보 국외 이전 동의', detail: privacyAbroadDetail);

  const ConsentItem(this.label, {this.detail});

  /// 목록에 보여줄 문구 ('(필수)'는 화면이 앞에 붙여요)
  final String label;

  /// 눌러서 볼 상세 내용. 없으면 화살표도 없어요.
  final ConsentDetail? detail;
}

const serviceTermsDetail = ConsentDetail(
  title: '서비스 이용약관 (필수)',
  document: termsOfService,
);

const privacyCollectDetail = ConsentDetail(
  title: '개인정보 수집·이용 동의 (필수)',
  rows: [
    ConsentRow('자체 계정 가입', '아이디, 이메일, 비밀번호(암호화 저장)'),
    ConsentRow('카카오 로그인', '카카오 회원번호'),
    ConsentRow('구글 로그인', '구글 계정 고유번호, 이름'),
    ConsentRow('비회원 이용', '비회원 여부 (기록은 서버에, 로그인 정보는 기기에 저장)'),
    ConsentRow('온보딩', '닉네임, 고유 ID'),
    ConsentRow(
      '서비스 이용',
      '기록 사진, 메모, 태그, 기록 날짜, 유튜브 링크, 방 꾸미기 상태, AI 분석 결과, 신고 기록',
    ),
    ConsentRow(
      '자동 수집',
      '서비스 이용 기록, 로그인 세션 정보, 접속 로그(IP 주소, 접속 일시, 요청 경로, 브라우저·앱 정보) '
          '[프론트 SDK 사용 시: 기기 정보(OS 버전, 기기 모델명), 앱 오류 기록 추가]',
    ),
    ConsentRow(
      '이용 목적',
      '회원 식별, 로그인, 인증 메일 발송, 기록 저장·표시, AI 카테고리·태그 추천, '
          '비슷한 콘텐츠 추천, 문의 대응, 신고 처리, 서비스 안정성 확보',
    ),
    ConsentRow(
      '보유·이용 기간',
      '회원·비회원 모두 탈퇴 시 바로 삭제. 로그인 세션은 만료 후 7일이 지나면 자동 삭제. '
          '탈퇴한 회원 대상 신고 내역은 1년 보관 후 삭제. 삭제된 정보는 서버 백업에 최대 7일 '
          '남았다가 지워짐 [DB 백업 기간 확인] · 웹서버 접속 로그 [보관 기간 확인 후 기재]',
    ),
  ],
  notes: [consentRefusalNote],
);

const privacyAbroadDetail = ConsentDetail(
  title: '개인정보 국외 이전 동의 (필수)',
  description:
      '서비스는 AI 분석, 인증 메일 발송, 유튜브 영상 정보 조회를 위해 '
      '아래와 같이 개인정보 처리를 국외에 위탁해요.',
  rows: [
    ConsentRow('이전받는 자', 'Google LLC'),
    ConsentRow('이전 국가', '미국 등 Google 데이터센터 소재 국가'),
    ConsentRow('연락처', 'googlekrsupport@google.com'),
    ConsentRow(
      '이전 항목 및 목적',
      '· Gemini: 기록 사진, 태그, 유튜브 영상 제목·설명 → AI 카테고리·태그 추천\n'
          '· Gmail: 이메일 주소 → 인증 메일 발송\n'
          '· YouTube: 유튜브 링크 → 영상 제목·썸네일 조회',
    ),
    ConsentRow('이전 시기 및 방법', '해당 기능 이용 시점에 네트워크를 통해 API로 전송'),
    ConsentRow(
      '보유 및 이용 기간',
      '처리 완료 후 Google의 부정 이용 탐지 및 법적 의무 이행 목적으로 '
          '제한된 기간 보관 후 삭제 (Google 정책에 따름)',
    ),
    ConsentRow('거부 방법 및 효과', '동의를 거부할 수 있으며, 거부 시 서비스 이용 불가'),
  ],
  notes: [
    consentRefusalNote,
    '국내 처리 위탁(AWS, 카카오, 네이버, 기상청)은 개인정보 처리방침에서 확인할 수 있어요.',
  ],
);
