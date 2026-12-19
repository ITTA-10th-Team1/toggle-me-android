import 'package:shared_preferences/shared_preferences.dart';

/// "이 기기에서 지금 로그인한 계정이 약관에 동의했어요" 표시 (기기에 저장)
///
/// 회원 설정 경로는 이 표시가 **있을 때만** 들어갈 수 있어요.
/// (자체 가입 화면은 [SignupConsent]로 따로 확인해요)
/// 표시가 없거나 읽지 못하면 약관 화면으로 보내요. (모르면 막는 쪽)
/// - 로그인하면 토큰을 저장하기 **전에** 표시를 지워요. 그래서 그 사이 앱이 꺼져도
///   다음 실행 때 동의하지 않은 상태로 보여요. (예전 계정의 동의가 남지도 않아요)
/// - 약관 화면에서 [동의하고 시작하기]를 누르면 표시를 남겨요.
/// 서버에 동의 기능이 생겨서 지금은 ConsentService(consent_service.dart)가 서버 값을 먼저 보고,
/// 서버 값을 못 받을 때(동의 기능 배포 전, 연결 오류)만 이 표시를 써요.
class ConsentStore {
  const ConsentStore();

  static const _key = 'auth.consent.agreed.v1';

  /// 동의했는지. 못 읽으면 false (약관 화면으로 보내요)
  Future<bool> isAgreed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_key) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 동의 표시 남기기. 저장하지 못하면 오류를 던져요. (화면이 다시 시도하게 해요)
  Future<void> markAgreed() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_key, true)) {
      throw const ConsentStoreException();
    }
  }

  /// 동의 표시 지우기. 지우지 못하면 오류를 던져요.
  /// (로그인은 이 오류가 나면 토큰을 저장하지 않고 실패로 끝나요)
  Future<void> revoke() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_key)) throw const ConsentStoreException();
  }

  /// 경로에 들어가기 전 확인: 동의했으면 null(그대로), 아니면 [termsRoute]로 보내요.
  Future<String?> redirectUnlessAgreed(String termsRoute) async =>
      await isAgreed() ? null : termsRoute;
}

/// 지금 진행 중인 자체 가입의 약관 동의 (기기에 저장하지 않고 메모리에만)
///
/// 자체 가입 동의는 그 가입 흐름에만 써요. (PR #18 리뷰)
/// - 약관 화면에서 [동의하고 시작하기]를 누르면 켜져요.
/// - 가입을 마치거나, 가입·약관 화면에서 뒤로 나가면 꺼져요.
/// - 앱을 다시 켜면 꺼진 상태라 /signup으로 바로 들어와도 약관 화면부터 해요.
/// 그래서 예전에 동의만 하고 그만둔 기록으로 가입 화면을 통과할 수 없어요.
abstract final class SignupConsent {
  static bool _agreed = false;
  static bool _aiPhoto = false;

  static bool get isAgreed => _agreed;

  /// AI 사진 분석(선택)에도 동의했는지. 가입을 마치면 서버에 같이 저장해요.
  static bool get aiPhoto => _aiPhoto;

  static void agree({bool aiPhoto = false}) {
    _agreed = true;
    _aiPhoto = aiPhoto;
  }

  static void clear() {
    _agreed = false;
    _aiPhoto = false;
  }

  /// 가입 화면에 들어가기 전 확인: 동의했으면 null(그대로), 아니면 [termsRoute]로 보내요.
  static String? redirectUnlessAgreed(String termsRoute) =>
      _agreed ? null : termsRoute;
}

/// 동의 표시를 기기에 저장하거나 지우지 못했을 때
class ConsentStoreException implements Exception {
  const ConsentStoreException();

  @override
  String toString() => '동의 내용을 저장하지 못했어요. 다시 시도해 주세요.';
}
