import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/router/app_routes.dart';

/// "로그인은 됐는데 아직 약관 동의를 안 했어요" 표시 (기기에 저장)
///
/// 카카오·구글 첫 로그인은 서버가 로그인과 동시에 가입시켜서, 동의 화면에서 앱을 끄고
/// 다시 켜면 온보딩·메인 방 화면이 바로 회원 설정으로 보내요. (동의 없이 방이 만들어짐)
/// 그래서 동의 전에는 이 표시를 남겨두고, 회원 설정 경로가 이 표시를 보면 동의 화면으로 돌려보내요.
// TODO(api): 서버가 동의 기록을 주면 이 기기 표시 대신 서버 값으로 확인
class PendingConsentStore {
  const PendingConsentStore();

  static const _key = 'auth.consent.pending.v1';

  /// 동의를 기다리는 중인지. 못 읽으면 false (막지 않아요)
  Future<bool> isPending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_key) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 로그인 응답이 프로필 설정 전(PROFILE)이면 남겨요.
  Future<void> markPending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, true);
    } catch (_) {
      // 저장하지 못해도 로그인 흐름은 그대로 동의 화면으로 가요.
    }
  }

  /// 동의했거나, 동의하지 않고 로그아웃했거나, 다른 단계 계정으로 로그인했을 때 지워요.
  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {
      // 못 지우면 다음 회원 설정 진입 때 동의 화면이 한 번 더 나올 뿐이에요.
    }
  }

  /// 회원 설정 경로에 들어가기 전 확인: 동의 전이면 동의 화면으로 보내요.
  Future<String?> redirectIfPending() async =>
      await isPending() ? AppRoutes.loginTermsAgreement : null;
}
