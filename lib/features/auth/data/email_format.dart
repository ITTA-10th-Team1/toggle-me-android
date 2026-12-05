/// 회원가입 이메일 형식 검사 (UT 피드백: `.con`으로 잘못 써서 인증번호가 안 옴)
///
/// 기본 모양(아이디@도메인.끝)만 보면 `me@gmail.con`도 통과해요.
/// 그래서 자주 나는 오타를 따로 막아요.
class EmailFormat {
  const EmailFormat._();

  static final _shape = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  /// 끝자리 오타 (.com, .net을 잘못 친 것). 실제로 쓰는 끝자리가 아니에요.
  static const _typoEndings = {
    'con', 'cmo', 'ocm', 'vom', 'xom', 'cpm', 'cim', 'comm', 'coom', //
    'nte', 'ent', 'met', 'ner', 'nett',
  };

  /// 많이 쓰는 메일. 이름이 같으면 끝자리까지 정확해야 해요. (예: naver.co ✗)
  static const _knownDomains = {
    'gmail': 'gmail.com',
    'naver': 'naver.com',
    'daum': 'daum.net',
    'hanmail': 'hanmail.net',
    'kakao': 'kakao.com',
    'nate': 'nate.com',
    'icloud': 'icloud.com',
  };

  /// 메일 이름 오타 (예: gmial.com)
  static const _typoNames = {
    'gmial', 'gamil', 'gmai', 'gmal', 'gnail', 'gmali', 'gmaill', //
    'naer', 'navr', 'nave', 'nvaer', 'naber', 'neaver', 'navee',
    'duam', 'hanmial', 'hamail',
  };

  /// 아이디@도메인.끝 모양이 아니면 false (아직 입력 중인 상태)
  static bool hasShape(String email) => _shape.hasMatch(email);

  /// 인증번호를 보내도 되는 이메일인지
  static bool isValid(String email) {
    if (!hasShape(email)) return false;
    final domain = email.substring(email.lastIndexOf('@') + 1).toLowerCase();
    final labels = domain.split('.');
    if (labels.any((label) => label.isEmpty)) return false; // a@b..com

    if (_typoEndings.contains(labels.last)) return false;
    if (labels.length == 2) {
      final name = labels.first;
      if (_typoNames.contains(name)) return false;
      final expected = _knownDomains[name];
      if (expected != null && expected != domain) return false;
    }
    return true;
  }
}
